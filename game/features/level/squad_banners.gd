class_name SquadBanners
extends Node3D
## Siege squads (autochess deploy, docs/siege-design.md): a banner over each lane group of soldiers
## ("Militia 24") while the player can move them, and three lane strips that glow when a lane is
## being picked (placing a soldier card, or moving the selected squad).
## A group = every soldier of one unit type in one lane; its key is lane * 64 + type.

const LANE_GLOW := Color(1.0, 0.85, 0.35, 0.22)
const LANE_PICK := Color(0.45, 1.0, 0.5, 0.3)

var _sim: GameSim
var _labels := {}   # key -> Label3D
var _lanes: Array[MeshInstance3D] = []
var _lane_mats: Array[StandardMaterial3D] = []
## Group centroids from the last update, for picking: key -> Vector2.
var centres := {}


func setup(sim: GameSim) -> void:
	_sim = sim
	for c in get_children():
		c.queue_free()
	_labels.clear()
	_lanes.clear()
	_lane_mats.clear()
	centres.clear()
	if sim.fortress == null:
		return
	var w: float = sim.warband.lane_w
	for l in 3:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(w - 0.3, 0.02, 60.0)
		mi.mesh = box
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = LANE_GLOW
		mi.material_override = mat
		mi.position = Vector3((l - 1) * w, 0.03, sim.fortress.ring_z[0] - 26.0)
		mi.visible = false
		add_child(mi)
		_lanes.append(mi)
		_lane_mats.append(mat)


## `show_banners`: the deploy window. `pick_lanes`: lanes glow for a lane pick. `selected`: the
## group key being moved (-1 none).
func update_view(show_banners: bool, pick_lanes: bool, selected: int) -> void:
	if _sim == null or _sim.fortress == null:
		return
	for l in _lanes.size():
		_lanes[l].visible = pick_lanes
		_lane_mats[l].albedo_color = LANE_PICK if pick_lanes and selected >= 0 and selected / 64 != l else LANE_GLOW
	centres.clear()
	var w := _sim.warband
	var sums := {}
	var counts := {}
	if show_banners:
		for i in w.count:
			if w.ustate[i] != Warband.UState.ALIVE or w.types[w.type_idx[i]].is_hero:
				continue
			var key: int = w.lane[i] * 64 + w.type_idx[i]
			sums[key] = sums.get(key, Vector2.ZERO) + w.pos[i]
			counts[key] = counts.get(key, 0) + 1
	for key: int in counts:
		centres[key] = sums[key] / float(counts[key])
		var label: Label3D = _labels.get(key)
		if label == null:
			label = Label3D.new()
			label.font_size = 64
			label.pixel_size = 0.02
			label.outline_size = 16
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			add_child(label)
			_labels[key] = label
		var c: Vector2 = centres[key]
		label.position = Vector3(c.x, 2.4, c.y)
		label.text = "%s %d" % [w.types[key % 64].display_name, counts[key]]
		label.modulate = Color(1.0, 0.9, 0.4) if key == selected else Color.WHITE
		label.visible = true
	for key: int in _labels:
		if not counts.has(key):
			(_labels[key] as Label3D).visible = false


## The group whose centre is nearest `p` (within `reach` metres), or -1.
func group_near(p: Vector2, reach: float = 3.5) -> int:
	var best: int = -1
	var best_d2: float = reach * reach
	for key: int in centres:
		var d2: float = (centres[key] as Vector2).distance_squared_to(p)
		if d2 < best_d2:
			best_d2 = d2
			best = key
	return best
