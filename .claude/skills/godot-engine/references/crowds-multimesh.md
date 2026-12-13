# Crowds: MultiMesh, data-oriented simulation, spatial hashing, pooling

Goal: 300 to 600 friendly units plus 200 or more enemies at 60 fps on a mid-range phone. The rule is
**no node per unit**. Units are indices into packed arrays (struct-of-arrays). Each unit type is drawn with
one `MultiMeshInstance3D`. Neighbour queries go through a uniform grid that is rebuilt every tick.

```
features/warband/
  warband.gd          # Node3D: owns CrowdSim + one CrowdRenderer per UnitDef, reads steering
  crowd_renderer.gd   # MultiMeshInstance3D wrapper: begin() / push() / commit()
  crowd_unit.gdshader # per-instance bob / hit flash via INSTANCE_CUSTOM
core/
  crowd_sim.gd        # RefCounted SoA simulation, no nodes
  spatial_grid.gd     # counting-sort uniform grid, zero allocations per tick
```

## 1. MultiMesh facts (Godot 4.8)

- A MultiMesh draws many copies of one mesh in **one draw call** (per surface, per material pass, shadow
  pass included).
- **Setup order matters.** Set `transform_format` first, then `use_colors` / `use_custom_data` (these only
  apply while `instance_count == 0`), then `mesh`, then `instance_count`. Setting `instance_count` clears
  and reallocates the buffer.
- Allocate the maximum `instance_count` once, then change `visible_instance_count` (-1 means all) as units
  die or spawn.
- Per-instance data: transform (`set_instance_transform`), color (`set_instance_color`, read as `COLOR` in
  the shader, or by `StandardMaterial3D` with `vertex_color_use_as_albedo`), and custom data
  (`set_instance_custom_data`, read as `INSTANCE_CUSTOM` in `vertex()`). Color and custom data are 32-bit
  floats on Forward+ and Mobile but **packed to 16-bit on Compatibility**, so keep values in a
  half-precision-friendly range.
- **Bulk upload:** `RenderingServer.multimesh_set_buffer(rid, PackedFloat32Array)` (or `multimesh.buffer = …`).
  The size must be exactly `instance_count * stride`.
  - The stride for 3D is 12 (transform), 16 (+color or +custom) or 20 (+both). The order is transform,
    then color, then custom.
  - The Transform3D is **row-major**:
    `basis.x.x, basis.y.x, basis.z.x, origin.x, basis.x.y, basis.y.y, basis.z.y, origin.y, basis.x.z, basis.y.z, basis.z.z, origin.z`.
    The `CrowdRenderer` below was checked on the 4.6 Mobile renderer: `get_instance_transform`, `get_instance_color`
    and `get_instance_custom_data` read back exactly what `push()` wrote.
- **Culling is all or nothing.** The whole MultiMesh shares one AABB. Set `custom_aabb` to the crowd's
  bounds, otherwise the engine may compute a stale AABB and the crowd vanishes. For very long lanes or
  scattered props, split them into several MultiMeshes by area.
- Don't read data back each frame (`get_instance_transform`, `buffer`). It stalls the renderer. Keep the
  truth in GDScript arrays.
- Physics interpolation: MultiMesh has `physics_interpolation_quality` and `set_buffer_interpolated(curr,
  prev)`. The example below instead interpolates manually in `_process`, which is explicit and works the
  same on every renderer.
- Shadows: every MultiMesh that casts shadows is drawn again in the shadow pass. For crowds, consider
  `cast_shadow = SHADOW_CASTING_SETTING_OFF` plus a blob shadow baked into the mesh or a shader darkening.

## 2. Spatial grid (`core/spatial_grid.gd`)

This is a uniform grid on the XZ plane, centred on the crowd and rebuilt each tick with a counting sort. It
makes no per-tick allocations and uses only packed arrays.

```gdscript
class_name SpatialGrid
extends RefCounted
## Uniform XZ grid rebuilt every tick by counting sort. Items outside the grid clamp to edge cells.

var cell_size: float
var cols: int
var rows: int
var origin: Vector2 = Vector2.ZERO   # world XZ of the grid's min corner

var _cell_start := PackedInt32Array()  # size cols*rows + 1; items of cell c are _sorted[start[c] .. start[c+1])
var _cursor := PackedInt32Array()
var _cell_of := PackedInt32Array()
var _sorted := PackedInt32Array()


func _init(p_cell_size: float = 1.0, p_cols: int = 48, p_rows: int = 64) -> void:
	cell_size = p_cell_size
	cols = p_cols
	rows = p_rows
	_cell_start.resize(cols * rows + 1)
	_cursor.resize(cols * rows)


func cell_index(p: Vector3) -> int:
	var cx: int = clampi(floori((p.x - origin.x) / cell_size), 0, cols - 1)
	var cz: int = clampi(floori((p.z - origin.y) / cell_size), 0, rows - 1)
	return cz * cols + cx


func rebuild(positions: PackedVector3Array, count: int, center: Vector3) -> void:
	origin = Vector2(center.x - cols * cell_size * 0.5, center.z - rows * cell_size * 0.5)
	if _cell_of.size() < count:
		_cell_of.resize(count)
		_sorted.resize(count)
	_cell_start.fill(0)
	for i in count:
		var c: int = cell_index(positions[i])
		_cell_of[i] = c
		_cell_start[c + 1] += 1
	var total: int = cols * rows
	for c in range(1, total + 1):
		_cell_start[c] += _cell_start[c - 1]
	for c in total:
		_cursor[c] = _cell_start[c]
	for i in count:
		var c: int = _cell_of[i]
		_sorted[_cursor[c]] = i
		_cursor[c] += 1


## Writes candidate indices (cells overlapping the circle) into `out` and returns how many.
## `out` is a pre-sized buffer; packed arrays are passed by reference. Caller does the distance test.
func query(p: Vector3, radius: float, out: PackedInt32Array) -> int:
	var n: int = 0
	var cap: int = out.size()
	var x0: int = clampi(floori((p.x - radius - origin.x) / cell_size), 0, cols - 1)
	var x1: int = clampi(floori((p.x + radius - origin.x) / cell_size), 0, cols - 1)
	var z0: int = clampi(floori((p.z - radius - origin.y) / cell_size), 0, rows - 1)
	var z1: int = clampi(floori((p.z + radius - origin.y) / cell_size), 0, rows - 1)
	for cz in range(z0, z1 + 1):
		var row: int = cz * cols
		for cx in range(x0, x1 + 1):
			var c: int = row + cx
			for s in range(_cell_start[c], _cell_start[c + 1]):
				if n >= cap:
					return n
				out[n] = _sorted[s]
				n += 1
	return n


## Index of the nearest item within `radius` (XZ distance), or -1.
func nearest(p: Vector3, radius: float, positions: PackedVector3Array) -> int:
	var best: int = -1
	var best_d2: float = radius * radius
	var x0: int = clampi(floori((p.x - radius - origin.x) / cell_size), 0, cols - 1)
	var x1: int = clampi(floori((p.x + radius - origin.x) / cell_size), 0, cols - 1)
	var z0: int = clampi(floori((p.z - radius - origin.y) / cell_size), 0, rows - 1)
	var z1: int = clampi(floori((p.z + radius - origin.y) / cell_size), 0, rows - 1)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var c: int = cz * cols + cx
			for s in range(_cell_start[c], _cell_start[c + 1]):
				var idx: int = _sorted[s]
				var q: Vector3 = positions[idx]
				var dx: float = q.x - p.x
				var dz: float = q.z - p.z
				var d2: float = dx * dx + dz * dz
				if d2 < best_d2:
					best_d2 = d2
					best = idx
	return best
```

Choose `cell_size` about equal to the largest query radius (separation 0.6 to 1 m, so use 1 m; ranged
targeting uses a separate, coarser grid or `nearest` with a larger radius). Make the grid big enough to
contain the formation. Units outside it are still found, just less efficiently.

## 3. Crowd simulation (`core/crowd_sim.gd`)

The crowd is stored as struct-of-arrays and kept dense: a dead unit is swap-removed. The formation puts
melee in front, ranged in the middle and magic at the back. Lane travel goes toward **-Z** (Godot's
forward direction).

```gdscript
class_name CrowdSim
extends RefCounted
## Data-oriented crowd. Unit i lives at index i of every array; indices [0, count) are alive.

var count: int = 0
var capacity: int
var defs: Array[UnitDef] = []          # type_id -> definition

var pos := PackedVector3Array()
var prev_pos := PackedVector3Array()   # for render interpolation
var slot_offset := PackedVector3Array()
var type_id := PackedInt32Array()
var hp := PackedInt32Array()
var cooldown := PackedFloat32Array()
var flash := PackedFloat32Array()      # hit flash 0..1
var phase := PackedFloat32Array()      # animation phase 0..1

var grid: SpatialGrid
var spacing: float = 0.8
var max_columns: int = 11
var follow_sharpness: float = 8.0
var separation_radius: float = 0.6

var _slots_dirty: bool = true
var _neighbors := PackedInt32Array()


func _init(p_capacity: int, p_defs: Array[UnitDef]) -> void:
	capacity = p_capacity
	defs = p_defs
	pos.resize(capacity)
	prev_pos.resize(capacity)
	slot_offset.resize(capacity)
	type_id.resize(capacity)
	hp.resize(capacity)
	cooldown.resize(capacity)
	flash.resize(capacity)
	phase.resize(capacity)
	grid = SpatialGrid.new(1.0, 32, 64)
	_neighbors.resize(48)


## NOTE: this illustration uses the global randf()/randf_range(), which is NOT deterministic.
## In the project, spawn position jitter and cooldown offsets are gameplay: draw them from the
## sim's SeededRng stream (core/seeded_rng.gd, e.g. sim.combat_rng.randf()). Only the cosmetic
## `phase` may use unseeded randomness. scripts/run-tests.ps1 rejects global random calls in core/.
func spawn(type: int, n: int, at: Vector3) -> int:
	var added: int = 0
	var def: UnitDef = defs[type]
	while added < n and count < capacity:
		var i: int = count
		pos[i] = at + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6))
		prev_pos[i] = pos[i]
		type_id[i] = type
		hp[i] = def.max_hp
		cooldown[i] = randf() * def.attack_interval
		flash[i] = 0.0
		phase[i] = randf()
		count += 1
		added += 1
	_slots_dirty = true
	return added


func kill(i: int) -> void:
	var last: int = count - 1
	if i != last:
		pos[i] = pos[last]
		prev_pos[i] = prev_pos[last]
		type_id[i] = type_id[last]
		hp[i] = hp[last]
		cooldown[i] = cooldown[last]
		flash[i] = flash[last]
		phase[i] = phase[last]
	count = last
	_slots_dirty = true


## Iterate kills from high index to low so swap-remove doesn't skip anyone.
func damage(i: int, amount: int) -> bool:
	hp[i] -= amount
	flash[i] = 1.0
	if hp[i] <= 0:
		kill(i)
		return true
	return false


func step(delta: float, anchor: Vector3) -> void:
	if _slots_dirty:
		_rebuild_slots()
	for i in count:
		prev_pos[i] = pos[i]
	grid.rebuild(pos, count, anchor)
	var k: float = 1.0 - exp(-follow_sharpness * delta)   # frame-rate independent smoothing
	var r: float = separation_radius
	var r2: float = r * r
	for i in count:
		var p: Vector3 = pos[i]
		p += (anchor + slot_offset[i] - p) * k
		var n: int = grid.query(p, r, _neighbors)
		var push := Vector3.ZERO
		for j in n:
			var o: int = _neighbors[j]
			if o == i:
				continue
			var q: Vector3 = pos[o]
			var dx: float = p.x - q.x
			var dz: float = p.z - q.z
			var d2: float = dx * dx + dz * dz
			if d2 > 0.0001 and d2 < r2:
				var d: float = sqrt(d2)
				var s: float = (r - d) / d * 0.5
				push.x += dx * s
				push.z += dz * s
		pos[i] = p + push
		flash[i] = maxf(flash[i] - delta * 5.0, 0.0)


@warning_ignore("integer_division")
func _rebuild_slots() -> void:
	_slots_dirty = false
	var cols: int = clampi(ceili(sqrt(float(count) * 1.4)), 1, max_columns)
	var k: int = 0
	for role: int in [UnitDef.Role.MELEE, UnitDef.Role.RANGED, UnitDef.Role.MAGIC]:
		for i in count:
			if defs[type_id[i]].role != role:
				continue
			var col: int = k % cols
			var row: int = k / cols
			slot_offset[i] = Vector3((col - (cols - 1) * 0.5) * spacing, 0.0, row * spacing)
			k += 1
```

Notes:

- Cost: the separation loop is the hot part, roughly `count × neighbours`. At about 500 units it's fine on
  desktop. On a phone, profile it. Cheap wins: run separation every second tick (alternate even and odd
  indices), shrink `_neighbors`, or drop separation and rely on formation slots.
  If it's still too slow, move `step()` into a GDExtension and keep the same arrays as the interface.
- Combat: build a second `CrowdSim` (or a leaner `HordeSim`) for enemies with its own grid. Ranged units
  call `enemy_sim.grid.nearest(pos[i], def.attack_range, enemy_sim.pos)` when their `cooldown` reaches
  zero. Collect deaths in a list, sort it in descending order, then call `kill()` for each.
- Gate math: `x2 Archers` means `spawn(archer_type, count_of(archer_type), anchor)`. Cap the total at
  `capacity` and convert any overflow into a "power" stat, so numbers can grow while the draw count stays
  bounded. Show the displayed army count from a separate integer if needed.

## 4. Renderer (`features/warband/crowd_renderer.gd`)

```gdscript
class_name CrowdRenderer
extends MultiMeshInstance3D
## Draws up to max_instances copies of one mesh. Each frame: begin(), push() per unit, commit().
## Positions are world-space; the node is top_level at the origin.

const STRIDE: int = 20  # 12 transform + 4 color + 4 custom

@export var max_instances: int = 512
@export var unit_mesh: Mesh
@export var bounds_padding: Vector3 = Vector3(1.5, 3.0, 1.5)

var _buffer := PackedFloat32Array()
var _count: int = 0
var _min := Vector3.ZERO
var _max := Vector3.ZERO


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # we interpolate ourselves
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D   # 1. format
	mm.use_colors = true                           # 2. flags (before instance_count!)
	mm.use_custom_data = true
	mm.mesh = unit_mesh                            # 3. mesh
	mm.instance_count = max_instances              # 4. allocate
	mm.visible_instance_count = 0
	multimesh = mm
	_buffer.resize(max_instances * STRIDE)


func begin() -> void:
	_count = 0
	_min = Vector3(INF, INF, INF)
	_max = Vector3(-INF, -INF, -INF)


## yaw in radians around +Y; s = uniform scale.
## custom: r = anim phase, g = hit flash, b = state, a = free.
func push(p: Vector3, yaw: float, s: float, color: Color, custom: Color) -> void:
	if _count >= max_instances:
		return
	var o: int = _count * STRIDE
	var c: float = cos(yaw) * s
	var sn: float = sin(yaw) * s
	# Row-major Transform3D of Basis(Vector3.UP, yaw).scaled(s) + origin
	_buffer[o] = c
	_buffer[o + 1] = 0.0
	_buffer[o + 2] = sn
	_buffer[o + 3] = p.x
	_buffer[o + 4] = 0.0
	_buffer[o + 5] = s
	_buffer[o + 6] = 0.0
	_buffer[o + 7] = p.y
	_buffer[o + 8] = -sn
	_buffer[o + 9] = 0.0
	_buffer[o + 10] = c
	_buffer[o + 11] = p.z
	_buffer[o + 12] = color.r
	_buffer[o + 13] = color.g
	_buffer[o + 14] = color.b
	_buffer[o + 15] = color.a
	_buffer[o + 16] = custom.r
	_buffer[o + 17] = custom.g
	_buffer[o + 18] = custom.b
	_buffer[o + 19] = custom.a
	_min = _min.min(p)
	_max = _max.max(p)
	_count += 1


func commit() -> void:
	RenderingServer.multimesh_set_buffer(multimesh.get_rid(), _buffer)
	multimesh.visible_instance_count = _count
	if _count > 0:
		multimesh.custom_aabb = AABB(_min - bounds_padding, (_max - _min) + bounds_padding * 2.0)
```

Facing: Godot's forward is **-Z**. glTF models from Blender usually face **+Z** after import. Either rotate
the mesh in the import settings, or pass `yaw = PI` for units running toward -Z.

## 5. Instance shader (`crowd_unit.gdshader`)

The shader adds a cheap run bob, per-instance tint and a hit flash. There are no skeletons.

```glsl
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// MINIMAL ILLUSTRATION ONLY. The production crowd shaders and the canonical INSTANCE_CUSTOM contract
// (x = bob phase, y = hit stamp, z = death stamp, w = movement; VAT: first frame, frame count,
// phase/stamp, +-fps) live in .claude/skills/game-shaders/ (SKILL.md "crowd data contract",
// shaders/crowd_unit.gdshaderinc, shaders/vat_crowd.gdshader). Use those in the project.

uniform vec4 base_color : source_color = vec4(1.0);
uniform float bob_height = 0.08;
uniform float bob_speed = 11.0;
uniform float lean = 0.08;

varying float v_flash;

void vertex() {
	// INSTANCE_CUSTOM is only readable in vertex(); pass to fragment via varying.
	float ph = INSTANCE_CUSTOM.r * 6.2831853;
	float t = TIME * bob_speed + ph;
	VERTEX.y += abs(sin(t)) * bob_height;
	VERTEX.x += sin(t) * lean * VERTEX.y;     // small sway, stronger at the head
	v_flash = INSTANCE_CUSTOM.g;
}

void fragment() {
	// COLOR includes the per-instance color when MultiMesh.use_colors is on.
	vec3 c = base_color.rgb * COLOR.rgb;
	ALBEDO = mix(c, vec3(1.0), clamp(v_flash, 0.0, 1.0));
}
```

Assign it through a `ShaderMaterial` on the mesh's surface or as the renderer's `material_override`.

Ideas for richer crowd animation without skeletons:

- **Vertex animation textures (VAT):** bake the run and attack loops from Blender into a texture (rows are
  frames, columns are vertices), then sample it in `vertex()` with `texelFetch(vat, ivec2(VERTEX_ID, frame), 0)`.
  Use `INSTANCE_CUSTOM` for the frame offset and the clip. That gives one draw call with real animation.
- **Rigid part animation:** split units into 2 or 3 rigid parts (body, weapon arm) in separate MultiMeshes,
  and rotate the weapon in the shader during an attack.
- Use `INSTANCE_ID` for cheap per-instance variation when no custom data is needed.

## 6. Tying it together (`features/warband/warband.gd`)

```gdscript
class_name Warband
extends Node3D

signal army_count_changed(total: int)

@export var unit_defs: Array[UnitDef] = []    # index == type_id
@export var max_units: int = 600
@export var forward_speed: float = 8.0
@export var lane_half_width: float = 4.0
@export var crowd_shader_material: Material

var sim: CrowdSim
var anchor := Vector3.ZERO
var _renderers: Array[CrowdRenderer] = []

@onready var _steer: SteerInput = %SteerInput


func _ready() -> void:
	sim = CrowdSim.new(max_units, unit_defs)
	for def: UnitDef in unit_defs:
		var r := CrowdRenderer.new()
		r.unit_mesh = def.mesh
		r.max_instances = max_units
		r.material_override = crowd_shader_material
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)  # _ready() runs now, after exports are set
		_renderers.append(r)
	anchor = global_position
	sim.spawn(0, 20, anchor)
	army_count_changed.emit(sim.count)


func _physics_process(delta: float) -> void:
	anchor.z -= forward_speed * delta
	anchor.x = clampf(_steer.steer_x, -lane_half_width, lane_half_width)
	sim.step(delta, anchor)


func _process(_delta: float) -> void:
	var f: float = Engine.get_physics_interpolation_fraction()
	var pos := sim.pos          # local refs: faster lookups in the loop
	var prev := sim.prev_pos
	var types := sim.type_id
	var flash := sim.flash
	var phase := sim.phase
	for r: CrowdRenderer in _renderers:
		r.begin()
	for i in sim.count:
		var t: int = types[i]
		var p: Vector3 = prev[i].lerp(pos[i], f)
		_renderers[t].push(p, PI, 1.0, unit_defs[t].tint, Color(phase[i], flash[i], 0.0, 0.0))
	for r: CrowdRenderer in _renderers:
		r.commit()


func apply_gate(gate: GateDef) -> void:
	var t: int = unit_defs.find(gate.unit)
	match gate.op:
		GateDef.Op.ADD:
			sim.spawn(maxi(t, 0), int(gate.amount), anchor)
		GateDef.Op.MULTIPLY:
			var have: int = 0
			for i in sim.count:
				if t < 0 or sim.type_id[i] == t:
					have += 1
			sim.spawn(maxi(t, 0), int(have * (gate.amount - 1.0)), anchor)
		GateDef.Op.SUBTRACT:
			for _n in int(gate.amount):
				if sim.count == 0:
					break
				sim.kill(sim.count - 1)
	army_count_changed.emit(sim.count)
```

The camera rig reads `warband.anchor`. Its `_process` should follow the anchor with smoothing (see
`3d-rendering-mobile.md`).

## 7. Going lower: RenderingServer directly

Skip the node, for example to manage dozens of MultiMeshes from one manager:

```gdscript
var _mm: RID
var _inst: RID
var _mesh_ref: Mesh   # keep the Resource alive; RIDs are not reference-counted

func create_crowd(mesh: Mesh, max_count: int) -> void:
	_mesh_ref = mesh
	_mm = RenderingServer.multimesh_create()
	RenderingServer.multimesh_allocate_data(_mm, max_count, RenderingServer.MULTIMESH_TRANSFORM_3D, true, true)
	RenderingServer.multimesh_set_mesh(_mm, mesh.get_rid())
	_inst = RenderingServer.instance_create2(_mm, get_world_3d().scenario)
	RenderingServer.multimesh_set_visible_instances(_mm, 0)

func upload(buffer: PackedFloat32Array, visible: int, aabb: AABB) -> void:
	RenderingServer.multimesh_set_buffer(_mm, buffer)
	RenderingServer.multimesh_set_visible_instances(_mm, visible)
	RenderingServer.multimesh_set_custom_aabb(_mm, aabb)

func _exit_tree() -> void:
	RenderingServer.free_rid(_inst)
	RenderingServer.free_rid(_mm)
```

Rules: keep references to the Resources you pass as RIDs, never query the server every frame, and free
every RID you create.

## 8. Physics alternatives for crowds

| Approach | Cost profile | Use for |
|---|---|---|
| **SpatialGrid (above)** | O(n) rebuild plus O(k) queries, all in GDScript, no physics engine | Unit-to-unit separation, melee contact, AoE (meteor radius: `grid.query` then a distance check), harpy targeting |
| Pure math on the lane | O(1) | Gates (crowd crosses the gate's z), pickups in lanes, boss breath sweep (an angle and range test against each unit) |
| `PhysicsDirectSpaceState3D` queries (`get_world_3d().direct_space_state`) | Per-query overhead. 4.8 adds non-allocating `*_into` variants (`intersect_ray_into`, `intersect_shape_into`, …) that are much faster in hot loops. | A few raycasts per tick: projectiles against boss colliders, the hero's ability targeting the terrain |
| `Area3D` / `PhysicsServer3D.area_*` | Engine-managed broadphase and signals | A handful of large triggers (boss arena entry, checkpoint) |
| `CharacterBody3D` / `RigidBody3D` per unit | Very expensive at our scale | **Never for crowd units.** Fine for the hero, bosses and a few debris pieces. |

Raycast example (works in all 4.x):

```gdscript
func ray_hit(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(q)  # {} when nothing hit
```

Reuse one `PhysicsRayQueryParameters3D` object and change its `from` / `to` in loops to avoid
allocations. Only call space-state queries from `_physics_process`.

## 9. Object pooling (nodes that do exist)

Projectiles VFX, damage numbers, gate break FX, coins: pool them and never `instantiate()` or `queue_free()`
during combat.

```gdscript
class_name NodePool
extends Node
## Pre-instantiates `prewarm` copies of `scene`; acquire()/release() toggle visibility and processing.

@export var scene: PackedScene
@export var prewarm: int = 32

var _free: Array[Node] = []


func _ready() -> void:
	for i in prewarm:
		_free.push_back(_make())


func acquire() -> Node:
	var n: Node = _free.pop_back() if not _free.is_empty() else _make()
	n.process_mode = Node.PROCESS_MODE_INHERIT
	if n is Node3D:
		(n as Node3D).show()
	return n


func release(n: Node) -> void:
	n.process_mode = Node.PROCESS_MODE_DISABLED
	if n is Node3D:
		(n as Node3D).hide()
	_free.push_back(n)


func _make() -> Node:
	var n: Node = scene.instantiate()
	n.process_mode = Node.PROCESS_MODE_DISABLED
	if n is Node3D:
		(n as Node3D).hide()
	add_child(n)
	return n
```

- After repositioning a pooled `Node3D` with physics interpolation on, call `reset_physics_interpolation()`.
- For pure visual one-shots, pool `GPUParticles3D` and call `restart()`. For hundreds of arrows, use a
  MultiMesh "projectile renderer" fed by a packed array, the same pattern as the crowd.

## 10. LOD for crowds

- Mesh LOD (automatic, generated on import) is chosen for the whole MultiMesh from its AABB and the camera
  distance, not per instance. With our close portrait camera, just author low-poly units (300 to 800 tris).
- For a far-away horde, use a second MultiMesh with a simpler mesh (an impostor quad or a 50-tri version).
  Have `push()` route each unit to the near or far renderer based on its z distance from the camera.
- `GeometryInstance3D.visibility_range_begin/end` (HLOD) works per node, so it can fade a whole far
  MultiMesh in or out.

## Sources

- https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
- https://docs.godotengine.org/en/stable/classes/class_multimesh.html
- https://docs.godotengine.org/en/stable/classes/class_multimeshinstance3d.html
- https://docs.godotengine.org/en/stable/classes/class_renderingserver.html (multimesh_set_buffer layout, multimesh_allocate_data, instance_create2, free_rid)
- https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/RenderingServer.xml
- https://docs.godotengine.org/en/stable/tutorials/performance/using_servers.html
- https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
- https://docs.godotengine.org/en/stable/classes/class_physicsdirectspacestate3d.html (4.8 *_into methods)
- https://docs.godotengine.org/en/stable/tutorials/physics/ray-casting.html
- https://docs.godotengine.org/en/stable/classes/class_packedfloat32array.html (packed arrays passed by reference)
- https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html
- https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html
- https://godotengine.org/releases/4.8/
