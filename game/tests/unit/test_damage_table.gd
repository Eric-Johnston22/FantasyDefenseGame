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
	assert_almost_eq(_on_enemy(_t("archer_tower").damage, _t("archer_tower").attack_type, goblin), 15.0, 0.01, "tower: 1 shot")
	assert_almost_eq(_on_unit(goblin, _u("militia")), 3.0, 0.01)
	assert_almost_eq(_on_unit(_e("troll"), _u("militia")), 25.0, 0.01)
	assert_almost_eq(_on_unit(_e("ogre"), _u("militia")), 30.0, 0.01, "ogre on a militiaman")
	assert_almost_eq(_on_wall(_e("ogre")), 120.0, 0.01, "ogre on a wall")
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
	assert_almost_eq(_on_unit(_e("ogre"), knight), 76.27, 0.01, "ogre fists crush plate")
	assert_almost_eq(_on_wall(_e("goblin")), 1.5, 0.01, "hand weapons on the gate")
	var b := _t("ballista")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, troll), 107.14, 0.01, "ballista on a troll")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, _e("ogre")), 101.69, 0.01, "on an ogre")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, _e("battering_ram")), 129.03, 0.01, "on a ram")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, _e("siege_tower")), 117.65, 0.01, "on a siege tower")
	assert_almost_eq(_on_enemy(b.damage, b.attack_type, _e("goblin")), 40.0, 0.01, "wasted on a goblin")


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
