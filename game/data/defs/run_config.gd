class_name RunConfig
extends Resource
## Run-wide tuning (greybox values from docs/production/greybox-plan.md, "Pacing").
## A Resource so it can live as a .tres for designers; treat it as read-only during a run.

## Defense layout (decision D11, 2026-12-13): the army holds a line in front of its keep and only
## shifts sideways. The run is a timeline: gates slide toward the army down the two side lanes at
## `run_speed`, horde waves march down the middle lane at their own speed and swing out to the army.

## Speed of the run timeline, metres per second: how fast gates slide toward the army (8 m/s,
## gates readable ~3 s ahead).
@export var run_speed: float = 8.0
## Half of the road width in metres: three lanes (left gates | horde | right gates) of 6 m.
@export var lane_half_width: float = 9.0
## How far the anchor (hero / formation centre) may move from the road centre, metres
## (to the middle of a side lane).
@export var steer_limit: float = 6.0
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

@export_group("Waves")
## A marching wave leaves the middle lane and swings toward the army when it is this close.
@export_range(1.0, 60.0, 0.5, "suffix:m") var enemy_aggro_range: float = 18.0
## Waves appear this far ahead of the army (just past the top of the screen) and march in.
@export_range(10.0, 200.0, 1.0, "suffix:m") var encounter_spawn_ahead: float = 42.0
## Metres of road ahead of the army the camera keeps on screen.
@export_range(10.0, 80.0, 1.0, "suffix:m") var view_ahead_m: float = 34.0

@export_group("Gates")
## Hero bolts that hit a +N / -N gate grow it by 1 every this many hits. A cursed -N gate climbs
## toward 0 and flips into its reward when it gets there. Multiply / promote / rune gates don't grow.
@export_range(1, 20) var gate_hits_per_point: int = 2
## An add gate grows by at most max(gate_growth_min, amount * gate_growth_mult).
@export_range(0.0, 5.0, 0.1) var gate_growth_mult: float = 1.0
@export_range(0, 50) var gate_growth_min: int = 5

@export_group("Siege")
## Attack type x armor type (D25). Empty = DamageTable's defaults.
@export var damage_table: DamageTable
## Ring HP: outer wall, inner wall, keep (docs/siege-design.md). Walls are Fortified, armor 0.
@export var ring_hp: PackedInt32Array = PackedInt32Array([1500, 1900, 2300]) # balance pass D27 (was 800/1000/1200)
## Distance between rings, metres (each ring is further behind the outer wall at z = 0). The camera
## frames the standing wall and the one behind it, so the keep shows once you fall back to it.
@export_range(4.0, 40.0, 0.5, "suffix:m") var ring_gap: float = 16.0
## Gap between the army's back rank and the standing ring, metres.
@export_range(0.0, 10.0, 0.1, "suffix:m") var army_wall_gap: float = 1.5
## Waves appear this far in front of the standing wall (just past the top of the screen).
@export_range(10.0, 200.0, 1.0, "suffix:m") var wave_spawn_ahead: float = 30.0
## Siege camera: how much of the field in front of the standing wall, and of its courtyard behind
## it, stays on screen (playtest 2026-12-17: "only see the first courtyard + wall").
@export_range(5.0, 60.0, 0.5, "suffix:m") var siege_view_ahead_m: float = 20.0
@export_range(0.0, 16.0, 0.5, "suffix:m") var siege_view_behind_m: float = 6.0
## Enemies march this much faster in a siege than their EnemyDef speed (they have no army to
## catch up with, only a wall to reach).
@export_range(0.5, 3.0, 0.05) var march_speed_mult: float = 1.35
## The hero stands on the keep (the last ring) and shoots down the army's lane from there; its
## gun reaches this far in a siege (it would not reach the outer wall's field otherwise).
@export_range(10.0, 120.0, 1.0, "suffix:m") var siege_hero_gun_range: float = 56.0
## Enemies only fight a soldier that is this close (blocking them); otherwise they go for the wall.
@export_range(0.5, 20.0, 0.5, "suffix:m") var enemy_block_range: float = 4.0
## Tower slots on every wall: left and right this far from the centre, plus the gatehouse in the
## middle (the keep's gatehouse is the hero's post, so the keep has two slots).
@export_range(1.0, 12.0, 0.5, "suffix:m") var wall_slot_x: float = 6.0
## Pause between picking a card and the wave (READY skips it).
@export_range(0.0, 30.0, 0.5, "suffix:s") var build_prep_s: float = 2.0
## The army's line is this many ranks deep per band and widens with its size until it fills the
## road (one wide lane); only a bigger army than that grows deeper.
@export_range(1, 6) var siege_line_rows: int = 2

@export_group("Vanguard")
## The army outside the walls can only be reinforced this many times a run (soldier and Knights'
## Hall cards are vanguard orders; once spent, or once the vanguard is gone, they leave the draft).
@export_range(0, 10) var vanguard_orders: int = 3
## Glory: +1 for every wave cleared while the vanguard still holds the field. Bonuses unlock at
## these totals: towers hit harder, walls get tougher, the hero is empowered.
@export_range(1, 10) var glory_towers_at: int = 1
@export_range(1.0, 3.0, 0.05) var glory_tower_damage_mult: float = 1.1
@export_range(1, 10) var glory_walls_at: int = 3
@export_range(1.0, 3.0, 0.05) var glory_wall_hp_mult: float = 1.2
@export_range(1, 10) var glory_hero_at: int = 5
@export_range(1.0, 5.0, 0.25) var glory_hero_damage_mult: float = 2.0

@export_group("Wall defence")
## Grappling hooks (kobolds): thrown from this far in front of the wall, climbed in this long.
@export_range(0.5, 6.0, 0.1, "suffix:m") var hook_reach_m: float = 3.5
@export_range(0.1, 5.0, 0.1, "suffix:s") var hook_climb_s: float = 0.7
## Catapult rocks: flight speed; where one lands on the wall walk it kills or hurts the defenders
## within this radius.
@export_range(4.0, 40.0, 0.5, "suffix:m/s") var rock_speed: float = 14.0
@export_range(0.0, 5.0, 0.1, "suffix:m") var rock_splash_m: float = 1.6
@export_range(0.0, 200.0, 1.0) var rock_splash_damage: float = 25.0
## Every wall has three sections (left, gate, right), each held by a company: melee on the wall walk
## and archers. The courtyard reserve guards the gate and plugs breaches. Sound the Retreat adds the
## vanguard's survivors to them (archers to the companies, the rest to the reserve).
@export_range(0, 30) var company_melee: int = 6
@export_range(0, 30) var company_archers: int = 4
@export_range(0, 60) var courtyard_reserve: int = 10
## Seconds a climbing enemy needs to get up a ladder onto the wall walk.
@export_range(0.5, 10.0, 0.1, "suffix:s") var climb_time_s: float = 3.0 # balance pass D27 (was 1.5): the walk archers get time to shoot climbers
## A section counts as scaled while anyone climbs it or stands on its walk, and this long after.
@export_range(0.0, 10.0, 0.5, "suffix:s") var scaled_hold_s: float = 2.0
## Archers on the wall walk shoot direct, their range + this (the height).
@export_range(0.0, 20.0, 0.5, "suffix:m") var wall_archer_range_bonus: float = 4.0
## Archers in the courtyard shoot indirect over the wall: longer range (+ this), but they can't hit
## anything within `indirect_dead_zone` m in front of the wall, and land on target only this often.
@export_range(0.0, 30.0, 0.5, "suffix:m") var indirect_range_bonus: float = 10.0
@export_range(0.0, 20.0, 0.5, "suffix:m") var indirect_dead_zone: float = 5.0
@export_range(0.0, 1.0, 0.05) var indirect_hit_chance: float = 0.6
## Seconds between re-assigning the courtyard reserve to breaches (keeps them from dithering).
@export_range(0.1, 5.0, 0.1, "suffix:s") var reserve_reassign_s: float = 0.5
## How fast the army falls back to the next ring, m/s.
@export_range(1.0, 30.0, 0.5, "suffix:m/s") var fall_back_speed: float = 8.0

@export_group("Brace and Charge")
## Siege abilities are taps (autochess combat: the fight runs itself, you time the abilities).
## Brace: shields locked for brace_duration_s. Volley: archers and towers shoot volley_rate_mult x
## as fast for volley_duration_s.
@export_range(0.5, 20.0, 0.5, "suffix:s") var brace_duration_s: float = 4.0
@export_range(0.0, 60.0, 0.5, "suffix:s") var brace_cooldown_s: float = 10.0
@export_range(0.5, 20.0, 0.5, "suffix:s") var volley_duration_s: float = 3.0
@export_range(1.0, 10.0, 0.5) var volley_rate_mult: float = 3.0
@export_range(0.0, 60.0, 0.5, "suffix:s") var volley_cooldown_s: float = 12.0
## Holding Brace: melee soldiers lock shields in their slots and take / deal this share of damage.
@export_range(0.0, 1.0, 0.05) var brace_damage_taken: float = 0.5
@export_range(0.0, 1.0, 0.05) var brace_damage_dealt: float = 0.5
## Tapping Charge: every melee soldier strikes the nearest enemy within `charge_reach` for
## `charge_damage_mult` x its damage and knocks everything it reaches back. Then a cooldown.
@export_range(0.5, 10.0, 0.1, "suffix:m") var charge_reach: float = 3.0
@export_range(1.0, 10.0, 0.5) var charge_damage_mult: float = 3.0
@export_range(0.0, 30.0, 0.5, "suffix:m/s") var charge_knockback: float = 9.0
@export_range(0.5, 30.0, 0.5, "suffix:s") var charge_cooldown_s: float = 6.0
## How far and how long the line lunges forward (looks; the hit lands on the tap).
@export_range(0.0, 5.0, 0.1, "suffix:m") var charge_lunge_m: float = 1.5
@export_range(0.05, 2.0, 0.05, "suffix:s") var charge_lunge_s: float = 0.4
