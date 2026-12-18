extends GutTest
## G14: archers shoot DIRECT arrows (swept hits, lead, overkill spreading), Burning, Fire rune.

const DT: float = GameSim.DT

var archer: UnitDef
var militia: UnitDef
var goblin: EnemyDef
var fire: RuneDef
var cfg: RunConfig


func before_each() -> void:
	archer = load("res://data/units/archer.tres")
	militia = load("res://data/units/militia.tres")
	goblin = load("res://data/enemies/goblin.tres")
	fire = load("res://data/runes/fire.tres")
	cfg = RunConfig.new()


func _arena(units: Array[UnitDef], enemies: Array[EnemyDef]) -> Array:
	return [Warband.new(units, cfg, SeededRng.new(1)), Horde.new(enemies, cfg), CombatSystem.new(cfg)]


func _ticks(a: Array, n: int, runes: Array[RuneDef] = [], start: int = 0) -> void:
	for t in range(start, start + n):
		(a[2] as CombatSystem).step(t, t * DT, a[0], a[1], Vector2.ZERO, runes)


func _rune_set(r: RuneDef) -> Array[RuneDef]:
	var out: Array[RuneDef] = [null, null, null]
	out[r.applies_to_role] = r
	return out


func test_segment_circle_hit_param() -> void:
	assert_almost_eq(Projectiles.segment_circle_t(Vector2(0, 0), Vector2(0, -4), Vector2(0, -2), 1.0), 0.25, 0.001)
	assert_eq(Projectiles.segment_circle_t(Vector2(0, 0), Vector2(0, -4), Vector2(3, -2), 1.0), -1.0, "passes beside")
	assert_eq(Projectiles.segment_circle_t(Vector2(0, 0), Vector2(0, -1), Vector2(0, -3), 1.0), -1.0, "falls short")
	assert_eq(Projectiles.segment_circle_t(Vector2(0, 0), Vector2(0, -1), Vector2(0, 0.2), 1.0), 0.0, "starts inside")


func test_fast_arrows_do_not_tunnel() -> void:
	var a := _arena([archer] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	h.spawn(0, Vector2(0.0, -10.0), 0)
	c.horde_grid.rebuild(Vector2(-8.0, -46.0), h.pos, h.ustate, h.flags, h.count)
	var scratch := PackedInt32Array()
	scratch.resize(32)
	c.projectiles.fire(Vector2.ZERO, Vector2(0.0, -10.0), 90.0, 6.0, RuneDef.Element.NONE, 0.0, 0.0, 0, h.ids[0]) # 3 m per tick
	for k in 10:
		c.projectiles.step(DT, h, c.horde_grid, scratch, c.horde_dq)
	assert_eq(c.horde_dq.count, 1, "one hit, not zero (tunnelling) and not two")
	assert_eq(c.projectiles.count, 0)


func test_archer_kills_from_range_before_contact() -> void:
	var a := _arena([archer] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	h.spawn(0, Vector2(0.0, -10.0), 0) # idle, 10 m away: in range (12 m)
	_ticks(a, 75)
	assert_eq(h.ustate[0], Horde.UState.DYING, "two 6-damage arrows kill an 8 HP goblin")
	assert_eq(c.projectiles.fired, 2)
	assert_eq(w.hp[0], 10.0, "never touched")


func test_out_of_range_archers_hold_fire() -> void:
	var a := _arena([archer] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	(a[0] as Warband).spawn(0, Vector2.ZERO)
	h.spawn(0, Vector2(0.0, -14.0), 0)
	_ticks(a, 60)
	assert_eq(c.projectiles.fired, 0)


func test_arrows_lead_moving_targets() -> void:
	var a := _arena([archer] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	(a[0] as Warband).spawn(0, Vector2.ZERO)
	h.spawn(0, Vector2(-6.0, -9.0), 0)
	h.vel[0] = Vector2(6.0, 0.0) # crossing right, fast
	_ticks(a, 1)
	assert_eq(c.projectiles.fired, 1)
	assert_gt(c.projectiles.vel[0].x / c.projectiles.vel[0].length(), -6.0 / Vector2(-6.0, -9.0).length() + 0.05,
			"aimed ahead of the goblin, not at it")


func test_volleys_spread_instead_of_overkilling() -> void:
	var a := _arena([archer] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	for k in 6:
		w.spawn(0, Vector2(k * 0.6 - 1.5, 0.0))
	for k in 3:
		h.spawn(0, Vector2(k * 1.5 - 1.5, -8.0 - k * 0.5), 0)
	_ticks(a, 4) # every archer gets its first shot off within the first slice
	assert_eq(c.projectiles.fired, 6)
	var aimed := {}
	for k in c.projectiles.count:
		aimed[c.projectiles.target_id[k]] = aimed.get(c.projectiles.target_id[k], 0) + 1
	assert_eq(aimed.size(), 3, "six 6-dmg arrows for three 8 HP goblins: two each, not six at one")


func test_fire_rune_burns_and_refreshes_without_stacking() -> void:
	var a := _arena([archer] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	h.spawn(0, Vector2(0.0, -9.0), 0)
	h.hp[0] = 100.0 # survive to show the burn
	var runes := _rune_set(fire)
	_ticks(a, 20, runes) # first arrow lands (~0.3 s)
	assert_gt(h.burn_t[0], 0.0, "fire arrows set Burning")
	assert_eq(h.burn_dps[0], fire.status_dps)
	assert_eq(c.projectiles.count, 0)
	var hp_after_hit: float = h.hp[0]
	var arrow: float = archer.damage * DamageTable.new().mult(archer.attack_type, goblin.armor_type) # Pierce vs Light (D25)
	assert_almost_eq(hp_after_hit, 100.0 - arrow - fire.status_dps * h.burn_t[0] * 0.0 - (fire.status_duration_s - h.burn_t[0]) * fire.status_dps, 0.2,
			"hit + burn ticks so far")
	_ticks(a, 30, runes, 20) # second arrow refreshes, doesn't stack
	assert_lte(h.burn_t[0], fire.status_duration_s)
	assert_eq(h.burn_dps[0], fire.status_dps)


func test_burning_runs_out_after_its_damage() -> void:
	var a := _arena([archer] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	h.spawn(0, Vector2(0.0, -30.0), 0) # nobody can reach it
	h.hp[0] = 50.0
	c.horde_dq.push(0, h.ids[0], 0.0, RuneDef.Element.FIRE, DamageQueue.SRC_PROJECTILE, 2.0, 4.0)
	_ticks(a, 200)
	assert_almost_eq(h.hp[0], 50.0 - 8.0, 0.1, "Burning 4 s x 2 dmg/s = 8")
	assert_eq(h.burn_t[0], 0.0)
	assert_eq(h.hit_t[0], 0.0, "only the (zero-damage) hit packet flashed, not the DoT ticks")


func test_archers_hit_fliers_melee_cannot() -> void:
	var harpy := goblin.duplicate() as EnemyDef
	harpy.traits = EnemyDef.Trait.FLYING
	var a := _arena([archer] as Array[UnitDef], [harpy] as Array[EnemyDef])
	(a[0] as Warband).spawn(0, Vector2.ZERO)
	(a[1] as Horde).spawn(0, Vector2(0.0, -8.0), 0)
	_ticks(a, 75)
	assert_eq((a[1] as Horde).ustate[0], Horde.UState.DYING)


func test_full_run_with_fire_is_deterministic_and_burns() -> void:
	var run_def: RunDef = load("res://data/runs/greybox_run.tres")
	var hashes: Array[String] = []
	var burned: int = 0
	for k in 2:
		var sim := GameSim.new(11, run_def)
		while sim.distance < 640.0 and sim.tick < 9000:
			sim.step(InputCommand.make(sim.tick, -900 if sim.distance < 470.0 else 900)) # left at row 4 = Fire
			for e in sim.horde.count:
				if sim.horde.burn_t[e] > 0.0:
					burned += 1
		hashes.append(sim.state_hash())
		assert_not_null(sim.runes_by_role[UnitDef.Role.RANGED], "took the Fire gate")
		assert_gt(sim.combat.projectiles.fired, 50)
	assert_eq(hashes[0], hashes[1])
	assert_gt(burned, 0, "enemies burned after the Fire gate")
