class_name RunCamera
extends Camera3D
## Portrait run camera (godot-engine 3d-rendering-mobile.md §2, game-design game-feel.md §3).
## KEEP_WIDTH so the road width is fixed on every phone. Each frame it solves for the distance and
## look point that fit both the whole army and `front_m` of road ahead (where gates and waves come
## from) inside the screen band between the HUD (top) and the thumb zone (bottom), and the full road
## width at the army. Zoom changes are smoothed. In the defense layout (D11) the army holds its line,
## so the camera only re-frames as the army grows deeper.

@export_range(20.0, 80.0, 1.0, "suffix:°") var pitch_deg: float = 50.0
@export_range(30.0, 90.0, 1.0, "suffix:°") var h_fov: float = 55.0
## Screen share reserved at the top for the HUD, and at the bottom for the steering thumb.
@export_range(0.0, 0.4, 0.01) var hud_top_frac: float = 0.12
@export_range(0.0, 0.4, 0.01) var thumb_bottom_frac: float = 0.18
## Extra room around the lane edges, metres.
@export var side_margin: float = 0.6
@export var min_distance: float = 10.0
@export var max_distance: float = 45.0
@export var zoom_sharpness: float = 2.5
@export var x_sharpness: float = 6.0
## How much of the hero's sideways movement the camera follows (0 = fixed on the road centre, so
## both gate lanes stay in view).
@export_range(0.0, 1.0, 0.05) var x_follow: float = 0.0

var _dist: float = -1.0
var _look_offset: float = 0.0
var _x: float = 0.0


func _ready() -> void:
	keep_aspect = Camera3D.KEEP_WIDTH
	fov = h_fov
	near = 0.3
	far = 140.0


## Solves the framing. `front` and `back` are distances (m) ahead of / behind the anchor that must
## be visible. Returns Vector2(camera distance to the look point, look point offset along Z from
## the anchor; negative = ahead). Pure maths, static for tests.
static func solve(front: float, back: float, aspect_w_over_h: float, pitch: float, hfov_deg: float,
		top_frac: float, bottom_frac: float, lane_half: float) -> Vector2:
	var s: float = sin(pitch)
	var c: float = cos(pitch)
	var t: float = tan(deg_to_rad(hfov_deg) * 0.5) / aspect_w_over_h # tan(vertical half-fov)
	var t_top: float = t * (1.0 - 2.0 * top_frac)
	var t_bot: float = t * (1.0 - 2.0 * bottom_frac)
	var span: float = front + back
	# A ground point f metres ahead of the look point is visible above centre if
	# f*s / (d + f*c) <= t_top, i.e. d >= f*a. A point b behind it: d >= b*bb. Balance f + b = span.
	var a: float = (s - t_top * c) / t_top
	var bb: float = (s + t_bot * c) / t_bot
	var f: float
	var d: float
	if a <= 0.0:
		f = span # the allowed band reaches the horizon: anything ahead is visible
		d = 0.0
	else:
		f = span * bb / (a + bb)
		d = f * a
	# The lane must fit the width at the bottom edge (the nearest framed point, where the view is
	# narrowest). If that pushes the camera back, the bottom edge stays on the rearmost framed point
	# and the extra view goes ahead (more road in front, where the enemies come from).
	var depth_needed: float = lane_half / tan(deg_to_rad(hfov_deg) * 0.5)
	if a > 0.0 and c < bb:
		d = maxf(d, depth_needed / (1.0 - c / bb))
	else:
		d = maxf(d, depth_needed + (span - f) * c)
		return Vector2(d, -(front - f))
	return Vector2(d, back - d / bb)


## `front_m`: metres of road ahead of the anchor to keep on screen (RunConfig.view_ahead_m).
func follow(anchor: Vector3, army_depth: float, front_m: float, lane_half: float, delta: float) -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = vp_size.x / maxf(1.0, vp_size.y)
	var sol := RunCamera.solve(front_m, army_depth + 1.0, aspect, deg_to_rad(pitch_deg),
			h_fov, hud_top_frac, thumb_bottom_frac, lane_half + side_margin)
	var want_d: float = clampf(sol.x, min_distance, max_distance)
	if _dist < 0.0 or delta <= 0.0: # first frame: snap
		_dist = want_d
		_look_offset = sol.y
		_x = anchor.x * x_follow
	else:
		var kz: float = 1.0 - exp(-zoom_sharpness * delta)
		_dist = lerpf(_dist, want_d, kz)
		_look_offset = lerpf(_look_offset, sol.y, kz)
		_x = lerpf(_x, anchor.x * x_follow, 1.0 - exp(-x_sharpness * delta))
	var look := Vector3(_x, 0.0, anchor.z + _look_offset)
	var p: float = deg_to_rad(pitch_deg)
	position = look + Vector3(0.0, sin(p), cos(p)) * _dist
	look_at(look, Vector3.UP)


## Forget the smoothed state (restart / teleport).
func reset_view() -> void:
	_dist = -1.0
