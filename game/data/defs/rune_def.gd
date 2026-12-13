class_name RuneDef
extends Resource
## An elemental enchantment a rune gate grants to one unit role (e.g. Fire to archers' arrows).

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
## Burning stops regeneration and skeleton reassembly while it lasts.
@export var suppresses_regen: bool = true
@export var tint: Color = Color(1.0, 0.45, 0.1)
