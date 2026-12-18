class_name Projectiles
extends RefCounted
## Arrows in flight as struct-of-arrays (spatial-partitioning.md §4). DIRECT only for now: a
## straight line on the ground plane, hit-tested as a swept segment against enemy circles so fast
## arrows can't tunnel through a goblin. Height is visual only (the presenter adds an arc).
## LOBBED shots (fireballs, boulders) arrive with the hero's Meteor and the boss.
## Two kinds: archers' ARROWs (aimed at an enemy) and the hero gun's BOLTs (straight down the
## hero's lane). Only bolts can hit a gate: GameSim lists the growable gates as planes each tick
## and reads `gate_hits` back after the step.

const CAPACITY: int = 1024
const RADIUS: float = 0.05
## Arrows fly this far past their aim point before giving up.
const OVERSHOOT: float = 3.0
const KIND_ARROW: int = 0
const KIND_BOLT: int = 1
## Indirect fire: flies over everything and only strikes at the landing point (or nothing: a miss).
const KIND_LOB: int = 2
## A lobbed arrow strikes the first enemy within this of where it lands (it comes down steep).
const LOB_RADIUS: float = 0.6

## Attack x armor rules (CombatSystem sets it from the run config).
var table := DamageTable.new()
var count: int = 0
var pos := PackedVector2Array()
var prev := PackedVector2Array()
var vel := PackedVector2Array()
var ttl := PackedFloat32Array()       # seconds left
var flight := PackedFloat32Array()    # total flight time at launch (for the presenter's arc)
var damage := PackedFloat32Array()
## Physical damage type (DamageTable.Attack): the table is applied to whoever the shot strikes.
var atk := PackedByteArray()
## Who fired it (SimMetrics.who), for the metrics.
var who := PackedInt32Array()
var dtype := PackedByteArray()        # RuneDef.Element
var status_amt := PackedFloat32Array()
var status_s := PackedFloat32Array()
var target_idx := PackedInt32Array()  # the enemy it was aimed at (overkill bookkeeping only)
var target_id := PackedInt32Array()
var kind := PackedByteArray()
## Gate planes bolts can hit this tick: z now and at the start of the tick (gates slide toward the
## army, so the test is swept on both sides), x range, gate index (GateTrack row * 2 + side).
var gate_z := PackedFloat32Array()
var gate_z_prev := PackedFloat32Array()
var gate_x := PackedVector2Array()
var gate_gi := PackedInt32Array()
## Gate indices struck by bolts during the last step (one entry per bolt).
var gate_hits := PackedInt32Array()
## Shots dropped because the store was full (cosmetic loss; raise CAPACITY if ever non-zero).
var dropped: int = 0
var fired: int = 0
var lob_hits: int = 0


func _init() -> void:
	# One by one: resizing through a loop over an array literal leaves the originals untouched.
	pos.resize(CAPACITY)
	prev.resize(CAPACITY)
	vel.resize(CAPACITY)
	ttl.resize(CAPACITY)
	flight.resize(CAPACITY)
	damage.resize(CAPACITY)
	atk.resize(CAPACITY)
	who.resize(CAPACITY)
	dtype.resize(CAPACITY)
	status_amt.resize(CAPACITY)
	status_s.resize(CAPACITY)
	target_idx.resize(CAPACITY)
	target_id.resize(CAPACITY)
	kind.resize(CAPACITY)


func fire(from: Vector2, aim: Vector2, speed: float, dmg: float, d_type: int, b_dps: float, b_s: float,
		t_idx: int, t_id: int, a_type: int = DamageTable.Attack.PIERCE, p_who: int = 0) -> int:
	if count >= CAPACITY:
		dropped += 1
		return -1
	var to: Vector2 = aim - from
	var dist: float = to.length()
	var dir: Vector2 = to / dist if dist > 0.001 else Vector2(0.0, -1.0)
	var i: int = count
	count += 1
	pos[i] = from
	prev[i] = from
	vel[i] = dir * speed
	flight[i] = (dist + OVERSHOOT) / speed
	ttl[i] = flight[i]
	damage[i] = dmg
	atk[i] = a_type
	who[i] = p_who
	dtype[i] = d_type
	status_amt[i] = b_dps
	status_s[i] = b_s
	target_idx[i] = t_idx
	target_id[i] = t_id
	kind[i] = KIND_ARROW
	fired += 1
	return i


## A hero bolt: straight along `dir` for `reach` metres; hits the first enemy or gate plane.
func fire_bolt(from: Vector2, dir: Vector2, reach: float, speed: float, dmg: float,
		a_type: int = DamageTable.Attack.PIERCE, p_who: int = 0) -> int:
	var i: int = fire(from, from + dir * (reach - OVERSHOOT), speed, dmg, RuneDef.Element.NONE, 0.0, 0.0, -1, -1, a_type, p_who)
	if i >= 0:
		kind[i] = KIND_BOLT
	return i


## An arrow lobbed over a wall: lands at `aim` and hits the first enemy there, if any.
func fire_lob(from: Vector2, aim: Vector2, speed: float, dmg: float, d_type: int, b_dps: float, b_s: float,
		t_idx: int, t_id: int, a_type: int = DamageTable.Attack.PIERCE, p_who: int = 0) -> int:
	var i: int = fire(from, aim, speed, dmg, d_type, b_dps, b_s, t_idx, t_id, a_type, p_who)
	if i >= 0:
		kind[i] = KIND_LOB
		flight[i] = (aim - from).length() / speed
		ttl[i] = flight[i]
	return i


func clear_gate_planes() -> void:
	gate_z.clear()
	gate_z_prev.clear()
	gate_x.clear()
	gate_gi.clear()


func add_gate_plane(z: float, z_prev: float, x_range: Vector2, gi: int) -> void:
	gate_z.append(z)
	gate_z_prev.append(z_prev)
	gate_x.append(x_range)
	gate_gi.append(gi)


## Moves every shot one tick and pushes a packet for each first enemy struck (bolts may strike a
## gate plane first); spent shots are swap-removed (iterating backwards keeps that safe).
func step(dt: float, h: Horde, grid: SpatialGrid, scratch: PackedInt32Array, dq: DamageQueue) -> void:
	gate_hits.clear()
	var i: int = count - 1
	while i >= 0:
		prev[i] = pos[i]
		pos[i] = pos[i] + vel[i] * dt
		ttl[i] -= dt
		var alive: bool = ttl[i] > 0.0
		var a: Vector2 = prev[i]
		var b: Vector2 = pos[i]
		if kind[i] == KIND_LOB:
			if not alive: # landed: whoever stands there takes it
				var land: Vector2 = a + vel[i] * (dt + ttl[i]) # back up to the exact landing point
				var m: int = grid.query_radius(land, h.max_radius + LOB_RADIUS, scratch)
				for k in m:
					var e: int = scratch[k]
					if h.ustate[e] == Horde.UState.ALIVE and (h.pos[e] - land).length() <= h.radius[e] + LOB_RADIUS:
						dq.push(e, h.ids[e], _dmg_on(i, h, e), dtype[i], DamageQueue.SRC_PROJECTILE, status_amt[i], status_s[i], who[i])
						lob_hits += 1
						break
				pos[i] = land
				_swap_remove(i)
			i -= 1
			continue
		var n: int = grid.query_radius((a + b) * 0.5, (b - a).length() * 0.5 + h.max_radius + RADIUS, scratch)
		var best_e: int = -1
		var best_t: float = 2.0
		for k in n:
			var e: int = scratch[k]
			if h.ustate[e] != Horde.UState.ALIVE:
				continue
			var ht: float = segment_circle_t(a, b, h.pos[e], h.radius[e] + RADIUS)
			if ht >= 0.0 and ht < best_t:
				best_t = ht
				best_e = e
		var best_gate: int = -1
		if kind[i] == KIND_BOLT:
			for k in gate_z.size():
				# Bolt position relative to the plane at the start and end of the tick.
				var ra: float = a.y - gate_z_prev[k]
				var rb: float = b.y - gate_z[k]
				if ra < 0.0 or rb > 0.0 or ra - rb <= 0.0:
					continue
				var gt: float = ra / (ra - rb)
				var gx: float = lerpf(a.x, b.x, gt)
				if gt < best_t and gx >= gate_x[k].x and gx <= gate_x[k].y:
					best_t = gt
					best_gate = k
		if best_gate >= 0:
			gate_hits.append(gate_gi[best_gate])
			pos[i] = a.lerp(b, best_t)
			alive = false
		elif best_e >= 0:
			dq.push(best_e, h.ids[best_e], _dmg_on(i, h, best_e), dtype[i], DamageQueue.SRC_PROJECTILE, status_amt[i], status_s[i], who[i])
			pos[i] = a.lerp(b, best_t)
			alive = false # no pierce yet (Piercing Volley boon, G20)
		if not alive:
			_swap_remove(i)
		i -= 1


## Param t in [0, 1] where segment a->b first touches circle (c, r), or -1.
static func segment_circle_t(a: Vector2, b: Vector2, c: Vector2, r: float) -> float:
	var d: Vector2 = b - a
	var f: Vector2 = a - c
	var dd: float = d.dot(d)
	if dd < 0.000001:
		return 0.0 if f.length_squared() <= r * r else -1.0
	var bq: float = f.dot(d)
	var cq: float = f.dot(f) - r * r
	if cq <= 0.0:
		return 0.0 # started inside
	var disc: float = bq * bq - dd * cq
	if disc < 0.0 or bq > 0.0:
		return -1.0 # misses, or moving away
	var hit_t: float = (-bq - sqrt(disc)) / dd
	return hit_t if hit_t <= 1.0 else -1.0


## Damage shot i deals to enemy e: its attack type against e's armor type (armor value is applied
## when the packet resolves).
func _dmg_on(i: int, h: Horde, e: int) -> float:
	return damage[i] * table.mult(atk[i], h.types[h.type_idx[e]].armor_type)


## Drops every arrow in flight (debug jump).
func clear() -> void:
	count = 0


func _swap_remove(i: int) -> void:
	var last: int = count - 1
	if i != last:
		pos[i] = pos[last]
		prev[i] = prev[last]
		vel[i] = vel[last]
		ttl[i] = ttl[last]
		flight[i] = flight[last]
		damage[i] = damage[last]
		atk[i] = atk[last]
		who[i] = who[last]
		dtype[i] = dtype[last]
		status_amt[i] = status_amt[last]
		status_s[i] = status_s[last]
		target_idx[i] = target_idx[last]
		target_id[i] = target_id[last]
		kind[i] = kind[last]
	count -= 1


func hash_bytes() -> PackedByteArray:
	var b := PackedByteArray()
	b.append_array(PackedInt32Array([count, fired, dropped]).to_byte_array())
	b.append_array(pos.slice(0, count).to_byte_array())
	b.append_array(vel.slice(0, count).to_byte_array())
	b.append_array(ttl.slice(0, count).to_byte_array())
	b.append_array(atk.slice(0, count))
	b.append_array(target_id.slice(0, count).to_byte_array())
	b.append_array(kind.slice(0, count))
	return b
