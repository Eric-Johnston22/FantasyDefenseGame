class_name FortressPresenter
extends Node3D
## Draws the siege Fortress (docs/siege-design.md): one stone wall per ring across the road, each
## with a gatehouse in the middle (the keep's gatehouse is the hero's post), corner towers, the
## tower slots on the wall walk (left, gatehouse, right) and the towers built on them. The standing
## wall darkens toward red as it loses HP and shakes when hit; a fallen wall slumps into rubble and
## its towers go with it. While a tower card is being placed the free slots glow and show numbers.

const WALL_H := [2.0, 2.4, 2.8]
## Gatehouse: the gate opening's half width, and how far the gatehouse rises above the wall.
const GATE_HALF: float = 1.6
const GATE_RISE: float = 1.6
## Walls run this far past the road edge on each side.
const WALL_OVERHANG: float = 4.4
const STONE := Color(0.58, 0.56, 0.52)
const HURT := Color(0.55, 0.22, 0.18)
const RUBBLE := Color(0.32, 0.3, 0.28)
const DOOR := Color(0.35, 0.24, 0.14)
const SPOT := Color(0.42, 0.38, 0.3)
const SPOT_GLOW := Color(1.0, 0.85, 0.35)
const SHAKE_TIME: float = 0.12

var placing: bool = false

var _sim: GameSim
var _rings: Array[Node3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _spots: Array[Node3D] = []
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
	_spots.clear()
	_spot_mats.clear()
	_spot_labels.clear()
	_towers.clear()
	if sim.fortress == null:
		return
	var f := sim.fortress
	var half: float = sim.config.lane_half_width + WALL_OVERHANG
	var d: float = Fortress.WALL_DEPTH
	var door := _flat(DOOR)
	for k in f.ring_z.size():
		var ring := Node3D.new()
		ring.position.z = f.ring_z[k]
		add_child(ring)
		var mat := _flat(STONE)
		var h: float = wall_height(k)
		var keep: bool = k == f.ring_z.size() - 1
		# Two wall runs either side of the gate.
		var run_w: float = half - GATE_HALF
		for side: float in [-1.0, 1.0]:
			_box(ring, Vector3(run_w, h, d), Vector3(side * (GATE_HALF + run_w * 0.5), h * 0.5, d * 0.5), mat)
		# Gatehouse: two gate towers, the arch over the gate, the gate itself.
		var gh: float = h + GATE_RISE
		for side: float in [-1.0, 1.0]:
			_box(ring, Vector3(1.4, gh, d + 0.8), Vector3(side * (GATE_HALF + 0.7), gh * 0.5, d * 0.5), mat)
		_box(ring, Vector3(GATE_HALF * 2.0, GATE_RISE + 0.6, d + 0.8), Vector3(0.0, h + (GATE_RISE - 0.6) * 0.5 + 0.3, d * 0.5), mat)
		_box(ring, Vector3(GATE_HALF * 2.0, h, 0.3), Vector3(0.0, h * 0.5, 0.2), door)
		# Corner towers; the keep's are tall.
		var th: float = h + (3.5 if keep else 1.4)
		for x: float in [-half, half]:
			_box(ring, Vector3(3.0 if keep else 2.4, th, 3.0 if keep else 2.4), Vector3(x, th * 0.5, d * 0.5), mat)
		_rings.append(ring)
		_ring_mats.append(mat)
	for s in f.spot_pos.size():
		var spot := Node3D.new()
		spot.position = Vector3(f.spot_pos[s].x, slot_height(s), f.spot_pos[s].y)
		add_child(spot)
		var mat := _flat(SPOT)
		var pad := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.9
		cyl.bottom_radius = 0.9
		cyl.height = 0.12
		pad.mesh = cyl
		pad.material_override = mat
		pad.position.y = 0.06
		spot.add_child(pad)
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
		_spots.append(spot)
		_spot_mats.append(mat)
		_spot_labels.append(label)
		_towers.append(null)


static func wall_height(k: int) -> float:
	return WALL_H[mini(k, WALL_H.size() - 1)]


## Height of the floor slot `s` stands on: the gatehouse roof in the middle, else the wall walk.
func slot_height(s: int) -> float:
	var f := _sim.fortress
	var h: float = wall_height(f.spot_ring[s])
	return h + GATE_RISE + 0.3 if absf(f.spot_pos[s].x) < GATE_HALF else h


## Where the hero stands: on the keep's gatehouse roof.
static func keep_wall_height() -> float:
	return WALL_H[WALL_H.size() - 1] + GATE_RISE + 0.3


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
		var alive: bool = f.spot_alive(s)
		var free: bool = f.spot_tower[s] == null
		var glow: bool = placing and free and alive
		_spots[s].visible = alive
		_spot_mats[s].albedo_color = SPOT_GLOW if glow else SPOT
		_spot_labels[s].visible = glow
		if not free and _towers[s] == null:
			_towers[s] = _build_tower(s, f.spot_tower[s])
		if _towers[s] != null:
			_towers[s].visible = alive # a wall's towers fall with it


func _build_tower(s: int, def: TowerDef) -> Node3D:
	var root := Node3D.new()
	var p: Vector2 = _sim.fortress.spot_pos[s]
	root.position = Vector3(p.x, slot_height(s), p.y)
	add_child(root)
	var mat := _flat(def.tint)
	if def.id == &"ballista":
		_box(root, Vector3(1.6, 0.8, 1.6), Vector3(0.0, 0.4, 0.0), mat)
		_box(root, Vector3(0.3, 0.3, 2.6), Vector3(0.0, 1.0, -0.5), mat) # the bow arm points up the road
		_box(root, Vector3(2.2, 0.2, 0.3), Vector3(0.0, 1.0, -1.4), mat)
	else:
		var tower := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.75
		cyl.bottom_radius = 0.9
		cyl.height = def.height * 0.6
		tower.mesh = cyl
		tower.material_override = mat
		tower.position.y = def.height * 0.3
		root.add_child(tower)
		_box(root, Vector3(2.0, 0.45, 2.0), Vector3(0.0, def.height * 0.6 + 0.22, 0.0), mat) # battlements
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
