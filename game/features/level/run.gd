extends Node3D
## Greybox run scene: drives GameSim through SimDriver and draws the warband (CrowdPresenter)
## running down the lane. Gates and enemies plug in here in later tasks; G08 refines the camera
## and steering feel.
##
## Controls: drag (mouse or touch) or Left/Right arrows to steer. R restarts.
## Debug army keys (until gates exist, G10): 1 +10 Militia, 2 +5 Archers, 3 x2 all, 4 -8,
## 5 promote Militia -> Knights. They change the sim directly, so they are NOT in the replay log.

const DRAG_SCREEN_FRACTION: float = 0.6 # dragging this share of the screen width crosses the whole lane
const KEY_STEER_SPEED: float = 1.6      # normalized steer units per second
const MARKER_SPACING: float = 10.0
const MARKER_COUNT: int = 12
const RUN_PATH := "res://data/runs/greybox_run.tres"

var _driver: SimDriver
var _run_def: RunDef
var _crowd: CrowdPresenter
var _camera: Camera3D
var _markers: Array[MeshInstance3D] = []
var _label: Label


func _ready() -> void:
	_driver = SimDriver.new()
	_driver.name = "SimDriver"
	add_child(_driver)
	_driver.frame_advanced.connect(_on_frame_advanced)
	_run_def = load(RUN_PATH) as RunDef
	_build_view()
	_restart()


func _build_view() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.75)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.65, 0.65, 0.7)
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)

	var lane_half: float = RunConfig.new().lane_half_width
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(lane_half * 2.0, 400.0)
	ground.mesh = plane
	ground.material_override = _flat(Color(0.32, 0.38, 0.3))
	ground.name = "Ground"
	add_child(ground)

	# Cross-lane stripes make forward motion visible; recycled as the run advances.
	var stripe := BoxMesh.new()
	stripe.size = Vector3(lane_half * 2.0, 0.02, 0.4)
	for i in MARKER_COUNT:
		var m := MeshInstance3D.new()
		m.mesh = stripe
		m.material_override = _flat(Color(0.42, 0.48, 0.38))
		add_child(m)
		_markers.append(m)

	_crowd = CrowdPresenter.new()
	_crowd.name = "Crowd"
	add_child(_crowd)

	_camera = Camera3D.new()
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = 60.0
	add_child(_camera)

	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(12, 12)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_label)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		var width: float = get_viewport().get_visible_rect().size.x
		_driver.set_steer(_driver.get_steer() + drag.relative.x * 2.0 / (width * DRAG_SCREEN_FRACTION))
	elif event is InputEventKey and event.pressed and not event.is_echo():
		_on_key((event as InputEventKey).keycode)


func _process(delta: float) -> void:
	var keys: float = Input.get_axis("ui_left", "ui_right")
	if keys != 0.0:
		_driver.set_steer(_driver.get_steer() + keys * KEY_STEER_SPEED * delta)


func _on_frame_advanced(_steps: int) -> void:
	var sim := _driver.sim
	var p: Vector3 = sim.anchor_at(_driver.alpha)
	_crowd.update_view(_driver.alpha, sim.elapsed() + _driver.alpha * GameSim.DT)
	_camera.position = Vector3(p.x * 0.5, 15.0, p.z + 16.0)
	_camera.look_at(Vector3(p.x * 0.5, 0.0, p.z - 8.0))
	get_node("Ground").position.z = p.z - 150.0
	var base: float = floorf(p.z / MARKER_SPACING) * MARKER_SPACING
	for i in _markers.size():
		_markers[i].position = Vector3(0, 0.01, base + MARKER_SPACING * 2.0 - MARKER_SPACING * i)
	var wb := sim.warband
	_label.text = "ARMY %d\ntick %d   %.1f s   %.0f m   fps %d\nmilitia %d  archers %d  knights %d\ndrag / arrows steer, R restart\ndebug: 1 +10M  2 +5A  3 x2  4 -8  5 promote" % [
		wb.army_count(), sim.tick, sim.elapsed(), sim.distance, Engine.get_frames_per_second(),
		wb.count_of(_type(&"militia")), wb.count_of(_type(&"archer")), wb.count_of(_type(&"knight"))]


func _restart() -> void:
	_driver.start(1, _run_def)
	_crowd.setup(_driver.sim.warband)


func _type(id: StringName) -> int:
	var types := _driver.sim.warband.types
	for t in types.size():
		if types[t].id == id:
			return t
	return -1


func _on_key(key: Key) -> void:
	var wb := _driver.sim.warband
	var at := Vector2(_driver.sim.anchor_x, _driver.sim.anchor_z)
	match key:
		KEY_R: _restart()
		KEY_1: wb.add_units(_type(&"militia"), 10, at)
		KEY_2: wb.add_units(_type(&"archer"), 5, at)
		KEY_3: wb.multiply(-1, 2.0, at)
		KEY_4: wb.remove_units(8)
		KEY_5: wb.promote(_type(&"militia"), _type(&"knight"), 3)
