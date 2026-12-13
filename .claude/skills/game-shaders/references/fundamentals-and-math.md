# Shader fundamentals and the math toolbox

This file is background for everything else in the skill. Godot syntax is used throughout, and the helpers named
`fw_*` live in `shaders/fw_common.gdshaderinc`.

## 1. The GPU pipeline in one page

```
CPU: draw call (mesh + material + uniforms + instance buffer)
 -> Vertex stage      vertex(): runs once per vertex (per instance). Moves points, computes per-vertex data.
 -> Primitive assembly + clipping + back-face culling
 -> Rasterization     triangle -> fragments (pixel candidates); varyings interpolated across the triangle
 -> Early depth test  (skipped if the shader uses discard / writes DEPTH / alpha-to-coverage)
 -> Fragment stage    fragment(): runs once per covered pixel (x MSAA coverage), outputs ALBEDO/ALPHA/...
    light():          Godot runs it once per light per pixel (inside the fragment stage)
 -> Late depth test, blending with the framebuffer
```

**Cost model.**
- Vertex cost is vertex count × instances × shader length. A 400-vertex unit × 600 units is 240k vertex
  invocations, which is fine on mid-range phones if the vertex shader is short.
- Fragment cost is shaded pixels × layers (overdraw) × shader length. A 1080×2400 phone screen has 2.6M pixels.
  One full-screen transparent quad adds 2.6M fragment invocations, and a spell made of 20 large overlapping
  sprites can add 20M or more. This is why VFX overdraw matters more than polygon counts on mobile.
- So move math from `fragment()` to `vertex()` when the result interpolates acceptably (lighting on low-poly
  meshes, fog factors, UV offsets). Pass the result through a `varying`.

**Tile-based GPUs** (Mali, Adreno, Apple, PowerVR) split the screen into small tiles and keep color and depth in
fast on-chip memory while they shade a tile. Anything that forces a tile to be written to main memory and read back
is expensive: reading the screen or depth texture mid-frame, switching render targets, or full-screen
post-processing. See `mobile-performance.md`.

## 2. Precision

| Qualifier | Typical | Use for |
|---|---|---|
| `highp` | 32-bit float | positions, world coords, UVs with large offsets, time, depth |
| `mediump` | 16-bit half (~3 decimal digits, max ~65504) | colors, normals, small UV math, masks |
| `lowp` | ~8-10 bit | rarely worth it |

- Godot's default is highp. The docs advise against precision qualifiers unless you need them: conversions cost
  something, and mobile drivers behave inconsistently. Get the algorithm right first, then try `mediump` locals in
  hot fragment code *and measure*.
- **Large numbers lose detail.** A half float above 1024 can't represent fractions finer than 1. In highp, `TIME`
  after hours, or world positions in the thousands, make `fract()` and `sin()` results jittery. Remedies:
  - Wrap time (`fw_elapsed`, `FW_TIME_WRAP`) and lower *Rendering > Limits > Time > Time Rollover Secs*. The
    default is 3600 s. Godot's own docs recommend **below 64 s on mobile, ideally below 32**. Choose looping
    rates so that `rollover × rate` lands on whole cycles, and the wrap stays invisible.
  - Use world-space UVs relative to a lane-chunk origin, not absolute coordinates 10 km down the track.
  - Keep scroll offsets as `fract(TIME * speed)` when the texture repeats.

## 3. Coordinate spaces (Godot conventions)

- **Model / local / object space.** `VERTEX` in `vertex()` is in model space unless you use `world_vertex_coords`.
  +Y is up and -Z is forward (Godot convention).
- **World space.** `MODEL_MATRIX * vec4(VERTEX, 1.0)`. For directions use `w = 0`.
- **View / camera space.** `VIEW_MATRIX * world`. The camera looks down -Z. In `fragment()` and `light()`,
  `VERTEX`, `NORMAL`, `VIEW` and `LIGHT` are all **view space**.
- **Clip space.** `PROJECTION_MATRIX * view`. Writing `POSITION` overrides Godot's transform; the outline
  shader does this.
- **NDC and screen.** Clip / w, then `SCREEN_UV` (0..1) and `FRAGCOORD.xy` (pixels).
- Godot 4 uses a reversed-Z depth buffer on the RenderingDevice renderers. Don't assume 0 = near. Linearize depth
  with `INV_PROJECTION_MATRIX` (see `fresnel_shield.gdshader`), which works regardless. In Compatibility the NDC
  z range is -1..1, so remap the raw depth with `raw * 2.0 - 1.0` (`#if CURRENT_RENDERER == RENDERER_COMPATIBILITY`).

Useful spatial built-ins: `CAMERA_POSITION_WORLD`, `CAMERA_DIRECTION_WORLD`, `NODE_POSITION_WORLD` (the
*node*: for a MultiMesh this is the MultiMeshInstance3D, not the unit), `INV_VIEW_MATRIX`, `MAIN_CAM_INV_VIEW_MATRIX`.

## 4. UVs

- `UV` comes from the mesh, normally 0..1, with v going downward in Godot image space. `UV2` is the second set,
  often lightmaps. We use it to store the VAT vertex index.
- **Centered coordinates** for procedural shapes: `vec2 p = UV * 2.0 - 1.0;`, so p is in [-1, 1] with (0, 0) at
  the center. Flip y if you want +y up: `p.y = -p.y`.
- **Aspect.** Multiply p by the quad's width/height ratio so circles stay round (see `rune_gate_portal`).
- **Scrolling.** `UV + speed * TIME`, with `repeat_enable` on the sampler.
- **Tiling across meshes.** Use world-space UVs (`world.xz / tile_size`) so lane chunks join seamlessly.
- **Flipbook.** Divide UV by the grid size and offset to the frame cell. See `vfx_flipbook_billboard`.
- **Polar.** `r = length(p)`, `a = atan(p.y, p.x)` (range -π..π). `u = a / TAU + 0.5` wraps once around.
  This is used for swirls, radial wipes, cones and rune rings.

## 5. The math toolbox

| Function | What it does | Typical use |
|---|---|---|
| `mix(a, b, t)` | lerp: a + (b - a)·t | blending colors and states, flashes (`mix(col, white, flash)`) |
| `step(edge, x)` | 0 if x < edge, else 1 | hard masks and cel bands. Aliases, so prefer smoothstep with a small width |
| `smoothstep(e0, e1, x)` | Hermite 0→1 between e0 and e1 | soft bands, falloffs, AA edges, fades |
| `clamp(x, lo, hi)` / `fw_saturate` | limit the range | always clamp before `pow()`, `sqrt()` and `acos()` |
| `fract(x)` | x - floor(x) | repeating patterns, looping time, stripes |
| `floor(x)` / `round` | quantize | posterize (`floor(v * n) / n`), grid cells, flipbook frames |
| `mod(x, y)` | wrap | looping frames, time wrap |
| `dot(a, b)` | cosine × lengths | lighting (N·L), fresnel (N·V), projections, "how aligned" |
| `length` / `distance` | magnitude | radial gradients, SDFs, distance fade |
| `normalize` | unit vector | always after interpolation or matrix multiplies |
| `pow(x, k)` | sharpen or soften a 0..1 curve | fresnel power, falloff shaping |
| `abs`, `sign`, `min`, `max` | — | symmetric shapes, SDF union and intersection |
| `sin` / `cos` | periodic | bobbing, pulses, waves |
| `fwidth(x)` | screen-space rate of change | resolution-independent anti-aliasing (fragment only) |
| `texelFetch(tex, ivec2, lod)` | exact texel read, no filtering | VAT, data textures, lookup tables |

**Remap.** `fw_remap(v, a, b, c, d) = c + (v - a) * (d - c) / (b - a)`. Example: map N·L from [-1, 1] to ramp
UV [0, 1] with `ndl * 0.5 + 0.5`.

**Pulse.** `0.5 + 0.5 * sin(TIME * speed)` gives a 0..1 oscillation. Add a per-object phase offset so a
field of gates or units doesn't pulse in sync.

**Posterize or band.** `floor(v * bands) / (bands - 1.0)`. This is the toon look for gradients and water.

## 6. Noise

- **Texture noise is the mobile default.** A 128² or 256² tileable grayscale noise (import as a single channel,
  VRAM compressed, mipmaps on) costs one fetch. Use different channels or scales for variety, and two
  differently scrolled fetches for "flow".
- **Procedural value noise** (`fw_value_noise`) costs 4 hashes plus interpolation. That's fine for prototypes or
  low-coverage effects; avoid it on full-screen or large-area materials.
- **Hash** (`fw_hash21`) gives a pseudo-random value per cell. Feed it `floor(p)` for per-cell randomness.
- Godot's `NoiseTexture2D` + `FastNoiseLite` generates noise textures in-editor. Enable `seamless`, then save the
  result as a PNG for shipping so it isn't regenerated at runtime.

## 7. Signed distance fields (SDFs)

An SDF returns the distance to a shape's edge: negative inside, positive outside. This makes AA, outlines, glows
and boolean combinations trivial:

```glsl
float d = fw_sd_circle(p, 1.0);          // circle radius 1
float fill = fw_fill(d);                  // AA inside mask, uses fwidth
float ring = fw_stroke(d, 0.05);          // AA outline 0.05 thick
float glow = exp(-max(d, 0.0) * 8.0);     // soft outer glow
// Booleans:  union = min(d1, d2)   intersect = max(d1, d2)   subtract = max(d1, -d2)
// Grow/shrink: d - r   Rounded: d - r on a smaller shape   Repeat: p = fract(p) - 0.5
```

The library includes `fw_sd_circle`, `fw_sd_round_box`, `fw_sd_sector` (cone telegraphs) and `fw_hex_edge_dist`
(shields). Distance fields for 2D shapes are a deep topic. Inigo Quilez's 2D SDF catalogue is the standard
reference, so study it and re-derive what you need (it is MIT-licensed code on Shadertoy; credit it if you adapt
one).

**AA rule.** `smoothstep(-w, w, d)` with `w = fwidth(d)` keeps edges about 1 pixel soft at any distance or zoom.
That matters on high-DPI phones where telegraphs are seen at many sizes.

## 8. Fresnel and rim

`fresnel = pow(1.0 - clamp(dot(N, V), 0.0, 1.0), power)` is 0 facing the camera and 1 at grazing angles. N and V
must be in the same space (in `fragment()` both are view space). It is used for rim light, shields, holograms
and ghostly undead.

## 9. Making it look intentional

- Always clamp inputs to `pow`, `acos`, `sqrt` and `log`. A NaN shows up as black or flickering pixels, often
  only on mobile drivers.
- Don't compare floats for equality. Use a small epsilon or `step`.
- Normalize interpolated normals in `fragment()` if you compute your own lighting.
- Prefer `smoothstep` with a tiny width over `step`. It avoids shimmering edges on moving objects.

## Sources

- Godot docs, Shading language: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shading_language.html
- Godot docs, Spatial shaders (built-ins and spaces): https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
- Godot docs, Your first 3D shader: https://docs.godotengine.org/en/stable/tutorials/shaders/your_first_shader/your_first_3d_shader.html
- Godot ProjectSettings reference (time rollover, precision note): https://github.com/godotengine/godot/blob/master/doc/classes/ProjectSettings.xml
- Godot docs, Internal rendering architecture (tile-based GPUs, subpasses): https://docs.godotengine.org/en/stable/engine_details/architecture/internal_rendering_architecture.html
- The Book of Shaders (shaping functions, noise, patterns): https://thebookofshaders.com/
- Inigo Quilez, 2D distance functions: https://iquilezles.org/articles/distfunctions2d/
- Arm GPU Best Practices developer guide: https://developer.arm.com/documentation/101897/latest/
