extends Node3D
## Greybox run scene (G05 harness): drives GameSim through SimDriver and shows the anchor
## (the hero) running down the lane with interpolated motion. Warband, gates and enemies plug
## in here in later tasks; G08 refines the camera and steering feel.
##
## Controls: drag (mouse or touch) or Left/Right arrows to steer. R restarts.

const DRAG_SCREEN_FRACTION: float = 0.6 # dragging this share of the screen width crosses the whole lane
const KEY_STEER_SPEED: float = 1.6      # normalized steer units per second
const MARKER_SPACING: float = 10.0
const MARKER_COUNT: int = 12

var _driver: SimDriver
var _hero: MeshInstance3D
var _camera: Camera3D
var _markers: Array[MeshInstance3D] = []
var _label: Label


func _ready() -> void:
	_driver = SimDriver.new()
	_driver.name = "SimDriver"
	add_child(_driver)
	_driver.frame_advanced.connect(_on_frame_advanced)
	_build_view()
	_driver.start(1)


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

	_hero = MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.4
	_hero.mesh = capsule
	_hero.material_override = _flat(Color(0.95, 0.8, 0.25))
	add_child(_hero)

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
	elif event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_R:
		_driver.start(1)


func _process(delta: float) -> void:
	var keys: float = Input.get_axis("ui_left", "ui_right")
	if keys != 0.0:
		_driver.set_steer(_driver.get_steer() + keys * KEY_STEER_SPEED * delta)


func _on_frame_advanced(_steps: int) -> void:
	var sim := _driver.sim
	var p: Vector3 = sim.anchor_at(_driver.alpha)
	_hero.position = p + Vector3(0, 0.7, 0)
	_camera.position = Vector3(p.x * 0.5, 14.0, p.z + 12.0)
	_camera.look_at(Vector3(p.x * 0.5, 0.0, p.z - 12.0))
	get_node("Ground").position.z = p.z - 150.0
	var base: float = floorf(p.z / MARKER_SPACING) * MARKER_SPACING
	for i in _markers.size():
		_markers[i].position = Vector3(0, 0.01, base + MARKER_SPACING * 2.0 - MARKER_SPACING * i)
	_label.text = "tick %d   %.1f s   %.0f m\nfps %d   alpha %.2f   steer %+.2f\ndrag / arrows to steer, R restart" % [
		sim.tick, sim.elapsed(), sim.distance, Engine.get_frames_per_second(), _driver.alpha, _driver.get_steer()]
