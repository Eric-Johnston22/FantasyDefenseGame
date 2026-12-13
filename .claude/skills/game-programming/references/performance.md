# Performance: Profiling First, Allocation Discipline, Mobile Budgets, Float vs Fixed

The brief's target: mid-range Android and iOS phones, 60 fps goal and 30 fps floor, hundreds of units. GDScript first, with GDExtension or C# only where profiling demands it.

## 1. Profiling-first workflow
1. **Measure on the target device class**, not the dev PC. Keep a reference mid-range Android phone (and an older one as the floor device). Mobile CPUs are typically several times slower per thread than a desktop. Treat any PC number as optimistic.
2. **Reproduce a worst case on demand**: a debug command `stress` that fills the warband, horde and projectiles to capacity in a boss fight. Optimize against that, not an average moment.
3. **Instrument per system**: wrap each sim phase with `Time.get_ticks_usec()` and keep rolling averages and maxima (overlay plus `Performance.add_custom_monitor`). Use Godot's built-in Profiler (Debugger > Profiler) for script-function hotspots and the Visual Profiler for CPU/GPU frame breakdown. Deploy to the device with remote debug so the profilers work on the phone.
4. **Find the bound**: if frame time is high but sim plus script time is low, you're GPU or draw bound. Look at the overdraw of transparent VFX, shadow casters, and MultiMesh counts. The `godot-engine` skill covers rendering settings.
5. Change **one thing**, re-measure, keep or revert. Write down the numbers.
6. **Sustained tests**: run 10 to 15 minutes of endless mode on the device. Phones throttle under heat, so the 60 fps you see in minute 1 may be 40 in minute 8. Budget headroom accordingly.

## 2. Frame budget (a starting point; refine with measurements)
At 60 fps the frame is 16.6 ms, but plan to use about 70% of it (about 11.5 ms) to survive throttling and OS jitter.

| System | Budget per rendered frame | Notes |
|---|---|---|
| Sim (30 Hz tick, amortized) | ≤ 3 ms average, ≤ 5 ms worst tick | Time-slice targeting and separation |
| Presentation writes (MultiMesh buffers, VFX) | ≤ 2 ms | One buffer push per type |
| UI | ≤ 1 ms | Event-driven, no polling scans |
| Engine, render submit, GPU | the rest | Check with the Visual Profiler |

If the 60 fps goal can't be met, a stable 30 is better than a jittery 45-60. Let players choose, and default to 30 on weak devices.

## 3. CPU cost model for GDScript (rules of thumb)
- Cost scales with the **number of interpreted operations**. One `Vector2` operation is cheaper than two scalar ones. A built-in call (`PackedFloat32Array.fill`, `Vector2.limit_length`, `Array.sort`) runs native code and beats a GDScript loop doing the same.
- **Static typing** enables faster typed opcodes. Type everything, and enable the `UNTYPED_DECLARATION` warning (Project Settings > Debug > GDScript, advanced settings) as an error in `sim/`.
- **Function calls are expensive** relative to inline arithmetic. In the hottest loops (per unit per tick), inline small helpers. Elsewhere, prefer readability.
- **Member access is slower than local access.** Hoist constants and type-table lookups out of inner loops: `var spd: float = max_speed` before the loop.
- **Do work less often**: stagger by `(i + tick) % K`, use dirty flags for derived data, cache per type rather than per unit, and skip rear ranks for contact checks.
- **Do work for fewer things**: cap simulated counts (reserves), merge tiny enemies into "swarm" entities if needed (one sim row drawn as 5 goblins with shader offsets), and despawn off-screen leftovers.
- When a system is still over budget after this, **port that system**, not the whole game, to GDExtension (C++, or Rust via godot-rust) or C#. Keep the SoA layout, so the port is mechanical and the interface is "pass packed arrays in, get packed arrays out".
- `WorkerThreadPool.add_group_task()` can split a batch across cores. Use it only for embarrassingly parallel work (each index writes only its own row), make sure it stays deterministic (no shared RNG), and measure. Thread overhead can exceed the gain for small N in GDScript.

## 4. Allocation and GC discipline
GDScript has no tracing garbage collector. Objects are reference-counted, or manual for `Node`/`Object`, so there are no GC pauses. **Allocations still cost**, both in the allocation itself and in refcount churn, and they can fragment memory on long sessions. In per-tick or per-frame code:

| Avoid in hot paths | Do instead |
|---|---|
| `Array`/`Dictionary` literals created per call | Preallocated scratch buffers owned by the system (`PackedInt32Array` sized once) |
| `append` on growing arrays mid-fight | `resize(CAPACITY)` once plus a `count` |
| `RefCounted.new()` per hit or projectile (DamageInfo objects) | SoA queues (`DamageQueue`) |
| `instantiate()` / `queue_free()` for VFX and numbers | Node pools (patterns.md) |
| String formatting, `str()`, `print()` per frame | Format only when the overlay refreshes (about 4 Hz). Strip logs in release |
| Signals per entity per tick | Batched `SimEvents` drained once per frame |
| Lambdas or `Callable`s created per frame | Create once and store |
| `slice()`, `duplicate()`, `filter()`, `map()` on big arrays per tick | Index loops over existing buffers |
| `get_node()` / `$Path` in loops | Cache references in `_ready` |
| Reading built-in array properties (`multimesh.buffer`, `mesh.surface_get_arrays`) | They return **copies**. Build your own buffer and push it |

Check with the Debugger > Monitors object and memory counts: a steady upward climb during a fight means a leak or pooling miss.

## 5. Float vs fixed-point
- Use **float** (GDScript's 64-bit `float`, and 32-bit storage in packed arrays) for all simulation in this game. It's fast, simple, and deterministic on the same build and platform family. That covers golden tests and same-device replays.
- **Integer-only** code for content generation (`SeededRng`, budgets as int points where practical) makes daily seeds identical everywhere.
- Use **fixed-point** (ints in, say, millimeters, with lookup-table trig) only if you later need bit-exact cross-platform simulation: server-verified leaderboards, async PvP ghosts, lockstep multiplayer. It costs readability and some speed in GDScript (manual scaling, overflow care) and isn't worth it now. If it becomes necessary, the SoA layout makes the conversion contained.
- Float pitfalls that matter even without cross-platform needs: don't use `==` on accumulated floats (use tick integers for timers), and keep world coordinates small. Re-center long endless runs by shifting all positions back every N meters (a floating-origin shift) so 32-bit storage keeps precision. At 10 km, float32 spacing is about 1 mm, which is fine, but endless mode can go further.

## 6. Mobile-specific notes
- **Thermal**: sustained load matters more than peak. Fewer wasted cycles (30 Hz sim, staggered AI, capped particles) means longer battery life and less throttling.
- **Big.LITTLE cores**: the main thread may land on a slower core at times. That's another reason for headroom and the frame-time cap in `SimDriver`.
- **Memory**: keep content Resources lean and stream realm assets per realm. Packed arrays at capacity are tiny (a few hundred KB total), so don't over-optimize them.
- **Battery and frame pacing**: let players pick a 30 or 60 fps cap. Godot's `Engine.max_fps` and V-Sync settings are covered by the `godot-engine` skill.

## Sources
- Godot docs, General optimization tips: https://docs.godotengine.org/en/stable/tutorials/performance/general_optimization.html
- Godot docs, CPU optimization: https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html
- Godot docs, The Profiler: https://docs.godotengine.org/en/stable/tutorials/scripting/debug/the_profiler.html
- Godot docs, Optimization using MultiMeshes: https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
- Godot docs, GDScript static typing: https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html
- Godot docs, WorkerThreadPool: https://docs.godotengine.org/en/stable/classes/class_workerthreadpool.html
- Godot docs, Performance singleton: https://docs.godotengine.org/en/stable/classes/class_performance.html
- Robert Nystrom, "Data Locality": https://gameprogrammingpatterns.com/data-locality.html
- Glenn Fiedler, "Floating Point Determinism": https://gafferongames.com/post/floating_point_determinism/
- Lock-step simulation paper (float determinism in practice): https://arxiv.org/pdf/1705.09704
