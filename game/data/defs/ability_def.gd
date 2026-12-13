class_name AbilityDef
extends Resource
## A hero ability (greybox: Meteor). Tap to cast at the point ahead in the hero's lane.

@export var id: StringName = &""
@export var display_name: String = ""
@export_range(0.0, 5.0, 0.05, "suffix:s") var cast_time_s: float = 0.4
@export_range(0.5, 120.0, 0.5, "suffix:s") var cooldown_s: float = 20.0
@export_range(0.5, 30.0, 0.5, "suffix:m") var radius_m: float = 6.0
@export_range(0.0, 60.0, 0.5, "suffix:m") var range_ahead_m: float = 15.0
@export_range(0, 9999) var damage: int = 60
## Status applied to everything hit (null = none).
@export var applies_rune: RuneDef
## Auto-cast hits the densest cluster but deals this fraction of manual damage.
@export_range(0.0, 1.0, 0.01) var auto_cast_efficiency: float = 0.82
