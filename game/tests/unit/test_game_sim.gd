extends GutTest
## GameSim: fixed-tick anchor movement and steering (G05).


func _run(sim: GameSim, ticks: int, steer: int) -> void:
	for i in ticks:
		sim.step(InputCommand.make(sim.tick, steer))


func test_tick_and_elapsed_advance() -> void:
	var sim := GameSim.new(1)
	_run(sim, 45, 0)
	assert_eq(sim.tick, 45)
	assert_almost_eq(sim.elapsed(), 1.5, 0.000001)


func test_timeline_advances_while_the_army_holds_its_line() -> void:
	var sim := GameSim.new(1)
	_run(sim, GameSim.TICK_RATE, 0) # one second
	assert_almost_eq(sim.distance, sim.config.run_speed, 0.0001)
	assert_almost_eq(sim.anchor_z, 0.0, 0.000001, "the army defends its keep: it never moves forward")
	assert_almost_eq(sim.anchor_x, 0.0, 0.000001, "no steer, no drift")


func test_steer_reaches_target_and_never_leaves_limit() -> void:
	var sim := GameSim.new(1)
	for i in 90:
		sim.step(InputCommand.make(sim.tick, InputCommand.STEER_MAX))
		assert_true(sim.anchor_x <= sim.config.steer_limit + 0.000001)
	assert_almost_eq(sim.anchor_x, sim.config.steer_limit, 0.01)
	_run(sim, 90, -InputCommand.STEER_MAX)
	assert_almost_eq(sim.anchor_x, -sim.config.steer_limit, 0.01)


func test_sideways_speed_is_capped() -> void:
	var sim := GameSim.new(1)
	var max_step: float = sim.config.steer_max_speed * GameSim.DT
	for i in 30:
		var before: float = sim.anchor_x
		sim.step(InputCommand.make(sim.tick, InputCommand.STEER_MAX))
		assert_true(absf(sim.anchor_x - before) <= max_step + 0.000001, "moved faster than steer_max_speed")


func test_releasing_input_holds_position() -> void:
	var sim := GameSim.new(1)
	_run(sim, 60, 500)
	var x: float = sim.anchor_x
	_run(sim, 60, 500) # same held target
	assert_almost_eq(sim.anchor_x, x, 0.001)


func test_prev_state_is_previous_tick() -> void:
	var sim := GameSim.new(1)
	_run(sim, 10, 800)
	var x: float = sim.anchor_x
	var z: float = sim.anchor_z
	sim.step(InputCommand.make(sim.tick, 800))
	assert_eq(sim.prev_anchor_x, x)
	assert_eq(sim.prev_anchor_z, z)


func test_anchor_at_interpolates_between_ticks() -> void:
	var sim := GameSim.new(1)
	_run(sim, 5, 1000)
	var a: Vector3 = sim.anchor_at(0.0)
	var b: Vector3 = sim.anchor_at(1.0)
	var mid: Vector3 = sim.anchor_at(0.5)
	assert_almost_eq(a.z, sim.prev_anchor_z, 0.000001)
	assert_almost_eq(b.z, sim.anchor_z, 0.000001)
	assert_almost_eq(mid.x, (sim.prev_anchor_x + sim.anchor_x) * 0.5, 0.000001)


func test_ability_request_is_one_tick() -> void:
	var sim := GameSim.new(1)
	sim.step(InputCommand.make(0, 0, 1))
	assert_eq(sim.ability_request, 1)
	sim.step(InputCommand.make(1, 0))
	assert_eq(sim.ability_request, InputCommand.NO_ABILITY)


func test_seed_sets_rng_streams() -> void:
	var a := GameSim.new(1)
	var b := GameSim.new(2)
	assert_ne(a.combat_rng.state, b.combat_rng.state)
	assert_ne(a.combat_rng.state, a.boon_rng.state, "streams of one run are independent")
	assert_ne(a.state_hash(), b.state_hash())
