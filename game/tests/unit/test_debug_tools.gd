extends GutTest
## G09: debug tools. Sim-side hooks (spawn, jump, clear, god mode), SimDriver single-step and
## timing, the console's commands and the overlay text.

var run_def: RunDef


func before_each() -> void:
	run_def = load("res://data/runs/greybox_run.tres")


func _driver() -> SimDriver:
	var d := SimDriver.new()
	add_child_autofree(d)
	d.start(5, run_def, false)
	return d


func _console(d: SimDriver) -> DebugConsole:
	var c := DebugConsole.new()
	c.driver = d
	add_child_autofree(c)
	return c


func test_spawn_puts_a_blob_ahead_without_touching_gameplay_rng() -> void:
	var sim := GameSim.new(5, run_def)
	var rng_before: int = sim.spawn_rng.state
	var before: int = sim.horde.count
	assert_eq(sim.debug_spawn(&"troll", 3, 25.0), 3)
	assert_eq(sim.horde.count, before + 3)
	for i in range(before, sim.horde.count):
		assert_eq(sim.horde.types[sim.horde.type_idx[i]].id, &"troll")
		assert_almost_eq(sim.horde.pos[i].y, sim.anchor_z - 25.0, 4.0, "about 25 m ahead")
	assert_eq(sim.spawn_rng.state, rng_before, "debug spawns don't shift the seeded encounters")
	assert_true(sim.debug_used)
	assert_eq(sim.debug_spawn(&"dragon", 3), 0, "unknown type: nothing")


func test_spawned_enemies_fight_and_their_group_clears() -> void:
	var sim := GameSim.new(5, run_def)
	sim.debug_spawn(&"goblin", 4, 20.0)
	var cleared: bool = false
	while sim.tick < 300 and not cleared:
		sim.step(InputCommand.make(sim.tick, 0))
		for e in sim.events.drain():
			if e["kind"] == &"encounter_cleared":
				cleared = true
	assert_true(cleared, "the army kills a debug blob like any encounter")


func test_jump_to_segment_skips_gates_and_encounters() -> void:
	var sim := GameSim.new(5, run_def)
	for k in 30:
		sim.step(InputCommand.make(sim.tick, 0))
	var army: int = sim.warband.army_count()
	var hero_offset: float = sim.warband.pos[0].y - sim.anchor_z
	assert_true(sim.debug_jump_to_segment(1))
	assert_eq(sim.distance, float(sim.gates.segment_start[1]))
	assert_almost_eq(sim.anchor_z, 0.0, 0.0001, "the army stays at its keep")
	assert_almost_eq(sim.warband.pos[0].y - sim.anchor_z, hero_offset, 0.01, "the formation is untouched")
	assert_eq(sim.warband.army_count(), army, "skipped gates are not applied")
	assert_gt(sim.gates.row_dist[sim.gates.next_row], sim.distance, "next gate row is ahead")
	assert_eq(sim.horde.count, 0, "segment 1 enemies are gone; segment 2's first encounter is still beyond spawn range")
	assert_false(sim.debug_jump_to_segment(0), "forward only")
	assert_false(sim.debug_jump_to_segment(9))
	for k in 900: # it keeps running: crosses segment 2's first gate row
		sim.step(InputCommand.make(sim.tick, 900))
	assert_gt(sim.gates.next_row, 3)


func test_clear_kills_everything() -> void:
	var sim := GameSim.new(5, run_def)
	sim.debug_spawn(&"goblin", 6)
	var n: int = sim.horde.count
	assert_eq(sim.debug_clear_enemies(), n)
	assert_eq(sim.horde.alive_count(), 0)
	assert_eq(sim.combat.enemies_killed, n)


func test_god_mode_army_loses_no_hp() -> void:
	var sim := GameSim.new(5, run_def)
	sim.combat.god_mode = true
	sim.debug_spawn(&"troll", 4, 10.0)
	for k in 400:
		sim.step(InputCommand.make(sim.tick, 0))
	assert_eq(sim.combat.units_lost, 0)
	assert_false(sim.combat.hero_dead)


func test_step_once_runs_one_tick_while_paused() -> void:
	var d := _driver()
	d.paused = true
	assert_eq(d.advance(1.0), 0)
	assert_true(d.step_once())
	assert_true(d.step_once())
	assert_eq(d.sim.tick, 2)
	var t: Vector3 = d.take_timing()
	assert_eq(int(t.z), 2, "two timed ticks")
	assert_true(t.x >= 0.0 and t.y >= t.x)
	assert_eq(int(d.take_timing().z), 0, "reset after reading")


func test_console_commands() -> void:
	var d := _driver()
	var c := _console(d)
	assert_string_contains(c.execute("help"), "spawn")
	assert_string_contains(c.execute("nope"), "unknown")
	c.execute("ts 4")
	assert_eq(d.time_scale, 4.0)
	c.execute("ts 99")
	assert_eq(d.time_scale, 16.0, "clamped")
	c.execute("step 3")
	assert_true(d.paused)
	assert_eq(d.sim.tick, 3)
	c.execute("god")
	assert_true(d.sim.combat.god_mode)
	var army: int = d.sim.warband.army_count()
	c.execute("army militia 10")
	assert_eq(d.sim.warband.army_count(), army + 10)
	c.execute("army militia -4")
	assert_eq(d.sim.warband.army_count(), army + 6)
	assert_string_contains(c.execute("army dragon"), "no unit")
	assert_string_contains(c.execute("spawn skeleton 5"), "spawned 5")
	c.execute("rune fire")
	assert_not_null(d.sim.runes_by_role[UnitDef.Role.RANGED])
	c.execute("rune off")
	assert_null(d.sim.runes_by_role[UnitDef.Role.RANGED])
	assert_string_contains(c.execute("jump 3"), "segment 3")
	assert_eq(d.sim.gates.segment_at(d.sim.distance), 2)
	assert_string_contains(c.execute("jump 1"), "can't")
	assert_string_contains(c.execute("clear"), "killed")
	assert_true(d.sim.debug_used)


func test_console_open_close_emits_toggled() -> void:
	var c := _console(_driver())
	watch_signals(c)
	c.set_open(true)
	assert_true(c.is_open())
	c.set_open(false)
	assert_signal_emit_count(c, "toggled", 2)


func test_overlay_text() -> void:
	var d := _driver()
	var o := DebugOverlay.new()
	o.driver = d
	add_child_autofree(o)
	d.advance(0.1)
	o.refresh()
	assert_string_contains(o.text, "sim ")
	assert_string_contains(o.text, "seed 5")
	assert_string_contains(o.text, "units ")
	assert_false(o.text.contains("DEBUG USED"))
	d.sim.debug_spawn(&"goblin", 2)
	o.refresh()
	assert_string_contains(o.text, "DEBUG USED")
