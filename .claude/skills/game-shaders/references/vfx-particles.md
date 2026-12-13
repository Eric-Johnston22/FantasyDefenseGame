# VFX: particles, flipbooks, trails, mesh effects, impact frames, glow

Spells are where mobile frame rate dies. They are transparent, overlapping, screen-filling and arrive in bursts.
Design every effect with a **pixel budget**.

Recipes: `spell_orbit_particles.gdshader` (process), `vfx_flipbook_billboard.gdshader` (draw),
`vfx_scroll_mesh.gdshader` (mesh VFX), `impact_post.gdshader` (screen), `aoe_telegraph.gdshader`.

## 1. Anatomy of a readable spell

Each layer has a job, and the most important layer is the cheapest to keep:
1. **Telegraph:** where and when (ground SDF quad). Readability critical.
2. **Core shape:** one or two bold meshes or sprites (meteor body, nova ring). The silhouette reads at a glance.
3. **Impact:** a flash frame, a shockwave ring (mesh), a few big sparks, plus camera shake.
4. **Secondary:** embers, smoke, debris. These are the first to cut on low-end devices.
5. **Aftermath:** a scorch decal or lingering ground fire (opaque or alpha-cutout quad, not particles).

Timing: anticipation (0.2–0.6 s telegraph) → impact (1–3 frames of max brightness) → fast decay (0.2–0.4 s).
Long lingering transparent layers are what accumulate overdraw.

## 2. GPUParticles3D on mobile

- **GPUParticles3D** simulates on the GPU and is supported by all three renderers (Compatibility uses a
  transform-feedback path). **Trails and SDF collision are not available on Compatibility.** CPUParticles3D is
  a fallback for tiny counts or when you need CPU-side positions.
- Particle **count** is rarely the problem. **Pixel coverage** is. 200 tiny sparks cost less than 10 sprites
  that each cover a quarter of the screen.
- Settings that matter:
  - `amount`: as low as reads. `amount_ratio` scales it at runtime for quality tiers.
  - `fixed_fps` 30 for most effects, with `interpolate` on. Halves the simulation cost.
  - `visibility_aabb`: set it (Generate AABB in the editor) so culling works.
  - `local_coords`: off for trails or smoke left behind, on for auras attached to a moving hero.
  - `one_shot` plus `explosiveness` 1.0 for bursts. **Pool** emitters rather than instancing scenes mid-fight
    (instancing can trigger pipeline compiles and allocation).
  - `draw_order`: Index (cheapest) is fine for additive. View Depth only when alpha-blended smoke really
    needs sorting.
- **Pre-warm:** every particle material and draw-pass material must be seen once during loading (see
  `mobile-performance.md`). A spell's first cast must not hitch.

### Custom process shaders (`shader_type particles`)
- `start()` runs on (re)spawn. Check `RESTART_POSITION`, `RESTART_VELOCITY`, `RESTART_COLOR`,
  `RESTART_CUSTOM` and `RESTART_ROT_SCALE` before overwriting. `process()` runs every simulation step.
- Built-ins: `TRANSFORM`, `VELOCITY`, `COLOR`, `CUSTOM`, `ACTIVE`, `LIFETIME`, `DELTA`, `NUMBER`, `INDEX`,
  `RANDOM_SEED`, `EMISSION_TRANSFORM`, `COLLIDED`, `ATTRACTOR_FORCE`, `USERDATA1..6`.
  `emit_subparticle()` spawns into a sub-emitter.
- By default the engine integrates `TRANSFORM.origin += VELOCITY * DELTA` after `process()`
  (`disable_velocity` stops that, `disable_force` skips attractors and gravity).
- Keep ParticleProcessMaterial's `CUSTOM` conventions (x spin, y age, z flipbook progress, w lifetime scale) so
  draw materials are interchangeable.
- Randomness: hash `NUMBER` and `RANDOM_SEED` with an integer hash (see `rand01` in the recipe). Use `u`
  suffixes on uint literals.
- **Learn from the engine:** convert a ParticleProcessMaterial to a ShaderMaterial (right-click in the
  inspector) to read what Godot generates, then trim it.

## 3. Flipbooks (sprite sheets)

- Use one atlas per effect family (fire, smoke, sparks, magic runes). 4×4 or 8×8 frames of 128–256 px per frame
  is plenty on phones.
- **Crop tightly** and center the content. Every fully transparent pixel of the quad is still shaded and
  blended. For roundish sprites, Godot can't auto-trim particle quads, so keep the content filling the cell.
- **Frame blending** (`blend_frames`) costs one extra fetch and hides stepping at low frame counts. Turn it off
  for small, fast sparks.
- Import: VRAM compressed (ETC2/ASTC on mobile), mipmaps on (sprites shrink with distance), `repeat_disable`.
- Premultiplied alpha lets one material do both additive glow (alpha 0) and solid-ish smoke (alpha 1) with
  correct edges. `vfx_flipbook_billboard` uses `blend_premul_alpha`.
- **Additive vs alpha.** Additive needs no sorting, glows, and stacks to white. Use it for magic, fire cores and
  sparks. Alpha-blended is for smoke, dust and dark magic (the Lich King's dark smoke can't be additive). Dark
  effects need alpha or `blend_mul`.

## 4. Trails

| Technique | Renderer | Cost | Use |
|---|---|---|---|
| GPUParticles3D trails (`trail_enabled`, RibbonTrailMesh/TubeTrailMesh, material with `particle_trails`) | Forward+, Mobile | more vertices per particle | arrow streaks, missile trails |
| **Mesh-based swipe** (`vfx_scroll_mesh.gdshader` on a modeled arc or strip) | all | one mesh, additive | **sword slashes, breath sweeps, Meteor tail, beams**: art-directable and cheap |
| Stretched billboards (scale along velocity) | all | same as sprites | sparks, rain of arrows |

For sword or cleave slashes, model 2–3 arc meshes in Blender (U along the arc), then animate `life` 0 → 1 over
0.15–0.25 s: the head sweeps, then the shape erodes away. This is the classic stylized-action-game approach.

## 5. Impact frames, screen shake, chromatic flash

- **Impact frame** (`impact_post.gdshader` on a full-screen ColorRect): flash, radial chromatic split and a
  vignette punch, for 2–6 frames. Hide the rect when the strength reaches 0. A hidden node costs nothing; a visible
  screen-reading rect forces a screen copy every frame.
- Define `IMPACT_NO_SCREEN_READ` on low-end tiers. It keeps the flash and vignette as plain blending and drops the
  chromatic split.
- **Screen shake:** on Camera3D `h_offset`/`v_offset` (or a parent offset), using noise-based trauma that decays
  quickly. Never shake with a post-process shader. Provide a settings toggle for reduced motion.
- **Hit-stop:** pause the simulation for 2–4 frames on heavy hits (boss slam, crit), with the impact frame. It is
  free and reads strongly.
- Use it sparingly: impact frames on *every* hit desensitize the player. Reserve them for boss attacks,
  ultimates, gate x-multipliers and the final boss kill.

## 6. Glow / bloom settings for Mobile

Environment glow is the only post effect most of our scenes need.
- **Mobile's color buffer only reaches about 2.0 dynamic range** (RGB10A2) unless HDR 2D is enabled (RGBA16F,
  more bandwidth). Per the Environment docs: on Mobile set `glow_hdr_threshold` around **0.9** and
  `glow_intensity` around **1.5**, and raise `glow_strength` to compensate.
- Use 2–3 mid glow levels (e.g. levels 3–5). Fewer levels mean fewer blur passes. `glow_normalized` keeps the
  energy predictable.
- `glow_bloom` = 0, so only bright things glow. Everything else stays crisp (readability).
- Project setting `rendering/environment/glow/upscale_mode.mobile` defaults to Linear (faster). Keep it.
- `glow_blend_mode` defaults to Screen in current docs. Since 4.6 glow is applied before tonemapping (per the
  Godot 4.7 HDR article). Compatibility always uses Screen and ignores levels, strength and normalization.
- **Emission discipline:** spell cores, runes and pickups use emission 1.5–3. Environment and units stay below
  the threshold. If the whole screen blooms during a fight, lower the VFX emission, not the threshold.
- Low-end tier: turn glow off, and boost the VFX ALBEDO slightly so effects stay bright.

## 7. Overdraw budget checklist for a spell

- [ ] Sprite count × average screen coverage < ~1.0 screen at peak (e.g. 10 sprites at 10% each).
- [ ] No more than 2–3 transparent layers on top of each other in the center of the effect.
- [ ] Largest elements are meshes with tight geometry (rings, arcs), not big square sprites.
- [ ] Smoke and dust (alpha-blended, sorted) limited to a few large, slow, low-alpha puffs.
- [ ] No screen or depth reads, except the impact frame for a few frames.
- [ ] Visible in Overdraw debug view at the worst moment: no white-hot full-screen areas.
- [ ] Has a low-tier variant (`amount_ratio`, no secondary layer, glow off).

## Sources

- Godot docs, Particle shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/particle_shader.html
- Godot docs, Particle systems (3D): https://docs.godotengine.org/en/stable/tutorials/3d/particles/index.html
- Godot docs, GPUParticles3D class: https://docs.godotengine.org/en/stable/classes/class_gpuparticles3d.html
- Godot docs, Environment class (glow parameters, Mobile dynamic range notes): https://docs.godotengine.org/en/stable/classes/class_environment.html
- Godot docs, Environment and post-processing: https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html
- Godot blog, HDR output arrives in Godot 4.7 (glow changes): https://godotengine.org/article/hdr-output-arrives-in-godot-4-7/
- Godot docs, Overview of renderers (trails, collision support): https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Godot ProjectSettings.xml (glow upscale_mode.mobile): https://github.com/godotengine/godot/blob/master/doc/classes/ProjectSettings.xml
- Godot docs, Screen-reading shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html
- Arm GPU Best Practices (blending, overdraw): https://developer.arm.com/documentation/101897/latest/
