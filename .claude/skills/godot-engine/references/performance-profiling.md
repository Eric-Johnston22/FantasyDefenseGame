# Performance and profiling (mobile-first)

Budget: **16.6 ms per frame (60 fps goal), never above 33.3 ms (30 fps floor)** on a mid-range phone
(for example, a 2023-era Snapdragon 6-series or Dimensity 7000-series, or an iPhone 12-class device). The
frame time is the **slower** of CPU and GPU. Find out which one is the bottleneck before optimizing.

## 1. Measure first

Process: measure on the target device with V-Sync off (or watch the frame time, not the capped fps),
find the biggest cost, fix it, measure again. Desktop numbers mean little for mobile GPUs, which are
tile-based, bandwidth-bound and thermally limited.

### Built-in tools (Debugger panel, also works with remote debug on a device)

| Tool | Shows | Use for |
|---|---|---|
| **Profiler** | Per-function script time, plus physics, process, navigation and frame totals | Finding which GDScript function eats CPU (start it, play 10 s, stop) |
| **Visual Profiler** | CPU and GPU time per render pass (shadows, opaque, transparent, post) | Is it the shadow pass? Overdraw in the transparent pass? |
| **Monitors** | FPS, process and physics time, object and node counts, **draw calls**, primitives, video memory, pipeline compilations | Watching trends while the crowd grows |
| **Network profiler** | Multiplayer RPCs | Not needed |
| Video RAM tab | Texture memory per resource | Mobile memory budgets |

- **Remote debug on a device:** one-click deploy with *Debug > Deploy with Remote Debug* enabled. The
  profiler and monitors then show the phone's numbers in the editor.
- 4.6+ supports external **tracing profilers** (Tracy, Perfetto, Instruments). 4.7 made **Perfetto** the
  default tracing tool in Android builds of the editor and templates, which is ideal for seeing CPU, GPU
  and thermal behaviour on Android. These need custom engine builds or the tracing-enabled templates, so
  check the docs page "Using external CPU profilers".
- GPU vendors' tools: Android GPU Inspector, Arm Performance Studio (Mali), Snapdragon Profiler (Adreno),
  and Xcode's Metal frame capture on iOS.

### Custom monitors and timing

```gdscript
func _ready() -> void:
	Performance.add_custom_monitor(&"game/units", func() -> int: return warband.sim.count)
	Performance.add_custom_monitor(&"game/crowd_sim_ms", func() -> float: return _sim_ms)

var _sim_ms: float = 0.0

func _physics_process(delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	warband.sim.step(delta, warband.anchor)
	_sim_ms = (Time.get_ticks_usec() - t0) / 1000.0
```

In-game debug overlay (F3 / three-finger tap):
`Performance.get_monitor(Performance.TIME_FPS)`, `TIME_PROCESS`, `TIME_PHYSICS_PROCESS`,
`RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, `RENDER_TOTAL_PRIMITIVES_IN_FRAME`, `RENDER_VIDEO_MEM_USED`,
`OBJECT_NODE_COUNT`, and `PIPELINE_COMPILATIONS_*` (spikes here mean shader hitches).
`RenderingServer.get_frame_setup_time_cpu()` and the viewport's `get_render_info()` give more detail.
The community add-on *godot-debug-menu* (linked from the official docs) is a ready-made overlay.

## 2. Mobile GPU rules of thumb

- **Draw calls:** keep them under about 150 to 300 per frame on mid-range devices. Each MultiMesh is about
  one call per surface per pass. Each unique material or mesh node is a call, and shadows double the
  count for casters.
- **Triangles:** about 100k to 300k per frame is comfortable. Units are 300 to 800 tris × 600 = up to
  480k, so use the low end of the range and LOD meshes for far hordes.
- **Overdraw / fill rate** is the usual mobile killer: large transparent particles, full-screen effects,
  stacked UI panels. Prefer alpha-scissor, smaller particles and fewer layers.
- **Resolution:** a 3D render scale of 0.7 to 0.85 (`rendering/scaling_3d/scale`) with crisp UI is the
  cheapest big win. Bilinear or FSR1.
- **Shadows:** a single directional light, short distance, crowd casters off, 1024 to 2048 maps.
- **Post-processing:** keep glow light, use no SSAO/SSR (unavailable on Mobile anyway), and MSAA 2x
  (cheap on tilers) rather than FXAA or SMAA if edges matter.
- **Textures:** ETC2/ASTC compressed, mipmaps on, small (unit atlas 256 to 512 px). 4.8 texture streaming
  can cap the memory budget.
- **Shader compilation hitches:** pre-warm all materials, particles and spell VFX on the loading screen.
  Watch the `PIPELINE_COMPILATIONS_*` monitors during the first run of a level.

## 3. CPU rules of thumb (GDScript)

- Nodes cost even when idle. `_process` on 300 nodes is about 300 virtual calls per frame. Disable
  processing on nodes that don't need it, and use data plus MultiMesh for crowds.
- Use static typing everywhere (typed opcodes), and packed arrays for hot data. Avoid `Variant` arrays and
  `Dictionary` lookups in inner loops.
- Hoist member and property access into locals before loops (`var pos := sim.pos`). Every
  `node.global_position` read goes through a property getter and may trigger a transform update.
- Avoid allocations per frame: no `Array.new()`, `duplicate()`, string formatting or lambdas inside hot
  loops. Reuse buffers.
- Signals are fine for events, but don't emit per unit per tick. Batch them (`army_count_changed` once per
  gate).
- `get_node()` / `$` in loops: cache the result with `@onready`.
- Physics ticks: the sim runs once per tick, and at low fps several ticks run per frame ("spiral of
  death"). Keep the sim cost well below the tick interval. Use `physics/common/max_physics_steps_per_frame`
  (default 8) as a safety cap. A 30 Hz tick with interpolation halves sim cost on low-tier devices.
- Threads: `WorkerThreadPool.add_group_task()` can split a crowd step across cores, but GDScript thread
  safety is on you (no scene tree access from threads; write disjoint array ranges only). Try algorithmic
  fixes and GDExtension first.

## 4. Thermal throttling and battery

- Phones sustain far less performance than their peak. After 3 to 10 minutes the clocks drop, and a game
  that holds 60 fps in the first minute may hit 40 fps by minute five. **Our runs last 3 to 5 minutes, so
  test full back-to-back runs, not 30-second clips.**
- Cap the frame rate deliberately: `Engine.max_fps = 60` (or 30 on the low tier). Leave V-Sync on in
  release builds. Uncapped frames waste power and heat.
- Offer a battery-saver mode (30 fps, 0.7 render scale). Default it on for low-tier devices, detected by
  GPU name (`RenderingServer.get_video_adapter_name()`) and RAM (`OS.get_memory_info()`). The
  `OS.get_processor_count()` heuristic is weak.
- Cool the device and use airplane mode for comparable measurements. Record device temperature and fps
  over a run (Perfetto on Android, Instruments on iOS).

## 5. Quality tiers (data-driven)

Create a `QualityTier` Resource (`low.tres`, `medium.tres`, `high.tres`) with fields such as render scale,
MSAA, shadow size and distance, max crowd draw count, particle multiplier, target fps and physics tick.
Apply it at startup and from the settings menu:

```gdscript
func apply_quality(q: QualityTier) -> void:
	var vp: Viewport = get_viewport()
	vp.scaling_3d_scale = q.render_scale
	vp.msaa_3d = q.msaa
	RenderingServer.directional_shadow_atlas_set_size(q.shadow_size, true)
	Engine.max_fps = q.target_fps
	Engine.physics_ticks_per_second = q.physics_ticks
	sun.directional_shadow_max_distance = q.shadow_distance
	sun.shadow_enabled = q.shadows
```

## 6. Occlusion, LOD, culling checklist

- [ ] The camera far plane is as short as the art allows (fog hides it).
- [ ] Segments behind the camera are freed or pooled. Only about 3 segments are alive.
- [ ] Each MultiMesh's `custom_aabb` is tight, and far hordes use a low-poly MultiMesh.
- [ ] Mesh LODs are generated for props, and `visibility_range` is set on decorative clutter.
- [ ] Occlusion culling only where walls actually block (mines, canyons). Measure, because it has a CPU cost.
- [ ] Shadows are off on small props and crowd units.

## 7. Physics tick

- `physics/common/physics_ticks_per_second` (default 60). Gameplay logic and the crowd sim run here.
- `physics/common/physics_interpolation = true` keeps a 30 Hz sim smooth at 60 fps rendering. Move
  objects in `_physics_process` only, and call `reset_physics_interpolation()` after teleports. Crowd
  renderers interpolate manually (see `crowds-multimesh.md`).
- **Jolt** has been the default 3D engine for new projects since 4.6 (`physics/3d/physics_engine`). For our
  few rigid bodies (boss debris, boulders) it is faster and more stable. Set it explicitly to "Jolt
  Physics" so an upgrade can't change it.
- 4.8 adds non-allocating space queries (`intersect_ray_into` and similar). Use them in loops that query
  many times per tick.

## 8. Device testing routine

1. Every week: one-click deploy to the reference low and mid Android devices. Use an iPhone once the iOS
   pipeline exists.
2. Run the "stress lane" debug level: 600 units, 300 enemies, 5 spell VFX, boss on screen. Record fps after
   1, 3 and 5 minutes.
3. Record the frame time, draw calls and unit counts from the debug overlay in a perf log
   (`docs/perf-log.md` or a spreadsheet) per build.
4. Investigate any regression above 10% before adding features.

## Sources

- https://docs.godotengine.org/en/stable/tutorials/performance/index.html
- https://docs.godotengine.org/en/stable/tutorials/performance/general_optimization.html
- https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html
- https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html
- https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html
- https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html
- https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/debug/the_profiler.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/debug/custom_performance_monitors.html
- https://docs.godotengine.org/en/stable/classes/class_performance.html
- https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/physics_interpolation_quick_start_guide.html
- https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html
- https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html
- https://godotengine.org/releases/4.6/ (tracing profilers, Jolt default)
- https://godotengine.org/releases/4.7/ (Perfetto default on Android)
- https://godotengine.org/releases/4.8/ (non-allocating physics queries, texture streaming)
