class_name GatePresenter
extends Node3D
## Draws every gate row of the run: a frame, the rune-portal membrane (shaders/rune_gate_portal)
## and a big two-line label: the number on top, the unit below ("+10" / "Militia").
## Readability (game-design pillars): number large and high-contrast; kind told by colour AND
## shape/text (cursed gates also get the shader's jagged corruption edge and a "SHOOT" line).
## Reads sim state only.

const PORTAL_SHADER := preload("res://shaders/rune_gate_portal.gdshader")
const SHOW_AHEAD_M: float = 110.0
const SHOW_BEHIND_M: float = 12.0
const GATE_HEIGHT: float = 3.6
const FLASH_TIME: float = 0.6

const TINT_ADD := Color(0.3, 0.75, 1.0)
const TINT_MULTIPLY := Color(1.0, 0.8, 0.2)
const TINT_PROMOTE := Color(0.75, 0.45, 1.0)
const TINT_RUNE := Color(1.0, 0.5, 0.12)
const TINT_BAD := Color(1.0, 0.18, 0.15)

var _sim: GameSim
var _material: ShaderMaterial
var _rows: Array[Node3D] = []
## Per gate (row * 2 + side).
var _portals: Array[MeshInstance3D] = []
var _big: Array[Label3D] = []
var _small: Array[Label3D] = []
var _shown_flipped := PackedByteArray()
var _flash_t := PackedFloat32Array()
var _pass_flashed := PackedByteArray() # per row


func setup(sim: GameSim) -> void:
	for c in get_children():
		c.queue_free()
	_rows.clear()
	_portals.clear()
	_big.clear()
	_small.clear()
	_sim = sim
	_material = ShaderMaterial.new()
	_material.shader = PORTAL_SHADER
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.width = 128
	noise.height = 128
	noise.noise = FastNoiseLite.new()
	_material.set_shader_parameter("noise_tex", noise)
	var gt := sim.gates
	var half: float = sim.config.lane_half_width
	var gate_w: float = half - 0.5
	_material.set_shader_parameter("quad_aspect", Vector2(1.0, GATE_HEIGHT / gate_w))
	_shown_flipped.resize(gt.rows.size() * 2)
	_shown_flipped.fill(0)
	_flash_t.resize(gt.rows.size() * 2)
	_flash_t.fill(0.0)
	_pass_flashed.resize(gt.rows.size())
	_pass_flashed.fill(0)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.45, 0.42, 0.4)
	for r in gt.rows.size():
		var row := Node3D.new()
		row.name = "GateRow%d" % r
		row.position = Vector3(0.0, 0.0, -gt.row_dist[r])
		add_child(row)
		_rows.append(row)
		_add_frame(row, half, frame_mat)
		for side in 2:
			var cx: float = (-0.5 if side == GateTrack.LEFT else 0.5) * half
			var portal := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(gate_w, GATE_HEIGHT)
			portal.mesh = quad
			portal.material_override = _material
			portal.position = Vector3(cx, GATE_HEIGHT * 0.5, 0.0)
			portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			row.add_child(portal)
			_portals.append(portal)
			var big := _label(160, cx, GATE_HEIGHT * 0.62)
			var small := _label(64, cx, GATE_HEIGHT * 0.27)
			row.add_child(big)
			row.add_child(small)
			_big.append(big)
			_small.append(small)
			_refresh_gate(r, side)


func _add_frame(row: Node3D, half: float, mat: StandardMaterial3D) -> void:
	for x: float in [-half, 0.0, half]:
		var post := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.5, GATE_HEIGHT + 0.3, 0.5)
		post.mesh = box
		post.material_override = mat
		post.position = Vector3(x, (GATE_HEIGHT + 0.3) * 0.5, 0.0)
		row.add_child(post)


func _label(font_size: int, x: float, y: float) -> Label3D:
	var l := Label3D.new()
	l.font_size = font_size
	l.pixel_size = 0.01
	l.outline_size = font_size / 6
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.modulate = Color.WHITE
	l.position = Vector3(x, y, 0.15) # just in front of the membrane, toward the camera
	l.shaded = false
	l.double_sided = false
	l.width = 560.0
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


## Number line and kind line for a gate, e.g. ["+10", "Militia"], ["x2", "whole army"].
static func label_parts(g: GateDef) -> PackedStringArray:
	if g == null:
		return PackedStringArray(["", ""])
	var who: String = g.unit.display_name if g.unit != null else "whole army"
	var n: String = str(int(g.amount)) if is_equal_approx(g.amount, roundf(g.amount)) else str(g.amount)
	match g.op:
		GateDef.Op.ADD:
			return PackedStringArray(["+" + n, who])
		GateDef.Op.SUBTRACT:
			return PackedStringArray(["-" + n, who])
		GateDef.Op.MULTIPLY:
			return PackedStringArray(["x" + n, who])
		GateDef.Op.PROMOTE:
			var to: String = g.unit.promotes_to.display_name if g.unit != null and g.unit.promotes_to != null else "?"
			var ratio: int = g.unit.promote_ratio if g.unit != null else 3
			return PackedStringArray([to.to_upper(), "%d %s -> 1" % [ratio, who]])
		GateDef.Op.RUNE:
			var element: String = RuneDef.Element.keys()[g.rune.element] if g.rune != null else "RUNE"
			return PackedStringArray([element, g.rune.display_name if g.rune != null else ""])
	return PackedStringArray(["?", ""])


static func tint_for(g: GateDef) -> Color:
	if g == null:
		return Color.GRAY
	match g.op:
		GateDef.Op.SUBTRACT:
			return TINT_BAD
		GateDef.Op.MULTIPLY:
			return TINT_MULTIPLY
		GateDef.Op.PROMOTE:
			return TINT_PROMOTE
		GateDef.Op.RUNE:
			return TINT_RUNE
	return TINT_ADD


func _refresh_gate(r: int, side: int) -> void:
	var gi: int = r * 2 + side
	var g := _sim.gates.gate(r, side)
	var parts := GatePresenter.label_parts(g)
	_big[gi].text = parts[0]
	_small[gi].text = parts[1]
	var cursed: bool = _sim.gates.is_cursed_active(r, side)
	_portals[gi].set_instance_shader_parameter("gate_tint", GatePresenter.tint_for(g))
	_portals[gi].set_instance_shader_parameter("corruption", 1.0 if cursed else 0.0)
	_big[gi].modulate = Color(1.0, 0.55, 0.5) if cursed or (g != null and g.op == GateDef.Op.SUBTRACT) else Color.WHITE
	_shown_flipped[gi] = _sim.gates.flipped[gi]


## Call once per rendered frame.
func update_view(anchor_z: float, delta: float) -> void:
	if _sim == null:
		return
	var gt := _sim.gates
	var dist: float = -anchor_z
	for r in gt.rows.size():
		var ahead: float = gt.row_dist[r] - dist
		var vis: bool = ahead < SHOW_AHEAD_M and ahead > -SHOW_BEHIND_M
		_rows[r].visible = vis
		if not vis:
			continue
		for side in 2:
			var gi: int = r * 2 + side
			if gt.flipped[gi] != _shown_flipped[gi]:
				_refresh_gate(r, side)
				_flash_t[gi] = FLASH_TIME
			if gt.is_cursed_active(r, side):
				var bg: GateDef = gt.base_gate(r, side)
				_small[gi].text = "SHOOT IT  %d / %d" % [int(gt.damage[gi]), bg.flip_damage]
			if gt.chosen[r] == side and _pass_flashed[r] == 0:
				_pass_flashed[r] = 1
				_flash_t[gi] = FLASH_TIME
			if _flash_t[gi] > 0.0:
				_flash_t[gi] = maxf(0.0, _flash_t[gi] - delta)
				_portals[gi].set_instance_shader_parameter("activation", _flash_t[gi] / FLASH_TIME)
			# The side not taken fades once the row is passed.
			var faded: bool = gt.chosen[r] >= 0 and gt.chosen[r] != side
			_big[gi].modulate.a = 0.25 if faded else 1.0
			_small[gi].modulate.a = 0.25 if faded else 1.0
