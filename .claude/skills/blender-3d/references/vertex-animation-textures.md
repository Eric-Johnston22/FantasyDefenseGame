# Vertex animation textures (VAT) for GPU-instanced crowds in Godot 4

## 1. Why VAT for this game

Godot's `MultiMeshInstance3D` draws thousands of instances of one mesh in one draw call, but
MultiMesh has **no skeleton support**. A `Skeleton3D` per unit means one skinned mesh instance,
one skeleton update and (at least) one draw call per unit — fine for a hero and a boss, not for
300 militia plus 200 goblins on a phone.

VAT moves animation into a texture: each texel row stores every vertex position for one frame.
The vertex shader looks up the current frame for its vertex and replaces `VERTEX`. Animation
becomes a few texture fetches per vertex, the CPU only writes per-instance data (transform +
clip/time), and a whole unit type is one draw call.

## 2. Tradeoffs

| | Skeletal (Skeleton3D) | VAT (positions baked) | Bone-animation texture (BAT) |
|---|---|---|---|
| Draw calls for N units | ~N | 1 per unit type (per LOD) | 1 per unit type |
| CPU cost | skeleton + AnimationTree per unit | ~0 (write custom data) | ~0 |
| GPU cost | skinning | 1-4 texture fetches / vertex | 4 weights x matrix fetches / vertex |
| Texture memory | none | vertices x frames (grows with mesh size) | bones x frames (tiny, shared by all meshes on a skeleton) |
| Mesh variants share anims? | yes | **no — bake per mesh** | yes |
| Blending between clips | full | no (hard switch; can crossfade 2 clips with extra fetches) | possible |
| Attachments, IK, ragdoll | yes | no | limited |
| Authoring complexity | low | low with tools | higher (custom skinning shader) |

For this game: VAT for all crowd units (small meshes, short clips, hard clip switches are fine and
readable), skeletal for heroes and bosses. Revisit BAT only if VAT memory explodes (many unit types
x many clips) — memory check in §5.

## 3. Tool options in Blender

1. **OpenVAT** (Blender extension, GPL-3.0; engine tools MIT). Encodes via Geometry Nodes from any
   animated geometry (armature, simulation, shape keys). Options: Standard position/normal or
   custom attributes; normals None / Packed (extra rows in same texture) / Separate; formats PNG
   8/16-bit, EXR16 (half, ZIP), EXR32; outputs `<Name>_vat/` folder with texture(s),
   `-remap_info.json` (per-channel min/max and clip metadata), and the proxy mesh (glTF or FBX).
   Supported Blender: 4.2+, including 5.x per its README.
   - Godot side: **OpenVAT-for-Godot** (antzGames, MIT) provides `OpenVATMultiMeshInstance3D` with
     per-instance track selection, loop/one-shot, per-track FPS, frame offsets; requires Godot 4.5+;
     limits stated: meshes < 8192 vertices, <= 4096 total frames; no clip blending. Its README
     noted that Blender **5.2 broke the OpenVAT extension until a pending fix** — check current
     status before standardizing on Blender 5.2/5.3 for VAT work.
   - Its recommended Blender export: Packed normals, single row, glTF binary, EXR16; in Godot set
     the EXR to Lossless with mipmaps off.
2. **Custom bake script** (`scripts/vat_bake.py` in this skill): ~250 lines of bpy, no dependency,
   bakes an armature-driven mesh for a list of Actions into one position EXR (+ optional normal
   EXR), writes JSON clip table, adds a VAT index UV map, and exports the static mesh. Use this if
   OpenVAT lags a Blender release or you want full control of layout/shader. Untested here yet.
3. Older: *Godot VAT Blender Tools* (antzGames, for Blender 4.x, used by the older
   `godot_vertex_animation_textures_plugin`), and other VAT extensions on extensions.blender.org.

## 4. Data layout used by `vat_bake.py` (consumed by game-shaders `vat_crowd.gdshader`)

- **Vertex index in UV2**: a second UV map `VAT_index` where every loop of vertex *v* gets
  `((v + 0.5) / vertex_count, 0)`. Why UV and not vertex order: the glTF exporter splits vertices at UV seams, sharp
  edges and flat-shaded faces and may reorder them; split copies keep the same UV2 value, so they
  read the same texel. In Godot this is `UV2`.
  - glTF flips V (v -> 1 - v) on export; only U is used, so it doesn't matter.
  - The atlas UV must stay UV map 0 (TEXCOORD_0 -> Godot `UV`) and `VAT_index` map 1
    (TEXCOORD_1 -> `UV2`). Verify once in Godot with a debug shader
    (`ALBEDO = vec3(UV2.x)` should show a smooth 0..1 ramp over the mesh).
  - Godot mesh **compression** may quantize UV2. Disable compression for VAT meshes (import option
    or `ArrayMesh` flags); the normalized 0..1 encoding survives 16-bit UVs for low-poly units. Verify the option name in your
    Godot version.
- **Position texture** (EXR half float, RGBA): texel (x, y) with `x = v % width`,
  `y = frame * rows_per_frame + v / width` stores the vertex's **absolute object-space position**
  converted to glTF/Godot axes (Blender (x, y, z) -> (x, z, -y)). Absolute positions (instead of
  offsets from rest) mean the shader needs no rest data. Half precision: ~1 mm error at 2 m — fine.
- `width = vertex_count` (the script errors if vertex_count > `--max-width`, because `vat_crowd.gdshader` needs one row per frame); `max_width` default 2048 (the GLES 3.0 / Compatibility
  minimum guaranteed texture size; Vulkan guarantees 4096). Keep height <= 2048 too.
- Image rows are written top-down for Godot (Blender's image origin is bottom-left; the script flips).
- **Normal texture** (optional, same layout): object-space normals in Godot axes. Alternative for
  faceted low-poly: skip it and derive flat normals in the fragment shader (below).
- **JSON** next to the EXR: `vertex_count`, `width`, `rows_per_frame`, `frame_count`, `fps`,
  `bounds_min/max`, and `clips: [{name, start_frame, frame_count, loop}]`.

## 5. Memory math (do this before baking 15 unit types)

`bytes = width x rows_per_frame x total_frames x 8` (RGBA16F). Example: 600-vertex militia,
clips idle 30 + run 14 + attack 16 + hit 8 + die 24 + cheer 24 + spawn 8 = 124 frames ->
600 x 124 x 8 = ~0.6 MB (+0.6 MB with normals). 15 unit types x 2 LODs ~ 20-35 MB. Levers:
- Bake at **15 fps** and interpolate between frames in the shader (halves memory; fine for chunky motion).
- Skip the normal texture (derived flat normals or rest normals).
- Fewer, shared clips (`hit` can be 6 frames; `cheer_loop` reuses `idle_loop` with arms-up variant).
- LOD1 VAT is smaller automatically (fewer vertices).

## 6. Blender prep checklist for a VAT unit

1. Body + weapon + shield **joined into one mesh** (or weighted 100% to weapon bones and joined) —
   one MultiMesh = one mesh with one material.
2. Modifier stack evaluates to a **constant vertex count** every frame (Armature yes; Decimate,
   Remesh, Weld-by-distance, booleans after the armature: no).
3. Animations: one Action per clip on the armature, in place, with Manual Frame Range set.
4. Mesh transforms applied; the mesh object at the armature origin.
5. Exactly one existing UV map (the atlas). The bake adds `VAT_index` as the second.
6. Run: `blender -b unit_militia.blend --python scripts/vat_bake.py -- --mesh unit_militia
   --armature rig_humanoid_small --clips idle_loop run_loop attack_a hit die --fps 30
   --out ../game/art/models/units` (see script header).

## 7. Godot setup

Import settings for `unit_X_vat.exr` (Import dock, then Reimport):
- Compression **Lossless**; Mipmaps **off**; **Detect 3D > Compress To: Disabled** (otherwise Godot
  may auto-switch it to VRAM compression the first time a 3D material uses it, destroying data).
- Do not apply sRGB/HDR conversions; it's data.

Mesh: import `unit_X_vat.glb`, save the mesh as a resource (`.res`/`.mesh`), assign the VAT
`ShaderMaterial` to surface 0, set a generous `custom_aabb` on the mesh (animated vertices leave
the rest-pose bounds; culling would pop otherwise).

MultiMesh: `transform_format = TRANSFORM_3D`, `use_custom_data = true` (`INSTANCE_CUSTOM` in the
shader), optionally `use_colors = true` for team tint/hit flash. Each frame the crowd system writes
transforms and custom data via `multimesh.set_instance_transform()` / `set_instance_custom_data()`
or, faster, one `multimesh.buffer = PackedFloat32Array` assignment.

Per-instance custom data, texture layout and the playback shader are defined **once**, in the
game-shaders skill: `.claude/skills/game-shaders/shaders/vat_crowd.gdshader` (header comment) and
`game-shaders/references/crowd-and-instancing-shaders.md`. Summary of that contract:

- `INSTANCE_CUSTOM.x` = first frame (row) of the clip, `.y` = clip frame count,
  `.z` = phase 0..1 for loops or start stamp `fmod(t, 64) + 1` for one-shots,
  `.w` = playback fps, **positive = loop, negative = play once and hold** (die, cheer).
- `COLOR.rgb` (MultiMesh `use_colors`) = team tint.
- Vertex index in `UV2.x` = `(index + 0.5) / vertex_count`; the shader recovers it with
  `int(UV2.x * texture_width)`, so **texture width must equal vertex count (rows_per_frame = 1)**.
  `vat_bake.py` writes exactly this and refuses meshes wider than `--max-width`.
- Fill `.x`/`.y` from the clip table in `<unit>_vat.json` (`start_frame`, `frame_count`) and set the
  sign of `.w` from its `loop` flag.

Notes:
- Clip switches are hard cuts; write a new phase/stamp into `.z` when switching.
- Death clips: after `die` finishes, the simulation hides the instance (scale 0 transform or
  swap-remove) rather than keeping corpses. The game-shaders skill also has a dissolve variant
  for a separate "dying" batch.

## 8. Validation

- In Blender: the script prints vertex count, texture size and memory.
- In Godot: a test scene with one MultiMesh, 500 instances, random clips and offsets; check on a
  phone with the Mobile renderer; watch the Monitors for draw calls and frame time.
- Visual check: compare a VAT unit beside a skeletal import of the same `.glb` playing the same clip.

## Sources

- OpenVAT (GitHub): https://github.com/sharpen3d/openvat
- OpenVAT on Blender Extensions: https://extensions.blender.org/add-ons/openvat/
- OpenVAT-for-Godot: https://github.com/antzGames/OpenVAT-for-Godot
- Godot forum, OpenVAT for Godot MultiMesh: https://forum.godotengine.org/t/openvat-for-godot-animated-multimeshinstance3d-using-vertex-animation-textures/139440
- Godot Shaders, VAT shader for OpenVAT output: https://godotshaders.com/shader/vertex-animation-texture-uses-openvat-output/
- Older Godot VAT plugin: https://github.com/antzGames/godot_vertex_animation_textures_plugin
- Unity, rendering at scale (VAT for crowds): https://unity.com/en/blog/rendering-at-scale-efficient-strategies-for-massive-object-counts
- Space Ape, crowd rendering on mobile: https://medium.com/spaceapetech/crowd-rendering-on-mobile-with-unity-b14745126a2a
- Godot MultiMesh docs: https://docs.godotengine.org/en/stable/classes/class_multimesh.html
- Godot shading language reference (INSTANCE_CUSTOM, texelFetch): https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
- Godot texture import (Detect 3D, compression): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html
