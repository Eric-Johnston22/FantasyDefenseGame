class_name GateTrack
extends RefCounted
## Runtime state of every gate row in the run: where each row is, which side was taken, and how
## far each gate has been grown by the hero's bolts. Rows come from the RunDef's segments laid end
## to end. Growth: every `hits_per_point` bolts add 1 to a +N gate (capped), take 1 off a -N gate
## (floored at 0), and a cursed -N gate that reaches 0 flips into its `flip_to` reward (which can
## then grow too).
## GameSim decides what a crossing does (GameSim.apply_gate); this class only tracks the road.

const LEFT: int = 0
const RIGHT: int = 1
## `chosen` value for a row the army let slide past from the middle lane (no gate taken).
const MISSED: int = 2

var rows: Array[GateRowDef] = []
## Distance from the run start to each row, metres (ascending).
var row_dist := PackedFloat32Array()
var row_segment := PackedInt32Array()
## -1 = not reached yet, else LEFT / RIGHT / MISSED.
var chosen := PackedInt32Array()
## Per gate (row * 2 + side): bolts taken, points grown (reset when a cursed gate flips), and
## whether a cursed gate has flipped.
var hits := PackedInt32Array()
var points := PackedInt32Array()
var flipped := PackedByteArray()
## Per gate: the gate as grown (null = unchanged). Derived from points/flipped, not hashed.
var _grown: Array[GateDef] = []
## First row not yet crossed.
var next_row: int = 0
## Distance where each segment starts, plus the run end as the last entry.
var segment_start := PackedFloat32Array()


func _init(run_def: RunDef) -> void:
	var start: float = 0.0
	if run_def != null:
		for si in run_def.segments.size():
			var seg: SegmentDef = run_def.segments[si]
			segment_start.append(start)
			for r in seg.gate_rows:
				rows.append(r)
				row_dist.append(start + r.at_m)
				row_segment.append(si)
			start += seg.length_m
	segment_start.append(start)
	chosen.resize(rows.size())
	chosen.fill(-1)
	hits.resize(rows.size() * 2)
	hits.fill(0)
	points.resize(rows.size() * 2)
	points.fill(0)
	flipped.resize(rows.size() * 2)
	flipped.fill(0)
	_grown.resize(rows.size() * 2)


## The gate lane the hero is in: LEFT, RIGHT, or MISSED in the middle (horde) lane. The road is
## three equal lanes; `lane_half` is half the road width.
static func lane_of(x: float, lane_half: float) -> int:
	var third: float = lane_half / 3.0 # half the width of the middle lane
	if x < -third:
		return LEFT
	if x > third:
		return RIGHT
	return MISSED


func base_gate(row: int, side: int) -> GateDef:
	return rows[row].left if side == LEFT else rows[row].right


## The gate as it is now: grown by bolts, and a cursed gate that has flipped acts as its `flip_to`.
func gate(row: int, side: int) -> GateDef:
	var gi: int = row * 2 + side
	if _grown[gi] != null:
		return _grown[gi]
	return _unflipped_or_reward(row, side)


func _unflipped_or_reward(row: int, side: int) -> GateDef:
	var g := base_gate(row, side)
	if g != null and g.cursed and flipped[row * 2 + side] != 0:
		return g.flip_to
	return g


func is_cursed_active(row: int, side: int) -> bool:
	var g := base_gate(row, side)
	return g != null and g.cursed and flipped[row * 2 + side] == 0


## True if hero bolts can grow this gate now: the row hasn't reached the army and it is a +N / -N gate.
func growable(row: int, side: int) -> bool:
	if row < next_row or row >= rows.size():
		return false
	var g := _unflipped_or_reward(row, side)
	return g != null and (g.op == GateDef.Op.ADD or g.op == GateDef.Op.SUBTRACT)


const HIT_NONE: int = 0
const HIT_GREW: int = 1
const HIT_FLIPPED: int = 2


## One hero bolt hit gate `gi` (row * 2 + side). Returns HIT_NONE, HIT_GREW or HIT_FLIPPED.
func add_hit(gi: int, hits_per_point: int, growth_mult: float, growth_min: int) -> int:
	var row: int = gi >> 1
	var side: int = gi & 1
	if not growable(row, side):
		return HIT_NONE
	hits[gi] += 1
	if hits[gi] % maxi(1, hits_per_point) != 0:
		return HIT_NONE
	var g := _unflipped_or_reward(row, side)
	var amount: int = roundi(g.amount)
	var result: int = HIT_NONE
	if g.op == GateDef.Op.SUBTRACT:
		if points[gi] < amount:
			points[gi] += 1
			result = HIT_GREW
		if points[gi] >= amount and is_cursed_active(row, side):
			flipped[gi] = 1
			points[gi] = 0
			result = HIT_FLIPPED
	else: # ADD
		var cap: int = maxi(growth_min, ceili(amount * growth_mult))
		if points[gi] < cap:
			points[gi] += 1
			result = HIT_GREW
	if result != HIT_NONE:
		_regrow(gi)
	return result


func _regrow(gi: int) -> void:
	var base := _unflipped_or_reward(gi >> 1, gi & 1)
	if points[gi] == 0 or base == null:
		_grown[gi] = null
		return
	var g := base.duplicate() as GateDef
	g.amount = base.amount + points[gi] if base.op == GateDef.Op.ADD else maxf(0.0, base.amount - points[gi])
	g.cursed = false # what it is now; the base keeps the cursed flag
	_grown[gi] = g


## World Z of a row at run timeline `dist` with the army's line at `army_z`.
func row_z(row: int, dist: float, army_z: float) -> float:
	return army_z - (row_dist[row] - dist)


## X range [x0, x1] of a side's gate lane (the outer thirds of the road).
static func lane_range(side: int, lane_half: float) -> Vector2:
	return Vector2(-lane_half, -lane_half / 3.0) if side == LEFT else Vector2(lane_half / 3.0, lane_half)


## Marks every row that reached the army between `from_dist` (exclusive) and `to_dist` (inclusive)
## with the lane of `x` (MISSED from the middle lane). Returns the row indices in order.
func cross(from_dist: float, to_dist: float, x: float, lane_half: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	while next_row < rows.size() and row_dist[next_row] > from_dist and row_dist[next_row] <= to_dist:
		chosen[next_row] = lane_of(x, lane_half)
		out.append(next_row)
		next_row += 1
	# Rows behind the start (or skipped by a teleport) count as missed, not crossed.
	while next_row < rows.size() and row_dist[next_row] <= from_dist:
		next_row += 1
	return out


## Index of the segment containing `dist` (the last segment past the end).
func segment_at(dist: float) -> int:
	var s: int = 0
	while s + 2 < segment_start.size() and dist >= segment_start[s + 1]:
		s += 1
	return s


func hash_bytes() -> PackedByteArray:
	var b := PackedByteArray()
	b.append_array(PackedInt32Array([next_row]).to_byte_array())
	b.append_array(chosen.to_byte_array())
	b.append_array(hits.to_byte_array())
	b.append_array(points.to_byte_array())
	b.append_array(flipped)
	return b
