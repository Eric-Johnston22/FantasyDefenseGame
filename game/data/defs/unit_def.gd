class_name UnitDef
extends Resource
## A warband unit type (Type Object pattern). Read-only at runtime: per-unit state lives in the
## warband's arrays, and boons modify per-type stat blocks, never this resource.

enum Role { MELEE, RANGED, MAGIC }
## Formation band: melee front, ranged mid, magic back.
enum Row { FRONT, MID, BACK }

@export var id: StringName = &""
@export var display_name: String = ""
@export var role: Role = Role.MELEE
@export var row: Row = Row.FRONT
@export_range(1, 99999) var max_hp: int = 10
@export_range(0, 9999) var damage: int = 1
@export_range(0.05, 10.0, 0.05, "suffix:/s") var attacks_per_sec: float = 1.0
@export_range(0.0, 40.0, 0.1, "suffix:m") var attack_range: float = 1.5
@export_range(0.05, 3.0, 0.05, "suffix:m") var radius: float = 0.3
@export var can_hit_air: bool = false
## Arrow speed for RANGED units (straight-line DIRECT projectiles). Unused by melee.
@export_range(5.0, 120.0, 1.0, "suffix:m/s") var projectile_speed: float = 24.0
## The hero is a unit too, but only ever one, outside the counted army.
@export var is_hero: bool = false
@export_group("Hero gun")
## The hero is the player's gun: it auto-fires bolts straight ahead down its lane. Bolts hit the
## first enemy in the way, or a gate, which they grow (RunConfig "Gates"). 0 = no gun.
@export_range(0.0, 20.0, 0.25, "suffix:/s") var gun_shots_per_sec: float = 0.0
@export_range(0, 9999) var gun_damage: int = 0
@export_range(5.0, 120.0, 1.0, "suffix:m/s") var gun_speed: float = 40.0
@export_range(1.0, 120.0, 1.0, "suffix:m") var gun_range: float = 36.0
@export_group("Promotion")
## Promotion gates convert `promote_ratio` of this unit into one `promotes_to`.
@export var promotes_to: UnitDef
@export_range(1, 10) var promote_ratio: int = 3
@export_group("Visuals")
@export var tint: Color = Color.WHITE
