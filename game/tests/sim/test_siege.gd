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


## Steps until `pred` is true (or `max_s` seconds pass); always takes offer slot 0 on its spot.
func _run_until(sim: GameSim, pred: Callable, max_s: float = 120.0) -> void:
	var end: int = sim.tick + int(max_s / DT)
	while sim.tick < end and not pred.call():
		var b: int = InputCommand.NO_BUILD
		if sim.director.phase == WaveDirector.Phase.BUILD:
			b = InputCommand.build_value(0)
		sim.step(_cmd(sim, 0, b))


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
	assert_eq(run.card_pool.size(), 8)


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


func test_build_takes_the_nearest_free_spot_when_the_asked_one_is_taken() -> void:
	var f := Fortress.new(cfg)
	var tower: TowerDef = load("res://data/towers/archer_tower.tres")
	assert_eq(f.free_spots(), 6)
	assert_eq(f.build(2, tower), 2)
	var other: int = f.build(2, tower)
	assert_ne(other, 2)
	assert_ne(other, -1)
	assert_eq(f.free_spots(), 4)
	for k in 4:
		f.build(-1, tower)
	assert_eq(f.build(0, tower), -1, "no free spot left")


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
	for k in 6:
		sim.fortress.build(k, tower)
	for s in 30:
		sim.director.deal(SeededRng.new(s), sim.fortress.free_spots())
		for k in sim.director.offer:
			assert_false(sim.run.card_pool[k].needs_spot())


func test_taking_a_card_starts_the_wave_after_the_prep_pause() -> void:
	var sim := GameSim.new(5, run)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_eq(sim.director.phase, WaveDirector.Phase.PREP)
	_run_until(sim, func() -> bool: return sim.director.phase == WaveDirector.Phase.FIGHT, 5.0)
	assert_almost_eq(sim.elapsed(), cfg.build_prep_s, 2.0 * DT)
	sim.step(_cmd(sim))
	assert_eq(sim.horde.alive_count(), run.waves[0].parts[0].groups[0].count, "wave 1 spawned")


# --- Card effects --------------------------------------------------------------------------------

func test_tower_card_builds_on_the_chosen_spot_and_the_tower_fires() -> void:
	var sim := GameSim.new(5, run)
	_force_offer(sim, &"archer_tower")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0, 0)))
	assert_not_null(sim.fortress.spot_tower[0])
	assert_eq(sim.fortress.free_spots(), 5)
	_run_until(sim, func() -> bool: return sim.fortress.tower_shots > 0, 40.0)
	assert_gt(sim.fortress.tower_shots, 0, "the tower shoots at the wave")


func test_muster_and_barracks_add_soldiers() -> void:
	var sim := GameSim.new(5, run)
	var militia := sim.warband.type_index(load("res://data/units/militia.tres"))
	var before: int = sim.warband.count_of(militia)
	_force_offer(sim, &"militia_muster")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_eq(sim.warband.count_of(militia), before + 12)
	# Barracks pays out at the start of every wave, not when taken.
	sim = GameSim.new(5, run)
	_force_offer(sim, &"barracks")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_eq(sim.warband.count_of(militia), before)
	_run_until(sim, func() -> bool: return sim.director.phase == WaveDirector.Phase.FIGHT, 5.0)
	assert_eq(sim.warband.count_of(militia), before + 4)


func test_fire_arrows_sets_the_ranged_rune() -> void:
	var sim := GameSim.new(5, run)
	_force_offer(sim, &"fire_arrows")
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	assert_not_null(sim.runes_by_role[UnitDef.Role.RANGED])


# --- Walls under attack --------------------------------------------------------------------------

func test_enemies_with_no_army_in_reach_hit_the_wall_and_it_falls_back_to_the_next() -> void:
	var sim := GameSim.new(5, run)
	sim.warband.remove_units(sim.warband.army_count()) # no soldiers to block: only the hero remains
	var goblin: EnemyDef = load("res://data/enemies/goblin.tres")
	var gi: int = sim.horde.type_index(goblin)
	# A pack straight at the outer wall, in the right lane (away from the army in the middle).
	var types := PackedInt32Array()
	for i in 12:
		types.append(gi)
	sim.step(_cmd(sim, 0, InputCommand.build_value(0)))
	var grp: int = sim.director.alloc_group()
	EncounterTrack.spawn_blob(types, Vector2(cfg.lane_half_width * 2.0 / 3.0, sim.fortress.ring_z[0] - 3.0),
		grp, sim.horde, SeededRng.new(1), cfg.lane_half_width)
	sim.horde.group_awake[grp] = 1
	var hp0: float = sim.fortress.hp[0]
	for i in int(3.0 / DT):
		sim.step(_cmd(sim, -InputCommand.STEER_MAX)) # the army walks away to the left lane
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
	_run_until(sim, func() -> bool: return sim.director.phase == WaveDirector.Phase.LOST, 60.0)
	assert_eq(sim.director.phase, WaveDirector.Phase.LOST)
	var t: int = sim.tick
	var enemies := sim.horde.pos.duplicate()
	var soldiers := sim.warband.pos.duplicate()
	sim.step(_cmd(sim))
	assert_eq(sim.tick, t + 1)
	assert_eq(sim.horde.pos, enemies, "the field freezes once the siege is over")
	assert_eq(sim.warband.pos, soldiers)


func test_a_full_siege_can_be_won() -> void:
	var sim := GameSim.new(7, run)
	var won := [false]
	var waves := [0]
	var end: int = int(600.0 / DT)
	while sim.tick < end and sim.director.phase < WaveDirector.Phase.WON:
		var b: int = InputCommand.NO_BUILD
		if sim.director.phase == WaveDirector.Phase.BUILD:
			# A sensible player who never steers: soldiers first, then towers.
			var slot: int = _slot_of(sim, CardDef.Effect.ADD_UNITS)
			if slot < 0:
				slot = _slot_of(sim, CardDef.Effect.TOWER)
			b = InputCommand.build_value(maxi(slot, 0))
		sim.step(_cmd(sim, 0, b))
		for e in sim.events.drain():
			if e["kind"] == &"wave_cleared":
				waves[0] += 1
			if e["kind"] == &"siege_won":
				won[0] = true
	assert_true(won[0], "seed 7 with a sensible draft holds the keep (reached wave %d)" % (waves[0] + 1))
	assert_eq(waves[0], 6)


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
		var c := _cmd(sim, steer, b)
		log_.record(c)
		sim.step(c)
	assert_gt(sim.director.picked.size(), 1, "several cards were taken")
	var restored := CommandLog.from_dict(JSON.parse_string(JSON.stringify(log_.to_dict())))
	var again := GameSim.new(21, run)
	var c2 := InputCommand.new()
	while again.tick < end:
		again.step(restored.command_at(again.tick, c2))
	assert_eq(again.state_hash(), sim.state_hash())
	assert_eq(again.director.picked, sim.director.picked)
