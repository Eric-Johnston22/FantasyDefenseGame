extends Node3D
## Greybox run scene: drives GameSim through SimDriver and draws the warband and the horde
## (CrowdPresenter x2), gates (GatePresenter), camera (RunCamera) and steering (SteerInput).
##
## Controls: drag (mouse or touch, relative) or A/D / arrows to steer (SteerInput). R restarts.
## Gates and encounters come from the run data; pass a gate by being in its lane.
## Debug (debug builds only, G09): F3 stats overlay, ` console (help lists commands), P pause,
## . single tick, [ ] halve/double sim speed. Army keys: 1 +10 Militia, 2 +5 Archers, 3 x2 all,
## 4 -8, 5 promote Militia -> Knights. Debug changes are NOT in the replay log (sim.debug_used).

const MARKER_SPACING: float = 10.0
const MARKER_COUNT: int = 12
const RUN_PATH := "res://data/runs/greybox_run.tres"

var _driver: SimDriver
var _run_def: RunDef
var _crowd: CrowdPresenter
var _horde_view: CrowdPresenter
var _arrows: ProjectilePresenter
var _gates: GatePresenter
var _popup: Label
var _popup_tween: Tween
var _camera: RunCamera
var _steer: SteerInput
var _markers: Array[MeshInstance3D] = []
var _label: Label
var _console: DebugConsole
var _overlay: DebugOverlay
var _seed: int = 1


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

	_horde_view = CrowdPresenter.new()
	_horde_view.name = "Horde"
	add_child(_horde_view)

	_arrows = ProjectilePresenter.new()
	_arrows.name = "Arrows"
	add_child(_arrows)

	_gates = GatePresenter.new()
	_gates.name = "Gates"
	add_child(_gates)

	_camera = RunCamera.new()
	_camera.name = "RunCamera"
	add_child(_camera)

	_steer = SteerInput.new()
	_steer.name = "SteerInput"
	_steer.target = _driver
	add_child(_steer)

	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(12, 12)
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_label)
	_popup = Label.new()
	_popup.position = Vector2(0, 330)
	_popup.size = Vector2(720, 120)
	_popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup.add_theme_font_size_override("font_size", 54)
	_popup.add_theme_color_override("font_outline_color", Color.BLACK)
	_popup.add_theme_constant_override("outline_size", 12)
	_popup.modulate.a = 0.0
	layer.add_child(_popup)

	if OS.is_debug_build():
		_overlay = DebugOverlay.new()
		_overlay.name = "DebugOverlay"
		_overlay.driver = _driver
		add_child(_overlay)
		_console = DebugConsole.new()
		_console.name = "DebugConsole"
		_console.driver = _driver
		add_child(_console)
		_console.toggled.connect(func(open: bool) -> void: _steer.enabled = not open)
		_console.register("restart", "restart [seed]: new run (same seed if none)", func(a: PackedStringArray) -> String:
			if a.size() > 0:
				_seed = a[0].to_int()
			_restart()
			return "seed %d" % _seed)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo():
		if _console != null and _console.is_open():
			return # typing into the console
		_on_key((event as InputEventKey).keycode)


func _on_frame_advanced(_steps: int) -> void:
	var sim := _driver.sim
	var p: Vector3 = sim.anchor_at(_driver.alpha)
	var now: float = sim.elapsed() + _driver.alpha * GameSim.DT
	_crowd.update_view(_driver.alpha, now)
	_horde_view.update_view(_driver.alpha, now)
	_arrows.update_view(_driver.alpha)
	_camera.follow(p, sim.warband.formation_depth, sim.config.run_speed, sim.config.lane_half_width, get_process_delta_time())
	_gates.update_view(p.z, get_process_delta_time())
	_show_events(sim.events.drain())
	var fire: RuneDef = sim.runes_by_role[UnitDef.Role.RANGED]
	_crowd.set_role_glow(UnitDef.Role.RANGED, Color(1.0, 0.45, 0.1, 0.8) if fire != null else Color(0, 0, 0, 0))
	get_node("Ground").position.z = p.z - 150.0
	var base: float = floorf(p.z / MARKER_SPACING) * MARKER_SPACING
	for i in _markers.size():
		_markers[i].position = Vector3(0, 0.01, base + MARKER_SPACING * 2.0 - MARKER_SPACING * i)
	var wb := sim.warband
	var cb := sim.combat
	_label.text = "ARMY %d   seg %d/%d%s%s\nMilitia %d  Archers %d  Knights %d   enemies %d" % [
		wb.army_count(), sim.gates.segment_at(sim.distance) + 1, sim.gates.segment_start.size() - 1,
		"   FIRE ARROWS" if fire != null else "", "   HERO DOWN" if cb.hero_dead else "",
		wb.count_of(_type(&"militia")), wb.count_of(_type(&"archer")), wb.count_of(_type(&"knight")),
		sim.horde.alive_count()]


func _restart() -> void:
	_driver.start(_seed, _run_def)
	_crowd.setup(_driver.sim.warband, Warband.DIE_TIME)
	_horde_view.setup(_driver.sim.horde, Horde.DIE_TIME)
	_arrows.setup(_driver.sim.combat.projectiles)
	_camera.reset_view()
	_gates.setup(_driver.sim)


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
		KEY_F3:
			if _overlay != null: _overlay.toggle()
		KEY_P: _driver.paused = not _driver.paused
		KEY_PERIOD:
			_driver.paused = true
			_driver.step_once()
		KEY_BRACKETLEFT: _driver.time_scale = maxf(0.125, _driver.time_scale * 0.5)
		KEY_BRACKETRIGHT: _driver.time_scale = minf(16.0, _driver.time_scale * 2.0)
	if key >= KEY_1 and key <= KEY_5:
		_driver.sim.debug_used = true


func _show_events(events: Array[Dictionary]) -> void:
	for e in events:
		match e["kind"]:
			&"gate_passed":
				var delta: int = e["army_after"] - e["army_before"]
				var good: bool = delta >= 0
				_popup.text = "%s\narmy %d -> %d" % [String(e["label"]), e["army_before"], e["army_after"]]
				_popup.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if good else Color(1.0, 0.5, 0.45))
				_flash_popup()
			&"gate_flipped":
				_popup.text = "Cursed gate cleansed!"
				_popup.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
				_flash_popup()
			&"encounter_cleared":
				_popup.text = "Horde broken!"
				_popup.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
				_flash_popup()
			&"hero_died":
				_popup.text = "The hero has fallen"
				_popup.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
				_flash_popup()


func _flash_popup() -> void:
	if _popup_tween != null:
		_popup_tween.kill()
	_popup.modulate.a = 1.0
	_popup.scale = Vector2(1.15, 1.15)
	_popup.pivot_offset = _popup.size * 0.5
	_popup_tween = create_tween()
	_popup_tween.tween_property(_popup, "scale", Vector2.ONE, 0.2)
	_popup_tween.tween_interval(0.9)
	_popup_tween.tween_property(_popup, "modulate:a", 0.0, 0.4)
