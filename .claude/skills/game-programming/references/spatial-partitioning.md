# Spatial Partitioning, Targeting and Projectiles (No Physics Engine)

Every "who is near X?" question goes through a spatial index: targeting, melee contact, AoE, projectile hits and gate triggers. With N units and M enemies, brute force costs O(N x M) per query type per tick. With 300 x 400 that's 120k distance checks, which is far too many for GDScript. A uniform grid brings each query down to "a few cells' worth of candidates".

## 1. Choosing a structure

| Structure | Best when | For this game |
|---|---|---|
| **Uniform grid, rebuilt every tick** (counting sort) | Similar-size objects in a bounded area, everything moving | **Default.** The lane is narrow and bounded, and everyone moves |
| Spatial hash (Dictionary from cell key to list) | Unbounded worlds, sparse occupancy | Not needed: the lane has fixed bounds. It also allocates |
| Incremental grid (move between cell lists) | Few objects move per tick | Everything moves, so rebuild is simpler and just as fast |
| Quadtree / BVH | Very uneven sizes and distributions, static geometry | Bosses are single big objects, so special-case them instead |
| Godot physics (`Area3D`, `PhysicsDirectSpaceState3D`) | A few dozen actors, real collision shapes | Hero, boss, gates, road objects only |

**Cell size:** roughly the most common query radius, which here is melee reach plus unit radius, about 1.5 to 2 m. Bigger cells mean more candidates per cell. Smaller cells mean more cells visited per query. Ranged queries (8 to 12 m) visit more cells, which is fine because they're time-sliced.

**Scrolling window:** the grid covers only the active area around the warband, for example the lane width times 20 m behind to 60 m ahead. Re-anchor its origin every tick and skip entities outside the window, since they're out of range anyway.

## 2. Grid rebuilt by counting sort (allocation-free)
Each tick: (1) count entities per cell, (2) prefix-sum into `cell_start`, (3) scatter entity indices, and a **copy of their positions and flags**, into cell order. Queries then read contiguous runs (`cell_start[c]` to `cell_start[c+1]`). That's good locality, and nothing is allocated after setup.

```gdscript
class_name SpatialGrid
extends RefCounted
## Uniform grid over a scrolling window. Rebuilt from scratch each tick in O(n).

var cell_size: float
var inv_cell: float
var cols: int
var rows: int
var origin: Vector2 = Vector2.ZERO          # world position of cell (0, 0)

var cell_start := PackedInt32Array()        # size cols*rows + 1
var items := PackedInt32Array()             # entity indices in cell order
var item_pos := PackedVector2Array()        # positions copied in cell order
var item_flags := PackedByteArray()         # flags copied in cell order
var _cell_of := PackedInt32Array()          # per-entity cell, -1 = outside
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

func rebuild(pos: PackedVector2Array, flags: PackedByteArray, count: int) -> void:
	var n_cells: int = cols * rows
	cell_start.fill(0)
	for i: int in count:
		var c: int = cell_index(pos[i])
		_cell_of[i] = c
		if c >= 0:
			cell_start[c + 1] += 1
	for c: int in n_cells:                    # prefix sum
		cell_start[c + 1] += cell_start[c]
	for c: int in n_cells:
		_cursor[c] = cell_start[c]
	for i: int in count:
		var c: int = _cell_of[i]
		if c < 0:
			continue
		var k: int = _cursor[c]
		_cursor[c] = k + 1
		items[k] = i
		item_pos[k] = pos[i]
		item_flags[k] = flags[i]

## Writes entity indices within radius r of p into `out`. Returns the count.
## `out` is a caller-owned scratch buffer, so nothing is allocated.
func query_radius(p: Vector2, r: float, out: PackedInt32Array, reject_mask: int = 0) -> int:
	var x0: int = maxi(floori((p.x - r - origin.x) * inv_cell), 0)
	var x1: int = mini(floori((p.x + r - origin.x) * inv_cell), cols - 1)
	var y0: int = maxi(floori((p.y - r - origin.y) * inv_cell), 0)
	var y1: int = mini(floori((p.y + r - origin.y) * inv_cell), rows - 1)
	var r2: float = r * r
	var cap: int = out.size()
	var n: int = 0
	for cy: int in range(y0, y1 + 1):
		var row: int = cy * cols
		for cx: int in range(x0, x1 + 1):
			var c: int = row + cx
			for k: int in range(cell_start[c], cell_start[c + 1]):
				if item_flags[k] & reject_mask:
					continue
				if (item_pos[k] - p).length_squared() <= r2:
					if n == cap:
						return n                  # buffer full; caller sized it too small
					out[n] = items[k]
					n += 1
	return n

## Nearest entity within max_r, searching rings of cells outward with early exit.
func nearest(p: Vector2, max_r: float, reject_mask: int = 0) -> int:
	var best: int = -1
	var best_d2: float = max_r * max_r
	var ccx: int = floori((p.x - origin.x) * inv_cell)
	var ccy: int = floori((p.y - origin.y) * inv_cell)
	var max_ring: int = ceili(max_r * inv_cell)
	for ring: int in max_ring + 1:
		if ring > 1:
			var ring_min: float = float(ring - 1) * cell_size
			if ring_min * ring_min > best_d2:
				break                              # nothing in further rings can beat best
		for dy: int in range(-ring, ring + 1):
			var cy: int = ccy + dy
			if cy < 0 or cy >= rows:
				continue
			var step: int = 1 if (absi(dy) == ring or ring == 0) else 2 * ring  # perimeter only
			var dx: int = -ring
			while dx <= ring:
				var cx: int = ccx + dx
				if cx >= 0 and cx < cols:
					var c: int = cy * cols + cx
					for k: int in range(cell_start[c], cell_start[c + 1]):
						if item_flags[k] & reject_mask:
							continue
						var d2: float = (item_pos[k] - p).length_squared()
						if d2 < best_d2:
							best_d2 = d2
							best = items[k]
				dx += step
	return best

## Center of the most crowded cell within range. A cheap "best AoE target" for mages and Meteor.
func densest_point(p: Vector2, r: float) -> Vector2:
	var x0: int = maxi(floori((p.x - r - origin.x) * inv_cell), 0)
	var x1: int = mini(floori((p.x + r - origin.x) * inv_cell), cols - 1)
	var y0: int = maxi(floori((p.y - r - origin.y) * inv_cell), 0)
	var y1: int = mini(floori((p.y + r - origin.y) * inv_cell), rows - 1)
	var best_c: int = -1
	var best_n: int = 0
	for cy: int in range(y0, y1 + 1):
		for cx: int in range(x0, x1 + 1):
			var c: int = cy * cols + cx
			var n: int = cell_start[c + 1] - cell_start[c]
			if n > best_n:
				best_n = n
				best_c = c
	if best_c < 0:
		return p
	var sum := Vector2.ZERO
	for k: int in range(cell_start[best_c], cell_start[best_c + 1]):
		sum += item_pos[k]
	return sum / float(best_n)                 # centroid, more accurate than cell center
```

Notes:
- Keep **two grids**: one over the horde (queried by units, projectiles and hero abilities) and one over the warband (queried by enemies, boss attacks and cultist conversion).
- Positions are a snapshot taken at rebuild time. Within one tick that's fine: build after movement, then run combat.
- Bosses and giant objects aren't inserted into the grid. Test them separately against their few large circles or capsules, for example per Hydra head.
- For a smarter AoE target, sum 3x3 neighborhoods instead of single cells. That costs nine times more, so run it only when the ability is actually about to fire.

## 3. Targeting

### Nearest valid enemy, time-sliced
```gdscript
const RETARGET_EVERY: int = 4      # each unit retargets on 1 of 4 ticks

func update_targets(w: Warband, h: Horde, grid: SpatialGrid, tick: int) -> void:
	for i: int in w.count:
		if (i + tick) % RETARGET_EVERY != 0:
			continue
		var cur: int = w.target_idx[i]
		if cur >= 0 and cur < h.count and h.ids[cur] == w.target_id[i] and h.hp[cur] > 0.0:
			continue                                   # current target still valid: keep it
		var ut: UnitType = w.types[w.type_idx[i]]
		var reject: int = 0 if ut.can_hit_air else Horde.FLAG_FLYING
		var e: int = grid.nearest(w.pos[i], ut.range_m, reject)
		w.target_idx[i] = e
		w.target_id[i] = h.ids[e] if e >= 0 else 0
```

### Avoiding overkill
Fifty archers all shooting the nearest goblin wastes 49 arrows. Keep an `incoming` damage column on the horde:
- When firing, `h.incoming[e] += expected_damage`.
- When the projectile lands or expires, subtract it again.
- Targeting skips enemies where `incoming[e] >= hp[e]` and takes the next nearest. To do that, use `query_radius` into scratch and pick the best candidate that isn't saturated.

Spreading targets this way makes ranged fire visibly "sweep" a horde, which also helps readability.

### Target priority
Score candidates instead of always picking the nearest when a role demands it:
`score = -dist + w_threat * threat[type] + w_low_hp * (1 - hp/max_hp)`.
Examples: ranged units prefer harpies (flying) because only they can hit them, and holy mages prefer skeletons. Encode these preferences as per-type data (a `target_bias` dictionary keyed by enemy tag), not as code.

## 4. Projectiles without physics
Projectiles are a third SoA store with fixed capacity and a free list. Two kinds cover almost everything:

| Kind | Gameplay | Collision | Visual |
|---|---|---|---|
| DIRECT (arrows, bolts) | Straight line, can pierce, blocked by shield walls from the front, hits flyers | Swept segment vs circle every tick | Straight streak |
| LOBBED (fireball, boulder, catapult) | Flies to a fixed **ground point** in time T, then explodes in AoE. Passes over shields | Only on landing (radius query) | Parabolic height `4 * apex * t * (1 - t)` computed in the presenter |

Lobbed shots are deterministic and cheap. Their landing point and time are known at launch, so you get **free telegraphs**: draw the impact circle for the Siege Giant's boulders.

```gdscript
class_name Projectiles
extends RefCounted

enum Kind { DIRECT, LOBBED }
const CAPACITY: int = 1024

var count: int = 0
var kind := PackedByteArray()
var pos := PackedVector2Array()
var prev := PackedVector2Array()
var vel := PackedVector2Array()
var target_point := PackedVector2Array()  # LOBBED landing spot
var t := PackedFloat32Array()             # elapsed seconds
var ttl := PackedFloat32Array()           # lifetime (DIRECT) or flight time (LOBBED)
var damage := PackedFloat32Array()
var dtype := PackedByteArray()
var pierce := PackedByteArray()
var aoe_radius := PackedFloat32Array()
var radius := PackedFloat32Array()

func _init() -> void:
	kind.resize(CAPACITY); pos.resize(CAPACITY); prev.resize(CAPACITY)
	vel.resize(CAPACITY); target_point.resize(CAPACITY); t.resize(CAPACITY)
	ttl.resize(CAPACITY); damage.resize(CAPACITY); dtype.resize(CAPACITY)
	pierce.resize(CAPACITY); aoe_radius.resize(CAPACITY); radius.resize(CAPACITY)

func fire_lobbed(from: Vector2, to: Vector2, flight_s: float, dmg: float, dt_type: int, aoe: float) -> int:
	if count >= CAPACITY:
		return -1                      # drop the shot: cosmetic loss, not a crash
	var i: int = count
	count += 1
	kind[i] = Kind.LOBBED
	pos[i] = from
	prev[i] = from
	target_point[i] = to
	vel[i] = (to - from) / flight_s    # ground-plane velocity; height is visual only
	t[i] = 0.0
	ttl[i] = flight_s
	damage[i] = dmg
	dtype[i] = dt_type
	aoe_radius[i] = aoe
	pierce[i] = 0
	radius[i] = 0.0
	return i
```

### Swept hit test for DIRECT projectiles
At 30 Hz an arrow at 40 m/s moves 1.33 m per tick, which is more than a goblin's diameter. Testing only the end point lets arrows tunnel through targets, so test the **segment** from `prev` to `pos`:

```gdscript
## Returns the param t in [0,1] where segment a->b first touches the circle (c, r), or -1.
static func segment_circle_t(a: Vector2, b: Vector2, c: Vector2, r: float) -> float:
	var d: Vector2 = b - a
	var f: Vector2 = a - c
	var dd: float = d.dot(d)
	if dd < 0.000001:
		return 0.0 if f.length_squared() <= r * r else -1.0
	var bq: float = f.dot(d)
	var cq: float = f.dot(f) - r * r
	if cq <= 0.0:
		return 0.0                         # started inside
	var disc: float = bq * bq - dd * cq
	if disc < 0.0 or bq > 0.0:
		return -1.0                        # misses, or moving away
	var hit_t: float = (-bq - sqrt(disc)) / dd
	return hit_t if hit_t <= 1.0 else -1.0

func step_direct(i: int, h: Horde, grid: SpatialGrid, scratch: PackedInt32Array, dq: DamageQueue) -> bool:
	# Returns false when the projectile should be removed.
	var a: Vector2 = prev[i]
	var b: Vector2 = pos[i]
	var mid: Vector2 = (a + b) * 0.5
	var reach: float = (b - a).length() * 0.5 + Horde.MAX_RADIUS + radius[i]
	var n: int = grid.query_radius(mid, reach, scratch)
	var best_e: int = -1
	var best_t: float = 2.0
	for k: int in n:
		var e: int = scratch[k]
		var ht: float = segment_circle_t(a, b, h.pos[e], h.radius[e] + radius[i])
		if ht >= 0.0 and ht < best_t:
			best_t = ht
			best_e = e
	if best_e < 0:
		return true
	# Shield wall blocks frontal DIRECT shots (shots moving +y hit the front of a shield).
	if h.flags[best_e] & Horde.FLAG_SHIELD and vel[i].y > 0.0:
		return false                       # absorbed; presenter plays a "clank"
	dq.push(best_e, h.ids[best_e], damage[i], dtype[i], DamageQueue.SRC_PROJECTILE)
	if pierce[i] == 0:
		return false
	pierce[i] -= 1
	return true
```
Pierce caveat: a piercing arrow could hit the same enemy on consecutive ticks. Store `last_hit_id` per projectile and skip that id.

Removing projectiles uses the same backward swap-remove as `Warband._compact_dead()`. Iterate `i` from `count - 1` down to 0, and when `step_direct` returns false, copy the last row into `i`.

### Ballistic launch velocity (if you do want true 3D arcs)
To hit point `P` from `S` in time `T` under gravity `g` (sim with height): `v = (P - S) / T - 0.5 * g * T`, where `g = Vector3(0, -9.8, 0)`. Picking `T` from distance (`T = clamp(dist / speed, 0.4, 1.2)`) gives consistent-looking arcs. To lead a moving target, aim at `target_pos + target_vel * T`, computed once at launch.

## 5. Gate and pickup triggers
Gates span lane halves. Test the warband **anchor** crossing the gate's `y` between `prev` and current (`prev.y < gate_y <= pos.y`), then pick the gate by the anchor's `x`. Don't test 300 units against gates. The whole army goes through the gate its leader chose. Shootable road objects (runestones, chests, cages) are entries in the horde store with a `FLAG_OBJECT` bit, so targeting and projectiles handle them for free.

## Sources
- Robert Nystrom, "Spatial Partition": https://gameprogrammingpatterns.com/spatial-partition.html
- Nystrom, "Object Pool": https://gameprogrammingpatterns.com/object-pool.html
- Christer Ericson, *Real-Time Collision Detection* (book site): https://realtimecollisiondetection.net/
- Matthias Teschner et al., "Optimized Spatial Hashing for Collision Detection of Deformable Objects" (2003): https://matthias-research.github.io/pages/publications/tetraederCollision.pdf
- Craig Reynolds, Steering behaviors: https://www.red3d.com/cwr/steer/
- Glenn Fiedler, "Fix Your Timestep!" (tunnelling and fixed steps context): https://gafferongames.com/post/fix_your_timestep/
