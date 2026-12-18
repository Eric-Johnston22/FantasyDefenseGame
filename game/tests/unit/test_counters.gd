extends GutTest
## G15: counter rules. Troll regen (blocked by fire hits and Burning), skeleton reassembly (none if
## burning or fire-killed, capped), troll cleave.

const DT: float = GameSim.DT

var militia: UnitDef
var skeleton: EnemyDef
var troll: EnemyDef
var cfg: RunConfig


func before_each() -> void:
	militia = load("res://data/units/militia.tres")
	# Mechanics tests: pin the numbers they were written with, so tuning the data (D27) doesn't
	# move them. test_content checks the live tuning.
	skeleton = (load("res://data/enemies/skeleton.tres") as EnemyDef).duplicate()
	skeleton.max_hp = 30
	skeleton.reassemble_chance = 0.75
	skeleton.reassemble_max = 2
	troll = (load("res://data/enemies/troll.tres") as EnemyDef).duplicate()
	troll.max_hp = 400
	troll.regen_per_sec = 20.0
	cfg = RunConfig.new()


func _arena(enemies: Array[EnemyDef], seed_value: int = 1) -> Array:
	return [Warband.new([militia] as Array[UnitDef], cfg, SeededRng.new(1)), Horde.new(enemies, cfg),
		CombatSystem.new(cfg, SeededRng.new(seed_value))]


## Full ticks in GameSim order: horde.step (bone piles rise there), then combat.
func _ticks(a: Array, n: int) -> void:
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	for k in n:
		h.step(DT, a[0], Vector2.ZERO)
		c.step(k, k * DT, a[0], h, Vector2.ZERO)


func _hit(a: Array, e: int, amount: float, element: int = RuneDef.Element.NONE, burn_dps: float = 0.0) -> void:
	var h: Horde = a[1]
	(a[2] as CombatSystem).horde_dq.push(e, h.ids[e], amount, element, DamageQueue.SRC_PROJECTILE, burn_dps, 4.0 if burn_dps > 0.0 else 0.0)


func _sure_skeleton() -> EnemyDef:
	var s: EnemyDef = skeleton.duplicate()
	s.reassemble_chance = 1.0
	return s


func test_troll_regenerates_up_to_max() -> void:
	var a := _arena([troll] as Array[EnemyDef])
	var h: Horde = a[1]
	h.spawn(0, Vector2(0.0, -10.0), 0)
	h.hp[0] = 300.0
	_ticks(a, 30)
	assert_almost_eq(h.hp[0], 320.0, 0.05, "20 HP/s")
	assert_almost_eq((a[2] as CombatSystem).hp_regenerated, 20.0, 0.05)
	h.hp[0] = 395.0
	_ticks(a, 30)
	assert_eq(h.hp[0], 400.0, "capped at max HP")


## A physical hit on a troll, less its armor (D25: % reduction).
func _through_hide(dmg: float) -> float:
	return dmg * DamageTable.armor_factor(troll.armor)


func test_physical_hits_do_not_stop_regen() -> void:
	var a := _arena([troll] as Array[EnemyDef])
	var h: Horde = a[1]
	h.spawn(0, Vector2(0.0, -10.0), 0)
	h.hp[0] = 300.0
	_hit(a, 0, 10.0)
	_ticks(a, 30)
	assert_almost_eq(h.hp[0], 320.0 - _through_hide(10.0), 0.05, "lost 10 less its armor, healed 20 over 1 s")


func test_fire_hit_blocks_regen_for_four_seconds() -> void:
	var a := _arena([troll] as Array[EnemyDef])
	var h: Horde = a[1]
	h.spawn(0, Vector2(0.0, -10.0), 0)
	h.hp[0] = 300.0
	_hit(a, 0, 10.0, RuneDef.Element.FIRE)
	_ticks(a, 115) # 3.8 s
	assert_almost_eq(h.hp[0], 300.0 - _through_hide(10.0) + 20.0 * DT, 0.01, "one regen tick before the hit landed, then none for 4 s")
	_ticks(a, 60)
	assert_gt(h.hp[0], 291.0, "regen is back after 4 s")


func test_burning_blocks_regen_while_burning_and_after() -> void:
	var a := _arena([troll] as Array[EnemyDef])
	var h: Horde = a[1]
	h.spawn(0, Vector2(0.0, -10.0), 0)
	h.hp[0] = 300.0
	_hit(a, 0, 10.0, RuneDef.Element.FIRE, 2.0) # Burning 4 s at 2/s = 8 more
	_ticks(a, 225) # 7.5 s: 4 s burning + 3.5 s of the block after the last DoT tick
	var burned: float = 8.0 * DamageTable.new().elem_mult(RuneDef.Element.FIRE, troll.nature) # trolls fear fire: 150%
	assert_almost_eq(h.hp[0], 300.0 - burned - _through_hide(10.0) + 20.0 * DT, 0.15, "burned for 12 (no armor; one DoT tick of slack), healed only the tick before the hit")
	_ticks(a, 60)
	assert_gt(h.hp[0], 301.5 - burned - _through_hide(10.0), "regen resumes 4 s after the burn ends")


func test_skeleton_collapses_rises_whole_and_runs_out_of_lives() -> void:
	var a := _arena([_sure_skeleton()] as Array[EnemyDef])
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	h.spawn(0, Vector2(0.0, -30.0), 0) # beyond aggro range: stays put
	for life in 2:
		_hit(a, 0, 999.0)
		_ticks(a, 1)
		assert_eq(h.ustate[0], Horde.UState.DOWN, "collapse %d" % (life + 1))
		assert_eq(h.group_alive[0], 1, "a bone pile still counts: the horde isn't broken")
		assert_eq(h.just_cleared.size(), 0)
		_ticks(a, 55)
		assert_eq(h.ustate[0], Horde.UState.DOWN, "still a pile before 2 s")
		_ticks(a, 10)
		assert_eq(h.ustate[0], Horde.UState.ALIVE, "risen after 2 s")
		assert_eq(h.hp[0], 30.0, "at full HP")
		assert_eq(h.revives[0], life + 1)
	_hit(a, 0, 999.0)
	_ticks(a, 1)
	assert_eq(h.ustate[0], Horde.UState.DYING, "third death is final (max 2)")
	assert_eq(c.collapses, 2)
	assert_eq(c.enemies_killed, 1)
	assert_eq(h.just_cleared.size(), 1, "now the horde is broken")


func test_bone_piles_are_not_targets() -> void:
	var a := _arena([_sure_skeleton()] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	h.spawn(0, Vector2(0.0, -30.0), 0)
	_hit(a, 0, 999.0)
	_ticks(a, 1)
	w.spawn(0, Vector2(0.0, -29.0)) # right next to the pile
	_ticks(a, 20)
	assert_eq(w.target_idx[0], -1, "nothing to fight")
	assert_eq(h.ustate[0], Horde.UState.DOWN)


func test_holy_kill_stops_reassembly() -> void:
	var a := _arena([_sure_skeleton()] as Array[EnemyDef])
	var h: Horde = a[1]
	h.spawn(0, Vector2(0.0, -30.0), 0)
	_hit(a, 0, 999.0, RuneDef.Element.HOLY)
	_ticks(a, 1)
	assert_eq(h.ustate[0], Horde.UState.DYING, "struck down by Holy, the dead stay dead (D25)")


func test_fire_no_longer_stops_reassembly() -> void:
	var a := _arena([_sure_skeleton()] as Array[EnemyDef])
	var h: Horde = a[1]
	h.spawn(0, Vector2(0.0, -30.0), 0)
	_hit(a, 0, 999.0, RuneDef.Element.FIRE, 2.0)
	_ticks(a, 1)
	assert_eq(h.ustate[0], Horde.UState.DOWN, "burned bones still rise: that is Holy's job now (D25)")


func test_consecrated_skeleton_killed_by_steel_stays_dead() -> void:
	var a := _arena([_sure_skeleton()] as Array[EnemyDef])
	var h: Horde = a[1]
	h.spawn(0, Vector2(0.0, -30.0), 0)
	_hit(a, 0, 1.0, RuneDef.Element.HOLY)
	_ticks(a, 1)
	assert_gt(h.holy_t[0], 0.0)
	_hit(a, 0, 999.0) # physical, within the Holy window
	_ticks(a, 1)
	assert_eq(h.ustate[0], Horde.UState.DYING)
	assert_eq((a[2] as CombatSystem).collapses, 0)


func test_the_holy_window_runs_out() -> void:
	var a := _arena([_sure_skeleton()] as Array[EnemyDef])
	var h: Horde = a[1]
	h.spawn(0, Vector2(0.0, -30.0), 0)
	_hit(a, 0, 1.0, RuneDef.Element.HOLY)
	_ticks(a, int((CombatSystem.HOLY_WINDOW_S + 0.2) / DT))
	_hit(a, 0, 999.0)
	_ticks(a, 1)
	assert_eq(h.ustate[0], Horde.UState.DOWN, "struck by Holy too long ago: it rises")


func test_reassembly_chance_is_about_three_in_four_and_seeded() -> void:
	var downs: Array[int] = []
	for run in 2:
		var a := _arena([skeleton] as Array[EnemyDef], 99)
		var h: Horde = a[1]
		for k in 200:
			h.spawn(0, Vector2(float(k % 10) - 5.0, -30.0 - float(k / 10)), 0)
		for k in 200:
			_hit(a, k, 999.0)
		_ticks(a, 1)
		downs.append((a[2] as CombatSystem).collapses)
	assert_eq(downs[0], downs[1], "same seed, same rolls")
	assert_between(downs[0], 130, 170, "75% of 200")


func test_troll_cleave_hits_three_in_the_arc() -> void:
	var a := _arena([troll] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	for p in [Vector2(0.0, 0.0), Vector2(0.6, 0.0), Vector2(-0.6, 0.0), Vector2(0.0, 0.6), Vector2(4.0, 0.0)]:
		w.spawn(0, p)
	h.spawn(0, Vector2(0.0, -1.8), 0)
	h.group_awake[0] = 1
	var c: CombatSystem = a[2]
	for k in 40: # one swing (the next is 2 s later); no horde.step, so nobody walks
		c.step(k, k * DT, w, h, Vector2.ZERO)
	var down: int = 0
	for i in w.count:
		if w.ustate[i] != Warband.UState.ALIVE:
			down += 1
	assert_eq(down, 3, "25 damage kills the target and two neighbours (cleave 3)")
	assert_eq(w.ustate[4], Warband.UState.ALIVE, "4 m away: outside the 2 m arc")
