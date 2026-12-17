class_name Warband
extends RefCounted
## The player's army as struct-of-arrays (game-programming data-oriented-crowds.md, adapted).
## Units hold formation slots relative to the anchor: the hero on the anchor, then bands
## front (melee) -> mid (ranged) -> back (magic) extending behind it (+Z; the run goes -Z).
## Positions are Vector2(x, z) in metres. Combat (targets, swings, damage) is run by CombatSystem.

enum UState { ALIVE, DYING }

const CAPACITY: int = 300   # simulated units; the rest wait in `reserve` and march in as reinforcements
const DIE_TIME: float = 0.35
const BAND_COUNT: int = 3   # UnitDef.Row.FRONT, MID, BACK

var types: Array[UnitDef] = []
var config: RunConfig

var count: int = 0
var ids := PackedInt32Array()
var type_idx := PackedInt32Array()
var ustate := PackedByteArray()
var state_t := PackedFloat32Array()
var pos := PackedVector2Array()
var prev := PackedVector2Array()   # previous tick, for render interpolation
var vel := PackedVector2Array()
var slot := PackedVector2Array()   # formation offset from the anchor
var hp := PackedFloat32Array()
var target_idx := PackedInt32Array()      # horde row, -1 = none
var target_id := PackedInt32Array()       # horde id snapshot
var next_attack_tick := PackedInt32Array()
var hit_t := PackedFloat32Array()         # sim time of the last hit, -1 = never (hit flash)
## Set by CombatSystem: 1 = this melee soldier left its slot to fight, heading for engage_pos.
var engage := PackedByteArray()
var engage_pos := PackedVector2Array()
## Units beyond CAPACITY, per type.
var reserve := PackedInt32Array()
## Siege squads: the lane each soldier holds (0 left, 1 middle, 2 right). Only used when lane_w > 0.
var lane := PackedByteArray()
## Distance between lane centres, metres; 0 = one formation on the anchor (runner).
var lane_w: float = 0.0
## Widest a lane formation gets (columns); 0 = config.max_cols.
var lane_max_cols: int = 0
## Lane given to units spawned from now on (cards set it, then put it back).
var spawn_lane: int = 1
var _lane_band_cols := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])

var _next_id: int = 1
var _rng: SeededRng
var _formation_dirty: bool = true
var _band_cols := PackedInt32Array([0, 0, 0])
var _band_of_type := PackedInt32Array()   # -1 = hero (sits on the anchor)
## How far the formation reaches behind the anchor (rear slot), metres. Updated on re-layout.
var formation_depth: float = 0.0


func _init(p_types: Array[UnitDef], cfg: RunConfig, rng: SeededRng) -> void:
	types = p_types
	config = cfg
	_rng = rng
	# Packed arrays are values: resize each one directly, not through a loop variable.
	ids.resize(CAPACITY)
	type_idx.resize(CAPACITY)
	ustate.resize(CAPACITY)
	state_t.resize(CAPACITY)
	pos.resize(CAPACITY)
	prev.resize(CAPACITY)
	vel.resize(CAPACITY)
	slot.resize(CAPACITY)
	hp.resize(CAPACITY)
	target_idx.resize(CAPACITY)
	target_id.resize(CAPACITY)
	next_attack_tick.resize(CAPACITY)
	hit_t.resize(CAPACITY)
	engage.resize(CAPACITY)
	engage_pos.resize(CAPACITY)
	lane.resize(CAPACITY)
	reserve.resize(types.size())
	reserve.fill(0)
	_band_of_type.resize(types.size())
	for t in types.size():
		_band_of_type[t] = -1 if types[t].is_hero else int(types[t].row)


func type_index(def: UnitDef) -> int:
	return types.find(def)


# ------------------------------------------------------------------ queries
func is_alive(i: int) -> bool:
	return ustate[i] == UState.ALIVE


## Living units of type `t` (or of every non-hero type when t == -1), reserves included.
func count_of(t: int = -1) -> int:
	var n: int = 0
	for i in count:
		if ustate[i] == UState.ALIVE and (type_idx[i] == t or (t == -1 and not types[type_idx[i]].is_hero)):
			n += 1
	for rt in reserve.size():
		if rt == t or (t == -1 and not types[rt].is_hero):
			n += reserve[rt]
	return n


## The number shown on the HUD: every living soldier, hero excluded.
func army_count() -> int:
	return count_of(-1)


func hero_alive() -> bool:
	for i in count:
		if ustate[i] == UState.ALIVE and types[type_idx[i]].is_hero:
			return true
	return false


# ------------------------------------------------------------------ lifecycle
func spawn(t: int, at: Vector2) -> int:
	if count >= CAPACITY:
		reserve[t] += 1
		return -1
	var i: int = count
	count += 1
	ids[i] = _next_id
	_next_id += 1
	type_idx[i] = t
	ustate[i] = UState.ALIVE
	state_t[i] = 0.0
	pos[i] = at
	prev[i] = at # no interpolation streak on spawn
	vel[i] = Vector2.ZERO
	slot[i] = Vector2.ZERO
	hp[i] = types[t].max_hp
	lane[i] = spawn_lane
	target_idx[i] = -1
	target_id[i] = 0
	next_attack_tick[i] = 0
	hit_t[i] = -1.0
	engage[i] = 0
	_formation_dirty = true
	return i


func kill(i: int) -> void:
	if ustate[i] == UState.DYING:
		return
	ustate[i] = UState.DYING
	state_t[i] = 0.0
	_formation_dirty = true


# ------------------------------------------------------------------ gate operations (used by G10)
## Adds `n` units of type `t` around `at` (small seeded jitter so they don't stack).
func add_units(t: int, n: int, at: Vector2) -> void:
	for k in n:
		spawn(t, at + Vector2(_rng.randf() - 0.5, _rng.randf() - 0.5) * 1.5)


## Removes `n` units, newest first, of type `t` (-1 = any type except the hero). Returns how many.
func remove_units(n: int, t: int = -1) -> int:
	var removed: int = 0
	# Reserves go first: they're off screen, so the visible army shrinks last.
	for rt in range(reserve.size() - 1, -1, -1):
		if removed >= n:
			break
		if rt == t or (t == -1 and not types[rt].is_hero):
			var take: int = mini(reserve[rt], n - removed)
			reserve[rt] -= take
			removed += take
	var i: int = count - 1
	while i >= 0 and removed < n:
		if ustate[i] == UState.ALIVE and (type_idx[i] == t or (t == -1 and not types[type_idx[i]].is_hero)):
			kill(i)
			removed += 1
		i -= 1
	return removed


## Multiplies type `t` (-1 = every non-hero type) by `factor`, rounding to the nearest unit.
func multiply(t: int, factor: float, at: Vector2) -> void:
	for tt in types.size():
		if tt == t or (t == -1 and not types[tt].is_hero):
			var n: int = count_of(tt)
			add_units(tt, floori(n * factor + 0.5) - n, at)


## Every `ratio` living units of `from_t` become one `to_t` (Militia -> Knights, 3:1).
## Leftovers stay as they are. Returns the number of promoted units.
func promote(from_t: int, to_t: int, ratio: int) -> int:
	var promoted: int = floori(float(count_of(from_t)) / float(ratio))
	if promoted == 0:
		return 0
	remove_units(promoted * (ratio - 1), from_t)
	var done: int = 0
	for i in count:
		if done >= promoted:
			break
		if ustate[i] == UState.ALIVE and type_idx[i] == from_t:
			var frac: float = hp[i] / types[from_t].max_hp
			type_idx[i] = to_t
			hp[i] = types[to_t].max_hp * frac
			state_t[i] = 0.0 # presenter can flash promoted units
			done += 1
	reserve[to_t] += promoted - done # promoted units still in reserve
	reserve[from_t] -= promoted - done
	_formation_dirty = true
	return promoted


# ------------------------------------------------------------------ per tick
## Where the hero stands relative to the anchor (siege: on the keep, far behind the army).
var hero_offset := Vector2.ZERO


func step(dt: float, anchor: Vector2, forward_speed: float) -> void:
	_refill_from_reserve(anchor)
	if _formation_dirty:
		_rebuild_formation()
		_formation_dirty = false
	var forward := Vector2(0.0, -forward_speed)
	var wall: float = config.lane_half_width
	for i in count:
		prev[i] = pos[i]
		state_t[i] += dt
		if ustate[i] == UState.DYING:
			continue
		# Feed-forward the march, plus a proportional pull toward the slot (arrival without overshoot).
		# A soldier in a fight stops marching and closes on its enemy instead (on a leash, see CombatSystem).
		var r: float = types[type_idx[i]].radius
		var fighting: bool = engage[i] != 0
		var target: Vector2 = engage_pos[i] if fighting else anchor + slot[i]
		if not fighting and _band_of_type[type_idx[i]] == -1:
			target += hero_offset
		target.x = clampf(target.x, -wall + r, wall - r) # squeeze against the lane edge
		var march: Vector2 = Vector2.ZERO if fighting else forward
		var desired: Vector2 = (march + (target - pos[i]) * config.catchup_gain).limit_length(config.unit_max_speed)
		vel[i] = vel[i].move_toward(desired, config.unit_max_accel * dt)
		pos[i] += vel[i] * dt
	_compact_dead()


## Puts every unit on its slot instantly (run start, teleports).
func snap_to_formation(anchor: Vector2) -> void:
	_rebuild_formation()
	_formation_dirty = false
	for i in count:
		pos[i] = anchor + slot[i] + (hero_offset if _band_of_type[type_idx[i]] == -1 else Vector2.ZERO)
		prev[i] = pos[i]
		vel[i] = Vector2.ZERO


func _compact_dead() -> void:
	var i: int = count - 1
	while i >= 0: # backwards, so swap-remove is safe
		if ustate[i] == UState.DYING and state_t[i] >= DIE_TIME:
			_swap_remove(i)
		i -= 1


func _swap_remove(i: int) -> void:
	var last: int = count - 1
	if i != last:
		ids[i] = ids[last]
		type_idx[i] = type_idx[last]
		ustate[i] = ustate[last]
		state_t[i] = state_t[last]
		pos[i] = pos[last]
		prev[i] = prev[last]
		vel[i] = vel[last]
		slot[i] = slot[last]
		hp[i] = hp[last]
		target_idx[i] = target_idx[last]
		target_id[i] = target_id[last]
		next_attack_tick[i] = next_attack_tick[last]
		hit_t[i] = hit_t[last]
		engage[i] = engage[last]
		engage_pos[i] = engage_pos[last]
		lane[i] = lane[last]
	count -= 1
	_formation_dirty = true


func _refill_from_reserve(anchor: Vector2) -> void:
	for t in reserve.size():
		while reserve[t] > 0 and count < CAPACITY:
			reserve[t] -= 1
			spawn(t, anchor + Vector2(0.0, 10.0)) # march in from the rear


# ------------------------------------------------------------------ formation (dirty flag)
## A unit's slot is its rank among living units of its band, by array index. Swap-remove moves
## only the last unit, so a death shifts one unit, not the whole band.
func _rebuild_formation() -> void:
	if lane_w > 0.0:
		_rebuild_lanes()
		return
	var spacing: float = config.formation_spacing
	var band_n := PackedInt32Array([0, 0, 0])
	for i in count:
		var b: int = _band_of_type[type_idx[i]]
		if ustate[i] == UState.ALIVE and b >= 0:
			band_n[b] += 1
	var band_z0 := PackedFloat32Array([0.0, 0.0, 0.0])
	var z: float = config.hero_gap
	for b in BAND_COUNT:
		var n: int = band_n[b]
		if n == 0:
			continue
		var want: int = clampi(ceili(sqrt(float(n) * 2.5)), 1, config.max_cols)
		# Hysteresis: don't re-layout the band for +-1 column of change.
		if _band_cols[b] == 0 or absi(want - _band_cols[b]) >= 2 or n < _band_cols[b]:
			_band_cols[b] = want
		var rows: int = ceili(float(n) / float(_band_cols[b]))
		band_z0[b] = z
		z += float(rows) * spacing + config.band_gap
	var rank := PackedInt32Array([0, 0, 0])
	for i in count:
		if ustate[i] != UState.ALIVE:
			continue
		var b: int = _band_of_type[type_idx[i]]
		if b < 0:
			slot[i] = Vector2.ZERO # the hero leads from the anchor
			continue
		var k: int = rank[b]
		rank[b] += 1
		var cols: int = _band_cols[b]
		var row: int = floori(float(k) / float(cols))
		var col: int = k - row * cols
		var in_row: int = mini(cols, band_n[b] - row * cols) # centre a partial last row
		var stagger: float = 0.25 * spacing * float(row % 2 * 2 - 1) if in_row == cols else 0.0
		slot[i] = Vector2((float(col) - float(in_row - 1) * 0.5) * spacing + stagger,
				band_z0[b] + float(row) * spacing)
	formation_depth = maxf(0.0, z - config.band_gap) if z > config.hero_gap else 0.0


## Siege squads: one formation per lane, bands front -> back as usual, back ranks lined up (so
## every lane's rear stands the same distance from the wall). The hero keeps its own post.
func _rebuild_lanes() -> void:
	var spacing: float = config.formation_spacing
	var max_c: int = lane_max_cols if lane_max_cols > 0 else config.max_cols
	var n := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0]) # [lane * 3 + band]
	for i in count:
		var b: int = _band_of_type[type_idx[i]]
		if ustate[i] == UState.ALIVE and b >= 0:
			n[lane[i] * BAND_COUNT + b] += 1
	var z0 := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	var depth := PackedFloat32Array([0.0, 0.0, 0.0])
	for l in 3:
		var z: float = config.hero_gap
		for b in BAND_COUNT:
			var k: int = l * BAND_COUNT + b
			if n[k] == 0:
				continue
			var want: int = clampi(ceili(sqrt(float(n[k]) * 2.5)), 1, max_c)
			if _lane_band_cols[k] == 0 or absi(want - _lane_band_cols[k]) >= 2 or n[k] < _lane_band_cols[k] \
					or _lane_band_cols[k] > max_c:
				_lane_band_cols[k] = want
			z0[k] = z
			z += float(ceili(float(n[k]) / float(_lane_band_cols[k]))) * spacing + config.band_gap
		depth[l] = maxf(0.0, z - config.band_gap) if z > config.hero_gap else 0.0
	formation_depth = maxf(depth[0], maxf(depth[1], depth[2]))
	var rank := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	for i in count:
		if ustate[i] != UState.ALIVE:
			continue
		var b: int = _band_of_type[type_idx[i]]
		if b < 0:
			slot[i] = Vector2.ZERO # the hero: GameSim puts it on its post through hero_offset
			continue
		var l: int = lane[i]
		var k: int = l * BAND_COUNT + b
		var r: int = rank[k]
		rank[k] += 1
		var cols: int = _lane_band_cols[k]
		var row: int = floori(float(r) / float(cols))
		var col: int = r - row * cols
		var in_row: int = mini(cols, n[k] - row * cols)
		var stagger: float = 0.25 * spacing * float(row % 2 * 2 - 1) if in_row == cols else 0.0
		slot[i] = Vector2(float(l - 1) * lane_w + (float(col) - float(in_row - 1) * 0.5) * spacing + stagger,
				formation_depth - depth[l] + z0[k] + float(row) * spacing)


## Moves every living soldier of type `t` in lane `from_l` to lane `to_l`. Returns how many.
func move_group(from_l: int, t: int, to_l: int) -> int:
	if from_l == to_l or to_l < 0 or to_l > 2 or t < 0 or t >= types.size() or types[t].is_hero:
		return 0
	var moved: int = 0
	for i in count:
		if ustate[i] == UState.ALIVE and type_idx[i] == t and lane[i] == from_l:
			lane[i] = to_l
			moved += 1
	if moved > 0:
		_formation_dirty = true
	return moved


## Living soldiers of type `t` (-1: every non-hero type) holding lane `l`.
func lane_count(l: int, t: int = -1) -> int:
	var n: int = 0
	for i in count:
		if ustate[i] == UState.ALIVE and lane[i] == l and (type_idx[i] == t or (t == -1 and not types[type_idx[i]].is_hero)):
			n += 1
	return n


## Bytes of everything that defines the warband state, for GameSim.state_hash().
func hash_bytes() -> PackedByteArray:
	var b := PackedByteArray()
	b.append_array(PackedInt32Array([count, _next_id]).to_byte_array())
	b.append_array(reserve.to_byte_array())
	b.append_array(type_idx.slice(0, count).to_byte_array())
	b.append_array(ustate.slice(0, count))
	b.append_array(pos.slice(0, count).to_byte_array())
	b.append_array(vel.slice(0, count).to_byte_array())
	b.append_array(hp.slice(0, count).to_byte_array())
	if lane_w > 0.0:
		b.append_array(lane.slice(0, count))
	b.append_array(target_id.slice(0, count).to_byte_array())
	b.append_array(next_attack_tick.slice(0, count).to_byte_array())
	b.append_array(engage.slice(0, count))
	return b
