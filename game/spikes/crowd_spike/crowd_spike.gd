extends Node3D
## G03 crowd spike (throwaway): how many crowd units can we simulate and draw per frame?
##
## Army (blue) runs forward in a formation that steers left/right; a horde (red) streams toward it.
## Data-oriented: all agent state lives in packed arrays, a uniform grid resolves crowding, and each
## side is drawn by ONE MultiMesh whose buffer is rebuilt and uploaded once per frame
## (crowd data contract: .claude/skills/game-shaders/SKILL.md).
##
## Interactive: drag to steer, keys 1-7 pick the unit count, V toggles vsync.
## Benchmark:   godot --path game res://spikes/crowd_spike/crowd_spike.tscn -- --benchmark
##              Steps through STEPS, prints a table and writes results_<renderer>.csv next to this file.
##
## Worst case on purpose: the sim runs every rendered frame (the real game ticks at 30 Hz).

const STEPS: PackedInt32Array = [150, 300, 500, 1000, 2000, 4000, 8000]
const WARMUP_S := 1.0
const MEASURE_S := 3.0
const FLOATS_PER_INSTANCE := 20 # 12 transform (row-major 3x4) + 4 color + 4 custom

const RUN_SPEED := 6.0
const HORDE_SPEED := 3.5
const RADIUS := 0.28
const LANE_HALF := 6.0
const SLOT_SPACING := 0.34
const CELL := 0.8
const GRID_W := 24
const GRID_D := 110
const GRID_BACK := 12 # cells behind the anchor

const ARMY_COLOR := Color(0.25, 0.45, 1.0)
const HORDE_COLOR := Color(1.0, 0.3, 0.25)

var _n: int = 0
var _army_n: int = 0
var _px := PackedFloat32Array()
var _pz := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _hit := PackedFloat32Array()
var _slot_x := PackedFloat32Array()
var _slot_z := PackedFloat32Array()
var _cell_head := PackedInt32Array()
var _next := PackedInt32Array()
var _buf_army := PackedFloat32Array()
var _buf_horde := PackedFloat32Array()

var _anchor_x: float = 0.0
var _anchor_z: float = 0.0
var _steer_target: float = 0.0
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()

var _mm_army: MultiMesh
var _mm_horde: MultiMesh
var _mat: ShaderMaterial
var _camera: Camera3D
var _ground: MeshInstance3D
var _label: Label

# timing (microseconds for the last frame)
var _sim_us: int = 0
var _upload_us: int = 0
var _frame_ms_smooth: float = 16.0

# benchmark state
var _bench: bool = false
var _step: int = 0
var _step_t: float = 0.0
var _acc := {}
var _results: Array[Dictionary] = []


func _ready() -> void:
	_rng.seed = 12345
	_bench = "--benchmark" in OS.get_cmdline_user_args()
	if _bench:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_build_scene()
	_set_count(STEPS[0] if _bench else 500)


func _build_scene() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/crowd_unit.gdshader")

	var mesh := CapsuleMesh.new()
	mesh.radius = 0.25
	mesh.height = 0.9
	mesh.radial_segments = 16
	mesh.rings = 6
	print("unit mesh vertices: ", mesh.get_mesh_arrays()[Mesh.ARRAY_VERTEX].size())

	_mm_army = _make_multimesh(mesh)
	_mm_horde = _make_multimesh(mesh)

	_ground = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(LANE_HALF * 2.0 + 2.0, 140.0)
	_ground.mesh = plane
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.32, 0.38, 0.3)
	_ground.material_override = gmat
	add_child(_ground)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.75)
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(env)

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


func _make_multimesh(mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Units roam the whole lane; skip per-frame AABB recomputation with a generous fixed box.
	mmi.custom_aabb = AABB(Vector3(-20, -5, -200), Vector3(40, 10, 400))
	add_child(mmi)
	return mm


## Total agents on screen = n (half army, half horde).
func _set_count(n: int) -> void:
	_n = n
	_army_n = n / 2
	var horde_n := n - _army_n
	_px.resize(n)
	_pz.resize(n)
	_phase.resize(n)
	_hit.resize(n)
	_next.resize(n)
	_cell_head.resize(GRID_W * GRID_D)
	_hit.fill(0.0)

	# Sunflower formation, squeezed into the lane and stretched lengthwise when it gets big.
	_slot_x.resize(_army_n)
	_slot_z.resize(_army_n)
	var r_max: float = SLOT_SPACING * sqrt(float(_army_n))
	var sx: float = minf(1.0, (LANE_HALF - 0.6) / maxf(r_max, 0.001))
	var sz: float = 1.0 / sx
	for i in _army_n:
		var r: float = SLOT_SPACING * sqrt(float(i) + 0.5)
		var a: float = float(i) * 2.39996323 # golden angle
		_slot_x[i] = cos(a) * r * sx
		_slot_z[i] = sin(a) * r * sz + r_max * sz # keep the formation behind the anchor
	for i in _army_n:
		_px[i] = _anchor_x + _slot_x[i]
		_pz[i] = _anchor_z + _slot_z[i]
		_phase[i] = _rng.randf()
	for i in range(_army_n, n):
		_respawn_horde(i, true)
		_phase[i] = _rng.randf()

	_mm_army.instance_count = _army_n
	_mm_horde.instance_count = horde_n
	_buf_army.resize(_army_n * FLOATS_PER_INSTANCE)
	_buf_horde.resize(horde_n * FLOATS_PER_INSTANCE)
	_init_buffer(_buf_army, _army_n, ARMY_COLOR)
	_init_buffer(_buf_horde, horde_n, HORDE_COLOR)


## Writes the constant parts (identity basis, team color, movement = 1) once.
func _init_buffer(buf: PackedFloat32Array, count: int, color: Color) -> void:
	for k in count:
		var o: int = k * FLOATS_PER_INSTANCE
		buf[o] = 1.0; buf[o + 1] = 0.0; buf[o + 2] = 0.0
		buf[o + 4] = 0.0; buf[o + 5] = 1.0; buf[o + 6] = 0.0
		buf[o + 8] = 0.0; buf[o + 9] = 0.0; buf[o + 10] = 1.0
		buf[o + 7] = 0.45 # origin.y: capsule centre above the ground
		buf[o + 12] = color.r; buf[o + 13] = color.g; buf[o + 14] = color.b; buf[o + 15] = 1.0
		buf[o + 18] = 0.0 # death stamp
		buf[o + 19] = 1.0 # movement


func _respawn_horde(i: int, anywhere: bool) -> void:
	var ahead: float = _rng.randf_range(8.0, 70.0) if anywhere else _rng.randf_range(45.0, 70.0)
	_px[i] = _rng.randf_range(-LANE_HALF, LANE_HALF)
	_pz[i] = _anchor_z - ahead


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_steer_target = clampf(_steer_target + drag.relative.x * 0.03, -LANE_HALF + 1.0, LANE_HALF - 1.0)
	elif event is InputEventKey and event.pressed and not _bench:
		var key := (event as InputEventKey).keycode
		if key >= KEY_1 and key <= KEY_7:
			_set_count(STEPS[key - KEY_1])
		elif key == KEY_V:
			var on := DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if on else DisplayServer.VSYNC_ENABLED)


func _process(delta: float) -> void:
	var dt: float = minf(delta, 1.0 / 20.0)
	_time += dt
	if _bench:
		_steer_target = sin(_time * 0.7) * (LANE_HALF - 1.5)

	var t0: int = Time.get_ticks_usec()
	_simulate(dt)
	var t1: int = Time.get_ticks_usec()
	_upload()
	var t2: int = Time.get_ticks_usec()
	_sim_us = t1 - t0
	_upload_us = t2 - t1

	_camera.position = Vector3(_anchor_x * 0.5, 15.0, _anchor_z + 13.0)
	_camera.look_at(Vector3(_anchor_x * 0.5, 0.0, _anchor_z - 12.0))
	_ground.position = Vector3(0.0, 0.0, _anchor_z - 50.0)

	_frame_ms_smooth = lerpf(_frame_ms_smooth, delta * 1000.0, 0.05)
	var vp := get_viewport().get_viewport_rid()
	var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var rcpu_ms: float = RenderingServer.viewport_get_measured_render_time_cpu(vp)
	_label.text = "units %d (army %d / horde %d)\nfps %d   frame %.2f ms\nsim %.2f ms   upload %.2f ms\nrender cpu %.2f   gpu %.2f ms%s" % [
		_n, _army_n, _n - _army_n, Engine.get_frames_per_second(), _frame_ms_smooth,
		_sim_us / 1000.0, _upload_us / 1000.0, rcpu_ms, gpu_ms,
		"\nBENCHMARK" if _bench else "\n1-7 count, V vsync, drag steer"]

	if _bench:
		_bench_tick(delta, gpu_ms, rcpu_ms)


func _simulate(dt: float) -> void:
	# Anchor: runs forward (-Z), eases toward the steer target.
	_anchor_z -= RUN_SPEED * dt
	_anchor_x = lerpf(_anchor_x, _steer_target, 1.0 - exp(-6.0 * dt))

	var stamp: float = fmod(_time, 64.0) + 1.0
	var k: float = 1.0 - exp(-8.0 * dt)

	# Army: spring toward formation slot.
	for i in _army_n:
		var tx: float = _anchor_x + _slot_x[i]
		var tz: float = _anchor_z + _slot_z[i]
		_px[i] += (tx - _px[i]) * k
		_pz[i] += (tz - _pz[i]) * k
	# Horde: march toward the army, drift toward its centre line, respawn once behind it.
	var front_z: float = _anchor_z
	for i in range(_army_n, _n):
		_pz[i] += HORDE_SPEED * dt
		_px[i] += clampf(_anchor_x - _px[i], -1.0, 1.0) * 0.6 * dt
		if _pz[i] > _anchor_z + 6.0:
			_respawn_horde(i, false)
		elif _pz[i] > front_z - 1.0 and _rng.randf() < 0.02:
			_hit[i] = stamp # exercise the hit-flash path near the contact line

	# Uniform grid (linked lists in packed arrays), rebuilt every frame.
	_cell_head.fill(-1)
	var x0: float = -float(GRID_W) * CELL * 0.5
	var z0: float = _anchor_z + float(GRID_BACK) * CELL - float(GRID_D) * CELL
	for i in _n:
		var cx: int = clampi(int((_px[i] - x0) / CELL), 0, GRID_W - 1)
		var cz: int = clampi(int((_pz[i] - z0) / CELL), 0, GRID_D - 1)
		var c: int = cz * GRID_W + cx
		_next[i] = _cell_head[c]
		_cell_head[c] = i

	# Separation: push overlapping pairs apart (both sides, so the clash line jostles).
	var min_d: float = RADIUS * 2.0
	var min_d2: float = min_d * min_d
	for i in _n:
		var xi: float = _px[i]
		var zi: float = _pz[i]
		var cx: int = clampi(int((xi - x0) / CELL), 0, GRID_W - 1)
		var cz: int = clampi(int((zi - z0) / CELL), 0, GRID_D - 1)
		var push_x: float = 0.0
		var push_z: float = 0.0
		for gz in range(maxi(cz - 1, 0), mini(cz + 2, GRID_D)):
			for gx in range(maxi(cx - 1, 0), mini(cx + 2, GRID_W)):
				var j: int = _cell_head[gz * GRID_W + gx]
				while j != -1:
					if j != i:
						var dx: float = xi - _px[j]
						var dz: float = zi - _pz[j]
						var d2: float = dx * dx + dz * dz
						if d2 < min_d2 and d2 > 0.000001:
							var d: float = sqrt(d2)
							var s: float = (min_d - d) / d * 0.5
							push_x += dx * s
							push_z += dz * s
					j = _next[j]
		_px[i] = clampf(xi + push_x * 0.5, -LANE_HALF, LANE_HALF)
		_pz[i] = zi + push_z * 0.5


func _upload() -> void:
	var o: int = 0
	for i in _army_n:
		_buf_army[o + 3] = _px[i]
		_buf_army[o + 11] = _pz[i]
		_buf_army[o + 16] = _phase[i]
		_buf_army[o + 17] = _hit[i]
		o += FLOATS_PER_INSTANCE
	o = 0
	for i in range(_army_n, _n):
		_buf_horde[o + 3] = _px[i]
		_buf_horde[o + 11] = _pz[i]
		_buf_horde[o + 16] = _phase[i]
		_buf_horde[o + 17] = _hit[i]
		o += FLOATS_PER_INSTANCE
	RenderingServer.multimesh_set_buffer(_mm_army.get_rid(), _buf_army)
	RenderingServer.multimesh_set_buffer(_mm_horde.get_rid(), _buf_horde)
	_mat.set_shader_parameter("sim_time", fmod(_time, 64.0))


func _bench_tick(delta: float, gpu_ms: float, rcpu_ms: float) -> void:
	_step_t += delta
	if _step_t < WARMUP_S:
		return
	if _acc.is_empty():
		_acc = {"frames": 0, "frame": 0.0, "frame_max": 0.0, "sim": 0.0, "upload": 0.0, "gpu": 0.0, "rcpu": 0.0}
	_acc.frames += 1
	_acc.frame += delta * 1000.0
	_acc.frame_max = maxf(_acc.frame_max, delta * 1000.0)
	_acc.sim += _sim_us / 1000.0
	_acc.upload += _upload_us / 1000.0
	_acc.gpu += gpu_ms
	_acc.rcpu += rcpu_ms
	if _step_t < WARMUP_S + MEASURE_S:
		return
	var f: float = float(_acc.frames)
	_results.append({
		"units": _n, "fps": f / MEASURE_S, "frame_ms": _acc.frame / f, "frame_max_ms": _acc.frame_max,
		"sim_ms": _acc.sim / f, "upload_ms": _acc.upload / f, "render_cpu_ms": _acc.rcpu / f, "gpu_ms": _acc.gpu / f,
	})
	_acc = {}
	_step_t = 0.0
	_step += 1
	if _step < STEPS.size():
		_set_count(STEPS[_step])
	else:
		_finish_benchmark()


func _finish_benchmark() -> void:
	var method: String = RenderingServer.get_current_rendering_method()
	var lines: PackedStringArray = ["units,fps,frame_ms,frame_max_ms,sim_ms,upload_ms,render_cpu_ms,gpu_ms"]
	print("\nCROWD SPIKE  renderer=%s  gpu=%s  cpu=%s" % [method, RenderingServer.get_video_adapter_name(), OS.get_processor_name()])
	print("units |    fps | frame ms | max ms | sim ms | upload ms | render cpu | gpu ms")
	for r in _results:
		print("%5d | %6.0f | %8.2f | %6.2f | %6.2f | %9.2f | %10.2f | %6.2f" % [
			r.units, r.fps, r.frame_ms, r.frame_max_ms, r.sim_ms, r.upload_ms, r.render_cpu_ms, r.gpu_ms])
		lines.append("%d,%.1f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f" % [
			r.units, r.fps, r.frame_ms, r.frame_max_ms, r.sim_ms, r.upload_ms, r.render_cpu_ms, r.gpu_ms])
	var path := "res://spikes/crowd_spike/results_%s.csv" % method
	var fa := FileAccess.open(path, FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(lines) + "\n")
		fa.close()
		print("wrote ", path)
	get_tree().quit()
