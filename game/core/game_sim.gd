class_name GameSim
extends RefCounted
## The whole run simulation. Pure data: no Nodes, scene tree, input, clocks or global randomness.
## It advances only through step(cmd) at a fixed tick, so it runs identically in the game,
## headless tests, replays and faster-than-real-time balance sims.
##
## Tick order (game-programming SKILL.md, "Canonical tick order"):
##   1 apply InputCommand        2 anchor move (+ gate crossings, G10)
##   3-11 crowd, grids, contacts, targeting, attacks, status, damage, boss, compaction (later tasks)
##   12 events appended during the tick; tick += 1
##
## Coordinates: metres; the warband runs toward -Z (Godot's forward); X is across the lane.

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
## Active rune per UnitDef.Role (null = none), set by rune gates. Combat reads it from G12.
var runes_by_role: Array[RuneDef] = [null, null, null]

## Gameplay RNG streams (cosmetic randomness never comes from here).
var combat_rng: SeededRng
var boon_rng: SeededRng

## The anchor is the point the formation hangs off; the hero stands on it.
## Double-buffered: prev_* is the state before the last tick, for render interpolation.
var anchor_x: float = 0.0
var anchor_z: float = 0.0
var prev_anchor_x: float = 0.0
var prev_anchor_z: float = 0.0
## Current steer target in metres, from the last InputCommand.
var steer_target_x: float = 0.0
## Metres run since the start.
var distance: float = 0.0
## Ability requested on the last tick (InputCommand.NO_ABILITY if none). Consumed by the
## ability system once it exists (G16).
var ability_request: int = InputCommand.NO_ABILITY

var _steer_k: float = 0.0


func _init(seed_value: int, run_def: RunDef = null) -> void:
	run = run_def
	config = run.config if run != null and run.config != null else RunConfig.new()
	run_seed = seed_value
	combat_rng = SeededRng.new(SeededRng.derive(seed_value, STREAM_COMBAT))
	boon_rng = SeededRng.new(SeededRng.derive(seed_value, STREAM_BOONS))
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


## Advances the simulation by exactly one tick (DT seconds) using `cmd`.
func step(cmd: InputCommand) -> void:
	assert(cmd.tick == tick, "GameSim.step: command for tick %d, sim is at tick %d" % [cmd.tick, tick])

	# 1. Input.
	steer_target_x = cmd.steer_normalized() * config.steer_limit
	ability_request = cmd.ability_id

	# 2. Anchor: spring toward the steer target with a capped sideways speed; constant forward run.
	prev_anchor_x = anchor_x
	prev_anchor_z = anchor_z
	var max_dx: float = config.steer_max_speed * DT
	anchor_x += clampf((steer_target_x - anchor_x) * _steer_k, -max_dx, max_dx)
	anchor_x = clampf(anchor_x, -config.steer_limit, config.steer_limit)
	anchor_z -= config.run_speed * DT
	var prev_distance: float = distance
	distance += config.run_speed * DT

	# 2b. Gates: archers shoot the cursed gate in the hero's lane (interim, G12 replaces), then
	#     every row passed this tick applies the gate on the hero's side to the whole army.
	_shoot_cursed_gates()
	for row in gates.cross(prev_distance, distance, anchor_x):
		_pass_gate(row)

	# 3. Crowd: units follow their formation slots around the anchor.
	warband.step(DT, Vector2(anchor_x, anchor_z), config.run_speed)

	# 12. End of tick.
	tick += 1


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
	ctx.update(PackedInt64Array([run_seed, tick, combat_rng.state, boon_rng.state, ability_request]).to_byte_array())
	ctx.update(PackedFloat64Array([anchor_x, anchor_z, prev_anchor_x, prev_anchor_z, steer_target_x, distance]).to_byte_array())
	ctx.update(warband.hash_bytes())
	ctx.update(gates.hash_bytes())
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


## Damage per second of every living ranged unit, and their longest reach.
func ranged_dps() -> Vector2:
	var dps: float = 0.0
	var reach: float = 0.0
	for i in warband.count:
		if warband.ustate[i] != Warband.UState.ALIVE:
			continue
		var u: UnitDef = warband.types[warband.type_idx[i]]
		if u.role == UnitDef.Role.RANGED:
			dps += u.damage * u.attacks_per_sec
			reach = maxf(reach, u.attack_range)
	return Vector2(dps, reach)


func _shoot_cursed_gates() -> void:
	var r := ranged_dps()
	var flipped_row: int = gates.shoot_cursed(distance, anchor_x, r.x * DT, r.y)
	if flipped_row >= 0:
		events.push(&"gate_flipped", tick, {"row": flipped_row, "side": GateTrack.side_of(anchor_x)})


func _pass_gate(row: int) -> void:
	var side: int = gates.chosen[row]
	var g: GateDef = gates.gate(row, side)
	var before: int = warband.army_count()
	apply_gate(g)
	events.push(&"gate_passed", tick, {
		"row": row, "side": side, "label": g.display_text() if g != null else "",
		"op": g.op if g != null else -1, "army_before": before, "army_after": warband.army_count(),
	})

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
