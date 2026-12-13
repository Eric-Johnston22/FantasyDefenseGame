# Gameplay shaders: gates, numbers, feedback, shields, telegraphs, ground, liquids, fog

Every effect here exists to make a decision or a threat readable on a phone in under half a second.

Recipes: `rune_gate_portal`, `aoe_telegraph`, `fresnel_shield`, `dissolve`, `hit_flash_overlay`, `toon_rim`
(built-in flash), `lane_ground`, `realm_liquid`, `impact_post`.

## 1. Rune gates (`rune_gate_portal.gdshader`)

The gate is the core choice of the game, so it gets the best treatment and the strictest readability rules.

**Structure.** An opaque frame mesh (stone arch, wooden posts), a membrane quad with the portal shader, and a
Label3D for the number or text in front of it. Optionally a small icon sprite (unit type) next to the number.

**Shader anatomy.**
- `p = (UV * 2 - 1) * aspect` gives centered coordinates. A rounded-box SDF defines the opening shape.
- **Polar swirl:** `atan`/`length` give angle and radius. The noise texture is sampled at
  `(angle/TAU + r·twist - t·speed, r - t)`, plus a second planar noise for breakup.
- **Rim band:** `1 - saturate(-d / band)` near the edge carries most of the brightness. A rune-glyph strip
  scrolls along the angle inside the band.
- **Calm center:** energy is multiplied by `smoothstep(0, 0.8, r)` so the middle stays dark and quiet. The number
  sits there.
- **Per-gate state via instance uniforms:** `gate_tint`, `corruption` (cursed: jagged SDF, flicker, dark cracks)
  and `activation` (white flash when the warband passes). One material serves every gate.
- **The polar seam:** `atan` jumps at ±π, so a mipmapped texture shows a 1-pixel line. Fix it with `filter_linear`
  (no mipmaps) on that sampler, or `textureGrad` with derivatives taken from a continuous coordinate.

**Gate readability rules.**
- Positive gates (`+N`, `xN`, promotion, rune) use cool blue/cyan or holy gold, smooth edges and steady motion.
- Negative and cursed gates (`-N`) use red/purple, jagged edges, flicker and cracks. A cursed gate that "flips
  positive" when shot animates `corruption` 1 → 0 and changes the tint, a satisfying, readable payoff.
- Multiplier gates (`x2`) can pulse slightly faster than additive ones. Promotion gates show the target unit
  icon. Rune gates show the element color (fire orange, frost cyan, holy gold) in the rim.
- Two gates side by side must differ in both hue and pattern. Test them in grayscale and with a color-blind
  simulator.

**Overdraw.** Two gates covering about 40% of a portrait screen add one blended layer over a large area.
Acceptable, but never stack additional transparent layers (glow cards, particles) over the whole membrane. Put
particles at the edges.

## 2. Holographic / floating numbers that stay readable

Gate labels (`+12 Militia`, `x2`), damage numbers and the crowd count.

- Use **Label3D** with an **MSDF font**: import the font with *Multichannel Signed Distance Field* enabled, so it
  stays crisp at any distance or scale and outlines are nearly free (generated from the distance field).
- Settings: `billboard = BILLBOARD_ENABLED` (or fixed-Y for gates), `outline_size` 8–16 in a dark color,
  `modulate` in white or the gate tint, `no_depth_test = true` with a higher `render_priority` so units never
  cover the number, `shaded = false`, and `fixed_size` only for UI-like markers.
- **Contrast plate:** if the gate interior gets busy, put a dark, softly rounded SDF plate behind the text (an
  unshaded quad using `fw_sd_round_box`, alpha about 0.5).
- "Holographic" flavor: a subtle scanline (`step(0.5, fract(FRAGCOORD.y * 0.5))` blended at 10–15%) and a slow
  vertical shimmer on a plate or frame. **Never on the glyphs themselves.** Numbers must stay solid and high
  contrast.
- Damage numbers over a 600-unit fight become noise. Aggregate them (one number per hit group), or only show
  hero and boss damage. Pool Label3D nodes, or use a MultiMesh of digit quads from a digit atlas for hundreds.
- Size: at least 6–7 mm tall on a phone for gate text, which is roughly 5% of portrait screen height.

## 3. Damage / hit flash

Three implementations, by situation:

| Situation | Technique |
|---|---|
| Our own shaders (hero, boss, enemies on `toon_rim`) | `instance uniform float hit_flash` tweened 1 → 0 |
| Crowd units | hit stamp in `INSTANCE_CUSTOM.y` (write once). The shader decays it over `flash_duration` |
| Imported StandardMaterial3D meshes | `hit_flash_overlay.gdshader` as `material_overlay` *only while flashing* |

Tuning: 0.08–0.15 s, white or slightly warm, a 10–15% scale pop, and optionally 1–2 frames of hit-stop on heavy
hits. Bosses: flash only the part that was hit (a hydra head) when parts are separate meshes. Health-phase
transitions get a longer red-tinted flash.

## 4. Dissolve (`dissolve.gdshader`, `crowd_unit_dying`)

- **Threshold a noise field.** Pixels whose noise is below the cut are discarded (alpha scissor). A narrow band
  above the cut gets emissive edge color.
- **Directional dissolve:** blend the noise with normalized local height (burn from the feet up, or from the top
  down for "ascending" holy deaths).
- Uses: enemy deaths, spawns (run the dissolve backward), a teleporting hero, gates shattering after the warband
  passes, skeleton reassembly (backward), and the Lich King raising your dead (green-edged reverse dissolve).
- **Cost:** alpha scissor or `discard` disables early-Z. Swap the dissolve material in only for the effect's
  duration, and keep crowd dissolves in the small dying MultiMesh.
- The edge color must be above 1.0 (emission) to catch glow: fire deaths orange, holy deaths gold, undead deaths
  sickly green.

## 5. Fresnel shields and auras (`fresnel_shield.gdshader`)

- **Additive** (`blend_add`, `depth_draw_never`): brightens instead of hiding, needs no sorting, and overlapping
  shields don't produce ugly sort pops.
- **Fresnel rim** is the main read. Hex cells (`fw_hex_edge_dist` on UV) give the "magic barrier" texture, and the
  faint base fill tells the player "you're inside".
- **Hit ripple:** set `hit_pos` (local unit vector) and tween `hit_t` 0 → 1. The ring expands across the sphere
  by angular distance (`acos(dot(dir, hit))`). For several simultaneous hits, keep 2–3 slots, or accept the
  latest hit only (fine at crowd scale).
- `cull_back` draws only the front faces. Half the overdraw of `cull_disabled`, and it still reads as a bubble.
- **Intersection glow** (where the dome meets the ground) needs `hint_depth_texture`. It's in the recipe behind
  `#define SHIELD_DEPTH_INTERSECTION`, **off by default**, because depth reads on the Mobile renderer break the
  render subpass. Cheaper fake: a separate ground ring decal (`aoe_telegraph` Ring shape) under the shield.
- Uses: Paladin Shield Wall (a curved wall mesh instead of a sphere), boss phase invulnerability, troll regen aura
  (green, pulsing, slower), and the shield-wall enemy (front-facing arc, a blue "blocks projectiles" read).

## 6. Energy / magic glow

- Glow is an Environment post effect. Emission above the HDR threshold blooms. See `vfx-particles.md` §6 for
  Mobile glow settings.
- Shader side: write `EMISSION = color * strength` with strength around 1.5–4. For unshaded additive VFX,
  ALBEDO values above 1 also bloom.
- Pulse the emission (`0.7 + 0.3 * sin(TIME * k + phase)`) on things the player should notice: rune-enchanted
  units, pickups, charging spells.
- Fake glow without post-processing: an additive camera-facing quad with a radial falloff behind the object.
  It's cheaper than Environment glow on very low-end devices, but it adds overdraw, so keep these small.

## 7. AoE telegraphs (`aoe_telegraph.gdshader`)

- Use a **flat quad slightly above the lane** rather than a Decal node. The lane is flat, a quad has no
  projection math, and it avoids Mobile's 8-decals-per-surface limit when a boss spams indicators. Use Decal nodes
  only on uneven terrain (Dragon peaks) and keep them few.
- **SDF shapes:** circle, ring (`max(outer, -inner)`), cone (`fw_sd_sector`), line (`fw_sd_round_box`). AA
  everything with `fwidth`.
- **Layers of meaning:** a crisp outline (always visible), a faint fill (marks the area without hiding units), an
  inner fill growing with `progress` (time to impact), and an urgency pulse in the last 20%.
- **Color code:** enemy attacks red/orange, ally spells (Meteor target, Holy Nova radius) blue/gold, and a
  neutral environmental hazard (a boulder landing zone) yellow with stripes. Optionally add moving stripes with
  `fract(dot(p, dir) * n - TIME)` for "danger".
- Boss breath sweep (Bone Dragon): a Cone with `cone_half_angle` and a node rotation animated along the sweep,
  plus a trailing Ring for the landed area.
- Siege Giant boulders: a Circle whose quad scale shrinks toward the impact radius while `progress` rises.
  Shrinking reads as "incoming".
- **Draw order:** `depth_draw_never`, lifted 0.02–0.05 above the ground, `render_priority` above ground
  decals. Units walking through it stay visible on top.

## 8. Scrolling lane / ground (`lane_ground.gdshader`)

- **World-space UVs** (`world.xz / tile_size`) tile seamlessly across lane chunks of any length. Use a second
  detail texture at a non-integer scale ratio to hide repetition.
- **Treadmill vs moving world:** if the world scrolls past a stationary warband, scroll UVs with `scroll_speed`.
  If the warband moves (recommended for physics and gameplay simplicity), leave it at zero.
- **Edge darkening and a central path** frame the play space and subtly tell the player where the lane is.
- **Floating origin:** if runs get long (endless mode), periodically shift the world back toward the origin, so
  world positions in UVs stay small and precise.

## 9. Water and lava for realms (`realm_liquid.gdshader`)

Mobile-first stylization: **opaque**, two scrolled fetches of one noise, **banded** colors, foam where the noise
peaks, and shore foam from **vertex color painted in Blender** (instead of depth-based shoreline detection).

Per realm:
- **Elven forest streams:** teal/cyan, gentle flow, white foam bands.
- **Dwarven mines lava:** deep red to orange-yellow, slow flow, `emissive` 2–4 so the crust cracks glow. Add
  ember particles sparingly, plus an omni light or two (unshadowed) for the orange bounce.
- **Undead marsh:** murky green-brown, very slow, occasional bubble sprites, low contrast so enemies read on top.
- **Kraken bridge sea:** darker blue, stronger vertex swell on a subdivided plane, big foam bands, tentacles
  dissolving in and out of it.

Avoid refraction (screen texture), depth-based fog and foam (depth texture), and planar reflections on mobile.
If a premium device tier is added later, those are opt-in extras behind `#ifdef`.

## 10. Fog: distance, height, "fog of war"

- **Environment fog** (depth, plus height on Mobile/Compatibility) is the cheapest way to fade the far lane and
  hide chunk pop-in. Match it to the realm's sky color.
- **Gameplay fog / "unknown ahead"** (`lane_ground` reveal fog): darken and tint geometry beyond
  `reveal_distance` from the warband. Apply the same function in the props shader so the scenery matches. Using
  a `global uniform vec3 warband_pos` avoids setting it on every material.
- VFX, gates and telegraphs use `fog_disabled` so threats far ahead remain readable. Fog should hide scenery,
  not gameplay.
- Volumetric fog and FogVolume shaders are Forward+ only, so they're out for our Mobile build.

## Sources

- Godot docs, Spatial shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
- Godot docs, Shading language (instance uniforms, global uniforms): https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shading_language.html
- Godot docs, Label3D: https://docs.godotengine.org/en/stable/classes/class_label3d.html
- Godot docs, Using fonts (MSDF): https://docs.godotengine.org/en/stable/tutorials/ui/gui_using_fonts.html
- Godot docs, Using decals (limits per renderer): https://docs.godotengine.org/en/stable/tutorials/3d/using_decals.html
- Godot docs, Environment and post-processing (fog, glow): https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html
- Godot docs, Screen-reading shaders (depth texture usage): https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html
- Godot docs, Overview of renderers (decal and volumetric fog support): https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Inigo Quilez, 2D distance functions: https://iquilezles.org/articles/distfunctions2d/
- godotshaders.com (browse for ideas; check each shader's license: CC0, MIT, GPL v3 or Shadertoy port): https://godotshaders.com/license/
