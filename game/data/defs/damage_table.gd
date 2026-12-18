class_name DamageTable
extends Resource
## Damage rules (D25, docs/stat-system-proposal.md).
## Physical: how much each ATTACK type deals to each ARMOR type, and the armor value as a % reduction
## with diminishing returns.
## Elemental (phase 2): Fire, Frost and Holy (RuneDef.Element) against a creature's NATURE, what it
## is rather than what it wears; elemental damage ignores armor. Tune both tables in the Inspector
## (RunConfig.damage_table); with none set, the defaults below apply.

## Hand weapons; arrows and bolts; boulders, rams, the ballista and ogre fists.
enum Attack { NORMAL, PIERCE, SIEGE }
## Cloth and small things; chain and bone; plate and thick hide; stone and siege engines; heroes and bosses.
enum Armor { LIGHT, MEDIUM, HEAVY, FORTIFIED, HERO }

## What a creature is. Fire-born, Frost-born and Demon are for later enemies.
enum Nature { LIVING, BRUTE, UNDEAD, WOODEN, STONE, FIRE_BORN, FROST_BORN, DEMON }

const ARMOR_COUNT: int = 5
const NATURE_COUNT: int = 8
## Each armor point is worth this much (WC3-style: reduction = k*a / (1 + k*a)).
const ARMOR_K: float = 0.06

## Damage dealt in %, row = Attack, column = Armor (Light, Medium, Heavy, Fortified, Hero).
@export var percent: PackedInt32Array = PackedInt32Array([
	100, 125, 75, 50, 100,  # Normal: the all-rounder, weak against stone
	150, 50, 75, 15, 75,    # Pierce: shreds small fry, rattles through bone, scratches stone
	50, 50, 150, 200, 50,   # Siege: wasted on crowds, breaks the big, engines and walls
])


## Elemental damage in %, row = RuneDef.Element FIRE, HOLY, FROST (enum order), column = Nature
## (Living, Brute, Undead, Wooden, Stone, Fire-born, Frost-born, Demon). Fantasy tropes (D26).
@export var elem_percent: PackedInt32Array = PackedInt32Array([
	100, 150, 150, 1000, 25, 0, 200, 50,  # Fire: wood burns, trolls fear it, the dead burn; stone doesn't
	100, 100, 250, 25, 0, 100, 100, 250,  # Holy: smites the undead and demons; nothing to stone
	100, 100, 50, 100, 50, 200, 0, 100,   # Frost: slows; the dead don't feel the cold
])


func mult(attack: int, armor_type: int) -> float:
	return percent[attack * ARMOR_COUNT + armor_type] * 0.01


## Share of a physical hit that gets through `armor` points (negative armor: more than all of it).
static func armor_factor(armor: float) -> float:
	if armor >= 0.0:
		return 1.0 / (1.0 + ARMOR_K * armor)
	return 2.0 - pow(1.0 - ARMOR_K, -armor)


## Elemental damage multiplier of `element` (RuneDef.Element) on a creature of `nature`; 1 for none.
func elem_mult(element: int, nature: int) -> float:
	if element < RuneDef.Element.FIRE or element > RuneDef.Element.FROST:
		return 1.0
	return elem_percent[(element - RuneDef.Element.FIRE) * NATURE_COUNT + nature] * 0.01
