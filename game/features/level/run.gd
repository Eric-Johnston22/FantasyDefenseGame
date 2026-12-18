extends Node3D
## Greybox run scene: drives GameSim through SimDriver and draws the warband and the horde
## (CrowdPresenter x2), camera (RunCamera) and steering (SteerInput). It boots the siege run
## (docs/siege-design.md): FortressPresenter draws walls, gatehouses and the towers on them, DraftPanel shows
## the cards between waves. The runner run (greybox_run.tres, gates) still works: set RUN_PATH.
##
## Controls (siege, autochess style): between waves tap a card; a tower card then wants a glowing
## slot on a wall (left, gatehouse, right). The army holds one wide road and spreads across it as it grows. The fight runs
## itself: tap BRACE (S), VOLLEY (E / V) and CHARGE (Space) when they count. The hero holds the
## keep and only fires once the horde breaks through to it. R restarts.
## (Runner: drag / A D to steer, hold BRACE.)
## Debug (debug builds only, G09): F3 stats overlay, ` console (help lists commands), P pause,
## . single tick, [ ] halve/double sim speed. Army keys: 1 +10 Militia, 2 +5 Archers, 3 x2 all,
## 4 -8, 5 promote Militia -> Knights. Debug changes are NOT in the replay log (sim.debug_used).

const ROAD_LENGTH: float = 220.0
## The road starts this far behind the army's line (z = 0) and runs ahead toward -Z.
const ROAD_BEHIND: float = 90.0
## The keep's wall, behind the army.
## The keep's wall stands just behind the army's back rank (never closer than KEEP_MIN_Z), so the
## army is always seen backed up against it; it steps back as the army grows deeper.
const KEEP_MIN_Z: float = 4.0
const KEEP_GAP: float = 1.6
const RUN_PATH := "res://data/runs/siege_run.tres"
## Grass beyond the road edge, metres each side.
const VERGE: float = 7.0

var _driver: SimDriver
var _run_def: RunDef
var _keep: Node3D
var _crowd: CrowdPresenter
var _horde_view: CrowdPresenter
var _arrows: ProjectilePresenter
var _gates: GatePresenter
var _fortress: FortressPresenter
var _draft: DraftPanel
## Offer slot of a build card waiting for its spot (-1 = none).
var _placing_slot: int = -1

var _draft_id: int = 0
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
	var grass := MeshInstance3D.new() # the field either side of the road
	var grass_plane := PlaneMesh.new()
	grass_plane.size = Vector2((lane_half + VERGE) * 2.0, ROAD_LENGTH)
	grass.mesh = grass_plane
	grass.material_override = _flat(Color(0.36, 0.48, 0.3))
	grass.position = Vector3(0.0, -0.01, ROAD_BEHIND - ROAD_LENGTH * 0.5)
	add_child(grass)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(lane_half * 2.0, ROAD_LENGTH)
	ground.mesh = plane
	ground.material_override = _flat(Color(0.45, 0.42, 0.34)) # packed earth road
	ground.position.z = ROAD_BEHIND - ROAD_LENGTH * 0.5
	ground.name = "Ground"
	add_child(ground)
	if not _run_def.is_siege(): # runner: three lanes (gates | horde | gates); a siege is one wide road
		var middle := MeshInstance3D.new() # the horde's lane, a shade darker (trampled)
		var middle_plane := PlaneMesh.new()
		middle_plane.size = Vector2(lane_half * 2.0 / 3.0, ROAD_LENGTH)
		middle.mesh = middle_plane
		middle.material_override = _flat(Color(0.41, 0.38, 0.31))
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

	_fortress = FortressPresenter.new()
	_fortress.name = "Fortress"
	add_child(_fortress)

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
	_stance.siege = _run_def.is_siege()
	layer.add_child(_stance)
	_draft = DraftPanel.new()
	_draft.name = "DraftPanel"
	layer.add_child(_draft)
	_draft.chosen.connect(_on_card_chosen)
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
	if event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and _siege_tap((event as InputEventMouseButton).position):
		get_viewport().set_input_as_handled()
		return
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
	_keep.visible = sim.fortress == null
	var frame_half: float = sim.config.lane_half_width
	var front_m: float = sim.config.view_ahead_m
	if sim.fortress != null:
		# Siege: frame the standing wall's courtyard (bottom) and the field the vanguard holds (top);
		# hordes march in from off the top edge. The keep comes into view once it is the standing wall.
		var f := sim.fortress
		keep_z = f.standing_z() + Fortress.WALL_DEPTH + sim.config.siege_view_behind_m - p.z
		front_m = p.z - (f.standing_z() - sim.config.siege_view_ahead_m)
		frame_half += 0.3 # the road's edges; the walls' corner towers may crop
		_fortress.update_view(get_process_delta_time(), _driver.alpha)
		_update_draft(sim)
	# Frame the army and the wall behind it (the wall's front face; its depth may crop).
	_camera.follow(p, keep_z, front_m, frame_half, get_process_delta_time())
	_gates.update_view(sim.distance_at(_driver.alpha), get_process_delta_time())
	_show_events(sim.events.drain())
	var fire: RuneDef = sim.runes_by_role[UnitDef.Role.RANGED]
	_crowd.set_role_glow(UnitDef.Role.RANGED, Color(1.0, 0.45, 0.1, 0.8) if fire != null else Color(0, 0, 0, 0))
	var wb := sim.warband
	var cb := sim.combat
	var head: String
	if sim.director != null:
		var f := sim.fortress
		var walls := PackedStringArray()
		for k in f.ring_z.size():
			var wall_name: String = ["Outer", "Inner", "Keep"][mini(k, 2)]
			walls.append("%s %d" % [wall_name, int(ceilf(f.hp[k]))] if k >= f.ring else "%s --" % wall_name)
		head = "WAVE %d/%d  %s\n%s" % [mini(sim.director.wave + 1, sim.director.wave_count()), sim.director.wave_count(),
			_phase_text(sim.director.phase), "   ".join(walls)]
	else:
		head = "seg %d/%d" % [sim.gates.segment_at(sim.distance) + 1, sim.gates.segment_start.size() - 1]
	var army: String = "ARMY %d" % wb.army_count()
	if sim.director != null:
		head += "\n" + _vanguard_text(sim)
		army = "VANGUARD %d   WALLS %d  reserve %d" % [wb.field_count(), wb.posted_count(Warband.Post.WALL)
			+ wb.posted_count(Warband.Post.ARCHER), wb.posted_count(Warband.Post.RESERVE)]
	_label.text = "%s\n%s%s%s   Militia %d  Archers %d  Knights %d   enemies %d" % [
		head, army, "   FIRE ARROWS" if fire != null else "", "   HERO DOWN" if cb.hero_dead else "",
		wb.count_of(_type(&"militia")), wb.count_of(_type(&"archer")), wb.count_of(_type(&"knight")),
		sim.horde.alive_count()]


## "Glory 2 (next: walls +20% at 3)   orders 1/3" or what became of the vanguard.
func _vanguard_text(sim: GameSim) -> String:
	var nxt: Array = sim.next_glory_bonus()
	var glory: String = "GLORY %d" % sim.glory + ("  (next: %s at %d)" % [nxt[1], nxt[0]] if not nxt.is_empty() else "")
	match sim.vanguard:
		GameSim.Vanguard.RETREATING: return glory + "   RETREATING"
		GameSim.Vanguard.GARRISONED: return glory + "   %d joined the walls" % sim.garrisoned
		GameSim.Vanguard.LOST: return glory + "   vanguard lost"
	return glory + "   orders %d/%d" % [sim.orders_left(), sim.config.vanguard_orders]


func _restart() -> void:
	_driver.start(_seed, _run_def)
	_crowd.setup(_driver.sim.warband, Warband.DIE_TIME)
	if _driver.sim.fortress != null: # the hero stands on the keep's wall walk
		for t in _driver.sim.warband.types.size():
			if _driver.sim.warband.types[t].is_hero:
				_crowd.set_lift(t, FortressPresenter.keep_wall_height())
	_horde_view.setup(_driver.sim.horde, Horde.DIE_TIME)
	_crowd.lift_fn = Callable()
	_horde_view.lift_fn = Callable()
	if _driver.sim.fortress != null: # siege: figures on the wall walk stand on it; climbers climb
		var sim := _driver.sim
		_crowd.lift_fn = func(i: int, p: Vector2) -> float:
			return 0.0 if sim.warband.types[sim.warband.type_idx[i]].is_hero else _fortress.walk_lift(p.x, p.y)
		_horde_view.lift_fn = func(i: int, p: Vector2) -> float:
			if sim.horde.climb_t[i] > 0.0 and not sim.fortress.fallen() \
					and sim.horde.types[sim.horde.type_idx[i]].siege == EnemyDef.Siege.NONE: # a ladder, or a siege tower's bridge
				var def: EnemyDef = sim.horde.types[sim.horde.type_idx[i]]
				var up: float = sim.config.climb_time_s if def.climbs else (sim.config.hook_climb_s if def.hooks else Horde.BRIDGE_TIME)
				return FortressPresenter.wall_height(sim.fortress.ring) * minf(1.0, sim.horde.climb_t[i] / up)
			return _fortress.walk_lift(p.x, p.y)
	_arrows.setup(_driver.sim.combat.projectiles)
	_camera.reset_view()
	_gates.setup(_driver.sim)
	_fortress.setup(_driver.sim)
	_placing_slot = -1
	_fortress.placing = false
	_draft.hide_offer()
	_draft_id += 1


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
		KEY_S, KEY_SHIFT, KEY_DOWN:
			if _stance.siege:
				_stance.request_brace()
		KEY_E, KEY_V: _stance.request_volley()
		KEY_G:
			if _stance.siege:
				_stance.request_retreat()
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
			&"card_offer":
				_draft_id += 1
			&"card_picked":
				_popup.text = String(e["title"])
				_popup.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
				_flash_popup()
			&"glory":
				_popup.text = "Wave held!  +1 Glory (%d)" % int(e["glory"]) + ("\n" + String(e["bonus"]) if String(e["bonus"]) != "" else "")
				_popup.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
				_flash_popup()
			&"retreat":
				_popup.text = "Sound the retreat!\nBack through the gate"
				_popup.add_theme_color_override("font_color", Color(1.0, 0.7, 0.5))
				_flash_popup()
			&"garrisoned":
				_popup.text = "%d soldiers join the walls\nArchers to the companies, the rest to the reserve" % int(e["n"])
				_popup.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
				_flash_popup()
			&"engines_abandoned":
				_popup.text = "The horde breaks!\nIts crews abandon %d siege engine%s" % [int(e["n"]), "" if int(e["n"]) == 1 else "s"]
				_popup.add_theme_color_override("font_color", Color(0.85, 1.0, 0.7))
				_flash_popup()
			&"vanguard_lost":
				_popup.text = "The vanguard has fallen\nThe walls stand alone"
				_popup.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
				_flash_popup()
			&"hero_joins":
				_popup.text = "The keep is all that's left!\nThe hero takes up arms"
				_popup.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
				_flash_popup()
			&"wave_started":
				_popup.text = "WAVE %d" % (int(e["wave"]) + 1)
				_popup.add_theme_color_override("font_color", Color(1.0, 0.6, 0.45))
				_flash_popup()
			&"wave_cleared":
				_popup.text = "Wave held!"
				_popup.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
				_flash_popup()
			&"ring_fell":
				_popup.text = "The %s has fallen!\nFall back!" % ["outer wall", "inner wall", "keep"][mini(int(e["ring"]), 2)]
				_popup.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
				_flash_popup()
			&"siege_won":
				_popup.text = "VICTORY\nThe keep stands.  R: again"
				_popup.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
				_flash_popup(true)
			&"siege_lost":
				_popup.text = "THE KEEP HAS FALLEN\nR: retry"
				_popup.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
				_flash_popup(true)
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


## `stay`: the message stays up (end of the siege) instead of fading.
func _flash_popup(stay: bool = false) -> void:
	if _popup_tween != null:
		_popup_tween.kill()
	_popup.modulate.a = 1.0
	_popup.scale = Vector2(1.15, 1.15)
	_popup.pivot_offset = _popup.size * 0.5
	_popup_tween = create_tween()
	_popup_tween.tween_property(_popup, "scale", Vector2.ONE, 0.2)
	if stay:
		return
	_popup_tween.tween_interval(0.9)
	_popup_tween.tween_property(_popup, "modulate:a", 0.0, 0.4)


# --- Siege draft ---------------------------------------------------------------------------------

func _phase_text(phase: WaveDirector.Phase) -> String:
	match phase:
		WaveDirector.Phase.BUILD: return "CHOOSE A CARD"
		WaveDirector.Phase.PREP: return "GET READY"
		WaveDirector.Phase.FIGHT: return "HOLD THE WALL"
		WaveDirector.Phase.WON: return "VICTORY"
	return "FALLEN"


func _update_draft(sim: GameSim) -> void:
	var d := sim.director
	_steer.enabled = false # autochess: no steering in a siege
	if d.phase != WaveDirector.Phase.BUILD:
		_draft.hide_offer()
		_placing_slot = -1
		_fortress.placing = false
		return
	if _placing_slot >= 0:
		_draft.hide_offer()
		return
	var cards: Array[CardDef] = []
	var notes := PackedStringArray()
	for k in d.offer:
		var c: CardDef = sim.run.card_pool[k]
		cards.append(c)
		notes.append("Vanguard order: %d of %d left" % [sim.orders_left(), sim.config.vanguard_orders] if c.is_vanguard_order() else "")
	var heading: String = "Before wave 1: build your keep" if d.wave == 0 else "Wave %d held! Choose a card" % d.wave
	_draft.show_offer(cards, heading + "\n" + _wave_preview(sim), _draft_id, notes)


## "Next: 45 Goblins (centre)": what the coming wave brings and from where across the road.
func _wave_preview(sim: GameSim) -> String:
	var w: WaveDef = sim.director.current_wave()
	if w == null:
		return ""
	var parts := PackedStringArray()
	for p in w.parts:
		for g in p.groups:
			parts.append("%d %s" % [g.count, g.enemy.display_name])
	return "Next: " + ", ".join(parts)


## Siege taps: a wall slot for a waiting tower card. Returns true if used.
func _siege_tap(screen: Vector2) -> bool:
	var sim := _driver.sim
	if sim == null or sim.director == null or _placing_slot < 0:
		return false
	_place_at(screen)
	return true


func _on_card_chosen(slot: int) -> void:
	var c: CardDef = _driver.sim.director.offered(slot)
	if c == null:
		return
	if c.needs_spot():
		_placing_slot = slot
		_fortress.placing = true
		_steer.enabled = false
		_draft.hide_offer()
		_popup.text = "Tap a slot on a wall"
		_popup.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
		_flash_popup(true)
	else:
		_driver.request_build(InputCommand.build_value(slot))


## Builds the waiting card on the free wall slot nearest the tap (read at wall-walk height).
func _place_at(screen: Vector2) -> void:
	var from: Vector3 = _camera.project_ray_origin(screen)
	var dir: Vector3 = _camera.project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return
	var hit: Vector3 = from + dir * ((2.4 - from.y) / dir.y)
	var spot: int = _driver.sim.fortress.free_spot_near(Vector2(hit.x, hit.z))
	_driver.request_build(InputCommand.build_value(_placing_slot, spot))
	_placing_slot = -1
	_fortress.placing = false
	_popup.modulate.a = 0.0
