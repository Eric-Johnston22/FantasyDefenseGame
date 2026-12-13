class_name CommandLog
extends RefCounted
## Records the InputCommand of every tick so a run can be replayed exactly (same build).
## Steering is dense (one int per tick, ~9,000 for a 5 min run); abilities are sparse.

const FORMAT_VERSION: int = 1

var run_seed: int = 0
var steer := PackedInt32Array()        # index = tick
var ability_ticks := PackedInt32Array() # sorted ascending
var ability_ids := PackedInt32Array()


func _init(seed_value: int = 0) -> void:
	run_seed = seed_value


## Appends the command for the next tick. Commands must arrive in tick order with no gaps.
func record(cmd: InputCommand) -> void:
	assert(cmd.tick == steer.size(), "CommandLog.record: expected tick %d, got %d" % [steer.size(), cmd.tick])
	steer.append(cmd.steer_x)
	if cmd.ability_id != InputCommand.NO_ABILITY:
		ability_ticks.append(cmd.tick)
		ability_ids.append(cmd.ability_id)


func length() -> int:
	return steer.size()


## Fills `into` with the recorded command for `tick` (reuses the object: no per-tick allocation).
func command_at(tick: int, into: InputCommand) -> InputCommand:
	assert(tick >= 0 and tick < steer.size(), "CommandLog.command_at: tick out of range")
	into.tick = tick
	into.steer_x = steer[tick]
	into.ability_id = InputCommand.NO_ABILITY
	var i: int = ability_ticks.bsearch(tick)
	if i < ability_ticks.size() and ability_ticks[i] == tick:
		into.ability_id = ability_ids[i]
	return into


func to_dict() -> Dictionary:
	return {
		"format": FORMAT_VERSION,
		"seed": run_seed,
		"steer": Array(steer),
		"ability_ticks": Array(ability_ticks),
		"ability_ids": Array(ability_ids),
	}


static func from_dict(d: Dictionary) -> CommandLog:
	assert(int(d.get("format", 0)) == FORMAT_VERSION, "CommandLog: unsupported format")
	var log_ := CommandLog.new(int(d["seed"]))
	log_.steer = PackedInt32Array(d["steer"])
	log_.ability_ticks = PackedInt32Array(d["ability_ticks"])
	log_.ability_ids = PackedInt32Array(d["ability_ids"])
	return log_
