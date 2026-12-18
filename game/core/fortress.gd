class_name Fortress
extends RefCounted
## The keep in a siege run (docs/siege-design.md): rings of wall the army defends one at a time,
## and the tower slots on them (left, gatehouse, right; the keep's gatehouse is the hero's post).
## A wall's towers fall with it. Ring 0 (the outer wall) runs across the road at z = 0;
## each later ring is `ring_gap` metres further back (+Z). The army holds its line just in front
## of the standing ring; when a ring's HP runs out the army falls back to the next one, and when
## the last ring (the keep) falls the siege is lost. Pure data: CombatSystem fires the towers and
## lands enemy hits on the wall, GameSim builds and reads the result.

## Thickness of a wall (z), metres; its front face is at ring_z.
const WALL_DEPTH: float = 1.4

var config: RunConfig
var ring_z := PackedFloat32Array()
var hp := PackedFloat32Array()
var max_hp := PackedFloat32Array()
## Index of the standing ring; == ring_z.size() once the keep has fallen.
var ring: int = 0
## Tower slots: position (on the wall walk), the ring it stands on, the tower on it (null = free),
## and when it may shoot next. A slot on a fallen ring is rubble: its tower is gone.
var spot_pos := PackedVector2Array()
var spot_ring := PackedInt32Array()
var spot_tower: Array[TowerDef] = []
var spot_next_tick := PackedInt32Array()
## Soldiers garrisoned on each ring (Sound the Retreat): all of them, and the archers among them
## (they shoot from the wall walk, as `garrison_archer`). Lost with the ring.
var garrison := PackedInt32Array()
var garrison_archers := PackedInt32Array()
var garrison_archer: UnitDef = null
var garrison_shot_acc: float = 0.0
var garrison_shots: int = 0
var garrison_aim: int = 0 # where along the wall the next arrow leaves from
## Totals for metrics and tests.
var wall_damage_taken: float = 0.0
var tower_shots: int = 0


func _init(cfg: RunConfig) -> void:
	config = cfg
	for k in cfg.ring_hp.size():
		ring_z.append(k * cfg.ring_gap)
		hp.append(float(cfg.ring_hp[k]))
		max_hp.append(float(cfg.ring_hp[k]))
	var last: int = ring_z.size() - 1
	for k in ring_z.size():
		for side in [-1, 0, 1]:
			if k == last and side == 0:
				continue # the keep's gatehouse is where the hero stands
			spot_pos.append(Vector2(side * cfg.wall_slot_x, ring_z[k] + WALL_DEPTH * 0.5))
			spot_ring.append(k)
	garrison.resize(ring_z.size())
	garrison.fill(0)
	garrison_archers.resize(ring_z.size())
	garrison_archers.fill(0)
	spot_tower.resize(spot_pos.size())
	spot_next_tick.resize(spot_pos.size())
	spot_next_tick.fill(0)


func fallen() -> bool:
	return ring >= ring_z.size()


## Z of the wall the enemies are going for (the keep's, once everything has fallen).
func standing_z() -> float:
	return ring_z[mini(ring, ring_z.size() - 1)]


## Where the hero stands: on the keep's gatehouse (the last ring), the last line of defence.
func hero_post_z() -> float:
	return ring_z[ring_z.size() - 1] + WALL_DEPTH * 0.5


## Where the anchor stands so the army's back rank is just in front of the standing ring.
func army_line_z(formation_depth: float) -> float:
	return standing_z() - config.army_wall_gap - formation_depth


## Lands `amount` damage on the standing ring. Returns true if that ring fell.
func damage(amount: float) -> bool:
	if fallen() or amount <= 0.0:
		return false
	hp[ring] -= amount
	wall_damage_taken += amount
	if hp[ring] <= 0.0:
		hp[ring] = 0.0
		ring += 1
		return true
	return false


## Masons card: every standing ring gains `percent` % max HP; the current one is fully repaired.
func masons(percent: int) -> void:
	for k in range(ring, ring_z.size()):
		var gain: float = max_hp[k] * percent / 100.0
		max_hp[k] += gain
		hp[k] += gain
	if not fallen():
		hp[ring] = max_hp[ring]


## Garrisons `n` soldiers of type `u` on the standing ring: archers man the wall walk, everyone
## else shores the wall up (+ HP, max and current).
func add_garrison(u: UnitDef, n: int) -> void:
	if fallen() or n <= 0:
		return
	garrison[ring] += n
	if u.role == UnitDef.Role.RANGED:
		garrison_archers[ring] += n
		garrison_archer = u
		return
	var gain: float = n * u.max_hp * config.garrison_hp_per_unit_hp
	max_hp[ring] += gain
	hp[ring] += gain


## Archers garrisoned on the standing ring (0 once it has fallen).
func archers_on_wall() -> int:
	return 0 if fallen() else garrison_archers[ring]


## Glory: every standing ring's max HP x `mult`; current HP gains the same amount.
func toughen(mult: float) -> void:
	for k in range(ring, ring_z.size()):
		var gain: float = max_hp[k] * (mult - 1.0)
		max_hp[k] += gain
		hp[k] += gain


## True while slot `s` stands (its wall has not fallen).
func spot_alive(s: int) -> bool:
	return spot_ring[s] >= ring


func free_spots() -> int:
	var n: int = 0
	for s in spot_tower.size():
		if spot_tower[s] == null and spot_alive(s):
			n += 1
	return n


## The free spot nearest `p`, or -1 if every spot is taken.
func free_spot_near(p: Vector2) -> int:
	var best: int = -1
	var best_d2: float = INF
	for s in spot_pos.size():
		if spot_tower[s] != null or not spot_alive(s):
			continue
		var d2: float = spot_pos[s].distance_squared_to(p)
		if d2 < best_d2:
			best_d2 = d2
			best = s
	return best


## Builds `def` on spot `s` if it is free (else on the free spot nearest it). Returns the spot or -1.
func build(s: int, def: TowerDef) -> int:
	if s < 0 or s >= spot_pos.size() or spot_tower[s] != null or not spot_alive(s):
		s = free_spot_near(spot_pos[s] if s >= 0 and s < spot_pos.size() else Vector2.ZERO)
	if s < 0:
		return -1
	spot_tower[s] = def
	spot_next_tick[s] = 0
	return s


func hash_bytes() -> PackedByteArray:
	var b := PackedInt32Array([ring, tower_shots]).to_byte_array()
	b.append_array(hp.to_byte_array())
	b.append_array(max_hp.to_byte_array())
	b.append_array(spot_next_tick.to_byte_array())
	b.append_array(garrison.to_byte_array())
	b.append_array(garrison_archers.to_byte_array())
	b.append_array(PackedFloat32Array([garrison_shot_acc, garrison_shots, garrison_aim]).to_byte_array())
	var ids := PackedStringArray()
	for t in spot_tower:
		ids.append(String(t.id) if t != null else "")
	b.append_array(",".join(ids).to_utf8_buffer())
	return b
