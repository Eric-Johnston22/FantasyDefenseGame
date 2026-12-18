class_name Horde
extends RefCounted
## Enemies on the road as struct-of-arrays, the same shape as Warband (data-oriented-crowds.md §5).
## Waves (D11) march straight down the middle lane toward the army's line; a group wakes when it is
## within `enemy_aggro_range` of the army, then swings out to wherever the army stands: each enemy
## charges its target unit, or the hero if it has none. Positions are Vector2(x, z); waves come from
## -Z toward the army at z = 0.

## DOWN: a collapsed skeleton (bone pile). It is not a target, doesn't move, and still counts as
## alive for its encounter group; after the type's reassemble delay it rises at full HP.
enum UState { ALIVE, DYING, DOWN } # ALIVE, DYING match Warband.UState (presenters rely on ALIVE == 0)

const CAPACITY: int = 1200
const DIE_TIME: float = 0.35
const ACCEL: float = 25.0
## Enemies this far behind the hero have been outrun: they leave the road.
const DESPAWN_BEHIND: float = 30.0
## Siege: Z of the wall enemies march on when nobody blocks them (INF = runner: go for the army).
## Enemies never despawn behind the army in a siege: there is a wall to reach.
var wall_z: float = INF
## March speed multiplier (siege: RunConfig.march_speed_mult).
var speed_mult: float = 1.0
## Siege wall: its thickness (the walk is the strip wall_z .. wall_z + wall_depth), the courtyard
## gate (inside), and how long a ladder climb takes. Climbers (EnemyDef.climbs) climb at the foot,
## step onto the walk, cross it into the courtyard and go for the gate from inside.
var wall_depth: float = 1.4
var climb_time: float = 2.5
## Grappling hooks: thrown from this far out, climbed in hook_time (RunConfig).
var hook_reach: float = 3.5
var hook_time: float = 0.7
var gate_inside := Vector2(0.0, INF)
const FLAG_FLYING: int = 1

var types: Array[EnemyDef] = []
var config: RunConfig

var count: int = 0
var ids := PackedInt32Array()
var type_idx := PackedInt32Array()
var ustate := PackedByteArray()
var state_t := PackedFloat32Array()
var pos := PackedVector2Array()
var prev := PackedVector2Array()
var vel := PackedVector2Array()
var hp := PackedFloat32Array()
var flags := PackedByteArray()
var radius := PackedFloat32Array()
var mass := PackedFloat32Array()
var group := PackedInt32Array()           # encounter index
var target_idx := PackedInt32Array()      # warband row, -1 = none
var target_id := PackedInt32Array()       # warband id snapshot
var next_attack_tick := PackedInt32Array()
var hit_t := PackedFloat32Array()         # sim time of the last hit, -1 = never (hit flash)
var burn_t := PackedFloat32Array()        # Burning seconds left (0 = not burning)
var burn_dps := PackedFloat32Array()
var chill_t := PackedFloat32Array()       # Chilled seconds left (Frost, D25): slower moves and swings
var holy_t := PackedFloat32Array()        # seconds a Holy strike still keeps the dead from rising
## Damage already on its way (arrows in flight), recomputed every tick: archers skip enemies that
## are as good as dead, so a volley sweeps the horde instead of overkilling the nearest goblin.
var incoming := PackedFloat32Array()
## Times this enemy has reassembled (skeletons, capped by EnemyDef.reassemble_max).
var revives := PackedByteArray()
## Regen is off while this is > 0 (seconds left since the last hit by a countering element).
var regen_block_t := PackedFloat32Array()
## Seconds spent climbing a ladder (0 = not climbing).
var climb_t := PackedFloat32Array()
## Enemies that have reached the walk by ladder (stats, tests).
var climbed: int = 0
## Enemies that crossed a docked siege tower's bridge onto the walk (all time).
var bridged: int = 0
## Docked siege towers this tick: where they stand and how big they are.
var bridge_pos := PackedVector2Array()
var bridge_r := PackedFloat32Array()
var bridge_idx := PackedInt32Array()
## Enemies this close to the wall (in z) and this close to a docked tower (in x) make for it.
const BRIDGE_PULL: float = 10.0
const BRIDGE_REACH_X: float = 7.0
## Seconds to cross a docked tower's bridge onto the walk (a ladder takes climb_time).
const BRIDGE_TIME: float = 0.5
## A bridge takes one enemy at a time: one steps off onto the walk every this many seconds. (The
## tower keeps this cooldown in its own climb_t: a tower never climbs.)
const BRIDGE_GAP: float = 0.4

## Per encounter group: 1 once it has noticed the army.
var group_awake := PackedByteArray()
## Per encounter group: members still alive.
var group_alive := PackedInt32Array()
## Groups wiped out by combat since the last drain (GameSim turns them into events).
var just_cleared := PackedInt32Array()
## Largest radius of any type (grid query padding).
var max_radius: float = 0.3
## Enemies that left the road behind the army (not killed).
var escaped: int = 0

var _next_id: int = 1


func _init(p_types: Array[EnemyDef], cfg: RunConfig) -> void:
	types = p_types
	config = cfg
	ids.resize(CAPACITY)
	type_idx.resize(CAPACITY)
	ustate.resize(CAPACITY)
	state_t.resize(CAPACITY)
	pos.resize(CAPACITY)
	prev.resize(CAPACITY)
	vel.resize(CAPACITY)
	hp.resize(CAPACITY)
	flags.resize(CAPACITY)
	radius.resize(CAPACITY)
	mass.resize(CAPACITY)
	group.resize(CAPACITY)
	target_idx.resize(CAPACITY)
	target_id.resize(CAPACITY)
	next_attack_tick.resize(CAPACITY)
	hit_t.resize(CAPACITY)
	burn_t.resize(CAPACITY)
	burn_dps.resize(CAPACITY)
	chill_t.resize(CAPACITY)
	holy_t.resize(CAPACITY)
	incoming.resize(CAPACITY)
	revives.resize(CAPACITY)
	regen_block_t.resize(CAPACITY)
	climb_t.resize(CAPACITY)
	for e in types:
		max_radius = maxf(max_radius, e.radius)


func type_index(def: EnemyDef) -> int:
	return types.find(def)


func alive_count() -> int:
	var n: int = 0
	for i in count:
		if ustate[i] == UState.ALIVE:
			n += 1
	return n


func spawn(t: int, at: Vector2, grp: int) -> int:
	if count >= CAPACITY:
		return -1 # encounters are authored well below capacity; the validator can enforce it later
	var def: EnemyDef = types[t]
	var i: int = count
	count += 1
	ids[i] = _next_id
	_next_id += 1
	type_idx[i] = t
	ustate[i] = UState.ALIVE
	state_t[i] = 0.0
	pos[i] = at
	prev[i] = at
	vel[i] = Vector2.ZERO
	hp[i] = def.max_hp
	flags[i] = FLAG_FLYING if def.has_trait(EnemyDef.Trait.FLYING) else 0
	radius[i] = def.radius
	mass[i] = def.radius * def.radius # bigger = heavier: a troll barely gets pushed
	group[i] = grp
	target_idx[i] = -1
	target_id[i] = 0
	next_attack_tick[i] = 0
	hit_t[i] = -1.0
	burn_t[i] = 0.0
	burn_dps[i] = 0.0
	chill_t[i] = 0.0
	holy_t[i] = 0.0
	incoming[i] = 0.0
	revives[i] = 0
	regen_block_t[i] = 0.0
	climb_t[i] = 0.0
	while group_awake.size() <= grp:
		group_awake.append(0)
		group_alive.append(0)
	group_alive[grp] += 1
	return i


## Killed in combat. (Enemies that are outrun leave through step() and don't count as a clear.)
func kill(i: int) -> void:
	if ustate[i] == UState.DYING:
		return
	ustate[i] = UState.DYING
	state_t[i] = 0.0
	group_alive[group[i]] -= 1
	if group_alive[group[i]] == 0:
		just_cleared.append(group[i])


## Dropped to 0 HP but will reassemble (the combat resolver rolled for it): a bone pile that rises
## after the type's delay. The group is not cleared while piles remain.
func collapse(i: int) -> void:
	ustate[i] = UState.DOWN
	state_t[i] = 0.0
	vel[i] = Vector2.ZERO
	target_idx[i] = -1
	target_id[i] = 0
	burn_t[i] = 0.0
	burn_dps[i] = 0.0
	chill_t[i] = 0.0


## Wakes groups the hero has reached, raises bone piles whose time is up, moves awake enemies
## toward their targets, removes the dead and the outrun. `w` is read for target positions.
func step(dt: float, w: Warband, anchor: Vector2) -> void:
	bridge_pos.clear()
	bridge_r.clear()
	bridge_idx.clear()
	for i in count:
		if ustate[i] == UState.ALIVE and docked(i):
			bridge_pos.append(pos[i])
			bridge_r.append(radius[i])
			bridge_idx.append(i)
			climb_t[i] = maxf(0.0, climb_t[i] - dt)
		elif types[type_idx[i]].siege == EnemyDef.Siege.TOWER:
			climb_t[i] = 0.0 # rolling: no bridge
	for i in count:
		if ustate[i] == UState.ALIVE and group_awake[group[i]] == 0 and anchor.y - pos[i].y < config.enemy_aggro_range:
			group_awake[group[i]] = 1
	for i in count:
		prev[i] = pos[i]
		state_t[i] += dt
		if ustate[i] == UState.DYING:
			continue
		if wall_z == INF and pos[i].y > anchor.y + DESPAWN_BEHIND:
			ustate[i] = UState.DYING
			state_t[i] = DIE_TIME # gone this tick, no death effect
			escaped += 1
			group_alive[group[i]] -= 1
			continue
		if ustate[i] == UState.DOWN:
			if state_t[i] >= types[type_idx[i]].reassemble_delay_s:
				ustate[i] = UState.ALIVE # rises where it fell, whole again
				state_t[i] = 0.0
				hp[i] = types[type_idx[i]].max_hp
				revives[i] += 1
				hit_t[i] = -1.0
			continue
		var def: EnemyDef = types[type_idx[i]]
		var desired := Vector2(0.0, def.speed * speed_mult * CombatSystem.pace(self, i)) # marching down its lane toward the army's line
		if group_awake[group[i]] != 0:
			desired = Vector2.ZERO
			var goal: Vector2 = anchor
			var stop_at: float = 0.0
			var t: int = target_idx[i]
			var busy: bool = t >= 0 and t < w.count and w.ids[t] == target_id[i] and w.ustate[t] == Warband.UState.ALIVE
			var bridge: int = -1
			if wall_z != INF and def.siege == EnemyDef.Siege.NONE and not busy and (flags[i] & FLAG_FLYING) == 0 \
					and pos[i].y < wall_z and pos[i].y > wall_z - BRIDGE_PULL:
				bridge = _bridge_near(pos[i])
			if wall_z != INF and def.siege != EnemyDef.Siege.NONE: # an engine: up to the wall (a ram: the gate)
				busy = false
				var stand: float = def.attack_range * 0.92 if def.siege == EnemyDef.Siege.CATAPULT else 0.05
				goal = Vector2(0.0 if def.siege == EnemyDef.Siege.RAM else pos[i].x, wall_z - radius[i] - stand)
				stop_at = 0.05
			elif bridge >= 0: # a docked siege tower nearby: up its bridge onto the walk
				var bp: Vector2 = bridge_pos[bridge]
				if pos[i].distance_to(bp) <= bridge_r[bridge] + radius[i] + 0.5:
					var tw: int = bridge_idx[bridge]
					climb_t[i] = minf(climb_t[i] + dt, BRIDGE_TIME)
					vel[i] = Vector2.ZERO
					if climb_t[i] >= BRIDGE_TIME and climb_t[tw] <= 0.0: # the bridge is clear: step off
						climb_t[tw] = BRIDGE_GAP
						climb_t[i] = 0.0
						bridged += 1
						pos[i] = Vector2(bp.x + clampf(pos[i].x - bp.x, -0.9, 0.9), wall_z + wall_depth * 0.5)
						prev[i] = pos[i]
					continue
				climb_t[i] = 0.0
				goal = bp
				stop_at = 0.0
			elif wall_z != INF: # siege: straight on to the wall, unless someone blocks the way
				var foot: float = wall_z - radius[i] - def.attack_range * 0.5
				goal = Vector2(pos[i].x, foot)
				stop_at = 0.05
				if pos[i].y > wall_z + wall_depth: # over the wall: for the gate, from inside
					goal = gate_inside + Vector2(0.0, radius[i])
					stop_at = 0.3
				elif pos[i].y >= wall_z: # on the walk: across it and down into the courtyard
					goal = Vector2(pos[i].x, wall_z + wall_depth + radius[i] + 0.3)
				elif (def.climbs or def.hooks) and not busy and (flags[i] & FLAG_FLYING) == 0 \
						and pos[i].y >= foot - (hook_reach if def.hooks else 0.2):
					climb_t[i] += dt # up the ladder, or the hook's rope
					vel[i] = Vector2.ZERO
					if climb_t[i] >= (hook_time if def.hooks else climb_time):
						climb_t[i] = 0.0
						climbed += 1
						pos[i] = Vector2(pos[i].x, wall_z + wall_depth * 0.5)
						prev[i] = pos[i]
					continue
				if pos[i].y < foot - (hook_reach + 0.4 if def.hooks else 0.6):
					climb_t[i] = 0.0 # pushed off the ladder
			if busy:
				goal = w.pos[t]
				stop_at = (def.attack_range + radius[i] + w.types[w.type_idx[t]].radius) * 0.8
			var to_goal: Vector2 = goal - pos[i]
			var d: float = to_goal.length()
			if d > stop_at and d > 0.001:
				desired = to_goal / d * def.speed * speed_mult * CombatSystem.pace(self, i)
		vel[i] = vel[i].move_toward(desired, ACCEL * dt)
		pos[i] += vel[i] * dt
	_compact_dead()


## A siege tower standing at the foot of the standing wall: its bridge is down.
func docked(i: int) -> bool:
	return wall_z != INF and types[type_idx[i]].siege == EnemyDef.Siege.TOWER \
		and pos[i].y >= wall_z - radius[i] - 0.35 and pos[i].y < wall_z


## The docked tower whose bridge enemy at `p` makes for (nearest in x, within reach), or -1.
func _bridge_near(p: Vector2) -> int:
	var best: int = -1
	var best_dx: float = BRIDGE_REACH_X
	for b in bridge_pos.size():
		var dx: float = absf(bridge_pos[b].x - p.x)
		if dx < best_dx:
			best_dx = dx
			best = b
	return best


## Removes every enemy at once (debug jump). Their groups count as gone, not cleared.
func clear() -> void:
	count = 0
	for g in group_alive.size():
		group_alive[g] = 0
	just_cleared.clear()


func _compact_dead() -> void:
	var i: int = count - 1
	while i >= 0:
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
		hp[i] = hp[last]
		flags[i] = flags[last]
		radius[i] = radius[last]
		mass[i] = mass[last]
		group[i] = group[last]
		target_idx[i] = target_idx[last]
		target_id[i] = target_id[last]
		next_attack_tick[i] = next_attack_tick[last]
		hit_t[i] = hit_t[last]
		burn_t[i] = burn_t[last]
		burn_dps[i] = burn_dps[last]
		chill_t[i] = chill_t[last]
		holy_t[i] = holy_t[last]
		incoming[i] = incoming[last]
		revives[i] = revives[last]
		regen_block_t[i] = regen_block_t[last]
		climb_t[i] = climb_t[last]
	count -= 1


func hash_bytes() -> PackedByteArray:
	var b := PackedByteArray()
	b.append_array(PackedInt32Array([count, _next_id, escaped]).to_byte_array())
	b.append_array(group_awake)
	b.append_array(group_alive.to_byte_array())
	b.append_array(type_idx.slice(0, count).to_byte_array())
	b.append_array(ustate.slice(0, count))
	b.append_array(pos.slice(0, count).to_byte_array())
	b.append_array(vel.slice(0, count).to_byte_array())
	b.append_array(hp.slice(0, count).to_byte_array())
	b.append_array(burn_t.slice(0, count).to_byte_array())
	b.append_array(chill_t.slice(0, count).to_byte_array())
	b.append_array(holy_t.slice(0, count).to_byte_array())
	b.append_array(revives.slice(0, count))
	b.append_array(regen_block_t.slice(0, count).to_byte_array())
	b.append_array(target_id.slice(0, count).to_byte_array())
	b.append_array(next_attack_tick.slice(0, count).to_byte_array())
	b.append_array(climb_t.slice(0, count).to_byte_array())
	b.append_array(PackedInt32Array([climbed, bridged]).to_byte_array())
	return b
