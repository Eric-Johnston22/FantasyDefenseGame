class_name SeededRng
extends RefCounted
## Small 32-bit xorshift PRNG whose algorithm we own, so seeded content (daily runs, golden tests)
## stays identical across Godot upgrades. Godot's RandomNumberGenerator may change algorithm.
## Integer-only core, so it's immune to float differences between devices. Not for cryptography.
## See .claude/skills/game-programming/references/game-loop-and-determinism.md.

const MASK32: int = 0xFFFFFFFF

var state: int = 1


func _init(seed_value: int = 1) -> void:
	state = SeededRng.hash32(seed_value)
	if state == 0:
		state = 0x9E3779B9 # xorshift can never leave the all-zero state


## Next raw value in [0, 2^32).
func next_u32() -> int:
	var x: int = state
	x ^= (x << 13) & MASK32
	x ^= x >> 17
	x ^= (x << 5) & MASK32
	state = x & MASK32
	return state


## Uniform float in [0, 1).
func randf() -> float:
	return float(next_u32()) / 4294967296.0


## Uniform float in [lo, hi).
func randf_range(lo: float, hi: float) -> float:
	return lo + self.randf() * (hi - lo)


## Uniform int in [lo, hi], both inclusive. Tiny modulo bias, fine for gameplay.
func randi_range(lo: int, hi: int) -> int:
	assert(hi >= lo, "randi_range: hi < lo")
	return lo + int(next_u32() % (hi - lo + 1))


func chance(p: float) -> bool:
	return self.randf() < p


## Index picked with probability proportional to its weight. Zero weights are never picked
## (unless every weight is zero, then the last index is returned).
func pick_weighted(weights: PackedFloat32Array) -> int:
	var total: float = 0.0
	for w: float in weights:
		total += w
	var r: float = self.randf() * total
	for i: int in weights.size():
		if weights[i] <= 0.0:
			continue
		r -= weights[i]
		if r < 0.0:
			return i
	return weights.size() - 1


## Integer avalanche hash. Multipliers < 2^27 keep every product inside int64.
static func hash32(v: int) -> int:
	var x: int = v & MASK32
	x = (((x >> 16) ^ x) * 0x45d9f3b) & MASK32
	x = (((x >> 16) ^ x) * 0x45d9f3b) & MASK32
	x = (x >> 16) ^ x
	return x


## Independent sub-seed per purpose and index: derive(run_seed, GameSim.STREAM_GATES, segment).
## Adding a new stream or segment never shifts the rolls of the others.
static func derive(base: int, stream: int, index: int = 0) -> int:
	return hash32(hash32(hash32(base) ^ stream) ^ index)


## Same seed for everyone on the same UTC day. The caller supplies the date (core/ never reads clocks).
static func daily_seed(year: int, month: int, day: int) -> int:
	return hash32(year * 10000 + month * 100 + day)
