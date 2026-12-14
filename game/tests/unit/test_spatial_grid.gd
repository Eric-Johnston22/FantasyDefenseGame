extends GutTest
## SpatialGrid must agree exactly with brute force (spatial-partitioning.md §2).

const N: int = 300

var pos := PackedVector2Array()
var state := PackedByteArray()
var flags := PackedByteArray()
var grid: SpatialGrid


func before_each() -> void:
	var rng := SeededRng.new(5)
	pos.resize(N)
	state.resize(N)
	flags.resize(N)
	for i in N:
		pos[i] = Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-50.0, 10.0))
		state[i] = 1 if i % 10 == 0 else 0 # every 10th is dying: never inserted
		flags[i] = 1 if i % 7 == 0 else 0
	grid = SpatialGrid.new(8, 30, 2.0, N)
	grid.rebuild(Vector2(-8.0, -50.0), pos, state, flags, N)


func _brute(p: Vector2, r: float, reject: int) -> Array[int]:
	var out: Array[int] = []
	for i in N:
		var inside: bool = pos[i].x >= -8.0 and pos[i].x < 8.0 and pos[i].y >= -50.0 and pos[i].y < 10.0
		if state[i] == 0 and inside and not (flags[i] & reject) and (pos[i] - p).length_squared() <= r * r:
			out.append(i)
	return out


func test_query_radius_matches_brute_force() -> void:
	var rng := SeededRng.new(9)
	var scratch := PackedInt32Array()
	scratch.resize(N)
	for q in 200:
		var p := Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-52.0, 12.0))
		var r: float = rng.randf_range(0.2, 6.0)
		var reject: int = 1 if q % 2 == 0 else 0
		var n: int = grid.query_radius(p, r, scratch, reject)
		var got: Array[int] = []
		for k in n:
			got.append(scratch[k])
		got.sort()
		assert_eq(got, _brute(p, r, reject))


func test_nearest_matches_brute_force() -> void:
	var rng := SeededRng.new(11)
	for q in 200:
		var p := Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-52.0, 12.0))
		var r: float = rng.randf_range(0.5, 14.0)
		var cands := _brute(p, r, 0)
		var best_d2: float = INF
		for i in cands:
			best_d2 = minf(best_d2, (pos[i] - p).length_squared())
		var got: int = grid.nearest(p, r)
		if cands.is_empty():
			assert_eq(got, -1)
		else:
			assert_almost_eq((pos[got] - p).length_squared(), best_d2, 0.0001, "nearest is not the nearest")


func test_dying_and_out_of_window_rows_are_left_out() -> void:
	var inserted: int = 0
	for i in N:
		if state[i] == 0 and grid.cell_index(pos[i]) >= 0:
			inserted += 1
	assert_eq(grid.item_count, inserted)
	assert_lt(grid.item_count, N)
