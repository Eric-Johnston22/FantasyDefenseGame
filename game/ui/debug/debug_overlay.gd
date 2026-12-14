class_name DebugOverlay
extends CanvasLayer
## Debug stats overlay (debug builds; F3 toggles). Refreshes 4 times a second, not every frame:
## frame and sim cost, time controls, run position, every crowd against its capacity, combat totals.
## Also registers "sim/tick_ms" with the editor's Debugger > Monitors.

const REFRESH_S: float = 0.25
const KEYS_HINT := "F3 overlay  ` console  P pause  . step  [ ] speed  R restart  1-5 army"

var driver: SimDriver
## Last refreshed text (tests read it; the label shows it).
var text: String = ""

var _label: Label
var _t: float = 0.0
var _frames: int = 0
var _worst_frame: float = 0.0
var _tick_ms: float = 0.0


func _ready() -> void:
	layer = 10
	var bg := PanelContainer.new() # bottom-left: the top of the screen is where gates come into view
	bg.anchor_top = 1.0
	bg.anchor_bottom = 1.0
	bg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bg.offset_left = 8.0
	bg.offset_bottom = -8.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.45)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	bg.add_theme_stylebox_override("panel", style)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 13)
	bg.add_child(_label)
	if not Performance.has_custom_monitor(&"sim/tick_ms"):
		Performance.add_custom_monitor(&"sim/tick_ms", func() -> float: return _tick_ms)


func _exit_tree() -> void:
	if Performance.has_custom_monitor(&"sim/tick_ms"):
		Performance.remove_custom_monitor(&"sim/tick_ms")


func _process(delta: float) -> void:
	_t += delta
	_frames += 1
	_worst_frame = maxf(_worst_frame, delta)
	if _t >= REFRESH_S:
		refresh()


func refresh() -> void:
	var frame_ms: float = _t * 1000.0 / maxi(1, _frames)
	var worst_ms: float = _worst_frame * 1000.0
	_t = 0.0
	_frames = 0
	_worst_frame = 0.0
	if driver == null or driver.sim == null:
		return
	var timing: Vector3 = driver.take_timing()
	if timing.z > 0:
		_tick_ms = timing.x
	text = build_text(timing, frame_ms, worst_ms)
	if visible:
		_label.text = text


## The overlay text. Public for tests: `timing` is SimDriver.take_timing() (avg ms, worst ms, ticks).
func build_text(timing: Vector3, frame_ms: float, worst_frame_ms: float) -> String:
	var sim := driver.sim
	var wb := sim.warband
	var h := sim.horde
	var c := sim.combat
	var reserve: int = 0
	for r in wb.reserve:
		reserve += r
	var hero_hp: String = "-"
	for i in wb.count:
		if wb.types[wb.type_idx[i]].is_hero and wb.ustate[i] == Warband.UState.ALIVE:
			hero_hp = "%d/%d" % [roundi(wb.hp[i]), wb.types[wb.type_idx[i]].max_hp]
	var down: int = 0
	for e in h.count:
		if h.ustate[e] == Horde.UState.DOWN:
			down += 1
	var lines := PackedStringArray()
	lines.append("fps %d  frame %.1f ms (worst %.1f)  sim %.2f ms/tick (worst %.2f, %d ticks)" % [
		Engine.get_frames_per_second(), frame_ms, worst_frame_ms, timing.x, timing.y, int(timing.z)])
	lines.append("x%.2f%s%s  seed %d  tick %d  %.1f s  %.0f m  %.1f m/s  seg %d/%d" % [
		driver.time_scale, "  PAUSED" if driver.paused else "", "  GOD" if c.god_mode else "",
		sim.run_seed, sim.tick, sim.elapsed(), sim.distance, sim.run_speed_now(),
		sim.gates.segment_at(sim.distance) + 1, sim.gates.segment_start.size() - 1])
	lines.append("units %d/%d (+%d reserve)  hero %s  army %d" % [
		wb.count, Warband.CAPACITY, reserve, hero_hp, wb.army_count()])
	lines.append("enemies %d/%d (%d down)  arrows %d/%d  dq overflow %d  arrows dropped %d" % [
		h.count, Horde.CAPACITY, down, c.projectiles.count, Projectiles.CAPACITY,
		c.horde_dq.overflow + c.unit_dq.overflow, c.projectiles.dropped])
	lines.append("killed %d  lost %d  collapses %d  regen %.0f  escaped %d  on army %d  late %.1f s" % [
		c.enemies_killed, c.units_lost, c.collapses, c.hp_regenerated, h.escaped, c.enemies_on_army, driver.dropped_time])
	if sim.debug_used:
		lines.append("DEBUG USED: this run won't match its replay")
	lines.append(KEYS_HINT)
	return "\n".join(lines)


func toggle() -> void:
	visible = not visible
	if visible:
		_label.text = text
