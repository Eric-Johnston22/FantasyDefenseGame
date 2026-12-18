class_name StanceButtons
extends Control
## The two melee buttons (one-finger portrait UX: big, in the thumb zone, >= 64 pt):
##   BRACE, bottom left, hold: shields locked, the line takes and deals half damage.
##   CHARGE, bottom right, tap: the line strikes and knocks back what it reaches, then cools down.
## Keys: hold Shift or S / Down to brace; Space or W / Up to charge.
## Siege (`siege` = true before it enters the tree): three TAP buttons with cooldowns, autochess
## style: BRACE (timed shield wall), VOLLEY (archers and towers fire fast), CHARGE; above them
## SOUND THE RETREAT (once a run, tap twice: the vanguard joins the wall's defenders). Brace and Charge are
## the vanguard's: they go dark once it is gone. Keys: S / Shift / Down brace, E / V volley,
## Space / W / Up charge, G retreat (twice).
## Buttons take their touches before SteerInput (_unhandled_input), so pressing one never steers.

const SIZE := Vector2(220, 150)
const MARGIN: float = 20.0
const SIEGE_W: float = 210.0
const RETREAT_SIZE := Vector2(440, 80)
## Seconds the retreat button stays armed after the first tap.
const RETREAT_ARM_S: float = 2.5

var driver: SimDriver
var siege: bool = false
var _brace: Button
var _charge: Button
var _volley: Button
var _retreat: Button
var _retreat_armed: float = 0.0
var _brace_held: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if siege:
		var w: float = SIEGE_W
		_brace = _make_button("BRACE", Color(0.35, 0.55, 0.9), w)
		_place(_brace, 0.0, MARGIN, w)
		_brace.pressed.connect(request_brace)
		_volley = _make_button("VOLLEY", Color(0.3, 0.75, 0.4), w)
		_place(_volley, 0.5, -w * 0.5, w)
		_volley.pressed.connect(request_volley)
		_charge = _make_button("CHARGE!", Color(0.9, 0.5, 0.2), w)
		_place(_charge, 1.0, -w - MARGIN, w)
		_charge.pressed.connect(request_charge)
		_retreat = _make_button("SOUND THE RETREAT", Color(0.75, 0.3, 0.3), RETREAT_SIZE.x)
		_retreat.add_theme_font_size_override("font_size", 28)
		_retreat.anchor_left = 0.5
		_retreat.anchor_right = 0.5
		_retreat.anchor_top = 1.0
		_retreat.anchor_bottom = 1.0
		_retreat.offset_left = -RETREAT_SIZE.x * 0.5
		_retreat.offset_right = RETREAT_SIZE.x * 0.5
		_retreat.offset_bottom = -SIZE.y - MARGIN * 2.0
		_retreat.offset_top = _retreat.offset_bottom - RETREAT_SIZE.y
		_retreat.pressed.connect(request_retreat)
		return
	_brace = _make_button("BRACE\n(hold)", Color(0.35, 0.55, 0.9))
	_place(_brace, 0.0, MARGIN)
	_brace.button_down.connect(func() -> void: _brace_held = true)
	_brace.button_up.connect(func() -> void: _brace_held = false)
	_charge = _make_button("CHARGE!", Color(0.9, 0.5, 0.2))
	_place(_charge, 1.0, -SIZE.x - MARGIN)
	_charge.pressed.connect(request_charge)


func _make_button(text: String, color: Color, width: float = SIZE.x) -> Button:
	var b := Button.new()
	b.text = text
	b.size = Vector2(width, SIZE.y)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 34)
	b.add_theme_color_override("font_outline_color", Color.BLACK)
	b.add_theme_constant_override("outline_size", 8)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, 0.55)
	box.border_color = color.lightened(0.4)
	box.set_border_width_all(4)
	box.set_corner_radius_all(18)
	b.add_theme_stylebox_override("normal", box)
	var down := box.duplicate() as StyleBoxFlat
	down.bg_color = Color(color.lightened(0.3), 0.85)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover", box)
	var off := box.duplicate() as StyleBoxFlat
	off.bg_color = Color(0.2, 0.2, 0.2, 0.5)
	off.border_color = Color(0.5, 0.5, 0.5)
	b.add_theme_stylebox_override("disabled", off)
	add_child(b)
	return b


## Pins a button to the bottom edge: anchor_x 0 = left corner, 1 = right corner.
func _place(b: Button, anchor_x: float, left: float, width: float = SIZE.x) -> void:
	b.anchor_left = anchor_x
	b.anchor_right = anchor_x
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = left
	b.offset_right = left + width
	b.offset_top = -SIZE.y - MARGIN
	b.offset_bottom = -MARGIN


func request_charge() -> void:
	if driver != null and driver.sim.combat.charge_cooldown <= 0.0:
		driver.request_ability(InputCommand.ABILITY_CHARGE)


func request_brace() -> void:
	if driver != null and driver.sim.combat.brace_cooldown <= 0.0:
		driver.request_ability(InputCommand.ABILITY_BRACE)


func request_volley() -> void:
	if driver != null and driver.sim.combat.volley_cooldown <= 0.0:
		driver.request_ability(InputCommand.ABILITY_VOLLEY)


## First tap arms the retreat, the second (within RETREAT_ARM_S) sounds it: it can't be undone.
func request_retreat() -> void:
	if driver == null or driver.sim.vanguard != GameSim.Vanguard.HOLDING:
		return
	if _retreat_armed > 0.0:
		_retreat_armed = 0.0
		driver.request_ability(InputCommand.ABILITY_RETREAT)
	else:
		_retreat_armed = RETREAT_ARM_S


func _process(delta: float) -> void:
	if driver == null or driver.sim == null:
		return
	if siege:
		var sim := driver.sim
		var c := sim.combat
		_retreat_armed = maxf(0.0, _retreat_armed - delta)
		var holding: bool = sim.vanguard == GameSim.Vanguard.HOLDING
		_retreat.visible = holding and sim.warband.field_count() > 0 \
			and sim.director.phase != WaveDirector.Phase.WON and sim.director.phase != WaveDirector.Phase.LOST
		_retreat.text = "TAP AGAIN TO RETREAT" if _retreat_armed > 0.0 else "SOUND THE RETREAT"
		_tap_state(_volley, "VOLLEY", "LOOSE!", c.volley_t, c.volley_cooldown)
		if holding:
			_tap_state(_brace, "BRACE", "BRACED", c.brace_t, c.brace_cooldown)
			_tap_state(_charge, "CHARGE!", "CHARGE!", c.charge_lunge, c.charge_cooldown)
		else: # the vanguard is gone: its abilities with it
			_brace.text = "BRACE\n(no vanguard)"
			_brace.disabled = true
			_charge.text = "CHARGE!\n(no vanguard)"
			_charge.disabled = true
		return
	var keys: bool = Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var held: bool = _brace_held or keys
	driver.set_brace(held)
	_brace.text = "BRACED" if held else "BRACE\n(hold)"
	var cd: float = driver.sim.combat.charge_cooldown
	_charge.disabled = cd > 0.0
	_charge.text = "CHARGE!" if cd <= 0.0 else "%.1f s" % cd


## Tap button label: active time left, else cooldown, else ready.
func _tap_state(b: Button, ready_text: String, active_text: String, active_t: float, cooldown: float) -> void:
	if active_t > 0.0:
		b.text = "%s\n%.1f s" % [active_text, active_t]
		b.disabled = true
	elif cooldown > 0.0:
		b.text = "%s\n%.0f s" % [ready_text, ceilf(cooldown)]
		b.disabled = true
	else:
		b.text = ready_text
		b.disabled = false
