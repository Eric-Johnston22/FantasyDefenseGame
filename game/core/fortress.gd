class_name Fortress
extends RefCounted
## The keep in a siege run (docs/siege-design.md): rings of wall the army defends one at a time,
## and the build spots where towers stand. Ring 0 (the outer wall) runs across the road at z = 0;
## each later ring is `ring_gap` metres further back (+Z). The army holds its line just in front
## of the standing ring; when a ring's HP runs out the army falls back to the next one, and when
## the last ring (the keep) falls the siege is lost. Pure data: CombatSystem fires the towers and
## lands enemy hits on the wall, GameSim builds and reads the result.

var config: RunConfig
var ring_z := PackedFloat32Array()
var hp := PackedFloat32Array()
var max_hp := PackedFloat32Array()
## Index of the standing ring; == ring_z.size() once the keep has fallen.
var ring: int = 0
## Build spots: position, the tower on it (null = free), and when it may shoot next.
var spot_pos := PackedVector2Array()
var spot_tower: Array[TowerDef] = []
var spot_next_tick := PackedInt32Array()
## Totals for metrics and tests.
var wall_damage_taken: float = 0.0
var tower_shots: int = 0


func _init(cfg: RunConfig) -> void:
	config = cfg
	for k in cfg.ring_hp.size():
		ring_z.append(k * cfg.ring_gap)
		hp.append(float(cfg.ring_hp[k]))
		max_hp.append(float(cfg.ring_hp[k]))
	var x: float = cfg.lane_half_width + cfg.spot_outside_road
	for ahead in cfg.spot_ahead:
		spot_pos.append(Vector2(-x, -ahead))
		spot_pos.append(Vector2(x, -ahead))
	spot_tower.resize(spot_pos.size())
	spot_next_tick.resize(spot_pos.size())
	spot_next_tick.fill(0)


func fallen() -> bool:
	return ring >= ring_z.size()


## Z of the wall the enemies are going for (the keep's, once everything has fallen).
func standing_z() -> float:
	return ring_z[mini(ring, ring_z.size() - 1)]


## Where the hero stands: on the keep's wall (the last ring), the last line of defence.
func hero_post_z() -> float:
	return ring_z[ring_z.size() - 1] + 0.7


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


func free_spots() -> int:
	var n: int = 0
	for s in spot_tower.size():
		if spot_tower[s] == null:
			n += 1
	return n


## The free spot nearest `p`, or -1 if every spot is taken.
func free_spot_near(p: Vector2) -> int:
	var best: int = -1
	var best_d2: float = INF
	for s in spot_pos.size():
		if spot_tower[s] != null:
			continue
		var d2: float = spot_pos[s].distance_squared_to(p)
		if d2 < best_d2:
			best_d2 = d2
			best = s
	return best


## Builds `def` on spot `s` if it is free (else on the free spot nearest it). Returns the spot or -1.
func build(s: int, def: TowerDef) -> int:
	if s < 0 or s >= spot_pos.size() or spot_tower[s] != null:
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
	var ids := PackedStringArray()
	for t in spot_tower:
		ids.append(String(t.id) if t != null else "")
	b.append_array(",".join(ids).to_utf8_buffer())
	return b
