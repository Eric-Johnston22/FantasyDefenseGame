class_name InputCommand
extends RefCounted
## One tick of player intent (Command pattern). The sim consumes exactly one per tick; recording
## them gives a replay. Values are quantized ints so playback reproduces a run exactly.

const STEER_MAX: int = 1000
const NO_ABILITY: int = -1
## Ability ids (append, never renumber: they are in replay logs).
const ABILITY_CHARGE: int = 1
const ABILITY_BRACE: int = 2   # siege: tap, shields locked for brace_duration_s
const ABILITY_VOLLEY: int = 3  # siege: tap, archers and towers shoot volley_rate_mult x faster
## Siege orders, all in `build` (one sparse track in the replay log):
##   card pick:  slot * BUILD_SLOT + spot (tower spot, or lane 0-2 for soldier cards; NO_SPOT: none)
##   squad move: MOVE_BASE + (from_lane * MOVE_TYPES + unit type) * 4 + to_lane
##   ready:      READY (end the deploy window, the wave starts now)
const NO_BUILD: int = -1
const BUILD_SLOT: int = 100
const NO_SPOT: int = 99
const MOVE_BASE: int = 1000000
const MOVE_TYPES: int = 64
const READY: int = 2000000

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


## Moves every soldier of `unit_type` in lane `from_lane` to lane `to_lane` (lanes 0 L, 1 M, 2 R).
static func move_value(from_lane: int, unit_type: int, to_lane: int) -> int:
	return MOVE_BASE + (from_lane * MOVE_TYPES + unit_type) * 4 + to_lane


func is_pick() -> bool:
	return build != NO_BUILD and build < MOVE_BASE


func is_move() -> bool:
	return build >= MOVE_BASE and build < READY


func is_ready() -> bool:
	return build == READY


func move_from() -> int:
	return ((build - MOVE_BASE) / 4) / MOVE_TYPES


func move_type() -> int:
	return ((build - MOVE_BASE) / 4) % MOVE_TYPES


func move_to() -> int:
	return (build - MOVE_BASE) % 4


func build_slot() -> int:
	return build / BUILD_SLOT if is_pick() else -1


func build_spot() -> int:
	return build % BUILD_SLOT if is_pick() and build % BUILD_SLOT != NO_SPOT else -1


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
