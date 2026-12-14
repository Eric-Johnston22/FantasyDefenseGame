extends GutTest
## Performance guard for the crowd-vs-horde tick (budget: the whole sim well under 4 ms at the
## design peak of ~120 allies vs ~60 enemies; here 150 vs 150 for headroom). Generous bound so
## slower machines don't fail; the printed number is what to watch.


func test_big_clash_tick_cost() -> void:
	var run_def := (load("res://data/runs/greybox_run.tres") as RunDef).duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as RunDef
	for s in run_def.segments:
		s.encounters.clear()
	var sim := GameSim.new(3, run_def)
	var goblin: EnemyDef = load("res://data/enemies/goblin.tres")
	sim.horde.types.append(goblin)
	sim.horde.max_radius = maxf(sim.horde.max_radius, goblin.radius)
	sim.warband.add_units(1, 136, Vector2.ZERO) # 150 soldiers
	sim.step(InputCommand.make(0, 0))
	var rng := SeededRng.new(4)
	for k in 150:
		sim.horde.spawn(sim.horde.types.size() - 1, Vector2(rng.randf_range(-5.0, 5.0), -6.0 - rng.randf_range(0.0, 12.0)), 0)
	sim.horde.group_awake[0] = 1
	var t0 := Time.get_ticks_usec()
	var n: int = 150
	for k in n:
		sim.step(InputCommand.make(sim.tick, 0))
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0 / n
	gut.p("150 vs 150 clash: %.2f ms per tick (killed %d, lost %d)" % [ms, sim.combat.enemies_killed, sim.combat.units_lost])
	assert_gt(sim.combat.enemies_killed, 0, "the clash actually happened")
	assert_lt(ms, 12.0, "sim tick far over budget")
