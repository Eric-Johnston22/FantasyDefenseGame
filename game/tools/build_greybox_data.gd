extends SceneTree
## ONE-TIME BOOTSTRAP: writes the greybox .tres content from the tuning tables in
## docs/production/greybox-plan.md. After that the .tres files are the source of truth
## (edit them in the Inspector); this script refuses to overwrite them unless --force.
##
##   Godot_console.exe --headless --path game --script res://tools/build_greybox_data.gd [-- --force]

const OUT := "res://data/"
var _force := false
var _written := 0
var _skipped := 0


func _init() -> void:
	_force = "--force" in OS.get_cmdline_user_args()
	_build()
	print("build_greybox_data: wrote %d, skipped %d existing (use -- --force to overwrite)" % [_written, _skipped])
	quit()


func _save(res: Resource, path: String) -> Resource:
	var full := OUT + path
	if FileAccess.file_exists(full) and not _force:
		_skipped += 1
		return load(full) # keep hand edits; later resources reference the file on disk
	DirAccess.make_dir_recursive_absolute(full.get_base_dir())
	res.take_over_path(full) # later resources then reference this file instead of embedding a copy
	var err := ResourceSaver.save(res, full)
	assert(err == OK, "could not save %s: %s" % [full, error_string(err)])
	_written += 1
	return res


func _unit(id: String, name: String, role: UnitDef.Role, row: UnitDef.Row, hp: int, dmg: int, rate: float,
		range_m: float, radius: float, tint: Color) -> UnitDef:
	var u := UnitDef.new()
	u.id = StringName(id)
	u.display_name = name
	u.role = role
	u.row = row
	u.max_hp = hp
	u.damage = dmg
	u.attacks_per_sec = rate
	u.attack_range = range_m
	u.radius = radius
	u.tint = tint
	return u


func _enemy(id: String, name: String, hp: int, dmg: int, rate: float, speed: float, radius: float) -> EnemyDef:
	var e := EnemyDef.new()
	e.id = StringName(id)
	e.display_name = name
	e.max_hp = hp
	e.damage = dmg
	e.attacks_per_sec = rate
	e.speed = speed
	e.radius = radius
	return e


func _gate(op: GateDef.Op, unit: UnitDef = null, amount: float = 1.0, rune: RuneDef = null) -> GateDef:
	var g := GateDef.new()
	g.op = op
	g.unit = unit
	g.amount = amount
	g.rune = rune
	return g


func _cursed(amount: int, flip_damage: int, flip_to: GateDef) -> GateDef:
	var g := _gate(GateDef.Op.SUBTRACT, null, amount)
	g.cursed = true
	g.flip_damage = flip_damage
	g.flip_to = flip_to
	return g


func _row(at_m: float, left: GateDef, right: GateDef, trap: bool = false) -> GateRowDef:
	var r := GateRowDef.new()
	r.at_m = at_m
	r.left = left
	r.right = right
	r.is_trap = trap
	return r


func _enc(at_m: float, groups: Array, lane_x: float = 0.0) -> EncounterDef:
	var e := EncounterDef.new()
	e.at_m = at_m
	e.lane_x = lane_x
	for pair: Array in groups:
		var g := SpawnGroupDef.new()
		g.enemy = pair[0]
		g.count = pair[1]
		e.groups.append(g)
	return e


func _segment(id: String, preview: String, rows: Array[GateRowDef], encs: Array[EncounterDef]) -> SegmentDef:
	var s := SegmentDef.new()
	s.id = StringName(id)
	s.length_m = 400.0
	s.preview_text = preview
	s.gate_rows = rows
	s.encounters = encs
	return s


func _boon(id: String, name: String, desc: String, effect: BoonDef.Effect, value: float, value_b: float = 0.0) -> BoonDef:
	var b := BoonDef.new()
	b.id = StringName(id)
	b.display_name = name
	b.description = desc
	b.effect = effect
	b.value = value
	b.value_b = value_b
	return b


func _build() -> void:
	const R := UnitDef.Role
	const W := UnitDef.Row
	var config: RunConfig = _save(RunConfig.new(), "runs/greybox_config.tres")

	# Runes
	var fire_r := RuneDef.new()
	fire_r.id = &"fire"
	fire_r.display_name = "Fire Arrows"
	fire_r.element = RuneDef.Element.FIRE
	fire_r.applies_to_role = R.RANGED
	fire_r.status_dps = 2.0
	fire_r.status_duration_s = 4.0
	fire_r.status_stacks = false
	fire_r.suppresses_regen = true
	var fire: RuneDef = _save(fire_r, "runes/fire.tres")

	# Units (Army table)
	var knight_u := _unit("knight", "Knights", R.MELEE, W.FRONT, 90, 14, 1.0, 1.5, 0.4, Color(0.55, 0.65, 0.85))
	var knight: UnitDef = _save(knight_u, "units/knight.tres")
	var militia_u := _unit("militia", "Militia", R.MELEE, W.FRONT, 20, 4, 1.0, 1.5, 0.3, Color(0.75, 0.6, 0.4))
	militia_u.promotes_to = knight
	militia_u.promote_ratio = 3
	var militia: UnitDef = _save(militia_u, "units/militia.tres")
	var archer_u := _unit("archer", "Archers", R.RANGED, W.MID, 10, 6, 1.0, 12.0, 0.3, Color(0.35, 0.7, 0.35))
	archer_u.can_hit_air = true
	var archer: UnitDef = _save(archer_u, "units/archer.tres")
	var hero_u := _unit("hero", "Hero", R.MELEE, W.FRONT, 300, 20, 1.0, 3.0, 0.45, Color(0.95, 0.8, 0.25))
	hero_u.is_hero = true
	var hero: UnitDef = _save(hero_u, "units/hero.tres")

	# Enemies (Enemies table)
	var goblin: EnemyDef = _save(_enemy("goblin", "Goblins", 8, 3, 1.0, 3.0, 0.28), "enemies/goblin.tres")
	var skel_e := _enemy("skeleton", "Skeletons", 30, 5, 1.0, 2.5, 0.3)
	skel_e.traits = EnemyDef.Trait.REASSEMBLE
	skel_e.countered_by = [RuneDef.Element.FIRE] as Array[RuneDef.Element]
	skel_e.reassemble_delay_s = 2.0
	skel_e.reassemble_chance = 0.75
	skel_e.reassemble_max = 2
	var skeleton: EnemyDef = _save(skel_e, "enemies/skeleton.tres")
	var troll_e := _enemy("troll", "Troll", 400, 25, 0.5, 2.0, 0.8)
	troll_e.traits = EnemyDef.Trait.REGEN
	troll_e.countered_by = [RuneDef.Element.FIRE] as Array[RuneDef.Element]
	troll_e.regen_per_sec = 20.0
	troll_e.regen_suppress_s = 4.0
	troll_e.cleave_targets = 3
	troll_e.cleave_arc_m = 2.0
	var troll: EnemyDef = _save(troll_e, "enemies/troll.tres")
	# Boss phases, slam telegraph and adds come with the boss task (G17); these are its base stats.
	var boss_e := _enemy("troll_chieftain", "Troll Chieftain", 13500, 60, 0.5, 0.0, 2.0)
	boss_e.is_boss = true
	boss_e.traits = EnemyDef.Trait.REGEN
	boss_e.countered_by = [RuneDef.Element.FIRE] as Array[RuneDef.Element]
	boss_e.regen_per_sec = 65.0
	boss_e.regen_suppress_s = 4.0
	boss_e.attack_range = 6.0
	var boss: EnemyDef = _save(boss_e, "enemies/troll_chieftain.tres")

	# Hero ability
	var meteor_a := AbilityDef.new()
	meteor_a.id = &"meteor"
	meteor_a.display_name = "Meteor"
	meteor_a.cast_time_s = 0.4
	meteor_a.cooldown_s = 20.0
	meteor_a.radius_m = 6.0
	meteor_a.range_ahead_m = 15.0
	meteor_a.damage = 60
	meteor_a.applies_rune = fire
	meteor_a.auto_cast_efficiency = 0.82
	var meteor: AbilityDef = _save(meteor_a, "abilities/meteor.tres")

	# Boons
	const E := BoonDef.Effect
	var boons: Array[BoonDef] = [
		_save(_boon("kindling", "Kindling", "Burning enemies take +50% damage.", E.BURNING_TAKEN_PCT, 50.0), "boons/kindling.tres"),
		_save(_boon("ember_blades", "Ember Blades", "Militia attacks set enemies on fire.", E.MILITIA_IGNITES, 1.0), "boons/ember_blades.tres"),
		_save(_boon("piercing_volley", "Piercing Volley", "Arrows pierce 1 extra enemy.", E.ARROW_PIERCE, 1.0), "boons/piercing_volley.tres"),
		_save(_boon("iron_line", "Iron Line", "Knights take 40% less damage from slams and cleaves.", E.KNIGHT_HEAVY_DR_PCT, 40.0), "boons/iron_line.tres"),
		_save(_boon("rally_horn", "Rally Horn", "Add gates give 50% more units.", E.ADD_GATE_PCT, 50.0), "boons/rally_horn.tres"),
		_save(_boon("wildfire", "Wildfire", "Meteor cooldown -30%, radius +2 m.", E.ABILITY_CD_PCT_RADIUS, 30.0, 2.0), "boons/wildfire.tres"),
	]

	# Segments (Gates table). Row/encounter distances are placeholders until G18 authors them.
	const A := GateDef.Op
	var s1: SegmentDef = _save(_segment("seg1", "Goblins ahead", [
		_row(60, _gate(A.ADD, militia, 10), _gate(A.ADD, archer, 5)),
		_row(190, _gate(A.MULTIPLY, null, 2), _gate(A.ADD, militia, 20), true),
		_row(320, _cursed(8, 80, _gate(A.ADD, militia, 8)), _gate(A.ADD, archer, 6)),
	] as Array[GateRowDef], [
		_enc(120, [[goblin, 20]]),
		_enc(250, [[goblin, 25]]),
	] as Array[EncounterDef]), "segments/seg1.tres")
	var s2: SegmentDef = _save(_segment("seg2", "Skeletons and a troll ahead", [
		_row(60, _gate(A.RUNE, null, 1, fire), _gate(A.ADD, militia, 20), true),
		_row(190, _gate(A.PROMOTE, militia), _gate(A.MULTIPLY, archer, 2)),
		_row(320, _cursed(12, 150, _gate(A.ADD, militia, 12)), _gate(A.ADD, militia, 12)),
	] as Array[GateRowDef], [
		_enc(120, [[skeleton, 12], [goblin, 15]]),
		_enc(250, [[skeleton, 8], [troll, 1]]),
	] as Array[EncounterDef]), "segments/seg2.tres")
	var s3: SegmentDef = _save(_segment("seg3", "Three trolls, then the Chieftain", [
		_row(60, _gate(A.RUNE, null, 1, fire), _gate(A.ADD, militia, 30), true),
		_row(190, _gate(A.MULTIPLY, null, 1.5), _gate(A.ADD, militia, 30)),
		_row(320, _gate(A.MULTIPLY, militia, 2), _gate(A.MULTIPLY, archer, 1.5), true),
	] as Array[GateRowDef], [
		_enc(120, [[goblin, 40], [troll, 1]]),
		_enc(250, [[skeleton, 10], [troll, 3]]),
	] as Array[EncounterDef]), "segments/seg3.tres")

	var run := RunDef.new()
	run.id = &"greybox"
	run.config = config
	run.hero = hero
	run.hero_ability = meteor
	run.starting_units = {militia: 10, archer: 4} as Dictionary[UnitDef, int]
	run.segments = [s1, s2, s3] as Array[SegmentDef]
	run.boss = boss
	run.boon_after_segment = 2
	run.boon_pool = boons
	run.boon_choices = 3
	run.boon_pause_s = 10.0
	var problems := run.validate()
	assert(problems.is_empty(), "greybox run invalid: %s" % "; ".join(problems))
	_save(run, "runs/greybox_run.tres")
