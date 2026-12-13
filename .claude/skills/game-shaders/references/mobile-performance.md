# Mobile GPU performance for shaders and VFX

Target: mid-range Android (Mali-G57/G68/G610-class, Adreno 6xx) and iPhones from roughly the last 5 years,
60 fps goal and 30 fps floor, in portrait at native or slightly reduced resolution.

## 1. How mobile GPUs differ (tile-based rendering)

- Mobile GPUs are **tile-based** (TBR/TBDR): the screen is split into small tiles, all geometry for a tile is
  binned, and each tile is then shaded entirely in fast on-chip memory. Color and depth only go to main memory at
  the end.
- Consequences:
  - **Bandwidth is the scarce resource** (and it burns battery and heat). Anything that forces tile data out to
  memory and back is expensive: reading `hint_screen_texture` or `hint_depth_texture`, render-target switches,
  full-screen post passes, and high-precision buffers (RGBA16F vs RGB10A2).
  - **Hidden-surface removal** (Mali FPK, Apple HSR, Adreno LRZ) can skip occluded opaque fragments, *if* the
  shader doesn't use `discard`, alpha-to-coverage, or depth writes from the shader. Opaque geometry is
  almost free when occluded. Transparent geometry never is.
  - The Godot **Mobile renderer** is built around this. It uses subpasses so opaque, sky, transparent and tonemap
  can stay on-chip. Reading the screen or depth texture breaks this and forces a full write-out, which the Godot
  docs call a notable performance penalty. Glow and depth of field also can't use subpasses efficiently.
- **Thermal throttling:** a phone that runs at 60 fps for 2 minutes may drop to 40 after 5. Profile after 10
  minutes of continuous play, not on a cold device.

## 2. Overdraw and blending (critical for spells and crowds)

- **Overdraw** = how many times each pixel is shaded. Opaque overdraw is mostly removed by HSR or the depth
  prepass. **Transparent overdraw is paid in full**, layer after layer, including blending (read-modify-write).
- Rules:
  1. Draw spell layers as **meshes shaped to the effect** (rings, arcs, cones), not big square sprites.
  2. Crop flipbook cells. Reduce sprite size and count first, before simplifying the shader.
  3. Prefer **additive** (no sorting, no darkening) for magic. Use alpha blend only for smoke and dark magic.
  4. Avoid **full-screen transparent quads** (rain sheets, fog cards, color overlays) during gameplay. Use
  Environment adjustments or a short-lived impact frame instead.
  5. The crowd itself is **opaque** (no alpha), so hundreds of overlapping units mostly cost vertex work.
  6. Use `cull_back` on transparent volumes (shields): half the overdraw of double-sided.
- **Measure:** in the editor viewport, *Perspective menu > Display Overdraw*; at runtime,
  `get_viewport().debug_draw = Viewport.DEBUG_DRAW_OVERDRAW`. Bright areas are where the budget goes.

## 3. `discard`, alpha scissor and alpha-to-coverage

- Any of these in a shader means the GPU can't know whether a fragment survives until it runs the shader. That
  disables early depth or HSR for that material, and per the Godot docs it prevents the depth prepass from being
  effective on those surfaces.
- So **keep `discard` out of high-coverage, high-count materials** (the crowd, the lane, big props). Use it in
  small batches (dying units) or briefly (a dissolve swapped in for the effect).
- Foliage and cutouts in realms: prefer opaque modeled leaves (low-poly style!). If you need cutouts, keep them
  off the main lane, or use `depth_prepass_alpha` and measure.

## 4. Texture reads

- Typical budget: **1–3 fetches per pixel** for common materials, and up to ~4–6 for a few hero materials.
- Use **VRAM compression** (ASTC on modern iOS and Android, ETC2 fallback; enable *Import ETC2/ASTC* in project
  settings for Android). Compressed textures cut bandwidth massively. Use mipmaps for anything minified (avoids
  cache thrash and shimmer).
- Exceptions that must stay uncompressed: VAT position textures, lookup tables, data textures (filter nearest,
  no mipmaps).
- **Dependent reads** (UV computed from another texture's result, as in distortion) are slower on some GPUs. Use
  them sparingly.
- Pack masks into the channels of one texture (R = noise A, G = noise B, B = mask) instead of using three
  textures.
- Vertex texture fetch (VAT) is fine on GLES3- and Vulkan-class hardware, but each fetch per vertex adds up. 600
  units × 500 vertices × 4 fetches is 1.2M fetches per frame. Acceptable on mid-range hardware, but measure.

## 5. ALU, branching, precision

- **Uniform-based branches** (`if (use_ramp)`) are coherent: every pixel takes the same path, so the cost is low.
  Both sides are still compiled (register pressure), so prefer `#ifdef` variants for large optional features.
- **Divergent branches** (per-pixel conditions) may execute both sides. Replace them with `mix`/`step` math when
  both sides are cheap, and keep the branch when one side is expensive and rarely taken.
- `pow`, `sin`, `exp`, `atan` and `acos` are fine in moderation. Move them to `vertex()` when the result
  interpolates well.
- Precision: the default highp is safe. Moving hot fragment code to `mediump` can help on Mali and Adreno, but
  the Godot docs caution about conversion overhead and inconsistent driver behavior. Measure first. Never use
  mediump for world positions, large UVs or time.
- Procedural noise in fragment shaders on large surfaces is expensive. Bake noise to textures.

## 6. Vertex side

- Crowd budget: rough planning numbers for mid-range phones, which must be measured on the target device:
  - ~300–800 vertices per unit mesh (low-poly style helps),
  - ~600 visible units, so ~250–500k vertices per frame for the crowd,
  - a short vertex shader (per-vertex lighting plus bob, or VAT fetches).
- Reduce with near and far MultiMeshes using different LOD meshes. Cut vertex lighting and rim on the far band.
- Post-transform cache: indexed meshes with shared vertices are cheaper. Hard-edged flat shading duplicates
  vertices, which is acceptable in low-poly, but don't add unnecessary splits.
- Draw calls: one per MultiMesh per material. Keep the total under a few hundred. MultiMesh and shared materials
  keep the crowd to a handful.

## 7. Shader compilation stutter (Godot 4.4+)

The problem: the first time a pipeline (shader + vertex format + render state + feature flags) is used, the
driver compiles it, which causes a visible hitch. On mobile this can take tens to hundreds of milliseconds.

**What Godot does now (Forward+ and Mobile only):**
- **Ubershaders (4.4):** shaders use specialization constants. Godot builds one general "ubershader" pipeline
  ahead of time, renders with it immediately, and compiles the optimized specialized variants in the background.
- **Pipeline precompilation (4.4):** pipelines are compiled when meshes load or nodes enter the tree (in
  background threads during loading screens), not on first draw.
- **Pipeline cache** (`rendering/rendering_device/pipeline_cache/enable`, default on) persists compiled
  pipelines to disk between runs.
- **Shader baker (4.5):** an export-preset option (*Shader Baker > Enabled*) that bakes shaders into the PCK
  (SPIR-V for Android Vulkan; MIL for Metal; DXIL for D3D12). It **reduces first-launch shader compile time.
  It does not fix pipeline stutter and does not bake final pipelines.** Not available for Compatibility, web or
  headless exports. Costs longer exports and a PCK a few MB larger.

**What still stutters** (from the docs):
- 2D canvas items, which have no precompilation. The first draw of a new 2D shader (our `impact_post`) hitches,
  so show it once during loading.
- Meshes or scenes loaded during gameplay on the main thread. Load in the background.
- **Material overrides** aren't precompiled when the mesh loads. They compile when the node enters the tree.
  That includes our `material_overlay` hit flash and the dissolve swap.
- Features first used mid-game (a light type, shadows, a ReflectionProbe, a new MSAA level). Enable them during
  loading.
- Effects instanced dynamically. The docs' fix: **keep a hidden instance of each effect in the level** (e.g. as
  a child of the player, scripts disabled).

**Our policy:**
1. Every spell, gate, enemy, telegraph and overlay material lives in a **warm-up scene** instanced during the
   level loading screen, positioned in front of the camera but hidden behind the loading UI, for 1–2 frames.
   Then free it, or keep it pooled.
2. Use pooled VFX (pre-instanced, toggled visible) instead of instancing mid-fight.
3. Prefer `instance uniform` changes over material swaps. A swap to a *different shader* risks a compile.
4. Watch the debugger's **pipeline compilation monitors** (Canvas, Mesh, Surface, Draw, Specialization).
   They only go up. Any jump outside loading is a hitch source. "Draw" compilations should never happen with
   ubershaders, and the docs say to report them as bugs.
5. Simulate a first-time player: disable the pipeline cache **and** clear the driver cache, or test on a fresh
   device install.
6. **Compatibility renderer:** none of the above exists. Render every material once during loading.

## 8. Resolution and quality tiers

- **Render scale:** `rendering/scaling_3d/scale` around 0.75–0.85 on mid-range phones (bilinear; FSR 1 is
  Forward+ only, and MetalFX is available on iOS through the `.ios` override). Keep UI at native resolution.
  This is often the single biggest fragment-cost saver.
- MSAA 2x on Mobile is relatively cheap on tile-based GPUs (resolved on-chip) and helps low-poly edges. Test it
  against the FXAA cost.
- Expose tiers: High (glow, all VFX layers, blob shadows, 1.0 scale), Medium (glow, fewer secondary particles,
  0.85 scale), Low (no glow, `IMPACT_NO_SCREEN_READ`, secondary particles off, 0.7 scale, far-LOD crowd).
- Godot project overrides with `.mobile` suffixes already default some settings lower on mobile. For example
  `force_lambert_over_burley.mobile = true` and `glow/upscale_mode.mobile = Linear`.

## 9. Testing on low-end devices

- Keep one **bottom-tier test phone** (older Mali-G52/G57 Android with 3–4 GB RAM) and one mid-tier phone. Run
  every milestone build on both.
- The **worst-case scene** to profile: boss fight, max crowd (600+), hero ultimate, two telegraphs, impact frame,
  gate burst.
- Tools: the Godot profiler and Monitors (frame time, draw calls, primitives, pipeline compilations);
  Android GPU Inspector or Arm Performance Studio (Streamline) for Mali; Snapdragon Profiler for Adreno; Xcode
  GPU frame capture for iOS. Check fragment vs vertex boundness: if halving the resolution scale doubles fps,
  you're fragment-bound (overdraw or shader cost).
- Watch frame-time stability (1% lows), not just averages. Hitches from compiles and GC show up there.
- Check thermals after 10 minutes, and battery drain over a 30-minute session.

## Sources

- Godot docs, Reducing stutter from shader (pipeline) compilations: https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html
- Godot docs, Internal rendering architecture (Mobile renderer, subpasses, tile-based GPUs): https://docs.godotengine.org/en/stable/engine_details/architecture/internal_rendering_architecture.html
- Godot docs, Overview of renderers: https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Godot docs, Shading language (discard cost, precision, uniform limits): https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shading_language.html
- Godot docs, GPU optimization: https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html
- Godot ProjectSettings.xml (pipeline cache, .mobile overrides, scaling, time rollover): https://github.com/godotengine/godot/blob/master/doc/classes/ProjectSettings.xml
- Arm GPU Best Practices developer guide: https://developer.arm.com/documentation/101897/latest/
- Arm community, Hidden surface removal methods in Mali GPUs: https://developer.arm.com/community/arm-community-blogs/b/mobile-graphics-and-gaming-blog/posts/hidden-surface-graphics-removal-methods-in-mali-gpus
- Arm community, Console-quality game rendering on mobile (transparency ordering): https://developer.arm.com/community/arm-community-blogs/b/mobile-graphics-and-gaming-blog/posts/console-quality-game-rendering-on-mobile
- Android GPU Inspector: https://developer.android.com/agi
