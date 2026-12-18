extends GutTest
## Greybox content (G06): every .tres loads, the run validates, and the numbers match the
## tuning tables in docs/production/greybox-plan.md. If you retune on purpose, update both.

const RUN_PATH := "res://data/runs/greybox_run.tres"

var run: RunDef


func before_each() -> void:
	run = load(RUN_PATH) as RunDef


func _all_tres(dir_path: String, out: PackedStringArray) -> PackedStringArray:
	for f in DirAccess.get_files_at(dir_path):
		if f.ends_with(".tres"):
			out.append(dir_path.path_join(f))
	for d in DirAccess.get_directories_at(dir_path):
		_all_tres(dir_path.path_join(d), out)
	return out


func _unit(id: StringName) -> UnitDef:
	for u: UnitDef in run.starting_units:
		if u.id == id:
			return u
	return null


func _counts(seg: SegmentDef) -> Dictionary:
	var c := {}
	for enc in seg.encounters:
		for g in enc.groups:
			c[g.enemy.id] = int(c.get(g.enemy.id, 0)) + g.count
	return c


func test_every_tres_under_data_loads() -> void:
	var files := _all_tres("res://data", PackedStringArray())
	assert_gt(files.size(), 15)
	for f in files:
		assert_not_null(load(f), "failed to load " + f)


func test_greybox_run_is_valid() -> void:
	assert_not_null(run)
	assert_eq(run.validate(), PackedStringArray())


func test_starting_army() -> void:
	assert_eq(run.starting_units.size(), 2)
	assert_eq(run.starting_units[_unit(&"militia")], 10)
	assert_eq(run.starting_units[_unit(&"archer")], 4)
	assert_eq(run.hero.id, &"hero")


func test_unit_stats_match_tuning_table() -> void:
	var m := _unit(&"militia")
	var a := _unit(&"archer")
	var k := m.promotes_to
	assert_eq([m.max_hp, m.damage, m.attack_range, m.row], [20, 4, 1.5, UnitDef.Row.FRONT])
	assert_eq([a.max_hp, a.damage, a.attack_range, a.row, a.role], [10, 5, 12.0, UnitDef.Row.MID, UnitDef.Role.RANGED])
	assert_eq(a.attack_type, DamageTable.Attack.PIERCE, "re-based to 5 for Pierce: 7.5 on a Light goblin (D25)")
	assert_eq([k.id, k.max_hp, k.damage], [&"knight", 90, 14])
	assert_eq(m.promote_ratio, 3)
	assert_eq([run.hero.max_hp, run.hero.damage, run.hero.attack_range], [300, 20, 3.0])


func test_enemy_rules_match_tuning_table() -> void:
	var troll: EnemyDef = load("res://data/enemies/troll.tres")
	var skel: EnemyDef = load("res://data/enemies/skeleton.tres")
	assert_true(troll.has_trait(EnemyDef.Trait.REGEN))
	assert_eq([troll.max_hp, troll.regen_per_sec, troll.regen_suppress_s, troll.cleave_targets], [300, 5.0, 4.0, 3], "balance pass D27")
	assert_true(skel.has_trait(EnemyDef.Trait.REASSEMBLE))
	assert_eq([skel.reassemble_delay_s, skel.reassemble_chance, skel.reassemble_max], [2.0, 0.4, 1], "balance pass D27")
	assert_has(troll.countered_by, RuneDef.Element.FIRE)
	assert_has(skel.countered_by, RuneDef.Element.HOLY, "Holy keeps the dead down (D25)")
	assert_eq([run.boss.max_hp, run.boss.regen_per_sec], [13500, 65.0])


func test_encounter_counts_match_tuning_table() -> void:
	assert_eq(_counts(run.segments[0]), {&"goblin": 45})
	assert_eq(_counts(run.segments[1]), {&"skeleton": 20, &"goblin": 15, &"troll": 1})
	assert_eq(_counts(run.segments[2]), {&"goblin": 40, &"skeleton": 10, &"troll": 4})


func test_gate_rows_read_like_the_table() -> void:
	var got: Array[String] = []
	for s in run.segments:
		for r in s.gate_rows:
			got.append("%s | %s%s" % [r.left.display_text(), r.right.display_text(), " (trap)" if r.is_trap else ""])
	assert_eq(got, [
		"+10 Militia | +5 Archers",
		"x2 | +20 Militia (trap)",
		"-8 | +6 Archers",
		"Fire Arrows | +20 Militia (trap)",
		"Militia -> Knights | x2 Archers",
		"-12 | +12 Militia",
		"Fire Arrows | +30 Militia (trap)",
		"x1.5 | +30 Militia",
		"x2 Militia | x1.5 Archers (trap)",
	] as Array[String])


func test_cursed_gates_flip_to_a_reward() -> void:
	var g: GateDef = run.segments[0].gate_rows[2].left
	assert_true(g.cursed)
	assert_eq(g.display_text(), "-8")
	assert_eq(g.flip_to.display_text(), "+8 Militia")
	assert_eq(run.segments[1].gate_rows[2].left.display_text(), "-12")


func test_shared_defs_are_one_object() -> void:
	# Segments link the unit files instead of embedding copies, so a retune applies everywhere.
	var seg_militia: UnitDef = run.segments[0].gate_rows[0].left.unit
	assert_same(seg_militia, _unit(&"militia"))
	assert_same(seg_militia, load("res://data/units/militia.tres"))


func test_boons_and_ability() -> void:
	assert_eq(run.boon_pool.size(), 6)
	assert_eq(run.boon_after_segment, 2)
	var meteor := run.hero_ability
	assert_eq([meteor.cooldown_s, meteor.radius_m, meteor.range_ahead_m, meteor.damage], [20.0, 6.0, 15.0, 60])
	assert_between(meteor.auto_cast_efficiency, 0.75, 0.9)
	assert_eq(meteor.applies_rune.element, RuneDef.Element.FIRE)


func test_pacing_fits_segment_length() -> void:
	for s in run.segments:
		assert_eq(s.length_m, 400.0)
		assert_eq(s.gate_rows.size(), 3)
		assert_eq(s.encounters.size(), 2)
	assert_eq(run.config.run_speed, 8.0)


# --- validator catches broken data ---

func _broken() -> RunDef:
	# DEEP_DUPLICATE_ALL also copies the linked .tres files, so edits never touch the cached originals.
	return run.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as RunDef


func _expect_error(r: RunDef, fragment: String) -> void:
	var errs := r.validate()
	assert_true(" / ".join(errs).contains(fragment), "expected '%s' in: %s" % [fragment, errs])


func test_validator_missing_boss_and_hero() -> void:
	var r := _broken()
	r.boss = null
	r.hero = null
	_expect_error(r, "boss missing")
	_expect_error(r, "hero missing")


func test_validator_multiplier_cap() -> void:
	var r := _broken()
	r.segments[0].gate_rows[1].left.amount = 3.0
	_expect_error(r, "MULTIPLY must be in (1, 2]")
	assert_eq(run.segments[0].gate_rows[1].left.amount, 2.0, "the cached original must be untouched")
	assert_eq((load("res://data/segments/seg1.tres") as SegmentDef).gate_rows[1].left.amount, 2.0)


func test_validator_two_all_unit_multiplier_rows() -> void:
	var r := _broken()
	var g := GateDef.new()
	g.op = GateDef.Op.MULTIPLY
	g.amount = 2.0
	r.segments[0].gate_rows[2].right = g # row 2 already has an all-unit x2
	_expect_error(r, "two all-unit multiplier rows")


func test_validator_promote_and_cursed_rules() -> void:
	var r := _broken()
	r.segments[1].gate_rows[1].left.unit = r.segments[1].gate_rows[1].right.unit # archers don't promote
	r.segments[0].gate_rows[2].left.flip_to = null
	_expect_error(r, "PROMOTE gate needs")
	_expect_error(r, "cursed gate needs")


func test_validator_ordering_and_bounds() -> void:
	var r := _broken()
	r.segments[2].gate_rows[2].at_m = 10.0
	r.segments[2].encounters[1].at_m = 999.0
	_expect_error(r, "increasing distance")
	_expect_error(r, "past the segment end")


func test_validator_boon_pool() -> void:
	var r := _broken()
	r.boon_pool.resize(2)
	_expect_error(r, "boon pool")
