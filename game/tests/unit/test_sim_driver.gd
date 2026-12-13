extends GutTest
## SimDriver: accumulator, alpha, spiral-of-death guard, pause, time scale, record/playback.

const DT: float = GameSim.DT


func _driver() -> SimDriver:
	var d := SimDriver.new()
	add_child_autofree(d)
	d.set_process(false) # tests call advance() directly
	d.start(7)
	return d


func test_one_tick_per_dt() -> void:
	var d := _driver()
	assert_eq(d.advance(DT), 1)
	assert_eq(d.sim.tick, 1)
	assert_eq(d.advance(DT * 0.5), 0)
	assert_eq(d.advance(DT * 0.5), 1)
	assert_eq(d.sim.tick, 2)


func test_alpha_is_leftover_fraction() -> void:
	var d := _driver()
	d.advance(DT * 1.5)
	assert_almost_eq(d.alpha, 0.5, 0.0001)
	assert_true(d.alpha >= 0.0 and d.alpha < 1.0)


func test_slow_frame_is_capped_and_backlog_dropped() -> void:
	var d := _driver()
	var steps: int = d.advance(1.0) # clamped to MAX_FRAME_TIME, then capped at MAX_STEPS_PER_FRAME
	assert_eq(steps, SimDriver.MAX_STEPS_PER_FRAME)
	assert_gt(d.dropped_time, 0.0)
	assert_true(d.alpha < 1.0)
	assert_eq(d.advance(0.0), 0, "the dropped backlog must not run next frame")


func test_pause_stops_ticks() -> void:
	var d := _driver()
	d.paused = true
	assert_eq(d.advance(1.0), 0)
	assert_eq(d.sim.tick, 0)


func test_time_scale() -> void:
	var d := _driver()
	d.time_scale = 2.0
	assert_eq(d.advance(DT), 2)
	d.time_scale = 0.5
	assert_eq(d.advance(DT), 0)
	assert_eq(d.advance(DT), 1)


func test_records_steer_and_one_shot_ability() -> void:
	var d := _driver()
	d.set_steer(0.25)
	d.request_ability(3)
	d.advance(DT * 3.0)
	assert_eq(d.recording.length(), 3)
	assert_eq(d.recording.steer, PackedInt32Array([250, 250, 250]))
	assert_eq(d.recording.ability_ticks, PackedInt32Array([0]), "ability is consumed by one tick")


func test_playback_reproduces_the_run() -> void:
	var live := _driver()
	for f in 200:
		live.set_steer(sin(f * 0.1))
		if f == 50:
			live.request_ability(1)
		live.advance(1.0 / 60.0)
	var replay := SimDriver.new()
	add_child_autofree(replay)
	replay.set_process(false)
	replay.start_playback(CommandLog.from_dict(live.recording.to_dict()))
	watch_signals(replay)
	while not replay.paused:
		replay.advance(1.0 / 45.0) # different frame rate on purpose
	assert_signal_emitted(replay, "playback_finished")
	assert_eq(replay.sim.tick, live.sim.tick)
	assert_eq(replay.sim.state_hash(), live.sim.state_hash())
