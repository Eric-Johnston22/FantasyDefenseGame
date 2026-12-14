class_name SteerInput
extends Node
## One-finger steering (game-design mobile-ux.md): RELATIVE drag by default, so the finger can sit
## anywhere and never covers the army; releasing the finger holds the current position. Optional
## ABSOLUTE mode (army follows finger x). Keyboard (A/D, arrows) for PC testing.
##
## Listens to ScreenTouch/ScreenDrag only. On PC, emulate_touch_from_mouse turns the mouse into
## finger 0; mouse events also arrive, and handling both would steer twice.
## Controls (ability buttons, later) get events first, so touches that start on them never steer.

signal tapped(screen_pos: Vector2)

enum Mode { RELATIVE, ABSOLUTE }

@export var target: SimDriver
@export var mode: Mode = Mode.RELATIVE
## Share of the screen width a drag needs to cross the whole steer range (sensitivity).
@export_range(0.2, 2.0, 0.05) var screen_fraction_per_sweep: float = 0.6
## Normalized steer units per second while a steer key is held.
@export var key_speed: float = 1.6
## A touch that travels less than this (in pixels) is a tap, not a drag.
@export var tap_max_px: float = 12.0

## Off while the debug console has the keyboard (typing "a" must not steer).
var enabled: bool = true
var _finger: int = -1
var _travel_px: float = 0.0


func _ready() -> void:
	_ensure_action(&"steer_left", [KEY_A, KEY_LEFT])
	_ensure_action(&"steer_right", [KEY_D, KEY_RIGHT])


func _ensure_action(action: StringName, keys: Array[Key]) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)


func _screen_width() -> float:
	return maxf(1.0, float(DisplayServer.window_get_size().x))


func _unhandled_input(event: InputEvent) -> void:
	if handle(event, _screen_width()):
		get_viewport().set_input_as_handled()


## Applies one input event; returns true if it was a steering touch. Public for tests.
func handle(event: InputEvent, screen_w: float) -> bool:
	if target == null:
		return false
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _finger == -1:
			_finger = t.index
			_travel_px = 0.0
			if mode == Mode.ABSOLUTE:
				target.set_steer(t.position.x / screen_w * 2.0 - 1.0)
		elif not t.pressed and t.index == _finger:
			_finger = -1
			if _travel_px < tap_max_px and not t.canceled:
				tapped.emit(t.position)
		return true
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _finger:
			return false # second finger: ignored (one-finger game)
		_travel_px += d.screen_relative.length()
		if mode == Mode.ABSOLUTE:
			target.set_steer(d.position.x / screen_w * 2.0 - 1.0)
		else:
			target.set_steer(target.get_steer() + d.screen_relative.x * 2.0 / (screen_w * screen_fraction_per_sweep))
		return true
	return false




func _process(delta: float) -> void:
	if target == null or not enabled:
		return
	var keys: float = Input.get_axis(&"steer_left", &"steer_right")
	if keys != 0.0:
		target.set_steer(target.get_steer() + keys * key_speed * delta)
