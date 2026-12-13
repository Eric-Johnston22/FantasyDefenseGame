extends GutTest
## Determinism: the same seed and commands always produce the same state, independent of
## frame rate; replays reproduce runs. (Golden-seed hashes across builds come later, in tests/golden.)

const TICKS: int = 3000 # 100 s at 30 Hz with a full greybox army
const RUN_PATH := "res://data/runs/greybox_run.tres"


## Deterministic "bot": weaves across the lane with occasional ability taps.
func _bot_command(tick: int, rng: SeededRng) -> InputCommand:
	var steer: int = rng.randi_range(-1000, 1000) if tick % 45 == 0 else -1
	var ability: int = 1 if rng.chance(0.002) else InputCommand.NO_ABILITY
	return InputCommand.make(tick, steer, ability)


func _play(seed_value: int, bot_seed: int) -> GameSim:
	var sim := GameSim.new(seed_value, load(RUN_PATH) as RunDef)
	var bot := SeededRng.new(bot_seed)
	var held: int = 0
	for t in TICKS:
		_army_script(sim, t)
		var c := _bot_command(t, bot)
		if c.steer_x != -1:
			held = c.steer_x
		c.steer_x = held
		sim.step(c)
	return sim


func test_same_seed_and_input_same_state() -> void:
	assert_eq(_play(123, 9).state_hash(), _play(123, 9).state_hash())


func test_different_input_different_state() -> void:
	assert_ne(_play(123, 9).state_hash(), _play(123, 10).state_hash())


func test_different_seed_different_state() -> void:
	assert_ne(_play(123, 9).state_hash(), _play(124, 9).state_hash())


func test_frame_rate_does_not_change_the_run() -> void:
	# Record a live run at 60 fps, then replay it at very different, uneven frame rates.
	var live := SimDriver.new()
	add_child_autofree(live)
	live.set_process(false)
	live.start(5)
	for f in 1200:
		live.set_steer(sin(f * 0.03))
		live.advance(1.0 / 60.0)
	var log_dict: Dictionary = live.recording.to_dict()
	var jitter := SeededRng.new(3)
	for mode in ["30fps", "144fps", "jitter"]:
		var d := SimDriver.new()
		add_child_autofree(d)
		d.set_process(false)
		d.start_playback(CommandLog.from_dict(log_dict))
		while not d.paused:
			match mode:
				"30fps": d.advance(1.0 / 30.0)
				"144fps": d.advance(1.0 / 144.0)
				_: d.advance(jitter.randf_range(0.002, 0.09))
		assert_eq(d.sim.tick, live.sim.tick, mode)
		assert_eq(d.sim.state_hash(), live.sim.state_hash(), mode)
func test_replay_from_log_matches_live_run() -> void:
	var sim := GameSim.new(77)
	var log_ := CommandLog.new(77)
	var bot := SeededRng.new(1)
	var held: int = 0
	for t in 3000:
		var c := _bot_command(t, bot)
		if c.steer_x != -1:
			held = c.steer_x
		c.steer_x = held
		sim.step(c)
		log_.record(c)
	var again := GameSim.new(log_.run_seed)
	var c2 := InputCommand.new()
	for t in log_.length():
		again.step(log_.command_at(t, c2))
	assert_eq(again.state_hash(), sim.state_hash())


## Gate-like army changes at fixed ticks (stands in for gates until G10).
func _army_script(sim: GameSim, t: int) -> void:
	var wb := sim.warband
	var at := Vector2(sim.anchor_x, sim.anchor_z)
	match t:
		300: wb.add_units(1, 30, at)
		700: wb.multiply(-1, 2.0, at)
		1100: wb.promote(1, 2, 3)
		1500: wb.remove_units(25)
