class_name Projectiles
extends RefCounted
## Arrows in flight as struct-of-arrays (spatial-partitioning.md §4). DIRECT only for now: a
## straight line on the ground plane, hit-tested as a swept segment against enemy circles so fast
## arrows can't tunnel through a goblin. Height is visual only (the presenter adds an arc).
## LOBBED shots (fireballs, boulders) arrive with the hero's Meteor and the boss.

const CAPACITY: int = 1024
const RADIUS: float = 0.05
## Arrows fly this far past their aim point before giving up.
const OVERSHOOT: float = 3.0

var count: int = 0
var pos := PackedVector2Array()
var prev := PackedVector2Array()
var vel := PackedVector2Array()
var ttl := PackedFloat32Array()       # seconds left
var flight := PackedFloat32Array()    # total flight time at launch (for the presenter's arc)
var damage := PackedFloat32Array()
var dtype := PackedByteArray()        # RuneDef.Element
var burn_dps := PackedFloat32Array()
var burn_s := PackedFloat32Array()
var target_idx := PackedInt32Array()  # the enemy it was aimed at (overkill bookkeeping only)
var target_id := PackedInt32Array()
## Shots dropped because the store was full (cosmetic loss; raise CAPACITY if ever non-zero).
var dropped: int = 0
var fired: int = 0


func _init() -> void:
	# One by one: resizing through a loop over an array literal leaves the originals untouched.
	pos.resize(CAPACITY)
	prev.resize(CAPACITY)
	vel.resize(CAPACITY)
	ttl.resize(CAPACITY)
	flight.resize(CAPACITY)
	damage.resize(CAPACITY)
	dtype.resize(CAPACITY)
	burn_dps.resize(CAPACITY)
	burn_s.resize(CAPACITY)
	target_idx.resize(CAPACITY)
	target_id.resize(CAPACITY)


func fire(from: Vector2, aim: Vector2, speed: float, dmg: float, d_type: int, b_dps: float, b_s: float,
		t_idx: int, t_id: int) -> int:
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
	dtype[i] = d_type
	burn_dps[i] = b_dps
	burn_s[i] = b_s
	target_idx[i] = t_idx
	target_id[i] = t_id
	fired += 1
	return i


## Moves every arrow one tick and pushes a packet for each first enemy struck; spent arrows are
## swap-removed (iterating backwards keeps that safe).
func step(dt: float, h: Horde, grid: SpatialGrid, scratch: PackedInt32Array, dq: DamageQueue) -> void:
	var i: int = count - 1
	while i >= 0:
		prev[i] = pos[i]
		pos[i] = pos[i] + vel[i] * dt
		ttl[i] -= dt
		var alive: bool = ttl[i] > 0.0
		var a: Vector2 = prev[i]
		var b: Vector2 = pos[i]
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
		if best_e >= 0:
			dq.push(best_e, h.ids[best_e], damage[i], dtype[i], DamageQueue.SRC_PROJECTILE, burn_dps[i], burn_s[i])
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
		dtype[i] = dtype[last]
		burn_dps[i] = burn_dps[last]
		burn_s[i] = burn_s[last]
		target_idx[i] = target_idx[last]
		target_id[i] = target_id[last]
	count -= 1


func hash_bytes() -> PackedByteArray:
	var b := PackedByteArray()
	b.append_array(PackedInt32Array([count, fired, dropped]).to_byte_array())
	b.append_array(pos.slice(0, count).to_byte_array())
	b.append_array(vel.slice(0, count).to_byte_array())
	b.append_array(ttl.slice(0, count).to_byte_array())
	b.append_array(target_id.slice(0, count).to_byte_array())
	return b
