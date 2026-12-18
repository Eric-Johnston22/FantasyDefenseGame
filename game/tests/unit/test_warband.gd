extends GutTest
## Warband (G07): spawning, formation bands, following the anchor, gate operations, capacity.

const RUN_PATH := "res://data/runs/greybox_run.tres"

var sim: GameSim
var wb: Warband
var M: int
var A: int
var K: int
var H: int


func before_each() -> void:
	sim = GameSim.new(1, load(RUN_PATH) as RunDef)
	wb = sim.warband
	M = _t(&"militia")
	A = _t(&"archer")
	K = _t(&"knight")
	H = _t(&"hero")


func _t(id: StringName) -> int:
	for i in wb.types.size():
		if wb.types[i].id == id:
			return i
	return -1


func _run(ticks: int, steer: int = 0) -> void:
	for k in ticks:
		sim.step(InputCommand.make(sim.tick, steer))


func _anchor() -> Vector2:
	return Vector2(sim.anchor_x, sim.anchor_z)


func test_type_table_order() -> void:
	var ids: Array[StringName] = []
	for u in wb.types:
		ids.append(u.id)
	assert_eq(ids, [&"hero", &"militia", &"knight", &"archer"] as Array[StringName])


func test_starting_army() -> void:
	assert_eq(wb.army_count(), 14)
	assert_eq(wb.count_of(M), 10)
	assert_eq(wb.count_of(A), 4)
	assert_true(wb.hero_alive())
	assert_eq(wb.count, 15)


func test_formation_bands() -> void:
	var max_front_z: float = -INF
	var min_mid_z: float = INF
	for i in wb.count:
		var s: Vector2 = wb.slot[i]
		if wb.type_idx[i] == H:
			assert_eq(s, Vector2.ZERO, "hero leads from the anchor")
		elif wb.type_idx[i] == M:
			assert_gt(s.y, 0.0, "melee stands behind the hero (+Z)")
			max_front_z = maxf(max_front_z, s.y)
		elif wb.type_idx[i] == A:
			min_mid_z = minf(min_mid_z, s.y)
	assert_gt(min_mid_z, max_front_z, "archers form up behind the melee band")


func test_slots_are_unique_and_within_max_width() -> void:
	wb.add_units(M, 80, _anchor())
	_run(1)
	var seen := {}
	var half_w: float = (sim.config.max_cols - 1) * 0.5 * sim.config.formation_spacing + sim.config.formation_spacing
	for i in wb.count:
		var key := Vector2i(roundi(wb.slot[i].x * 100), roundi(wb.slot[i].y * 100))
		assert_false(seen.has(key), "two units share a slot")
		seen[key] = true
		assert_true(absf(wb.slot[i].x) <= half_w, "slot wider than max_cols")


func test_units_follow_the_running_anchor() -> void:
	_run(90)
	for i in wb.count:
		var target: Vector2 = _anchor() + wb.slot[i]
		assert_lt(wb.pos[i].distance_to(target), 0.5, "unit %d lags its slot" % i)


func test_units_stay_inside_the_lane_when_steering() -> void:
	var wall: float = sim.config.lane_half_width
	wb.add_units(M, 60, _anchor())
	for k in 120:
		sim.step(InputCommand.make(sim.tick, InputCommand.STEER_MAX))
		for i in wb.count:
			assert_true(absf(wb.pos[i].x) <= wall + 0.05, "unit left the lane: x=%.2f" % wb.pos[i].x)
			if absf(wb.pos[i].x) > wall + 0.05:
				return


func test_add_units_join_the_formation() -> void:
	wb.add_units(M, 10, _anchor())
	assert_eq(wb.count_of(M), 20)
	_run(90)
	for i in wb.count:
		assert_lt(wb.pos[i].distance_to(_anchor() + wb.slot[i]), 0.5)


func test_remove_takes_newest_and_never_the_hero() -> void:
	wb.add_units(A, 3, _anchor())
	assert_eq(wb.remove_units(3), 3)
	assert_eq(wb.count_of(A), 4, "the 3 newest (archers) were removed")
	assert_eq(wb.remove_units(1000), 14)
	assert_eq(wb.army_count(), 0)
	assert_true(wb.hero_alive())


func test_dead_units_are_compacted_after_die_time() -> void:
	wb.remove_units(5)
	assert_eq(wb.count, 15, "dying units stay for their death animation")
	_run(ceili(Warband.DIE_TIME / GameSim.DT) + 1)
	assert_eq(wb.count, 10)


func test_multiply() -> void:
	wb.multiply(-1, 2.0, _anchor())
	assert_eq([wb.count_of(M), wb.count_of(A)], [20, 8])
	wb.multiply(A, 1.5, _anchor())
	assert_eq(wb.count_of(A), 12)
	wb.multiply(A, 1.5, _anchor()) # 12 * 1.5 = 18
	assert_eq(wb.count_of(A), 18)
	assert_true(wb.hero_alive())
	assert_eq(wb.count_of(H), 1, "multiplying never clones the hero")


func test_promote_three_to_one() -> void:
	assert_eq(wb.promote(M, K, 3), 3)
	assert_eq([wb.count_of(M), wb.count_of(K)], [1, 3])
	for i in wb.count:
		if wb.type_idx[i] == K and wb.is_alive(i):
			assert_eq(wb.hp[i], 90.0, "full-health militia become full-health knights")


func test_capacity_overflow_goes_to_reserve_and_refills() -> void:
	var n0: int = wb.army_count()
	wb.add_units(M, Warband.CAPACITY + 100, _anchor())
	assert_eq(wb.count, Warband.CAPACITY)
	assert_eq(wb.army_count(), n0 + Warband.CAPACITY + 100, "reserves count toward the army")
	wb.remove_units(50, M) # reserves go first
	assert_eq(wb.army_count(), n0 + Warband.CAPACITY + 50)
	assert_eq(wb.count, Warband.CAPACITY)


func test_bare_sim_has_empty_army() -> void:
	var bare := GameSim.new(1)
	assert_eq(bare.warband.count, 0)
	bare.step(InputCommand.make(0, 0))
	assert_eq(bare.warband.army_count(), 0)


func test_state_hash_covers_the_army() -> void:
	var other := GameSim.new(1, load(RUN_PATH) as RunDef)
	assert_eq(sim.state_hash(), other.state_hash())
	wb.add_units(M, 1, _anchor())
	assert_ne(sim.state_hash(), other.state_hash())
