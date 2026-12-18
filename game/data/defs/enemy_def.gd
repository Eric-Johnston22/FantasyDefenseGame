class_name EnemyDef
extends Resource
## A horde enemy or boss type. Read-only at runtime. Counter rules are data, so the generator
## and validator can guarantee each threat has an answer on the road.

enum Trait { NONE = 0, FLYING = 1, REGEN = 2, REASSEMBLE = 4, SHIELD_FRONT = 8, CONVERTS = 16 }
## SQUAT short and round (goblin), SPINDLY thin and tall (skeleton), HULK wide shoulders (troll).
enum Body { CAPSULE, SQUAT, SPINDLY, HULK, RAM, SIEGE_TOWER, CATAPULT }
## Siege engines (D17 step 2): a RAM pushes to the gate and batters only the gate; a TOWER rolls up
## to a wall section and docks, a bridge onto the walk for every enemy near it. Engines never fight
## soldiers (soldiers can hit them) and are never stopped by one, only pushed. A CATAPULT (step 3)
## stops at its attack_range from the wall and lobs rocks at the wall walk.
enum Siege { NONE, RAM, TOWER, CATAPULT }

@export var id: StringName = &""
@export var display_name: String = ""
@export_range(1, 999999) var max_hp: int = 5
@export_range(0, 9999) var damage: int = 1
@export_range(0.05, 10.0, 0.05, "suffix:/s") var attacks_per_sec: float = 1.0
@export_range(0.0, 40.0, 0.1, "suffix:m") var attack_range: float = 1.2
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var speed: float = 3.0
@export_range(0.05, 6.0, 0.05, "suffix:m") var radius: float = 0.3
@export_flags("Flying", "Regen", "Reassemble", "ShieldFront", "Converts") var traits: int = 0
## Elements that counter this enemy's trait (fire stops troll regen, fire/holy stop reassembly).
@export var countered_by: Array[RuneDef.Element] = []
@export var is_boss: bool = false

@export_group("Regen")
@export_range(0.0, 9999.0, 0.5, "suffix:HP/s") var regen_per_sec: float = 0.0
## Regen stays off this long after a hit from a countering element.
@export_range(0.0, 30.0, 0.1, "suffix:s") var regen_suppress_s: float = 0.0

@export_group("Reassemble")
@export_range(0.0, 30.0, 0.1, "suffix:s") var reassemble_delay_s: float = 0.0
@export_range(0.0, 1.0, 0.05) var reassemble_chance: float = 0.0
@export_range(0, 10) var reassemble_max: int = 0

@export_group("Cleave")
## Melee hits up to this many targets in an arc (1 = single target).
@export_range(1, 20) var cleave_targets: int = 1
@export_range(0.0, 10.0, 0.1, "suffix:m") var cleave_arc_m: float = 0.0

## Siege: carries a ladder. At the wall it climbs onto the walk instead of battering the wall.
@export var climbs: bool = false
## Siege: throws a grappling hook from a few metres out (RunConfig.hook_reach_m: out of the
## courtyard archers' line of fire) and is up it in RunConfig.hook_climb_s. Crafty kobolds.
@export var hooks: bool = false

@export_group("Damage types (D25)")
## Physical damage type of its hits, on soldiers and on walls (Fortified): ogres, rams and
## catapults are Siege, so they break walls (DamageTable).
@export var attack_type: DamageTable.Attack = DamageTable.Attack.NORMAL
@export var armor_type: DamageTable.Armor = DamageTable.Armor.LIGHT
## % reduction of physical hits with diminishing returns (DamageTable.armor_factor); elements ignore it.
@export_range(-20, 100) var armor: int = 0
## What it is, for the elements (DamageTable.elem_mult): Fire burns Wooden engines, Holy smites Undead.
@export var nature: DamageTable.Nature = DamageTable.Nature.LIVING
## Reptiles (kobolds): a Frost chill lasts twice as long.
@export var cold_blooded: bool = false

@export_group("Siege engine")
@export var siege: Siege = Siege.NONE

@export_group("Visuals")
@export var tint: Color = Color(1.0, 0.3, 0.25)
## Greybox body shape (CrowdPresenter): each enemy reads by silhouette, not only color.
@export var body: Body = Body.CAPSULE


func has_trait(t: Trait) -> bool:
	return (traits & t) != 0
