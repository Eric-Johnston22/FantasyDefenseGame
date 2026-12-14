class_name GateTrack
extends RefCounted
## Runtime state of every gate row in the run: where each row is, which side was taken, and how
## much damage each cursed gate has soaked. Rows come from the RunDef's segments laid end to end.
## GameSim decides what a crossing does (GameSim.apply_gate); this class only tracks the road.

const LEFT: int = 0
const RIGHT: int = 1

var rows: Array[GateRowDef] = []
## Distance from the run start to each row, metres (ascending).
var row_dist := PackedFloat32Array()
var row_segment := PackedInt32Array()
## -1 = not reached yet, else LEFT / RIGHT.
var chosen := PackedInt32Array()
## Per gate (row * 2 + side): damage taken, and whether a cursed gate has flipped.
var damage := PackedFloat32Array()
var flipped := PackedByteArray()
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
	damage.resize(rows.size() * 2)
	damage.fill(0.0)
	flipped.resize(rows.size() * 2)
	flipped.fill(0)


static func side_of(x: float) -> int:
	return LEFT if x < 0.0 else RIGHT


func base_gate(row: int, side: int) -> GateDef:
	return rows[row].left if side == LEFT else rows[row].right


## The gate as it is now: a cursed gate that has been flipped acts as its `flip_to`.
func gate(row: int, side: int) -> GateDef:
	var g := base_gate(row, side)
	if g != null and g.cursed and flipped[row * 2 + side] != 0:
		return g.flip_to
	return g


func is_cursed_active(row: int, side: int) -> bool:
	var g := base_gate(row, side)
	return g != null and g.cursed and flipped[row * 2 + side] == 0


## Interim shooting rule until real projectiles (G12): ranged units in range deal `amount` to the
## cursed gate in the hero's lane. Steering toward a cursed gate is how you shoot it.
## Returns the row whose gate flipped this call, or -1.
func shoot_cursed(dist: float, x: float, amount: float, shoot_range: float) -> int:
	if amount <= 0.0 or next_row >= rows.size():
		return -1
	var ahead: float = row_dist[next_row] - dist
	if ahead <= 0.0 or ahead > shoot_range:
		return -1
	var side := side_of(x)
	if not is_cursed_active(next_row, side):
		return -1
	var gi: int = next_row * 2 + side
	damage[gi] += amount
	if damage[gi] >= base_gate(next_row, side).flip_damage:
		flipped[gi] = 1
		return next_row
	return -1


## Marks every row passed between `from_dist` (exclusive) and `to_dist` (inclusive) as crossed on the
## side of `x`. Returns the crossed row indices in order.
func cross(from_dist: float, to_dist: float, x: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	while next_row < rows.size() and row_dist[next_row] > from_dist and row_dist[next_row] <= to_dist:
		chosen[next_row] = side_of(x)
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
	b.append_array(damage.to_byte_array())
	b.append_array(flipped)
	return b
