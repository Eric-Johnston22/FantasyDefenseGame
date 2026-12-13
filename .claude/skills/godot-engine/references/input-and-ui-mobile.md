# Input and UI for portrait mobile

## 1. Touch events

| Event | Key fields | Notes |
|---|---|---|
| `InputEventScreenTouch` | `index` (finger id), `position`, `pressed`, `canceled`, `double_tap`, `long_press` (4.8, Android/iOS) | Fired on finger down and up |
| `InputEventScreenDrag` | `index`, `position`, `relative`, `screen_relative`, `velocity`, `screen_velocity`, `pressure` | Fired while a finger moves |
| `InputEventMagnifyGesture` / `InputEventPanGesture` | `factor` / `delta` | Trackpad and (Android, opt-in) pan/scale gestures. Not needed here. |

- `relative` is scaled by the canvas stretch transform. `screen_relative` is in raw screen pixels,
  independent of stretch (4.3+). **For steering, use `screen_relative` divided by the screen width**, so
  the drag distance per lane width feels the same on every device.
- Handle gameplay touch in `_unhandled_input` so the HUD (Controls) can consume touches first. Controls
  with `mouse_filter = MOUSE_FILTER_STOP` swallow the event. Make decorative HUD elements
  `MOUSE_FILTER_IGNORE` so they don't block steering.
- Multi-touch: track `index`. Steer with the first finger. A second finger tap could trigger the hero
  ability, but in practice use HUD buttons.

### Resolution-independent steering (complements the SKILL.md quick recipe)

```gdscript
class_name SteerInput
extends Node
## One-finger relative steering. Works with mouse on PC via emulate_touch_from_mouse.

signal tapped(screen_pos: Vector2)

@export var lane_half_width: float = 4.0
@export var lanes_per_screen_width: float = 1.4   # full-width swipe moves 1.4 lane widths
@export var tap_max_px: float = 12.0

var steer_x: float = 0.0
var _finger: int = -1
var _travel_px: float = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _finger == -1:
			_finger = t.index
			_travel_px = 0.0
		elif not t.pressed and t.index == _finger:
			_finger = -1
			if _travel_px < tap_max_px and not t.canceled:
				tapped.emit(t.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _finger:
			return
		var screen_w: float = float(DisplayServer.window_get_size().x)
		var lane_w: float = lane_half_width * 2.0
		steer_x = clampf(steer_x + d.screen_relative.x / screen_w * lane_w * lanes_per_screen_width,
				-lane_half_width, lane_half_width)
		_travel_px += d.screen_relative.length()
		get_viewport().set_input_as_handled()
```

Built in since 4.7: the `VirtualJoystick` node (Fixed, Dynamic, Following modes). We don't need it for
one-finger steering, but it's handy for debug fly-cams on device.

## 2. Emulating touch on PC

- `input_devices/pointing/emulate_touch_from_mouse = true`: left mouse button and motion generate
  `InputEventScreenTouch` / `InputEventScreenDrag` (index 0). Mouse events are still delivered too.
- `input_devices/pointing/emulate_mouse_from_touch` (default **true**): on devices, touches also generate
  mouse events, so Controls work by touch. Keep it on.
- Because both kinds of event arrive, gameplay code must listen to **one family only** (ScreenTouch and
  ScreenDrag), or it will double-steer.
- Multi-touch can't be emulated with a mouse. Test multi-touch on a device, or use the Android editor or
  remote debug.
- PC window: set `display/window/size/window_width_override` / `window_height_override` to a phone-like
  shape (for example 405 x 880). Test 9:16, 9:19.5 and 3:4 (iPad) by changing the override.

## 3. Input map

- Define actions in Project Settings > Input Map: `pause` (Esc / Android back), `hero_ability_1`, `hero_ability_2`
  (keys 1/2 for PC testing), `debug_toggle` (F3), `steer_left` / `steer_right` (A/D, for keyboard testing).
- Query in code: `Input.is_action_just_pressed(&"pause")` (polling) or `event.is_action_pressed(&"pause")`
  (event-driven). Combine keyboard steering on PC with `Input.get_axis(&"steer_left", &"steer_right")`.
- Android back button: `NOTIFICATION_WM_GO_BACK_REQUEST` in `_notification`. Set
  `application/config/quit_on_go_back = false` and show a pause or quit dialog instead.
- Haptics: `Input.vibrate_handheld(duration_ms, amplitude)`. Make it an option in settings. On Android
  it needs `permissions/vibrate` enabled in the export preset.

## 4. Orientation, stretch, aspect ratios

```ini
[display]
window/size/viewport_width=720
window/size/viewport_height=1280
window/handheld/orientation=1        ; SCREEN_PORTRAIT
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
```

- `canvas_items` + `expand` is the officially recommended combination for mobile portrait. The UI is laid
  out at 720 wide and scaled, and taller (19.5:9) or wider (3:4 tablet) screens reveal more space instead
  of letterboxing. Anchors make the HUD adapt.
- With a 1080x1920 base, raise `gui/theme/default_theme_scale`. This is read at startup only.
- 3D resolution: `rendering/scaling_3d/mode` (bilinear, or FSR 1.0 on Mobile) and
  `rendering/scaling_3d/scale` (0.6 to 1.0) render 3D below native resolution while the UI stays crisp.
  This is our main GPU quality knob for low-tier phones. Change it at runtime with
  `get_viewport().scaling_3d_scale = 0.75`.
- The camera uses `KEEP_WIDTH` (see `3d-rendering-mobile.md`).

## 5. Safe areas (notches, punch holes, home indicator)

`DisplayServer.get_display_safe_area()` returns a `Rect2i` in **screen pixels**. Convert it to the UI's
canvas coordinates and apply it as margins on a root `MarginContainer`:

```gdscript
class_name SafeAreaMargins
extends MarginContainer
## Root HUD container: pads children so nothing sits under notches or the home indicator.

func _ready() -> void:
	get_viewport().size_changed.connect(_apply)
	_apply()


func _apply() -> void:
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.screen_get_size()
	if safe.size == Vector2i.ZERO or screen == Vector2i.ZERO:
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var k: Vector2 = vp_size / Vector2(screen)
	add_theme_constant_override(&"margin_left", int(safe.position.x * k.x))
	add_theme_constant_override(&"margin_top", int(safe.position.y * k.y))
	add_theme_constant_override(&"margin_right", int((screen.x - safe.end.x) * k.x))
	add_theme_constant_override(&"margin_bottom", int((screen.y - safe.end.y) * k.y))
```

- On desktop the safe area equals the screen, so this is a no-op. To test notch layouts on PC, temporarily
  override `safe` with a fake rect.
- Android: enable edge-to-edge or immersive mode in the export preset (`screen/immersive_mode`, and
  `screen/edge_to_edge`) so the game draws behind the system bars. The safe area then matters.
- `DisplayServer.get_display_cutouts()` returns the exact cutout rectangles.

## 6. Control UI essentials

- **Anchors and offsets:** anchors are fractions (0 to 1) of the parent rect, and offsets are pixels from
  those anchors. Use the Layout presets (Top Wide, Bottom Wide, Full Rect, Center) in the toolbar.
- **Containers** do layout for you. Inside a Container, children's anchors are controlled by the container.
  Use size flags (`SIZE_EXPAND_FILL`, `SIZE_SHRINK_CENTER`) and `custom_minimum_size`.
  - `MarginContainer` (padding / safe area), `VBoxContainer` / `HBoxContainer`, `GridContainer`,
    `CenterContainer`, `AspectRatioContainer` (portraits), `ScrollContainer` (armory list; 4.8 improves
    touch scrolling), `PanelContainer`, `FlowContainer`.
- **Themes:** one `ui/theme/main_theme.tres`, set in `gui/theme/custom`. Define fonts (with outline for
  readability over 3D), StyleBoxes (9-slice `StyleBoxTexture` or `StyleBoxFlat` with rounded corners) and
  type variations (`HeaderLabel`, `GateLabel`, `BigButton`). Don't use per-node overrides except for
  one-offs.
- **Touch targets:** at least about 48 dp, which is roughly 64 px at a 720 base. Put primary buttons in the
  bottom third (thumb zone), away from the steering finger's path. Hero ability buttons should sit at the
  bottom corners or just above the steer zone.
- `Button.action_mode = ACTION_MODE_BUTTON_PRESS` makes ability buttons feel instant (default is release).
- Text in 3D (gate values): `Label3D` with `billboard` and `no_depth_test` off, `fixed_size` off, plus a big
  outline. It's cheap and readable. Alternatively, bake the numbers into the gate's material via a
  SubViewport (more expensive).
- Avoid `SubViewport`s for HUD elements on mobile unless they're needed, since each one is an extra render
  pass.

## 7. HUD pattern

```
Hud (CanvasLayer, layer 10, process_mode ALWAYS)
└── SafeArea (SafeAreaMargins, Full Rect)
    └── VBox (VBoxContainer)
        ├── TopBar (HBoxContainer): realm progress (ProgressBar), gold (Label), pause (TextureButton)
        ├── Spacer (Control, SIZE_EXPAND_FILL, mouse_filter IGNORE)   # steering area
        └── BottomBar (HBoxContainer): army count (Label), ability buttons (TextureButton x2 + cooldown)
```

```gdscript
class_name Hud
extends CanvasLayer

@onready var _army_label: Label = %ArmyLabel
@onready var _ability_1: TextureButton = %Ability1
@onready var _cooldown_1: TextureProgressBar = %Cooldown1

var _shown_count: int = 0
var _count_tween: Tween


func bind(warband: Warband) -> void:
	warband.army_count_changed.connect(_on_army_count_changed)


func _on_army_count_changed(total: int) -> void:
	if _count_tween:
		_count_tween.kill()
	_count_tween = create_tween()
	_count_tween.tween_method(_set_count, _shown_count, total, 0.25)
	_army_label.pivot_offset = _army_label.size * 0.5
	_army_label.scale = Vector2.ONE * 1.25
	_count_tween.parallel().tween_property(_army_label, ^"scale", Vector2.ONE, 0.25)


func _set_count(v: int) -> void:
	_shown_count = v
	_army_label.text = str(v)


func set_cooldown(fraction_remaining: float) -> void:
	_cooldown_1.value = fraction_remaining * _cooldown_1.max_value
	_ability_1.disabled = fraction_remaining > 0.0
```

- Update the HUD on signals, not every frame. Throttle labels that change often (damage numbers).
- Floating damage numbers over hundreds of units: pool `Label3D`s, or better, use a MultiMesh of digit
  quads. Cap them to the N most important.

## Sources

- https://docs.godotengine.org/en/stable/tutorials/inputs/inputevent.html
- https://docs.godotengine.org/en/stable/tutorials/inputs/input_examples.html
- https://docs.godotengine.org/en/stable/classes/class_inputeventscreentouch.html
- https://docs.godotengine.org/en/stable/classes/class_inputeventscreendrag.html
- https://docs.godotengine.org/en/stable/classes/class_projectsettings.html (input_devices/pointing/*)
- https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html
- https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html
- https://docs.godotengine.org/en/stable/classes/class_displayserver.html (get_display_safe_area, get_display_cutouts)
- https://docs.godotengine.org/en/stable/tutorials/ui/size_and_anchors.html
- https://docs.godotengine.org/en/stable/tutorials/ui/gui_containers.html
- https://docs.godotengine.org/en/stable/tutorials/ui/gui_skinning.html
- https://docs.godotengine.org/en/stable/tutorials/ui/gui_using_theme_editor.html
- https://godotengine.org/releases/4.7/ (VirtualJoystick)
- https://godotengine.org/releases/4.8/ (long_press, touch scrolling improvements)
