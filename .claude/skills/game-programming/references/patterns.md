# Game Programming Patterns, Applied to the Warband Runner

Robert Nystrom's *Game Programming Patterns* is free online. This file paraphrases each relevant pattern and says **where it pays off in this game and where it doesn't**. Each sketch is minimal. Godot API depth lives in the `godot-engine` skill.

Quick map:

| Pattern | Use it for | Avoid it for |
|---|---|---|
| Component | Hero, boss, interactive road objects (node children) | Hundreds of crowd units (use SoA columns instead) |
| State / HFSM | Boss phases, hero ability states, run flow (menu, run, boon pick, boss, results) | Per-unit crowd AI (use an int state column plus a `match`) |
| Command | Player input, replay recording, debug console, AI "intent" | Anything without a time or undo dimension |
| Observer / Event bus | UI updates, audio, achievements, bestiary unlocks | Per-hit, per-unit, per-tick events (batch them) |
| Event queue | Sim to presentation (hits, deaths, spawns) drained once per frame | |
| Object pool | Projectiles, damage numbers, VFX nodes, enemy slots | Rare one-off objects |
| Spatial partition | Targeting, melee contact, AoE, projectile hits | Fewer than about 30 entities |
| Data locality | The crowd and horde simulation | Bosses and UI |
| Dirty flag | Derived stats after boons, formation slots after count changes, MultiMesh AABB | Values that change every tick anyway |
| Service locator | Audio, save, analytics and ads behind swappable interfaces | Core sim data (pass it explicitly) |
| Type object | Unit types, enemy types, gates, boons, abilities as Resources | |
| Flyweight | Shared mesh and type data (MultiMesh + UnitType) | |
| Update method | A handful of node actors | Per-unit `_process`. Never use it for crowds |

---

## Component
**Idea:** split one entity's concerns (movement, health, rendering, AI) into separate objects instead of one giant class or an inheritance tree.

**In this game:**
- **Node actors** (hero, boss, chest, caged prisoners, cursed gate) are composed from child nodes: `Health`, `Hitbox`, `StatusHost`, `AbilityCaster`. Godot's scene tree already is a component system, so use it for things that number in the tens.
- **Crowd units** don't get components as objects. Each "component" becomes a **set of columns** in a struct-of-arrays (position columns, health columns, combat columns). That is the data-oriented form of the same idea (see data-oriented-crowds.md).

```gdscript
class_name HealthComponent
extends Node
signal died(source_id: int)
signal changed(current: float, max_value: float)

@export var max_hp: float = 100.0
var hp: float

func _ready() -> void:
	hp = max_hp

func apply_damage(amount: float, source_id: int) -> void:
	if hp <= 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	changed.emit(hp, max_hp)
	if hp == 0.0:
		died.emit(source_id)
```

## State machine and hierarchical FSM
**Idea:** an object's behavior depends on a discrete state. Make the states explicit, with enter, update and exit hooks and clear transitions, instead of a nest of booleans. A **hierarchical** FSM lets substates inherit handling from a parent state. Example: every "Phase2.*" substate goes to "Enraged" when HP drops below 30%. **Pushdown automata** (a stack of states) handle "interrupt then resume", such as stunned and then back to whatever came before.

**In this game:**
- Boss: Phase (parent) > Attack pattern (child) > Telegraph, Execute, Recover (grandchild). See ai-and-bosses.md for the full code.
- Run flow: `Intro > Segment > BoonPick > Segment > ... > Boss > Results`. Use a single enum on the run controller.
- Crowd units: a `PackedByteArray` state column (`IDLE`, `MOVING`, `ENGAGED`, `DYING`, `REASSEMBLING`) and a `match` inside the batch loop. No state objects per unit.

```gdscript
# Minimal enum FSM for node actors. Small and explicit, no framework needed.
enum S { IDLE, TELEGRAPH, ATTACK, RECOVER }
var state: S = S.IDLE
var state_time: float = 0.0

func change_state(next: S) -> void:
	_exit(state)
	state = next
	state_time = 0.0
	_enter(next)

func sim_tick(dt: float) -> void:
	state_time += dt
	match state:
		S.TELEGRAPH:
			if state_time >= telegraph_s:
				change_state(S.ATTACK)
		S.ATTACK:
			_do_attack()
			change_state(S.RECOVER)
		S.RECOVER:
			if state_time >= recover_s:
				change_state(S.IDLE)
		_:
			pass
```

## Command
**Idea:** reify a request as an object, so it can be queued, recorded, replayed, undone or sent over a network.

**In this game:** each tick's player input is an `InputCommand` (quantized steer plus an optional ability). Recording the stream gives replays, headless bots produce the same commands (testing-simulation.md), and the cheat console builds commands too. AI can emit "intent" commands that the sim validates, which keeps AI and player on the same code path.

```gdscript
class_name InputCommand
extends RefCounted
var tick: int = 0
var steer_x: int = 0        # -1000..1000, quantized
var ability_id: int = -1    # -1 means none this tick

func encode() -> PackedInt32Array:
	return PackedInt32Array([tick, steer_x, ability_id])
```

## Observer and event bus
**Idea:** a subject notifies observers without knowing who they are. In Godot that means signals. An **event bus** is a global autoload that holds signals, so far-apart systems (sim, UI, audio, achievements) don't reference each other.

**Rules:**
- The bus carries **low-frequency, meaningful** events: `gate_passed`, `unit_count_changed`, `boss_phase_changed`, `run_ended`, `boon_offered`.
- **Never** emit one signal per projectile hit or per unit death in a 300-unit fight. The sim appends to an **event queue** (packed arrays) and presentation drains it once per frame. That is the "Event Queue" pattern: it decouples *when* from *who*.
- UI subscribes to the bus and never polls the sim directly (see architecture-and-tools.md).

```gdscript
# autoload: Events.gd
extends Node
signal gate_passed(gate_id: StringName, delta_units: int)
signal army_changed(counts_by_type: PackedInt32Array)
signal boss_phase_changed(boss_id: StringName, phase: int)
signal run_ended(victory: bool, gold: int)
```

## Object pool
**Idea:** preallocate a fixed set of objects and reuse them instead of allocating and freeing. That avoids allocation spikes, fragmentation and constructor costs.

**In this game:**
- **SoA entities are pooled by construction.** Projectile, enemy and unit arrays are allocated once at max capacity. "Spawning" writes into a free slot, using either a free-list stack (`PackedInt32Array`) or swap-remove compaction.
- **Node-based VFX** (impact flashes, damage numbers, gate burst particles) go in a pool of hidden nodes. `instantiate()` and `queue_free()` mid-fight cause hitches on mobile.
- Size pools from playtest telemetry plus a margin. Decide the exhaustion policy explicitly: drop the cosmetic, steal the oldest, or (only in debug builds) grow and warn.

```gdscript
class_name NodePool
extends Node
@export var scene: PackedScene
@export var size: int = 32
var _free: Array[Node3D] = []

func _ready() -> void:
	for i: int in size:
		var n: Node3D = scene.instantiate() as Node3D
		n.visible = false
		add_child(n)
		_free.append(n)

func acquire() -> Node3D:
	if _free.is_empty():
		return null                     # cosmetic pool: dropping is acceptable
	var n: Node3D = _free.pop_back()
	n.visible = true
	return n

func release(n: Node3D) -> void:
	n.visible = false
	_free.append(n)
```

## Spatial partition
**Idea:** index objects by position so "what's near X" doesn't cost O(n). Use a **flat uniform grid** when objects are similar in size and spread over a bounded area. Our lane fits that exactly. Quadtrees and BVHs suit uneven distributions and static geometry. Full implementation: spatial-partitioning.md.

## Data locality
**Idea:** the CPU waits on memory far more than it computes. Keep data that's processed together packed contiguously, and iterate linearly. Nystrom's examples are arrays of components and hot/cold data splitting.

**GDScript reality:** GDScript's interpreter overhead usually dominates over cache misses. Still, SoA in `Packed*Array`s wins, because it avoids per-entity Node and Object overhead, keeps the data in one buffer, and maps 1:1 onto MultiMesh buffers and a future GDExtension port. See data-oriented-crowds.md.

## Dirty flag
**Idea:** when derived data is expensive and changes rarely, mark it dirty when its inputs change and recompute lazily on the next read.

**In this game:**
- `StatBlock.get_value()` after a boon is added (combat-systems.md).
- Formation slot offsets: recompute only when a role band's count changes (gate pass, deaths), not every tick.
- MultiMesh `custom_aabb`: set a generous lane-sized AABB once, rather than letting it be recalculated.

## Service locator
**Idea:** a central registry gives access to a service (audio, analytics, save) through an interface. You can swap in a null or logging implementation without the caller knowing.

**In this game:** Godot autoloads are already globally reachable. Wrap platform-flavored services (ads, IAP, analytics, haptics) behind one `Services` autoload with typed fields, and use `Null*` implementations in tests, headless sims and the PC prototype. Don't route core sim data through it. The sim gets its dependencies passed in, which keeps it testable.

```gdscript
# autoload: Services.gd
extends Node
var audio: AudioService = NullAudioService.new()
var analytics: AnalyticsService = NullAnalyticsService.new()
var ads: AdsService = NullAdsService.new()
```

## Type object
**Idea:** instead of one subclass per kind of monster, a single class holds a reference to a **type** object that carries the shared data (stats, behavior flags, mesh). New kinds become data, not code. Designers can add a "Frost Archer" without a programmer.

**In this game:** `UnitType`, `EnemyType`, `GateDef`, `BoonDef`, `AbilityDef`, `ChunkDef` are custom `Resource`s (`.tres`). Crowd units store a `type_id: int` column that indexes a `types: Array[UnitType]` table. Promotion gates (`Militia -> Knights`) just rewrite `type_id`.

```gdscript
class_name UnitType
extends Resource
enum Role { MELEE, RANGED, MAGIC }
@export var id: StringName
@export var role: Role = Role.MELEE
@export var max_hp: float = 10.0
@export var damage: float = 2.0
@export var attack_interval_s: float = 1.0
@export var range_m: float = 1.2
@export var damage_type: int = 0          # DamageType enum, see combat-systems.md
@export var can_hit_air: bool = false
@export var promotes_to: UnitType
@export var mesh: Mesh
```

## Flyweight
**Idea:** share heavy, intrinsic data and keep only the per-instance (extrinsic) state per object. MultiMesh *is* the flyweight pattern for rendering: one mesh and material, N transforms. `UnitType` is the flyweight for stats.

## Update method (and why crowds don't use it)
**Idea:** each object has `update(dt)` and the loop calls them all. That's fine for 20 node actors. For 300 units, 300 `_process` callbacks and node transforms cost far more than one loop over arrays. **Rule: the crowd and horde have exactly one update call per tick, for the whole batch.**

## Sources
- Robert Nystrom, Game Programming Patterns (contents): https://gameprogrammingpatterns.com/contents.html
- Component: https://gameprogrammingpatterns.com/component.html
- State: https://gameprogrammingpatterns.com/state.html
- Command: https://gameprogrammingpatterns.com/command.html
- Observer: https://gameprogrammingpatterns.com/observer.html
- Event Queue: https://gameprogrammingpatterns.com/event-queue.html
- Object Pool: https://gameprogrammingpatterns.com/object-pool.html
- Spatial Partition: https://gameprogrammingpatterns.com/spatial-partition.html
- Data Locality: https://gameprogrammingpatterns.com/data-locality.html
- Dirty Flag: https://gameprogrammingpatterns.com/dirty-flag.html
- Service Locator: https://gameprogrammingpatterns.com/service-locator.html
- Type Object: https://gameprogrammingpatterns.com/type-object.html
- Flyweight: https://gameprogrammingpatterns.com/flyweight.html
- Update Method: https://gameprogrammingpatterns.com/update-method.html
- Godot docs, Signals: https://docs.godotengine.org/en/stable/getting_started/step_by_step/signals.html
- Godot docs, Singletons (autoload): https://docs.godotengine.org/en/stable/tutorials/scripting/singletons_autoload.html
