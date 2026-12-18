class_name FortressPresenter
extends Node3D
## Draws the siege Fortress (docs/siege-design.md): one stone wall per ring across the road, each
## with a gatehouse in the middle (the keep's gatehouse is the hero's post), corner towers, the
## tower slots on the wall walk (left, gatehouse, right) and the towers built on them. The standing
## wall darkens toward red as it loses HP and shakes when hit; a fallen wall slumps into rubble and
## its towers go with it. While a tower card is being placed the free slots glow and show numbers.
## Climbing enemies get a ladder against the wall. `walk_lift` says how high a unit on the
## standing wall's walk is drawn (the gatehouse roof is higher than the walk).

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
const LADDER := Color(0.5, 0.36, 0.2)
const ROPE := Color(0.82, 0.74, 0.52)
const ROCK := Color(0.42, 0.4, 0.38)
## Catapult rocks fly this high at the top of their arc (looks only; the sim knows the landing tick).
const ROCK_ARC_H: float = 6.0
const ROCK_CAP: int = 32
const LADDER_CAP: int = 200

var placing: bool = false

var _sim: GameSim
var _rings: Array[Node3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _spots: Array[Node3D] = []
var _spot_mats: Array[StandardMaterial3D] = []
var _spot_labels: Array[Label3D] = []
var _towers: Array[Node3D] = []
var _shake_t: float = 0.0
var _ladders: MultiMeshInstance3D
var _ropes: MultiMeshInstance3D
var _rocks: MultiMeshInstance3D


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

	_ladders = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var rail := BoxMesh.new()
	rail.size = Vector3(0.7, 1.0, 0.12)
	mm.mesh = rail
	mm.instance_count = LADDER_CAP
	mm.visible_instance_count = 0
	_ladders.multimesh = mm
	_ladders.material_override = _flat(LADDER)
	add_child(_ladders)
	var rope := BoxMesh.new()
	rope.size = Vector3(0.06, 1.0, 0.06)
	_ropes = _pool(rope, LADDER_CAP, ROPE)
	var stone := SphereMesh.new()
	stone.radius = 0.35
	stone.height = 0.7
	stone.radial_segments = 6
	stone.rings = 3
	_rocks = _pool(stone, ROCK_CAP, ROCK)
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


func _pool(mesh: Mesh, cap: int, color: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = cap
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _flat(color)
	add_child(mi)
	return mi


func update_view(delta: float, alpha: float = 0.0) -> void:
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
	_update_ladders(f)
	_update_rocks(alpha)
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


## A ladder leaning on the standing wall under every enemy that is climbing.
func _update_ladders(f: Fortress) -> void:
	var h: Horde = _sim.horde
	var mm: MultiMesh = _ladders.multimesh
	var n: int = 0
	if not f.fallen():
		var wh: float = wall_height(f.ring)
		var lean: Basis = Basis(Vector3.RIGHT, deg_to_rad(-18.0)).scaled(Vector3(1.0, wh * 1.1, 1.0))
		for e in h.count:
			if n >= LADDER_CAP:
				break
			if h.climb_t[e] <= 0.0 or h.ustate[e] != Horde.UState.ALIVE or not h.types[h.type_idx[e]].climbs:
				continue # (crossing a siege tower's bridge needs no ladder; hooks get a rope)
			var foot := Vector3(h.pos[e].x, wh * 0.5, f.standing_z() - wh * 0.17)
			mm.set_instance_transform(n, Transform3D(lean, foot))
			n += 1
	mm.visible_instance_count = n
	_update_ropes(f)


## A grappling hook's rope: from the kobold (rising as it climbs) to the top of the wall in front.
func _update_ropes(f: Fortress) -> void:
	var h: Horde = _sim.horde
	var mm: MultiMesh = _ropes.multimesh
	var n: int = 0
	if not f.fallen():
		var wh: float = wall_height(f.ring)
		for e in h.count:
			if n >= LADDER_CAP:
				break
			if h.climb_t[e] <= 0.0 or h.ustate[e] != Horde.UState.ALIVE or not h.types[h.type_idx[e]].hooks:
				continue
			var up: float = wh * minf(1.0, h.climb_t[e] / _sim.config.hook_climb_s)
			var a := Vector3(h.pos[e].x, up + 0.4, h.pos[e].y)
			var b := Vector3(h.pos[e].x, wh, f.standing_z())
			var y: Vector3 = b - a
			var x: Vector3 = Vector3.RIGHT
			var z: Vector3 = x.cross(y.normalized()).normalized()
			mm.set_instance_transform(n, Transform3D(Basis(x, y, z), (a + b) * 0.5))
			n += 1
	mm.visible_instance_count = n


## Catapult rocks in flight: a high arc from the catapult to where it lands on the wall walk.
func _update_rocks(alpha: float) -> void:
	var c: CombatSystem = _sim.combat
	var mm: MultiMesh = _rocks.multimesh
	var now: float = _sim.tick + alpha
	var n: int = mini(c.rock_land.size(), ROCK_CAP)
	for k in n:
		var t: float = clampf((now - c.rock_fire[k]) / maxf(1.0, c.rock_land[k] - c.rock_fire[k]), 0.0, 1.0)
		var p: Vector2 = c.rock_from[k].lerp(c.rock_to[k], t)
		var y: float = 1.2 + 4.0 * ROCK_ARC_H * t * (1.0 - t) + t * (wall_height(_sim.fortress.ring) - 1.2)
		mm.set_instance_transform(k, Transform3D(Basis(), Vector3(p.x, y, p.y)))
	mm.visible_instance_count = n


## Height a figure at (x, z) stands at: the standing wall's walk (or the gatehouse roof over the
## gate), 0 elsewhere.
func walk_lift(x: float, z: float) -> float:
	var f := _sim.fortress
	if f == null or f.fallen():
		return 0.0
	var z0: float = f.standing_z()
	if z < z0 or z > z0 + Fortress.WALL_DEPTH:
		return 0.0
	var h: float = wall_height(f.ring)
	return h + GATE_RISE + 0.3 if absf(x) < GATE_HALF + 1.4 else h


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
