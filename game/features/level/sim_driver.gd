class_name SimDriver
extends Node
## Presentation-side clock for GameSim. Converts real frame time into fixed ticks (accumulator,
## "Fix Your Timestep!"), exposes `alpha` for render interpolation, owns the live InputCommand,
## and can record a run or play one back from a CommandLog.
##
## Presenters read `sim` and `alpha` after `frame_advanced`; they never write sim state.

## Emitted once per rendered frame after 0..MAX_STEPS_PER_FRAME ticks ran.
signal frame_advanced(steps: int)
## Emitted when a playback log runs out of commands (the driver pauses itself).
signal playback_finished

const MAX_STEPS_PER_FRAME: int = 4
const MAX_FRAME_TIME: float = 0.25

var sim: GameSim
## Debug slow-mo / fast-forward. Separate from Engine.time_scale so UI tweens stay normal.
var time_scale: float = 1.0
var paused: bool = false
## Fraction of a tick between the previous and current sim state, in [0, 1).
var alpha: float = 0.0
## Commands recorded this run (null when not recording).
var recording: CommandLog
## When set, commands come from this log instead of live input.
var playback: CommandLog
## Total simulated time dropped because the device fell behind (spiral-of-death guard).
var dropped_time: float = 0.0
## Sim cost per tick (microseconds), gathered for the debug overlay; take_timing() reads and resets.
var _t_steps: int = 0
var _t_usec: int = 0
var _t_max_usec: int = 0

var _accum: float = 0.0
var _cmd := InputCommand.new()
var _steer_x: int = 0
var _pending_ability: int = InputCommand.NO_ABILITY
## Brace button state, held until changed (like steering).
var _brace: int = 0
var _pending_build: int = InputCommand.NO_BUILD


## Starts a new live run. Records commands unless `record` is false.
func start(seed_value: int, run_def: RunDef = null, record: bool = true) -> void:
	sim = GameSim.new(seed_value, run_def)
	recording = CommandLog.new(seed_value) if record else null
	playback = null
	_reset_clock()


## Replays a recorded run with the same content it was recorded with.
func start_playback(log_: CommandLog, run_def: RunDef = null) -> void:
	sim = GameSim.new(log_.run_seed, run_def)
	recording = null
	playback = log_
	_reset_clock()


## Live steering target across the lane, normalized to [-1, 1]. Held until changed.
func set_steer(normalized: float) -> void:
	_steer_x = roundi(clampf(normalized, -1.0, 1.0) * InputCommand.STEER_MAX)


func get_steer() -> float:
	return float(_steer_x) / InputCommand.STEER_MAX


## Live Brace state (true while the button or key is held).
func set_brace(held: bool) -> void:
	_brace = 1 if held else 0


## Queues a siege draft pick (InputCommand.build_value) for the next tick.
func request_build(value: int) -> void:
	_pending_build = value


## Queues a one-shot ability request for the next tick.
func request_ability(ability_id: int) -> void:
	_pending_ability = ability_id


func _process(delta: float) -> void:
	advance(delta)


## Runs as many fixed ticks as `delta` covers (at most MAX_STEPS_PER_FRAME) and updates `alpha`.
## Returns the number of ticks run. Public so tests can drive it without a frame loop.
func advance(delta: float) -> int:
	if sim == null or paused:
		return 0
	_accum += minf(delta, MAX_FRAME_TIME) * time_scale
	var steps: int = 0
	while _accum >= GameSim.DT and steps < MAX_STEPS_PER_FRAME:
		if not _next_command():
			paused = true
			playback_finished.emit()
			break
		_timed_step()
		_accum -= GameSim.DT
		steps += 1
	if _accum >= GameSim.DT and not paused:
		# Still behind after the cap: drop the backlog instead of spiralling.
		dropped_time += _accum - fmod(_accum, GameSim.DT)
		_accum = fmod(_accum, GameSim.DT)
	alpha = clampf(_accum / GameSim.DT, 0.0, 1.0)
	frame_advanced.emit(steps)
	return steps


## Debug: runs exactly one tick now, paused or not. Returns false if a playback log ran out.
func step_once() -> bool:
	if sim == null or not _next_command():
		return false
	_timed_step()
	alpha = 0.0
	frame_advanced.emit(1)
	return true


## Average and worst sim tick cost in ms, and ticks run, since the last call.
func take_timing() -> Vector3:
	var out := Vector3(_t_usec / 1000.0 / maxi(1, _t_steps), _t_max_usec / 1000.0, _t_steps)
	_t_steps = 0
	_t_usec = 0
	_t_max_usec = 0
	return out


func _timed_step() -> void:
	var t0: int = Time.get_ticks_usec()
	sim.step(_cmd)
	var us: int = Time.get_ticks_usec() - t0
	_t_steps += 1
	_t_usec += us
	_t_max_usec = maxi(_t_max_usec, us)
	if recording != null:
		recording.record(_cmd)


## Fills _cmd for the sim's current tick. Returns false when a playback log is exhausted.
func _next_command() -> bool:
	if playback != null:
		if sim.tick >= playback.length():
			return false
		playback.command_at(sim.tick, _cmd)
		return true
	_cmd.tick = sim.tick
	_cmd.steer_x = _steer_x
	_cmd.ability_id = _pending_ability
	_cmd.brace = _brace
	_cmd.build = _pending_build
	_pending_ability = InputCommand.NO_ABILITY # one-shot
	_pending_build = InputCommand.NO_BUILD
	return true


func _reset_clock() -> void:
	_accum = 0.0
	alpha = 0.0
	dropped_time = 0.0
	paused = false
	_pending_ability = InputCommand.NO_ABILITY
	_pending_build = InputCommand.NO_BUILD
