class_name DebugConsole
extends CanvasLayer
## Cheat console (debug builds). Backtick opens/closes it, Esc closes. Commands go through the same
## code paths as gameplay where one exists (Warband.add_units, GameSim.apply_gate-style rune set).
## Anything that changes the sim marks `sim.debug_used`: that run no longer matches its replay.
## The scene can add its own commands with register() (the run scene adds `restart`).

signal toggled(open: bool)

const MAX_LOG_LINES: int = 10
const FIRE_RUNE := "res://data/runes/fire.tres"

var driver: SimDriver
var log_lines := PackedStringArray()

var _commands: Dictionary = {} # String -> Callable(args: PackedStringArray) -> String
var _help: Dictionary = {}     # String -> String
var _panel: PanelContainer
var _log: Label
var _edit: LineEdit


func _ready() -> void:
	layer = 20
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = -330.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.05, 0.08, 0.85)
	bg.content_margin_left = 10.0
	bg.content_margin_right = 10.0
	bg.content_margin_top = 8.0
	bg.content_margin_bottom = 8.0
	_panel.add_theme_stylebox_override("panel", bg)
	add_child(_panel)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	_log = Label.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.add_theme_font_size_override("font_size", 16)
	box.add_child(_log)
	_edit = LineEdit.new()
	_edit.placeholder_text = "command (help)"
	_edit.add_theme_font_size_override("font_size", 18)
	_edit.text_submitted.connect(_on_submitted)
	box.add_child(_edit)
	_panel.visible = false
	_register_builtins()


func is_open() -> bool:
	return _panel.visible


func toggle() -> void:
	set_open(not is_open())


func set_open(open: bool) -> void:
	_panel.visible = open
	if open:
		_edit.clear()
		_edit.grab_focus()
	else:
		_edit.release_focus()
	toggled.emit(open)


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_QUOTELEFT or (k.keycode == KEY_ESCAPE and is_open()):
		set_open(k.keycode == KEY_QUOTELEFT and not is_open())
		get_viewport().set_input_as_handled()


func _on_submitted(line: String) -> void:
	_print("> " + line)
	_print(execute(line))
	_edit.clear()


func _print(s: String) -> void:
	if s.is_empty():
		return
	for l in s.split("\n"):
		log_lines.append(l)
	while log_lines.size() > MAX_LOG_LINES:
		log_lines.remove_at(0)
	_log.text = "\n".join(log_lines)


func register(cmd: String, help: String, fn: Callable) -> void:
	_commands[cmd] = fn
	_help[cmd] = help


## Runs one command line and returns its reply. Public for tests.
func execute(line: String) -> String:
	var parts: PackedStringArray = line.strip_edges().split(" ", false)
	if parts.is_empty():
		return ""
	var cmd: String = parts[0].to_lower()
	if not _commands.has(cmd):
		return "unknown: %s (try help)" % cmd
	if driver == null or driver.sim == null:
		return "no run"
	return (_commands[cmd] as Callable).call(parts.slice(1))


func _register_builtins() -> void:
	register("help", "list commands", func(_a: PackedStringArray) -> String:
		var names: Array = _commands.keys()
		names.sort()
		var out := PackedStringArray()
		for n in names:
			out.append("%s - %s" % [n, _help[n]])
		return "\n".join(out))
	register("ts", "ts [x]: sim time scale 0.05-16", func(a: PackedStringArray) -> String:
		if a.size() > 0:
			driver.time_scale = clampf(a[0].to_float(), 0.05, 16.0)
		return "time scale x%.2f" % driver.time_scale)
	register("pause", "pause / resume the sim", func(_a: PackedStringArray) -> String:
		driver.paused = not driver.paused
		return "paused" if driver.paused else "running")
	register("step", "step [n]: pause, then run n ticks", func(a: PackedStringArray) -> String:
		driver.paused = true
		var n: int = clampi(a[0].to_int(), 1, 300) if a.size() > 0 else 1
		for k in n:
			driver.step_once()
		return "tick %d" % driver.sim.tick)
	register("god", "toggle god mode (army takes no damage)", func(_a: PackedStringArray) -> String:
		var c := driver.sim.combat
		c.god_mode = not c.god_mode
		driver.sim.debug_used = true
		return "god %s" % ("ON" if c.god_mode else "off"))
	register("spawn", "spawn <enemy> [n=10] [ahead_m=30]", func(a: PackedStringArray) -> String:
		if a.is_empty():
			return "enemies: " + _ids(driver.sim.horde.types)
		var n: int = a[1].to_int() if a.size() > 1 else 10
		var ahead: float = a[2].to_float() if a.size() > 2 else 30.0
		var got: int = driver.sim.debug_spawn(StringName(a[0]), n, ahead)
		return "spawned %d %s" % [got, a[0]] if got > 0 else "no enemy '%s' (%s)" % [a[0], _ids(driver.sim.horde.types)])
	register("army", "army <unit> [n=10]: add (or remove, n < 0) units", func(a: PackedStringArray) -> String:
		var sim := driver.sim
		var wb := sim.warband
		if a.is_empty():
			return "units: " + _ids(wb.types)
		var t: int = -1
		for k in wb.types.size():
			if String(wb.types[k].id) == a[0] and not wb.types[k].is_hero:
				t = k
		if t < 0:
			return "no unit '%s' (%s)" % [a[0], _ids(wb.types)]
		var n: int = a[1].to_int() if a.size() > 1 else 10
		if n >= 0:
			wb.add_units(t, n, Vector2(sim.anchor_x, sim.anchor_z))
		else:
			wb.remove_units(-n, t)
		sim.debug_used = true
		return "army %d" % wb.army_count())
	register("jump", "jump <segment 1..N>: teleport to its start (skips gates)", func(a: PackedStringArray) -> String:
		var sim := driver.sim
		var segs: int = sim.gates.segment_start.size() - 1
		var s: int = a[0].to_int() if a.size() > 0 else 0
		if sim.debug_jump_to_segment(s - 1):
			return "jumped to segment %d (%.0f m)" % [s, sim.distance]
		return "can't jump to %s (1..%d, forward only)" % [a[0] if a.size() > 0 else "?", segs])
	register("clear", "kill every enemy on the road", func(_a: PackedStringArray) -> String:
		return "killed %d" % driver.sim.debug_clear_enemies())
	register("rune", "rune fire|off: set the archers' rune", func(a: PackedStringArray) -> String:
		var fire: RuneDef = load(FIRE_RUNE)
		var on: bool = a.size() > 0 and a[0] == "fire"
		driver.sim.runes_by_role[fire.applies_to_role] = fire if on else null
		driver.sim.debug_used = true
		return "archer rune: %s" % ("fire" if on else "none"))


static func _ids(defs: Array) -> String:
	var out := PackedStringArray()
	for d in defs:
		out.append(String(d.id))
	return ", ".join(out)
