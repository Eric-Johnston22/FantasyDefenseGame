extends GutTest
## Physical damage types (D25 phase 1, docs/stat-system-proposal.md): the attack x armor table,
## % armor with diminishing returns, and every matchup in the proposal's section 5, with the real
## data files.

const DT: float = GameSim.DT

var tbl := DamageTable.new()


func _u(id: String) -> UnitDef:
	return load("res://data/units/%s.tres" % id)


func _e(id: String) -> EnemyDef:
	return load("res://data/enemies/%s.tres" % id)


func _t(id: String) -> TowerDef:
	return load("res://data/towers/%s.tres" % id)


## One hit: damage x table x the target's armor factor.
func _hit(dmg: float, attack: int, armor_type: int, armor: int) -> float:
	return dmg * tbl.mult(attack, armor_type) * DamageTable.armor_factor(armor)


func _on_enemy(dmg: float, attack: int, e: EnemyDef) -> float:
	return _hit(dmg, attack, e.armor_type, e.armor)


func _on_unit(e: EnemyDef, u: UnitDef) -> float:
	return _hit(e.damage, e.attack_type, u.armor_type, u.armor)


func _on_wall(e: EnemyDef) -> float:
	return _hit(e.damage, e.attack_type, DamageTable.Armor.FORTIFIED, 0)


func test_armor_has_diminishing_returns() -> void:
	assert_eq(DamageTable.armor_factor(0), 1.0)
	assert_almost_eq(1.0 - DamageTable.armor_factor(3), 0.153, 0.001, "3 armor: 15%")
	assert_almost_eq(1.0 - DamageTable.armor_factor(6), 0.265, 0.001, "6 armor: 26%")
	# Every point adds the same effective HP (+6%).
	assert_almost_eq(1.0 / DamageTable.armor_factor(10) - 1.0 / DamageTable.armor_factor(9), 0.06, 0.0001)
	assert_gt(DamageTable.armor_factor(-2), 1.0, "negative armor takes more")


func test_the_table() -> void:
	var A := DamageTable.Attack
	var R := DamageTable.Armor
	assert_eq(tbl.mult(A.PIERCE, R.LIGHT), 1.5, "arrows shred small fry")
	assert_eq(tbl.mult(A.PIERCE, R.MEDIUM), 0.5, "and rattle through bone")
	assert_eq(tbl.mult(A.PIERCE, R.FORTIFIED), 0.15, "and scratch stone")
	assert_eq(tbl.mult(A.SIEGE, R.FORTIFIED), 2.0, "siege breaks walls and engines")
	assert_eq(tbl.mult(A.SIEGE, R.LIGHT), 0.5, "and is wasted on crowds")
	assert_eq(tbl.mult(A.NORMAL, R.MEDIUM), 1.25, "clubs smash bones")


func test_matchups_kept_on_purpose() -> void:
	var goblin := _e("goblin")
	assert_almost_eq(_on_enemy(_u("militia").damage, DamageTable.Attack.NORMAL, goblin), 4.0, 0.01, "militia on a goblin")
	assert_almost_eq(_on_enemy(_u("archer").damage, _u("archer").attack_type, goblin), 7.5, 0.01, "archer on a goblin: still 2 arrows")
	assert_almost_eq(_on_enemy(_t("archer_tower").damage, _t("archer_tower").attack_type, goblin), 30.0, 0.01, "tower: 1 shot")
	assert_almost_eq(_on_unit(goblin, _u("militia")), 3.0, 0.01)
	assert_almost_eq(_on_unit(_e("troll"), _u("militia")), 25.0, 0.01)
	assert_almost_eq(_on_unit(_e("ogre"), _u("militia")), 15.0, 0.01, "ogre on a militiaman (D27: 30 base)")
	assert_almost_eq(_on_wall(_e("ogre")), 60.0, 0.01, "ogre on a wall")
	assert_almost_eq(_on_wall(_e("battering_ram")), 40.0, 0.01, "ram on the gate")
	assert_almost_eq(_on_wall(_e("catapult")), 50.0, 0.01, "catapult on a wall")


func test_matchups_changed_on_purpose() -> void:
	var skeleton := _e("skeleton")
	var troll := _e("troll")
	var knight := _u("knight")
	assert_almost_eq(_on_enemy(_u("archer").damage, DamageTable.Attack.PIERCE, skeleton), 2.36, 0.01, "archer on a skeleton")
	assert_almost_eq(_on_enemy(_u("militia").damage, DamageTable.Attack.NORMAL, skeleton), 4.72, 0.01, "militia on a skeleton")
	assert_almost_eq(_on_enemy(_u("archer").damage, DamageTable.Attack.PIERCE, troll), 3.35, 0.01, "archer on a troll")
	assert_almost_eq(_on_enemy(knight.damage, knight.attack_type, troll), 9.38, 0.01, "knight on a troll")
	assert_almost_eq(_on_unit(troll, knight), 15.89, 0.01, "troll on a knight")
	assert_almost_eq(_on_unit(_e("goblin"), knight), 1.91, 0.01, "goblin on a knight")
	assert_almost_eq(_on_unit(_e("ogre"), knight), 38.14, 0.01, "ogre fists crush plate (2.5x a militiaman)")
	assert_almost_eq(_on_wall(_e("goblin")), 1.5, 0.01, "hand weapons on the gate")
	var b := _t("ballista")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, troll), 160.71, 0.01, "ballista on a troll (D27: 120 base)")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, _e("ogre")), 152.54, 0.01, "on an ogre")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, _e("battering_ram")), 193.55, 0.01, "on a ram")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, _e("siege_tower")), 176.47, 0.01, "on a siege tower")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, _e("goblin")), 60.0, 0.01, "wasted on a goblin")


## End to end through CombatSystem: a troll's club on an armored knight (table at the push,
## armor at the resolve).
func test_a_trolls_club_on_a_knight_goes_through_type_and_armor() -> void:
	var cfg := RunConfig.new()
	var knight := _u("knight")
	var troll := _e("troll")
	var w := Warband.new([knight] as Array[UnitDef], cfg, SeededRng.new(1))
	var h := Horde.new([troll] as Array[EnemyDef], cfg)
	var c := CombatSystem.new(cfg)
	w.spawn(0, Vector2.ZERO)
	w.hp[0] = 1000.0
	h.spawn(0, Vector2(0.0, -1.0), 0)
	h.hp[0] = 1e6
	h.group_awake[0] = 1
	var t: int = 0
	while t < 120 and w.hp[0] == 1000.0:
		c.step(t, t * DT, w, h, Vector2.ZERO)
		t += 1
	assert_almost_eq(1000.0 - w.hp[0], _on_unit(troll, knight), 0.01, "25 x 75% x armor 3")


# --- Elements against natures (D25 phase 2) -----------------------------------------------------

func test_the_element_table_follows_the_tropes() -> void:
	var F := RuneDef.Element.FIRE
	var H := RuneDef.Element.HOLY
	var I := RuneDef.Element.FROST
	var N := DamageTable.Nature
	assert_eq(tbl.elem_mult(F, N.WOODEN), 10.0, "wood burns")
	assert_eq(tbl.elem_mult(F, N.BRUTE), 1.5, "trolls fear fire")
	assert_eq(tbl.elem_mult(F, N.STONE), 0.25, "stone doesn't burn")
	assert_eq(tbl.elem_mult(F, N.FIRE_BORN), 0.0, "fire-born are immune")
	assert_eq(tbl.elem_mult(H, N.UNDEAD), 2.5, "holy smites the dead")
	assert_eq(tbl.elem_mult(H, N.STONE), 0.0, "you can't smite a wall")
	assert_eq(tbl.elem_mult(I, N.UNDEAD), 0.5, "the dead don't feel the cold")
	assert_eq(tbl.elem_mult(I, N.FROST_BORN), 0.0)
	assert_eq(tbl.elem_mult(RuneDef.Element.NONE, N.UNDEAD), 1.0, "no element: no change")
	assert_eq(_e("battering_ram").nature, N.WOODEN)
	assert_eq(_e("troll").nature, N.BRUTE)
	assert_eq(_e("skeleton").nature, N.UNDEAD)
	assert_true(_e("kobold").cold_blooded)


func _arena(enemy: EnemyDef) -> Array:
	var cfg := RunConfig.new()
	var w := Warband.new([_u("militia")] as Array[UnitDef], cfg, SeededRng.new(1))
	var h := Horde.new([enemy] as Array[EnemyDef], cfg)
	return [w, h, CombatSystem.new(cfg)]


func test_holy_smites_the_dead_through_their_armor() -> void:
	var skel := _e("skeleton")
	var a := _arena(skel)
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	h.spawn(0, Vector2(0.0, -30.0), 0)
	h.hp[0] = 1000.0
	c.horde_dq.push(0, h.ids[0], 4.0, RuneDef.Element.HOLY, DamageQueue.SRC_MELEE, 3.0, 0.0) # club + Smite 3
	c._resolve_horde(0.0, h)
	assert_almost_eq(1000.0 - h.hp[0], 4.0 * DamageTable.armor_factor(skel.armor) + 3.0 * 2.5, 0.01,
		"the club through its armor, the Smite 2.5x and through nothing")


func _chill(enemy: EnemyDef, seconds: float) -> float:
	var a := _arena(enemy)
	var h: Horde = a[1]
	var c: CombatSystem = a[2]
	h.spawn(0, Vector2(0.0, -30.0), 0)
	c.horde_dq.push(0, h.ids[0], 0.0, RuneDef.Element.FROST, DamageQueue.SRC_PROJECTILE, 0.0, seconds)
	c._resolve_horde(0.0, h)
	return h.chill_t[0]


func test_chill_lasts_longer_on_reptiles_and_shorter_on_the_dead() -> void:
	assert_almost_eq(_chill(_e("goblin"), 3.0), 3.0, 0.001)
	assert_almost_eq(_chill(_e("kobold"), 3.0), 6.0, 0.001, "cold-blooded: twice as long")
	assert_almost_eq(_chill(_e("skeleton"), 3.0), 1.5, 0.001, "the dead: half as long")


func test_chilled_enemies_march_slower() -> void:
	var dist: Array[float] = []
	for chilled in [false, true]:
		var a := _arena(_e("goblin"))
		var w: Warband = a[0]
		var h: Horde = a[1]
		h.spawn(0, Vector2(0.0, -40.0), 0)
		h.group_awake[0] = 1
		var z0: float = h.pos[0].y
		for k in 30:
			if chilled:
				h.chill_t[0] = 1.0
			h.step(DT, w, Vector2.ZERO)
		dist.append(h.pos[0].y - z0)
	assert_almost_eq(dist[1] / dist[0], 1.0 - CombatSystem.CHILL_SLOW, 0.05, "40% slower")


func test_chilled_enemies_swing_slower() -> void:
	var hits: Array[float] = []
	for chilled in [false, true]:
		var a := _arena(_e("goblin"))
		var w: Warband = a[0]
		var h: Horde = a[1]
		var c: CombatSystem = a[2]
		w.spawn(0, Vector2.ZERO)
		w.hp[0] = 1e6
		h.spawn(0, Vector2(0.0, -0.7), 0)
		h.hp[0] = 1e6
		h.group_awake[0] = 1
		for t in 300:
			if chilled:
				h.chill_t[0] = 1.0
			c.step(t, t * DT, w, h, Vector2.ZERO)
		hits.append(1e6 - w.hp[0])
	assert_almost_eq(hits[1] / hits[0], 1.0 - CombatSystem.CHILL_SLOW, 0.1, "40% fewer blows")
