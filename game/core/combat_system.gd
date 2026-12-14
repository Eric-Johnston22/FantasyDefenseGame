class_name CombatSystem
extends RefCounted
## Crowd-vs-horde combat, phases 4-9 of the canonical tick (game-programming SKILL.md):
##   4 rebuild grids  5 contacts (push-apart, enemy separation)  6 targeting (time-sliced)
##   7 melee swings push DamageQueue packets  9 resolve both queues (deaths marked, not removed).
## Ranged attacks arrive in G14 (projectiles), statuses in G14/G15; archers don't attack yet.

const CELL: float = 2.0
const WINDOW_AHEAD: float = 46.0  # grid covers this far ahead of the hero...
const WINDOW_BEHIND: float = 36.0 # ...and this far behind (army depth + stragglers)
const RETARGET_EVERY: int = 4     # each unit / enemy looks for a new target on 1 of 4 ticks
const UNIT_ACQUIRE_EXTRA: float = 5.0 # melee units pick targets up to reach + this
const ENEMY_ACQUIRE: float = 14.0
## A soldier fights at most this far from its formation slot, then lets go and falls back in.
const ENGAGE_LEASH: float = 6.0
## Targets this much past reach are dropped for the nearest one (whoever is blocking the way).
const KEEP_SLACK: float = 0.5

var config: RunConfig
var horde_grid: SpatialGrid
var unit_grid: SpatialGrid
var horde_dq := DamageQueue.new() # packets against enemies
var unit_dq := DamageQueue.new()  # packets against the warband
var _scratch := PackedInt32Array()

## Running totals (metrics, HUD, tests).
var enemies_killed: int = 0
var units_lost: int = 0
var hero_dead: bool = false
## Alive enemies on or right in front of the army this tick (drives the clash brake).
var enemies_on_army: int = 0


func _init(cfg: RunConfig) -> void:
	config = cfg
	var cols: int = ceili((cfg.lane_half_width + 2.0) * 2.0 / CELL)
	var rows: int = ceili((WINDOW_AHEAD + WINDOW_BEHIND) / CELL)
	horde_grid = SpatialGrid.new(cols, rows, CELL, Horde.CAPACITY)
	unit_grid = SpatialGrid.new(cols, rows, CELL, Warband.CAPACITY)
	_scratch.resize(96)


func step(tick: int, now: float, w: Warband, h: Horde, anchor: Vector2) -> void:
	# 4. Grids over a window that scrolls with the hero.
	var origin := Vector2(-config.lane_half_width - 2.0, anchor.y - WINDOW_AHEAD)
	horde_grid.rebuild(origin, h.pos, h.ustate, h.flags, h.count)
	unit_grid.rebuild(origin, w.pos, w.ustate, PackedByteArray(), w.count)
	# 5. Contacts.
	_unit_contacts(w, h)
	_enemy_separation(h)
	# 6. Targeting.
	_target_units(tick, w, h)
	_target_enemies(tick, w, h)
	# 7. Swings.
	_unit_swings(tick, w, h)
	_enemy_swings(tick, w, h)
	_set_engagement(w, h, anchor)
	# 9. Resolve (simultaneous: both sides' swings this tick land).
	_resolve_horde(now, h)
	_resolve_units(now, w)
	_count_enemies_on_army(w, h, anchor)


## Units and enemies are circles; overlapping pairs are pushed apart, the heavier side moving less.
## Flying enemies skip contact (melee can't reach them: that is the counter).
func _unit_contacts(w: Warband, h: Horde) -> void:
	for i in w.count:
		if w.ustate[i] != Warband.UState.ALIVE:
			continue
		var ur: float = w.types[w.type_idx[i]].radius
		var um: float = ur * ur
		var p: Vector2 = w.pos[i]
		var n: int = horde_grid.query_radius(p, ur + h.max_radius, _scratch, Horde.FLAG_FLYING)
		for k in n:
			var e: int = _scratch[k]
			var rsum: float = ur + h.radius[e]
			var d: Vector2 = p - h.pos[e]
			var d2: float = d.length_squared()
			if d2 >= rsum * rsum or d2 < 0.000001:
				continue
			var dist: float = sqrt(d2)
			var nrm: Vector2 = d / dist
			var overlap: float = rsum - dist
			var share_u: float = h.mass[e] / (um + h.mass[e])
			p += nrm * overlap * share_u
			h.pos[e] = h.pos[e] - nrm * overlap * (1.0 - share_u)
		w.pos[i] = p


## Enemies don't stack on one target: push overlapping pairs apart (each pair once).
func _enemy_separation(h: Horde) -> void:
	for i in h.count:
		if h.ustate[i] != Horde.UState.ALIVE or (h.flags[i] & Horde.FLAG_FLYING):
			continue
		var n: int = horde_grid.query_radius(h.pos[i], h.radius[i] + h.max_radius, _scratch, Horde.FLAG_FLYING)
		for k in n:
			var j: int = _scratch[k]
			if j <= i:
				continue
			var rsum: float = h.radius[i] + h.radius[j]
			var d: Vector2 = h.pos[i] - h.pos[j]
			var d2: float = d.length_squared()
			if d2 >= rsum * rsum:
				continue
			var dist: float = sqrt(d2)
			var nrm: Vector2 = d / dist if dist > 0.0001 else Vector2(1.0 if i % 2 == 0 else -1.0, 0.0)
			var overlap: float = rsum - dist
			var share_i: float = h.mass[j] / (h.mass[i] + h.mass[j])
			h.pos[i] = h.pos[i] + nrm * overlap * share_i
			h.pos[j] = h.pos[j] - nrm * overlap * (1.0 - share_i)


static func _period(attacks_per_sec: float) -> int:
	return maxi(1, roundi(GameSim.TICK_RATE / attacks_per_sec))


## Units keep a live target they can reach; otherwise they take the nearest enemy (the one in the
## way). Time-sliced: each unit re-evaluates on 1 of RETARGET_EVERY ticks.
func _target_units(tick: int, w: Warband, h: Horde) -> void:
	for i in w.count:
		if w.ustate[i] != Warband.UState.ALIVE or (w.ids[i] + tick) % RETARGET_EVERY != 0:
			continue
		var u: UnitDef = w.types[w.type_idx[i]]
		if u.role != UnitDef.Role.MELEE:
			continue # ranged and magic attack from G14
		var t: int = w.target_idx[i]
		if t >= 0 and t < h.count and h.ids[t] == w.target_id[i] and h.ustate[t] == Horde.UState.ALIVE:
			var keep: float = u.attack_range + u.radius + h.radius[t] + KEEP_SLACK
			if (h.pos[t] - w.pos[i]).length_squared() <= keep * keep:
				continue # in reach: stay on it (no flicker)
		var reject: int = 0 if u.can_hit_air else Horde.FLAG_FLYING
		var e: int = horde_grid.nearest(w.pos[i], u.attack_range + u.radius + h.max_radius + UNIT_ACQUIRE_EXTRA, reject)
		var new_id: int = h.ids[e] if e >= 0 else 0
		if e >= 0 and new_id != w.target_id[i]:
			# Desync first swings so the front line doesn't strike in unison.
			w.next_attack_tick[i] = maxi(w.next_attack_tick[i], tick + w.ids[i] % _period(u.attacks_per_sec))
		w.target_idx[i] = e
		w.target_id[i] = new_id


func _target_enemies(tick: int, w: Warband, h: Horde) -> void:
	for e in h.count:
		if h.ustate[e] != Horde.UState.ALIVE or h.group_awake[h.group[e]] == 0 or (h.ids[e] + tick) % RETARGET_EVERY != 0:
			continue
		var def: EnemyDef = h.types[h.type_idx[e]]
		var t: int = h.target_idx[e]
		if t >= 0 and t < w.count and w.ids[t] == h.target_id[e] and w.ustate[t] == Warband.UState.ALIVE:
			var keep: float = def.attack_range + h.radius[e] + w.types[w.type_idx[t]].radius + KEEP_SLACK
			if (w.pos[t] - h.pos[e]).length_squared() <= keep * keep:
				continue
		var u: int = unit_grid.nearest(h.pos[e], ENEMY_ACQUIRE)
		var new_id: int = w.ids[u] if u >= 0 else 0
		if u >= 0 and new_id != h.target_id[e]:
			h.next_attack_tick[e] = maxi(h.next_attack_tick[e], tick + h.ids[e] % _period(def.attacks_per_sec))
		h.target_idx[e] = u
		h.target_id[e] = new_id


func _unit_swings(tick: int, w: Warband, h: Horde) -> void:
	for i in w.count:
		var t: int = w.target_idx[i]
		if t < 0 or w.ustate[i] != Warband.UState.ALIVE or tick < w.next_attack_tick[i]:
			continue
		if t >= h.count or h.ids[t] != w.target_id[i] or h.ustate[t] != Horde.UState.ALIVE:
			w.target_idx[i] = -1 # target gone: pick a new one next slice
			continue
		var u: UnitDef = w.types[w.type_idx[i]]
		var reach: float = u.attack_range + u.radius + h.radius[t]
		if (h.pos[t] - w.pos[i]).length_squared() > reach * reach:
			continue
		horde_dq.push(t, h.ids[t], u.damage)
		w.next_attack_tick[i] = tick + _period(u.attacks_per_sec)


func _enemy_swings(tick: int, w: Warband, h: Horde) -> void:
	for e in h.count:
		var t: int = h.target_idx[e]
		if t < 0 or h.ustate[e] != Horde.UState.ALIVE or tick < h.next_attack_tick[e]:
			continue
		if t >= w.count or w.ids[t] != h.target_id[e] or w.ustate[t] != Warband.UState.ALIVE:
			h.target_idx[e] = -1
			continue
		var def: EnemyDef = h.types[h.type_idx[e]]
		var reach: float = def.attack_range + h.radius[e] + w.types[w.type_idx[t]].radius
		if (w.pos[t] - h.pos[e]).length_squared() > reach * reach:
			continue
		unit_dq.push(t, w.ids[t], def.damage)
		h.next_attack_tick[e] = tick + _period(def.attacks_per_sec)


func _resolve_horde(now: float, h: Horde) -> void:
	var dq := horde_dq
	for k in dq.count:
		var e: int = dq.target[k]
		if e >= h.count or h.ids[e] != dq.target_id[k] or h.ustate[e] != Horde.UState.ALIVE:
			continue # stale, or already dead this tick: overkill is dropped
		h.hp[e] -= dq.amount[k]
		h.hit_t[e] = now
		if h.hp[e] <= 0.0:
			h.kill(e)
			enemies_killed += 1
	dq.clear()


func _resolve_units(now: float, w: Warband) -> void:
	var dq := unit_dq
	for k in dq.count:
		var i: int = dq.target[k]
		if i >= w.count or w.ids[i] != dq.target_id[k] or w.ustate[i] != Warband.UState.ALIVE:
			continue
		w.hp[i] -= dq.amount[k]
		w.hit_t[i] = now
		if w.hp[i] <= 0.0:
			w.kill(i)
			if w.types[w.type_idx[i]].is_hero:
				hero_dead = true
			else:
				units_lost += 1
	dq.clear()


func _count_enemies_on_army(w: Warband, h: Horde, anchor: Vector2) -> void:
	var front: float = anchor.y - config.clash_brake_ahead
	var back: float = anchor.y + w.formation_depth + 2.0
	enemies_on_army = 0
	for e in h.count:
		if h.ustate[e] == Horde.UState.ALIVE and h.group_awake[h.group[e]] != 0 and h.pos[e].y > front and h.pos[e].y < back:
			enemies_on_army += 1


func hash_bytes() -> PackedByteArray:
	return PackedInt32Array([enemies_killed, units_lost, 1 if hero_dead else 0, enemies_on_army]).to_byte_array()


## Melee soldiers with a target close to their slot leave the formation to fight it: they head
## for a stand-off point just inside reach. The hero holds the anchor (the camera and steering
## follow it). Written at the end of tick N, read by Warband.step in tick N+1.
func _set_engagement(w: Warband, h: Horde, anchor: Vector2) -> void:
	for i in w.count:
		w.engage[i] = 0
		var t: int = w.target_idx[i]
		if t < 0 or w.ustate[i] != Warband.UState.ALIVE or t >= h.count or h.ids[t] != w.target_id[i] \
				or h.ustate[t] != Horde.UState.ALIVE:
			continue
		var u: UnitDef = w.types[w.type_idx[i]]
		if u.is_hero or u.role != UnitDef.Role.MELEE:
			continue
		var to_e: Vector2 = h.pos[t] - w.pos[i]
		var d: float = to_e.length()
		var standoff: float = u.radius + h.radius[t] + u.attack_range * 0.5
		var goal: Vector2 = h.pos[t] - to_e / d * standoff if d > 0.001 else w.pos[i]
		if goal.distance_squared_to(anchor + w.slot[i]) > ENGAGE_LEASH * ENGAGE_LEASH:
			continue # too far from where it belongs: let it go
		w.engage[i] = 1
		w.engage_pos[i] = goal
