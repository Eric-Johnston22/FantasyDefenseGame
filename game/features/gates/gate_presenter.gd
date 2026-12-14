class_name GatePresenter
extends Node3D
## Draws every gate row of the run: a frame, the rune-portal membrane (shaders/rune_gate_portal)
## and a big two-line label: the number on top, the unit below ("+10" / "Militia").
## Defense layout (D11): the two gates of a row sit in the left and right lanes (the middle lane is
## the horde's) and the row slides toward the army as the run timeline advances.
## Readability (fantasy-theming-readability.md §3): number large and high-contrast; the gate's kind
## is told by colour AND shape (colour-blind safe): gain = blue + up chevron, loss = red + jagged
## membrane + down chevron, promotion = gold + up arrow, rune = element colour + diamond glyph.
## Cursed gates also show a "SHOOT IT" line with their damage.
## Reads sim state only.

const PORTAL_SHADER := preload("res://shaders/rune_gate_portal.gdshader")
const SHOW_AHEAD_M: float = 110.0
const SHOW_BEHIND_M: float = 12.0
const GATE_HEIGHT: float = 3.6
const FLASH_TIME: float = 0.6

## A gate's readable class (G11 colour code).
enum Kind { GAIN, LOSS, PROMOTE, RUNE }

const TINT_GAIN := Color(0.3, 0.7, 1.0)
const TINT_LOSS := Color(0.95, 0.1, 0.3) # crimson: keeps clear of Fire orange and promotion gold
const TINT_PROMOTE := Color(1.0, 0.8, 0.2)
const TINT_RUNE_DEFAULT := Color(1.0, 0.45, 0.1) # when the rune has no tint of its own
const ICON_Y: float = GATE_HEIGHT + 1.0
const ICON_SCALE: float = 1.4
const ICON_BAR := Vector3(0.22, 0.8, 0.12)
const BIG_FONT: int = 160
## Longer number-line words ("KNIGHTS") shrink so they stay inside the gate.
const BIG_FONT_MAX_CHARS: int = 5

var _sim: GameSim
var _material: ShaderMaterial
var _rows: Array[Node3D] = []
## Per gate (row * 2 + side).
var _portals: Array[MeshInstance3D] = []
var _big: Array[Label3D] = []
var _small: Array[Label3D] = []
var _icons: Array[Node3D] = []
var _shown_flipped := PackedByteArray()
var _shown_points := PackedInt32Array()
var _pop_t := PackedFloat32Array()
const POP_TIME: float = 0.15
var _flash_t := PackedFloat32Array()
var _pass_flashed := PackedByteArray() # per row


func setup(sim: GameSim) -> void:
	for c in get_children():
		c.queue_free()
	_rows.clear()
	_portals.clear()
	_big.clear()
	_small.clear()
	_icons.clear()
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
	var lane_w: float = half * 2.0 / 3.0
	var gate_w: float = lane_w - 0.6
	_material.set_shader_parameter("quad_aspect", Vector2(1.0, GATE_HEIGHT / gate_w))
	_shown_flipped.resize(gt.rows.size() * 2)
	_shown_flipped.fill(0)
	_shown_points.resize(gt.rows.size() * 2)
	_shown_points.fill(0)
	_pop_t.resize(gt.rows.size() * 2)
	_pop_t.fill(0.0)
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
			var cx: float = (-1.0 if side == GateTrack.LEFT else 1.0) * (half - lane_w * 0.5) # side-lane centre
			var portal := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(gate_w, GATE_HEIGHT)
			portal.mesh = quad
			portal.material_override = _material
			portal.position = Vector3(cx, GATE_HEIGHT * 0.5, 0.0)
			portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			row.add_child(portal)
			_portals.append(portal)
			var big := _label(BIG_FONT, cx, GATE_HEIGHT * 0.62)
			var small := _label(64, cx, GATE_HEIGHT * 0.27)
			row.add_child(big)
			row.add_child(small)
			_big.append(big)
			_small.append(small)
			var icon := Node3D.new()
			icon.position = Vector3(cx, ICON_Y, 0.1)
			icon.scale = Vector3.ONE * ICON_SCALE
			row.add_child(icon)
			_icons.append(icon)
			_refresh_gate(r, side)


func _add_frame(row: Node3D, half: float, mat: StandardMaterial3D) -> void:
	var inner: float = half / 3.0 # edges of the middle (horde) lane
	for x: float in [-half, -inner, inner, half]:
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


static func big_font_size(text: String) -> int:
	if text.length() <= BIG_FONT_MAX_CHARS:
		return BIG_FONT
	return int(float(BIG_FONT * BIG_FONT_MAX_CHARS) / text.length())


static func kind_for(g: GateDef) -> Kind:
	if g == null:
		return Kind.GAIN
	match g.op:
		GateDef.Op.SUBTRACT:
			return Kind.LOSS
		GateDef.Op.MULTIPLY:
			return Kind.LOSS if g.amount < 1.0 else Kind.GAIN
		GateDef.Op.PROMOTE:
			return Kind.PROMOTE
		GateDef.Op.RUNE:
			return Kind.RUNE
	return Kind.GAIN


static func tint_for(g: GateDef) -> Color:
	if g == null:
		return Color.GRAY
	match kind_for(g):
		Kind.LOSS:
			return TINT_LOSS
		Kind.PROMOTE:
			return TINT_PROMOTE
		Kind.RUNE:
			return g.rune.tint if g.rune != null else TINT_RUNE_DEFAULT
	return TINT_GAIN


## Bars of the shape icon for a kind: [centre (x, y), z rotation degrees] in metres. Up chevron,
## down chevron, up arrow (chevron + shaft) or a diamond glyph (one square turned 45 degrees).
static func icon_bars(kind: Kind) -> Array[Vector3]:
	match kind:
		Kind.LOSS:
			return [Vector3(-0.25, 0.0, 40.0), Vector3(0.25, 0.0, -40.0)] as Array[Vector3]
		Kind.PROMOTE:
			return [Vector3(-0.25, 0.25, -40.0), Vector3(0.25, 0.25, 40.0), Vector3(0.0, -0.2, 0.0)] as Array[Vector3]
		Kind.RUNE:
			return [Vector3(0.0, 0.0, 45.0)] as Array[Vector3]
	return [Vector3(-0.25, 0.0, -40.0), Vector3(0.25, 0.0, 40.0)] as Array[Vector3]


func _build_icon(icon: Node3D, kind: Kind, tint: Color) -> void:
	if icon.get_meta(&"kind", -1) == kind and icon.get_meta(&"tint", Color.BLACK) == tint:
		return # same icon (the number grew, the gate kind didn't change)
	icon.set_meta(&"kind", kind)
	icon.set_meta(&"tint", tint)
	for c in icon.get_children():
		c.queue_free()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint.lerp(Color.WHITE, 0.15)
	for b in GatePresenter.icon_bars(kind):
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.7, 0.7, ICON_BAR.z) if kind == Kind.RUNE else ICON_BAR
		bar.mesh = box
		bar.material_override = mat
		bar.position = Vector3(b.x, b.y, 0.0)
		bar.rotation_degrees = Vector3(0.0, 0.0, b.z)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		icon.add_child(bar)


func _refresh_gate(r: int, side: int) -> void:
	var gi: int = r * 2 + side
	var g := _sim.gates.gate(r, side)
	var parts := GatePresenter.label_parts(g)
	_big[gi].text = parts[0]
	_big[gi].font_size = GatePresenter.big_font_size(parts[0])
	_small[gi].text = parts[1]
	var cursed: bool = _sim.gates.is_cursed_active(r, side)
	var kind := GatePresenter.kind_for(g)
	var bad: bool = cursed or kind == Kind.LOSS
	var tint := GatePresenter.tint_for(g)
	_portals[gi].set_instance_shader_parameter("gate_tint", tint)
	_portals[gi].set_instance_shader_parameter("corruption", 1.0 if bad else 0.0) # jagged = bad
	_big[gi].modulate = Color(1.0, 0.55, 0.5) if bad else Color.WHITE
	_build_icon(_icons[gi], kind, tint)
	_shown_flipped[gi] = _sim.gates.flipped[gi]
	_shown_points[gi] = _sim.gates.points[gi]


## Call once per rendered frame with the interpolated run timeline (GameSim.distance_at(alpha)).
func update_view(dist: float, delta: float) -> void:
	if _sim == null:
		return
	var gt := _sim.gates
	for r in gt.rows.size():
		var ahead: float = gt.row_dist[r] - dist
		var vis: bool = ahead < SHOW_AHEAD_M and ahead > -SHOW_BEHIND_M
		_rows[r].visible = vis
		if not vis:
			continue
		_rows[r].position.z = _sim.anchor_z - ahead # sliding toward the army's line
		for side in 2:
			var gi: int = r * 2 + side
			if gt.flipped[gi] != _shown_flipped[gi]:
				_refresh_gate(r, side)
				_flash_t[gi] = FLASH_TIME
			if gt.points[gi] != _shown_points[gi]:
				_refresh_gate(r, side)
				_pop_t[gi] = POP_TIME
			if gt.is_cursed_active(r, side):
				_small[gi].text = "SHOOT IT"
			if _pop_t[gi] > 0.0: # the number punches up as bolts grow it
				_pop_t[gi] = maxf(0.0, _pop_t[gi] - delta)
				_big[gi].scale = Vector3.ONE * (1.0 + 0.35 * _pop_t[gi] / POP_TIME)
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
			_icons[gi].visible = not faded
