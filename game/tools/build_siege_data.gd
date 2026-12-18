extends SceneTree
## ONE-TIME BOOTSTRAP: writes the siege v1 content (docs/siege-design.md, "Cards v1" and
## "Waves v1"): towers, cards, waves and res://data/runs/siege_run.tres. Hero, starting army,
## config, boss and boons are shared with the greybox run. After the first run the .tres files are
## the source of truth (edit them in the Inspector); this script refuses to overwrite them unless
## --force.
##
##   Godot_console.exe --headless --path game --script res://tools/build_siege_data.gd [-- --force]

const OUT := "res://data/"
var _force := false
var _written := 0
var _skipped := 0


func _init() -> void:
	_force = "--force" in OS.get_cmdline_user_args()
	_build()
	print("build_siege_data: wrote %d, skipped %d existing (use -- --force to overwrite)" % [_written, _skipped])
	quit()


func _save(res: Resource, path: String) -> Resource:
	var full := OUT + path
	if FileAccess.file_exists(full) and not _force:
		_skipped += 1
		return load(full)
	DirAccess.make_dir_recursive_absolute(full.get_base_dir())
	res.take_over_path(full)
	var err := ResourceSaver.save(res, full)
	assert(err == OK, "could not save %s: %s" % [full, error_string(err)])
	_written += 1
	return res


func _tower(id: String, name: String, range_m: float, rate: float, dmg: int, speed: float, tint: Color,
		height: float, t: TowerDef = null) -> TowerDef:
	if t == null:
		t = TowerDef.new()
	t.id = StringName(id)
	t.display_name = name
	t.attack_range = range_m
	t.shots_per_sec = rate
	t.damage = dmg
	t.projectile_speed = speed
	t.tint = tint
	t.height = height
	return _save(t, "towers/%s.tres" % id) as TowerDef


func _card(id: String, title: String, text: String, effect: CardDef.Effect, weight: int = 10) -> CardDef:
	var c := CardDef.new()
	c.id = StringName(id)
	c.title = title
	c.description = text
	c.effect = effect
	c.weight = weight
	return c


func _part(lane: float, delay: float, groups: Array) -> EncounterDef:
	var e := EncounterDef.new()
	e.lane_x = lane
	e.delay_s = delay
	for g: Array in groups:
		var sg := SpawnGroupDef.new()
		sg.enemy = g[0]
		sg.count = g[1]
		e.groups.append(sg)
	return e


func _wave(parts: Array[EncounterDef]) -> WaveDef:
	var w := WaveDef.new()
	w.parts = parts
	return w


func _build() -> void:
	var base := load(OUT + "runs/greybox_run.tres") as RunDef
	var militia := load(OUT + "units/militia.tres") as UnitDef
	var archer := load(OUT + "units/archer.tres") as UnitDef
	var fire := load(OUT + "runes/fire.tres") as RuneDef
	var goblin := load(OUT + "enemies/goblin.tres") as EnemyDef
	var skeleton := load(OUT + "enemies/skeleton.tres") as EnemyDef
	var troll := load(OUT + "enemies/troll.tres") as EnemyDef
	# Siege engines (D17 step 2): Fortified (D25: arrows barely scratch them, the ballista breaks them),
	# Wooden (D25 phase 2: Fire does 1000%). Rams and catapults are Siege: x2 against the stone walls.
	var ram := EnemyDef.new()
	ram.id = &"battering_ram"
	ram.display_name = "Battering Ram"
	ram.max_hp = 700
	ram.damage = 20 # x2 vs the gate (Siege vs Fortified)
	ram.attacks_per_sec = 0.5
	ram.attack_range = 0.6
	ram.speed = 1.6
	ram.radius = 1.2
	ram.siege = EnemyDef.Siege.RAM
	ram.attack_type = DamageTable.Attack.SIEGE
	ram.armor_type = DamageTable.Armor.FORTIFIED
	ram.armor = 4
	ram.nature = DamageTable.Nature.WOODEN
	ram.tint = Color(0.62, 0.34, 0.22)
	ram.body = EnemyDef.Body.RAM
	ram = _save(ram, "enemies/battering_ram.tres") as EnemyDef
	var siege_tower := EnemyDef.new()
	siege_tower.id = &"siege_tower"
	siege_tower.display_name = "Siege Tower"
	siege_tower.max_hp = 1200
	siege_tower.damage = 0
	siege_tower.speed = 1.4
	siege_tower.radius = 1.6
	siege_tower.siege = EnemyDef.Siege.TOWER
	siege_tower.armor_type = DamageTable.Armor.FORTIFIED
	siege_tower.armor = 6
	siege_tower.nature = DamageTable.Nature.WOODEN
	siege_tower.tint = Color(0.56, 0.36, 0.26)
	siege_tower.body = EnemyDef.Body.SIEGE_TOWER
	siege_tower = _save(siege_tower, "enemies/siege_tower.tres") as EnemyDef
	var catapult := EnemyDef.new() # step 3: out of the archers' reach; towers and the ballista get it
	catapult.id = &"catapult"
	catapult.display_name = "Catapult"
	catapult.max_hp = 500
	catapult.damage = 25 # x2 vs walls (Siege vs Fortified)
	catapult.attacks_per_sec = 0.25
	catapult.attack_range = 22.0
	catapult.speed = 1.5
	catapult.radius = 1.1
	catapult.siege = EnemyDef.Siege.CATAPULT
	catapult.attack_type = DamageTable.Attack.SIEGE
	catapult.armor_type = DamageTable.Armor.FORTIFIED
	catapult.armor = 4
	catapult.nature = DamageTable.Nature.WOODEN
	catapult.tint = Color(0.6, 0.4, 0.28)
	catapult.body = EnemyDef.Body.CATAPULT
	catapult = _save(catapult, "enemies/catapult.tres") as EnemyDef
	# Kobolds: small, quick and crafty: grappling hooks from out of the courtyard archers' reach.
	var kobold := EnemyDef.new()
	kobold.id = &"kobold"
	kobold.display_name = "Kobold"
	kobold.max_hp = 6
	kobold.damage = 3
	kobold.attacks_per_sec = 1.2
	kobold.speed = 3.4
	kobold.radius = 0.25
	kobold.hooks = true
	kobold.cold_blooded = true # a reptile: Frost chills it twice as long
	kobold.tint = Color(0.88, 0.55, 0.18)
	kobold.body = EnemyDef.Body.CAPSULE
	kobold = _save(kobold, "enemies/kobold.tres") as EnemyDef
	# Ogres: big, slow wall-breakers; their fists are Siege (D25): x2 on stone, x1.5 on plate, x0.5 on cloth.
	var ogre := EnemyDef.new()
	ogre.id = &"ogre"
	ogre.display_name = "Ogre"
	ogre.max_hp = 500
	ogre.damage = 30 # balance pass D27 (was 60): 60 a blow on a wall, 15 on a militiaman
	ogre.attacks_per_sec = 0.5
	ogre.attack_range = 1.4
	ogre.speed = 1.8
	ogre.radius = 0.95
	ogre.attack_type = DamageTable.Attack.SIEGE
	ogre.armor_type = DamageTable.Armor.HEAVY
	ogre.armor = 3
	ogre.nature = DamageTable.Nature.BRUTE
	ogre.tint = Color(0.5, 0.56, 0.3)
	ogre.body = EnemyDef.Body.HULK
	ogre = _save(ogre, "enemies/ogre.tres") as EnemyDef

	# Balance pass D27: archer tower 10 -> 20, ballista 80 -> 120 (towers carry the late waves).
	var archer_tower := _tower("archer_tower", "Archer Tower", 24.0, 4.0, 20, 32.0, Color(0.55, 0.62, 0.75), 4.5)
	# The ballista hunts big enemies first (D24): Siege bolts vs Heavy (trolls, ogres) and Fortified (engines) (D25).
	var ballista := TowerDef.new()
	ballista.attack_type = DamageTable.Attack.SIEGE
	ballista.prefers_armor = (1 << DamageTable.Armor.HEAVY) | (1 << DamageTable.Armor.FORTIFIED)
	ballista = _tower("ballista", "Ballista", 34.0, 0.8, 120, 45.0, Color(0.6, 0.48, 0.32), 3.0, ballista)

	# Element runes (D25 phase 4, pulled forward by the balance pass): Holy for the melee (Smite; the
	# dead stay dead), Frost for the archers and towers (Chilled), a choice against Fire Arrows.
	var frost := RuneDef.new()
	frost.id = &"frost"
	frost.display_name = "Frost Arrows"
	frost.element = RuneDef.Element.FROST
	frost.applies_to_role = UnitDef.Role.RANGED
	frost.status_dps = 0.0
	frost.status_duration_s = 3.0
	frost.tint = Color(0.62, 0.85, 1.0)
	frost = _save(frost, "runes/frost.tres") as RuneDef
	var holy := RuneDef.new()
	holy.id = &"holy"
	holy.display_name = "Blessed Blades"
	holy.element = RuneDef.Element.HOLY
	holy.applies_to_role = UnitDef.Role.MELEE
	holy.status_dps = 3.0 # Smite: +3 Holy per hit (7.5 on the undead)
	holy.status_duration_s = 0.0
	holy.tint = Color(1.0, 0.86, 0.4)
	holy = _save(holy, "runes/holy.tres") as RuneDef

	var cards: Array[CardDef] = []
	var c := _card("archer_tower", "Archer Tower", "Tower on a wall: 24 m range, fast arrows (Pierce: shreds goblins). Reaches catapults. Falls with its wall.", CardDef.Effect.TOWER, 14)
	c.tower = archer_tower
	cards.append(_save(c, "cards/archer_tower.tres") as CardDef)
	c = _card("ballista", "Ballista", "Ballista on a wall: long range, Siege bolts. Hunts trolls, ogres and siege engines first; wasted on small fry.", CardDef.Effect.TOWER)
	c.tower = ballista
	cards.append(_save(c, "cards/ballista.tres") as CardDef)
	c = _card("militia_muster", "Militia Muster", "+50 Militia now.", CardDef.Effect.ADD_UNITS, 12)
	c.unit = militia
	c.amount = 50
	cards.append(_save(c, "cards/militia_muster.tres") as CardDef)
	c = _card("archer_company", "Archer Company", "+24 Archers now.", CardDef.Effect.ADD_UNITS)
	c.unit = archer
	c.amount = 24
	cards.append(_save(c, "cards/archer_company.tres") as CardDef)
	c = _card("knights_hall", "Knights' Hall", "Every 3 Militia become 1 Knight.", CardDef.Effect.PROMOTE, 8)
	c.unit = militia
	cards.append(_save(c, "cards/knights_hall.tres") as CardDef)
	c = _card("fire_arrows", "Fire Arrows", "Archers and towers set enemies Burning. Trolls can't regenerate while they burn; siege engines go up like kindling.", CardDef.Effect.RUNE, 8)
	c.rune = fire
	cards.append(_save(c, "cards/fire_arrows.tres") as CardDef)
	c = _card("frost_arrows", "Frost Arrows", "Archers and towers chill what they hit: 40% slower for 3 s (kobolds 6 s). Replaces Fire Arrows.", CardDef.Effect.RUNE, 8)
	c.rune = frost
	cards.append(_save(c, "cards/frost_arrows.tres") as CardDef)
	c = _card("blessed_blades", "Blessed Blades", "Militia and knights smite: +3 Holy per hit, x2.5 on the undead, and skeletons they strike stay dead.", CardDef.Effect.RUNE, 8)
	c.rune = holy
	cards.append(_save(c, "cards/blessed_blades.tres") as CardDef)
	c = _card("masons", "Masons", "Walls +25% max HP; repair the current wall.", CardDef.Effect.MASONS, 8)
	c.amount = 25
	cards.append(_save(c, "cards/masons.tres") as CardDef)
	# Out of the siege draft (weight 0): the vanguard can't be refilled every wave (G13h).
	c = _card("barracks", "Barracks", "+8 Militia at the start of every wave.", CardDef.Effect.BARRACKS, 0)
	c.unit = militia
	c.amount = 8
	cards.append(_save(c, "cards/barracks.tres") as CardDef)

	# Big hordes: a siege is a crowd game (playtests 2026-12-16 and -17: "a lot more enemy units";
	# then "DOUBLE the size"). The player is meant to be overwhelmed: the army is NOT scaled to match (D23).
	# All come down the middle of the one road, as wide as they are big (lane is unused).
	var waves: Array[WaveDef] = [
		_wave([_part(0, 0, [[goblin, 200]])] as Array[EncounterDef]),
		_wave([_part(0, 0, [[goblin, 150]]), _part(0, 4, [[kobold, 100]])] as Array[EncounterDef]),
		_wave([_part(0, 0, [[ram, 1], [skeleton, 100]]), _part(0, 6, [[goblin, 160]])] as Array[EncounterDef]),
		_wave([_part(0, 0, [[siege_tower, 1], [catapult, 1], [troll, 8]]), _part(0, 3, [[goblin, 180], [kobold, 80]])] as Array[EncounterDef]),
		_wave([_part(0, 0, [[ram, 1], [siege_tower, 1], [skeleton, 90]]), _part(0, 5, [[ogre, 4], [skeleton, 80]])] as Array[EncounterDef]),
		_wave([_part(0, 0, [[ram, 1], [siege_tower, 2], [catapult, 1], [troll, 8]]), _part(0, 4, [[goblin, 200]]), _part(0, 8, [[ogre, 4], [kobold, 120]])] as Array[EncounterDef]),
	]

	var run := RunDef.new()
	run.id = &"siege_v1"
	run.config = base.config
	run.hero = base.hero
	run.hero_ability = base.hero_ability
	var army: Dictionary[UnitDef, int] = {militia: 60, archer: 20}
	run.starting_units = army
	run.boss = base.boss
	run.boon_pool = base.boon_pool.duplicate()
	run.boon_choices = base.boon_choices
	run.waves = waves
	run.card_pool = cards
	run.card_choices = 3
	var errors := run.validate()
	assert(errors.is_empty(), "siege run invalid: %s" % ", ".join(errors))
	_save(run, "runs/siege_run.tres")
