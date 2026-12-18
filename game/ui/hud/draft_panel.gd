class_name DraftPanel
extends Control
## The siege draft (docs/siege-design.md): between waves, the offered cards as big buttons in the
## middle of the screen (one-finger portrait: full-width, >= 64 pt tall). `chosen` fires with the
## offer slot; build cards then need a spot, which the run scene asks for.

signal chosen(slot: int)

const CARD_SIZE := Vector2(620, 170)
const GAP: float = 26.0

var _title: Label
var _buttons: Array[Button] = []
var _shown_for: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 34)
	_title.add_theme_color_override("font_outline_color", Color.BLACK)
	_title.add_theme_constant_override("outline_size", 10)
	add_child(_title)


## Shows the offer (once per draft: `draft_id` changes every time a new offer is dealt).
## `notes`: an optional extra line per card (e.g. "Vanguard order: 2 of 3 left").
func show_offer(cards: Array[CardDef], heading: String, draft_id: int, notes: PackedStringArray = PackedStringArray()) -> void:
	if _shown_for == draft_id and visible:
		return
	_shown_for = draft_id
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	var vp: Vector2 = get_viewport_rect().size
	var total: float = cards.size() * CARD_SIZE.y + (cards.size() - 1) * GAP
	var y: float = (vp.y - total) * 0.5
	_title.text = heading
	_title.position = Vector2(0.0, y - 140.0)
	_title.size = Vector2(vp.x, 120.0)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	for k in cards.size():
		var c: CardDef = cards[k]
		var b := Button.new()
		b.text = "%s\n%s" % [c.title.to_upper(), c.description]
		if k < notes.size() and notes[k] != "":
			b.text += "\n" + notes[k]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2((vp.x - CARD_SIZE.x) * 0.5, y + k * (CARD_SIZE.y + GAP))
		b.size = CARD_SIZE
		b.add_theme_font_size_override("font_size", 28)
		b.add_theme_color_override("font_outline_color", Color.BLACK)
		b.add_theme_constant_override("outline_size", 6)
		var box := StyleBoxFlat.new()
		var tint: Color = Color(0.85, 0.65, 0.25) if c.needs_spot() else Color(0.3, 0.5, 0.85)
		box.bg_color = Color(tint.darkened(0.55), 0.92)
		box.border_color = tint
		box.set_border_width_all(5)
		box.set_corner_radius_all(16)
		box.content_margin_left = 18
		box.content_margin_right = 18
		b.add_theme_stylebox_override("normal", box)
		var hover := box.duplicate() as StyleBoxFlat
		hover.bg_color = Color(tint.darkened(0.3), 0.95)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.pressed.connect(func() -> void: chosen.emit(k))
		add_child(b)
		_buttons.append(b)
	visible = true


func hide_offer() -> void:
	visible = false
