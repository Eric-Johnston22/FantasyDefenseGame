# Crowd and instancing shaders

Goal: hundreds of animated, team-colored, individually reacting units in a few draw calls. Simulation is
data-oriented (see the `game-programming` skill). Rendering is one MultiMeshInstance3D per unit type (per mesh)
plus a small "dying" MultiMesh and a blob-shadow MultiMesh.

Recipes: `shaders/crowd_unit.gdshaderinc` (+ `crowd_unit.gdshader`, `crowd_unit_dying.gdshader`),
`shaders/vat_crowd.gdshader`, `shaders/blob_shadow.gdshader`.

## 1. MultiMesh data channels

| Channel | Enable | Shader access | Per | Our use |
|---|---|---|---|---|
| Transform | `transform_format = TRANSFORM_3D` | built into `MODEL_MATRIX` | instance | position, facing, scale |
| Color | `use_colors = true` | `COLOR` (multiplied into vertex color) | instance | team tint (rgb). Alpha: `1 - burn amount` (crowd_unit flames; 1 = none), blob fade (blob_shadow) |
| Custom | `use_custom_data = true` | `INSTANCE_CUSTOM` (vertex stage only) | instance | animation phase, event stamps, clip data |
| Instance uniform | `instance uniform` in the shader | by name | **whole MultiMeshInstance3D** | per unit *type*: rune enchantment glow |
| Material uniform | `uniform` | by name | material | `sim_time`, sun direction, look |
| `INSTANCE_ID` | — | vertex stage | instance | deterministic per-unit hash if you have no free custom channel |

Notes:
- `use_colors`/`use_custom_data` must be set **before** `instance_count` is non-zero. Changing
  `instance_count` clears the buffers.
- The **Compatibility renderer packs color and custom data into 16 bits** (half floats: about 3 significant
  digits). Forward+ and Mobile use 32 bits. Our time-wrap and stamp encoding (`fw_elapsed`) is designed to stay
  precise in 16 bits.
- `visible_instance_count` draws only the first N instances. Keep alive units packed at the front of the buffer
  (swap-remove on death) and set this, instead of hiding instances by scaling them to zero.
- **Culling:** the MultiMesh is culled as one AABB. Set `multimesh.custom_aabb` to the crowd's bounds (plus bob
  and VAT headroom) so Godot doesn't recompute it, and so vertex-animated units at the edges don't get culled.

### Bulk upload (one call per frame)

```gdscript
# 20 floats per instance: 12 transform (3x4, row-major), 4 color, 4 custom.
var buf := PackedFloat32Array()
func _write_crowd(mm: MultiMesh, units: UnitArrays, count: int, sim_t: float) -> void:
    buf.resize(mm.instance_count * 20)
    for i in count:
        var o := i * 20
        var b: Basis = units.basis[i]
        var p: Vector3 = units.pos[i]
        buf[o+0] = b.x.x; buf[o+1] = b.y.x; buf[o+2]  = b.z.x; buf[o+3]  = p.x
        buf[o+4] = b.x.y; buf[o+5] = b.y.y; buf[o+6]  = b.z.y; buf[o+7]  = p.y
        buf[o+8] = b.x.z; buf[o+9] = b.y.z; buf[o+10] = b.z.z; buf[o+11] = p.z
        var c: Color = units.team_color[i]
        buf[o+12] = c.r; buf[o+13] = c.g; buf[o+14] = c.b; buf[o+15] = 1.0
        buf[o+16] = units.phase[i]        # x: bob phase 0..1
        buf[o+17] = units.hit_stamp[i]    # y: 0 = never, else fmod(t, 64) + 1
        buf[o+18] = 0.0                   # z: death stamp (alive batch: unused)
        buf[o+19] = units.moving[i]       # w: 0..1
    RenderingServer.multimesh_set_buffer(mm.get_rid(), buf)
    mm.visible_instance_count = count
    crowd_material.set_shader_parameter("sim_time", fmod(sim_t, 64.0))
```
The layout is 12 transform floats (row-major 3×4: `[b.x.x, b.y.x, b.z.x, o.x, b.x.y, ...]`), then color, then
custom. Verified on 4.6 by reading back `multimesh.buffer` after `set_instance_transform`. On Compatibility the
read-back color and custom values show half-float rounding (0.1 came back as 0.09998). Large
crowds make GDScript loops the bottleneck before the GPU is. Move the packing to C# or GDExtension if profiling
says so (see the `godot-engine` and `game-programming` skills).

## 2. Team tint done right

- **Mask, don't multiply everything.** The albedo texture's alpha marks tintable areas (cloth, shields,
  banners). The shader does `mix(base, base * COLOR.rgb, mask)`. Paint those areas light grey or white in the
  atlas so the multiply produces the true team hue.
- Use one shared palette or atlas texture for all units. Same texture and same material keep the draw calls minimal.
- Readability: allied team colors should be saturated, mid-high value hues (blue/gold). Enemies use warm or
  sickly hues and different silhouettes. Never rely on hue alone. Unit *types* differ by silhouette and mesh.
- **Promotion gates** (Militia → Knights): move the units to the knights' MultiMesh (different mesh) and play a
  short flash (hit stamp) plus a VFX burst at their positions. That's cheaper and more readable than morphing.

## 3. Procedural animation (no skeleton)

The cheapest crowd animation is vertex math. `crowd_unit` uses:
- **Hop/bob:** `abs(sin(t/2))` gives one hop per footfall, scaled by `movement` (custom.w).
- **Squash and stretch:** scale Y by `1 + (hop - 0.5) × k` and XZ by `1/sqrt(that)` to keep volume.
- **Sway:** shear X by `sin(t/2) × height`, weighted by vertex height so the feet stay planted.
- **Lean:** shear -Z by height × movement, so running units lean forward.
- **Per-unit phase** (custom.x) desynchronizes the crowd. A marching-in-lockstep crowd looks fake.
- **Distance fade:** motion and rim fade out beyond `lod_near..lod_far` to reduce noise at the back. This does
  not save vertex cost.

For more life, add a weapon-swing wobble triggered by an "attack stamp" (repurpose a channel or pack two values
into one float, for example `floor(a * 64) + b` with care for 16-bit precision on Compatibility). The Godot
"Animating thousands of fish" tutorial shows the same family of tricks: a sine-wave body and per-instance
time offsets.

## 4. VAT: vertex animation textures

When procedural wobble isn't enough (real run cycles, attacks, deaths), bake skeletal animation into textures and
play it back in the vertex shader. There are no bones and no AnimationPlayer per unit; the cost is just a few
texture reads per vertex.

### Baking (Blender side, see the `blender-3d` skill)
- Options: **OpenVAT** (a Blender extension that targets Godot among others, with a community Godot
  MultiMeshInstance3D plugin), the antzGames Godot VAT plugin with its Blender tool, or a small custom Python
  bake script. Check each project's current Godot 4.x compatibility before adopting it.
- Output for `vat_crowd.gdshader`:
  - `pos_tex`: width = vertex count, height = total frames, texel = object-space position.
    Store it as EXR (half float, import *Lossless*, no mipmaps, filter nearest) or as 16-bit PNG normalized to the
    mesh's animated bounds (`pos_is_normalized = true`, with bounds passed as uniforms). OpenVAT's docs recommend
    RGB16 for its textures. Never use VRAM-compressed formats: block compression destroys positions.
  - `nrm_tex` (optional): normals × 0.5 + 0.5, 8-bit.
  - Clip table: first frame and frame count per clip (run, attack, hit, die, cheer). Bake at 15–20 fps. The
    shader interpolates between frames.
  - **Vertex index in UV2.x** = (index + 0.5) / vertex_count. Godot's glTF import can reorder or split vertices
    (hard edges, UV seams), so don't rely on `VERTEX_ID` matching the bake order. Write UV2 *after* the final
    vertex split, from the exported mesh's own order. Simplest: bake from the triangulated, split mesh.
- Keep the width at or below 4096 (common mobile max texture size). Low-poly units of 300–1500 vertices are far
  below that.

### Playback (`vat_crowd.gdshader`)
- Per instance: `x` = first frame, `y` = frame count, `z` = phase (loops) or start stamp (one-shots), `w` = fps
  (negative = play once and hold).
- Looping clips use `TIME` plus a per-instance phase, so they need **no per-frame buffer writes**. One-shot clips
  (death, attack) use the stamp against `sim_time`.
- 2 position fetches plus 2 normal fetches per vertex with interpolation on. Turn off `interpolate_frames` or
  `use_vat_normals` for far LOD batches.
- **Memory:** 1000 vertices × 300 frames × 8 bytes (RGBA16F) = 2.4 MB per unit type. Fine for 6–10 unit types.
- Blend between clips: crossfading requires two clip lookups (twice the fetches). Usually a hard cut hidden by a
  hit flash or dust puff is acceptable at crowd scale.
- Feet sliding: bake the run cycle in place and move units in simulation at a speed that matches the stride. Tune
  the per-unit fps slightly with speed.

### Procedural vs VAT vs skeletal: when to use which

| Units on screen | Technique |
|---|---|
| Hero, bosses (1–5) | Skeleton3D + AnimationTree, toon_rim + outline |
| Elite enemies (≤ 20) | Skeleton3D, or VAT on separate MeshInstance3Ds |
| Warband and hordes (100–1000) | VAT on MultiMesh, or procedural bob for the simplest units (goblins, militia) |

## 5. Per-instance feedback: hit flash and dissolve

- **Hit flash:** the simulation writes `hit_stamp = fmod(t, 64) + 1` *once* when a unit is hit. The shader computes
  `flash = 1 - elapsed / duration` and does `mix(col, white, flash)` plus a ~12% scale pop. There are no per-frame
  writes for decaying values.
- **Dissolve on death:** move the unit into the **dying MultiMesh** (copy transform, color and custom, and set
  custom.z = death stamp). The dying shader is the same body with `#define CROWD_DISSOLVE`: noise texture
  threshold, `discard`, glowing edge, sink. Recycle the slot after `dissolve_duration`. Why not dissolve in the
  main shader? Any `discard` in a shader disables early depth rejection for *all* its pixels, even living units.
- Bursts of 50+ deaths at once (meteor): the dying batch grows temporarily, which is fine. Cap it and let the
  oldest ones vanish instantly if the cap is hit.
- **Skeletons that reassemble:** play the death dissolve in reverse (a negative or reversed `elapsed`) when they
  get back up. The dissolve doubles as the "bones knitting" effect.

## 6. Distance LOD for crowds

1. **Mesh LOD:** Godot's automatic mesh LOD works per node, and for a MultiMesh the whole crowd shares one
   distance, so it doesn't help here. Instead split the crowd by distance band into **near** and **far**
   MultiMeshes with different meshes (e.g. 600 vs 150 vertices). Re-bucket units every few frames, not every
   frame.
2. **Shader LOD:** far batches use a material variant without rim, motion and frame interpolation (`#define`
   variants or a second material).
3. **Impostors:** for armies far down the lane, use a billboard quad MultiMesh with a team-tinted sprite.
4. **Visibility:** `visibility_range_end` on the far MultiMeshInstance3D culls the whole band when the camera
   looks away or zooms.
5. **Cap shaded units on screen.** Beyond ~600–800 visible units, aggregate them (each "unit" visually represents
   several) and show the true count in the HUD. Readability improves too.

## 7. Blob shadows for crowds

Covered in `stylized-lighting.md` §5. It uses the same transforms, written to a quad MultiMesh in the same buffer
pass, with color alpha used for fading.

## Sources

- Godot docs, MultiMesh class (custom data, colors, 16-bit Compatibility packing, visible_instance_count, custom_aabb): https://docs.godotengine.org/en/stable/classes/class_multimesh.html
- Godot docs, Animating thousands of fish with MultiMeshInstance3D: https://docs.godotengine.org/en/stable/tutorials/performance/vertex_animation/animating_thousands_of_fish.html
- Godot docs, Optimization using MultiMeshes: https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
- Godot docs, Spatial shaders (INSTANCE_CUSTOM, INSTANCE_ID, VERTEX_ID): https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
- Godot docs, Shading language (instance uniforms and limits): https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shading_language.html
- OpenVAT Blender extension: https://extensions.blender.org/add-ons/openvat/
- OpenVAT for Godot (forum thread, animated MultiMeshInstance3D): https://forum.godotengine.org/t/openvat-for-godot-animated-multimeshinstance3d-using-vertex-animation-textures/139440
- antzGames Godot VAT plugin (listing): https://awesome.ecosyste.ms/projects/github.com%2Fantzgames%2Fgodot_vertex_animation_textures_plugin
- godotshaders.com, "Vertex animation with instancing (VAT)" (reference only; check its license before adapting): https://godotshaders.com/shader/vertex-animation-with-instancing/
