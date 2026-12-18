class_name ProjectilePresenter
extends Node3D
## Draws arrows in flight (Projectiles) as one MultiMesh of thin unshaded sticks, pointing along
## their velocity with a shallow visual arc. Fire arrows are orange and a little thicker. Hero
## bolts fly flat at chest height, gold and thick: the player's own shots must stand out.
## Buffer per instance: 12 floats transform (row-major 3x4) + 4 color.

const RENDER_CAP: int = 1024
const STRIDE: int = 16
const LAUNCH_H: float = 1.1  # bow height, m
const ARC_H: float = 1.2     # extra height at mid-flight
## Indirect fire from the courtyard arcs high over the wall.
const LOB_ARC_H: float = 7.0
const PLAIN := Color(0.95, 0.9, 0.75)
const FIRE := Color(1.0, 0.5, 0.1)
const BOLT := Color(1.0, 0.92, 0.35)
const BOLT_H: float = 1.0

var _p: Projectiles
var _mm: MultiMesh
var _buf := PackedFloat32Array()


func setup(projectiles: Projectiles) -> void:
	_p = projectiles
	if _mm == null:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.14, 0.14, 1.3) # oversized on purpose: an arrow must read on a phone
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mesh.material = mat
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_3D
		_mm.use_colors = true
		_mm.mesh = mesh
		_mm.instance_count = RENDER_CAP
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Arrows"
		mmi.multimesh = _mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_buf.resize(RENDER_CAP * STRIDE)
	_mm.visible_instance_count = 0


func update_view(alpha: float) -> void:
	if _p == null:
		return
	var p := _p
	var n: int = mini(p.count, RENDER_CAP)
	var buf := _buf
	for i in n:
		var g: Vector2 = p.prev[i].lerp(p.pos[i], alpha)
		var bolt: bool = p.kind[i] == Projectiles.KIND_BOLT
		var f: float = 1.0 - clampf(p.ttl[i] / p.flight[i], 0.0, 1.0) # 0 at launch, 1 at expiry
		var arc: float = LOB_ARC_H if p.kind[i] == Projectiles.KIND_LOB else ARC_H # high over the wall
		var h: float = BOLT_H if bolt else LAUNCH_H + arc * 4.0 * f * (1.0 - f) - f * LAUNCH_H * 0.6
		var d: Vector2 = p.vel[i].normalized()
		# Pitch along the arc: dh/df over the ground distance of the whole flight.
		var slope: float = 0.0 if bolt else (arc * 4.0 * (1.0 - 2.0 * f) - LAUNCH_H * 0.6) / maxf(p.flight[i] * p.vel[i].length(), 0.1)
		var dir := Vector3(d.x, -slope, d.y).normalized() # stick points along +Z of its basis
		var x_axis := Vector3(dir.z, 0.0, -dir.x).normalized()
		var y_axis := dir.cross(x_axis)
		var s: float = 2.0 if bolt else (1.4 if p.dtype[i] == RuneDef.Element.FIRE else 1.0)
		var o: int = i * STRIDE
		buf[o] = x_axis.x * s; buf[o + 1] = y_axis.x * s; buf[o + 2] = dir.x; buf[o + 3] = g.x
		buf[o + 4] = x_axis.y * s; buf[o + 5] = y_axis.y * s; buf[o + 6] = dir.y; buf[o + 7] = h
		buf[o + 8] = x_axis.z * s; buf[o + 9] = y_axis.z * s; buf[o + 10] = dir.z; buf[o + 11] = g.y
		var c: Color = BOLT if bolt else (FIRE if p.dtype[i] == RuneDef.Element.FIRE else PLAIN)
		buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = 1.0
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), buf)
	_mm.visible_instance_count = n
