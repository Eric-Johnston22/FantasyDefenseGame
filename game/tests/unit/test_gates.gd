extends GutTest
## Gates (G10): layout, crossing by the hero's lane, every gate kind, events, replay; growth by
## the hero's bolts and cursed gates shot clean.

const RUN_PATH := "res://data/runs/greybox_run.tres"
const LEFT := InputCommand.STEER_MAX * -1
const RIGHT := InputCommand.STEER_MAX

var run_def: RunDef
var sim: GameSim


func before_each() -> void:
	# Gate maths only: a copy of the run without encounters, so fight losses don't blur the counts.
	run_def = (load(RUN_PATH) as RunDef).duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as RunDef
	for s in run_def.segments:
		s.encounters.clear()
	# Gate maths only: the hero's gun is off unless a test turns it on (_with_gun).
	run_def.hero = run_def.hero.duplicate() as UnitDef
	run_def.hero.gun_shots_per_sec = 0.0
	sim = GameSim.new(1, run_def)


func _with_gun() -> void:
	run_def.hero.gun_shots_per_sec = 5.0
	sim = GameSim.new(1, run_def)


func _t(id: StringName) -> int:
	for i in sim.warband.types.size():
		if sim.warband.types[i].id == id:
			return i
	return -1


## Runs until the sim has passed `dist` metres, holding `steer`.
func _run_to(dist: float, steer: int) -> void:
	while sim.distance < dist:
		sim.step(InputCommand.make(sim.tick, steer))


func _passed(kind: StringName = &"gate_passed") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in sim.events.drain():
		if e["kind"] == kind:
			out.append(e)
	return out


func test_rows_are_laid_end_to_end() -> void:
	var gt := sim.gates
	assert_eq(gt.rows.size(), 9)
	assert_eq(gt.row_dist, PackedFloat32Array([60, 190, 320, 460, 590, 720, 860, 990, 1120]))
	assert_eq(gt.segment_start, PackedFloat32Array([0, 400, 800, 1200]))
	assert_eq([gt.segment_at(10.0), gt.segment_at(400.0), gt.segment_at(1199.0), gt.segment_at(5000.0)], [0, 1, 2, 2])


func test_hero_lane_picks_the_gate() -> void:
	_run_to(61.0, LEFT) # +10 Militia | +5 Archers
	assert_eq(sim.gates.chosen[0], GateTrack.LEFT)
	assert_eq(sim.warband.count_of(_t(&"militia")), 20)
	var other := GameSim.new(1, run_def)
	sim = other
	_run_to(61.0, RIGHT)
	assert_eq(sim.gates.chosen[0], GateTrack.RIGHT)
	assert_eq(sim.warband.count_of(_t(&"archer")), 9)


func test_a_gate_applies_once() -> void:
	_run_to(61.0, LEFT)
	var army: int = sim.warband.army_count()
	_run_to(150.0, LEFT)
	assert_eq(sim.warband.army_count(), army)
	assert_eq(_passed().size(), 1)


func test_multiplier_row_doubles_the_army() -> void:
	_run_to(61.0, LEFT)   # 24 units
	_run_to(191.0, LEFT)  # x2 whole army (the trap pair's multiplier)
	assert_eq(sim.warband.army_count(), 48)
	assert_eq(sim.warband.count_of(_t(&"hero")), 1, "the hero is never multiplied")


func test_gate_passed_event() -> void:
	_run_to(61.0, RIGHT)
	var ev := _passed()
	assert_eq(ev.size(), 1)
	assert_eq(ev[0]["row"], 0)
	assert_eq(ev[0]["side"], GateTrack.RIGHT)
	assert_eq(ev[0]["label"], "+5 Archers")
	assert_eq([ev[0]["army_before"], ev[0]["army_after"]], [14, 19])


func test_every_gate_kind() -> void:
	var g := GateDef.new()
	g.op = GateDef.Op.SUBTRACT
	g.amount = 3
	sim.apply_gate(g)
	assert_eq(sim.warband.army_count(), 11)
	g.op = GateDef.Op.MULTIPLY
	g.unit = sim.warband.types[_t(&"archer")]
	g.amount = 1.5 # the -3 took the newest units (3 of the 4 archers): 1 archer x1.5 rounds to 2
	sim.apply_gate(g)
	assert_eq(sim.warband.count_of(_t(&"archer")), 2)
	g.op = GateDef.Op.PROMOTE
	g.unit = sim.warband.types[_t(&"militia")] # 10 militia -> 3 knights + 1 militia
	sim.apply_gate(g)
	assert_eq([sim.warband.count_of(_t(&"knight")), sim.warband.count_of(_t(&"militia"))], [3, 1])
	assert_null(sim.runes_by_role[UnitDef.Role.RANGED])
	sim.apply_gate(run_def.segments[1].gate_rows[0].left) # +Fire to arrows
	assert_eq(sim.runes_by_role[UnitDef.Role.RANGED].id, &"fire")
	assert_null(sim.runes_by_role[UnitDef.Role.MELEE])


func test_cursed_gate_nobody_shoots_takes_units() -> void:
	_run_to(61.0, LEFT)   # +10 militia
	_run_to(191.0, RIGHT) # +20 militia
	var before: int = sim.warband.army_count()
	_run_to(321.0, LEFT)  # into the cursed -8, gun off
	assert_eq(sim.gates.flipped[2 * 2 + GateTrack.LEFT], 0)
	assert_eq(sim.warband.army_count(), before - 8)


func test_hero_bolts_grow_a_gate_up_to_its_cap() -> void:
	_with_gun()
	_run_to(61.0, LEFT) # +10 Militia, shot the whole way in
	var grew := _passed(&"gate_grew")
	assert_eq(sim.gates.points[0 * 2 + GateTrack.LEFT], 10, "+10 grows by at most max(5, 10 x 1.0)")
	assert_eq(sim.warband.count_of(_t(&"militia")), 10 + 20, "+20 Militia applied")
	assert_eq(grew.size(), 10)
	assert_eq(sim.gates.points[0 * 2 + GateTrack.RIGHT], 0, "the other lane wasn't shot")


func test_growth_needs_hits_per_point_bolts() -> void:
	_with_gun()
	_run_to(40.0, LEFT)
	var gi: int = 0 * 2 + GateTrack.LEFT
	assert_gt(sim.gates.hits[gi], 0)
	assert_eq(sim.gates.points[gi], sim.gates.hits[gi] / sim.config.gate_hits_per_point)
	assert_eq(sim.gates.gate(0, GateTrack.LEFT).display_text(), "+%d Militia" % (10 + sim.gates.points[gi]))
	assert_eq(run_def.segments[0].gate_rows[0].left.display_text(), "+10 Militia", "the data is never changed")


func test_middle_lane_grows_nothing() -> void:
	_with_gun()
	_run_to(61.0, 0)
	assert_eq(sim.gates.chosen[0], GateTrack.MISSED)
	assert_eq(sim.gates.hits[0] + sim.gates.hits[1], 0)


func test_multiply_gates_dont_grow() -> void:
	_with_gun()
	_run_to(191.0, LEFT) # row 2 left is x2
	assert_eq(sim.gates.gate(1, GateTrack.LEFT).op, GateDef.Op.MULTIPLY)
	assert_eq(sim.gates.points[1 * 2 + GateTrack.LEFT], 0)


func test_shooting_a_cursed_gate_cleanses_it() -> void:
	_with_gun()
	_run_to(321.0, LEFT)
	var flips := _passed(&"gate_flipped")
	assert_eq(flips.size(), 1)
	assert_eq(sim.gates.flipped[2 * 2 + GateTrack.LEFT], 1)
	var g := sim.gates.gate(2, GateTrack.LEFT)
	assert_eq(g.op, GateDef.Op.ADD, "-8 climbed to 0 and became the +8 Militia reward")
	assert_gte(g.amount, 8.0, "and kept growing after the flip")


func test_only_the_gate_in_the_heros_lane_is_shot() -> void:
	_with_gun()
	_run_to(321.0, RIGHT) # never in the cursed lane
	assert_eq(sim.gates.hits[2 * 2 + GateTrack.LEFT], 0)
	assert_eq(sim.gates.flipped[2 * 2 + GateTrack.LEFT], 0)


func test_replay_through_gates_matches() -> void:
	var live := SimDriver.new()
	add_child_autofree(live)
	live.set_process(false)
	live.start(9, run_def)
	var f: int = 0
	while live.sim.distance < 500.0:
		live.set_steer(-1.0 if (f / 150) % 2 == 0 else 0.8)
		live.advance(1.0 / 60.0)
		f += 1
	var replay := SimDriver.new()
	add_child_autofree(replay)
	replay.set_process(false)
	replay.start_playback(CommandLog.from_dict(live.recording.to_dict()), run_def)
	while not replay.paused:
		replay.advance(1.0 / 30.0)
	assert_eq(replay.sim.gates.chosen, live.sim.gates.chosen)
	assert_eq(replay.sim.warband.army_count(), live.sim.warband.army_count())
	assert_eq(replay.sim.state_hash(), live.sim.state_hash())


func test_label_parts_are_short_and_readable() -> void:
	var got: Array[String] = []
	for s in run_def.segments:
		for r in s.gate_rows:
			for g: GateDef in [r.left, r.right]:
				var p := GatePresenter.label_parts(g)
				assert_lt(p[0].length(), 9, "number line too long: " + p[0])
				got.append(" ".join(p))
	assert_eq(got.slice(0, 8), ["+10 Militia", "+5 Archers", "x2 whole army", "+20 Militia",
			"-8 whole army", "+6 Archers", "FIRE Fire Arrows", "+20 Militia"] as Array[String])
	assert_has(got, "KNIGHTS 3 Militia -> 1")


func test_presenter_builds_every_row() -> void:
	var p := GatePresenter.new()
	add_child_autofree(p)
	p.setup(sim)
	assert_eq(p.get_child_count(), 9)
	p.update_view(0.0, 0.016)
	assert_true((p.get_child(0) as Node3D).visible, "first row (60 m) is in view")
	assert_false((p.get_child(8) as Node3D).visible, "last row (1120 m) is not")
