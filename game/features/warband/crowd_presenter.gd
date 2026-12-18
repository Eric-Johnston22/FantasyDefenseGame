class_name CrowdPresenter
extends Node3D
## Draws a crowd store - the Warband or the Horde - with one MultiMesh per type (greybox capsules)
## and the crowd shader. Reads sim state only; one buffer upload per type per frame.
## The store must have: types (defs with radius, tint, id), count, type_idx, ustate (0 = alive),
## state_t, pos, prev, vel, ids, hit_t.
## Buffer layout per instance (verified on 4.8, crowd data contract in game-shaders SKILL.md):
##   12 floats transform (row-major 3x4) + 4 color (rgb type tint, a = 1 - burn amount) + 4 custom (INSTANCE_CUSTOM:
##   x bob phase, y hit stamp = fmod(t, 64) + 1 or 0, z death stamp (dying variant, later), w movement).

## Most instances drawn per type; extra units still exist in the sim (HUD shows the true count).
const RENDER_CAP: int = 700
const STRIDE: int = 20
const SHADER := preload("res://shaders/crowd_unit.gdshader")
## Speed at which the run animation is at full strength, m/s.
const FULL_MOVE_SPEED: float = 3.0
## Stores with a `burn_t` column show Burning as shader flames (COLOR.a); they fade out over the
## last BURN_FADE seconds of the status.
const BURN_FADE: float = 0.5
## Collapsed enemies (Horde.UState.DOWN, skeletons) lie as a flat, dimmed pile; on rising they
## stretch back up over RISE_TIME.
const DOWN_STATE: int = 2
const PILE_SCALE := Vector3(1.5, 0.22, 1.5)
const PILE_DIM: float = 0.6
const RISE_TIME: float = 0.4

var _store: Object
var _has_burn: bool = false
var _has_chill: bool = false
## Chilled enemies (Frost, D25) take on this frosty tint.
const CHILL_TINT := Color(0.62, 0.85, 1.0)
var _has_revives: bool = false
var _die_time: float = 0.35
var _material: ShaderMaterial
var _mm: Array[MultiMesh] = []
var _buffers: Array[PackedFloat32Array] = []
var _half_heights := PackedFloat32Array()


func setup(store: Object, die_time: float = 0.35) -> void:
	for c in get_children():
		c.queue_free()
	_mm.clear()
	_buffers.clear()
	_half_heights.clear()
	_store = store
	_has_burn = "burn_t" in store
	_has_chill = "chill_t" in store
	_has_revives = "revives" in store
	_die_time = die_time
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	var types: Array = store.types
	for t in types.size():
		var def: Resource = types[t]
		var r: float = def.radius
		var body: int = def.body if "body" in def else 0
		var mesh: PrimitiveMesh = _body_mesh(body, r)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = RENDER_CAP
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Crowd_%s" % def.id
		mmi.multimesh = mm
		mmi.material_override = _material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_mm.append(mm)
		var buf := PackedFloat32Array()
		buf.resize(RENDER_CAP * STRIDE)
		_buffers.append(buf)
		_half_heights.append(_body_height(body, r) * 0.5)


## Greybox silhouettes (EnemyDef.Body): units are capsules; enemies differ by shape at a glance.
static func _body_height(body: int, r: float) -> float:
	match body:
		1: return r * 3.0   # SQUAT
		2: return r * 5.4   # SPINDLY
		3: return r * 3.2   # HULK
		4: return r * 1.3   # RAM
		5: return r * 2.4   # SIEGE_TOWER (r 1.6: ~3.8 m, over a 2-2.8 m wall)
		6: return r * 1.1   # CATAPULT
	return r * 4.0


static func _body_mesh(body: int, r: float) -> PrimitiveMesh:
	var hgt: float = _body_height(body, r)
	match body:
		4: # a long roofed shed on wheels
			var ram := PrismMesh.new()
			ram.size = Vector3(r * 1.5, hgt, r * 2.4)
			return ram
		5: # a tall square tower
			var tw := BoxMesh.new()
			tw.size = Vector3(r * 1.7, hgt, r * 1.7)
			return tw
		6: # a low wide frame
			var cat := BoxMesh.new()
			cat.size = Vector3(r * 1.9, hgt, r * 1.4)
			return cat
		2: # thin, tall, angular: a skeleton
			var box := BoxMesh.new()
			box.size = Vector3(r * 1.4, hgt, r * 0.8)
			return box
		3: # shoulders wider than hips: a troll
			var cyl := CylinderMesh.new()
			cyl.top_radius = r * 1.15
			cyl.bottom_radius = r * 0.7
			cyl.height = hgt
			cyl.radial_segments = 8
			cyl.rings = 1
			return cyl
	var cap := CapsuleMesh.new() # CAPSULE, or SQUAT (short and round: a goblin)
	cap.radius = r
	cap.height = hgt
	cap.radial_segments = 8
	cap.rings = 2
	return cap


## Call once per rendered frame after the sim advanced. `alpha` interpolates prev -> current tick.
## Raises every unit of type `t` by `y` metres (the hero standing on the keep's wall).
func set_lift(t: int, y: float) -> void:
	if _lift.size() <= t:
		_lift.resize(t + 1)
	_lift[t] = y


var _lift := PackedFloat32Array()
## Optional per-instance lift (siege: soldiers and enemies on the wall walk, enemies on ladders):
## Callable(index: int, p: Vector2) -> float, added on top of the type's lift.
var lift_fn: Callable


func update_view(alpha: float, sim_time: float) -> void:
	if _store == null:
		return
	_material.set_shader_parameter("sim_time", fmod(sim_time, 64.0))
	var s := _store
	var count: int = s.count
	var types: Array = s.types
	var type_idx: PackedInt32Array = s.type_idx
	var ustate: PackedByteArray = s.ustate
	var state_t: PackedFloat32Array = s.state_t
	var pos: PackedVector2Array = s.pos
	var prev: PackedVector2Array = s.prev
	var vel: PackedVector2Array = s.vel
	var ids: PackedInt32Array = s.ids
	var hit_t: PackedFloat32Array = s.hit_t
	var burn_t := PackedFloat32Array()
	if _has_burn:
		burn_t = s.burn_t
	var chill_t := PackedFloat32Array()
	if _has_chill:
		chill_t = s.chill_t
	var revives := PackedByteArray()
	if _has_revives:
		revives = s.revives
	for t in _mm.size():
		var buf: PackedFloat32Array = _buffers[t] # shares storage with _buffers[t]: no copy
		var tint: Color = types[t].tint
		var half_h: float = _half_heights[t] + (_lift[t] if t < _lift.size() else 0.0)
		var k: int = 0
		for i in count:
			if k >= RENDER_CAP:
				break
			if type_idx[i] != t:
				continue
			var sc := Vector3.ONE
			var dim: float = 1.0
			if ustate[i] == DOWN_STATE: # bone pile, waiting to rise
				sc = PILE_SCALE
				dim = PILE_DIM
			elif ustate[i] != 0: # dying: shrink away (death puffs and the dissolve variant come in G16)
				sc = Vector3.ONE * (1.0 - clampf(state_t[i] / _die_time, 0.0, 1.0))
				if sc.x <= 0.0:
					continue
			elif _has_revives and revives[i] > 0 and state_t[i] < RISE_TIME: # reassembling
				sc = PILE_SCALE.lerp(Vector3.ONE, state_t[i] / RISE_TIME)
			var p: Vector2 = prev[i].lerp(pos[i], alpha)
			var extra: float = lift_fn.call(i, p) if lift_fn.is_valid() else 0.0
			var o: int = k * STRIDE
			# transform: axis scale, origin at the unit's feet + half height
			buf[o] = sc.x; buf[o + 1] = 0.0; buf[o + 2] = 0.0; buf[o + 3] = p.x
			buf[o + 4] = 0.0; buf[o + 5] = sc.y; buf[o + 6] = 0.0; buf[o + 7] = half_h + extra - _half_heights[t] * (1.0 - sc.y)
			buf[o + 8] = 0.0; buf[o + 9] = 0.0; buf[o + 10] = sc.z; buf[o + 11] = p.y
			var c: Color = tint * dim
			if _has_chill and chill_t[i] > 0.0:
				c = c.lerp(CHILL_TINT, 0.6)
			var burn: float = clampf(burn_t[i] / BURN_FADE, 0.0, 1.0) if _has_burn else 0.0
			buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = 1.0 - burn
			buf[o + 16] = fposmod(float(ids[i]) * 0.618034, 1.0)
			buf[o + 17] = fmod(hit_t[i], 64.0) + 1.0 if hit_t[i] >= 0.0 else 0.0
			buf[o + 18] = 0.0
			buf[o + 19] = minf(1.0, vel[i].length() / FULL_MOVE_SPEED)
			k += 1
		RenderingServer.multimesh_set_buffer(_mm[t].get_rid(), buf)
		_mm[t].visible_instance_count = k


## Instances drawn for type `t` last frame (for tests and the debug HUD).
func drawn_count(t: int) -> int:
	return _mm[t].visible_instance_count


## Rune glow on every unit type of `role` (e.g. Fire on archers). Color(0,0,0,0) turns it off.
func set_role_glow(role: UnitDef.Role, glow: Color) -> void:
	var types: Array = _store.types
	for t in _mm.size():
		if types[t] is UnitDef and (types[t] as UnitDef).role == role:
			(get_child(t) as GeometryInstance3D).set_instance_shader_parameter("rune_glow", glow)
