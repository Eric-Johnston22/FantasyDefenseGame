class_name FortressPresenter
extends Node3D
## Draws the siege Fortress (docs/siege-design.md): one stone wall per ring across the road (the
## last ring is the keep, taller, with a central tower), the build spots just off the road, and the
## towers on them. The standing ring darkens toward red as it loses HP and shakes when hit; fallen
## rings slump into rubble. While the player is placing a build card the free spots glow and show
## their numbers.

const WALL_H := [2.0, 2.4, 2.8]
const STONE := Color(0.58, 0.56, 0.52)
const HURT := Color(0.55, 0.22, 0.18)
const RUBBLE := Color(0.32, 0.3, 0.28)
const SPOT := Color(0.42, 0.38, 0.3)
const SPOT_GLOW := Color(1.0, 0.85, 0.35)
const SHAKE_TIME: float = 0.12

var placing: bool = false

var _sim: GameSim
var _rings: Array[Node3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _spot_mats: Array[StandardMaterial3D] = []
var _spot_labels: Array[Label3D] = []
var _towers: Array[Node3D] = []
var _shake_t: float = 0.0


func setup(sim: GameSim) -> void:
	_sim = sim
	for c in get_children():
		c.queue_free()
	_rings.clear()
	_ring_mats.clear()
	_spot_mats.clear()
	_spot_labels.clear()
	_towers.clear()
	if sim.fortress == null:
		return
	var f := sim.fortress
	var half: float = sim.config.lane_half_width + sim.config.spot_outside_road + 2.0
	for k in f.ring_z.size():
		var ring := Node3D.new()
		ring.position.z = f.ring_z[k]
		add_child(ring)
		var mat := _flat(STONE)
		var h: float = WALL_H[mini(k, WALL_H.size() - 1)]
		_box(ring, Vector3(half * 2.0, h, 1.4), Vector3(0.0, h * 0.5, 0.7), mat)
		var keep: bool = k == f.ring_z.size() - 1
		# Corner towers; the keep's are tall (the camera looks over its low wall walk at the hero).
		var th: float = h + (3.5 if keep else 1.4)
		for x: float in [-half, half]:
			_box(ring, Vector3(3.0 if keep else 2.4, th, 3.0 if keep else 2.4), Vector3(x, th * 0.5, 0.9), mat)
		if not keep:
			_box(ring, Vector3(4.0, h + 0.8, 2.0), Vector3(0.0, (h + 0.8) * 0.5, 1.0), mat) # gatehouse
		_rings.append(ring)
		_ring_mats.append(mat)
	for s in f.spot_pos.size():
		var spot := Node3D.new()
		spot.position = Vector3(f.spot_pos[s].x, 0.0, f.spot_pos[s].y)
		add_child(spot)
		var mat := _flat(SPOT)
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.3
		cyl.bottom_radius = 1.3
		cyl.height = 0.12
		disc.mesh = cyl
		disc.material_override = mat
		disc.position.y = 0.06
		spot.add_child(disc)
		var label := Label3D.new()
		label.text = str(s + 1)
		label.font_size = 64
		label.pixel_size = 0.025
		label.outline_size = 16
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.position.y = 1.6
		label.visible = false
		spot.add_child(label)
		_spot_mats.append(mat)
		_spot_labels.append(label)
		_towers.append(null)


## Height of the keep's wall walk (the hero stands on it).
static func keep_wall_height() -> float:
	return WALL_H[WALL_H.size() - 1]


func update_view(delta: float) -> void:
	if _sim == null or _sim.fortress == null:
		return
	var f := _sim.fortress
	for k in _rings.size():
		var fallen: bool = k < f.ring
		_rings[k].scale.y = 0.25 if fallen else 1.0
		var frac: float = f.hp[k] / maxf(1.0, f.max_hp[k])
		_ring_mats[k].albedo_color = RUBBLE if fallen else HURT.lerp(STONE, frac)
	if _sim.combat.wall_hits_this_tick > 0.0:
		_shake_t = SHAKE_TIME
	for k in _rings.size():
		_rings[k].position.x = 0.0
	if _shake_t > 0.0 and not f.fallen():
		_shake_t = maxf(0.0, _shake_t - delta)
		_rings[f.ring].position.x = sin(_shake_t * 160.0) * 0.08
	for s in f.spot_pos.size():
		var free: bool = f.spot_tower[s] == null
		var glow: bool = placing and free
		_spot_mats[s].albedo_color = SPOT_GLOW if glow else SPOT
		_spot_labels[s].visible = glow
		if not free and _towers[s] == null:
			_towers[s] = _build_tower(s, f.spot_tower[s])


func _build_tower(s: int, def: TowerDef) -> Node3D:
	var root := Node3D.new()
	var p: Vector2 = _sim.fortress.spot_pos[s]
	root.position = Vector3(p.x, 0.0, p.y)
	add_child(root)
	var mat := _flat(def.tint)
	if def.id == &"ballista":
		_box(root, Vector3(1.8, 1.0, 1.8), Vector3(0.0, 0.5, 0.0), mat)
		_box(root, Vector3(0.3, 0.3, 3.0), Vector3(0.0, 1.2, -0.6), mat) # the bow arm points up the road
		_box(root, Vector3(2.4, 0.2, 0.3), Vector3(0.0, 1.2, -1.6), mat)
	else:
		var tower := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.9
		cyl.bottom_radius = 1.1
		cyl.height = def.height
		tower.mesh = cyl
		tower.material_override = mat
		tower.position.y = def.height * 0.5
		root.add_child(tower)
		_box(root, Vector3(2.4, 0.5, 2.4), Vector3(0.0, def.height + 0.25, 0.0), mat) # battlements
	return root


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m
