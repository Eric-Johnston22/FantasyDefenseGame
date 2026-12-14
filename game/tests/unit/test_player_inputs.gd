extends GutTest
## Player inputs beyond steering: the hero's gun (auto-fire bolts down its lane), Brace (held:
## the melee line locks shields) and Charge (tapped: strike + knockback, then a cooldown), and
## that both are recorded for replays.

const RUN_PATH := "res://data/runs/greybox_run.tres"
const DT: float = GameSim.DT

var militia: UnitDef
var hero: UnitDef
var goblin: EnemyDef
var troll: EnemyDef
var cfg: RunConfig


func before_each() -> void:
	militia = load("res://data/units/militia.tres")
	hero = load("res://data/units/hero.tres")
	goblin = load("res://data/enemies/goblin.tres")
	troll = load("res://data/enemies/troll.tres")
	cfg = RunConfig.new()


func _arena(unit_types: Array[UnitDef], enemy_types: Array[EnemyDef]) -> Array:
	var w := Warband.new(unit_types, cfg, SeededRng.new(1))
	var h := Horde.new(enemy_types, cfg)
	return [w, h, CombatSystem.new(cfg)]


func _ticks(c: CombatSystem, w: Warband, h: Horde, n: int, start: int = 0) -> void:
	for t in range(start, start + n):
		c.step(t, t * DT, w, h, Vector2.ZERO)


# --- Hero gun ------------------------------------------------------------------------------------

func test_hero_fires_bolts_straight_ahead_at_its_rate() -> void:
	var a := _arena([hero] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2(-6.0, 0.0))
	_ticks(c, w, a[1], GameSim.TICK_RATE) # one second
	assert_eq(c.projectiles.fired, int(hero.gun_shots_per_sec))
	for i in c.projectiles.count:
		assert_eq(c.projectiles.kind[i], Projectiles.KIND_BOLT)
		assert_almost_eq(c.projectiles.vel[i].x, 0.0, 0.0001, "straight down the hero's lane")
		assert_lt(c.projectiles.vel[i].y, 0.0)


func test_bolts_hit_the_first_enemy_in_the_lane() -> void:
	var a := _arena([hero] as Array[UnitDef], [troll] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	h.spawn(0, Vector2(0.0, -12.0), 0) # asleep, standing in the hero's line of fire
	h.spawn(0, Vector2(4.0, -12.0), 0) # off to the side
	_ticks(c, w, h, GameSim.TICK_RATE)
	assert_lt(h.hp[0], float(troll.max_hp), "the troll in the lane is hit")
	assert_eq(h.hp[1], float(troll.max_hp), "bolts don't curve")


func test_a_dead_hero_stops_shooting() -> void:
	var a := _arena([hero] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	w.kill(0)
	_ticks(c, w, a[1], GameSim.TICK_RATE)
	assert_eq(c.projectiles.fired, 0)


# --- Brace ---------------------------------------------------------------------------------------

func _militia_hp_after_goblin_hits(braced: bool) -> float:
	var a := _arena([militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	h.spawn(0, Vector2(0.0, -0.75), 0)
	h.group_awake[0] = 1
	h.hp[0] = 99999.0 # a goblin that won't die, so both runs take the same swings
	c.brace = braced
	_ticks(c, w, h, GameSim.TICK_RATE * 2)
	return w.hp[0]


func test_brace_halves_damage_taken() -> void:
	var open_lost: float = militia.max_hp - _militia_hp_after_goblin_hits(false)
	var braced_lost: float = militia.max_hp - _militia_hp_after_goblin_hits(true)
	assert_gt(open_lost, 0.0)
	assert_almost_eq(braced_lost, open_lost * cfg.brace_damage_taken, 0.001)


func test_brace_halves_damage_dealt_and_holds_the_line() -> void:
	var a := _arena([militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	w.snap_to_formation(Vector2.ZERO)
	h.spawn(0, w.pos[0] + Vector2(0.0, -1.2), 0)
	h.hp[0] = 99999.0 # never dies, never regenerates
	c.brace = true
	_ticks(c, w, h, GameSim.TICK_RATE + 1)
	assert_eq(w.engage[0], 0, "braced soldiers don't step out of their slots")
	var lost: float = 99999.0 - h.hp[0]
	assert_gt(lost, 0.0)
	assert_almost_eq(fmod(lost, militia.damage * cfg.brace_damage_dealt), 0.0, 0.001, "half-strength swings")
	assert_lt(lost, militia.damage * 2.0 + 0.001)


# --- Charge --------------------------------------------------------------------------------------

func test_charge_strikes_and_knocks_back_what_the_line_reaches() -> void:
	var a := _arena([militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	h.spawn(0, Vector2(0.0, -2.0), 0)  # within reach
	h.spawn(0, Vector2(0.0, -12.0), 0) # far away
	h.hp[0] = 99999.0
	c.charge_requested = true
	_ticks(c, w, h, 1)
	assert_eq(c.charges, 1)
	assert_eq(c.last_charge_hits, 1)
	assert_almost_eq(99999.0 - h.hp[0], militia.damage * cfg.charge_damage_mult, 0.001)
	assert_lt(h.vel[0].y, -1.0, "knocked back away from the soldier")
	assert_eq(h.vel[1], Vector2.ZERO, "out of reach")
	assert_almost_eq(c.charge_cooldown, cfg.charge_cooldown_s - 0.0, DT + 0.0001)


func test_charge_has_a_cooldown_and_a_lunge() -> void:
	var a := _arena([militia] as Array[UnitDef], [goblin] as Array[EnemyDef])
	var w: Warband = a[0]
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	w.spawn(0, Vector2.ZERO)
	w.snap_to_formation(Vector2.ZERO)
	c.charge_requested = true
	_ticks(c, w, h, 1)
	assert_eq(c.last_charge_hits, 0, "charging at nothing still spends it")
	assert_eq(w.engage[0], 1, "the line lunges")
	assert_almost_eq(w.engage_pos[0].y, w.slot[0].y - cfg.charge_lunge_m, 0.001)
	c.charge_requested = true
	_ticks(c, w, h, 1, 1)
	assert_eq(c.charges, 1, "still cooling down")
	_ticks(c, w, h, roundi(cfg.charge_cooldown_s * GameSim.TICK_RATE), 2)
	assert_eq(w.engage[0], 0, "back in the slot")
	c.charge_requested = true
	_ticks(c, w, h, 1, 400)
	assert_eq(c.charges, 2)


func test_charge_button_through_the_sim_and_its_event() -> void:
	var sim := GameSim.new(1, load(RUN_PATH) as RunDef)
	sim.step(InputCommand.make(0, 0, InputCommand.ABILITY_CHARGE))
	var charges := sim.events.drain().filter(func(e: Dictionary) -> bool: return e["kind"] == &"charge")
	assert_eq(charges.size(), 1)
	assert_eq(sim.combat.charges, 1)
	sim.step(InputCommand.make(1, 0, InputCommand.ABILITY_CHARGE, 1))
	assert_eq(sim.combat.charges, 1, "cooldown")
	assert_true(sim.combat.brace, "brace comes from the command")


# --- Input and replay ----------------------------------------------------------------------------

func test_brace_is_encoded_and_old_commands_still_decode() -> void:
	var c := InputCommand.make(7, -300, InputCommand.ABILITY_CHARGE, 1)
	var back := InputCommand.decode(c.encode())
	assert_eq([back.tick, back.steer_x, back.ability_id, back.brace], [7, -300, InputCommand.ABILITY_CHARGE, 1])
	var old := InputCommand.decode(PackedInt32Array([3, 10, -1]))
	assert_eq(old.brace, 0)


func test_replay_with_brace_and_charge_matches() -> void:
	var run_def := load(RUN_PATH) as RunDef
	var log_ := CommandLog.new(9)
	var live := GameSim.new(9, run_def)
	for t in 900:
		var cmd := InputCommand.make(t, 1000 if t < 450 else -1000,
			InputCommand.ABILITY_CHARGE if t % 200 == 199 else InputCommand.NO_ABILITY, 1 if (t / 100) % 2 == 1 else 0)
		log_.record(cmd)
		live.step(cmd)
	var restored := CommandLog.from_dict(JSON.parse_string(JSON.stringify(log_.to_dict())))
	var replay := GameSim.new(9, run_def)
	var into := InputCommand.new()
	for t in restored.length():
		replay.step(restored.command_at(t, into))
	assert_gt(live.combat.charges, 0)
	assert_eq(replay.state_hash(), live.state_hash())
