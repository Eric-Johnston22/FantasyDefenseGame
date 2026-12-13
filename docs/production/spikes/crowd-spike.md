# G03 Crowd spike — results (2026-12-13)

**Question:** can we move and draw hundreds of crowd units per frame with GDScript + MultiMesh?
**Answer (PC):** yes. Drawing is nearly free; the GDScript movement/separation loop is the limit, and it grows faster than linearly.

Spike: `game/spikes/crowd_spike/` (throwaway). Army (blue) in a sunflower formation steering across a 12 m lane, horde (red) streaming at it, uniform-grid separation for everyone, one MultiMesh per side rebuilt and uploaded with `RenderingServer.multimesh_set_buffer` each frame, `crowd_unit.gdshader` from the game-shaders skill. Units are 408-vertex capsules (realistic final budget). **Worst case on purpose:** the sim runs every rendered frame (the game will tick at 30 Hz).

Machine: Ryzen 7 9800X3D, Radeon RX 9070 XT, Godot 4.8, Mobile renderer, vsync off. Raw data: `game/spikes/crowd_spike/results_mobile.csv`.

| Units (army + horde) | FPS | Frame ms | Sim ms | Upload ms | GPU ms |
|---|---|---|---|---|---|
| 150 | 1738 | 0.58 | 0.17 | 0.01 | 0.03 |
| 300 | 702 | 1.42 | 0.35 | 0.02 | 0.05 |
| 500 | 581 | 1.72 | 0.72 | 0.04 | 0.08 |
| 1000 | 310 | 3.23 | 2.69 | 0.07 | 0.13 |
| 2000 | 77 | 12.97 | 12.44 | 0.14 | 0.18 |
| 4000 | 19 | 54.46 | 53.23 | 0.27 | 0.28 |

(8000 was also run: unplayable. One 132 ms hitch at the 300 step was a one-off OS/allocation spike.)

## What it means

1. **Rendering approach is validated.** MultiMesh + one buffer upload per side costs < 0.5 ms even at 4000 units. GPU cost on a phone will be much higher than on this desktop card and still needs a device test (G03b), but draw calls stay at ~2 for the whole crowd.
2. **The sim is the budget.** Cost rises super-linearly because the crowd gets denser (more neighbours per grid cell) as count grows.
3. **Phone estimate (unverified):** assume a mid-range phone CPU is ~4–6x slower single-threaded than this desktop. Then ~500 units ≈ 3–4 ms per sim tick, ~1000 units ≈ 11–16 ms — too much once combat and targeting are added.
4. **Working budget for the greybox: ~300 rendered units per side max, design for ~150 per side** (the game-design skill's render cap R = 150 with "banner stacks" above it). That costs ~0.35 ms on PC (~2 ms on a phone) and leaves room for combat.

## Levers if we need more (in order of cost)

1. Tick at 30 Hz with interpolation (planned anyway) — halves sim cost per rendered frame.
2. Skip army-vs-army separation (formation slots already space them); separate only at the clash line.
3. Spread separation across ticks (half the agents per tick).
4. Move the crowd inner loops to a C++ GDExtension (typically 10x+ faster) — only if the design needs it after playtests.

## Next

- G03b: run the same scene on a mid-range Android phone (needs decision D3: a test phone).
- Risk R1 (crowd perf) moves from "unknown" to "understood on PC, unproven on device".
