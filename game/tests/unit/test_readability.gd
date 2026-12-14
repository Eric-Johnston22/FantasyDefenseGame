extends GutTest
## G11: readability rules (fantasy-theming-readability.md §3). Gate colour code backed by shape,
## team colours kept apart, Burning carried to the crowd shader in COLOR.a.

## Minimum RGB distance between colours that must never be confused.
const MIN_APART: float = 0.3


func _gate(op: GateDef.Op, amount: float = 10.0) -> GateDef:
	var g := GateDef.new()
	g.op = op
	g.amount = amount
	g.unit = load("res://data/units/militia.tres")
	return g


static func _dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func test_gate_kinds() -> void:
	assert_eq(GatePresenter.kind_for(_gate(GateDef.Op.ADD)), GatePresenter.Kind.GAIN)
	assert_eq(GatePresenter.kind_for(_gate(GateDef.Op.MULTIPLY, 2.0)), GatePresenter.Kind.GAIN)
	assert_eq(GatePresenter.kind_for(_gate(GateDef.Op.MULTIPLY, 0.5)), GatePresenter.Kind.LOSS, "x0.5 is a loss")
	assert_eq(GatePresenter.kind_for(_gate(GateDef.Op.SUBTRACT)), GatePresenter.Kind.LOSS)
	assert_eq(GatePresenter.kind_for(_gate(GateDef.Op.PROMOTE)), GatePresenter.Kind.PROMOTE)
	var rune := _gate(GateDef.Op.RUNE)
	rune.rune = load("res://data/runes/fire.tres")
	assert_eq(GatePresenter.kind_for(rune), GatePresenter.Kind.RUNE)
	assert_eq(GatePresenter.tint_for(rune), rune.rune.tint, "rune gates take their element's colour")


func test_gate_colours_are_distinct() -> void:
	var fire: RuneDef = load("res://data/runes/fire.tres")
	var tints: Array[Color] = [GatePresenter.TINT_GAIN, GatePresenter.TINT_LOSS, GatePresenter.TINT_PROMOTE, fire.tint]
	for i in tints.size():
		for j in range(i + 1, tints.size()):
			assert_gt(_dist(tints[i], tints[j]), MIN_APART, "gate colours %d and %d" % [i, j])


func test_every_kind_has_its_own_shape() -> void:
	var gain := GatePresenter.icon_bars(GatePresenter.Kind.GAIN)
	var loss := GatePresenter.icon_bars(GatePresenter.Kind.LOSS)
	assert_eq(gain.size(), 2)
	assert_eq(loss.size(), 2)
	for k in 2:
		assert_eq(loss[k].z, -gain[k].z, "down chevron mirrors the up chevron")
	assert_eq(GatePresenter.icon_bars(GatePresenter.Kind.PROMOTE).size(), 3, "arrow = chevron + shaft")
	assert_eq(GatePresenter.icon_bars(GatePresenter.Kind.RUNE).size(), 1, "diamond glyph")


func test_gate_view_marks_bad_gates_jagged() -> void:
	var sim := GameSim.new(1, load("res://data/runs/greybox_run.tres"))
	var view := GatePresenter.new()
	add_child_autofree(view)
	view.setup(sim)
	var checked: int = 0
	for r in sim.gates.rows.size():
		for side in 2:
			var gi: int = r * 2 + side
			var g := sim.gates.gate(r, side)
			var bad: bool = sim.gates.is_cursed_active(r, side) or GatePresenter.kind_for(g) == GatePresenter.Kind.LOSS
			var portal: MeshInstance3D = view._portals[gi]
			assert_eq(portal.get_instance_shader_parameter("corruption"), 1.0 if bad else 0.0)
			assert_eq(view._icons[gi].get_child_count(), GatePresenter.icon_bars(GatePresenter.kind_for(g)).size())
			if bad:
				checked += 1
	assert_gt(checked, 0, "the greybox run has cursed gates")


func test_team_colours_never_cross() -> void:
	var run_def: RunDef = load("res://data/runs/greybox_run.tres")
	var units := GameSim.collect_unit_types(run_def)
	var enemies := EncounterTrack.collect_enemy_types(run_def)
	enemies.append(load("res://data/enemies/troll_chieftain.tres"))
	for u in units:
		for e in enemies:
			assert_gt(_dist(u.tint, e.tint), MIN_APART, "%s vs %s" % [u.id, e.id])
		assert_true(u.tint.b >= u.tint.r or u.is_hero or u.role == UnitDef.Role.RANGED,
			"%s: the warband is cool (blue/white); hero gold and the ranged role band are the exceptions" % u.id)
	for e in enemies:
		assert_true(e.tint.r >= e.tint.b or e.tint.get_luminance() < 0.5,
			"%s: enemies are warm or dark" % e.id)


func test_burning_goes_to_colour_alpha() -> void:
	var cfg := RunConfig.new()
	var h := Horde.new([load("res://data/enemies/goblin.tres")] as Array[EnemyDef], cfg)
	h.spawn(0, Vector2(0.0, -5.0), 0)
	h.spawn(0, Vector2(1.0, -5.0), 0)
	h.burn_t[1] = 3.0
	var view := CrowdPresenter.new()
	add_child_autofree(view)
	view.setup(h, Horde.DIE_TIME)
	view.update_view(0.0, 1.0)
	var buf: PackedFloat32Array = view._buffers[0]
	assert_eq(buf[15], 1.0, "not burning: alpha 1")
	assert_eq(buf[CrowdPresenter.STRIDE + 15], 0.0, "ablaze: alpha 0")
	h.burn_t[1] = 0.25 # fading out
	view.update_view(0.0, 1.0)
	assert_almost_eq(buf[CrowdPresenter.STRIDE + 15], 0.5, 0.001)


func test_long_gate_words_shrink_to_fit() -> void:
	assert_eq(GatePresenter.big_font_size("+20"), GatePresenter.BIG_FONT)
	assert_eq(GatePresenter.big_font_size("FIRE"), GatePresenter.BIG_FONT)
	var k: int = GatePresenter.big_font_size("KNIGHTS")
	assert_lt(k, GatePresenter.BIG_FONT)
	assert_almost_eq(float(k * 7), float(GatePresenter.BIG_FONT * GatePresenter.BIG_FONT_MAX_CHARS), 7.0, "same width as 5 big letters")
