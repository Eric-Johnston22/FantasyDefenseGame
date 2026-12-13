---
name: godot-engine
description: Godot 4 engine knowledge for the Fantasy Warband Runner (portrait 3D mobile crowd-runner, hundreds of units, PC prototype first). Covers project layout and naming, typed GDScript 4, scenes/signals/autoloads, custom Resources for data-driven tuning (units, gates, enemies), choosing a renderer (Mobile vs Compatibility), portrait camera, lights/shadows/particles on mobile, MultiMesh crowd rendering and spatial hashing instead of per-unit nodes, pooling, glTF/Blender import and animation, touch input and mouse emulation, stretch/safe areas, Control UI/HUD, audio buses, profiling, Android/iOS export, IAP and AdMob plugins, save data, localization, GUT/gdUnit4 tests and headless CI. Use whenever writing or reviewing GDScript, .tscn/.tres files, project.godot settings, shaders, import or export presets for this project, or when deciding how to implement a feature in Godot.
---

# Godot Engine (Godot 4.x) for Fantasy Warband Runner

The game is a portrait, one-finger, 3D "math-gate crowd runner" with hundreds of units. We prototype on PC with
placeholder shapes, then ship to mid-range Android and iOS phones at a 60 fps goal and a 30 fps floor. See
`docs/game-brief.md`.

## Version policy

- **Current stable is Godot 4.8** (released 10 Dec 2026). docs.godotengine.org/en/stable now serves 4.8.
  The previous line is 4.7.x (4.7.0 in June 2026, 4.7.2 in Aug 2026).
- **This machine has Godot 4.8 stable (standard build, GDScript only)** at
  `C:\Users\ericm\Downloads\Godot_v4.8-stable_win64.exe\` (a folder holding `Godot_v4.8-stable_win64.exe` and
  `Godot_v4.8-stable_win64_console.exe`; update this path if the install moves). Use the `_console.exe` for
  headless and CLI runs. Godot 4.6 (.NET) is also installed at `C:\Program Files\Godot_v4.6-stable_mono_win64\`
  but is no longer the project version.
- **Verified on 4.8 (2026-12-13):** every full script in this skill parses; the crowd/gate tests pass; the
  save, pool, store and audio code runs; the MultiMesh buffer layout (12 transform + 4 color + 4 custom floats,
  row-major) reads back exactly. All game-shaders recipes compile on Forward+, Mobile and Compatibility.
- **Project pin: Godot 4.8.x.** Stay on one minor version per milestone and read the migration guide before
  moving up. Before upgrading, check that each plugin we depend on (billing, AdMob, GUT or gdUnit4) has a
  build for the new version. Third-party plugins usually lag a new minor release by weeks.
- Check that APIs exist in the pinned version. Recent additions this project relies on:
  - 4.4: typed `Dictionary[K, V]`; Jolt available as an option; 3D physics interpolation.
  - 4.5: `@abstract` classes and methods; variadic `...args`; script backtracing; Mobile renderer uses F16 on
    supported GPUs.
  - 4.6: Jolt is the default for new 3D projects; new IK (`IKModifier3D` family); glow blends before tonemapping.
  - 4.7: built-in `VirtualJoystick` node; `Tween.tween_await()`; GABE (Android Gradle builds on device); Android
    splash config.
  - 4.8: non-allocating physics queries (`intersect_shape_into` and similar); `InputEventScreenTouch.long_press`;
    Android SDK setup inside the editor (**Project > Setup Android Build...**); texture streaming; `Trail3D`;
    C# needs .NET 10.
- 4.7 and 4.8 APIs (marked above) are available now that the project is on 4.8. Before using one, check plugins we depend on still work with it.
- If you are unsure whether an API exists, fetch the class page at
  `https://docs.godotengine.org/en/stable/classes/class_<lowercase>.html`, or the raw XML at
  `https://raw.githubusercontent.com/godotengine/godot/4.8-stable/doc/classes/<Class>.xml`.

## Project conventions

### Folder layout (feature-first)

**This is the canonical project layout.** Other skills (game-programming, blender-3d, game-shaders) defer to it.
`core/` holds the pure simulation (the game-programming skill's "sim" layer): no `Node`, `get_tree()`,
`Input` or `$` in it. `features/*` holds the presentation side that reads sim state and draws it.

```
res://
  project.godot
  addons/                 # third-party plugins only (gut/ or gdUnit4/, admob/, billing/)
  autoload/               # singletons: game_state.gd, events.gd, save_service.gd, audio_service.gd
  core/                   # engine-agnostic sim code: crowd_sim.gd, spatial_hash.gd, rng.gd
  data/                   # .tres instances: data/units/militia.tres, data/gates/x2_archers.tres
    defs/                 # Resource class scripts: unit_def.gd, gate_def.gd, enemy_def.gd, level_def.gd
  features/
    warband/              # warband.tscn + warband.gd + crowd_renderer.gd + shaders
    gates/                # gate.tscn, gate.gd
    enemies/              # horde.tscn, boss_*.tscn
    hero/
    level/                # lane segments, level_runner.gd
  ui/                     # hud.tscn, menus, theme/main_theme.tres
  audio/                  # sfx/, music/, default_bus_layout.tres
  art/                    # imported assets (source .blend files live outside res://, in ../art-src/)
    models/{units,heroes,bosses,env,props,vfx}/   # .glb exported by blender-3d scripts
    vat/                  # <unit>_vat.exr + <unit>_vat.json + <unit>_vat.glb (see game-shaders vat_crowd)
    materials/            # shared .tres materials, e.g. m_palette.tres
    textures/             # palette_*.png, flipbooks
  shaders/                # shared .gdshader + .gdshaderinc (fw_common.gdshaderinc) from the game-shaders skill
  tools/                  # @tool / editor scripts: import/post_import_*.gd, balance_sim.gd, chunk_baker.gd
  localization/           # strings.csv -> generated .translation
  tests/                  # unit/, sim/, golden/ (see game-programming testing-simulation.md)
```

- Put a scene and its script side by side, with matching snake_case names (`gate.tscn` + `gate.gd`).
- Keep `.blend` sources in a sibling `art-src/` folder outside `res://`, or add a `.gdignore`. Export `.glb`
  into `res://art/`.
- Add `.godot/` to `.gitignore`. Commit `*.import` files and `export_presets.cfg`, but **never commit
  keystores or passwords**. Pass passwords through env vars such as `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`.

### Naming (from the official style guide)

| Thing | Style | Example |
|---|---|---|
| Files and folders | snake_case | `crowd_renderer.gd`, `x2_archers.tres` |
| `class_name`, node names | PascalCase | `class_name UnitDef`, node `CrowdRenderer` |
| Functions and variables | snake_case | `func apply_gate(gate: GateDef) -> void` |
| Private members | leading underscore | `var _positions: PackedVector3Array` |
| Signals | past tense, snake_case | `signal gate_passed(gate: GateDef)` |
| Constants and enum values | CONSTANT_CASE | `const MAX_UNITS := 600`, `enum Tier { MILITIA, KNIGHT }` |
| Input actions | snake_case | `steer`, `hero_ability_1`, `pause` |

Order inside a script: `@tool`/`class_name`/`extends`, a doc comment, signals, enums, constants, `@export`
vars, public vars, private vars, `@onready` vars, `_init`, `_ready`, other virtuals, public methods,
private methods.

### Typing rules (non-negotiable)

- Give every variable, parameter and return value a static type. Use `:=` only when the right side makes
  the type obvious.
- In Project Settings > Debug > GDScript (enable Advanced Settings), set `untyped_declaration`,
  `unsafe_property_access` and `unsafe_method_access` to **Warn**, or to **Error** on CI.
- Use typed containers: `Array[UnitDef]`, `Dictionary[StringName, int]`. In hot loops use packed arrays
  (`PackedVector3Array`, `PackedFloat32Array`, `PackedInt32Array`).
- Use `StringName` literals (`&"steer"`) for input actions, groups and signal names in hot paths.
- Cast node lookups (`$Hud as Hud`), or better, use `@onready var hud: Hud = %Hud` with scene-unique names.
- Typed code compiles to optimized opcodes, so it runs faster and catches errors at parse time.

### Architecture rules

- **Call down, signal up.** A parent calls methods on its children. Children emit signals and never reach
  up the tree with `get_parent()`.
- Keep autoloads to a minimum: `Events` (a global signal bus for cross-feature events), `GameState` (run
  and meta progress), `SaveService`, `AudioService`. Gameplay systems belong in scenes.
- **Tuning lives in Resources.** Never hard-code a unit's HP, a gate value or enemy stats in scripts. See
  `references/data-driven-resources.md`.
- **Units are not nodes.** The warband and hordes are data (packed arrays) drawn with MultiMesh. Bosses,
  the hero, gates and projectiles under ~50 can be nodes.
- Run the simulation in `_physics_process` (fixed tick) and smooth visuals in `_process`. Enable physics
  interpolation so a 30 or 60 Hz tick still looks smooth.

## Decision tables

### Renderer

| Option | Use when | Notes |
|---|---|---|
| **Mobile** (Vulkan/Metal/D3D12) | **Default for this project** | Good 3D on mid-range phones. MSAA works. No SSAO, SSR, SDFGI or VoxelGI. Per-mesh limit of 8 omni and 8 spot lights. |
| Compatibility (OpenGL ES 3 / WebGL2) | Low-end and old Android, web builds, the iOS simulator | Widest device support. Fewer effects. Fallback if Vulkan drivers misbehave on target devices. |
| Forward+ | Never for shipping | Desktop only and poorly optimized for mobile. Don't prototype in it either, or you'll design around effects the phone build lacks. |

Set `rendering/renderer/rendering_method = "mobile"` (its `.mobile` override already defaults to `mobile`).
Prototype on PC with the Mobile renderer so that what we see on PC is what ships.

### Crowd rendering

| Unit count (one type) | Approach |
|---|---|
| < 30 and needs skeletal animation (hero, bosses) | Scene instance with `Skeleton3D` + `AnimationTree` |
| 30 – 5,000 (warband, hordes) | **One `MultiMeshInstance3D` per unit type and LOD**, written from packed arrays each tick. Animate in the vertex shader (bob, sway, or vertex-animation textures) through `INSTANCE_CUSTOM`. |
| Many short-lived types (projectiles, coins) | MultiMesh per type, or `GPUParticles3D` for pure visuals |
| Need to bypass nodes entirely | `RenderingServer.multimesh_*` / `instance_*` with RIDs. Free them yourself with `RenderingServer.free_rid`. |

### Collision and spatial queries

| Need | Use |
|---|---|
| Unit to unit separation, melee range, AoE hits on hundreds of units | **Manual spatial hash** (grid on the XZ plane) in `core/spatial_hash.gd` |
| Warband passes through a gate, hits a pickup | Compare the crowd's z against the gate's z and the lane x range (pure math). Use `Area3D` only for a few large triggers. |
| Projectile raycasts against bosses and props | `PhysicsDirectSpaceState3D.intersect_ray` (4.8: `intersect_ray_into` avoids allocation) |
| Boss and terrain collision, ragdoll-ish debris | Jolt bodies (default physics engine since 4.6) |
| Never | One `CharacterBody3D` or `Area3D` per crowd unit. This does not scale on mobile. |

### Other choices

| Topic | Choice |
|---|---|
| Particles | `GPUParticles3D` on Mobile, with small amounts and one-shot pooled emitters. `CPUParticles3D` on Compatibility, or when you need deterministic or CPU-side control. |
| Shadows | One `DirectionalLight3D` with a short shadow max distance (about 40 m), 2 PSSM splits or orthogonal mode, and soft shadows off. Crowd units can use a cheap blob-shadow decal or a baked AO darkening. |
| Physics tick | 30 Hz sim with interpolation on low tiers, 60 Hz otherwise (`physics/common/physics_ticks_per_second`) |
| Language | GDScript first. Move to C# or GDExtension (C++, godot-cpp) only for a profiled hotspot such as crowd sim beyond about 2,000 units or pathfinding. |
| Tests | GUT 9.x (simplest) or gdUnit4 6.x (richer, scene runner). Pick one. See `references/testing-and-ci.md`. |

## Quick recipes

### project.godot essentials (portrait mobile)

```ini
[display]
window/size/viewport_width=720
window/size/viewport_height=1280
window/handheld/orientation=1          ; 1 = portrait
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
; PC prototype: a tall window to mimic a phone
window/size/window_width_override=405
window/size/window_height_override=880

[input_devices]
pointing/emulate_touch_from_mouse=true ; mouse generates ScreenTouch/ScreenDrag on PC

[physics]
common/physics_ticks_per_second=60
common/physics_interpolation=true

[rendering]
renderer/rendering_method="mobile"
textures/vram_compression/import_etc2_astc=true
anti_aliasing/quality/msaa_3d=1        ; 2x MSAA, cheap on tile-based GPUs
```

### Typed node script skeleton

```gdscript
class_name Gate
extends Node3D
## A rune gate the warband passes through.

signal passed(gate: Gate, def: GateDef)

@export var def: GateDef

var _consumed: bool = false

@onready var _label: Label3D = %ValueLabel


func _ready() -> void:
	assert(def != null, "Gate needs a GateDef")
	_label.text = def.display_text()


func try_consume(warband_z: float) -> bool:
	if _consumed or warband_z < global_position.z:
		return false
	_consumed = true
	passed.emit(self, def)
	return true
```

### Steering with one finger (works with mouse when touch emulation is on)

```gdscript
class_name SteerInput
extends Node

@export var sensitivity: float = 0.015  # world units per screen pixel
var steer_x: float = 0.0
var _active_index: int = -1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _active_index == -1:
			_active_index = t.index
		elif not t.pressed and t.index == _active_index:
			_active_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _active_index:
			steer_x = clampf(steer_x + d.screen_relative.x * sensitivity, -4.0, 4.0)
```

### Awaiting and tweens

```gdscript
func play_gate_feedback(node: Node3D) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, ^"scale", Vector3.ONE * 1.3, 0.12)
	tw.tween_property(node, ^"scale", Vector3.ONE, 0.18)
	await tw.finished
```

### Instancing pooled scenes

```gdscript
const ARROW_SCENE: PackedScene = preload("res://features/warband/arrow_fx.tscn")
var _pool: Array[Node3D] = []

func acquire() -> Node3D:
	var n: Node3D = _pool.pop_back() if not _pool.is_empty() else ARROW_SCENE.instantiate() as Node3D
	if n.get_parent() == null:
		add_child(n)
	n.show()
	n.process_mode = Node.PROCESS_MODE_INHERIT
	return n

func release(n: Node3D) -> void:
	n.hide()
	n.process_mode = Node.PROCESS_MODE_DISABLED
	_pool.push_back(n)
```

For crowd rendering, the spatial hash and full examples, see `references/crowds-multimesh.md`.

### Headless checks on this machine (Git Bash)

```bash
G="/c/Users/ericm/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe"
"$G" --headless --path . --import                              # (re)import, register class_names
"$G" --headless --path . -s addons/gut/gut_cmdln.gd -gexit     # run GUT tests
"$G" --headless --path . --quit-after 300                      # smoke-run main scene for 300 frames
```

A `-s` script that extends `SceneTree` should do its work in `_process` (or after `await process_frame`),
not in `_init`. Nodes added in `_init` don't get `_ready` until the main loop starts.

## Common pitfalls

1. **One node per unit.** 300 `CharacterBody3D` or `Area3D` nodes cost a lot of CPU on a phone, even when
   idle. Use packed arrays, MultiMesh and a spatial hash.
2. **Setting `use_colors` or `use_custom_data` after `instance_count`.** These flags only apply while the
   count is 0, so set them first. Set `transform_format` first of all.
3. **MultiMesh culling is all or nothing.** The whole MultiMesh shares one AABB. If instances drift outside
   it, set `custom_aabb`, or the crowd pops out of view. Split very long lanes into chunks.
4. **Buffer size mismatch.** `multimesh_set_buffer` needs `instance_count * stride` floats. Use
   `visible_instance_count` to draw fewer instances, not a shorter buffer.
5. **Reading back from servers every frame.** Calls such as `multimesh.get_instance_transform()` stall the
   renderer. Keep the source of truth in GDScript arrays.
6. **Untyped hot loops.** A `for` loop over `Array` (Variant) in GDScript is several times slower than a
   typed or packed one. Cache `size()`, avoid allocating inside loops, and hoist property lookups such as
   `self.position` into locals.
7. **Forward+ in the prototype.** Effects like SSAO, SSR and SDFGI silently disappear on the Mobile
   renderer. Prototype with Mobile.
8. **Shader compilation hitches** the first time an effect appears. Pre-warm materials and particles on a
   loading screen (draw them once off-screen), and keep the shader cache enabled.
9. **Moving things in `_process` while physics interpolation is on.** Move simulated objects in
   `_physics_process`. Call `reset_physics_interpolation()` after teleporting or respawning a pooled node.
10. **`get_node()` paths that break** when a scene is reorganized. Use `%UniqueName` together with
    `@onready`, or `@export var target: Node3D`.
11. **Editing a shared Resource at runtime** changes it for every user, including the in-editor `.tres` while
    you play in the editor. Call `def.duplicate()`, or keep runtime state in separate objects.
12. **`preload` cycles and heavy autoloads** slow startup. Lazy-`load()` big assets per level, or use
    `ResourceLoader.load_threaded_request`.
13. **Shipping a debug build or a debug keystore** to the stores. Release builds need **Export With Debug**
    unchecked. AAB export needs a Gradle build.
14. **Ignoring the safe area.** Notches and home indicators cover the HUD. Use
    `DisplayServer.get_display_safe_area()`.
15. **Testing only in the editor.** Thermal throttling, driver bugs and touch feel only appear on a real
    device. Deploy to a mid-range Android phone every week (one-click deploy).
16. **Too many GPU particles and transparent overdraw.** Big alpha quads covering the screen (smoke, magic
    AoE) kill fill rate on mobile GPUs. Prefer opaque or alpha-scissor materials and small particles.
17. **Leaking RIDs.** Anything made with `RenderingServer.*_create()` or `PhysicsServer3D.*_create()` must be
    freed in `_exit_tree` / `NOTIFICATION_PREDELETE`.
18. **`as` casts that fail silently** return `null`. Use `assert(x is T)` where a failure would be a bug.

## Reference files

| File | Contents |
|---|---|
| `references/architecture-and-gdscript.md` | Scene tree lifecycle and order, signals, groups, autoloads, PackedScene, GDScript 4 features (annotations, lambdas, typed collections, await, `@abstract`, variadics), style guide, when to use C# or GDExtension, audio buses, save data, localization |
| `references/data-driven-resources.md` | Custom Resource classes for units, gates, enemies, levels and boons; `.tres` workflow; runtime duplication; validation tool scripts |
| `references/3d-rendering-mobile.md` | Renderer details, portrait Camera3D rig, lights and shadows, WorldEnvironment, particles, materials and shaders, LOD and occlusion, glTF import from Blender, AnimationPlayer and AnimationTree, skeleton costs |
| `references/crowds-multimesh.md` | Working CrowdRenderer, CrowdSim (SoA), SpatialHash, instance shader, RenderingServer direct use, pooling, LOD split, physics alternatives |
| `references/input-and-ui-mobile.md` | Touch events, mouse emulation, input map, orientation and stretch, safe areas, Control layout, containers, themes, HUD patterns |
| `references/performance-profiling.md` | Profiler, visual profiler, monitors, custom monitors, draw calls, mobile GPU and thermal advice, physics tick, quality tiers, device testing |
| `references/mobile-export-iap-ads.md` | Android SDK and keystores, Gradle and AAB, iOS Xcode export, one-click deploy, Google Play Billing, StoreKit, AdMob plugins and their status |
| `references/testing-and-ci.md` | GUT and gdUnit4 setup, test examples, headless runs, CI workflow with export |

## Sources

- https://docs.godotengine.org/en/stable/ (4.8 docs)
- https://godotengine.org/releases/4.8/
- https://godotengine.org/releases/4.7/
- https://godotengine.org/releases/4.6/
- https://godotengine.org/releases/4.5/
- https://raw.githubusercontent.com/godotengine/godot/4.8-stable/version.py
- https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html
- https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
- https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html
- https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/physics_interpolation_quick_start_guide.html
- https://www.phoronix.com/news/Godot-4.8-Released
