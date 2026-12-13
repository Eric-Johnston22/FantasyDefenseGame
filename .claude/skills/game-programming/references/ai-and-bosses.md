# AI: Horde Behaviors and Boss State Machines

Two very different AI problems:
1. **Horde**: hundreds of cheap enemies. Behavior is an `int` column plus a `match` in one batch loop. There are no objects or behavior trees per enemy.
2. **Bosses**: one actor with rich, authored, *readable* behavior. A hierarchical FSM driven by data (phases, attack pools, telegraphs).

## 1. Choosing an AI technique

| Technique | Strength | Use here |
|---|---|---|
| Enum FSM + `match` | Fast, explicit, debuggable, batchable | Every horde enemy, hero auto-behavior |
| Hierarchical FSM | Shared transitions (phase changes, death) handled once at the parent | Bosses |
| Weighted random choice with cooldowns | Variety without chaos, seedable | Boss attack selection, spawn variety |
| Utility AI (score each action) | Smooth priority blending | Maybe the hero's auto-cast targeting. Not needed at first |
| Behavior trees | Large reactive behavior sets for complex agents | Overkill for this game. Skip unless bosses outgrow the HFSM |
| GOAP / planners | Emergent multi-step plans | No |

## 2. Horde behaviors (batch, data-driven)
`EnemyType.behavior` selects one branch inside `Horde.step()`. Each enemy row has `estate`, `state_t`, `target_idx/target_id`.

| Enemy | Behavior | Counter it teaches |
|---|---|---|
| Goblin swarm | SEEK the nearest unit, separation plus a light boids wobble, low HP, arrives in large clusters | AoE (mages, Meteor) |
| Skeleton | SEEK. On death `REASSEMBLING` unless killed by fire or holy (combat-systems.md) | Fire runes, holy units, Holy Nova |
| Orc brute | SEEK the front line, high mass (pushes the blob), cleave | Knights or focus fire |
| Harpy | HOVER at a fixed height band in front of the army with lateral weave, ranged attack. `FLAG_FLYING` means melee can't target it | Ranged units |
| Troll | SEEK, regenerates unless burning | Fire |
| Dark cultist | Stays back, CHANNELs on a unit for N seconds. If not interrupted, that unit **converts** (removed from the warband, spawned as an enemy) | Ranged priority targeting (`target_bias`) |
| Shield wall | Advances in a **row**, `FLAG_SHIELD` blocks DIRECT projectiles from the front | Lobbed or magic, melee from behind |

```gdscript
# Inside Horde.step(dt, tick, ctx). Excerpt showing the behavior switch.
for e: int in count:
	prev[e] = pos[e]
	if estate[e] != EState.ALIVE:
		continue
	var et: EnemyType = types[type_idx[e]]
	var spd: float = et.speed * slow_mult[e] * ctx.enemy_time_scale
	match et.behavior:
		EnemyType.Behavior.SEEK:
			var goal: Vector2 = ctx.front_line_point(pos[e])     # nearest point on the army's front
			pos[e] = pos[e].move_toward(goal, spd * dt)
		EnemyType.Behavior.HOVER:
			var y_goal: float = ctx.anchor.y + et.hover_distance
			var x_goal: float = sin(float(tick + ids[e] * 17) * 0.05) * ctx.half_lane * 0.8
			pos[e] = pos[e].move_toward(Vector2(x_goal, y_goal), spd * dt)
		EnemyType.Behavior.CHANNEL:
			_step_cultist(e, et, dt, ctx)
		EnemyType.Behavior.ROW_ADVANCE:
			pos[e] = Vector2(pos[e].x, pos[e].y - spd * dt)       # holds its lane x: a wall
	state_t[e] += dt
```
`sin()` in that hover line is presentation-grade wobble on gameplay positions. It's deterministic on one binary, but a lookup table keeps it exact across platforms if that ever matters (game-loop-and-determinism.md).

### Cultist conversion (a "pressure timer" pattern)
- On entering CHANNEL, the cultist picks a unit through the warband grid (a mid-rank ranged unit is the most painful) and stores `(unit_idx, unit_id)`. It pushes a `channel_start` event so the presenter draws a visible beam.
- Every tick it re-validates the unit's id. If the unit died, it retargets or resets.
- If `state_t >= et.channel_s` it converts: `warband.kill(i)` (without death VFX) and `horde.spawn(converted_type, unit_pos)`.
- If the cultist dies first, the channel cancels. Bias ranged targeting toward channeling cultists through `target_bias`.

## 3. Boss architecture: a data-driven hierarchical FSM

```
Boss
 |- INTRO            (invulnerable, roar, camera)
 |- FIGHT  [parent: checks death, phase thresholds, enrage every tick]
 |    |- CHOOSE      (weighted pick from the current phase's attack pool)
 |    |- TELEGRAPH   (shape locked in, decal shown, audio cue)
 |    |- ACTIVE      (damage resolves against exactly the telegraphed shape)
 |    `- RECOVER     (vulnerability window)
 |- TRANSITION       (phase change: invulnerable, roar, arena change, spawns adds)
 `- DEAD
```
The **parent** state handles cross-cutting transitions *before* the child runs. That's the point of the hierarchy: "HP fell below 50%" interrupts any attack sub-state in one place.

### Data
```gdscript
class_name BossAttackDef
extends Resource
enum Shape { CIRCLE, CONE, LANE_STRIP, PROJECTILE_VOLLEY }
@export var id: StringName
@export var weight: float = 1.0
@export var cooldown_s: float = 6.0
@export var telegraph_s: float = 1.0
@export var active_s: float = 0.25
@export var recover_s: float = 1.0
@export var shape: Shape = Shape.CIRCLE
@export var radius: float = 4.0
@export var cone_deg: float = 60.0
@export var strip_width: float = 3.0
@export var damage: float = 30.0
@export var damage_type: int = 0
@export var volley_count: int = 1          # e.g. Siege Giant: 3 boulders
@export var sweep_deg_per_s: float = 0.0   # Bone Dragon breath sweep

class_name BossPhaseDef
extends Resource
@export var hp_fraction_at_most: float = 1.0   # phase applies once hp/max <= this
@export var attacks: Array[BossAttackDef] = []
@export var telegraph_mult: float = 1.0        # later phases can be snappier (with a floor)
@export var transition_s: float = 2.0
@export var spawn_adds: Array[EnemyType] = []

class_name BossDef
extends Resource
@export var id: StringName
@export var max_hp: float = 2000.0
@export var intro_s: float = 2.0
@export var enrage_after_s: float = 120.0
@export var phases: Array[BossPhaseDef] = []   # ordered by descending hp_fraction_at_most
```
(Each `class_name` goes in its own `.gd` file.)

### Brain
```gdscript
class_name BossBrain
extends RefCounted

enum Top { INTRO, FIGHT, TRANSITION, DEAD }
enum Sub { CHOOSE, TELEGRAPH, ACTIVE, RECOVER }

const MIN_TELEGRAPH_S: float = 0.6         # readability floor on phones

var def: BossDef
var rng: SeededRng
var hp: float
var top: Top = Top.INTRO
var sub: Sub = Sub.CHOOSE
var phase: int = 0
var t: float = 0.0
var fight_time: float = 0.0
var attack: BossAttackDef
var last_attack_id: StringName = &""
var locked_origin: Vector2 = Vector2.ZERO
var locked_dir: Vector2 = Vector2.DOWN
var _ready_at: Dictionary = {}             # attack id -> fight_time when usable again

func _init(p_def: BossDef, p_rng: SeededRng) -> void:
	def = p_def
	rng = p_rng
	hp = def.max_hp

func is_vulnerable() -> bool:
	return top == Top.FIGHT

func take_damage(amount: float) -> void:
	if is_vulnerable():
		hp = maxf(hp - amount, 0.0)

func step(dt: float, ctx: BossContext) -> void:
	t += dt
	match top:
		Top.INTRO:
			if t >= def.intro_s:
				_set_top(Top.FIGHT, ctx)
		Top.FIGHT:
			fight_time += dt
			# Parent-level transitions first.
			if hp <= 0.0:
				_set_top(Top.DEAD, ctx)
				return
			var p: int = _phase_for_hp()
			if p > phase:                       # phases only advance
				phase = p
				_set_top(Top.TRANSITION, ctx)
				return
			_step_fight(dt, ctx)
		Top.TRANSITION:
			if t >= def.phases[phase].transition_s:
				_set_top(Top.FIGHT, ctx)
		Top.DEAD:
			pass

func _step_fight(dt: float, ctx: BossContext) -> void:
	var ph: BossPhaseDef = def.phases[phase]
	match sub:
		Sub.CHOOSE:
			attack = _choose_attack(ph)
			if attack == null:
				return                          # everything on cooldown; idle this tick
			# Lock the shape now: the hit will match exactly what the player was shown.
			locked_origin = ctx.boss_pos
			locked_dir = (ctx.army_center - ctx.boss_pos).normalized()
			if attack.shape == BossAttackDef.Shape.CIRCLE:
				locked_origin = ctx.army_center
			_set_sub(Sub.TELEGRAPH)
			ctx.events.push_telegraph(attack, locked_origin, locked_dir, _telegraph_s(ph))
		Sub.TELEGRAPH:
			if t >= _telegraph_s(ph):
				_set_sub(Sub.ACTIVE)
				ctx.resolve_boss_attack(attack, locked_origin, locked_dir)
		Sub.ACTIVE:
			if attack.sweep_deg_per_s != 0.0:   # breath sweep keeps hitting as it rotates
				locked_dir = locked_dir.rotated(deg_to_rad(attack.sweep_deg_per_s) * dt)
				ctx.resolve_boss_attack(attack, locked_origin, locked_dir)
			if t >= attack.active_s:
				_set_sub(Sub.RECOVER)
		Sub.RECOVER:
			if t >= attack.recover_s:
				_ready_at[attack.id] = fight_time + attack.cooldown_s
				last_attack_id = attack.id
				_set_sub(Sub.CHOOSE)

func _choose_attack(ph: BossPhaseDef) -> BossAttackDef:
	var weights := PackedFloat32Array()
	weights.resize(ph.attacks.size())
	var any: bool = false
	var enraged: bool = fight_time >= def.enrage_after_s
	for i: int in ph.attacks.size():
		var a: BossAttackDef = ph.attacks[i]
		var ready: bool = fight_time >= float(_ready_at.get(a.id, 0.0)) or enraged
		var w: float = a.weight if ready else 0.0
		if a.id == last_attack_id:
			w *= 0.3                            # discourage immediate repeats
		weights[i] = w
		any = any or w > 0.0
	if not any:
		return null
	return ph.attacks[rng.pick_weighted(weights)]

func _telegraph_s(ph: BossPhaseDef) -> float:
	return maxf(attack.telegraph_s * ph.telegraph_mult, MIN_TELEGRAPH_S)

func _phase_for_hp() -> int:
	var frac: float = hp / def.max_hp
	var best: int = phase
	for i: int in def.phases.size():
		if frac <= def.phases[i].hp_fraction_at_most:
			best = maxi(best, i)
	return best

func _set_top(next: Top, ctx: BossContext) -> void:
	top = next
	t = 0.0
	sub = Sub.CHOOSE
	match next:
		Top.TRANSITION:
			ctx.events.push_boss_phase(phase)
			for et: EnemyType in def.phases[phase].spawn_adds:
				ctx.spawn_enemy(et, ctx.boss_pos)
		Top.DEAD:
			ctx.events.push_boss_dead()
		_:
			pass

func _set_sub(next: Sub) -> void:
	sub = next
	t = 0.0
```
`BossContext` is a small object the sim fills each tick: `boss_pos`, `army_center`, `events`, a `resolve_boss_attack(attack, origin, dir)` that queries the **warband grid** for the shape and pushes packets onto the unit damage queue, and `spawn_enemy`. The brain never touches nodes. The boss *presentation* (AnimationTree, decals, VFX) reacts to events, which keeps the brain unit-testable and runnable headless.

## 4. Telegraph rules (readable chaos on a phone)
- **Every damaging boss attack is telegraphed.** The decal shape *is* the hit shape, locked at telegraph start. Don't track the player after the telegraph unless the telegraph itself visibly tracks (sweep).
- At least 0.6 s on mobile (`MIN_TELEGRAPH_S`). Make early-phase telegraphs longer, and let later phases get snappier through `telegraph_mult` without going under the floor.
- Use **one dominant threat at a time.** Overlapping telegraphs are a deliberate late-phase escalation, never accidental: the CHOOSE state won't pick a second attack while one is active.
- Redundant signals: decal plus a wind-up animation plus an audio cue plus a haptic tick. Color-blind safe: shape and animation carry the meaning, color only reinforces it.
- RECOVER is the reward window. Pair it with "boss takes x1.5 damage" so players learn the rhythm.

## 5. Boss-specific notes
- **Bone Dragon (breath sweep):** CONE attack with `sweep_deg_per_s`. The telegraph draws the whole swept arc. The army escapes by steering to the side the sweep ends on, which tests the steering skill.
- **Hydra (per-head HP, regrow unless burned):** heads are a tiny SoA (`head_hp`, `head_state`, `regrow_t`, `burn_t`). A destroyed head becomes a stump that regrows after `regrow_s` **unless** the stump is burning (same rule as trolls, so players already know it). The body is vulnerable only when at most one head is up. Each head is its own targetable entry in the horde store (`FLAG_BOSS_PART`) so normal targeting just works.
- **Siege Giant (boulders, craters):** PROJECTILE_VOLLEY spawns LOBBED projectiles with known landing points (free telegraph circles). Landing creates a **crater zone**, a lane hazard that slows units inside (a static circle list checked in warband movement) and expires after N seconds.
- **Lich King (raises your dead):** keep a ring buffer of the last ~30 warband death positions (from death events). The "Raise" attack spawns skeletons at up to K of those points. That turns your losses into its army, and the counter (holy) is foreshadowed by skeleton mechanics.
- **Kraken (bridge fight):** LANE_STRIP slams (tentacle across a lane third). A phase transition can "break" a bridge section, narrowing `half_lane` for the next phase. That's an arena change through data, and the formation code already squeezes.

## 6. Testing bosses
Because `BossBrain` is pure logic with a seeded RNG, you can: (1) unit-test phase thresholds and cooldown legality, (2) run 1,000 headless fights against scripted armies to measure time-to-kill and damage dealt per attack, and (3) assert that every attack in every phase gets chosen at least once (no dead content). See testing-simulation.md.

## Sources
- Robert Nystrom, "State" (FSM, hierarchical, pushdown): https://gameprogrammingpatterns.com/state.html
- Craig Reynolds, Steering behaviors: https://www.red3d.com/cwr/steer/
- Craig Reynolds, Boids: https://www.red3d.com/cwr/boids/
- Game AI Pro (free chapters online, FSM/BT/utility overviews): https://www.gameaipro.com/
- Godot docs, AnimationTree (presentation side of boss states): https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html
