# Architecture and Tools: Sim/Presentation Split, Data-Driven Content, Saves, Events, Debug Tooling

## 1. The core split: simulation vs presentation

```
            +------------------------- SIMULATION (pure GDScript, RefCounted) -------------------------+
InputCommand|  GameSim.step(cmd)                                                                       |
----------->|   Warband(SoA)  Horde(SoA)  Projectiles(SoA)  SpatialGrid x2  BossBrain  ArmyStats       |
            |   SegmentPlan   SeededRng streams   DamageQueue   ->  SimEvents (append-only buffer)      |
            +------------------------------------------------------------------------------------------+
                    | read-only columns (prev/pos, state)               | drained once per frame
                    v                                                    v
            +---------------------- PRESENTATION (Nodes, every rendered frame) -----------------------+
            | CrowdPresenter (MultiMesh buffers)  BossView (AnimationTree)  VfxPool  AudioRouter       |
            | SimEventRouter -> Events bus (low-frequency) -> HUD / boon picker / results screens      |
            +------------------------------------------------------------------------------------------+
```

**Rules**
1. The sim never references a Node, a Resource *instance it mutates*, the SceneTree, `Engine`, `Time`, `Input` or rendering. It reads immutable type Resources (`UnitType` and so on) and its own state. Then it can run headless, in tests, faster than real time, and from a replay.
2. Presentation never mutates sim state. It reads columns and drains events.
3. Sim to presentation communication goes through **`SimEvents`**, an append-only buffer of packed arrays (hits, deaths, spawns) plus a small list of rare structured events (gate passed, boss phase). Several sim ticks may run per rendered frame, so events **accumulate until the presenter drains them**, not per tick.
4. Animation timing never drives gameplay. If an attack "lands" on frame 12 of an animation, the sim has a timer that matches. The animation is tuned to the sim, not the other way around.
5. Node actors (hero, boss) follow the same split: `BossBrain` (sim) plus `BossView` (presentation).

```gdscript
class_name SimEvents
extends RefCounted
## Sim -> presentation queue. High-frequency events go in packed arrays; rare ones in an Array.

const CAP: int = 4096
var hit_count: int = 0
var hit_pos := PackedVector2Array()
var hit_amount := PackedFloat32Array()
var hit_dtype := PackedByteArray()
var death_count: int = 0
var death_pos := PackedVector2Array()
var death_type := PackedInt32Array()
var rare: Array[Dictionary] = []        # {"kind": &"gate_passed", ...}: a few per second at most

func _init() -> void:
	hit_pos.resize(CAP)
	hit_amount.resize(CAP)
	hit_dtype.resize(CAP)
	death_pos.resize(CAP)
	death_type.resize(CAP)

func push_hit(p: Vector2, amount: float, d_type: int) -> void:
	if hit_count < CAP:                  # overflow drops cosmetics only, never gameplay
		hit_pos[hit_count] = p
		hit_amount[hit_count] = amount
		hit_dtype[hit_count] = d_type
		hit_count += 1

func push_rare(kind: StringName, payload: Dictionary) -> void:
	payload["kind"] = kind
	rare.append(payload)

func clear() -> void:
	hit_count = 0
	death_count = 0
	rare.clear()
```
(In combat code, `push_hit(e, ...)` can look up `h.pos[e]` itself. Keep whichever signature you prefer, but use one everywhere.)

### Where these files go (canonical layout lives in the godot-engine skill)
The project folder layout is defined once, in `.claude/skills/godot-engine/SKILL.md` ("Folder layout"). The
layers in this skill map onto it like this:
```
res://
  core/         (= the "sim" layer) game_sim.gd warband.gd horde.gd projectiles.gd spatial_grid.gd
                combat_resolver.gd damage_queue.gd boss_brain.gd seeded_rng.gd segment_generator.gd sim_events.gd
  data/         (= "content") units/ enemies/ boons/ abilities/ bosses/ chunks/ *.tres; class scripts in data/defs/
  features/     (= "presentation") warband/crowd_presenter.gd, enemies/boss_view.gd, ... ; vfx_pool.gd and
                sim_event_router.gd live in the feature that owns them or in autoload/ if shared
  ui/           hud/ boon_picker/ results/ debug/
  autoload/     events.gd services.gd save_service.gd
  tools/        balance_sim.gd chunk_baker.gd
  tests/        unit/ sim/ golden/
```
`core/` must not import from `features/` or `ui/`. Enforce it with a CI grep, for example fail if any file in `core/` contains `Node`, `get_tree`, `Input.` or `$`.

## 2. Event-driven UI
- `SimEventRouter` (presentation) drains `SimEvents.rare` each frame and re-emits **typed signals** on the `Events` autoload: `army_changed(counts)`, `gate_passed(...)`, `boss_phase_changed(...)`, `boon_offered(options)`.
- HUD widgets connect in `_ready` and update **only when notified**. No `_process` polling of army counts.
- Where something does need per-frame display (ability cooldown fills, boss HP bar), the widget reads a tiny read-only query (`sim.ability_cooldown_frac(slot)`) in `_process`. That's acceptable because it's one value, not a scan.
- Coalesce bursty events: if 40 units die in one frame, emit one `army_changed`. The counter-tween animation reads better anyway.

## 3. Data-driven content
| Content | Format | Why |
|---|---|---|
| Unit, enemy, boon, ability, boss, chunk definitions | Custom `Resource` `.tres` with `@export` fields | Inspector editing, type safety, references between assets (promotes_to), versioned in git as text |
| Balance tables (curves, budgets) | `Resource` with `Curve` / `PackedFloat32Array`, or CSV imported by a tool script | Designers tweak curves visually |
| Save data, settings | JSON (or `ConfigFile` for settings) in `user://` | Human-readable, migratable, no code execution on load |
| Remote or live tuning (optional, later) | JSON overrides keyed by `resource_id.field` | Patch numbers without a store update. Validate ranges |

**Rules:** content Resources are **read-only at runtime**. Never mutate a loaded `.tres` (that changes the shared cached instance). Runtime state goes in the sim, and modifiers go in `StatBlock`s. If you must derive a mutable copy, use `duplicate()`.

**Don't load saves as Resources.** Loading `.tres` or `.res` from `user://` can instantiate embedded scripts, so a tampered or shared save becomes code execution. Use JSON, or `FileAccess.get_var()` with objects disallowed, which is the default.

## 4. Save system: versioned, migratable, atomic
What to save: meta only (armory levels, unlocked heroes and realms, cosmetics, bestiary, settings, best scores) and an optional **run suspend** record. A clever deterministic trick: suspend a run as `{seed, content_version, build, hero, commands}` and resume by **fast-forwarding the replay headless**. That works only if the build is unchanged, so otherwise discard the run and refund it.

```gdscript
class_name SaveService
extends RefCounted

const PATH: String = "user://save.json"
const TMP: String = "user://save.json.tmp"
const BAK: String = "user://save.json.bak"
const CURRENT_VERSION: int = 3

func load_save() -> Dictionary:
	for p: String in [PATH, BAK]:                   # fall back to the backup if main is corrupt
		if not FileAccess.file_exists(p):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if parsed is Dictionary:
			return _migrate(parsed as Dictionary)
		push_warning("Save at %s unreadable, trying backup" % p)
	return _default()

func write_save(data: Dictionary) -> Error:
	data["version"] = CURRENT_VERSION
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if FileAccess.file_exists(PATH):
		DirAccess.copy_absolute(PATH, BAK)
		DirAccess.remove_absolute(PATH)          # some platforms won't rename over a file
	return DirAccess.rename_absolute(TMP, PATH)

func _migrate(data: Dictionary) -> Dictionary:
	var v: int = int(data.get("version", 1))       # JSON numbers parse as float: cast!
	while v < CURRENT_VERSION:
		match v:
			1:
				data = _v1_to_v2(data)
			2:
				data = _v2_to_v3(data)
		v += 1
		data["version"] = v
	return data

func _v1_to_v2(d: Dictionary) -> Dictionary:
	# v2 renamed "gold" -> "crowns" and introduced armory levels.
	d["crowns"] = int(d.get("gold", 0))
	d.erase("gold")
	d["armory"] = d.get("armory", {})
	return d

func _v2_to_v3(d: Dictionary) -> Dictionary:
	# v3: heroes stored by StringName id instead of array index.
	var by_id: Dictionary = {}
	var ids: Array = ["battlemage", "paladin"]
	var old: Array = d.get("heroes", [])
	for i: int in old.size():
		if i < ids.size():
			by_id[ids[i]] = old[i]
	d["heroes"] = by_id
	return d

func _default() -> Dictionary:
	return {"version": CURRENT_VERSION, "crowns": 0, "armory": {}, "heroes": {}, "settings": {}}
```
Migration rules:
- **Never** edit an old migration after it ships. Add a new one.
- Each migration is a pure function and gets a unit test with a frozen fixture file (`tests/fixtures/save_v1.json`).
- Save **ids**, never array indices or resource paths. Content gets reorganized.
- JSON turns ints into floats, so cast on read. Store large ids as strings.
- Write when something meaningful happens (end of run, purchase), never every frame. Also save on `NOTIFICATION_APPLICATION_PAUSED` on mobile (app backgrounded). See the `godot-engine` skill for notification details.

## 5. Debug tools (build them in week 1; they pay for themselves)
Enable them only when `OS.is_debug_build()` is true, or behind a hidden gesture plus a feature flag in internal builds.

**Cheat console** (a LineEdit overlay, toggled with a three-finger tap or the backtick key):
```gdscript
class_name DebugConsole
extends CanvasLayer

var _commands: Dictionary = {}             # String -> Callable
var sim: GameSim
var driver: SimDriver

func _ready() -> void:
	register("timescale", func(args: PackedStringArray) -> String:
		driver.time_scale = float(args[0]) if args.size() > 0 else 1.0
		return "time_scale=%.2f" % driver.time_scale)
	register("spawn", func(args: PackedStringArray) -> String:
		var n: int = int(args[1]) if args.size() > 1 else 10
		sim.debug_spawn_enemies(StringName(args[0]), n)
		return "spawned %d %s" % [n, args[0]])
	register("gate", func(args: PackedStringArray) -> String:
		return sim.debug_apply_gate(" ".join(args)))   # e.g. "x2 archer", "+20 militia"
	register("boon", func(args: PackedStringArray) -> String:
		return sim.debug_add_boon(StringName(args[0])))
	register("god", func(_args: PackedStringArray) -> String:
		sim.god_mode = not sim.god_mode
		return "god=%s" % sim.god_mode)
	register("step", func(_args: PackedStringArray) -> String:
		driver.paused = true
		sim.step(InputCommand.new())               # single-step while paused
		return "tick %d" % sim.tick)

func register(name: String, fn: Callable) -> void:
	_commands[name] = fn

func execute(line: String) -> String:
	var parts: PackedStringArray = line.strip_edges().split(" ", false)
	if parts.is_empty():
		return ""
	var fn: Variant = _commands.get(parts[0])
	if fn == null:
		return "unknown: %s" % parts[0]
	return (fn as Callable).call(parts.slice(1))
```
Debug commands should go through the same paths as gameplay (`apply_gate`, `add_boon`). Then the console tests real code, and in replays they can be recorded as commands.

**Time controls:** pause, single-step, 0.1x/0.25x/1x/4x/16x. Use `SimDriver.time_scale` for sim speed. `Engine.time_scale` also scales `delta` for everything, including tweens and UI.

**Overlay** (updated about 4 times a second, not every frame): FPS, frame ms, sim ms per system (`Time.get_ticks_usec()` deltas), unit, enemy and projectile counts against capacities, DamageQueue peak, current seed, segment, tier and budget. Register sim timings with `Performance.add_custom_monitor(&"sim/step_ms", callable)` so they show in the editor's Debugger > Monitors.

**Visualizers:** grid occupancy heatmap, formation slots, target lines for a sample of units, boss telegraph shapes as wireframes, the next segment's `LevelPlan` as a minimap. Draw them with one `ImmediateMesh` or a `_draw()` on a 2D overlay. Never create one node per gizmo.

**Seed and replay UX:** show the seed on the pause and results screens with a copy button. "Replay last run" and "re-run this seed" turn bug reports into reproductions.

## 6. Tuning without rebuilding
- Every number lives in a `.tres`, never as a magic literal in code. Exceptions: physical constants and readability floors, which are named `const`s.
- **In editor:** run the game, edit `.tres` values in the Inspector, and restart the run with a console `restart` command. That's a few seconds per iteration.
- **On device:** in debug builds, load `user://tuning_override.json` (`{"units/archer.damage": 3.5}`) at startup and apply it onto `duplicate()`d resources. Push the file with `adb push` and re-run without a rebuild.
- **In-game tuning panel:** generate sliders from `resource.get_property_list()` for `@export`ed floats and ints, which gives a zero-maintenance tweak UI for any content Resource.
- Pair tuning with **headless balance sims** (testing-simulation.md), so changes are measured, not just felt.

## Sources
- Robert Nystrom, "Event Queue": https://gameprogrammingpatterns.com/event-queue.html
- Nystrom, "Observer": https://gameprogrammingpatterns.com/observer.html
- Nystrom, "Service Locator": https://gameprogrammingpatterns.com/service-locator.html
- Godot docs, Resources: https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html
- Godot docs, Saving games: https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html
- Godot docs, FileAccess: https://docs.godotengine.org/en/stable/classes/class_fileaccess.html
- Godot docs, DirAccess: https://docs.godotengine.org/en/stable/classes/class_diraccess.html
- Godot docs, JSON: https://docs.godotengine.org/en/stable/classes/class_json.html
- Godot docs, Performance (custom monitors): https://docs.godotengine.org/en/stable/classes/class_performance.html
- Godot docs, Feature tags / debug builds: https://docs.godotengine.org/en/stable/tutorials/export/feature_tags.html
- GDQuest, Save and Load cheat sheet (resources can embed scripts; untrusted .tres = code execution): https://www.gdquest.com/library/cheatsheet_save_systems/
- GDQuest, Saving and loading games in Godot 4: https://gdquest.com/library/save_game_godot4
- Godot Safe Resource Loader (community mitigation, if you must load .tres saves): https://github.com/derkork/godot-safe-resource-loader
