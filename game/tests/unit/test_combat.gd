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


func test_encounters_spawn_ahead_as_idle_blobs() -> void:
	var sim := GameSim.new(1, load(RUN_PATH) as RunDef)
	assert_eq(sim.horde.count, 0)
	while sim.distance < 31.0: # first encounter is at 120 m, placed 90 m ahead
		sim.step(InputCommand.make(sim.tick, 0))
	var h := sim.horde
	assert_eq(h.count, 20)
	assert_eq(h.group_awake[0], 0, "still idle far ahead")
	for i in h.count:
		assert_between(h.pos[i].y, -128.0, -112.0)
		assert_true(absf(h.pos[i].x) <= sim.config.lane_half_width)
		for j in range(i + 1, h.count):
			assert_gt(h.pos[i].distance_to(h.pos[j]), h.radius[i] + h.radius[j] - 0.01, "blob overlaps")


func test_first_clash_goblins_vs_starting_army() -> void:
	var sim := GameSim.new(1, load(RUN_PATH) as RunDef)
	var min_speed: float = INF
	var cleared: bool = false
	var woke_at: float = -1.0
	while sim.distance < 200.0 and sim.tick < 3000:
		sim.step(InputCommand.make(sim.tick, 0))
		if woke_at < 0.0 and sim.horde.group_awake.size() > 0 and sim.horde.group_awake[0] == 1:
			woke_at = sim.distance
		min_speed = minf(min_speed, sim.run_speed_now())
		for e in sim.events.drain():
			if e["kind"] == &"encounter_cleared" and e["encounter"] == 0:
				cleared = true
	assert_true(cleared, "the first goblin pack should be wiped out")
	assert_gt(sim.combat.enemies_killed, 19)
	# The blob's nearest goblin is ~2 m in front of the encounter point.
	assert_between(woke_at, 120.0 - sim.config.enemy_aggro_range - 3.0, 120.0 - sim.config.enemy_aggro_range + 0.5)
	assert_lt(min_speed, sim.config.run_speed * 0.6, "the run brakes during the clash")
	assert_gt(sim.run_speed_now(), sim.config.run_speed * 0.95, "and recovers afterwards")
	assert_lt(sim.combat.units_lost, 10, "the first pack is a warm-up, not a wipe")
	gut.p("first clash: killed %d, lost %d, min speed %.1f m/s, distance %.0f m at tick %d" % [
		sim.combat.enemies_killed, sim.combat.units_lost, min_speed, sim.distance, sim.tick])


func test_melee_soldiers_charge_nearby_enemies_on_a_leash() -> void:
	var a := _arena([militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	w.snap_to_formation(Vector2.ZERO)
	h.spawn(0, w.pos[0] + Vector2(0.0, -4.0), 0) # 4 m in front of the soldier
	for t in 4: # targeting is time-sliced over 4 ticks
		c.step(t, t * DT, w, h, Vector2.ZERO)
	assert_eq(w.engage[0], 1, "the soldier should go for the goblin in front of it")
	var start: Vector2 = w.pos[0]
	for k in 10:
		w.step(DT, Vector2.ZERO, 0.0)
	assert_lt(w.pos[0].y, start.y - 1.0, "and close on it")
	# The army moves on 12 m: the fight is now too far from the soldier's slot, so it lets go.
	c.step(4, 4 * DT, w, h, Vector2(0.0, -12.0))
	assert_eq(w.engage[0], 0, "leash: back to the formation")


func test_enemies_switch_to_whoever_blocks_them() -> void:
	var hero: UnitDef = load("res://data/units/hero.tres")
	var a := _arena([hero, militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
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
