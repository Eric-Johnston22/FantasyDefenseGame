class_name WallDefense
extends RefCounted
## Siege wall defence (docs/siege-design.md, G13i): who stands where on the standing wall.
## Every wall has three sections across the road (0 left, 1 gate, 2 right), each held by a company:
## melee soldiers on the wall walk and archers. While nobody scales a section its archers shoot
## from the walk (direct fire); once ladders go up they drop into the courtyard and shoot over the
## wall (indirect: longer reach, misses, and a dead zone at the wall's foot) while the melee hold the
## walk. The courtyard reserve guards the gate from inside and, when enemies get over the wall,
## splits across the breaches by how many come through each. Pure data: it only sets the posts
## (Warband.post_pos); the soldiers walk there and CombatSystem does the fighting.

const SECTIONS: int = 3
const GATE: int = 3 # reserve assignment slot: guarding the gate

var config: RunConfig
## Per section: 1 while it is being scaled (climbers on its ladders or enemies on its walk).
var scaled := PackedByteArray([0, 0, 0])
var _scaled_t := PackedFloat32Array([0.0, 0.0, 0.0])
## Per section, then the gate: reserve soldiers sent there at the last reassignment.
var assigned := PackedInt32Array([0, 0, 0, 0])
## Per section: enemies on the walk beyond what its melee can hold, at the last reassignment.
var _walk_gap := PackedInt32Array([0, 0, 0])
var _next_assign_tick: int = 0
## Stats: reassignments that sent the reserve to at least one breach.
var breach_calls: int = 0


func _init(cfg: RunConfig) -> void:
	config = cfg


## Section (0-2) of a point across the road.
func section_of(x: float) -> int:
	var l: float = config.lane_half_width
	return clampi(floori((x + l) / (l * 2.0 / 3.0)), 0, SECTIONS - 1)


## A section's x range (left, right edge).
func section_span(s: int) -> Vector2:
	var l: float = config.lane_half_width
	var w: float = l * 2.0 / 3.0
	return Vector2(-l + s * w, -l + (s + 1) * w)


## Puts the starting companies and the reserve on the standing wall.
func populate(w: Warband, f: Fortress, melee_t: int, archer_t: int) -> void:
	var z1: float = f.standing_z() + Fortress.WALL_DEPTH
	for s in SECTIONS:
		var span: Vector2 = section_span(s)
		for k in config.company_melee:
			w.spawn_posted(melee_t, Vector2(_spread(span, k, config.company_melee), z1 - 1.0), Warband.Post.WALL, s)
		for k in config.company_archers:
			w.spawn_posted(archer_t, Vector2(_spread(span, k, config.company_archers), z1 - 0.4), Warband.Post.ARCHER, s)
	for k in config.courtyard_reserve:
		w.spawn_posted(melee_t, Vector2(0.0, z1 + 2.0), Warband.Post.RESERVE)
	update(0, f, w, null)


## Vanguard soldiers (field post) who got behind the standing wall join the defence: archers go
## to the company with the fewest archers, everyone else to the reserve. Returns how many joined.
func enlist(w: Warband, f: Fortress) -> int:
	var z1: float = f.standing_z() + Fortress.WALL_DEPTH
	var archers := PackedInt32Array([0, 0, 0])
	for i in w.count:
		if w.ustate[i] == Warband.UState.ALIVE and w.post[i] == Warband.Post.ARCHER:
			archers[w.post_sec[i]] += 1
	var n: int = 0
	for i in w.count:
		var u: UnitDef = w.types[w.type_idx[i]]
		if w.ustate[i] != Warband.UState.ALIVE or w.post[i] != Warband.Post.FIELD or u.is_hero or w.pos[i].y <= z1:
			continue
		if u.role == UnitDef.Role.RANGED:
			var s: int = 0
			for k in SECTIONS:
				if archers[k] < archers[s]:
					s = k
			w.post[i] = Warband.Post.ARCHER
			w.post_sec[i] = s
			archers[s] += 1
		else:
			w.post[i] = Warband.Post.RESERVE
		w.engage[i] = 0
		n += 1
	return n


## Reads the wall (who climbs, who is on the walk, who got over) and sets every defender's post.
## `h` may be null (at setup: nobody is attacking yet).
func update(tick: int, f: Fortress, w: Warband, h: Horde) -> void:
	if f.fallen():
		return
	var z0: float = f.standing_z()
	var z1: float = z0 + Fortress.WALL_DEPTH
	var court_end: float = z1 + config.ring_gap
	var hot := PackedByteArray([0, 0, 0])
	var on_walk := PackedInt32Array([0, 0, 0])
	var inside := PackedInt32Array([0, 0, 0])
	if h != null:
		for e in h.count:
			if h.ustate[e] != Horde.UState.ALIVE:
				continue
			var p: Vector2 = h.pos[e]
			var s: int = section_of(p.x)
			if h.climb_t[e] > 0.0 or h.docked(e):
				hot[s] = 1
			elif p.y >= z0 and p.y <= z1:
				hot[s] = 1
				on_walk[s] += 1
			elif p.y > z1 and p.y < court_end:
				inside[s] += 1
	for s in SECTIONS:
		_scaled_t[s] = config.scaled_hold_s if hot[s] != 0 else maxf(0.0, _scaled_t[s] - GameSim.DT)
		scaled[s] = 1 if _scaled_t[s] > 0.0 else 0
	if tick >= _next_assign_tick:
		_next_assign_tick = tick + maxi(1, roundi(config.reserve_reassign_s * GameSim.TICK_RATE))
		_assign_reserve(w, on_walk, inside)
	_place(w, z0, z1)


## Splits the reserve across the breaches (enemies on a walk its company can't hold, plus enemies
## inside behind that section), proportionally (largest remainder); none: all guard the gate.
func _assign_reserve(w: Warband, on_walk: PackedInt32Array, inside: PackedInt32Array) -> void:
	var held := PackedInt32Array([0, 0, 0])
	var n: int = 0
	for i in w.count:
		if w.ustate[i] != Warband.UState.ALIVE:
			continue
		if w.post[i] == Warband.Post.WALL:
			held[w.post_sec[i]] += 1
		elif w.post[i] == Warband.Post.RESERVE:
			n += 1
	var need := PackedInt32Array([0, 0, 0])
	var total: int = 0
	for s in SECTIONS:
		_walk_gap[s] = maxi(0, on_walk[s] - held[s])
		need[s] = _walk_gap[s] + inside[s]
		total += need[s]
	assigned = PackedInt32Array([0, 0, 0, 0])
	if total == 0 or n == 0:
		assigned[GATE] = n
		return
	breach_calls += 1
	var given: int = 0
	var rest := PackedFloat32Array([0.0, 0.0, 0.0])
	for s in SECTIONS:
		var share: float = float(n) * need[s] / total
		assigned[s] = floori(share)
		rest[s] = share - assigned[s]
		given += assigned[s]
	while given < n: # largest remainder, ties to the lower section (deterministic)
		var best: int = 0
		for s in SECTIONS:
			if rest[s] > rest[best]:
				best = s
		assigned[best] += 1
		rest[best] = -1.0
		given += 1


## Sets post_pos for every defender: melee spread along their section's walk, archers on the walk
## or (scaled) in the courtyard behind it, the reserve at its breach or in a block behind the gate.
func _place(w: Warband, z0: float, z1: float) -> void:
	var d: float = Fortress.WALL_DEPTH
	var melee_n := PackedInt32Array([0, 0, 0])
	var archer_n := PackedInt32Array([0, 0, 0])
	for i in w.count:
		if w.ustate[i] != Warband.UState.ALIVE:
			continue
		if w.post[i] == Warband.Post.WALL:
			melee_n[w.post_sec[i]] += 1
		elif w.post[i] == Warband.Post.ARCHER:
			archer_n[w.post_sec[i]] += 1
	var melee_k := PackedInt32Array([0, 0, 0])
	var archer_k := PackedInt32Array([0, 0, 0])
	var reserve_k := PackedInt32Array([0, 0, 0, 0])
	var r: int = 0 # rank among the reserve, in array order: fills assigned[0], [1], [2], then the gate
	for i in w.count:
		if w.ustate[i] != Warband.UState.ALIVE:
			continue
		match w.post[i]:
			Warband.Post.WALL: # up on the walk only while the section is scaled; else at its foot inside
				var s: int = w.post_sec[i]
				w.post_pos[i] = Vector2(_spread(section_span(s), melee_k[s], melee_n[s]),
					z0 + d * 0.3 if scaled[s] != 0 else z1 + 0.9)
				melee_k[s] += 1
			Warband.Post.ARCHER:
				var s: int = w.post_sec[i]
				var x: float = _spread(section_span(s), archer_k[s], archer_n[s])
				w.post_pos[i] = Vector2(x, z1 + 3.0 if scaled[s] != 0 else z0 + d * 0.75)
				archer_k[s] += 1
			Warband.Post.RESERVE:
				var slot: int = GATE
				var acc: int = 0
				for s in SECTIONS:
					acc += assigned[s]
					if r < acc:
						slot = s
						break
				r += 1
				var k: int = reserve_k[slot]
				reserve_k[slot] += 1
				if slot == GATE: # a block behind the gate, wider as it grows (6 to 16 across)
					var cols: int = clampi(ceili(sqrt(float(assigned[GATE]) * 2.0)), 6, 16)
					w.post_pos[i] = Vector2((float(k % cols) - (cols - 1) * 0.5) * config.formation_spacing,
						z1 + 2.4 + float(k / cols) * config.formation_spacing)
				else:
					var span: Vector2 = section_span(slot)
					var x: float = _spread(span, k, maxi(1, assigned[slot]))
					# Up onto the walk where the company is overrun; else catch them as they come down.
					w.post_pos[i] = Vector2(x, z0 + d * 0.5 if _walk_gap[slot] > 0 else z1 + 1.2)


## The k-th of n points spread evenly across `span` (x).
static func _spread(span: Vector2, k: int, n: int) -> float:
	return span.x + (float(k) + 0.5) * (span.y - span.x) / float(maxi(1, n))


func hash_bytes() -> PackedByteArray:
	var b := PackedByteArray()
	b.append_array(scaled)
	b.append_array(_scaled_t.to_byte_array())
	b.append_array(assigned.to_byte_array())
	b.append_array(_walk_gap.to_byte_array())
	b.append_array(PackedInt32Array([_next_assign_tick, breach_calls]).to_byte_array())
	return b
