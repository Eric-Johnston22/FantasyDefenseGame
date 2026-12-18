class_name DamageTable
extends Resource
## Physical damage rules (D25 phase 1, docs/stat-system-proposal.md): how much each ATTACK type
## deals to each ARMOR type, and the armor value as a % reduction with diminishing returns.
## Elemental damage (Fire / Ice / Holy x nature) comes in phase 2. Tune the table in the Inspector
## (RunConfig.damage_table); with none set, the defaults below apply.

## Hand weapons; arrows and bolts; boulders, rams, the ballista and ogre fists.
enum Attack { NORMAL, PIERCE, SIEGE }
## Cloth and small things; chain and bone; plate and thick hide; stone and siege engines; heroes and bosses.
enum Armor { LIGHT, MEDIUM, HEAVY, FORTIFIED, HERO }

const ARMOR_COUNT: int = 5
## Each armor point is worth this much (WC3-style: reduction = k*a / (1 + k*a)).
const ARMOR_K: float = 0.06

## Damage dealt in %, row = Attack, column = Armor (Light, Medium, Heavy, Fortified, Hero).
@export var percent: PackedInt32Array = PackedInt32Array([
	100, 125, 75, 50, 100,  # Normal: the all-rounder, weak against stone
	150, 50, 75, 15, 75,    # Pierce: shreds small fry, rattles through bone, scratches stone
	50, 50, 150, 200, 50,   # Siege: wasted on crowds, breaks the big, engines and walls
])


func mult(attack: int, armor_type: int) -> float:
	return percent[attack * ARMOR_COUNT + armor_type] * 0.01


## Share of a physical hit that gets through `armor` points (negative armor: more than all of it).
static func armor_factor(armor: float) -> float:
	if armor >= 0.0:
		return 1.0 / (1.0 + ARMOR_K * armor)
	return 2.0 - pow(1.0 - ARMOR_K, -armor)
