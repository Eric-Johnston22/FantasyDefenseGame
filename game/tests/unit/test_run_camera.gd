extends GutTest
## RunCamera (G08): the army, ~3 s of lane ahead and the full lane width are on screen, inside the
## band between the HUD and the thumb zone, on a real 720x1280 portrait viewport.

const RUN_PATH := "res://data/runs/greybox_run.tres"

var vp: SubViewport
var cam: RunCamera


func before_each() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(720, 1280)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(vp)
	cam = RunCamera.new()
	vp.add_child(cam)
	cam.current = true


func _frame(depth: float, anchor := Vector3(0, 0, -100)) -> void:
	var cfg := RunConfig.new()
	cam.reset_view()
	cam.follow(anchor, depth, cfg.run_speed, cfg.lane_half_width, 0.0)


func _assert_framed(depth: float, anchor := Vector3(0, 0, -100), size := Vector2(720, 1280)) -> void:
	var cfg := RunConfig.new()
	var ahead := anchor + Vector3(0, 0, -cfg.run_speed * cam.look_ahead_s)
	var rear := anchor + Vector3(0, 0, depth + 1.0)
	var top_px: float = size.y * cam.hud_top_frac
	var bottom_px: float = size.y * (1.0 - cam.thumb_bottom_frac)
	var tol: float = 2.0
	assert_false(cam.is_position_behind(rear))
	var ahead_px: Vector2 = cam.unproject_position(ahead)
	var rear_px: Vector2 = cam.unproject_position(rear)
	assert_true(ahead_px.y >= top_px - tol, "lane ahead hidden under the HUD: y=%.0f" % ahead_px.y)
	assert_true(rear_px.y <= bottom_px + tol, "army rear under the thumb: y=%.0f (depth %.1f)" % [rear_px.y, depth])
	for side: float in [-1.0, 1.0]:
		var edge := rear + Vector3(side * cfg.lane_half_width, 0, 0)
		var x: float = cam.unproject_position(edge).x
		assert_true(x >= -tol and x <= size.x + tol, "lane edge off screen: x=%.0f" % x)


func test_frames_the_starting_army() -> void:
	var sim := GameSim.new(1, load(RUN_PATH) as RunDef)
	assert_gt(sim.warband.formation_depth, 1.0)
	_frame(sim.warband.formation_depth)
	_assert_framed(sim.warband.formation_depth)


func test_frames_a_huge_army() -> void:
	_frame(30.0)
	_assert_framed(30.0)


func test_frames_on_a_tall_phone_and_a_tablet() -> void:
	for size: Vector2i in [Vector2i(720, 1560), Vector2i(960, 1280)]:
		vp.size = size
		_frame(8.0)
		_assert_framed(8.0, Vector3(0, 0, -100), Vector2(size))


func test_bigger_army_never_zooms_in() -> void:
	var last: float = 0.0
	for depth: float in [0.0, 4.0, 10.0, 20.0, 40.0]:
		var d: float = RunCamera.solve(24.0, depth + 1.0, 0.5625, deg_to_rad(50.0), 55.0, 0.12, 0.18, 6.6).x
		assert_true(d >= last - 0.0001, "distance shrank as the army grew")
		last = d


func test_formation_depth_grows_with_the_army() -> void:
	var sim := GameSim.new(1, load(RUN_PATH) as RunDef)
	var before: float = sim.warband.formation_depth
	sim.warband.add_units(1, 100, Vector2.ZERO)
	sim.step(InputCommand.make(0, 0))
	assert_gt(sim.warband.formation_depth, before + 3.0)


func test_zoom_is_smoothed() -> void:
	_frame(2.0)
	var d0: float = cam.position.distance_to(Vector3(0, 0, -100))
	var cfg := RunConfig.new()
	cam.follow(Vector3(0, 0, -100), 40.0, cfg.run_speed, cfg.lane_half_width, 1.0 / 60.0)
	var d1: float = cam.position.distance_to(Vector3(0, 0, -100))
	_frame(40.0)
	var d_target: float = cam.position.distance_to(Vector3(0, 0, -100))
	assert_true(d1 > d0 and d1 < d_target, "one frame should move part of the way, not snap")
