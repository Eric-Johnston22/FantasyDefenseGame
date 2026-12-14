class_name CrowdPresenter
extends Node3D
## Draws a crowd store - the Warband or the Horde - with one MultiMesh per type (greybox capsules)
## and the crowd shader. Reads sim state only; one buffer upload per type per frame.
## The store must have: types (defs with radius, tint, id), count, type_idx, ustate (0 = alive),
## state_t, pos, prev, vel, ids, hit_t.
## Buffer layout per instance (verified on 4.8, crowd data contract in game-shaders SKILL.md):
##   12 floats transform (row-major 3x4) + 4 color (type tint) + 4 custom (INSTANCE_CUSTOM:
##   x bob phase, y hit stamp = fmod(t, 64) + 1 or 0, z death stamp (dying variant, later), w movement).

## Most instances drawn per type; extra units still exist in the sim (HUD shows the true count).
const RENDER_CAP: int = 150
const STRIDE: int = 20
const SHADER := preload("res://shaders/crowd_unit.gdshader")
## Speed at which the run animation is at full strength, m/s.
const FULL_MOVE_SPEED: float = 3.0
## Burning stores (those with a `burn_t` column) glow toward this, flickering.
const BURN_COLOR := Color(1.0, 0.85, 0.2) # yellow-orange: must not read as a red goblin

var _store: Object
var _has_burn: bool = false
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
	_die_time = die_time
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	var types: Array = store.types
	for t in types.size():
		var def: Resource = types[t]
		var r: float = def.radius
		var mesh := CapsuleMesh.new()
		mesh.radius = r
		mesh.height = r * 4.0
		mesh.radial_segments = 8
		mesh.rings = 2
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
		_half_heights.append(r * 2.0)


## Call once per rendered frame after the sim advanced. `alpha` interpolates prev -> current tick.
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
	for t in _mm.size():
		var buf: PackedFloat32Array = _buffers[t] # shares storage with _buffers[t]: no copy
		var tint: Color = types[t].tint
		var half_h: float = _half_heights[t]
		var k: int = 0
		for i in count:
			if k >= RENDER_CAP:
				break
			if type_idx[i] != t:
				continue
			var sc: float = 1.0
			if ustate[i] != 0: # dying: shrink away (death puffs and the dissolve variant come in G16)
				sc = 1.0 - clampf(state_t[i] / _die_time, 0.0, 1.0)
				if sc <= 0.0:
					continue
			var p: Vector2 = prev[i].lerp(pos[i], alpha)
			var o: int = k * STRIDE
			# transform: uniform scale, origin at the unit's feet + half height
			buf[o] = sc; buf[o + 1] = 0.0; buf[o + 2] = 0.0; buf[o + 3] = p.x
			buf[o + 4] = 0.0; buf[o + 5] = sc; buf[o + 6] = 0.0; buf[o + 7] = half_h * sc
			buf[o + 8] = 0.0; buf[o + 9] = 0.0; buf[o + 10] = sc; buf[o + 11] = p.y
			var c: Color = tint
			if _has_burn and burn_t[i] > 0.0:
				c = tint.lerp(BURN_COLOR, 0.55 + 0.25 * sin(sim_time * 18.0 + float(ids[i])))
			buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = 1.0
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
