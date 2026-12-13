# Combat Systems: Damage, Resistances, Status Effects, Modifiers, Boons, Abilities

Design goals from the brief: **counter-driven enemies** (fire and holy against skeletons, fire against trolls, ranged against harpies, AoE against goblins, lobbed against shield walls), meaningful gates and boons, and readable chaos. The code below follows the SoA layout (data-oriented-crowds.md) for the crowd and horde. Node actors (hero, boss) reuse the same pipeline through a thin adapter.

## 1. Damage types and resistances
```gdscript
class_name DamageType
enum { PHYSICAL, FIRE, FROST, HOLY, ARCANE, COUNT }
```
(Declare enums in a tiny `class_name` script so every system shares them. Use `DamageType.FIRE`.)

- Store resistances as **multipliers per damage type** on each `EnemyType`: `@export var damage_taken: PackedFloat32Array = [1, 1, 1, 1, 1]`. Here 1.0 is normal, 0.5 resists, 1.5 is weak and 0 is immune. Multipliers read clearly in the bestiary ("Weak to Fire") and combine predictably.
- Use **armor** (flat reduction) only for PHYSICAL, with a floor so chip damage still lands: `max(amount - armor, amount * 0.2)`. Flat armor makes many weak hits (militia) bad against brutes and few big hits (knights) good. That's a counter the player can learn.
- **Mechanic flags** encode special rules: `REASSEMBLES` (skeletons), `REGENERATES` (trolls), `FLYING`, `SHIELD_FRONT`, `CONVERTS`. Write the rule once in the pipeline and enable it per type with data.

## 2. The damage pipeline
All damage, whether melee, projectile, AoE, damage over time or boss attacks, goes through **one queue and one resolve function**, in a fixed order. That gives determinism, one place to add rules, and one place to log for balance analysis.

**Order of stages (document it and never reorder casually):**
1. **Source amount**: the attacker type's cached stat (already includes boons, see section 4).
2. **Conversion and added damage**: runes such as "+Fire to arrows" push an *extra* FIRE packet, or convert part of the damage.
3. **Target multipliers**: `damage_taken[dtype]`, then armor (PHYSICAL only), then temporary vulnerability or protection (Shield Wall).
4. **Apply**: subtract HP and record `last_dtype` (needed by the reassemble rule).
5. **Death and mechanic rules**: reassemble or die, plus on-kill triggers.
6. **On-hit statuses**: burn and slow from the packet's status payload.
7. **Events**: append to the presentation event queue (hit numbers are aggregated per target per frame).

Tick phase order inside `GameSim.step()`:
`input -> anchor/hero move -> warband/horde move -> grid rebuild -> contacts -> targeting -> attacks & projectiles push damage -> statuses push DoT -> resolve damage -> boss/ability logic -> compaction (swap-remove dead) -> events`.
Removal happens **only** in compaction, so every index stays valid for the whole tick.

```gdscript
class_name DamageQueue
extends RefCounted
## Batched damage packets for one tick. Fixed capacity, no allocation.

const CAPACITY: int = 4096
const SRC_MELEE: int = 0
const SRC_PROJECTILE: int = 1
const SRC_ABILITY: int = 2
const SRC_DOT: int = 3

var count: int = 0
var target := PackedInt32Array()
var target_id := PackedInt32Array()
var amount := PackedFloat32Array()
var dtype := PackedByteArray()
var src := PackedByteArray()
var burn_dps := PackedFloat32Array()    # status payload, 0 = none
var slow_mult := PackedFloat32Array()   # 1 = none

func _init() -> void:
	target.resize(CAPACITY)
	target_id.resize(CAPACITY)
	amount.resize(CAPACITY)
	dtype.resize(CAPACITY)
	src.resize(CAPACITY)
	burn_dps.resize(CAPACITY)
	slow_mult.resize(CAPACITY)

func push(e: int, e_id: int, amt: float, d_type: int, source: int,
		p_burn_dps: float = 0.0, p_slow: float = 1.0) -> void:
	if count >= CAPACITY:
		push_warning("DamageQueue full")   # raise CAPACITY; never silently in release
		return
	target[count] = e
	target_id[count] = e_id
	amount[count] = amt
	dtype[count] = d_type
	src[count] = source
	burn_dps[count] = p_burn_dps
	slow_mult[count] = p_slow
	count += 1
```

```gdscript
class_name CombatResolver
extends RefCounted

const BURN_DURATION: float = 3.0
const SLOW_DURATION: float = 2.0

func resolve(dq: DamageQueue, h: Horde, ev: SimEvents) -> void:
	for k: int in dq.count:
		var e: int = dq.target[k]
		if e >= h.count or h.ids[e] != dq.target_id[k]:
			continue                                   # stale reference
		var st: int = h.estate[e]
		if st == Horde.EState.DYING:
			continue
		var et: EnemyType = h.types[h.type_idx[e]]
		var d_type: int = dq.dtype[k]
		# A pile of bones is only vulnerable to the counters.
		if st == Horde.EState.REASSEMBLING:
			if d_type == DamageType.FIRE or d_type == DamageType.HOLY:
				_die(h, e, ev)
			continue
		var amt: float = dq.amount[k] * et.damage_taken[d_type] * h.taken_mult[e]
		if d_type == DamageType.PHYSICAL:
			amt = maxf(amt - et.armor, amt * 0.2)
		h.hp[e] -= amt
		h.last_dtype[e] = d_type
		ev.push_hit(e, amt, d_type)
		if dq.burn_dps[k] > 0.0:
			apply_burn(h, e, dq.burn_dps[k], BURN_DURATION)
		if dq.slow_mult[k] < 1.0:
			apply_slow(h, e, dq.slow_mult[k], SLOW_DURATION)
		if h.hp[e] <= 0.0:
			_on_lethal(h, e, et, d_type, ev)
	dq.count = 0

func _on_lethal(h: Horde, e: int, et: EnemyType, d_type: int, ev: SimEvents) -> void:
	var countered: bool = d_type == DamageType.FIRE or d_type == DamageType.HOLY
	if et.flags & EnemyType.REASSEMBLES and not countered and h.revives_left[e] > 0:
		h.estate[e] = Horde.EState.REASSEMBLING
		h.state_t[e] = 0.0
		h.hp[e] = 0.0
		h.revives_left[e] -= 1
		ev.push_reassemble_start(e)
		return
	_die(h, e, ev)

func _die(h: Horde, e: int, ev: SimEvents) -> void:
	h.estate[e] = Horde.EState.DYING
	h.state_t[e] = 0.0
	ev.push_death(e, h.type_idx[e], h.pos[e])     # boons with on-kill triggers read these
```

## 3. Status effects (SoA columns, explicit stacking rules)
With hundreds of enemies, don't give each one an `Array[StatusEffect]` of objects. Give each status **its own columns** (`burn_t`, `burn_dps`, `slow_t`, `slow_mult`). There are few status types and they're known at design time, so columns are fast, deterministic and easy to show in the debug overlay.

Choose one **stacking policy per status** and write it down:

| Policy | Rule | Use for |
|---|---|---|
| Refresh, strongest wins | `t = max(t, new_t)`, `v = max(v, new_v)` | Burn and slow (readable, no runaway) |
| Stacks (capped) | `stacks = min(stacks + 1, cap)` and value scales with stacks | "Bleed x5" style boons |
| Independent instances | A list per target | Avoid in the crowd sim. Bosses only |
| Unique (non-stacking) | Ignore while active | Stuns, "Time Slow" (prevents perma-lock) |

```gdscript
func apply_burn(h: Horde, e: int, dps: float, duration: float) -> void:
	h.burn_t[e] = maxf(h.burn_t[e], duration)
	h.burn_dps[e] = maxf(h.burn_dps[e], dps)

func apply_slow(h: Horde, e: int, mult: float, duration: float) -> void:
	h.slow_t[e] = maxf(h.slow_t[e], duration)
	h.slow_mult[e] = minf(h.slow_mult[e], mult)    # lower = slower; strongest wins

## Called once per tick before resolve(): DoT pushes packets, regen and timers tick down.
func tick_statuses(h: Horde, dq: DamageQueue, dt: float) -> void:
	for e: int in h.count:
		var st: int = h.estate[e]
		if st == Horde.EState.DYING:
			continue
		if st == Horde.EState.REASSEMBLING:
			h.state_t[e] += dt
			if h.burn_t[e] > 0.0:                         # burning bones never get up
				dq.push(e, h.ids[e], 0.0, DamageType.FIRE, DamageQueue.SRC_DOT)
			elif h.state_t[e] >= h.types[h.type_idx[e]].reassemble_s:
				h.estate[e] = Horde.EState.ALIVE
				h.hp[e] = h.types[h.type_idx[e]].max_hp * 0.5
			continue
		var burning: bool = h.burn_t[e] > 0.0
		if burning:
			h.burn_t[e] -= dt
			dq.push(e, h.ids[e], h.burn_dps[e] * dt, DamageType.FIRE, DamageQueue.SRC_DOT)
			if h.burn_t[e] <= 0.0:
				h.burn_dps[e] = 0.0
		if h.slow_t[e] > 0.0:
			h.slow_t[e] -= dt
			if h.slow_t[e] <= 0.0:
				h.slow_mult[e] = 1.0
		# Troll regeneration is suppressed while burning: the counter is visible and learnable.
		var regen: float = h.types[h.type_idx[e]].regen_per_s
		if regen > 0.0 and not burning:
			h.hp[e] = minf(h.hp[e] + regen * dt, h.types[h.type_idx[e]].max_hp)
```
DoT packets per tick per burning enemy are fine (hundreds of pushes). If burn numbers spam the screen, the presenter aggregates DoT per target per 0.5 s. Movement code multiplies enemy speed by `slow_mult[e]` and by the global `enemy_time_scale` (used by Time Slow).

## 4. Stat modifiers: flat, "increased" (additive %) and "more" (multiplicative)
A proven convention (popularized by Path of Exile):
- **Flat** adds to the base (`+3 damage`).
- **Increased/reduced** percentages are **summed** into one multiplier: two "+20% increased" give x1.4.
- **More/less** percentages each multiply separately: two "+20% more" give 1.2 x 1.2 = x1.44.
- Final value is `(base + sum_flat) * (1 + sum_increased) * product(1 + more_i)`, then clamp.

Why it matters for balance: additive "increased" bonuses have built-in diminishing returns as they pile up, while "more" bonuses compound. Make common boons and Armory upgrades **increased**, and reserve **more** for rare or legendary boons and hero abilities, so stacking can't explode. Show the right word in the UI. Players learn it.

```gdscript
class_name StatModifier
extends Resource
enum Op { FLAT, INCREASED, MORE, OVERRIDE }
@export var stat: StringName            # &"damage", &"attack_interval", &"max_hp", &"range"
@export var op: Op = Op.INCREASED
@export var value: float = 0.1          # 0.1 = +10% for INCREASED/MORE
@export var scope: StringName = &"all"  # &"all", &"role:ranged", &"type:archer"
var source_id: int = 0                  # set at runtime: which boon/ability added it
var expires_tick: int = -1              # -1 = permanent
```

```gdscript
class_name StatBlock
extends RefCounted
## One stat with modifier stacking and a dirty flag. Cheap to read, recomputed only on change.

var base: float
var min_value: float
var max_value: float
var _mods: Array[StatModifier] = []
var _cached: float = 0.0
var _dirty: bool = true

func _init(p_base: float, p_min: float = 0.0, p_max: float = INF) -> void:
	base = p_base
	min_value = p_min
	max_value = p_max

func add(m: StatModifier) -> void:
	_mods.append(m)
	_dirty = true

func remove_source(source_id: int) -> void:
	for i: int in range(_mods.size() - 1, -1, -1):
		if _mods[i].source_id == source_id:
			_mods.remove_at(i)
			_dirty = true

func value() -> float:
	if _dirty:
		_recompute()
	return _cached

func _recompute() -> void:
	var flat: float = 0.0
	var inc: float = 0.0
	var more: float = 1.0
	var override_set: bool = false
	var override_v: float = 0.0
	for m: StatModifier in _mods:
		match m.op:
			StatModifier.Op.FLAT:
				flat += m.value
			StatModifier.Op.INCREASED:
				inc += m.value
			StatModifier.Op.MORE:
				more *= 1.0 + m.value
			StatModifier.Op.OVERRIDE:
				override_set = true
				override_v = m.value
	var v: float = override_v if override_set else (base + flat) * maxf(1.0 + inc, 0.0) * more
	_cached = clampf(v, min_value, max_value)
	_dirty = false
```

### Stats live on **types**, not on units
`ArmyStats` holds one `StatBlock` per (unit type, stat). A boon scoped `role:ranged` is added to the blocks of every ranged type. After any change, copy the values into flat per-type caches that the hot loop reads:
```gdscript
var type_damage := PackedFloat32Array()        # indexed by type
var type_interval_ticks := PackedInt32Array()
var type_range := PackedFloat32Array()

func refresh_caches() -> void:                 # call only when a modifier changed (dirty)
	for t: int in types.size():
		type_damage[t] = blocks[t][&"damage"].value()
		type_interval_ticks[t] = maxi(1, roundi(blocks[t][&"attack_interval"].value() * SimDriver.TICK_RATE))
		type_range[t] = blocks[t][&"range"].value()
```
(`blocks` is `Array[Dictionary]`, or typed `Dictionary[StringName, StatBlock]` on Godot 4.4+.)
Per-unit variation (veterancy, promotion) should be a small multiplier column, not a per-unit modifier list.

**Percentage-of-cooldown stats:** express attack *speed* as an INCREASED modifier on attacks per second, then invert it into an interval. Stacking "+% attack speed" on an *interval* compounds strangely.

## 5. Boons and upgrades
A boon is **data plus a small, closed set of trigger and effect kinds**. Don't write one script per boon unless a boon truly can't be expressed as data.

```gdscript
class_name BoonDef
extends Resource
enum Trigger { NONE, ON_GATE_PASS, ON_KILL, ON_ABILITY_CAST, EVERY_N_SECONDS, ON_BOSS_PHASE }
enum Effect { NONE, SPAWN_UNITS, HEAL_ARMY_PCT, APPLY_STATUS_AOE, ADD_RUNE }

@export var id: StringName
@export var title: String
@export_multiline var description: String     # use {value} placeholders filled from data
@export var rarity: int = 0                    # 0 common .. 3 legendary
@export var weight: float = 1.0
@export var tags: PackedStringArray            # "ranged", "fire", "holy", "economy"
@export var requires_tags: PackedStringArray   # offered only if the army has these tags
@export var excludes: Array[StringName] = []
@export var max_stacks: int = 1
@export var modifiers: Array[StatModifier] = []
@export var trigger: Trigger = Trigger.NONE
@export var trigger_param: float = 0.0         # e.g. N seconds, or kill-count threshold
@export var effect: Effect = Effect.NONE
@export var effect_param: float = 0.0
@export var effect_type: UnitType              # for SPAWN_UNITS
@export var custom_handler: Script             # escape hatch for the rare unique boon
```

Offer generation (checkpoint boon choice, 1 of 3):
1. Filter: not at `max_stacks`, `requires_tags` satisfied by the current army or loadout, not excluded by owned boons.
2. Weight: `weight * rarity_weight[rarity] * synergy`, where `synergy` is about 1.5 if the boon's tags match the army's dominant role. That helps builds form without forcing them.
3. Pick 3 **without replacement** using the run's seeded `boon_rng`, so daily runs offer everyone the same boons.
4. Guarantee rule: at least one option is "safe" (general power), so a bad roll doesn't brick a run.

Trigger dispatch: the sim keeps `listeners: Array[Array]` indexed by `Trigger`. When `ON_KILL` events are drained at the end of a tick, each listening boon runs its effect. Per-kill triggers must be **cheap and batched**: process the kill list once per tick, not one callback per death.

## 6. Hero abilities with cooldowns
```gdscript
class_name AbilityDef
extends Resource
enum Targeting { SELF, DENSEST_ENEMY_CLUSTER, LANE_AHEAD }
@export var id: StringName
@export var cooldown_s: float = 12.0
@export var cast_time_s: float = 0.3          # wind-up: the telegraph for the player's own spell
@export var targeting: Targeting = Targeting.DENSEST_ENEMY_CLUSTER
@export var radius: float = 4.0
@export var damage: float = 40.0
@export var damage_type: int = DamageType.FIRE
@export var burn_dps: float = 0.0
@export var duration_s: float = 0.0           # Time Slow, Shield Wall
@export var modifiers: Array[StatModifier] = [] # temporary buffs, e.g. Shield Wall -50% damage taken
```

Runtime state per hero slot: `ready_tick`, `casting_until_tick`, `pending_target: Vector2`.
- **Input to command to validation**: the button press becomes `InputCommand.ability_id`. The sim checks `tick >= ready_tick`, then sets `ready_tick = tick + cooldown_ticks` and resolves after the cast time. UI reads `(ready_tick - tick) / cooldown_ticks` for the radial fill, through events or a read-only query, never by owning the timer itself.
- **Meteor**: lobbed projectile to `grid.densest_point()`, AoE FIRE plus burn. **Time Slow**: set `enemy_time_scale = 0.4` until the expiry tick (Unique policy). **Shield Wall**: add a `damage_taken` MORE -50% modifier with `source_id` and `expires_tick`. **Holy Nova**: radius query on the horde for HOLY damage, plus a heal on the warband.
- Timed modifiers expire in one sweep per tick (`remove_source` when `tick >= expires_tick`), then caches refresh.
- **Cooldown reduction** should be INCREASED on "cooldown recovery rate" (divide the cooldown by `1 + sum`). Never subtract percentages from the cooldown directly, because it can reach 0.

## 7. Enemy damage to the warband
The same pipeline runs in reverse: enemies push packets onto a `unit_dq`, and the warband resolver applies army-wide `damage_taken` (Shield Wall), deaths and events. Goblin swarms deal small hits to the front rank only (contacts). Brutes deal cleave, a small radius query around their target. The Bone Dragon's breath is a cone query: radius query, then `dir.dot(to_unit.normalized()) > cos(half_angle)`.

## Sources
- Path of Exile wiki, "Increase" (increased vs more): https://pathofexile.gamepedia.com/Increase
- poedb, Stat page (worked increased/more example): https://poedb.tw/kr/Stat
- Maxroll, PoE 2 damage scaling guide: https://maxroll.gg/poe2/getting-started/damage-scaling
- Robert Nystrom, "Type Object": https://gameprogrammingpatterns.com/type-object.html
- Nystrom, "Dirty Flag": https://gameprogrammingpatterns.com/dirty-flag.html
- Nystrom, "Event Queue": https://gameprogrammingpatterns.com/event-queue.html
- Nystrom, "Command": https://gameprogrammingpatterns.com/command.html
- Godot docs, Resources: https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html
- Godot docs, GDScript static typing (typed arrays/dictionaries): https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html
