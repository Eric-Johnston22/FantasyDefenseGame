---
name: game-shaders
description: Shader and VFX knowledge for the Fantasy Warband Runner (Godot 4, Mobile renderer, low-poly stylized 3D, hundreds of MultiMesh units, lots of spell effects). Covers GPU and shader-math fundamentals, the Godot shading language (spatial, canvas_item, particles, sky and fog shaders, render modes, built-ins, instance and global uniforms, includes, preprocessor), toon/cel lighting with rim and outlines, crowd shaders (team tint through MultiMesh custom data, VAT playback, procedural bob, per-instance hit flash and dissolve), gameplay effects (rune-gate portal, AoE telegraphs, fresnel shields, dissolve, water and lava, lane fog), GPU particles, flipbooks, trails, impact post-effects, glow, and mobile GPU cost (overdraw, blending, discard, tile-based GPUs, pipeline-compilation stutter). Use whenever you write, review or debug a .gdshader or .gdshaderinc file, VisualShader, particle material, post effect or glow setup, or plan how a visual effect should look and what it costs on phones.
---

# Game Shaders & VFX (Godot 4, mobile-first)

The project is a portrait 3D crowd-runner for phones: hundreds of instanced low-poly units, rune gates,
monster hordes and spell-heavy combat. It targets mid-range Android and iOS at a 60 fps goal and a 30 fps floor
(see `docs/game-brief.md`). This skill is how we write shaders for it.

Related skills: `godot-engine` (renderer choice, MultiMesh setup, profiling and export), `game-programming`
(data-oriented crowd simulation feeding the MultiMesh buffers), `blender-3d` (meshes, baked normals, VAT bakes),
`game-design` (readability and feedback goals).

## Version notes (check before relying on them)

- The project pins **Godot 4.8 stable**. The recipe shaders in `shaders/` compile with no errors on **Godot 4.8** (and 4.6) with
  the Mobile, Forward+ and Compatibility renderers on a desktop GPU. Nothing has been profiled on a phone yet.
  Re-test on real devices.
- **Ship on the Mobile renderer.** Use Compatibility only for very old or low-end GL devices, or for web. A few
  features differ between the two. The relevant cases are marked in each recipe and in `references/godot-shading-language.md`.
- Pipeline precompilation and ubershaders shipped in 4.4. The shader baker export option shipped in 4.5.
  Built-in `CURRENT_RENDERER` defines shipped in 4.4. See `references/mobile-performance.md`.

## Core principles

1. **Readability beats beauty.** Every effect answers one gameplay question: what is it, whose is it, where does it
   hit, and when. Design the silhouette, value contrast and motion first, and add color and detail last.
2. **Pixels are the budget.** On a phone GPU the cost is mostly *how many pixels you shade, and how many times*.
   Overdraw from transparent spell VFX and big screen-covering quads will kill frame rate long before
   vertex counts do.
3. **Opaque first.** Opaque, depth-tested, no `discard`, no screen or depth reads. That is the fast path on
   tile-based GPUs. Every exception (blending, alpha scissor, `discard`, `hint_screen_texture`, `hint_depth_texture`)
   must earn its place.
4. **One material, many instances.** Vary per object with `instance uniform` and per unit with MultiMesh
   `INSTANCE_COLOR`/`INSTANCE_CUSTOM`. Don't duplicate materials: each unique shader and render-state combination
   is another pipeline to compile, and another possible hitch.
5. **Do work at the cheapest frequency.** Per frame on the CPU (uniforms), then per vertex, then per pixel.
   Low-poly meshes hide per-vertex lighting well. The crowd shader lights per vertex.
6. **Stylize to save.** Banded toon light, flat ambient, blob shadows, opaque water and flipbooks are cheaper than
   the physically based versions *and* match the art direction.
7. **Test on the worst target phone early.** Desktop GPUs hide overdraw, precision and compilation problems.

## Mobile cost rules of thumb

| Thing | Rule of thumb |
|---|---|
| Overdraw | Aim for at most 2–3 average layers per pixel across the screen during the busiest spell moment. Check with the editor's Overdraw debug draw. |
| Transparent quads | Size the quad to the visible shape. Fully transparent pixels still cost full price. Crop flipbook sheets tightly. |
| Blend mode | Additive (`blend_add`) needs no sorting and suits glow. `blend_mix` needs sorting and reads as "solid". Premultiplied (`blend_premul_alpha`) does both in one material. |
| `discard` / alpha scissor | Disables early depth rejection for that material (Godot docs: it prevents the depth prepass from being effective). Use it only in small batches, such as the dying-units MultiMesh. Never in the main crowd. |
| Screen or depth texture | On Mobile it breaks the render subpass and forces a full-screen copy. Allow at most one such effect, ideally none, and only while it is active. |
| Texture fetches | 1–3 per pixel for most materials. A tiling noise texture beats procedural noise (one fetch against dozens of ALU ops). |
| Branching | Branches on a uniform or a define are fine. Branches that vary per pixel cost both sides. Prefer `#ifdef` variants to bool uniforms for big features. |
| Precision | Godot uses highp by default. Keep world positions, UV scrolling and time in highp. Wrap time (`FW_TIME_WRAP`) and keep scroll offsets small. |
| Lights | Mobile allows 8 omni and 8 spot lights *per mesh*. Plan for 1 directional light plus a few unshadowed omni lights for spells. Fake the rest with emission. |
| Shadows | Give the hero, bosses and big props a real shadow from the directional light. Units get blob shadows (`blob_shadow.gdshader`). |
| Glow | One Environment glow, a few levels, high HDR threshold. Only deliberately bright emission (>1) should bloom. Default Mobile color buffers have limited HDR range. |
| Post-processing | Avoid stacking full-screen passes. Shake the camera, not the image. Turn the impact flash on for only a few frames. |
| Pipeline hitches | Show every material, particle system and effect once during loading, or keep hidden instances in the level. |

Details and sources are in `references/mobile-performance.md`.

## Art direction for readability (shader-side rules)

- **Value hierarchy.** Threats and choices are brightest and have the most contrast. The lane and environment are
  mid-value and desaturated. Allied crowd is mid-high value with team color.
- **Team color is a mask, not a full tint.** Only cloth and banners carry the team hue (albedo alpha mask). Faces and
  metal stay neutral, so unit types stay recognizable.
- **Never encode good or bad with hue alone.** Cursed gates get jagged edges, flicker and cracks. Enemy telegraphs
  get pulsing urgency. Ally effects are smooth and steady (this helps color-blind players).
- **Shadows are tinted** (cool purple), not black. Outlines are a dark hue, not pure black.
- **Motion draws the eye.** Save fast motion for things the player must react to, like telegraph pulses, gate edges
  and hit flashes. Keep the environment calm.
- **Numbers sit on calm backgrounds.** Gate centers stay dark and quiet, energy stays at the edges, and labels use
  MSDF fonts with an outline (`references/gameplay-effects.md`).
- **Hit feedback is short.** A flash lasts 0.08–0.15 s, with a scale pop of about 10%. Impact frames last 2–6 frames.
  Longer effects muddy the screen.
- **Telegraphs:** a bright crisp outline that is always visible, a faint fill that doesn't hide units, an inner
  fill that shows time to impact, and a pulse in the last 20%.
- **Glow budget:** let only spells, runes and pickups bloom. If everything glows, nothing reads.

## Recipe index (`shaders/`)

All recipes are original code, commented, and compile on Godot 4.8 (and 4.6) with the Mobile, Forward+ and Compatibility
renderers.

| File | Type | Use for | Cost notes |
|---|---|---|---|
| `fw_common.gdshaderinc` | include | Helpers: time wrap and event stamps, remap, rotation, hash and value noise, SDFs (circle, rounded box, sector), AA fill and stroke, hex grid, fresnel | — |
| `toon_rim.gdshader` | spatial, `light()` | Hero, bosses, props. Ramp or smoothstep bands, tinted shadows, toon specular, lit rim, per-instance hit flash | Per-pixel and per-light. Not for crowds |
| `outline_inverted_hull.gdshader` | spatial (next_pass) | Constant pixel-width outline for hero, bosses and gates | 2x vertices plus 1 draw per mesh. Hard-edge meshes need smoothed normals in COLOR |
| `crowd_unit.gdshaderinc` + `crowd_unit.gdshader` | spatial, MultiMesh | **Team-tint instanced unit**: per-vertex toon light, bob, sway and lean run cycle, hit flash with scale pop, per-type rune glow, distance fade of motion | Unshaded, 1 fetch, no discard |
| `crowd_unit_dying.gdshader` | spatial, MultiMesh | Same look plus a per-instance dissolve and sink. Use it for the small dying-units batch | Has `discard`, so keep the batch small |
| `vat_crowd.gdshader` | spatial, MultiMesh | **VAT playback**: baked skeletal clips per instance (loop or one-shot), frame blending, VAT normals | 2–4 vertex fetches per vertex, cheap per pixel |
| `blob_shadow.gdshader` | spatial | Soft contact shadows for crowds (MultiMesh of small quads) | Tiny blended quads |
| `dissolve.gdshader` | spatial, `light()` | **Dissolve** for single meshes: noise plus directional burn, glowing edge, per-instance `dissolve` | Alpha scissor. Swap it in only while dissolving |
| `hit_flash_overlay.gdshader` | spatial overlay | **Hit flash** on any mesh, including StandardMaterial3D imports, via `material_overlay` | Extra draw, so attach it only while flashing |
| `aoe_telegraph.gdshader` | spatial | **AoE telegraph**: circle, ring, cone or line SDFs, progress fill, urgency pulse, AA via `fwidth` | One blended quad |
| `rune_gate_portal.gdshader` | spatial | **Rune gate portal**: polar swirl, scrolling rune band, calm center, corruption mode for cursed gates, activation flash | One large blended quad. Keep it to one layer |
| `fresnel_shield.gdshader` | spatial | **Fresnel shield**: rim, hex cells, hit ripple, optional depth intersection (off by default) | Additive. Depth read is expensive on Mobile |
| `lane_ground.gdshader` | spatial, `light()` | Scrolling or world-space lane, edge darkening, runic path, "reveal" fog ahead | Opaque, 2 fetches |
| `realm_liquid.gdshader` | spatial | Opaque stylized water, lava or swamp: banded colors, flow, vertex-color shore foam, lava emission | Opaque, 2 fetches |
| `spell_orbit_particles.gdshader` | particles | Custom process shader: ring spawn, spiral orbit, rise, color over life, flipbook progress | GPU-side |
| `vfx_flipbook_billboard.gdshader` | spatial | Particle sprite draw: billboard, spin, flipbook with frame blending, premultiplied add/blend | Blended. Watch overdraw |
| `vfx_scroll_mesh.gdshader` | spatial | Slash arcs, beams, shockwaves, breath cones: scroll, sweep and erode | Additive |
| `impact_post.gdshader` | canvas_item | Impact frame: flash, chromatic split, vignette. Has a no-screen-read variant | Full screen. Show it only during impacts |

Usage contracts (MultiMesh data layouts, the `sim_time` uniform, event-stamp encoding and per-instance parameters)
are in each file's header comment and explained in the reference docs.

### The crowd data contract (summary)

- `multimesh.use_colors = true`: `COLOR.rgb` is the team tint, masked by the albedo alpha. `COLOR.a` is
  `1 - burn amount` in the crowd shader (1 = not burning), so instances that never write alpha stay unburnt.
- `multimesh.use_custom_data = true`: `INSTANCE_CUSTOM` holds
  `x` = bob phase, `y` = hit stamp, `z` = death stamp, `w` = movement amount (crowd shader), or
  `x` = first frame, `y` = frame count, `z` = phase or start stamp, `w` = ±fps (VAT shader).
- **Event stamps:** `0` means "no event". Otherwise `stamp = fmod(t, 64.0) + 1.0`. Each frame the script sets
  `material.set_shader_parameter("sim_time", fmod(t, 64.0))`. Writing a stamp once per event (instead of a
  decaying value every frame) means the MultiMesh buffer is only touched when something happens. The 64 s wrap
  keeps the 16-bit custom data of the Compatibility renderer precise enough.
- Bulk updates: build one `PackedFloat32Array` (12 transform floats, then 4 color, then 4 custom per instance)
  and call `RenderingServer.multimesh_set_buffer()` once per frame. Don't make thousands of `set_instance_*` calls.
  See `references/crowd-and-instancing-shaders.md`.

## Workflow for a new effect

1. **Write the gameplay question it answers** and its on-screen size. Check the readability rules above.
2. **Pick the cheapest technique that reads.** In order of preference: a uniform tweak on an existing shader, an
   opaque mesh with scrolling UVs, an additive mesh effect, a handful of large particles, many small particles.
   A screen-space effect comes last.
3. **Start from a recipe.** Copy it into `res://shaders/` (keep `fw_common.gdshaderinc` next to it) and expose
   tuning as uniforms with `hint_range` and `group_uniforms`.
4. **Vary per instance** (`instance uniform`, MultiMesh data). Don't duplicate materials.
5. **Check overdraw** with Viewport debug draw Overdraw, and check pipeline counts in the debugger's monitors while
   the effect first appears.
6. **Pre-warm.** Add the effect to the level's warm-up list or hidden instance pool.
7. **Profile on the low-end target phone** at the worst moment: a boss plus the max crowd plus an ultimate spell.

## Common pitfalls

- A custom `light()` silently doesn't run. The cause is the `vertex_lighting` render mode or the Force Vertex
  Shading project setting. The spatial-shader docs say vertex shading is "enabled by default on mobile", but the
  current ProjectSettings reference lists `force_vertex_shading` as `false` with no `.mobile` override. Check the
  setting in your project if toon lighting looks wrong on a device.
- Colors look washed out on Forward+ or Mobile: a color uniform is missing `source_color`.
- The crowd "flashes" at spawn: the hit stamp is not 0 for "no event". Use the stamp encoding above.
- Units pop or vanish at the screen edges: vertex animation (bob, VAT, waves) moves vertices outside the AABB.
  Set `MultiMesh.custom_aabb` or `extra_cull_margin`.
- Seams in polar effects: `atan` jumps at ±π, so mipmapped textures sample the smallest mip on the seam. Use
  `filter_linear` without mipmaps for that texture, or `textureGrad`.
- Shimmering, jittery UV scroll after minutes of play: `TIME` grows and loses float precision. Lower
  *Rendering > Limits > Time > Time Rollover Secs*, or wrap your own time.
- A `global uniform` doesn't compile: it must already exist in *Project Settings > Shader Globals*
  when the shader is saved.
- Instance uniforms on a MultiMesh apply to **every** instance in that MultiMesh. They are per node, not per unit.

## References

- `references/fundamentals-and-math.md`: GPU pipeline, vertex vs fragment, precision, spaces, UVs, the math
  toolbox (lerp, step, smoothstep, fract, dot, remap, noise, SDFs, polar coordinates).
- `references/godot-shading-language.md`: shader types, render modes, built-ins, uniforms (instance and global),
  varyings, includes and preprocessor, VisualShader vs code, renderer support matrix.
- `references/stylized-lighting.md`: toon `light()`, ramps, rim, specular, outlines (hull vs post), ambient, blob
  shadows.
- `references/crowd-and-instancing-shaders.md`: MultiMesh data, team tint, procedural animation, VAT baking and
  playback, hit flash, dissolve, LOD.
- `references/gameplay-effects.md`: rune gates, readable numbers, damage flash, dissolve, shields, glow, AoE
  telegraphs, lane, water and lava, fog.
- `references/vfx-particles.md`: GPUParticles3D, process shaders, flipbooks, trails, mesh VFX, impact frames,
  screen shake, glow settings.
- `references/mobile-performance.md`: tile-based GPUs, overdraw, blending, discard, fetches, branching,
  precision, pipeline compilation, ubershaders, shader baker, device testing.

## Sources

- Godot docs, Spatial shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
- Godot docs, Shading language: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shading_language.html
- Godot docs, Overview of renderers: https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Godot docs, Reducing stutter from shader (pipeline) compilations: https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html
- Godot ProjectSettings class reference (source XML): https://github.com/godotengine/godot/blob/master/doc/classes/ProjectSettings.xml
- Godot docs, MultiMesh: https://docs.godotengine.org/en/stable/classes/class_multimesh.html
- Arm GPU Best Practices developer guide: https://developer.arm.com/documentation/101897/latest/
- godotshaders.com license options (CC0, MIT, GPL v3, Shadertoy ports): https://godotshaders.com/license/
