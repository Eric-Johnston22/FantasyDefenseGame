class_name CrowdPresenter
extends Node3D
## Draws a Warband with one MultiMesh per unit type (greybox capsules) and the crowd shader.
## Reads sim state only; writes one buffer per type per frame (RenderingServer.multimesh_set_buffer).
## Buffer layout per instance (verified on 4.8, crowd data contract in game-shaders SKILL.md):
##   12 floats transform (row-major 3x4) + 4 color (type tint) + 4 custom (INSTANCE_CUSTOM).

## Most instances drawn per type; extra units still exist in the sim (HUD shows the true count).
const RENDER_CAP: int = 150
const STRIDE: int = 20
const SHADER := preload("res://shaders/crowd_unit.gdshader")

var _warband: Warband
var _material: ShaderMaterial
var _mm: Array[MultiMesh] = []
var _buffers: Array[PackedFloat32Array] = []
var _half_heights := PackedFloat32Array()


func setup(warband: Warband) -> void:
	for c in get_children():
		c.queue_free()
	_mm.clear()
	_buffers.clear()
	_half_heights.clear()
	_warband = warband
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	for t in warband.types.size():
		var def: UnitDef = warband.types[t]
		var mesh := CapsuleMesh.new()
		mesh.radius = def.radius
		mesh.height = def.radius * 4.0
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
		_half_heights.append(def.radius * 2.0)


## Call once per rendered frame after the sim advanced. `alpha` interpolates prev -> current tick.
func update_view(alpha: float, sim_time: float) -> void:
	if _warband == null:
		return
	_material.set_shader_parameter("sim_time", fmod(sim_time, 64.0))
	var w := _warband
	for t in _mm.size():
		# Take the buffer out of the array while writing: packed arrays are copy-on-write, and a
		# second reference would make every element write copy the whole buffer.
		var buf: PackedFloat32Array = _buffers[t]
		_buffers[t] = PackedFloat32Array()
		var tint: Color = w.types[t].tint
		var half_h: float = _half_heights[t]
		var k: int = 0
		for i in w.count:
			if k >= RENDER_CAP:
				break
			if w.type_idx[i] != t or w.ustate[i] != Warband.UState.ALIVE:
				continue # dying units get the dissolve variant later (G13)
			var p: Vector2 = w.prev[i].lerp(w.pos[i], alpha)
			var o: int = k * STRIDE
			# transform: identity basis, origin at the unit's feet + half height
			buf[o] = 1.0; buf[o + 1] = 0.0; buf[o + 2] = 0.0; buf[o + 3] = p.x
			buf[o + 4] = 0.0; buf[o + 5] = 1.0; buf[o + 6] = 0.0; buf[o + 7] = half_h
			buf[o + 8] = 0.0; buf[o + 9] = 0.0; buf[o + 10] = 1.0; buf[o + 11] = p.y
			# color: type tint
			buf[o + 12] = tint.r; buf[o + 13] = tint.g; buf[o + 14] = tint.b; buf[o + 15] = 1.0
			# custom: x bob phase (stable per unit), y hit stamp, z death stamp, w movement
			buf[o + 16] = fposmod(float(w.ids[i]) * 0.618034, 1.0)
			buf[o + 17] = 0.0
			buf[o + 18] = 0.0
			buf[o + 19] = 1.0
			k += 1
		RenderingServer.multimesh_set_buffer(_mm[t].get_rid(), buf)
		_mm[t].visible_instance_count = k
		_buffers[t] = buf


## Instances drawn for type `t` last frame (for tests and the debug HUD).
func drawn_count(t: int) -> int:
	return _mm[t].visible_instance_count


## Rune glow on every unit type of `role` (e.g. Fire on archers). Color(0,0,0,0) turns it off.
func set_role_glow(role: UnitDef.Role, glow: Color) -> void:
	for t in _mm.size():
		if _warband.types[t].role == role:
			(get_child(t) as GeometryInstance3D).set_instance_shader_parameter("rune_glow", glow)
