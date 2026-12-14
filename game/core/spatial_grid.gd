class_name SpatialGrid
extends RefCounted
## Uniform grid over a scrolling window, rebuilt every tick by counting sort (game-programming
## spatial-partitioning.md §2). Allocation-free after setup. Positions are Vector2(x, z).
## Only rows whose state is 0 (alive) and that fall inside the window are inserted.

var cell_size: float
var inv_cell: float
var cols: int
var rows: int
var origin := Vector2.ZERO          # world position of cell (0, 0)

var cell_start := PackedInt32Array() # size cols*rows + 1
var items := PackedInt32Array()      # entity indices in cell order
var item_pos := PackedVector2Array() # positions copied in cell order (snapshot at rebuild)
var item_flags := PackedByteArray()
var item_count: int = 0
var _cell_of := PackedInt32Array()
var _cursor := PackedInt32Array()


func _init(p_cols: int, p_rows: int, p_cell_size: float, max_entities: int) -> void:
	cols = p_cols
	rows = p_rows
	cell_size = p_cell_size
	inv_cell = 1.0 / p_cell_size
	cell_start.resize(cols * rows + 1)
	_cursor.resize(cols * rows)
	items.resize(max_entities)
	item_pos.resize(max_entities)
	item_flags.resize(max_entities)
	_cell_of.resize(max_entities)


func cell_index(p: Vector2) -> int:
	var cx: int = floori((p.x - origin.x) * inv_cell)
	var cy: int = floori((p.y - origin.y) * inv_cell)
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return -1
	return cy * cols + cx


## `flags` may be empty (all zero).
func rebuild(window_origin: Vector2, pos: PackedVector2Array, state: PackedByteArray,
		flags: PackedByteArray, count: int) -> void:
	origin = window_origin
	var n_cells: int = cols * rows
	var has_flags: bool = flags.size() >= count
	cell_start.fill(0)
	for i in count:
		var c: int = cell_index(pos[i]) if state[i] == 0 else -1
		_cell_of[i] = c
		if c >= 0:
			cell_start[c + 1] += 1
	for c in n_cells: # prefix sum
		cell_start[c + 1] += cell_start[c]
	for c in n_cells:
		_cursor[c] = cell_start[c]
	for i in count:
		var c: int = _cell_of[i]
		if c < 0:
			continue
		var k: int = _cursor[c]
		_cursor[c] = k + 1
		items[k] = i
		item_pos[k] = pos[i]
		item_flags[k] = flags[i] if has_flags else 0
	item_count = cell_start[n_cells]


## Writes entity indices within radius r of p into `out` (caller-owned scratch). Returns the count.
func query_radius(p: Vector2, r: float, out: PackedInt32Array, reject_mask: int = 0) -> int:
	var x0: int = maxi(floori((p.x - r - origin.x) * inv_cell), 0)
	var x1: int = mini(floori((p.x + r - origin.x) * inv_cell), cols - 1)
	var y0: int = maxi(floori((p.y - r - origin.y) * inv_cell), 0)
	var y1: int = mini(floori((p.y + r - origin.y) * inv_cell), rows - 1)
	var r2: float = r * r
	var cap: int = out.size()
	var n: int = 0
	for cy in range(y0, y1 + 1):
		var row: int = cy * cols
		for cx in range(x0, x1 + 1):
			var c: int = row + cx
			for k in range(cell_start[c], cell_start[c + 1]):
				if item_flags[k] & reject_mask:
					continue
				if (item_pos[k] - p).length_squared() <= r2:
					if n == cap:
						return n
					out[n] = items[k]
					n += 1
	return n


## Nearest entity within max_r (ring search with early exit), or -1.
func nearest(p: Vector2, max_r: float, reject_mask: int = 0) -> int:
	var best: int = -1
	var best_d2: float = max_r * max_r
	var ccx: int = floori((p.x - origin.x) * inv_cell)
	var ccy: int = floori((p.y - origin.y) * inv_cell)
	var max_ring: int = ceili(max_r * inv_cell)
	for ring in max_ring + 1:
		if ring > 1:
			var ring_min: float = float(ring - 1) * cell_size
			if ring_min * ring_min > best_d2:
				break # nothing in further rings can beat best
		for dy in range(-ring, ring + 1):
			var cy: int = ccy + dy
			if cy < 0 or cy >= rows:
				continue
			var step: int = 1 if (absi(dy) == ring or ring == 0) else 2 * ring # perimeter only
			var dx: int = -ring
			while dx <= ring:
				var cx: int = ccx + dx
				if cx >= 0 and cx < cols:
					var c: int = cy * cols + cx
					for k in range(cell_start[c], cell_start[c + 1]):
						if item_flags[k] & reject_mask:
							continue
						var d2: float = (item_pos[k] - p).length_squared()
						if d2 < best_d2:
							best_d2 = d2
							best = items[k]
				dx += step
	return best
