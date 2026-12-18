class_name RuneDef
extends Resource
## An elemental enchantment a rune grants to one unit role (e.g. Fire to archers' arrows). The hit
## stays physical; the element adds its effect (D25 phase 2), scaled by the target's nature
## (DamageTable.elem_mult) and ignoring armor:
##   Fire: Burning, status_dps for status_duration_s (stops regen of enemies countered by Fire).
##   Frost: Chilled for status_duration_s (slower moves and swings); status_dps unused.
##   Holy: Smite, status_dps extra Holy damage per hit; the dead it strikes don't rise.

enum Element { NONE, FIRE, HOLY, FROST, LIGHTNING }

@export var id: StringName = &""
@export var display_name: String = ""
@export var element: Element = Element.FIRE
@export var applies_to_role: UnitDef.Role = UnitDef.Role.RANGED
@export_group("Status applied on hit")
@export_range(0.0, 999.0, 0.5, "suffix:/s") var status_dps: float = 2.0
@export_range(0.0, 30.0, 0.1, "suffix:s") var status_duration_s: float = 4.0
## false = re-applying refreshes the duration instead of stacking.
@export var status_stacks: bool = false
## Unused: which element stops what is the enemy's countered_by (Fire: troll regen; Holy: reassembly).
@export var suppresses_regen: bool = true
@export var tint: Color = Color(1.0, 0.45, 0.1)
