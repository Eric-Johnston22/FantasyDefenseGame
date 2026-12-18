extends GutTest
## Siege mode (docs/siege-design.md, D13): the draft between waves, waves marching on the standing
## wall, rings falling and the army falling back, towers on build spots, card effects, win / loss,
## and that a siege with draft picks replays bit for bit.

const RUN_PATH := "res://data/runs/siege_run.tres"
const DT: float = GameSim.DT

var run: RunDef
var cfg: RunConfig


func before_each() -> void:
	run = load(RUN_PATH)
	cfg = run.config


func _cmd(sim: GameSim, steer: int = 0, build: int = InputCommand.NO_BUILD) -> InputCommand:
	var c := InputCommand.make(sim.tick, steer)
	c.build = build
	return c


## Steps until `pred` is true (or `max_s` seconds pass); always takes offer slot 0 on its spot and
## (unless `wait_pause`) skips the pause before a wave.
func _run_until(sim: GameSim, pred: Callable, max_s: float = 120.0, wait_pause: bool = false) -> void:
	var end: int = sim.tick + int(max_s / DT)
	while sim.tick < end and not pred.call():
		var b: int = InputCommand.NO_BUILD
		if sim.director.phase == WaveDirector.Phase.BUILD:
			b = InputCommand.build_value(0)
		elif sim.director.phase == WaveDirector.Phase.PREP and not wait_pause:
			b = InputCommand.READY
		sim.step(_cmd(sim, 0, b))


## A sensible autochess player: soldiers first, then towers; the pause before a wave is skipped.
static func smart_order(sim: GameSim) -> int:
	var d := sim.director
	if d.phase == WaveDirector.Phase.PREP:
		return InputCommand.READY
	if d.phase != WaveDirector.Phase.BUILD:
		return InputCommand.NO_BUILD
	var slot: int = -1
	for eff in [CardDef.Effect.ADD_UNITS, CardDef.Effect.TOWER]:
		for k in d.offer.size():
			if slot < 0 and sim.run.card_pool[d.offer[k]].effect == eff:
				slot = k
	slot = maxi(slot, 0)
	return InputCommand.build_value(slot)


func _slot_of(sim: GameSim, effect: CardDef.Effect) -> int:
	for k in sim.director.offer.size():
		if sim.run.card_pool[sim.director.offer[k]].effect == effect:
			return k
	return -1


func _force_offer(sim: GameSim, card_id: StringName) -> void:
	for k in sim.run.card_pool.size():
		if sim.run.card_pool[k].id == card_id:
			sim.director.offer = PackedInt32Array([k])
			return
	fail_test("no card %s" % card_id)


# --- Data ----------------------------------------------------------------------------------------

func test_siege_run_validates() -> void:
	assert_true(run.is_siege())
	assert_eq(run.validate(), PackedStringArray())
	assert_eq(run.waves.size(), 6)
	assert_eq(run.card_pool.size(), 10)


# --- Fortress ------------------------------------------------------------------------------------

func test_fortress_rings_fall_in_order_and_the_keep_last() -> void:
	var f := Fortress.new(cfg)
	assert_eq(f.ring_z.size(), 3)
	assert_almost_eq(f.ring_z[1] - f.ring_z[0], cfg.ring_gap, 0.001)
	assert_false(f.damage(cfg.ring_hp[0] - 1.0))
	assert_true(f.damage(5.0), "outer wall falls")
	assert_eq(f.ring, 1)
	assert_almost_eq(f.standing_z(), f.ring_z[1], 0.001)
	assert_true(f.damage(1e6))
	assert_true(f.damage(1e6))
	assert_true(f.fallen())
	assert_false(f.damage(10.0), "nothing left to fall")


func test_masons_raise_standing_rings_and_repair_the_current_one() -> void:
	var f := Fortress.new(cfg)
	f.damage(100.0)
	f.masons(25)
	assert_almost_eq(f.max_hp[0], cfg.ring_hp[0] * 1.25, 0.01)
	assert_almost_eq(f.hp[0], f.max_hp[0], 0.01, "current wall fully repaired")
	assert_almost_eq(f.hp[2], cfg.ring_hp[2] * 1.25, 0.01)


func test_walls_have_three_tower_slots_and_the_keep_two() -> void:
	var f := Fortress.new(cfg)
	assert_eq(f.spot_pos.size(), 3 + 3 + 2, "left / gatehouse / right; the keep's gatehouse is the hero's")
	for s in f.spot_pos.size():
		assert_almost_eq(f.spot_pos[s].y, f.ring_z[f.spot_ring[s]] + Fortress.WALL_DEPTH * 0.5, 0.01, "on its wall")
		assert_true(absf(f.spot_pos[s].x) < cfg.lane_half_width, "over the road")
	assert_almost_eq(f.ring_z[1] - f.ring_z[0], 16.0, 0.01)


func test_build_takes_the_nearest_free_slot_when_the_asked_one_is_taken() -> void:
	var f := Fortress.new(cfg)
	var tower: TowerDef = load("res://data/towers/archer_tower.tres")
	var n: int = f.spot_pos.size()
	assert_eq(f.free_spots(), n)
	assert_eq(f.build(2, tower), 2)
	var other: int = f.build(2, tower)
	assert_ne(other, 2)
	assert_ne(other, -1)
	assert_eq(f.free_spots(), n - 2)
	for k in n - 2:
		f.build(-1, tower)
	assert_eq(f.build(0, tower), -1, "no free slot left")


func test_a_walls_towers_fall_with_it_and_stop_shooting() -> void:
	var sim := GameSim.new(5, run)
	_force_offer(sim, &"archer_tower")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0, 1))) # the outer gatehouse
	assert_eq(sim.fortress.spot_ring[1], 0)
	_run_until(sim, func() -> bool: return sim.fortress.tower_shots > 0, 30.0)
	assert_gt(sim.fortress.tower_shots, 0)
	var free_before: int = sim.fortress.free_spots()
	sim.fortress.damage(sim.fortress.hp[0])
	assert_false(sim.fortress.spot_alive(1))
	assert_eq(sim.fortress.free_spots(), free_before - 2, "the fallen wall's two empty slots are gone too")
	var shots: int = sim.fortress.tower_shots
	for i in int(5.0 / DT):
		sim.step(_cmd(sim))
	assert_eq(sim.fortress.tower_shots, shots, "a tower on rubble never shoots")
	var again: int = sim.fortress.build(1, sim.fortress.spot_tower[1]) # asked for the rubble slot
	assert_gt(again, -1)
	assert_gte(sim.fortress.spot_ring[again], 1, "new towers only go on standing walls")


# --- Draft ---------------------------------------------------------------------------------------

func test_the_siege_starts_in_the_draft_with_distinct_cards() -> void:
	var sim := GameSim.new(5, run)
	assert_eq(sim.director.phase, WaveDirector.Phase.BUILD)
	assert_eq(sim.director.offer.size(), run.card_choices)
	var seen := {}
	for k in sim.director.offer:
		assert_false(seen.has(k), "cards are distinct")
		seen[k] = true
	# Nothing happens until a card is taken.
	for i in 60:
		sim.step(_cmd(sim))
	assert_eq(sim.director.phase, WaveDirector.Phase.BUILD)
	assert_eq(sim.horde.count, 0)


func test_deal_is_seeded() -> void:
	var a := GameSim.new(42, run)
	var b := GameSim.new(42, run)
	assert_eq(a.director.offer, b.director.offer)
	var differs := false
	for s in range(1, 20):
		if GameSim.new(s, run).director.offer != a.director.offer:
			differs = true
	assert_true(differs, "different seeds deal different hands")


func test_no_tower_cards_are_offered_when_every_spot_is_built() -> void:
	var sim := GameSim.new(3, run)
	var tower: TowerDef = load("res://data/towers/archer_tower.tres")
	for k in sim.fortress.spot_pos.size():
		sim.fortress.build(k, tower)
	for s in 30:
		sim.director.deal(SeededRng.new(s), sim.fortress.free_spots())
		for k in sim.director.offer:
			assert_false(sim.run.card_pool[k].needs_spot())


func test_taking_a_card_starts_the_wave_after_the_prep_pause() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_eq(sim.director.phase, WaveDirector.Phase.PREP)
	_run_until(sim, func() -> bool: return sim.director.phase == WaveDirector.Phase.FIGHT, cfg.build_prep_s + 1.0, true)
	assert_almost_eq(sim.elapsed(), cfg.build_prep_s, 2.0 * DT, "the pause runs out")
	sim.step(_cmd(sim))
	assert_eq(sim.horde.alive_count(), run.waves[0].parts[0].groups[0].count, "wave 1 spawned")
	# READY skips the pause.
	sim = GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	sim.step(_cmd(sim, 0, InputCommand.READY))
	assert_eq(sim.director.phase, WaveDirector.Phase.FIGHT)


# --- Card effects --------------------------------------------------------------------------------

func test_tower_card_builds_on_the_chosen_spot_and_the_tower_fires() -> void:
	var sim := GameSim.new(5, run)
	_force_offer(sim, &"archer_tower")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0, 0)))
	assert_not_null(sim.fortress.spot_tower[0])
	assert_eq(sim.fortress.free_spots(), sim.fortress.spot_pos.size() - 1)
	_run_until(sim, func() -> bool: return sim.fortress.tower_shots > 0, 40.0)
	assert_gt(sim.fortress.tower_shots, 0, "the tower shoots at the wave")


func test_muster_adds_soldiers_and_barracks_still_works_outside_the_draft() -> void:
	var sim := GameSim.new(5, run)
	var militia := sim.warband.type_index(load("res://data/units/militia.tres"))
	var before: int = sim.warband.count_of(militia)
	var muster: int = (load("res://data/cards/militia_muster.tres") as CardDef).amount
	_force_offer(sim, &"militia_muster")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_eq(sim.warband.count_of(militia), before + muster)
	# Barracks pays out at the start of every wave, not when taken.
	sim = GameSim.new(5, run)
	_force_offer(sim, &"barracks")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_eq(sim.warband.count_of(militia), before)
	_run_until(sim, func() -> bool: return sim.director.phase == WaveDirector.Phase.FIGHT, 5.0)
	assert_eq(sim.warband.count_of(militia), before + (load("res://data/cards/barracks.tres") as CardDef).amount)


func test_fire_arrows_sets_the_ranged_rune() -> void:
	var sim := GameSim.new(5, run)
	_force_offer(sim, &"fire_arrows")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_not_null(sim.runes_by_role[UnitDef.Role.RANGED])


# --- One wide road: the line spreads as the army grows -------------------------------------------

func _width_of(sim: GameSim, t: int) -> float:
	var lo: float = INF
	var hi: float = -INF
	for i in sim.warband.count:
		if sim.warband.ustate[i] == Warband.UState.ALIVE and sim.warband.type_idx[i] == t \
				and sim.warband.post[i] == Warband.Post.FIELD:
			lo = minf(lo, sim.warband.slot[i].x)
			hi = maxf(hi, sim.warband.slot[i].x)
	return hi - lo


func test_the_line_widens_as_the_army_grows_until_it_fills_the_road() -> void:
	var sim := GameSim.new(5, run)
	var militia := sim.warband.type_index(load("res://data/units/militia.tres"))
	var n0: int = 12 # a small vanguard of militia
	sim.warband.remove_units(1000, militia, true)
	sim.warband.add_units(militia, n0, Vector2(0.0, sim.anchor_z))
	sim.step(_cmd(sim))
	var w0: float = _width_of(sim, militia)
	var d0: float = sim.warband.formation_depth
	assert_almost_eq(w0, (ceilf(n0 / float(cfg.siege_line_rows)) - 1.0) * cfg.formation_spacing, 0.5,
		"a line %d ranks deep" % cfg.siege_line_rows)
	sim.warband.add_units(militia, n0, Vector2(0.0, sim.anchor_z))
	sim.step(_cmd(sim))
	var w1: float = _width_of(sim, militia)
	assert_gt(w1, w0 + 3.0, "twice the militia: a much wider line")
	assert_lt(w1, cfg.lane_half_width * 2.0, "never wider than the road")
	sim.warband.add_units(militia, 6 * n0, Vector2(0.0, sim.anchor_z))
	sim.step(_cmd(sim))
	var w2: float = _width_of(sim, militia)
	var d2: float = sim.warband.formation_depth
	assert_gt(w2, w1, "wider still, up to the road's width")
	sim.warband.add_units(militia, 6 * n0, Vector2(0.0, sim.anchor_z))
	sim.step(_cmd(sim))
	assert_almost_eq(_width_of(sim, militia), w2, 1.0, "full width: it grows deeper instead")
	assert_gt(sim.warband.formation_depth, d2 + 2.0)
	assert_gt(d2, d0)


func test_steering_does_nothing_in_a_siege() -> void:
	var sim := GameSim.new(5, run)
	for i in 60:
		sim.step(_cmd(sim, InputCommand.STEER_MAX))
	assert_eq(sim.anchor_x, 0.0)


func test_the_back_rank_stands_just_in_front_of_the_wall() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	for i in int(2.0 / DT):
		sim.step(_cmd(sim))
	var w := sim.warband
	var back: float = -INF
	for i in w.count:
		if w.ustate[i] == Warband.UState.ALIVE and not w.types[w.type_idx[i]].is_hero and w.post[i] == Warband.Post.FIELD:
			back = maxf(back, w.pos[i].y)
	assert_lt(back, sim.fortress.standing_z())
	assert_gt(back, sim.fortress.standing_z() - cfg.army_wall_gap - 1.5)


# --- Vanguard (G13h) ----------------------------------------------------------------------------

func _order_cards_offered(sim: GameSim) -> int:
	var n: int = 0
	for k in sim.director.offer:
		if sim.run.card_pool[k].is_vanguard_order():
			n += 1
	return n


func test_barracks_is_out_of_the_siege_draft() -> void:
	for k in run.card_pool.size():
		if run.card_pool[k].effect == CardDef.Effect.BARRACKS:
			assert_eq(run.card_pool[k].weight, 0, "the vanguard can't be refilled every wave")


func test_vanguard_orders_run_out() -> void:
	var sim := GameSim.new(5, run)
	assert_eq(sim.orders_left(), cfg.vanguard_orders)
	for n in cfg.vanguard_orders:
		_force_offer(sim, &"militia_muster")
		sim.director.phase = WaveDirector.Phase.BUILD
		sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_eq(sim.orders_left(), 0)
	var before: int = sim.warband.army_count()
	_force_offer(sim, &"militia_muster")
	sim.director.phase = WaveDirector.Phase.BUILD
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_eq(sim.warband.army_count(), before, "no orders left: the card does nothing")
	for s in 40:
		sim.director.phase = WaveDirector.Phase.BUILD
		sim.director.deal(SeededRng.new(s), sim.fortress.free_spots(), sim.orders_open())
		assert_eq(_order_cards_offered(sim), 0, "and soldier cards leave the draft")


func test_holding_a_wave_earns_glory_and_its_bonus() -> void:
	var sim := GameSim.new(5, run)
	_run_until(sim, func() -> bool: return sim.director.wave >= 1, 120.0)
	assert_eq(sim.vanguard, GameSim.Vanguard.HOLDING)
	assert_eq(sim.glory, 1)
	assert_almost_eq(sim.combat.tower_damage_mult, cfg.glory_tower_damage_mult, 0.001)
	var hp: float = sim.fortress.max_hp[0]
	sim.glory = cfg.glory_walls_at - 1
	sim._gain_glory()
	assert_almost_eq(sim.fortress.max_hp[0], hp * cfg.glory_wall_hp_mult, 0.01, "walls get tougher")
	sim.glory = cfg.glory_hero_at - 1
	sim._gain_glory()
	assert_almost_eq(sim.combat.hero_damage_mult, cfg.glory_hero_damage_mult, 0.001)
	assert_true(sim.next_glory_bonus().is_empty())


func test_no_glory_once_the_vanguard_has_fallen() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	sim.warband.remove_units(1000, -1, true)
	for i in 20:
		sim.step(_cmd(sim))
	assert_eq(sim.vanguard, GameSim.Vanguard.LOST)
	assert_false(sim.orders_open())
	_run_until(sim, func() -> bool: return sim.director.wave >= 1 or sim.director.phase == WaveDirector.Phase.LOST, 120.0)
	assert_eq(sim.glory, 0)


func test_the_retreat_joins_the_wall_defence_and_ends_brace_and_charge() -> void:
	var sim := GameSim.new(5, run)
	_force_offer(sim, &"archer_tower")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0, 1))) # outer gatehouse
	var w := sim.warband
	var n: int = w.field_count()
	var archer_t: int = w.type_index(load("res://data/units/archer.tres"))
	var field_archers: int = 0
	for i in w.count:
		if w.ustate[i] == Warband.UState.ALIVE and w.post[i] == Warband.Post.FIELD and w.type_idx[i] == archer_t:
			field_archers += 1
	var archers0: int = w.posted_count(Warband.Post.ARCHER)
	var reserve0: int = w.posted_count(Warband.Post.RESERVE)
	sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_RETREAT))
	assert_eq(sim.vanguard, GameSim.Vanguard.RETREATING)
	_run_until(sim, func() -> bool: return sim.vanguard != GameSim.Vanguard.RETREATING, 20.0, true)
	assert_eq(sim.vanguard, GameSim.Vanguard.GARRISONED)
	assert_eq(w.field_count(), 0, "everyone is off the field")
	assert_eq(sim.garrisoned, n, "nobody was in a fight: all of them made it")
	assert_eq(w.posted_count(Warband.Post.ARCHER), archers0 + field_archers, "archers join the companies")
	assert_eq(w.posted_count(Warband.Post.RESERVE), reserve0 + n - field_archers, "the rest join the reserve")
	assert_true(sim.warband.hero_alive(), "the hero stays on the keep")
	sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_BRACE))
	sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_CHARGE))
	assert_eq(sim.combat.brace_t, 0.0, "Brace needs the vanguard")
	assert_eq(sim.combat.charges, 0, "so does Charge")
	sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_VOLLEY))
	assert_eq(sim.combat.volleys, 1, "Volley stays: towers")


func test_retreat_in_the_draft_takes_soldier_cards_off_the_offer() -> void:
	var sim := GameSim.new(5, run)
	sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_RETREAT))
	assert_eq(_order_cards_offered(sim), 0)
	assert_eq(sim.orders_left(), 0)


func test_a_retreat_happens_once() -> void:
	var sim := GameSim.new(5, run)
	sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_RETREAT))
	_run_until(sim, func() -> bool: return sim.vanguard == GameSim.Vanguard.GARRISONED, 20.0, true)
	var g: int = sim.garrisoned
	sim.warband.add_units(1, 5, Vector2(0.0, sim.anchor_z))
	sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_RETREAT))
	for i in 60:
		sim.step(_cmd(sim))
	assert_eq(sim.garrisoned, g)


# --- Wall defence (G13i) -------------------------------------------------------------------------

func _z0(sim: GameSim) -> float:
	return sim.fortress.standing_z()


func _z1(sim: GameSim) -> float:
	return sim.fortress.standing_z() + Fortress.WALL_DEPTH


## Holds enemy `e` at `at` (test targets that don't walk).
func _pin(sim: GameSim, e: int, at: Vector2) -> void:
	sim.horde.pos[e] = at
	sim.horde.prev[e] = at
	sim.horde.vel[e] = Vector2.ZERO


## Only the hero is left (the vanguard and the defenders are gone).
func _clear_soldiers(sim: GameSim) -> void:
	var w := sim.warband
	for i in w.count:
		if not w.types[w.type_idx[i]].is_hero:
			w.kill(i)
	for i in 30:
		sim.step(_cmd(sim))


func _goblins(sim: GameSim, n: int, at: Vector2, awake: bool = true) -> void:
	var grp: int = sim.director.alloc_group()
	var t: int = sim.horde.type_index(load("res://data/enemies/goblin.tres"))
	for k in n:
		sim.horde.spawn(t, at + Vector2(0.5 * (k % 4), 0.5 * (k / 4)), grp)
	sim.horde.group_awake[grp] = 1 if awake else 0


func _block_extent(n: int) -> Vector2: # (width, mean x) of a fresh horde of n goblins
	var h := Horde.new([load("res://data/enemies/goblin.tres")] as Array[EnemyDef], cfg)
	var types := PackedInt32Array()
	types.resize(n)
	EncounterTrack.spawn_block(types, Vector2(0.0, -30.0), 0, h, SeededRng.new(1), cfg.lane_half_width)
	var lo: float = INF
	var hi: float = -INF
	var mean: float = 0.0
	for i in h.count:
		lo = minf(lo, h.pos[i].x)
		hi = maxf(hi, h.pos[i].x)
		mean += h.pos[i].x / h.count
	return Vector2(hi - lo, mean)


func test_hordes_come_down_the_middle_as_wide_as_they_are_big() -> void:
	var small := _block_extent(12)
	var big := _block_extent(120)
	var huge := _block_extent(400)
	assert_almost_eq(small.y, 0.0, 0.5, "centred on the road")
	assert_almost_eq(big.y, 0.0, 0.5)
	assert_lt(small.x, 8.0, "a small horde is narrow")
	assert_gt(big.x, small.x + 6.0, "a big one spreads out")
	assert_lt(huge.x, cfg.lane_half_width * 2.0 + 0.01, "never wider than the road")
	assert_gt(huge.x, cfg.lane_half_width * 2.0 - 3.0, "a huge one fills it")


func test_every_section_starts_with_a_company_and_the_reserve_guards_the_gate() -> void:
	var sim := GameSim.new(5, run)
	var w := sim.warband
	assert_eq(w.posted_count(Warband.Post.WALL), 3 * cfg.company_melee)
	assert_eq(w.posted_count(Warband.Post.ARCHER), 3 * cfg.company_archers)
	assert_eq(w.posted_count(Warband.Post.RESERVE), cfg.courtyard_reserve)
	for i in w.count:
		if w.post[i] == Warband.Post.WALL or w.post[i] == Warband.Post.ARCHER:
			var span: Vector2 = sim.defense.section_span(w.post_sec[i])
			assert_between(w.post_pos[i].x, span.x, span.y, "in its section")
		if w.post[i] == Warband.Post.ARCHER:
			assert_between(w.post_pos[i].y, _z0(sim), _z1(sim), "archers on the walk (nobody climbs yet)")
		elif w.post[i] == Warband.Post.WALL:
			assert_gt(w.post_pos[i].y, _z1(sim), "melee wait in the courtyard until the wall is scaled")
		elif w.post[i] == Warband.Post.RESERVE:
			assert_gt(w.post_pos[i].y, _z1(sim), "in the courtyard")
			assert_lt(absf(w.post_pos[i].x), 3.0, "behind the gate")
	assert_eq(sim.defense.assigned[WallDefense.GATE], cfg.courtyard_reserve)


func test_climbers_scale_the_wall_instead_of_battering_it() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	_clear_soldiers(sim)
	var hp0: float = sim.fortress.hp[0]
	_goblins(sim, 4, Vector2(-6.0, _z0(sim) - 1.5))
	var end: int = sim.tick + int((cfg.climb_time_s + 1.5) / DT)
	while sim.tick < end and sim.horde.climbed == 0:
		sim.step(_cmd(sim, 0, InputCommand.READY if sim.director.phase == WaveDirector.Phase.PREP else InputCommand.NO_BUILD))
	assert_gt(sim.horde.climbed, 0, "up the ladders")
	assert_eq(sim.defense.scaled[0], 1, "the left section is being scaled")
	assert_eq(sim.fortress.hp[0], hp0, "climbers don't batter the wall")


func test_archers_drop_into_the_courtyard_when_their_section_is_scaled() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	_goblins(sim, 6, Vector2(-6.0, _z0(sim) - 1.0))
	for i in int(1.0 / DT):
		sim.step(_cmd(sim))
	var w := sim.warband
	for i in w.count:
		if w.ustate[i] == Warband.UState.ALIVE and w.post[i] == Warband.Post.ARCHER:
			if w.post_sec[i] == 0:
				assert_gt(w.post_pos[i].y, _z1(sim), "scaled: archers in the courtyard")
			else:
				assert_lt(w.post_pos[i].y, _z1(sim), "the other sections keep their archers on the walk")
		elif w.ustate[i] == Warband.UState.ALIVE and w.post[i] == Warband.Post.WALL:
			if w.post_sec[i] == 0:
				assert_lt(w.post_pos[i].y, _z1(sim), "scaled: the melee go up onto the walk")
			else:
				assert_gt(w.post_pos[i].y, _z1(sim), "the other sections' melee stay below")


func _engine(sim: GameSim, id: String, at: Vector2) -> int:
	var t: int = sim.horde.type_index(load("res://data/enemies/%s.tres" % id))
	var grp: int = sim.director.alloc_group()
	var e: int = sim.horde.spawn(t, at, grp)
	sim.horde.group_awake[grp] = 1
	return e


func _keep_fighting(sim: GameSim, seconds: float) -> void:
	for i in int(seconds / DT):
		sim.step(_cmd(sim, 0, InputCommand.READY if sim.director.phase == WaveDirector.Phase.PREP else InputCommand.NO_BUILD))


func test_the_ram_breaks_only_the_gate() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0, 99)))
	_clear_soldiers(sim)
	var hp0: float = sim.fortress.hp[0]
	var ram := _engine(sim, "battering_ram", Vector2(5.0, _z0(sim) - 8.0))
	sim.horde.hp[ram] = 1e6 # a ballista from the draft would hunt it down (D24)
	_keep_fighting(sim, 8.0)
	assert_almost_eq(sim.horde.pos[ram].x, 0.0, 0.5, "it rolls to the gate")
	assert_lt(sim.fortress.hp[0], hp0 - 50.0, "and batters it")
	var sim2 := GameSim.new(5, run) # a ram pinned off the gate does nothing to the wall
	sim2.step(_cmd(sim2, 0, InputCommand.build_value(0, 99)))
	_clear_soldiers(sim2)
	var r2 := _engine(sim2, "battering_ram", Vector2(6.0, _z0(sim2) - 1.3))
	for i in int(4.0 / DT):
		_pin(sim2, r2, Vector2(6.0, _z0(sim2) - 1.3))
		sim2.step(_cmd(sim2, 0, InputCommand.READY if sim2.director.phase == WaveDirector.Phase.PREP else InputCommand.NO_BUILD))
	assert_eq(sim2.fortress.hp[0], hp0, "away from the gate a ram is just a shed")


func test_engines_shrug_off_arrows_and_burn_well() -> void:
	var sim := GameSim.new(5, run)
	var ram := _engine(sim, "battering_ram", Vector2(0.0, -40.0))
	var def: EnemyDef = sim.horde.types[sim.horde.type_idx[ram]]
	var hp0: float = sim.horde.hp[ram]
	var c := sim.combat
	var through: float = DamageTable.armor_factor(def.armor)
	assert_eq(def.armor_type, DamageTable.Armor.FORTIFIED)
	var arrow: float = 5.0 * c.table.mult(DamageTable.Attack.PIERCE, def.armor_type) # pushed after the table
	c.horde_dq.push(ram, sim.horde.ids[ram], arrow, RuneDef.Element.NONE, DamageQueue.SRC_PROJECTILE)
	c._resolve_horde(0.0, sim.horde)
	assert_almost_eq(hp0 - sim.horde.hp[ram], arrow * through, 0.01)
	assert_lt(hp0 - sim.horde.hp[ram], 1.0, "an arrow barely scratches it")
	hp0 = sim.horde.hp[ram]
	var bolt: float = 80.0 * c.table.mult(DamageTable.Attack.SIEGE, def.armor_type)
	c.horde_dq.push(ram, sim.horde.ids[ram], bolt, RuneDef.Element.NONE, DamageQueue.SRC_PROJECTILE)
	c._resolve_horde(0.0, sim.horde)
	assert_almost_eq(hp0 - sim.horde.hp[ram], bolt * through, 0.01)
	assert_gt(hp0 - sim.horde.hp[ram], 120.0, "a ballista bolt breaks it")
	hp0 = sim.horde.hp[ram]
	c.horde_dq.push(ram, sim.horde.ids[ram], 2.0, RuneDef.Element.FIRE, DamageQueue.SRC_DOT) # Burning
	c._resolve_horde(0.0, sim.horde)
	assert_almost_eq(hp0 - sim.horde.hp[ram], 2.0 * c.table.elem_mult(RuneDef.Element.FIRE, def.nature), 0.01, "wood burns")
	assert_eq(def.nature, DamageTable.Nature.WOODEN)


func test_a_docked_siege_tower_is_a_bridge_for_everyone() -> void:
	var sim := GameSim.new(5, run) # stays in the draft: only these enemies
	_clear_soldiers(sim)
	var hp0: float = sim.fortress.hp[0]
	var tw := _engine(sim, "siege_tower", Vector2(-6.0, _z0(sim) - 6.0))
	for i in int(5.0 / DT):
		sim.step(_cmd(sim))
	assert_true(sim.horde.docked(tw), "it rolls up to the wall and docks")
	assert_eq(sim.defense.scaled[0], 1, "its section counts as scaled")
	# Trolls can't climb ladders; up the tower they go.
	var grp: int = sim.director.alloc_group()
	var troll: int = sim.horde.type_index(load("res://data/enemies/troll.tres"))
	for k in 3:
		sim.horde.spawn(troll, Vector2(-6.0 + k * 1.8 - 1.8, _z0(sim) - 7.0), grp)
	sim.horde.group_awake[grp] = 1
	for i in int(6.0 / DT):
		sim.step(_cmd(sim))
	assert_eq(sim.horde.bridged, 3, "over its bridge, one at a time")
	assert_eq(sim.horde.climbed, 0)
	assert_eq(sim.fortress.hp[0] < hp0, true, "then into the courtyard and at the gate")


func test_a_siege_tower_never_batters_the_wall() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0, 99)))
	_clear_soldiers(sim)
	var hp0: float = sim.fortress.hp[0]
	_engine(sim, "siege_tower", Vector2(6.0, _z0(sim) - 4.0))
	_keep_fighting(sim, 6.0)
	assert_eq(sim.fortress.hp[0], hp0)


func test_engines_are_abandoned_once_their_horde_is_dead() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0, 99)))
	_run_until(sim, func() -> bool: return sim.director.phase == WaveDirector.Phase.FIGHT, 5.0)
	_keep_fighting(sim, 0.5)
	var grp: int = sim.director.part_group[0]
	var t: int = sim.horde.type_index(load("res://data/enemies/catapult.tres"))
	var cat: int = sim.horde.spawn(t, Vector2(0.0, _z0(sim) - 40.0), grp) # its crew belongs to wave 1
	for i in sim.horde.count: # the rest of the wave falls
		if i != cat and sim.horde.ustate[i] == Horde.UState.ALIVE:
			sim.horde.kill(i)
	var abandoned := [false]
	for i in 30:
		sim.step(_cmd(sim))
		for e in sim.events.drain():
			if e["kind"] == &"engines_abandoned":
				abandoned[0] = true
	assert_true(abandoned[0], "the crews flee")
	assert_eq(sim.director.wave, 1, "and the wave is over")


func test_kobolds_hook_the_wall_from_out_of_the_archers_reach() -> void:
	var sim := GameSim.new(5, run) # stays in the draft: only these enemies
	_clear_soldiers(sim)
	var t: int = sim.horde.type_index(load("res://data/enemies/kobold.tres"))
	var grp: int = sim.director.alloc_group()
	var k: int = sim.horde.spawn(t, Vector2(-6.0, _z0(sim) - 8.0), grp)
	sim.horde.group_awake[grp] = 1
	var hooked_at: float = INF
	for i in int(4.0 / DT):
		sim.step(_cmd(sim))
		if sim.horde.climb_t[k] > 0.0 and hooked_at == INF:
			hooked_at = _z0(sim) - sim.horde.pos[k].y
		if sim.horde.climbed > 0:
			break
	assert_gt(hooked_at, cfg.hook_reach_m - 1.0, "the hook flies from a few metres out")
	assert_lt(cfg.hook_reach_m, cfg.indirect_dead_zone, "inside the courtyard archers' dead zone")
	assert_eq(sim.horde.climbed, 1, "and up the rope")
	assert_lt(cfg.hook_climb_s, cfg.climb_time_s, "faster than a ladder")


func test_ogres_break_walls() -> void:
	var sim := GameSim.new(5, run) # stays in the draft: only this enemy
	_clear_soldiers(sim)
	var t: int = sim.horde.type_index(load("res://data/enemies/ogre.tres"))
	var def: EnemyDef = sim.horde.types[t]
	var grp: int = sim.director.alloc_group()
	sim.horde.spawn(t, Vector2(6.0, _z0(sim) - 1.5), grp)
	sim.horde.group_awake[grp] = 1
	var hp0: float = sim.fortress.hp[0]
	for i in int(4.5 / DT):
		sim.step(_cmd(sim))
	var tbl := sim.combat.table
	var blow: float = def.damage * tbl.mult(def.attack_type, DamageTable.Armor.FORTIFIED)
	assert_eq(blow, 4.0 * def.damage * tbl.mult(def.attack_type, DamageTable.Armor.LIGHT),
		"Siege fists hit stone 4x as hard as a militiaman (D25)")
	assert_almost_eq(hp0 - sim.fortress.hp[0], blow * 3.0, blow * 1.01, "three blows on the wall")


func test_catapults_stand_off_and_rocks_land_on_the_walk() -> void:
	var sim := GameSim.new(5, run) # stays in the draft: only this enemy
	var cat := _engine(sim, "catapult", Vector2(0.0, _z0(sim) - 30.0))
	var def: EnemyDef = sim.horde.types[sim.horde.type_idx[cat]]
	var w := sim.warband
	var on_walk: int = w.posted_count(Warband.Post.ARCHER)
	var hp0: float = sim.fortress.hp[0]
	for i in int(25.0 / DT):
		sim.horde.hp[cat] = 1e6 # out of reach anyway; just in case
		sim.step(_cmd(sim))
	var stood: float = _z0(sim) - sim.horde.pos[cat].y
	assert_between(stood, def.attack_range * 0.8, def.attack_range + 1.0, "it stops at its range")
	assert_gt(stood, (load("res://data/units/archer.tres") as UnitDef).attack_range + cfg.wall_archer_range_bonus,
		"beyond the walk archers' reach")
	assert_gt(sim.combat.rocks_landed, 2)
	assert_lt(sim.fortress.hp[0], hp0, "rocks hurt the wall")
	assert_gt(sim.combat.rock_casualties, 0, "and the defenders they land on")
	assert_true(w.posted_count(Warband.Post.ARCHER) <= on_walk)


func _lone_courtyard_archer(sim: GameSim) -> void:
	_clear_soldiers(sim)
	var t: int = sim.warband.type_index(load("res://data/units/archer.tres"))
	sim.warband.spawn_posted(t, Vector2(0.0, _z1(sim) + 1.8), Warband.Post.RESERVE)


func test_courtyard_archers_cannot_reach_the_foot_of_the_wall() -> void:
	var sim := GameSim.new(5, run) # stays in the draft: no towers, no wave
	_lone_courtyard_archer(sim)
	var at := Vector2(0.0, _z0(sim) - cfg.indirect_dead_zone + 1.5)
	_goblins(sim, 1, at, false)
	for i in int(3.0 / DT):
		_pin(sim, 0, at)
		sim.step(_cmd(sim))
	assert_eq(sim.combat.lobs, 0, "inside the dead zone: out of the line of fire")
	assert_eq(sim.combat.projectiles.fired, 0)


func test_courtyard_archers_lob_over_the_wall_and_sometimes_miss() -> void:
	var sim := GameSim.new(5, run) # stays in the draft: no towers, no wave
	_lone_courtyard_archer(sim)
	var at := Vector2(0.0, _z0(sim) - cfg.indirect_dead_zone - 4.0)
	_goblins(sim, 1, at, false)
	for i in int(40.0 / DT):
		sim.horde.hp[0] = 1e6 # a target that never dies, and never moves
		_pin(sim, 0, at)
		sim.step(_cmd(sim))
	var c := sim.combat
	assert_gt(c.lobs, 20, "indirect fire over the wall")
	var miss_rate: float = float(c.lob_misses) / c.lobs
	assert_between(miss_rate, (1.0 - cfg.indirect_hit_chance) - 0.2, (1.0 - cfg.indirect_hit_chance) + 0.2)
	assert_lt(c.projectiles.lob_hits, c.lobs, "not every arrow lands on it")
	assert_gt(c.projectiles.lob_hits, 0)


func test_the_reserve_plugs_the_breaches() -> void:
	var sim := GameSim.new(5, run) # stays in the draft: no wave
	var w := sim.warband
	for i in w.count: # the left and right companies are gone
		if w.post[i] == Warband.Post.WALL and w.post_sec[i] != 1:
			w.kill(i)
	for i in 20:
		sim.step(_cmd(sim))
	_goblins(sim, 4, Vector2(-7.0, _z0(sim) + 0.7))
	_goblins(sim, 4, Vector2(5.0, _z0(sim) + 0.7))
	var spots: PackedVector2Array = sim.horde.pos.slice(0, 8)
	for i in int(1.0 / DT):
		for e in 8:
			_pin(sim, e, spots[e]) # they stand on the walk, and don't go down
			sim.horde.hp[e] = 1e6
		sim.step(_cmd(sim))
	var d := sim.defense
	assert_gt(d.assigned[0], 0, "some go left")
	assert_gt(d.assigned[2], 0, "some go right")
	assert_eq(d.assigned[1], 0, "the gate company holds its own walk")
	assert_gt(d.breach_calls, 0)


func test_enemies_that_get_inside_batter_the_gate() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0, 99)))
	_clear_soldiers(sim)
	var hp0: float = sim.fortress.hp[0]
	_goblins(sim, 4, Vector2(-5.0, _z1(sim) + 2.0))
	for i in int(6.0 / DT):
		sim.step(_cmd(sim, 0, InputCommand.READY if sim.director.phase == WaveDirector.Phase.PREP else InputCommand.NO_BUILD))
	assert_lt(sim.fortress.hp[0], hp0, "nobody guards the gate: they open it from inside")


## Bot metrics (2026-12-18): the cap was on swings per tick, so a crowd hit the gate dozens of
## times a second. Now at most GATE_CROWD batter it at a time.
func test_only_a_few_batter_the_gate_at_a_time() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0, 99)))
	_clear_soldiers(sim)
	var hp0: float = sim.fortress.hp[0]
	_goblins(sim, 40, Vector2(-1.0, _z1(sim) + 0.6))
	for i in int(6.0 / DT):
		sim.step(_cmd(sim, 0, InputCommand.READY if sim.director.phase == WaveDirector.Phase.PREP else InputCommand.NO_BUILD))
	var goblin: EnemyDef = load("res://data/enemies/goblin.tres")
	var blow: float = goblin.damage * sim.combat.table.mult(goblin.attack_type, DamageTable.Armor.FORTIFIED)
	var most: float = CombatSystem.GATE_CROWD * goblin.attacks_per_sec * blow * 6.0
	assert_gt(hp0 - sim.fortress.hp[0], 0.0, "the gate is battered")
	assert_lt(hp0 - sim.fortress.hp[0], most * 1.4, "but only by about %d at a time (uncapped: ~8x this)" % CombatSystem.GATE_CROWD)


# --- Abilities -----------------------------------------------------------------------------------

func test_brace_is_a_timed_tap_with_a_cooldown() -> void:
	var sim := GameSim.new(5, run)
	sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_BRACE))
	assert_true(sim.combat.brace, "braced at once")
	assert_almost_eq(sim.combat.brace_cooldown, cfg.brace_cooldown_s, 2.0 * DT)
	for i in int((cfg.brace_duration_s + 0.2) / DT):
		sim.step(_cmd(sim))
	assert_false(sim.combat.brace, "the shield wall drops after its time")
	var cd: float = sim.combat.brace_cooldown
	sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_BRACE))
	assert_false(sim.combat.brace, "still cooling down")
	assert_lt(sim.combat.brace_cooldown, cd)


func test_volley_makes_archers_shoot_faster() -> void:
	var shots := []
	for use_volley in [false, true]:
		var sim := GameSim.new(5, run)
		sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
		sim.step(_cmd(sim, 0, InputCommand.READY))
		_run_until(sim, func() -> bool: return sim.combat.projectiles.count > 0, 20.0)
		var before: int = sim.combat.projectiles.fired
		if use_volley:
			sim.step(InputCommand.make(sim.tick, 0, InputCommand.ABILITY_VOLLEY))
			assert_gt(sim.combat.volley_t, 0.0)
		for i in int(cfg.volley_duration_s / DT):
			sim.step(_cmd(sim))
		shots.append(sim.combat.projectiles.fired - before)
	assert_gt(shots[1], shots[0], "more arrows in the air during a Volley (%d vs %d)" % [shots[1], shots[0]])


# --- The hero on the keep ------------------------------------------------------------------------

func _hero(sim: GameSim) -> int:
	for i in sim.warband.count:
		if sim.warband.types[sim.warband.type_idx[i]].is_hero:
			return i
	return -1


func test_the_hero_stands_on_the_keep_and_stays_after_a_fall_back() -> void:
	var sim := GameSim.new(5, run)
	var h: int = _hero(sim)
	assert_almost_eq(sim.warband.pos[h].y, sim.fortress.hero_post_z(), 0.01, "starts on the keep")
	assert_gt(sim.fortress.hero_post_z() - sim.anchor_z, 2.0 * cfg.ring_gap, "far behind the army")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	for i in int(3.0 / DT):
		sim.step(_cmd(sim))
	h = _hero(sim)
	assert_almost_eq(sim.warband.pos[h].x, 0.0, 0.3, "centre of the keep")
	assert_almost_eq(sim.warband.pos[h].y, sim.fortress.hero_post_z(), 0.3)
	sim.fortress.damage(sim.fortress.hp[0])
	for i in int(3.0 / DT):
		sim.step(_cmd(sim))
	h = _hero(sim)
	assert_almost_eq(sim.warband.pos[h].y, sim.fortress.hero_post_z(), 0.3, "still on the keep")


func test_the_hero_holds_fire_until_the_horde_breaks_through_to_the_keep() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	_run_until(sim, func() -> bool: return sim.horde.alive_count() > 20, 15.0)
	for i in int(4.0 / DT):
		sim.step(_cmd(sim))
	assert_false(sim.combat.hero_gun_on)
	assert_eq(sim.combat._next_gun_tick, 0, "no bolt fired while the outer walls stand")
	sim.fortress.damage(sim.fortress.hp[0])
	sim.fortress.damage(sim.fortress.hp[1])
	var joined := [false]
	for i in int(6.0 / DT):
		sim.step(_cmd(sim))
		for e in sim.events.drain():
			if e["kind"] == &"hero_joins":
				joined[0] = true
	assert_true(sim.combat.hero_gun_on, "the keep is the last wall: the hero fires")
	assert_true(joined[0])
	assert_gt(sim.combat._next_gun_tick, 0, "bolts fired")


func test_the_hero_shoots_from_the_keep_far_enough_to_reach_the_field() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	var reach: float = sim.fortress.hero_post_z() - (sim.fortress.ring_z[0] - cfg.wave_spawn_ahead * 0.5)
	assert_gt(cfg.siege_hero_gun_range, reach, "the gun covers the near half of the field")
	assert_eq(sim.combat.hero_gun_range, cfg.siege_hero_gun_range)


func test_waves_spawn_ahead_of_the_standing_wall() -> void:
	var sim := GameSim.new(5, run)
	sim.fortress.damage(sim.fortress.hp[0]) # the outer wall is already down
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	_run_until(sim, func() -> bool: return sim.horde.alive_count() > 0, 6.0)
	var front: float = -INF # the horde's front rank; the rest of the mob stands behind it
	for i in sim.horde.count:
		front = maxf(front, sim.horde.pos[i].y)
	assert_almost_eq(front, sim.fortress.standing_z() - cfg.wave_spawn_ahead, 1.5)


# --- Walls under attack --------------------------------------------------------------------------

func test_enemies_with_no_army_in_reach_hit_the_wall_and_it_falls_back_to_the_next() -> void:
	var sim := GameSim.new(5, run)
	sim.warband.remove_units(sim.warband.army_count()) # no soldiers to block: only the hero remains
	var goblin: EnemyDef = load("res://data/enemies/goblin.tres")
	var gi: int = sim.horde.type_index(goblin)
	# A pack straight at the outer wall, in the right lane (nobody holds it).
	var types := PackedInt32Array()
	for i in 12:
		types.append(gi)
	_force_offer(sim, &"masons") # a pick that shoots nobody
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	var grp: int = sim.director.alloc_group()
	EncounterTrack.spawn_blob(types, Vector2(cfg.lane_half_width * 2.0 / 3.0, sim.fortress.ring_z[0] - 3.0),
		grp, sim.horde, SeededRng.new(1), cfg.lane_half_width)
	sim.horde.group_awake[grp] = 1
	var hp0: float = sim.fortress.hp[0]
	for i in int(3.0 / DT):
		sim.step(_cmd(sim))
	assert_lt(sim.fortress.hp[0], hp0, "the wall takes hits")
	# Break the outer wall: the army falls back to the inner one.
	var z_before: float = sim.anchor_z
	sim.fortress.damage(sim.fortress.hp[0])
	for i in int(3.0 / DT):
		sim.step(_cmd(sim))
	assert_eq(sim.fortress.ring, 1)
	assert_almost_eq(sim.anchor_z - z_before, cfg.ring_gap, 0.5, "army fell back one ring")


func test_losing_the_keep_ends_the_siege() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	_run_until(sim, func() -> bool: return sim.director.phase == WaveDirector.Phase.FIGHT, 5.0)
	sim.fortress.damage(1e6)
	sim.fortress.damage(1e6)
	sim.fortress.hp[2] = 1.0
	for i in sim.warband.count: # nobody left to hold the gate
		if not sim.warband.types[sim.warband.type_idx[i]].is_hero:
			sim.warband.kill(i)
	_run_until(sim, func() -> bool: return sim.director.phase == WaveDirector.Phase.LOST, 60.0)
	assert_eq(sim.director.phase, WaveDirector.Phase.LOST)
	var t: int = sim.tick
	var enemies := sim.horde.pos.duplicate()
	var soldiers := sim.warband.pos.duplicate()
	sim.step(_cmd(sim))
	assert_eq(sim.tick, t + 1)
	assert_eq(sim.horde.pos, enemies, "the field freezes once the siege is over")
	assert_eq(sim.warband.pos, soldiers)


## Balance is in flux (D23: the player is meant to be overwhelmed), so this only checks that a whole
## siege plays out to an end with a sensible player; the win rates live in the bot table (devlog).
func test_a_full_siege_plays_to_an_end() -> void:
	var sim := GameSim.new(5, run)
	var waves := [0]
	var end: int = int(900.0 / DT)
	while sim.tick < end and sim.director.phase < WaveDirector.Phase.WON:
		var c := _cmd(sim, 0, smart_order(sim))
		if sim.director.wave >= 2 and sim.director.phase == WaveDirector.Phase.BUILD and sim.vanguard == GameSim.Vanguard.HOLDING:
			c.ability_id = InputCommand.ABILITY_RETREAT
		sim.step(c)
		for e in sim.events.drain():
			if e["kind"] == &"wave_cleared":
				waves[0] += 1
	assert_true(sim.director.phase == WaveDirector.Phase.WON or sim.director.phase == WaveDirector.Phase.LOST,
		"won or lost, not stuck (reached wave %d)" % (waves[0] + 1))
	assert_gt(waves[0], 0, "it holds at least the first wave")


# --- Replay --------------------------------------------------------------------------------------

func test_a_siege_with_draft_picks_replays_bit_for_bit() -> void:
	var sim := GameSim.new(21, run)
	var log_ := CommandLog.new(21)
	var end: int = int(70.0 / DT)
	while sim.tick < end:
		var steer: int = [0, InputCommand.STEER_MAX, -InputCommand.STEER_MAX][(sim.tick / 90) % 3]
		var b: int = InputCommand.NO_BUILD
		if sim.director.phase == WaveDirector.Phase.BUILD:
			b = InputCommand.build_value(sim.tick % 3, sim.tick % 6)
		elif sim.director.phase == WaveDirector.Phase.PREP and sim.tick % 2 == 0:
			b = InputCommand.READY
		var c := _cmd(sim, steer, b)
		c.ability_id = [InputCommand.NO_ABILITY, InputCommand.ABILITY_BRACE, InputCommand.ABILITY_VOLLEY,
			InputCommand.ABILITY_CHARGE][(sim.tick / 45) % 4] if sim.tick % 45 == 0 else InputCommand.NO_ABILITY
		if sim.tick == int(50.0 / DT):
			c.ability_id = InputCommand.ABILITY_RETREAT
		log_.record(c)
		sim.step(c)
	assert_gt(sim.director.picked.size(), 1, "several cards were taken")
	assert_gt(sim.combat.volleys, 0, "abilities were used")
	assert_ne(sim.vanguard, GameSim.Vanguard.HOLDING, "the retreat was sounded (or the vanguard fell)")
	var restored := CommandLog.from_dict(JSON.parse_string(JSON.stringify(log_.to_dict())))
	var again := GameSim.new(21, run)
	var c2 := InputCommand.new()
	while again.tick < end:
		again.step(restored.command_at(again.tick, c2))
	assert_eq(again.state_hash(), sim.state_hash())
	assert_eq(again.director.picked, sim.director.picked)


# --- Ballista and levels (D24, D25) ----------------------------------------------------------------

func test_the_ballista_hunts_big_enemies_with_siege_bolts() -> void:
	var sim := GameSim.new(5, run) # stays in the draft: only these enemies
	_clear_soldiers(sim)
	var ballista: TowerDef = load("res://data/towers/ballista.tres")
	assert_eq(ballista.attack_type, DamageTable.Attack.SIEGE)
	assert_ne(ballista.prefers_armor & (1 << DamageTable.Armor.HEAVY), 0)
	var spot: int = sim.fortress.build(1, ballista)
	var p: Vector2 = sim.fortress.spot_pos[spot]
	var grp: int = sim.director.alloc_group()
	var gt: int = sim.horde.type_index(load("res://data/enemies/goblin.tres"))
	var goblins: Array[int] = []
	for k in 6: # small fry close to the ballista (off the bolt's line)...
		goblins.append(sim.horde.spawn(gt, p + Vector2(-6.0 + k * 0.8, -8.0), grp))
	var ogre := _engine(sim, "ogre", p + Vector2(6.0, -25.0)) # ...and an ogre much farther off
	sim.horde.group_awake[grp] = 1
	var def: EnemyDef = sim.horde.types[sim.horde.type_idx[ogre]]
	var hp0: float = sim.horde.hp[ogre]
	var end: int = sim.tick + int(3.0 / DT)
	while sim.tick < end and sim.horde.hp[ogre] == hp0:
		for k in goblins.size():
			_pin(sim, goblins[k], p + Vector2(-6.0 + k * 0.8, -8.0))
		_pin(sim, ogre, p + Vector2(6.0, -25.0))
		sim.step(_cmd(sim))
	assert_eq(sim.fortress.tower_shots, 1, "its first bolt went to the ogre")
	assert_almost_eq(hp0 - sim.horde.hp[ogre], ballista.damage * 1.5 * DamageTable.armor_factor(def.armor), 0.01,
		"Siege vs Heavy: 150%, less 15% for its armor 3")
	for e in goblins:
		assert_eq(sim.horde.ustate[e], Horde.UState.ALIVE, "the goblins were left alone")


## A melee pair one step apart but on different levels (rampart above, ground below) never trades
## blows, even with a target already locked on; on the same level they do.
func _blows_between(soldier_at: Vector2, enemy_at: Vector2) -> Vector2:
	var sim := GameSim.new(5, run)
	var w := sim.warband
	var keep: int = -1
	for i in w.count:
		if w.post[i] == Warband.Post.WALL and keep < 0:
			keep = i
		elif not w.types[w.type_idx[i]].is_hero:
			w.kill(i)
	var e := _engine(sim, "ogre", enemy_at)
	w.hp[keep] = 1e6
	sim.horde.hp[e] = 1e6
	w.target_idx[keep] = e
	w.target_id[keep] = sim.horde.ids[e]
	sim.horde.target_idx[e] = keep
	sim.horde.target_id[e] = w.ids[keep]
	for i in int(3.0 / DT):
		w.pos[keep] = soldier_at
		w.prev[keep] = soldier_at
		w.vel[keep] = Vector2.ZERO
		_pin(sim, e, enemy_at)
		sim.step(_cmd(sim))
	return Vector2(1e6 - sim.horde.hp[e], 1e6 - w.hp[keep])


func test_melee_only_fights_on_its_own_level() -> void:
	var sim := GameSim.new(5, run)
	var z0: float = _z0(sim)
	var across: Vector2 = _blows_between(Vector2(-6.0, z0 + 0.4), Vector2(-6.0, z0 - 0.9))
	assert_eq(across, Vector2.ZERO, "rampart soldier and ground ogre can't reach each other")
	var below: Vector2 = _blows_between(Vector2(-6.0, z0 - 2.4), Vector2(-6.0, z0 - 0.9))
	assert_gt(below.x, 0.0, "on the same level the soldier hits it")
	assert_gt(below.y, 0.0, "and it hits back")
