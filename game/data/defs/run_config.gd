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
