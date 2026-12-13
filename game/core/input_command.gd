class_name InputCommand
extends RefCounted
## One tick of player intent (Command pattern). The sim consumes exactly one per tick; recording
## them gives a replay. Values are quantized ints so playback reproduces a run exactly.

const STEER_MAX: int = 1000
const NO_ABILITY: int = -1

var tick: int = 0
## Absolute steer target across the lane: -1000 = full left, +1000 = full right.
## Presentation turns relative finger drags into this target; releasing the finger keeps it.
var steer_x: int = 0
## One-shot ability request this tick, or NO_ABILITY.
var ability_id: int = NO_ABILITY


static func make(tick_value: int, steer: int, ability: int = NO_ABILITY) -> InputCommand:
	var c := InputCommand.new()
	c.tick = tick_value
	c.steer_x = clampi(steer, -STEER_MAX, STEER_MAX)
	c.ability_id = ability
	return c


## Sets the steer target from a normalized value in [-1, 1] (clamped, then quantized).
func set_steer_normalized(v: float) -> void:
	steer_x = roundi(clampf(v, -1.0, 1.0) * STEER_MAX)


func steer_normalized() -> float:
	return float(steer_x) / STEER_MAX


func encode() -> PackedInt32Array:
	return PackedInt32Array([tick, steer_x, ability_id])


static func decode(data: PackedInt32Array) -> InputCommand:
	assert(data.size() == 3, "InputCommand.decode: expected 3 ints")
	return InputCommand.make(data[0], data[1], data[2])
