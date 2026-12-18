class_name TowerDef
extends Resource
## A structure built on a build spot (siege). Towers shoot the nearest enemy in range with
## DIRECT shots through the shared Projectiles store; the archers' rune (Fire Arrows) applies.

@export var id: StringName = &""
@export var display_name: String = ""
@export_range(1.0, 60.0, 0.5, "suffix:m") var attack_range: float = 18.0
@export_range(0.05, 10.0, 0.05, "suffix:/s") var shots_per_sec: float = 2.0
@export_range(0, 9999) var damage: int = 6
@export_range(5.0, 120.0, 1.0, "suffix:m/s") var projectile_speed: float = 30.0
@export var can_hit_air: bool = true
## Physical damage type of its shots (DamageTable).
@export var attack_type: DamageTable.Attack = DamageTable.Attack.PIERCE
## Hunts enemies of these armor types before anything else in range (the ballista: Heavy and
## Fortified, D24/D25).
@export_flags("Light", "Medium", "Heavy", "Fortified", "Hero") var prefers_armor: int = 0
@export_group("Visuals")
@export var tint: Color = Color(0.6, 0.62, 0.7)
@export_range(1.0, 12.0, 0.1, "suffix:m") var height: float = 4.0
