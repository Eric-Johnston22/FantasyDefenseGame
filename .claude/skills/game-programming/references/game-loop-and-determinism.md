# Game Loop, Timestep and Determinism

How to drive the simulation so it is stable on cheap phones, smooth on fast ones, and reproducible enough for daily seeded runs, replays and golden-seed tests.

## 1. Fixed vs variable timestep

| Approach | How it works | Good for | Problems |
|---|---|---|---|
| Variable (`pos += vel * delta`) | One update per rendered frame with the real frame time | Cameras, UI, cosmetic tweens | Results depend on frame rate: collisions get missed at low fps, behavior can't be reproduced, and large `delta` spikes break things |
| Fixed (`step(DT)` N times) | An accumulator feeds fixed-size ticks | Gameplay simulation, combat, spawning, anything that must be fair or reproducible | Needs interpolation so motion stays smooth, and can fall behind (the "spiral of death") |
| Semi-fixed | Variable, but `delta` is clamped or subdivided | Quick prototypes | Still not reproducible |

**Rule for this project:** the gameplay simulation (warband, horde, projectiles, gates, boss logic) always advances in fixed ticks. Presentation (MultiMesh transforms, camera, VFX, UI) runs every rendered frame and interpolates.

### The accumulator (Glenn Fiedler, "Fix Your Timestep!")
- Add the real frame time to an accumulator.
- While the accumulator holds at least `DT`, run one tick and subtract `DT`.
- What is left over, `alpha = accumulator / DT`, is how far we are between the previous and current sim states. Render `lerp(prev, curr, alpha)`.
- Clamp the frame time (for example to 0.25 s) and cap the steps per frame, so a slow device drops simulated time instead of spiralling.

### Choosing the tick rate
- Godot's built-in `_physics_process` is already a fixed-step loop. It defaults to 60 ticks/s (`physics/common/physics_ticks_per_second`) and caps catch-up steps with `max_physics_steps_per_frame`.
- For a crowd game on mobile, **a 30 Hz sim with 60 fps interpolated rendering** halves the simulation CPU cost. Fast projectiles then need swept collision (see spatial-partitioning.md).
- An explicit driver of your own (below) puts the tick count, time scale, pause and replay stepping under your control, and leaves Godot's physics settings alone. Use it if the sim does not rely on Godot physics bodies, and this design should not.

```gdscript
class_name SimDriver
extends Node
## Owns the fixed-step loop. The sim is a plain RefCounted object; this node only drives it.

const TICK_RATE: int = 30
const DT: float = 1.0 / TICK_RATE
const MAX_STEPS_PER_FRAME: int = 4
const MAX_FRAME_TIME: float = 0.25

@export var presenter: CrowdPresenter

var sim: GameSim
var tick: int = 0
var time_scale: float = 1.0   # debug slow-mo / fast-forward, separate from Engine.time_scale
var paused: bool = false
var _accum: float = 0.0
var _pending_input: InputCommand = InputCommand.new()

func _process(delta: float) -> void:
	_pending_input.steer_x = _sample_steer()          # latest input wins for the next tick
	if not paused:
		_accum += minf(delta, MAX_FRAME_TIME) * time_scale
		var steps: int = 0
		while _accum >= DT and steps < MAX_STEPS_PER_FRAME:
			_pending_input.tick = tick
			sim.step(_pending_input)
			_pending_input.ability_id = -1             # one-shot commands are consumed
			tick += 1
			_accum -= DT
			steps += 1
		if steps == MAX_STEPS_PER_FRAME and _accum >= DT:
			_accum = 0.0                               # drop time rather than spiral
	presenter.render(sim.warband, _accum / DT)   # alpha in [0, 1)

func _sample_steer() -> int:
	# Quantize input to an int so a replay reproduces it exactly.
	var x: float = get_viewport().get_mouse_position().x / get_viewport().get_visible_rect().size.x
	return roundi(clampf(x * 2.0 - 1.0, -1.0, 1.0) * 1000.0)
```

`InputCommand` is the Command pattern (see patterns.md). Every tick consumes exactly one command, and recording those commands gives you a replay.

## 2. Delta-time rules
- Inside `sim.step()` use only the constant `DT`. Never read `delta` or `Time.get_ticks_msec()`.
- Express rates per second (`speed_mps`, `dps`, `cooldown_s`) and multiply by `DT`. Tuning then survives a change of tick rate.
- Timers count down by `DT`, or better, store an absolute "ready at tick" integer, which can't accumulate float drift: `ready_tick = tick + ceili(cooldown_s * TICK_RATE)`.
- Frame-rate-independent smoothing in presentation code: `x = lerpf(x, target, 1.0 - exp(-sharpness * delta))`. A plain `lerp(x, t, 0.1)` per frame depends on fps.

## 3. Interpolation
Keep `prev_x/prev_z` and `pos_x/pos_z` columns in the sim (double buffering). At the start of each tick, copy current into previous. The presenter writes `lerpf(prev, curr, alpha)` into the MultiMesh.

- On teleports or spawns (gate spawn, revive) set `prev = curr` so the unit doesn't streak across the screen.
- For node-based actors (hero, boss) you can use Godot's built-in physics interpolation (Project Settings > Physics > Common > Physics Interpolation). Move them only in `_physics_process`, and call `reset_physics_interpolation()` after teleporting. With a custom `SimDriver`, interpolate them yourself the same way you do the crowd.
- Rendering is always up to one tick behind. At 30 Hz that is 33 ms of extra latency, which is fine for lane steering. If steering feels mushy, the camera and the hero's x position may follow input directly in presentation while the sim catches up next tick.

## 4. Determinism: what you need and what you can get

| Feature | Determinism needed | Achievable in GDScript |
|---|---|---|
| Daily seeded run (same level for everyone) | Same **content** from the same seed on every device and app version | Yes, if generation uses integer-only RNG that you own |
| Golden-seed regression tests | Same results on the same machine and build | Yes |
| Replays (watch your best run) | Same build, ideally the same device | Usually. Floats are deterministic for a given binary and CPU |
| Server-verified leaderboards / lockstep multiplayer | Bit-exact across ARM, x86 and builds | Hard. Needs fixed-point math and software trig. **Out of scope.** Verify plausibility instead |

### Rules that make the sim reproducible
1. **One source of randomness per purpose, all seeded from the run seed**: `level_rng`, `combat_rng`, `spawn_rng`. Cosmetic randomness (particle jitter, idle animation offsets) uses a separate unseeded RNG, so turning VFX on or off can't change gameplay.
2. **Never** call the global `randf()`/`randi()` in sim code. Lint for it with a grep in CI.
3. Fixed `DT`, a fixed iteration order (SoA arrays indexed 0..n-1), and no iteration over hash-ordered containers. Godot `Dictionary` keeps insertion order, which is deterministic but fragile, so prefer arrays.
4. No physics-engine bodies in the sim. Godot physics is not guaranteed to be deterministic.
5. No wall-clock time, frame counts or `Engine.get_frames_drawn()` in sim decisions.
6. Quantize recorded inputs (ints), and record the **build version** with the replay.
7. Keep simulation-relevant state out of presentation. Animation events must not feed back into damage timing. Use sim timers.

### Float caveats (a hedged summary)
- IEEE-754 `+ - * / sqrt` are exactly specified. Differences across machines come from compiler choices (fused multiply-add, x87 vs SSE, reordering) and from transcendental functions (`sin`, `cos`, `atan2`, `exp`, `pow`), whose library implementations vary by platform.
- GDScript `float` is 64-bit. `PackedFloat32Array` rounds on store. Both are deterministic for the same binary on the same CPU family.
- For this game: generate *content* (chunks, gates, wave composition) with integer math only, and accept that *combat replays* are same-build, best effort. If cross-device replay verification is ever needed, move the sim to fixed-point ints, for example 1/1000 m units in `PackedInt32Array`, and use lookup-table trig.

### Godot RNG and seed stability
`RandomNumberGenerator` is seedable, and its `state` can be saved and restored. The Godot docs say the algorithm (currently PCG32) is an implementation detail that may change. Two players on different app builds on the same day could therefore, in theory, get different daily levels after an engine upgrade. For daily runs and golden tests, use an RNG you own:

```gdscript
class_name SeededRng
extends RefCounted
## Small 32-bit xorshift PRNG with a stable algorithm across engine versions.
## Integer-only, so it's safe from float differences. Good enough for content, not for crypto.
## GOTCHA (verified on Godot 4.8): inside this class a bare `randf()` call resolves to the GLOBAL
## randf(), not this method. Always write `self.randf()`. scripts/run-tests.ps1 flags bare calls in core/.

const MASK32: int = 0xFFFFFFFF
var state: int = 1

func _init(seed_value: int = 1) -> void:
	state = SeededRng.hash32(seed_value)
	if state == 0:
		state = 0x9E3779B9

func next_u32() -> int:
	var x: int = state
	x ^= (x << 13) & MASK32
	x ^= x >> 17
	x ^= (x << 5) & MASK32
	state = x & MASK32
	return state

func randf() -> float:
	return float(next_u32()) / 4294967296.0          # [0, 1)

func randi_range(lo: int, hi: int) -> int:
	return lo + int(next_u32() % (hi - lo + 1))      # tiny modulo bias, fine for gameplay

func chance(p: float) -> bool:
	return self.randf() < p  # self. is REQUIRED: a bare randf() calls the GLOBAL rng (verified Godot 4.8)

func pick_weighted(weights: PackedFloat32Array) -> int:
	var total: float = 0.0
	for w: float in weights:
		total += w
	var r: float = self.randf() * total
	for i: int in weights.size():
		r -= weights[i]
		if r < 0.0:
			return i
	return weights.size() - 1

## Integer avalanche hash ("lowbias"-style). Multipliers < 2^27 keep products inside int64.
static func hash32(v: int) -> int:
	var x: int = v & MASK32
	x = (((x >> 16) ^ x) * 0x45d9f3b) & MASK32
	x = (((x >> 16) ^ x) * 0x45d9f3b) & MASK32
	x = (x >> 16) ^ x
	return x

## Derive independent sub-seeds: derive(run_seed, STREAM_SPAWN, segment_index).
static func derive(base: int, stream: int, index: int = 0) -> int:
	return hash32(hash32(hash32(base) ^ stream) ^ index)
```

### Daily seed
```gdscript
static func daily_seed() -> int:
	var d: Dictionary = Time.get_date_dict_from_system(true)   # UTC, so everyone shares one day
	return SeededRng.hash32(int(d.year) * 10000 + int(d.month) * 100 + int(d.day))
```
- Use **sub-seeds per segment and per stream**, for example `derive(seed, STREAM_GATES, seg)`. Then adding a new gate type doesn't shift every later enemy roll. This keeps daily runs stable across small content patches and makes bugs local.
- Store `content_version` in the daily-run payload. If the chunk library changed, the same seed legitimately produces a different level. Show the version in the leaderboard key.

## 5. Replays
A replay is `{build, content_version, seed, hero_id, loadout, commands: PackedInt32Array}`, with one `steer_x` per tick plus sparse `(tick, ability_id)` events. For runs of 3 to 5 minutes at 30 Hz that is about 9,000 ints, roughly 36 KB raw, and it compresses well.
- To play back, feed the recorded commands to `sim.step()` instead of live input. Run the presenter as normal.
- Checksum the sim state every N ticks during recording (see testing-simulation.md). On playback, a mismatch tells you exactly where determinism broke.

## Sources
- Glenn Fiedler, "Fix Your Timestep!": https://gafferongames.com/post/fix_your_timestep/
- Glenn Fiedler, "Floating Point Determinism": https://gafferongames.com/post/floating_point_determinism/
- Robert Nystrom, Game Programming Patterns, "Game Loop": https://gameprogrammingpatterns.com/game-loop.html
- Nystrom, "Double Buffer": https://gameprogrammingpatterns.com/double-buffer.html
- Godot docs, Physics interpolation introduction: https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/physics_interpolation_introduction.html
- Godot docs, Using physics interpolation: https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/using_physics_interpolation.html
- Godot docs, RandomNumberGenerator: https://docs.godotengine.org/en/stable/classes/class_randomnumbergenerator.html
- GDC 2024, Pollard & Bradley, Cross-platform determinism (slides): https://media.gdcvault.com/gdc2024/Slides/GDC+slide+presentations/Pollard_Bradley_CrossPlatformDeterminism+2024-03-26+09.34.19.pdf
- "Minimizing the Pain of Lockstep Multiplayer" (fixed-point approach): https://www.gamedeveloper.com/programming/minimizing-the-pain-of-lockstep-multiplayer
