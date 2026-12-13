# Data-Oriented Crowds: Warband and Horde Simulation

Goal: 200 to 400 friendly units plus 200 to 500 enemies, simulated in GDScript within a few milliseconds per tick on a mid-range phone, and rendered with MultiMesh. Everything here assumes the fixed-tick driver from game-loop-and-determinism.md.

## 1. Why not one Node per unit?
- Every `Node3D` carries scene-tree bookkeeping, transform propagation, notifications and a virtual `_process` dispatch. Hundreds of them cost more than the game logic.
- Every `CharacterBody3D` adds a physics body, broadphase work and a collision solve we don't need.
- Signals per unit per event lead to allocation and dispatch storms.

**Rule:** units and enemies are **rows in arrays**, not nodes. Only actors that number in the tens (hero, boss, chests, gates) are nodes.

## 2. Struct-of-arrays (SoA) in GDScript
- One column per field: `PackedVector2Array` for positions and velocities on the lane plane, `PackedFloat32Array` for HP and timers, `PackedInt32Array` for ids and indices, `PackedByteArray` for small enums and flags.
- `Packed*Array`s are contiguous, typed and tightly packed. `Array[float]` stores Variants (bigger and slower) and `Array[Object]` is worse.
- **Prefer `Vector2` math for the lane plane.** GDScript cost scales with the number of interpreted instructions, so `p += v * dt` on a `Vector2` is one opcode while two separate float columns need several. Separate float columns (`pos_x`, `pos_z`) are fine where you touch only one axis.
- Allocate every column **once** at `CAPACITY` (`resize()`), and track a live `count`. Never `append` mid-fight.
- **Removal is swap-remove**: copy the last row into the hole and decrement `count`. That's O(1), with no holes and no shifting. Indices are therefore **not stable**. Anything that remembers an entity across ticks stores `(index, id)` and re-validates `ids[index] == id` before use. This is the generation-check trick, and it needs no hash map.
- Shared, immutable data (max HP, damage, range, mesh) lives in the **type table** (`Array[UnitType]`), not per row. That is the Type Object and Flyweight patterns. A boon that buffs "all archers" changes one cached stat block, not 300 rows.

### Sim space
The sim is 2D: `x` is lateral (lane width), `y` is forward distance along the track (stored in `Vector2.y`). The presenter maps sim `(x, y)` to world `(x, height, y)` and the camera looks down +Z. Choose one convention and keep it everywhere.

## 3. The Warband store (complete example)

```gdscript
class_name Warband
extends RefCounted
## Player army as struct-of-arrays. Fixed capacity; overflow becomes reserves.

enum Role { MELEE, RANGED, MAGIC }
enum UState { SPAWNING, ALIVE, DYING }

const CAPACITY: int = 400
const SPAWN_TIME: float = 0.25
const DIE_TIME: float = 0.35

# --- type table (Type Object) ---
var types: Array[UnitType] = []

# --- columns ---
var count: int = 0
var _next_id: int = 1
var ids := PackedInt32Array()
var type_idx := PackedInt32Array()
var role := PackedByteArray()
var ustate := PackedByteArray()
var state_t := PackedFloat32Array()
var pos := PackedVector2Array()
var prev := PackedVector2Array()      # previous tick, for render interpolation
var vel := PackedVector2Array()
var slot := PackedVector2Array()      # formation offset from anchor
var hp := PackedFloat32Array()
var attack_ready_tick := PackedInt32Array()
var target_idx := PackedInt32Array()  # index into Horde, -1 = none
var target_id := PackedInt32Array()   # id snapshot for validation

# Overflow beyond CAPACITY, kept per type. Refills losses as reinforcements.
var reserve := PackedInt32Array()

# --- formation tuning ---
var spacing: float = 0.9
var band_gap: float = 0.6
var max_cols: int = 14
var catchup_gain: float = 4.0
var max_speed: float = 9.0
var max_accel: float = 30.0

var _formation_dirty: bool = true
var _band_cols := PackedInt32Array([0, 0, 0])

func _init(p_types: Array[UnitType]) -> void:
	types = p_types
	ids.resize(CAPACITY)
	type_idx.resize(CAPACITY)
	role.resize(CAPACITY)
	ustate.resize(CAPACITY)
	state_t.resize(CAPACITY)
	pos.resize(CAPACITY)
	prev.resize(CAPACITY)
	vel.resize(CAPACITY)
	slot.resize(CAPACITY)
	hp.resize(CAPACITY)
	attack_ready_tick.resize(CAPACITY)
	target_idx.resize(CAPACITY)
	target_id.resize(CAPACITY)
	reserve.resize(types.size())
	reserve.fill(0)

# ------------------------------------------------------------------ lifecycle
func spawn(t: int, at: Vector2) -> int:
	if count >= CAPACITY:
		reserve[t] += 1
		return -1
	var i: int = count
	count += 1
	ids[i] = _next_id
	_next_id += 1
	type_idx[i] = t
	role[i] = types[t].role
	ustate[i] = UState.SPAWNING
	state_t[i] = 0.0
	pos[i] = at
	prev[i] = at                      # no interpolation streak on spawn
	vel[i] = Vector2.ZERO
	slot[i] = Vector2.ZERO
	hp[i] = types[t].max_hp
	attack_ready_tick[i] = 0
	target_idx[i] = -1
	target_id[i] = 0
	_formation_dirty = true
	return i

func kill(i: int) -> void:
	if ustate[i] == UState.DYING:
		return
	ustate[i] = UState.DYING
	state_t[i] = 0.0
	_formation_dirty = true

func _swap_remove(i: int) -> void:
	var last: int = count - 1
	if i != last:
		ids[i] = ids[last]
		type_idx[i] = type_idx[last]
		role[i] = role[last]
		ustate[i] = ustate[last]
		state_t[i] = state_t[last]
		pos[i] = pos[last]
		prev[i] = prev[last]
		vel[i] = vel[last]
		slot[i] = slot[last]
		hp[i] = hp[last]
		attack_ready_tick[i] = attack_ready_tick[last]
		target_idx[i] = target_idx[last]
		target_id[i] = target_id[last]
	count -= 1
	_formation_dirty = true

func alive_count() -> int:
	var n: int = 0
	for i: int in count:
		if ustate[i] != UState.DYING:
			n += 1
	return n

func displayed_count() -> int:
	var n: int = alive_count()
	for r: int in reserve:
		n += r
	return n

# ------------------------------------------------------------------ gate operations
func add_units(t: int, n: int, at: Vector2, rng: SeededRng) -> void:
	for k: int in n:
		var jitter := Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * 1.5
		spawn(t, at + jitter)          # overflow goes to reserve automatically

func remove_units(n: int) -> void:
	# Remove from the rear (most recently added) first. Deterministic and reads well.
	var removed: int = 0
	var i: int = count - 1
	while i >= 0 and removed < n:
		if ustate[i] != UState.DYING:
			kill(i)
			removed += 1
		i -= 1
	# A negative gate larger than the visible army eats reserves too.
	var t: int = 0
	while removed < n and t < reserve.size():
		var take: int = mini(reserve[t], n - removed)
		reserve[t] -= take
		removed += take
		t += 1

func multiply_type(t: int, factor: int, at: Vector2, rng: SeededRng) -> void:
	var n: int = reserve[t]
	for i: int in count:
		if type_idx[i] == t and ustate[i] != UState.DYING:
			n += 1
	add_units(t, n * (factor - 1), at, rng)

func promote(from_t: int, to_t: int, max_n: int) -> void:
	var done: int = 0
	var ratio: float = types[to_t].max_hp / types[from_t].max_hp
	for i: int in count:
		if done >= max_n:
			break
		if type_idx[i] == from_t and ustate[i] != UState.DYING:
			type_idx[i] = to_t
			role[i] = types[to_t].role
			hp[i] *= ratio               # keep the HP fraction
			state_t[i] = 0.0             # presenter plays a promotion flash
			done += 1
	_formation_dirty = true

# ------------------------------------------------------------------ per-tick update
func step(dt: float, anchor: Vector2, anchor_speed: float) -> void:
	_refill_from_reserve(anchor)
	if _formation_dirty:
		_rebuild_formation()
		_formation_dirty = false
	var forward := Vector2(0.0, anchor_speed)
	for i: int in count:
		prev[i] = pos[i]
		state_t[i] += dt
		var s: int = ustate[i]
		if s == UState.DYING:
			continue
		if s == UState.SPAWNING and state_t[i] >= SPAWN_TIME:
			ustate[i] = UState.ALIVE
		# Feed-forward the march speed, then a proportional correction toward the slot.
		var to_slot: Vector2 = anchor + slot[i] - pos[i]
		var desired: Vector2 = (forward + to_slot * catchup_gain).limit_length(max_speed)
		var v: Vector2 = vel[i].move_toward(desired, max_accel * dt)
		vel[i] = v
		pos[i] = pos[i] + v * dt
	_compact_dead()

func _compact_dead() -> void:
	var i: int = count - 1
	while i >= 0:                      # iterate backwards so swap-remove is safe
		if ustate[i] == UState.DYING and state_t[i] >= DIE_TIME:
			_swap_remove(i)
		i -= 1

func _refill_from_reserve(anchor: Vector2) -> void:
	if count >= CAPACITY:
		return
	for t: int in reserve.size():
		while reserve[t] > 0 and count < CAPACITY:
			reserve[t] -= 1
			spawn(t, anchor + Vector2(0.0, -8.0))   # march in from the rear

# ------------------------------------------------------------------ formation (dirty flag)
func _rebuild_formation() -> void:
	var band_n := PackedInt32Array([0, 0, 0])
	for i: int in count:
		if ustate[i] != UState.DYING:
			band_n[role[i]] += 1
	# Bands front to back: melee, ranged, magic. Rows extend backward (-y).
	var band_y0 := PackedFloat32Array([0.0, 0.0, 0.0])
	var front: float = 0.0
	for r: int in [Role.MELEE, Role.RANGED, Role.MAGIC]:
		var n: int = band_n[r]
		if n == 0:
			continue
		var want: int = clampi(ceili(sqrt(float(n) * 2.5)), 1, max_cols)
		# Hysteresis: don't re-layout the whole band for +-1 column of change.
		if _band_cols[r] == 0 or absi(want - _band_cols[r]) >= 2 or n < _band_cols[r]:
			_band_cols[r] = want
		var rows: int = ceili(float(n) / float(_band_cols[r]))
		band_y0[r] = front
		front -= float(rows) * spacing + band_gap
	var rank := PackedInt32Array([0, 0, 0])
	for i: int in count:
		if ustate[i] == UState.DYING:
			continue
		var r: int = role[i]
		var k: int = rank[r]
		rank[r] += 1
		var cols: int = _band_cols[r]
		var row: int = floori(float(k) / float(cols))
		var col: int = k - row * cols
		var in_row: int = mini(cols, band_n[r] - row * cols)      # center a partial last row
		var stagger: float = 0.5 * spacing * float(row % 2)        # hex-ish packing
		slot[i] = Vector2((float(col) - float(in_row - 1) * 0.5) * spacing + stagger,
				band_y0[r] - float(row) * spacing)
```

### Why the rank-by-index layout is stable
A unit's slot is its rank among living units of its role, ordered by array index. Swap-remove moves only the last unit into a dead unit's index, so only **that one unit** changes slot, and it walks forward from the rear to fill the gap, which reads naturally. Growth appends at the end, so only new units get new slots. Re-layouts happen only when the column count changes, and the hysteresis limits those.

### Alternative: a sunflower "blob" layout
If the art direction wants an organic blob instead of ranks, use a phyllotaxis spiral. Slot `k` never depends on `n`, so growing or shrinking never reshuffles:
```gdscript
const GOLDEN_ANGLE: float = 2.39996323
static func sunflower_slot(k: int, spacing: float) -> Vector2:
	var r: float = spacing * 0.6 * sqrt(float(k) + 0.5)
	var a: float = float(k) * GOLDEN_ANGLE
	return Vector2(cos(a) * r, sin(a) * r * 0.8)    # squash along y for a wider blob
```
For role bands, run one spiral per role and offset its center backward by the radius of the previous band. Precompute a table of slots once (`PackedVector2Array` of size CAPACITY) so there's no trig per tick.

## 4. Cohesion, separation and boids
Reynolds' boids use three local rules: **separation** (avoid crowding neighbors), **alignment** (match their heading) and **cohesion** (steer toward their center), each within a limited neighborhood.

For a warband that must stay readable, **formation slots replace alignment and cohesion**. The slot target already gives every unit the same heading and a compact shape. Keep only:
- **Separation**, but only when units are compressed: in melee contact, right after a spawn burst, or when squeezed by lane walls. Compute it through the spatial grid and **time-slice** it (half the units on even ticks, half on odd).
- **Wall clamp**: `pos.x = clampf(pos.x, -half_lane, half_lane)`. It's cheap, and the army squishes visibly at narrow bridges.
- **Arrival**: the proportional term `to_slot * catchup_gain` slows units as they reach their slot, so there's no overshoot jitter.

Enemies (horde) use classic seek-plus-separation toward the warband's front line. Swarms like goblins can use boids for liveliness, because enemies don't need ranks.

## 5. Crowd versus horde contact
Approach: treat everyone as circles, build a grid of the horde each tick, and resolve the melee front with positional push-apart weighted by mass.

```gdscript
## Push overlapping unit/enemy pairs apart. Heavier side moves less.
## Units in contact get `engaged` set so they stop marching and fight.
static func resolve_contacts(w: Warband, h: Horde, grid: SpatialGrid,
		unit_radius: float, engaged: PackedByteArray, scratch: PackedInt32Array) -> void:
	engaged.fill(0)
	for i: int in w.count:
		if w.ustate[i] == Warband.UState.DYING:
			continue
		var p: Vector2 = w.pos[i]
		var n: int = grid.query_radius(p, unit_radius + Horde.MAX_RADIUS, scratch)
		for k: int in n:
			var e: int = scratch[k]
			var rsum: float = unit_radius + h.radius[e]
			var d: Vector2 = p - h.pos[e]
			var dist2: float = d.length_squared()
			if dist2 >= rsum * rsum or dist2 < 0.000001:
				continue
			var dist: float = sqrt(dist2)
			var overlap: float = rsum - dist
			var nrm: Vector2 = d / dist
			var mu: float = 1.0                      # unit mass
			var me: float = h.mass[e]
			var share_u: float = me / (mu + me)      # a brute (mass 8) barely moves
			p += nrm * overlap * share_u
			h.pos[e] = h.pos[e] - nrm * overlap * (1.0 - share_u)
			engaged[i] = 1
		w.pos[i] = p
```
- `Horde` is the enemy SoA store with the same shape as `Warband`, plus `radius`, `mass`, `flags` (FLYING, SHIELD), a resistances index and status columns.
- Flying enemies (harpies) skip contact resolution entirely. Melee can't reach them, which is the counter design.
- Once units are engaged, zero out their forward feed (`forward = 0` for that row). The blob then "piles up" against a brute wall, which is the readable chaos you want.
- Iterating 300 units times a few neighbors each is fine. If profiling says otherwise, resolve only the front rows. Rear units are never in contact anyway.

## 6. Rendering: one MultiMesh per unit type
The presenter reads sim columns once per rendered frame, interpolates, and writes one buffer per type. The sim never touches rendering.

```gdscript
class_name CrowdPresenter
extends Node3D

const FLOATS_PER_INSTANCE: int = 12      # TRANSFORM_3D, no colors/custom data

var _mmi: Array[MultiMeshInstance3D] = []
var _buf: Array[PackedFloat32Array] = []

func setup(types: Array[UnitType], capacity: int, lane_aabb: AABB) -> void:
	for t: UnitType in types:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D   # set before instance_count
		mm.mesh = t.mesh
		mm.instance_count = capacity
		mm.visible_instance_count = 0
		mm.custom_aabb = lane_aabb                     # avoid runtime AABB recompute
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)
		_mmi.append(mmi)
		var b := PackedFloat32Array()
		b.resize(capacity * FLOATS_PER_INSTANCE)
		_buf.append(b)

func render(w: Warband, alpha: float) -> void:
	for t: int in _mmi.size():
		var b: PackedFloat32Array = _buf[t]   # local handle: writes stay fast
		var k: int = 0
		for i: int in w.count:
			if w.type_idx[i] != t:
				continue
			var p: Vector2 = w.prev[i].lerp(w.pos[i], alpha)
			var v: Vector2 = w.vel[i]
			var s: float = _scale_for(w, i)
			# Yaw from velocity without trig: forward (+y in sim) maps to +Z in world.
			var c: float = 1.0
			var sn: float = 0.0
			var vlen: float = v.length()
			if vlen > 0.05:
				c = v.y / vlen
				sn = v.x / vlen
			var o: int = k * FLOATS_PER_INSTANCE
			# Row-major 3x4: [basis row 0 | origin.x], [row 1 | origin.y], [row 2 | origin.z]
			b[o + 0] = c * s;  b[o + 1] = 0.0; b[o + 2] = sn * s; b[o + 3] = p.x
			b[o + 4] = 0.0;    b[o + 5] = s;   b[o + 6] = 0.0;    b[o + 7] = 0.0
			b[o + 8] = -sn * s; b[o + 9] = 0.0; b[o + 10] = c * s; b[o + 11] = p.y
			k += 1
		_buf[t] = b
		var mm: MultiMesh = _mmi[t].multimesh
		RenderingServer.multimesh_set_buffer(mm.get_rid(), b)
		mm.visible_instance_count = k

func _scale_for(w: Warband, i: int) -> float:
	match w.ustate[i]:
		Warband.UState.SPAWNING:
			return ease(clampf(w.state_t[i] / Warband.SPAWN_TIME, 0.0, 1.0), 0.4)  # pop in
		Warband.UState.DYING:
			return 1.0 - clampf(w.state_t[i] / Warband.DIE_TIME, 0.0, 1.0)
		_:
			return 1.0
```
**Layout verified on Godot 4.6 (Mobile renderer):** 12 transform floats in row-major 3x4 order, then 4 color floats (if `use_colors`), then 4 custom floats (if `use_custom_data`), per instance. The game-shaders and godot-engine skills both confirmed this by read-back. Re-check after engine upgrades and on the Compatibility renderer, which a GitHub PR says lays it out differently. Write one known transform with `set_instance_transform(0, xf)`, then print `multimesh.buffer.slice(0, 12)` and compare. If in doubt, prototype with `set_instance_transform()`. It's slower but layout-proof. Built-in property getters such as `multimesh.buffer` return **copies**, so always build your own array and push it.

Per-instance color or custom data (hit flash, team tint, promotion glow) need `use_colors` / `use_custom_data` set *before* `instance_count`. They add 4 floats per instance each. Drive animation such as walk bob and attack swing in the **vertex shader** from `INSTANCE_ID` and `TIME`, not from GDScript. Godot 4's MultiMesh has an interpolated-buffer API (`set_buffer_interpolated`) for its own physics interpolation. With the custom `SimDriver`, interpolate as shown above.

## 7. Per-tick budget and time-slicing
- **Budget, don't hope.** Example target on a mid-range phone at 60 fps (16.6 ms per frame): sim at most 4 ms per tick (at 30 Hz, about 2 ms per frame on average), presentation buffer writes at most 2 ms. Measure with `Time.get_ticks_usec()` around each system and show it in the debug overlay.
- **Stagger expensive work by index**: `if (i + tick) % 4 == 0: retarget(i)`. Each unit retargets 7.5 times per second at 30 Hz, which is plenty. Same for separation and line-of-sight checks.
- **Level of detail by position**: rear-rank units never melee, so skip contact checks for them. Units far ahead or behind the camera can skip separation.
- **Hard caps with a graceful fallback**: `CAPACITY` units are simulated, and the rest live in `reserve` as a number. The HUD shows `displayed_count()`, so "x2 Archers" on 300 still feels like doubling, and the reserve refills losses.
- **Keep inner loops flat**: avoid calling helper functions per unit in the hottest loop (GDScript call overhead is significant), hoist member lookups and constants into locals, and don't build Strings, Arrays or Dictionaries per unit.
- If a system stays over budget after optimizing, port **that one system** (for example contacts or targeting) to GDExtension or C# while keeping the same SoA layout. The data layout transfers 1:1.

## Sources
- Robert Nystrom, "Data Locality": https://gameprogrammingpatterns.com/data-locality.html
- Nystrom, "Flyweight": https://gameprogrammingpatterns.com/flyweight.html
- Nystrom, "Type Object": https://gameprogrammingpatterns.com/type-object.html
- Craig Reynolds, Boids: https://www.red3d.com/cwr/boids/
- Craig Reynolds, "Steering Behaviors For Autonomous Characters": https://www.red3d.com/cwr/steer/
- Godot docs, Optimization using MultiMeshes: https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
- Godot docs, MultiMesh class: https://docs.godotengine.org/en/stable/classes/class_multimesh.html
- Godot docs, PackedFloat32Array: https://docs.godotengine.org/en/stable/classes/class_packedfloat32array.html
- Godot docs, GDScript static typing: https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html
- Godot PR on MultiMesh physics interpolation (Compatibility renderer buffer layout note): https://github.com/godotengine/godot/pull/91818
- Richard Fabian, Data-Oriented Design (free online book): https://www.dataorienteddesign.com/dodbook/
