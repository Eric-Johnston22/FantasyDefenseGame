class_name RunConfig
extends Resource
## Run-wide tuning (greybox values from docs/production/greybox-plan.md, "Pacing").
## A Resource so it can live as a .tres for designers; treat it as read-only during a run.

## Forward speed of the warband, metres per second (greybox: 8 m/s, gates readable 2.5 s ahead).
@export var run_speed: float = 8.0
## Half of the playable lane width in metres (12 m lane, two gate lanes of 6 m).
@export var lane_half_width: float = 6.0
## How far the anchor (hero / formation centre) may move from the lane centre, metres.
@export var steer_limit: float = 4.5
## Spring sharpness toward the steer target (higher = snappier). Frame-rate independent.
@export var steer_sharpness: float = 10.0
## Cap on sideways speed, metres per second.
@export var steer_max_speed: float = 14.0

@export_group("Formation")
## Distance between neighbouring units in the formation grid, metres.
@export_range(0.3, 3.0, 0.05, "suffix:m") var formation_spacing: float = 0.9
## Gap between bands (front / mid / back), metres.
@export_range(0.0, 5.0, 0.05, "suffix:m") var band_gap: float = 0.6
## Distance from the hero back to the first row of the front band, metres.
@export_range(0.0, 5.0, 0.05, "suffix:m") var hero_gap: float = 1.2
## Widest a band gets before it grows deeper instead (9 x 0.9 m = about 8 m).
@export_range(1, 30) var max_cols: int = 9
## How hard units pull toward their slot (1/s). Higher = tighter, less "flow".
@export_range(0.5, 20.0, 0.1) var catchup_gain: float = 5.0
@export_range(1.0, 60.0, 0.5, "suffix:m/s") var unit_max_speed: float = 18.0
@export_range(1.0, 400.0, 1.0, "suffix:m/s²") var unit_max_accel: float = 80.0

@export_group("Clash")
## Run speed multiplier while enemies are on top of the army, so the fight stays on screen.
@export_range(0.0, 1.0, 0.05) var clash_speed_mult: float = 0.35
## How fast the run brakes and recovers (1/s).
@export_range(0.5, 30.0, 0.5) var clash_brake_sharpness: float = 6.0
## Enemies closer than this ahead of the hero (or inside the formation) count as "on the army".
@export_range(0.0, 30.0, 0.5, "suffix:m") var clash_brake_ahead: float = 6.0
## Idle enemies wake up and charge when the hero comes this close.
@export_range(1.0, 60.0, 0.5, "suffix:m") var enemy_aggro_range: float = 18.0
## Encounters are placed on the road this far ahead of the hero (beyond what the camera shows).
@export_range(20.0, 200.0, 1.0, "suffix:m") var encounter_spawn_ahead: float = 90.0
