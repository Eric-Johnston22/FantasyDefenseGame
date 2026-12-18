extends GutTest
## Combat (G12): encounter spawning, contacts, targeting, melee cadence through the damage queue,
## deaths, the clash brake, hero death, determinism.

const RUN_PATH := "res://data/runs/greybox_run.tres"
const DT: float = GameSim.DT

var militia: UnitDef
var goblin: EnemyDef
var troll: EnemyDef
var cfg: RunConfig


func before_each() -> void:
	militia = load("res://data/units/militia.tres")
	goblin = load("res://data/enemies/goblin.tres")
	troll = load("res://data/enemies/troll.tres")
	cfg = RunConfig.new()


## A bare duel setup: one warband type, a few enemy types, a combat system, no movement.
func _arena(unit_types: Array[UnitDef], enemy_types: Array[EnemyDef]) -> Array:
	var w := Warband.new(unit_types, cfg, SeededRng.new(1))
	var h := Horde.new(enemy_types, cfg)
	return [w, h, CombatSystem.new(cfg)]


func _ticks(c: CombatSystem, w: Warband, h: Horde, n: int, start: int = 0) -> void:
	for t in range(start, start + n):
		c.step(t, t * DT, w, h, Vector2.ZERO)


func test_melee_duel_follows_attack_rates() -> void:
	var a := _arena([militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2(0.0, 0.0))
	h.spawn(0, Vector2(0.0, -1.0), 0)
	h.group_awake[0] = 1
	_ticks(c, w, h, 75) # militia: 4 dmg / 1 s; goblin (8 HP) needs 2 swings
	assert_eq(h.ustate[0], Horde.UState.DYING, "goblin should die to two militia swings")
	assert_eq(c.enemies_killed, 1)
	# The goblin swings 3 dmg once per second while alive (at most 2 swings before dying).
	assert_true(w.hp[0] == 20.0 - 3.0 or w.hp[0] == 20.0 - 6.0, "militia hp %.1f" % w.hp[0])
	assert_gt(w.hit_t[0], 0.0, "hit time recorded for the hit flash")
	_ticks(c, w, h, 10, 75)
	assert_eq(c.enemies_killed, 1, "a dead enemy is never killed twice (overkill dropped)")


func test_out_of_reach_nobody_swings() -> void:
	var a := _arena([militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2(0.0, 0.0))
	h.spawn(0, Vector2(0.0, -4.0), 0) # 4 m apart: reach is ~2 m
	h.group_awake[0] = 1
	_ticks(c, w, h, 90)
	assert_eq(h.hp[0], 8.0)
	assert_eq(w.hp[0], 20.0)


func test_contacts_push_apart_and_heavy_enemies_barely_move() -> void:
	var a := _arena([militia] as Array[UnitDef], [troll] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2(0.0, 0.0))
	h.spawn(0, Vector2(0.0, -0.5), 0) # deep overlap (radii 0.3 + 0.8)
	_ticks(c, w, h, 1)
	var d: float = w.pos[0].distance_to(h.pos[0])
	assert_almost_eq(d, 0.3 + 0.8, 0.01, "overlap resolved")
	assert_gt(w.pos[0].distance_to(Vector2.ZERO), 5.0 * h.pos[0].distance_to(Vector2(0.0, -0.5)),
			"the troll (mass ~7x) should move far less than the militia")


func test_flying_enemies_are_out_of_melee_reach() -> void:
	var harpy := goblin.duplicate() as EnemyDef
	harpy.traits = EnemyDef.Trait.FLYING
	var a := _arena([militia] as Array[UnitDef], [harpy] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2(0.0, 0.0))
	h.spawn(0, Vector2(0.0, -0.3), 0)
	h.group_awake[0] = 1
	_ticks(c, w, h, 90)
	assert_eq(h.hp[0], 8.0, "melee can't hit fliers")
	assert_eq(h.pos[0], Vector2(0.0, -0.3), "fliers skip contact push")


func test_enemies_spread_out_instead_of_stacking() -> void:
	var a := _arena([militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	for k in 10:
		h.spawn(0, Vector2(0.001 * k, -10.0), 0)
	_ticks(c, a[0], h, 20)
	for i in 10:
		for j in range(i + 1, 10):
			assert_gt(h.pos[i].distance_to(h.pos[j]), 0.4, "goblins %d and %d overlap" % [i, j])


func test_waves_appear_in_the_middle_lane_and_march_in() -> void:
	var sim := GameSim.new(1, load(RUN_PATH) as RunDef)
	assert_eq(sim.horde.count, 0)
	while sim.distance < 119.0: # first encounter is at 120 m on the run timeline
		sim.step(InputCommand.make(sim.tick, 0))
	assert_eq(sim.horde.count, 0, "not released yet")
	while sim.distance < 120.0:
		sim.step(InputCommand.make(sim.tick, 0))
	var h := sim.horde
	assert_eq(h.count, 20)
	assert_eq(h.group_awake[0], 0, "still marching, not yet swinging out")
	var ahead: float = sim.config.encounter_spawn_ahead
	var mean_x: float = 0.0
	for i in h.count:
		assert_between(h.pos[i].y, -ahead - 8.0, -ahead + 8.0)
		assert_true(absf(h.pos[i].x) <= sim.config.lane_half_width)
		mean_x += h.pos[i].x / h.count
		for j in range(i + 1, h.count):
			assert_gt(h.pos[i].distance_to(h.pos[j]), h.radius[i] + h.radius[j] - 0.01, "blob overlaps")
	assert_almost_eq(mean_x, 0.0, 1.0, "the wave comes down the middle lane")
	var y0: float = h.pos[0].y
	for k in GameSim.TICK_RATE:
		sim.step(InputCommand.make(sim.tick, 0))
	assert_gt(h.pos[0].y, y0 + 1.0, "the wave marches toward the army")
	assert_almost_eq(absf(h.pos[0].x - h.prev[0].x), 0.0, 0.01, "straight down its lane")


func test_a_wave_swings_out_to_an_army_in_a_gate_lane() -> void:
	var sim := GameSim.new(1, load(RUN_PATH) as RunDef)
	var steer: int = InputCommand.STEER_MAX # hold the right gate lane the whole time
	while sim.distance < 121.0:
		sim.step(InputCommand.make(sim.tick, steer))
	var reached: bool = false
	for k in GameSim.TICK_RATE * 15:
		sim.step(InputCommand.make(sim.tick, steer))
		if sim.combat.enemies_on_army > 0:
			reached = true
			break
	assert_true(reached, "the horde should leave the middle lane and hit the army")
	assert_gt(sim.anchor_x, sim.config.lane_half_width / 3.0, "the army stayed in the right lane")


func test_first_clash_goblins_vs_starting_army() -> void:
	var sim := GameSim.new(1, load(RUN_PATH) as RunDef)
	var cleared: bool = false
	var woke: bool = false
	var max_z: float = 0.0
	while sim.distance < 260.0 and sim.tick < 3000:
		sim.step(InputCommand.make(sim.tick, 0))
		woke = woke or (sim.horde.group_awake.size() > 0 and sim.horde.group_awake[0] == 1)
		max_z = maxf(max_z, absf(sim.anchor_z))
		for e in sim.events.drain():
			if e["kind"] == &"encounter_cleared" and e["encounter"] == 0:
				cleared = true
	assert_true(woke, "the wave should reach the army and attack")
	assert_true(cleared, "the first goblin pack should be wiped out")
	assert_gt(sim.combat.enemies_killed, 19)
	assert_eq(max_z, 0.0, "the army holds its line the whole fight")
	assert_eq(sim.horde.escaped, 0, "no goblin slips past the army")
	assert_lt(sim.combat.units_lost, 10, "the first pack is a warm-up, not a wipe")
	gut.p("first clash: killed %d, lost %d, distance %.0f m at tick %d" % [
		sim.combat.enemies_killed, sim.combat.units_lost, sim.distance, sim.tick])


func test_melee_soldiers_charge_nearby_enemies_on_a_leash() -> void:
	var a := _arena([militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	w.snap_to_formation(Vector2.ZERO)
	h.spawn(0, w.pos[0] + Vector2(0.0, -3.0), 0) # 3 m in front of the soldier (leash 2.5 m)
	for t in 4: # targeting is time-sliced over 4 ticks
		c.step(t, t * DT, w, h, Vector2.ZERO)
	assert_eq(w.engage[0], 1, "the soldier should go for the goblin in front of it")
	var start: Vector2 = w.pos[0]
	for k in 10:
		w.step(DT, Vector2.ZERO, 0.0)
	assert_lt(w.pos[0].y, start.y - 0.8, "and close on it")
	# The army moves on 12 m: the fight is now too far from the soldier's slot, so it lets go.
	c.step(4, 4 * DT, w, h, Vector2(0.0, -12.0))
	assert_eq(w.engage[0], 0, "leash: back to the formation")


func test_enemies_switch_to_whoever_blocks_them() -> void:
	var hero: UnitDef = load("res://data/units/hero.tres")
	var a := _arena([hero, militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	c.hero_gun_on = false # its Pierce bolt one-shots a Light goblin (D25); this is about melee
	w.spawn(0, Vector2(0.0, 0.0)) # hero
	w.spawn(1, Vector2(0.0, -3.0)) # soldier standing between hero and goblin
	h.spawn(0, Vector2(0.0, -4.2), 0)
	h.group_awake[0] = 1
	h.target_idx[0] = 0 # locked on the hero from afar
	h.target_id[0] = w.ids[0]
	for t in 4:
		c.step(t, t * DT, w, h, Vector2.ZERO)
	assert_eq(h.target_id[0], w.ids[1], "the goblin should fight the soldier in its way")


func test_hero_can_fall() -> void:
	var hero: UnitDef = load("res://data/units/hero.tres")
	var a := _arena([hero] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	c.hero_gun_on = false # its Pierce bolt one-shots a Light goblin (D25)
	w.spawn(0, Vector2.ZERO)
	w.hp[0] = 2.0
	h.spawn(0, Vector2(0.0, -0.7), 0)
	h.group_awake[0] = 1
	_ticks(c, w, h, 60)
	assert_true(c.hero_dead)
	assert_eq(c.units_lost, 0, "the hero is not counted as a lost soldier")


func test_combat_is_deterministic() -> void:
	var hashes: Array[String] = []
	for k in 2:
		var sim := GameSim.new(42, load(RUN_PATH) as RunDef)
		while sim.distance < 300.0 and sim.tick < 4000:
			sim.step(InputCommand.make(sim.tick, roundi(sin(sim.tick * 0.02) * 700.0)))
		hashes.append(sim.state_hash())
	assert_eq(hashes[0], hashes[1])
