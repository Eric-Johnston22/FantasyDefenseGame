class_name InputCommand
extends RefCounted
## One tick of player intent (Command pattern). The sim consumes exactly one per tick; recording
## them gives a replay. Values are quantized ints so playback reproduces a run exactly.

const STEER_MAX: int = 1000
const NO_ABILITY: int = -1
## Ability ids (append, never renumber: they are in replay logs).
const ABILITY_CHARGE: int = 1
## Siege draft: `build` = card slot * BUILD_SLOT + spot index (NO_SPOT for cards without a spot).
const NO_BUILD: int = -1
const BUILD_SLOT: int = 100
const NO_SPOT: int = 99

var tick: int = 0
## Absolute steer target across the lane: -1000 = full left, +1000 = full right.
## Presentation turns relative finger drags into this target; releasing the finger keeps it.
var steer_x: int = 0
## One-shot ability request this tick, or NO_ABILITY.
var ability_id: int = NO_ABILITY
## 1 while the Brace button is held (melee shield wall), else 0.
var brace: int = 0
## Siege draft pick this tick (see BUILD_SLOT), or NO_BUILD.
var build: int = NO_BUILD


static func make(tick_value: int, steer: int, ability: int = NO_ABILITY, brace_held: int = 0) -> InputCommand:
	var c := InputCommand.new()
	c.tick = tick_value
	c.steer_x = clampi(steer, -STEER_MAX, STEER_MAX)
	c.ability_id = ability
	c.brace = 1 if brace_held != 0 else 0
	return c


static func build_value(slot: int, spot: int = NO_SPOT) -> int:
	return slot * BUILD_SLOT + (spot if spot >= 0 and spot < NO_SPOT else NO_SPOT)


func build_slot() -> int:
	return -1 if build == NO_BUILD else build / BUILD_SLOT


func build_spot() -> int:
	return -1 if build == NO_BUILD or build % BUILD_SLOT == NO_SPOT else build % BUILD_SLOT


## Sets the steer target from a normalized value in [-1, 1] (clamped, then quantized).
func set_steer_normalized(v: float) -> void:
	steer_x = roundi(clampf(v, -1.0, 1.0) * STEER_MAX)


func steer_normalized() -> float:
	return float(steer_x) / STEER_MAX


func encode() -> PackedInt32Array:
	return PackedInt32Array([tick, steer_x, ability_id, brace, build])


## Accepts the shorter forms from before Brace (3 ints) and the draft (4 ints).
static func decode(data: PackedInt32Array) -> InputCommand:
	assert(data.size() >= 3 and data.size() <= 5, "InputCommand.decode: expected 3 to 5 ints")
	var c := InputCommand.make(data[0], data[1], data[2], data[3] if data.size() >= 4 else 0)
	c.build = data[4] if data.size() >= 5 else NO_BUILD
	return c
