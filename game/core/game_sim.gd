class_name GameSim
extends RefCounted
## The whole run simulation. Pure data: no Nodes, scene tree, input, clocks or global randomness.
## It advances only through step(cmd) at a fixed tick, so it runs identically in the game,
## headless tests, replays and faster-than-real-time balance sims.
##
## Tick order (game-programming SKILL.md, "Canonical tick order"):
##   1 apply InputCommand        2 sideways anchor move, timeline, gates reaching the army, waves
##   3 warband + horde movement (each compacts its dead rows here, before any index is shared)
##   4-9 CombatSystem: grids, contacts, targeting, swings, (statuses: G14), resolve damage
##   10 boss / abilities (later)  12 events appended during the tick; tick += 1
##
## Defense layout (D11): the army holds a line at z = 0 in front of its keep and only moves across
## the road (X). `distance` is the run timeline in metres: gate rows reach the army when it passes
## their `row_dist`, waves appear when it passes their encounter's distance and march in down the
## middle lane (toward +Z). Coordinates: metres; ahead of the army is -Z (Godot's forward).

const TICK_RATE: int = 30
const DT: float = 1.0 / TICK_RATE

## RNG stream ids for SeededRng.derive(). Append new ones; never renumber or reuse.
const STREAM_LEVEL: int = 1
const STREAM_SPAWN: int = 2
const STREAM_GATES: int = 3
const STREAM_BOONS: int = 4
const STREAM_COMBAT: int = 5
const STREAM_ARMY: int = 6

## Content for this run (null in bare unit tests: default config, empty army).
var run: RunDef
var config: RunConfig
var run_seed: int = 0
var tick: int = 0
var events := SimEvents.new()
var warband: Warband
var gates: GateTrack
var horde: Horde
var encounters: EncounterTrack
var combat: CombatSystem
## Active rune per UnitDef.Role (null = none), set by rune gates; CombatSystem applies it to hits.
var runes_by_role: Array[RuneDef] = [null, null, null]

## Gameplay RNG streams (cosmetic randomness never comes from here).
var combat_rng: SeededRng
var boon_rng: SeededRng
var spawn_rng: SeededRng

## The anchor is the point the formation hangs off; the hero stands on it.
## Double-buffered: prev_* is the state before the last tick, for render interpolation.
var anchor_x: float = 0.0
var anchor_z: float = 0.0
var prev_anchor_x: float = 0.0
var prev_anchor_z: float = 0.0
## Current steer target in metres, from the last InputCommand.
var steer_target_x: float = 0.0
## Run timeline, metres (advances at config.run_speed). Gates are drawn at row_dist - distance ahead.
var distance: float = 0.0
var prev_distance: float = 0.0
## Ability requested on the last tick (InputCommand.NO_ABILITY if none). Consumed by the
## ability system once it exists (G16).
var ability_request: int = InputCommand.NO_ABILITY

var _steer_k: float = 0.0
var _hero_death_reported: bool = false


func _init(seed_value: int, run_def: RunDef = null) -> void:
	run = run_def
	config = run.config if run != null and run.config != null else RunConfig.new()
	run_seed = seed_value
	combat_rng = SeededRng.new(SeededRng.derive(seed_value, STREAM_COMBAT))
	boon_rng = SeededRng.new(SeededRng.derive(seed_value, STREAM_BOONS))
	spawn_rng = SeededRng.new(SeededRng.derive(seed_value, STREAM_SPAWN))
	_steer_k = 1.0 - exp(-config.steer_sharpness * DT)
	warband = Warband.new(GameSim.collect_unit_types(run), config, SeededRng.new(SeededRng.derive(seed_value, STREAM_ARMY)))
	if run != null:
		if run.hero != null:
			warband.spawn(warband.type_index(run.hero), Vector2.ZERO)
		for u: UnitDef in run.starting_units:
			for k in run.starting_units[u]:
				warband.spawn(warband.type_index(u), Vector2.ZERO)
		warband.snap_to_formation(Vector2.ZERO)
	gates = GateTrack.new(run)
	horde = Horde.new(EncounterTrack.collect_enemy_types(run), config)
	encounters = EncounterTrack.new(run)
	combat = CombatSystem.new(config, combat_rng)
	_spawn_encounters()


## Advances the simulation by exactly one tick (DT seconds) using `cmd`.
func step(cmd: InputCommand) -> void:
	assert(cmd.tick == tick, "GameSim.step: command for tick %d, sim is at tick %d" % [cmd.tick, tick])

	# 1. Input.
	steer_target_x = cmd.steer_normalized() * config.steer_limit
	ability_request = cmd.ability_id
	combat.brace = cmd.brace != 0
	if ability_request == InputCommand.ABILITY_CHARGE and combat.charge_cooldown <= 0.0:
		combat.charge_requested = true

	# 2. Anchor: the army holds its line; steering springs it across the road with a capped speed.
	#    The timeline always advances: gates slide in, waves are released (fights don't pause it).
	prev_anchor_x = anchor_x
	prev_anchor_z = anchor_z
	var max_dx: float = config.steer_max_speed * DT
	anchor_x += clampf((steer_target_x - anchor_x) * _steer_k, -max_dx, max_dx)
	anchor_x = clampf(anchor_x, -config.steer_limit, config.steer_limit)
	prev_distance = distance
	distance += run_speed_now() * DT

	# 2b. Gates: every row that reached the army applies the gate in the hero's lane (none from
	#     the middle lane).
	for row in gates.cross(prev_distance, distance, anchor_x, config.lane_half_width):
		_pass_gate(row)

	_spawn_encounters()

	# 3. Movement: units follow their formation slots; awake enemies charge their targets.
	var anchor := Vector2(anchor_x, anchor_z)
	warband.step(DT, anchor, 0.0) # holding the line: no forward march
	horde.step(DT, warband, anchor)

	# 4-9. Combat. The hero's bolts can hit the growable gates still ahead of the army.
	_set_gate_planes()
	var charges_before: int = combat.charges
	combat.step(tick, elapsed(), warband, horde, anchor, runes_by_role)
	if combat.charges != charges_before:
		events.push(&"charge", tick, {"hits": combat.last_charge_hits})
	_grow_gates()
	for g in horde.just_cleared:
		events.push(&"encounter_cleared", tick, {"encounter": g})
	horde.just_cleared.clear()
	if combat.hero_dead and not _hero_death_reported:
		_hero_death_reported = true
		events.push(&"hero_died", tick)

	# 12. End of tick.
	tick += 1


## Timeline speed, m/s: how fast gates slide toward the army.
func run_speed_now() -> float:
	return config.run_speed


## Timeline position between the previous and current tick (gate positions on screen).
func distance_at(alpha: float) -> float:
	return lerpf(prev_distance, distance, alpha)


func _spawn_encounters() -> void:
	for e in encounters.spawn_due(distance, horde, spawn_rng, config.lane_half_width, anchor_z):
		events.push(&"encounter_spawned", tick, {"encounter": e, "at_m": encounters.enc_dist[e]})


## Anchor position between the previous and current tick. alpha in [0, 1] comes from SimDriver.
func anchor_at(alpha: float) -> Vector3:
	return Vector3(lerpf(prev_anchor_x, anchor_x, alpha), 0.0, lerpf(prev_anchor_z, anchor_z, alpha))


## Seconds of simulated time so far.
func elapsed() -> float:
	return tick * DT


## SHA-256 over everything that defines the sim state. Two sims with equal hashes are in the
## same state. Used by determinism, replay and golden-seed tests; extend it as systems are added.
func state_hash() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(PackedInt64Array([run_seed, tick, combat_rng.state, boon_rng.state, spawn_rng.state, ability_request]).to_byte_array())
	ctx.update(PackedFloat64Array([anchor_x, anchor_z, prev_anchor_x, prev_anchor_z, steer_target_x, distance]).to_byte_array())
	ctx.update(warband.hash_bytes())
	ctx.update(gates.hash_bytes())
	ctx.update(horde.hash_bytes())
	ctx.update(encounters.hash_bytes())
	ctx.update(combat.hash_bytes())
	var rune_ids := PackedStringArray()
	for r in runes_by_role:
		rune_ids.append(String(r.id) if r != null else "")
	ctx.update(",".join(rune_ids).to_utf8_buffer())
	return ctx.finish().hex_encode()



## Applies one gate to the army at the anchor. Public so debug tools and tests can trigger gates.
func apply_gate(g: GateDef) -> void:
	if g == null:
		return
	var at := Vector2(anchor_x, anchor_z)
	var t: int = warband.type_index(g.unit) if g.unit != null else -1
	match g.op:
		GateDef.Op.ADD:
			if t >= 0:
				warband.add_units(t, roundi(g.amount), at)
		GateDef.Op.SUBTRACT:
			warband.remove_units(roundi(g.amount), t)
		GateDef.Op.MULTIPLY:
			warband.multiply(t, g.amount, at)
		GateDef.Op.PROMOTE:
			if t >= 0 and g.unit.promotes_to != null:
				warband.promote(t, warband.type_index(g.unit.promotes_to), g.unit.promote_ratio)
		GateDef.Op.RUNE:
			if g.rune != null:
				runes_by_role[g.rune.applies_to_role] = g.rune


## Lists every gate ahead of the army that a bolt could still grow as a plane for Projectiles.
func _set_gate_planes() -> void:
	var p := combat.projectiles
	p.clear_gate_planes()
	for row in range(gates.next_row, gates.rows.size()):
		var ahead: float = gates.row_dist[row] - distance
		if ahead > config.view_ahead_m + 10.0:
			break
		for side in [GateTrack.LEFT, GateTrack.RIGHT]:
			if gates.growable(row, side):
				p.add_gate_plane(gates.row_z(row, distance, anchor_z), gates.row_z(row, prev_distance, anchor_z),
					GateTrack.lane_range(side, config.lane_half_width), row * 2 + side)


func _grow_gates() -> void:
	for gi in combat.projectiles.gate_hits:
		var r: int = gates.add_hit(gi, config.gate_hits_per_point, config.gate_growth_mult, config.gate_growth_min)
		if r == GateTrack.HIT_GREW:
			events.push(&"gate_grew", tick, {"row": gi >> 1, "side": gi & 1})
		elif r == GateTrack.HIT_FLIPPED:
			events.push(&"gate_flipped", tick, {"row": gi >> 1, "side": gi & 1})


func _pass_gate(row: int) -> void:
	var side: int = gates.chosen[row]
	if side == GateTrack.MISSED:
		events.push(&"gate_missed", tick, {"row": row})
		return
	var g: GateDef = gates.gate(row, side)
	var before: int = warband.army_count()
	apply_gate(g)
	events.push(&"gate_passed", tick, {
		"row": row, "side": side, "label": g.display_text() if g != null else "",
		"op": g.op if g != null else -1, "army_before": before, "army_after": warband.army_count(),
	})


# --- Debug tools (G09) ---------------------------------------------------------------------------
# They change state outside InputCommands, so a run that used them no longer matches its CommandLog
# (`debug_used` says so). They never draw from the gameplay RNG streams.

## Any debug command changed this run.
var debug_used: bool = false
var _debug_groups: int = 0


## Spawns `n` enemies of type `enemy_id` as a blob `ahead_m` in front of the hero. Returns the
## number spawned (0 if the run has no such enemy type).
func debug_spawn(enemy_id: StringName, n: int, ahead_m: float = 30.0) -> int:
	var t: int = -1
	for k in horde.types.size():
		if horde.types[k].id == enemy_id:
			t = k
	if t < 0 or n <= 0:
		return 0
	n = mini(n, Horde.CAPACITY - horde.count)
	var types := PackedInt32Array()
	for k in n:
		types.append(t)
	var grp: int = encounters.encounters.size() + _debug_groups # past the authored encounters
	_debug_groups += 1
	EncounterTrack.spawn_blob(types, Vector2(anchor_x, anchor_z - ahead_m), grp, horde, SeededRng.new(tick + 1),
		config.lane_half_width)
	debug_used = true
	return n


## Kills every enemy on the road (counts as kills; their encounters report cleared).
func debug_clear_enemies() -> int:
	var n: int = 0
	for i in horde.count:
		if horde.ustate[i] != Horde.UState.DYING:
			horde.kill(i)
			n += 1
	combat.enemies_killed += n
	debug_used = true
	return n


## Moves the timeline to the start of segment `seg` (0-based). Forward only: gates and encounters
## in between are skipped (not applied), enemies and arrows on the road are removed.
func debug_jump_to_segment(seg: int) -> bool:
	if seg < 0 or seg >= gates.segment_start.size() - 1:
		return false
	return debug_jump_to(gates.segment_start[seg])


func debug_jump_to(dist: float) -> bool:
	var delta: float = dist - distance
	if delta <= 0.0:
		return false
	distance = dist
	prev_distance = dist
	horde.clear()
	combat.projectiles.clear()
	combat.enemies_on_army = 0
	gates.cross(dist, dist, anchor_x, config.lane_half_width) # marks the rows behind as missed
	encounters.skip_before(dist)
	_spawn_encounters()
	debug_used = true
	return true


## Every unit type a run can field, in a stable order: hero, starting units, then any type a gate
## can add or promote into. The warband's per-type tables (and the presenter's meshes) use this order.
static func collect_unit_types(run_def: RunDef) -> Array[UnitDef]:
	var out: Array[UnitDef] = []
	if run_def == null:
		return out
	var add := func(u: UnitDef) -> void:
		while u != null and not out.has(u):
			out.append(u)
			u = u.promotes_to
	add.call(run_def.hero)
	for u: UnitDef in run_def.starting_units:
		add.call(u)
	for s in run_def.segments:
		for r in s.gate_rows:
			for g: GateDef in [r.left, r.right]:
				if g != null:
					add.call(g.unit)
					if g.flip_to != null:
						add.call(g.flip_to.unit)
	return out
