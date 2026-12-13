# Godot 4 shading language: practical reference

Godot's shading language is GLSL ES 3.0-like with Godot built-ins. Shaders live in `.gdshader` files, and shared
code goes in `.gdshaderinc` files. The engine compiles them to SPIR-V/MSL/DXIL (Forward+ and Mobile) or GLSL
(Compatibility). Verified against the 4.8 docs. The recipes were compile-tested on 4.6.

## 1. Shader types

| `shader_type` | Attached to | Entry points | Our uses |
|---|---|---|---|
| `spatial` | 3D materials (MeshInstance3D, MultiMesh, particle draw passes) | `vertex()`, `fragment()`, `light()` | almost everything |
| `canvas_item` | 2D nodes and Control (ColorRect, TextureRect, Sprite2D, UI) | `vertex()`, `fragment()`, `light()` | impact flash, HUD effects, UI glow |
| `particles` | GPUParticles2D/3D `process_material` | `start()`, `process()` | custom spell motion (`spell_orbit_particles`) |
| `sky` | Sky resource in WorldEnvironment | `sky()` | stylized gradient skies per realm |
| `fog` | FogVolume nodes | `fog()` | **Forward+ only** (needs volumetric fog). Not for our Mobile build |

### Sky shaders (cheap stylized skies)
`shader_type sky;` and `void sky() { COLOR = ...; }`. Use `EYEDIR` (view direction) to build a gradient and
`LIGHT0_DIRECTION` for a sun disk. The sky also feeds ambient and reflection light, and is re-rendered into a
radiance cubemap when it changes. Keep it static (no `TIME`), or set
`Sky.process_mode = PROCESS_MODE_REALTIME` deliberately and accept the cost. For a portrait runner whose camera
looks down at the lane, a flat background color or a cheap gradient is usually enough.

### Fog shaders
Volumetric fog and FogVolume (and therefore `shader_type fog`) are not supported on the Mobile or Compatibility
renderers. For "fog of war" use Environment depth/height fog (supported everywhere) or per-material fog like
`lane_ground.gdshader`.

## 2. render_mode flags (spatial) we actually use

| Flag | Meaning | When |
|---|---|---|
| `unshaded` | skip lighting; ALBEDO is the final color | crowds with custom lighting, VFX, telegraphs, outlines |
| `blend_mix` / `blend_add` / `blend_sub` / `blend_mul` / `blend_premul_alpha` | blending with the framebuffer (any blend mode or ALPHA < 1 means a transparent pipeline) | VFX |
| `depth_draw_opaque` (default) / `depth_draw_always` / `depth_draw_never` | depth write policy | `never` for additive VFX and decals-on-quads |
| `depth_prepass_alpha` | depth prepass for transparent materials | foliage-like cutouts. Costs an extra pass |
| `depth_test_disabled` | draw on top | UI-like world markers only |
| `cull_back` (default) / `cull_front` / `cull_disabled` | face culling | `cull_front` for the inverted hull, `cull_disabled` for flat VFX cards |
| `diffuse_lambert` / `diffuse_lambert_wrap` / `diffuse_toon` / `diffuse_burley` (default) | built-in diffuse model | quick toon without custom `light()` (`diffuse_toon`) |
| `specular_toon` / `specular_disabled` / `specular_schlick_ggx` (default) | built-in specular | `specular_disabled` for matte stylized surfaces |
| `shadows_disabled` | don't **receive** shadows (casting is the GeometryInstance3D `cast_shadow`) | crowds, VFX |
| `ambient_light_disabled` | ignore ambient/sky light | fully custom-lit materials |
| `fog_disabled` | ignore Environment fog | VFX and UI-like markers that must stay readable |
| `vertex_lighting` | per-vertex lighting. **`light()` will not run** | very low-end fallback |
| `skip_vertex_transform` / `world_vertex_coords` | you handle the transforms | special cases |
| `particle_trails` | material is used with GPUParticles trails | ribbon/tube trails |
| `alpha_to_coverage(_and_one)` | MSAA-based cutout AA | not on Compatibility |
| `wireframe` | debug | — |

The 4.8 docs also list stencil modes (experimental) and `depth_test_inverted`/`depth_test_default`. Avoid
them unless needed, because older 4.x versions may not have them.

**canvas_item** render modes: `unshaded`, `light_only`, `blend_*`, `skip_vertex_transform`,
`world_vertex_coords`. **particles** render modes: `keep_data`, `disable_force`, `disable_velocity`,
`collision_use_scale`.

## 3. Built-ins cheat sheet (spatial)

**Global:** `TIME`, `PI`, `TAU`, `E`, `OUTPUT_IS_SRGB` (true in Compatibility), `IN_SHADOW_PASS`, `CLIP_SPACE_FAR`.

**vertex()**
- In/out: `VERTEX`, `NORMAL`, `TANGENT`, `BINORMAL`, `UV`, `UV2`, `COLOR`, `POINT_SIZE`, `MODELVIEW_MATRIX`,
  `MODELVIEW_NORMAL_MATRIX`, `PROJECTION_MATRIX`.
- Output: `POSITION` (clip space, overrides everything).
- Inputs: `MODEL_MATRIX`, `VIEW_MATRIX`, `INV_VIEW_MATRIX`, `MAIN_CAM_INV_VIEW_MATRIX`, `VIEWPORT_SIZE`,
  `CAMERA_POSITION_WORLD`, `NODE_POSITION_WORLD`, `INSTANCE_ID`, `INSTANCE_CUSTOM`, `VERTEX_ID`,
  `BONE_INDICES`, `BONE_WEIGHTS`, `CUSTOM0..3`.
- `INSTANCE_CUSTOM` and `INSTANCE_ID` are **vertex-only**. Forward them to `fragment()` through a varying.
- For particles, ParticleProcessMaterial writes `INSTANCE_CUSTOM.x` = rotation (radians),
  `.y` = lifetime fraction, `.z` = animation progress (multiplied by the total frame count in the generated
  flipbook code), `.w` = lifetime-related.

**fragment()**
- Inputs: `VERTEX`, `VIEW`, `NORMAL` (all view space), `UV`, `UV2`, `COLOR`, `FRAGCOORD`, `SCREEN_UV`,
  `FRONT_FACING`, the matrices, `CAMERA_POSITION_WORLD`.
- Outputs: `ALBEDO`, `ALPHA`, `ALPHA_SCISSOR_THRESHOLD`, `ALPHA_HASH_SCALE`, `EMISSION`, `METALLIC`,
  `ROUGHNESS`, `SPECULAR`, `RIM`, `RIM_TINT`, `AO`, `NORMAL_MAP`, `NORMAL_MAP_DEPTH`, `BACKLIGHT`, `DEPTH`,
  `FOG`, `PREMUL_ALPHA_FACTOR`, and more.
- `SCREEN_TEXTURE`/`DEPTH_TEXTURE` were **removed in Godot 4**. Declare
  `uniform sampler2D screen_tex : hint_screen_texture, filter_linear;` or `hint_depth_texture`.
  `hint_normal_roughness_texture` is Forward+ only.

**light()** (runs per light per pixel)
- Inputs: `NORMAL`, `VIEW`, `LIGHT` (view space, toward the light), `LIGHT_COLOR` (color × energy × **π**),
  `ATTENUATION` (distance and shadow), `LIGHT_IS_DIRECTIONAL`, `ALBEDO`, `ROUGHNESS`, `METALLIC`,
  `SPECULAR_AMOUNT`, `UV`, `SCREEN_UV`.
- Outputs: `DIFFUSE_LIGHT`, `SPECULAR_LIGHT`. **Accumulate with `+=`** because several lights add up. Ambient
  light and emission are added outside `light()`.
- Defining `light()` replaces Godot's diffuse and specular model for that material entirely.

## 4. Uniforms

```glsl
group_uniforms Look;                                    // inspector folding
uniform vec4 tint : source_color = vec4(1.0);           // colors MUST have source_color on Forward+/Mobile
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D data_tex : filter_nearest, repeat_disable;   // data/LUT/VAT: no filtering, no sRGB
uniform float speed : hint_range(0.0, 10.0, 0.1) = 1.0;
uniform int mode : hint_enum("Circle", "Ring") = 0;
group_uniforms;
```

- **`source_color`** marks sRGB color data so it is linearized. Without it, colors look washed out on
  Forward+ and Mobile.
- Sampler hints: `filter_nearest|linear[_mipmap[_anisotropic]]`, `repeat_enable|disable`,
  `hint_default_white|black|transparent`, `hint_normal`, `hint_screen_texture`, `hint_depth_texture`.
- **Uniform budget:** the docs give about 16 KB (1024 vec4) of regular uniforms per shader on mobile. Smaller
  types pad to vec4. Move big tables to textures.
- Setting from GDScript: `material.set_shader_parameter("speed", 2.0)`. One shared material means one call
  updates every user.

### Per-instance uniforms (`instance uniform`)
```glsl
instance uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
```
```gdscript
enemy_mesh.set_instance_shader_parameter("hit_flash", 1.0)
```
- These are stored per **GeometryInstance3D** (MeshInstance3D, MultiMeshInstance3D, GPUParticles3D...), so
  one material serves every enemy, gate and telegraph. This avoids material duplication, extra pipelines and
  hitches.
- Limits: no textures or arrays, and a practical maximum of 16 per shader.
- On a **MultiMeshInstance3D**, the value applies to *all* its instances. For per-unit data use
  `INSTANCE_CUSTOM`/`COLOR`.
- If a mesh has several materials, the first material's instance uniform wins unless the names, types and
  `instance_index` match.

### Global uniforms (`global uniform`)
```glsl
global uniform vec3 sun_dir_world;   // must exist in Project Settings > Shader Globals first
```
```gdscript
RenderingServer.global_shader_parameter_set("sun_dir_world", sun_dir)
```
- These are good for values every shader shares: sun direction, wind, warband position (for reveal fog), and a
  global wrapped `sim_time`.
- The variable **must exist in Project Settings before the shader is saved**, or compilation fails. A default
  value in shader code is ignored. Reading them back from script is slow, so treat them as write-only.
- `rendering/limits/global_shader_variables/buffer_size` defaults to 65536. On Compatibility, most mobile
  devices are limited to 1024 slots.
- The recipes use regular uniforms (`sim_time`, `sun_dir_world`) so they compile in any project. Converting
  them to `global uniform` is a two-line change once the globals are registered.

## 5. Varyings and interpolation

```glsl
varying vec3 v_world;          // smooth (perspective-correct), default
varying flat float v_flash;    // no interpolation: per-instance values, IDs
void vertex() { v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_flash = INSTANCE_CUSTOM.y; }
void fragment() { /* read v_world, v_flash */ }
```
- Varyings are written in `vertex()` (or `fragment()` to pass to `light()`). They can't be written in custom
  functions or `light()`.
- Each varying costs interpolation bandwidth. On mobile keep them few and small, and pack scalars together.

## 6. Includes and the preprocessor

```glsl
shader_type spatial;
render_mode unshaded;
#define CROWD_DISSOLVE                  // must come BEFORE the include to affect it (verified in 4.6)
#include "crowd_unit.gdshaderinc"      // relative to this file, or res://...
```
- Only `.gdshaderinc` files can be included. They can include each other (no cycles, max depth 25). Includes can
  contain uniforms, functions, varyings and even `vertex()`/`fragment()`. Our crowd shaders put the whole body in
  the include and keep `shader_type`/`render_mode` in the thin `.gdshader` files.
- Redefining a function is an error. Use include guards (`#ifndef X` / `#define X` / `#endif`) and a name prefix
  (`fw_`).
- `#define`, `#undef`, `#if`, `#ifdef`, `#ifndef`, `#else`, `#elif`, `defined()`. Macros take arguments
  (all required).
- **Built-in defines (4.4+):** `CURRENT_RENDERER`, `RENDERER_COMPATIBILITY` (0), `RENDERER_MOBILE` (1),
  `RENDERER_FORWARD_PLUS` (2).
  ```glsl
  #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
      // cheaper path / GL depth range
  #endif
  ```
- Compile-time `#ifdef` beats a runtime `if` on a uniform for big features, because *all runtime branches are
  still compiled and occupy registers*.

## 7. Functions, types, gotchas

- Types: `bool`, `int`, `uint`, `float`, `vec2-4`, `ivec`, `uvec`, `bvec`, `mat2-4`, `sampler2D`,
  `sampler2DArray`, `sampler3D`, `samplerCube`, and `samplerCubeArray` (not on Compatibility). Integer literals
  need a `u` suffix for uint (`16u`).
- Structs can't be uniforms. Local arrays are allowed, and indexing out of bounds can crash the GPU, so clamp it.
- `discard` works in fragment, light and custom functions, and disables early-Z (see `mobile-performance.md`).
- Derivatives (`fwidth`, `dFdx`) work in custom functions called from `fragment()`. Verified: `fw_fill` compiles.
- Stage built-ins such as `VERTEX`, `UV` and `INSTANCE_CUSTOM` aren't visible inside custom functions (an
  "Unknown identifier" error, verified on 4.6). Pass them as arguments. Globals like `TIME` and `PI` work.
- `texelFetch`, `textureSize`, `textureLod` and `textureGrad` are available, and vertex-stage texture reads work on
  all renderers (VAT relies on this).

## 8. Visual shaders vs code

| | VisualShader | Code |
|---|---|---|
| Good for | artists, quick previews, particle tweaks | everything in this project |
| Diffing / review | poor (binary-ish .tres graphs) | text diffs, comments, includes |
| Reuse | custom nodes (GDScript `VisualShaderNodeCustom`) | `.gdshaderinc` |
| Performance | same compiler, so same cost for the same math | same |

Rule: prototype in VisualShader if it helps, then **convert to code** before committing. Editor trick:
any StandardMaterial3D or ParticleProcessMaterial can be right-clicked and converted to a ShaderMaterial to read
the generated code. This is a great way to learn Godot's conventions.

## 9. Renderer support matrix (shader-relevant)

| Feature | Compatibility | Mobile | Forward+ |
|---|---|---|---|
| Custom `light()` | yes | yes | yes |
| Glow | yes (different implementation) | yes | yes |
| Screen / depth texture | yes | yes (breaks subpass, costly) | yes |
| Decals (Decal node) | 8 per surface, 64 per view | 8 per surface | clustered |
| Omni/spot lights per mesh | 8 each (can be increased) | 8 each, 256 per view | 512 per cluster |
| Particle trails | **no** | yes | yes |
| Particle SDF collision | no | yes | yes |
| Volumetric fog / FogVolume / fog shaders | no | **no** | yes |
| SSAO / SSR / SSIL | SSAO yes, rest no | **no** | yes |
| MSAA 3D | yes (no alpha-to-coverage) | yes | yes |
| HDR color buffer | no (RGBA8/sRGB) | RGB10A2 (limited HDR) unless HDR 2D is on | RGBA16F |
| MultiMesh color/custom precision | **16-bit** | 32-bit | 32-bit |
| `hint_normal_roughness_texture` | no | no | yes |
| Pipeline precompile / ubershaders / shader baker | no (warm up manually) | yes | yes |

## Sources

- Godot docs, Shading language: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shading_language.html
- Godot docs, Spatial shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
- Godot docs, CanvasItem shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html
- Godot docs, Particle shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/particle_shader.html
- Godot docs, Sky shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/sky_shader.html
- Godot docs, Fog shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/fog_shader.html
- Godot docs, Shader preprocessor: https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/shader_preprocessor.html
- Godot docs, Visual shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/visual_shaders.html
- Godot docs, Screen-reading shaders: https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html
- Godot docs, Overview of renderers: https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Godot docs, MultiMesh class: https://docs.godotengine.org/en/stable/classes/class_multimesh.html
- Godot ProjectSettings.xml (global shader buffer size, rollover): https://github.com/godotengine/godot/blob/master/doc/classes/ProjectSettings.xml
