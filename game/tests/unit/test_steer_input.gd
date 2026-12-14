extends GutTest
## SteerInput (G08): relative drag, hold on release, one finger, touch-only, taps, absolute mode.

const W: float = 400.0 # screen width used by the tests

var driver: SimDriver
var steer: SteerInput


func before_each() -> void:
	driver = SimDriver.new()
	add_child_autofree(driver)
	driver.set_process(false)
	driver.start(1)
	steer = SteerInput.new()
	steer.target = driver
	add_child_autofree(steer)
	steer.set_process(false)


func _touch(pressed: bool, x: float = 100.0, index: int = 0) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.pressed = pressed
	e.index = index
	e.position = Vector2(x, 900)
	return e


func _drag(dx: float, index: int = 0, x: float = 100.0) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.relative = Vector2(dx, 0)
	e.screen_relative = Vector2(dx, 0)
	e.position = Vector2(x, 900)
	return e


func test_relative_drag_moves_by_finger_delta() -> void:
	steer.handle(_touch(true), W)
	var sweep: float = W * steer.screen_fraction_per_sweep
	steer.handle(_drag(sweep * 0.25), W) # a quarter sweep = half the range from centre
	assert_almost_eq(driver.get_steer(), 0.5, 0.002)
	steer.handle(_drag(-sweep * 0.5), W)
	assert_almost_eq(driver.get_steer(), -0.5, 0.002)


func test_steer_clamps_at_the_lane_edge() -> void:
	steer.handle(_touch(true), W)
	steer.handle(_drag(W * 5.0), W)
	assert_eq(driver.get_steer(), 1.0)


func test_release_holds_position() -> void:
	steer.handle(_touch(true), W)
	steer.handle(_drag(60.0), W)
	var held: float = driver.get_steer()
	steer.handle(_touch(false), W)
	driver.advance(1.0 / 30.0)
	assert_eq(driver.get_steer(), held)
	steer.handle(_touch(true, 350.0), W) # touching again elsewhere doesn't jump (relative mode)
	assert_eq(driver.get_steer(), held)


func test_drag_without_a_touch_is_ignored() -> void:
	assert_false(steer.handle(_drag(80.0), W))
	assert_eq(driver.get_steer(), 0.0)


func test_second_finger_is_ignored() -> void:
	steer.handle(_touch(true, 100.0, 0), W)
	steer.handle(_touch(true, 300.0, 1), W)
	steer.handle(_drag(80.0, 1), W)
	assert_eq(driver.get_steer(), 0.0)


func test_mouse_events_are_not_steering() -> void:
	# emulate_touch_from_mouse delivers mouse AND touch events; only touch may steer.
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(100, 0)
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	assert_false(steer.handle(m, W))
	assert_eq(driver.get_steer(), 0.0)


func test_tap_vs_drag() -> void:
	watch_signals(steer)
	steer.handle(_touch(true), W)
	steer.handle(_drag(4.0), W)
	steer.handle(_touch(false), W)
	assert_signal_emit_count(steer, "tapped", 1)
	steer.handle(_touch(true), W)
	steer.handle(_drag(40.0), W)
	steer.handle(_touch(false), W)
	assert_signal_emit_count(steer, "tapped", 1, "a drag is not a tap")


func test_absolute_mode_follows_finger() -> void:
	steer.mode = SteerInput.Mode.ABSOLUTE
	steer.handle(_touch(true, W * 0.75), W)
	assert_almost_eq(driver.get_steer(), 0.5, 0.002)
	steer.handle(_drag(10.0, 0, W * 0.25), W)
	assert_almost_eq(driver.get_steer(), -0.5, 0.002)


func test_precision_is_far_finer_than_a_sixth_of_a_lane() -> void:
	# mobile-ux.md: never require precision tighter than 1/6 of a lane; one pixel must be much finer.
	var cfg := RunConfig.new()
	var metres_per_px: float = 2.0 / (W * steer.screen_fraction_per_sweep) * cfg.steer_limit
	var gate_lane: float = cfg.lane_half_width # two gate lanes across the road
	assert_lt(metres_per_px, gate_lane / 6.0 / 10.0)
