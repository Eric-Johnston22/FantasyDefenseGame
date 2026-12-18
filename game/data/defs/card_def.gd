class_name CardDef
extends Resource
## A build card in the siege draft (docs/siege-design.md, "Cards v1"). Between waves the player
## picks one of `RunDef.card_choices` offered cards. BUILD cards go on a build spot; the others
## apply at once (LASTING ones keep working every later wave).

enum Effect { TOWER, ADD_UNITS, PROMOTE, RUNE, MASONS, BARRACKS }

@export var id: StringName = &""
@export var title: String = ""
@export_multiline var description: String = ""
@export var effect: Effect = Effect.TOWER
## TOWER: what gets built.
@export var tower: TowerDef
## ADD_UNITS / PROMOTE / BARRACKS: which unit type.
@export var unit: UnitDef
## ADD_UNITS / BARRACKS: how many; MASONS: max HP bonus in percent.
@export_range(0, 999) var amount: int = 0
@export var rune: RuneDef
## Draw weight in the seeded offer (0 = never offered).
@export_range(0, 100) var weight: int = 10


func needs_spot() -> bool:
	return effect == Effect.TOWER


## Soldier and Knights' Hall cards reinforce the vanguard: limited per run (RunConfig.vanguard_orders).
func is_vanguard_order() -> bool:
	return effect == Effect.ADD_UNITS or effect == Effect.PROMOTE or effect == Effect.BARRACKS
