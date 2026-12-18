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
##
## Siege runs (RunDef.is_siege(), docs/siege-design.md, D13) take a different step: a WaveDirector
## runs draft -> wave -> draft, waves spawn in their lanes and go for the Fortress's standing ring,
## and the army holds its line in front of that ring (falling back when it breaks). No timeline.

const TICK_RATE: int = 30
const DT: float = 1.0 / TICK_RATE

## RNG stream ids for SeededRng.derive(). Append new ones; never renumber or reuse.
const STREAM_LEVEL: int = 1
const STREAM_SPAWN: int = 2
const STREAM_GATES: int = 3
const STREAM_BOONS: int = 4
const STREAM_COMBAT: int = 5
const STREAM_ARMY: int = 6
const STREAM_CARDS: int = 7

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
## Balance metrics (G25): damage by source and target, wall damage, waves. Never read by the sim.
var metrics: SimMetrics
## Siege only (null in a runner run).
var fortress: Fortress
var director: WaveDirector
var card_rng: SeededRng
var defense: WallDefense
## The vanguard: the army outside the walls (docs/siege-design.md). It holds until it is wiped out
## or sounds the retreat; then the siege is towers, walls and (at the keep) the hero.
enum Vanguard { HOLDING, RETREATING, GARRISONED, LOST }
var vanguard: int = Vanguard.HOLDING
var glory: int = 0
var orders_used: int = 0
var garrisoned: int = 0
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
	metrics = SimMetrics.new(warband.types, horde.types)
	metrics.timeline = events.history
	combat.metrics = metrics
	if run != null and run.is_siege():
		_start_siege(seed_value)
	_spawn_encounters()


func _start_siege(seed_value: int) -> void:
	fortress = Fortress.new(config)
	director = WaveDirector.new(run)
	card_rng = SeededRng.new(SeededRng.derive(seed_value, STREAM_CARDS))
	combat.enemy_acquire = config.enemy_block_range
	combat.hero_gun_range = config.siege_hero_gun_range
	combat.hero_aims = true
	combat.hero_gun_on = false # the hero holds fire until the horde breaks through to the keep
	# One wide road: the army's line spreads across it as the army grows.
	warband.wide_cols = floori((config.lane_half_width * 2.0 - 1.0) / config.formation_spacing)
	warband.line_rows = config.siege_line_rows
	horde.wall_z = fortress.standing_z()
	horde.speed_mult = config.march_speed_mult
	horde.wall_depth = Fortress.WALL_DEPTH
	horde.climb_time = config.climb_time_s
	horde.hook_reach = config.hook_reach_m
	horde.hook_time = config.hook_climb_s
	defense = WallDefense.new(config)
	warband.snap_to_formation(Vector2(anchor_x, anchor_z)) # lay out the line (formation_depth)
	anchor_z = fortress.army_line_z(warband.formation_depth)
	warband.hero_offset = Vector2(0.0, fortress.hero_post_z() - anchor_z)
	prev_anchor_z = anchor_z
	defense.populate(warband, fortress, _unit_type(&"militia"), _unit_type(&"archer"))
	_set_wall_zones()
	warband.snap_to_formation(Vector2(anchor_x, anchor_z))
	director.deal(card_rng, fortress.free_spots(), orders_open())
	events.push(&"card_offer", tick, {"wave": director.wave})


## Advances the simulation by exactly one tick (DT seconds) using `cmd`.
func step(cmd: InputCommand) -> void:
	assert(cmd.tick == tick, "GameSim.step: command for tick %d, sim is at tick %d" % [cmd.tick, tick])

	# 1. Input.
	steer_target_x = cmd.steer_normalized() * config.steer_limit
	ability_request = cmd.ability_id
	combat.brace = cmd.brace != 0
	if ability_request == InputCommand.ABILITY_CHARGE and combat.charge_cooldown <= 0.0:
		combat.charge_requested = true
	elif ability_request == InputCommand.ABILITY_BRACE:
		combat.brace_requested = true
	elif ability_request == InputCommand.ABILITY_VOLLEY:
		combat.volley_requested = true
	if director != null:
		if vanguard != Vanguard.HOLDING: # Brace and Charge are the vanguard's; Volley stays
			combat.charge_requested = false
			combat.brace_requested = false
		metrics.wave = director.wave
		_meter_abilities()
		if ability_request == InputCommand.ABILITY_RETREAT:
			_sound_retreat()
		_siege_step(cmd)
		tick += 1
		return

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


## Timeline speed, m/s: how fast gates slide toward the army (0 in a siege: there is no road to run).
func run_speed_now() -> float:
	return 0.0 if director != null else config.run_speed


# --- Siege (D13) ---------------------------------------------------------------------------------

func _siege_step(cmd: InputCommand) -> void:
	var f := fortress
	var d := director
	# 2. Anchor: no steering (autochess: the army holds the middle of the road). Along Z it holds
	#    the line in front of the standing ring (walking back when a ring falls).
	prev_anchor_x = anchor_x
	prev_anchor_z = anchor_z
	anchor_x = 0.0
	var line_z: float = f.army_line_z(warband.formation_depth)
	if vanguard == Vanguard.RETREATING: # back through the gate, to just behind the standing wall
		line_z = f.standing_z() + Fortress.WALL_DEPTH + 1.5
	anchor_z = move_toward(anchor_z, line_z, config.fall_back_speed * DT)
	warband.hero_offset = Vector2(0.0, f.hero_post_z() - anchor_z) # the hero stays on the keep
	var at_keep: bool = f.ring >= f.ring_z.size() - 1
	if at_keep and not combat.hero_gun_on:
		events.push(&"hero_joins", tick)
	combat.hero_gun_on = at_keep

	# 2b. Draft and waves.
	match d.phase:
		WaveDirector.Phase.BUILD:
			if cmd.is_pick():
				_pick_card(cmd.build_slot(), cmd.build_spot())
		WaveDirector.Phase.PREP: # short pause before the wave; READY starts it now
			d.t += DT
			if d.t >= config.build_prep_s or cmd.is_ready():
				_begin_wave()
		WaveDirector.Phase.FIGHT:
			d.t += DT
			for k in d.due_parts():
				_spawn_part(k)
		_:
			return # WON / LOST: the siege is over, the field freezes

	# 3. Movement. The wall defence sets the defenders' posts first.
	var anchor := Vector2(anchor_x, anchor_z)
	_set_wall_zones()
	defense.update(tick, f, warband, horde)
	warband.step(DT, anchor, 0.0)
	horde.step(DT, warband, anchor)

	# 4-9. Combat, with towers and the wall.
	if tick % 15 == 0:
		_meter_peaks()
	var charges_before: int = combat.charges
	combat.step(tick, elapsed(), warband, horde, anchor, runes_by_role, f)
	if combat.charges != charges_before:
		events.push(&"charge", tick, {"hits": combat.last_charge_hits})
	if combat.hero_dead and not _hero_death_reported:
		_hero_death_reported = true
		events.push(&"hero_died", tick)
	horde.just_cleared.clear()
	_track_vanguard()
	if combat.ring_fell:
		events.push(&"ring_fell", tick, {"ring": f.ring - 1})
		snapshot("ring_fell")
		if f.fallen():
			d.phase = WaveDirector.Phase.LOST
			events.push(&"siege_lost", tick, {"wave": d.wave})
			snapshot("lost")
			return
	_abandon_engines(d)
	if d.wave_cleared(horde):
		events.push(&"wave_cleared", tick, {"wave": d.wave})
		snapshot("wave_cleared")
		if vanguard == Vanguard.HOLDING:
			_gain_glory()
		d.wave += 1
		if d.wave >= d.wave_count():
			d.phase = WaveDirector.Phase.WON
			events.push(&"siege_won", tick)
			snapshot("won")
		else:
			d.phase = WaveDirector.Phase.BUILD
			d.t = 0.0
			d.deal(card_rng, f.free_spots(), orders_open())
			events.push(&"card_offer", tick, {"wave": d.wave})


## Applies the card in offer slot `slot`; build cards go on spot `spot` (-1: the nearest free one).
func _pick_card(slot: int, spot: int) -> void:
	var c: CardDef = director.offered(slot)
	if c == null:
		return
	if c.is_vanguard_order():
		if not orders_open():
			return
		orders_used += 1
	var at := Vector2(anchor_x, anchor_z)
	var built: int = -1
	match c.effect:
		CardDef.Effect.TOWER:
			built = fortress.build(spot, c.tower)
		CardDef.Effect.ADD_UNITS:
			warband.add_units(warband.type_index(c.unit), c.amount, at)
		CardDef.Effect.PROMOTE:
			warband.promote(warband.type_index(c.unit), warband.type_index(c.unit.promotes_to), c.unit.promote_ratio)
		CardDef.Effect.RUNE:
			runes_by_role[c.rune.applies_to_role] = c.rune
		CardDef.Effect.MASONS:
			fortress.masons(c.amount)
		CardDef.Effect.BARRACKS:
			director.barracks_type.append(warband.type_index(c.unit))
			director.barracks_amount.append(c.amount)
	director.take(slot)
	events.push(&"card_picked", tick, {"card": c.id, "title": c.title, "spot": built})


# --- Vanguard (G13h) ------------------------------------------------------------------------------

## True while soldier cards can still reinforce the vanguard.
func orders_open() -> bool:
	return vanguard == Vanguard.HOLDING and orders_used < config.vanguard_orders


func orders_left() -> int:
	return maxi(0, config.vanguard_orders - orders_used) if vanguard == Vanguard.HOLDING else 0


## Sound the Retreat (once): the vanguard stops fighting and walks back through the gate; each
## soldier who makes it garrisons the standing wall.
func _sound_retreat() -> void:
	var d := director
	if vanguard != Vanguard.HOLDING or d.phase == WaveDirector.Phase.WON or d.phase == WaveDirector.Phase.LOST:
		return
	vanguard = Vanguard.RETREATING
	combat.retreating = true
	combat.brace_t = 0.0
	combat.charge_lunge = 0.0
	events.push(&"retreat", tick, {"n": warband.field_count()})
	snapshot("retreat")
	if d.phase == WaveDirector.Phase.BUILD: # soldier cards leave the offer
		d.deal(card_rng, fortress.free_spots(), false)
		events.push(&"card_offer", tick, {"wave": d.wave})


## Garrisons soldiers who got behind the wall; notices when the vanguard is gone.
func _track_vanguard() -> void:
	var f := fortress
	if vanguard == Vanguard.RETREATING:
		garrisoned += defense.enlist(warband, f)
		if warband.field_count() == 0:
			vanguard = Vanguard.GARRISONED
			combat.retreating = false
			events.push(&"garrisoned", tick, {"n": garrisoned, "ring": f.ring})
	elif vanguard == Vanguard.HOLDING and warband.field_count() == 0:
		vanguard = Vanguard.LOST
		events.push(&"vanguard_lost", tick, {"wave": director.wave, "glory": glory})


## +1 Glory for a wave the vanguard held through; bonuses unlock at thresholds.
func _gain_glory() -> void:
	glory += 1
	var bonus: String = ""
	if glory == config.glory_towers_at:
		combat.tower_damage_mult = config.glory_tower_damage_mult
		bonus = "Towers +%d%% damage" % roundi((config.glory_tower_damage_mult - 1.0) * 100.0)
	if glory == config.glory_walls_at:
		fortress.toughen(config.glory_wall_hp_mult)
		bonus = "Walls +%d%% HP" % roundi((config.glory_wall_hp_mult - 1.0) * 100.0)
	if glory == config.glory_hero_at:
		combat.hero_damage_mult = config.glory_hero_damage_mult
		bonus = "The hero is empowered"
	events.push(&"glory", tick, {"glory": glory, "bonus": bonus})


## The next Glory bonus: [total needed, name], or [] when none is left.
func next_glory_bonus() -> Array:
	for pair: Array in [[config.glory_towers_at, "towers +%d%%" % roundi((config.glory_tower_damage_mult - 1.0) * 100.0)],
			[config.glory_walls_at, "walls +%d%%" % roundi((config.glory_wall_hp_mult - 1.0) * 100.0)],
			[config.glory_hero_at, "hero empowered"]]:
		if glory < pair[0]:
			return pair
	return []


## The standing wall, for the horde (where to climb, where the gate is) and for combat (zones).
func _set_wall_zones() -> void:
	var z0: float = fortress.standing_z()
	var z1: float = z0 + Fortress.WALL_DEPTH
	horde.wall_z = z0
	horde.gate_inside = Vector2(0.0, z1 + 0.4)
	combat.wall_z0 = z0 if not fortress.fallen() else INF
	combat.wall_z1 = z1
	combat.gate_inside = horde.gate_inside


func _unit_type(id: StringName) -> int:
	for t in warband.types.size():
		if warband.types[t].id == id:
			return t
	return -1


func _begin_wave() -> void:
	director.begin_fight()
	for k in director.barracks_type.size():
		warband.add_units(director.barracks_type[k], director.barracks_amount[k], Vector2(0.0, anchor_z + 6.0))
	events.push(&"wave_started", tick, {"wave": director.wave})
	metrics.wave = director.wave
	snapshot("wave_started")


## Once every part of the wave is in and nothing but siege engines is left of it, their crews flee:
## the engines are abandoned (they count as destroyed). Engines threaten you while their horde
## attacks; they don't turn a won wave into a slow loss.
func _abandon_engines(d: WaveDirector) -> void:
	if d.phase != WaveDirector.Phase.FIGHT or d.part_group.has(-1):
		return
	var engines := PackedInt32Array()
	for i in horde.count:
		if horde.ustate[i] == Horde.UState.DYING or not d.part_group.has(horde.group[i]):
			continue
		if horde.types[horde.type_idx[i]].siege == EnemyDef.Siege.NONE:
			return # the horde still fights (a bone pile counts: it may rise)
		engines.append(i)
	for i in engines:
		horde.kill(i)
	if not engines.is_empty():
		events.push(&"engines_abandoned", tick, {"n": engines.size()})


func _spawn_part(k: int) -> void:
	var part: EncounterDef = director.current_wave().parts[k]
	var types := PackedInt32Array()
	var engines := PackedInt32Array()
	for g in part.groups:
		var t: int = horde.type_index(g.enemy)
		for n in g.count:
			if g.enemy.siege != EnemyDef.Siege.NONE:
				engines.append(t)
			else:
				types.append(t)
	# One road: every horde comes down the middle, as wide as it is big (EncounterDef.lane_x unused).
	var front := Vector2(0.0, fortress.standing_z() - config.wave_spawn_ahead)
	var grp: int = director.alloc_group()
	director.part_group[k] = grp
	EncounterTrack.spawn_block(types, front, grp, horde, spawn_rng, config.lane_half_width)
	# Engines lead the horde: rams make for the gate, siege towers for the left or right section.
	var side: float = 0.0
	for t in types:
		metrics.enemy_stat(t, SimMetrics.STAT_SPAWNED)
	for t in engines:
		metrics.enemy_stat(t, SimMetrics.STAT_SPAWNED)
		var x: float = 0.0
		if horde.types[t].siege == EnemyDef.Siege.TOWER:
			side = (1.0 if spawn_rng.randf() < 0.5 else -1.0) if side == 0.0 else -side
			x = side * config.wall_slot_x
		horde.spawn(t, front + Vector2(x, 3.0), grp)
	horde.group_awake[grp] = 1


# --- Metrics (G25) ---------------------------------------------------------------------------------

## A picture of the run now, for the balance metrics.
func snapshot(label: String) -> void:
	var f := fortress
	var alive: Dictionary = {}
	for i in warband.count:
		if warband.ustate[i] == Warband.UState.ALIVE:
			var k := "%s:%s" % [warband.types[warband.type_idx[i]].id, Warband.Post.keys()[warband.post[i]]]
			alive[k] = int(alive.get(k, 0)) + 1
	var enemies: int = 0
	for e in horde.count:
		if horde.ustate[e] == Horde.UState.ALIVE:
			enemies += 1
	var towers: Array = []
	for s in f.spot_pos.size():
		if f.spot_tower[s] != null:
			towers.append("%s@%d%s" % [f.spot_tower[s].id, f.spot_ring[s], "" if f.spot_alive(s) else "(fallen)"])
	var runes: Array = []
	for r in runes_by_role:
		runes.append(String(r.id) if r != null else "")
	metrics.snapshots.append({
		"label": label, "tick": tick, "wave": director.wave + 1, "ring": f.ring,
		"ring_hp": Array(f.hp).map(func(v: float) -> float: return snappedf(v, 0.1)),
		"vanguard": Vanguard.keys()[vanguard], "glory": glory, "units": alive, "enemies_alive": enemies,
		"towers": towers, "runes": runes, "climbed": horde.climbed, "bridged": horde.bridged,
		"killed": combat.enemies_killed, "lost": combat.units_lost,
	})


func _meter_peaks() -> void:
	if director.phase != WaveDirector.Phase.FIGHT:
		return
	var alive: int = 0
	var inside: int = 0
	var z1: float = fortress.standing_z() + Fortress.WALL_DEPTH
	for e in horde.count:
		if horde.ustate[e] == Horde.UState.ALIVE:
			alive += 1
			if horde.pos[e].y > z1:
				inside += 1
	metrics.peak(alive, inside)


func _meter_abilities() -> void:
	match ability_request:
		InputCommand.ABILITY_CHARGE:
			if combat.charge_requested:
				metrics.ability(&"charge")
		InputCommand.ABILITY_BRACE:
			if combat.brace_requested and combat.brace_cooldown <= 0.0:
				metrics.ability(&"brace")
		InputCommand.ABILITY_VOLLEY:
			if combat.volley_requested and combat.volley_cooldown <= 0.0:
				metrics.ability(&"volley")
		InputCommand.ABILITY_RETREAT:
			metrics.ability(&"retreat")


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
	if director != null:
		ctx.update(fortress.hash_bytes())
		ctx.update(director.hash_bytes())
		ctx.update(defense.hash_bytes())
		ctx.update(PackedInt64Array([card_rng.state, vanguard, glory, orders_used, garrisoned]).to_byte_array())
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
	if director != null:
		grp = director.alloc_group()
	_debug_groups += 1
	EncounterTrack.spawn_blob(types, Vector2(anchor_x, anchor_z - ahead_m), grp, horde, SeededRng.new(tick + 1),
		config.lane_half_width)
	if director != null:
		horde.group_awake[grp] = 1 # siege enemies march on the wall at once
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
	if director != null:
		return false # a siege has no road to jump along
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
	for c in run_def.card_pool:
		if c != null:
			add.call(c.unit)
	return out
