extends Node3D
## Greybox run scene: drives GameSim through SimDriver and draws the warband and the horde
## (CrowdPresenter x2), gates (GatePresenter), camera (RunCamera) and steering (SteerInput).
##
## Controls: drag (mouse or touch, relative) or A/D / Left/Right to steer (SteerInput). R restarts.
## The hero auto-fires down its lane: shoot a +N / -N gate to grow it. BRACE (hold; Shift / S /
## Down) and CHARGE (tap; Space / W / Up) are the melee line's buttons (StanceButtons).
## Gates and encounters come from the run data; take a gate by being in its lane when it arrives.
## Debug (debug builds only, G09): F3 stats overlay, ` console (help lists commands), P pause,
## . single tick, [ ] halve/double sim speed. Army keys: 1 +10 Militia, 2 +5 Archers, 3 x2 all,
## 4 -8, 5 promote Militia -> Knights. Debug changes are NOT in the replay log (sim.debug_used).

const ROAD_LENGTH: float = 160.0
## The road starts this far behind the army's line (z = 0) and runs ahead toward -Z.
const ROAD_BEHIND: float = 26.0
## The keep's wall, behind the army.
## The keep's wall stands just behind the army's back rank (never closer than KEEP_MIN_Z), so the
## army is always seen backed up against it; it steps back as the army grows deeper.
const KEEP_MIN_Z: float = 4.0
const KEEP_GAP: float = 1.6
const RUN_PATH := "res://data/runs/greybox_run.tres"

var _driver: SimDriver
var _run_def: RunDef
var _keep: Node3D
var _crowd: CrowdPresenter
var _horde_view: CrowdPresenter
var _arrows: ProjectilePresenter
var _gates: GatePresenter
var _popup: Label
var _popup_tween: Tween
var _camera: RunCamera
var _steer: SteerInput
var _label: Label
var _stance: StanceButtons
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

	# Defense layout (D11): a static road of three lanes (left gates | horde | right gates) running
	# from the keep behind the army out to where the waves come from.
	var lane_half: float = RunConfig.new().lane_half_width
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(lane_half * 2.0, ROAD_LENGTH)
	ground.mesh = plane
	ground.material_override = _flat(Color(0.32, 0.38, 0.3))
	ground.position.z = ROAD_BEHIND - ROAD_LENGTH * 0.5
	ground.name = "Ground"
	add_child(ground)
	var middle := MeshInstance3D.new() # the horde's lane, a shade darker (trampled)
	var middle_plane := PlaneMesh.new()
	middle_plane.size = Vector2(lane_half * 2.0 / 3.0, ROAD_LENGTH)
	middle.mesh = middle_plane
	middle.material_override = _flat(Color(0.29, 0.33, 0.27))
	middle.position = Vector3(0.0, 0.005, ground.position.z)
	add_child(middle)
	for x: float in [-lane_half / 3.0, lane_half / 3.0]: # lane lines
		var line := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.18, 0.02, ROAD_LENGTH)
		line.mesh = box
		line.material_override = _flat(Color(0.5, 0.55, 0.45))
		line.position = Vector3(x, 0.01, ground.position.z)
		add_child(line)
	_build_keep(lane_half)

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
	_stance = StanceButtons.new()
	_stance.name = "StanceButtons"
	_stance.driver = _driver
	layer.add_child(_stance)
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


## Greybox keep: a wall across the road behind the army with a tower at each end and a gatehouse.
func _build_keep(lane_half: float) -> void:
	var stone := _flat(Color(0.55, 0.53, 0.5))
	_keep = Node3D.new()
	_keep.name = "Keep"
	add_child(_keep)
	var parts: Array = [
		[Vector3(lane_half * 2.0 + 2.0, 1.4, 1.2), Vector3(0.0, 0.7, 0.6)],
		[Vector3(2.2, 2.6, 2.2), Vector3(-lane_half - 0.6, 1.3, 1.1)],
		[Vector3(2.2, 2.6, 2.2), Vector3(lane_half + 0.6, 1.3, 1.1)],
		[Vector3(3.6, 2.0, 1.8), Vector3(0.0, 1.0, 0.9)],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = p[0]
		mi.mesh = box
		mi.material_override = stone
		mi.position = p[1]
		_keep.add_child(mi)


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
	var keep_z: float = maxf(KEEP_MIN_Z, sim.warband.formation_depth + KEEP_GAP)
	_keep.position.z = sim.anchor_z + keep_z
	# Frame the army and the keep's wall behind it (the wall's front face; its depth may crop).
	_camera.follow(p, keep_z, sim.config.view_ahead_m, sim.config.lane_half_width, get_process_delta_time())
	_gates.update_view(sim.distance_at(_driver.alpha), get_process_delta_time())
	_show_events(sim.events.drain())
	var fire: RuneDef = sim.runes_by_role[UnitDef.Role.RANGED]
	_crowd.set_role_glow(UnitDef.Role.RANGED, Color(1.0, 0.45, 0.1, 0.8) if fire != null else Color(0, 0, 0, 0))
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
		KEY_SPACE, KEY_W, KEY_UP: _stance.request_charge()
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
			&"gate_grew":
				pass # the gate's number pops (GatePresenter)
			&"charge":
				var hits: int = e["hits"]
				_popup.text = "CHARGE!  %d hit" % hits if hits > 0 else "Charged at nothing"
				_popup.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35) if hits > 0 else Color(0.8, 0.8, 0.8))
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
