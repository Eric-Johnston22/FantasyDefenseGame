# 3D rendering on mobile, camera, import and animation

## 1. Renderers

| | Forward+ | **Mobile** | Compatibility |
|---|---|---|---|
| Backend | Vulkan / D3D12 / Metal (RenderingDevice) | Same as Forward+ | OpenGL 3.3 / ES 3.0 / WebGL 2 |
| Platforms | Desktop | Desktop + mobile | Everything incl. web, old Android, iOS simulator |
| Lights | Clustered (512 per cluster) | 8 omni + 8 spot **per mesh**, 256 each per view | 8 per mesh (configurable) |
| SSAO / SSR / SSIL / SDFGI / VoxelGI | Yes | **No** | SSAO listed as supported in the 4.8 docs; rest no |
| LightmapGI, ReflectionProbe | Yes | Yes | Yes (limited) |
| MSAA | Yes | Yes | 3D yes |
| TAA, FSR2 | Yes | No | No |
| GPUParticles3D | Yes | Yes (trails, SDF collision) | Supported with reduced features (check the renderer table on the docs page) |
| Glow, tonemapping, fog | Yes | Yes | Yes (simpler) |

**Project choice:** use the **Mobile** renderer on every platform, including the PC prototype, so the look
and the costs match. Keep Compatibility as a fallback preset if Vulkan drivers misbehave on target
Android devices (old Mali or Adreno). Since 4.5, the Mobile renderer uses FP16 where the hardware
supports it.

Settings: `rendering/renderer/rendering_method="mobile"` (`.mobile` override defaults to `"mobile"`).

## 2. Portrait runner camera

- Use `Camera3D` with `keep_aspect = KEEP_WIDTH`. In portrait, the horizontal FOV then stays fixed and
  taller phones simply see more lane ahead. With the default `KEEP_HEIGHT`, the lane edges get cropped on
  narrow phones.
- FOV: 50 to 60 degrees with KEEP_WIDTH. Place the camera behind and above the warband, pitched down 35 to
  50 degrees. Keep the near plane at 0.3 or more and the far plane at 80 to 150 m, because a short far
  plane cuts the cost of culling, shadows and fog.
- Rig: `CameraRig (Node3D, follows warband.anchor) > Pivot (pitch) > Camera3D`. Smooth with a framerate-
  independent lerp in `_process`. Add a trauma-based shake for boss hits.

```gdscript
class_name CameraRig
extends Node3D

@export var warband: Warband
@export var offset: Vector3 = Vector3(0.0, 9.0, 11.0)   # behind (+Z) and above
@export var follow_sharpness: float = 6.0
@export var x_follow: float = 0.6                        # follow steering only partly
@export var max_shake: float = 0.35

var trauma: float = 0.0

@onready var _cam: Camera3D = $Pivot/Camera3D


func _ready() -> void:
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = 55.0
	_cam.far = 120.0


func _process(delta: float) -> void:
	var target: Vector3 = warband.anchor + offset
	target.x = warband.anchor.x * x_follow + offset.x
	var k: float = 1.0 - exp(-follow_sharpness * delta)
	global_position = global_position.lerp(target, k)
	look_at(Vector3(global_position.x, warband.anchor.y, warband.anchor.z - 6.0), Vector3.UP)
	trauma = maxf(trauma - delta * 1.5, 0.0)
	var s: float = trauma * trauma * max_shake
	_cam.h_offset = randf_range(-s, s)
	_cam.v_offset = randf_range(-s, s)


func add_trauma(amount: float) -> void:
	trauma = minf(trauma + amount, 1.0)
```

(`h_offset` / `v_offset` shift the camera without changing the rig, which is ideal for shake.)

## 3. Lights and shadows on mobile

- Use **one `DirectionalLight3D`** (sun) and bake or fake everything else. Omni and spot lights are
  expensive per mesh on Mobile, so only use a few short-range ones for spells, with shadows off.
- Directional shadow settings for a runner:
  - `directional_shadow_mode = SHADOW_ORTHOGONAL` or `SHADOW_PARALLEL_2_SPLITS`
  - `directional_shadow_max_distance` about 30 to 50 m
  - `rendering/lights_and_shadows/directional_shadow/size` (with a `.mobile` override) at 2048, or 1024
    on the low tier
  - `directional_shadow/soft_shadow_filter_quality.mobile` set to **Hard** or **Soft Very Low**
  - `shadow_blur` 0 to 1, with the normal and bias settings tuned to avoid acne on low-poly models
- Crowd units with `cast_shadow = OFF`: use a blob shadow (a dark quad in the unit mesh, alpha-scissor or
  multiply) or darken the ground under the formation with a single projected `Decal`.
- For static environment, consider **LightmapGI**, baked from the editor (supported on Mobile). It gives
  nice AO and bounce light for the price of a texture.
- Set `rendering/lights_and_shadows/use_physical_light_units` only if you know what you're doing. Leave it
  off for stylized art.

## 4. WorldEnvironment

- `Environment`: use a `Sky` with `ProceduralSkyMaterial` (cheap) or a plain color background. Set ambient
  light to the sky or a color, use the `ACES` or `AgX` tonemapper (4.6 exposes `agx_white` /
  `agx_contrast`), and a little glow (4.6+ blends glow before tonemapping by default). Use **depth fog**
  to hide the far plane and to separate the lane from the background.
- Avoid on mobile: SSAO, SSR, SSIL, SDFGI and volumetric fog, which don't exist on the Mobile renderer
  anyway. Avoid adjustments with heavy LUTs on the low tier.
- One `WorldEnvironment` per level scene. Realm mood (Elven forest vs Undead marsh) is mostly environment
  plus palette, so make one `.tres` environment per realm.

## 5. Particles

| | GPUParticles3D | CPUParticles3D |
|---|---|---|
| Simulated on | GPU (compute / transform feedback) | CPU, uploaded as a MultiMesh |
| Mobile renderer | Good. Trails and attractors work. | Fine for small counts |
| Compatibility renderer | Supported, with fewer features | Most reliable choice |
| First use | **Shader compile hitch.** Pre-warm on a loading screen. | No compile hitch beyond the material |
| Use for | Spell AoE, sparks, hit bursts, ambient leaves | Low-end fallback, deterministic small effects |

- There's a one-click **Convert to CPUParticles3D** in the editor if a device misbehaves.
- Mobile cost is mostly **overdraw**. Use small, opaque or alpha-scissor billboards, an `amount` under 64
  per emitter, and a short lifetime. Turn on `one_shot`, and **pool** the emitters (call `restart()`).
- 4.8 adds `Trail3D` for sword swings and projectile trails, an alternative to particle trails.

## 6. Materials and shaders

- `StandardMaterial3D` is fine. Cheaper settings: `shading_mode = UNSHADED` for VFX, `specular_mode =
  DISABLED` for stylized units, `diffuse_mode = LAMBERT`. Avoid `transparency = ALPHA` where
  `ALPHA_SCISSOR` or `ALPHA_HASH` will do.
- Share materials: identical materials batch better and compile once. Use a palette texture atlas for all
  low-poly units (1 material, UVs into colour swatches). This is the classic low-poly trick and works
  well with MultiMesh tinting.
- **Shader pre-compilation:** the first time a material or particle appears, the GPU pipeline compiles and
  causes a hitch. Godot 4.4+ ubershaders and pipeline pre-compilation reduce this, but still show every
  VFX and material once (off-screen or behind the loading screen) before gameplay.
- Texture import: for mobile, enable `rendering/textures/vram_compression/import_etc2_astc`. 4.8 adds
  ASTC 6x6 and automatic quality selection, plus texture mip streaming with a memory budget. Keep
  textures at 512 px or less for units.

## 7. LOD, occlusion, culling

- **Mesh LOD**: generated automatically on import (`meshes/generate_lods`). Selection uses
  `lod_bias` and the screen-space threshold (`rendering/mesh_lod/lod_change/threshold_pixels`).
- **Visibility ranges (HLOD)**: `visibility_range_begin/end` plus fade modes on `GeometryInstance3D`, to
  swap detailed props for merged far versions.
- **Occlusion culling**: `rendering/occlusion_culling/use_occlusion_culling` plus `OcclusionInstance3D`
  (bake). It helps in the Dwarven mines and canyons, and does little on an open lane. It costs CPU, so
  measure first.
- Frustum culling is automatic per node, and per MultiMesh as one AABB.
- Lane streaming: the level is a sequence of segment scenes. Instance the next segment ahead (threaded
  load) and free (or pool) the one behind the camera. Keep about 3 segments alive.

## 8. Importing from Blender (glTF)

- Export **`.glb`** (binary glTF 2.0) from Blender into `res://art/...`. Godot can also import `.blend`
  directly by calling Blender in the background, but `.glb` is more reproducible for a team and CI.
- Blender export: +Y up (default), apply modifiers, include custom properties if you need them, and
  disable cameras and lights unless they're wanted. Keep scale at 1 unit = 1 m.
- **Import dock / Advanced Import Settings** (double-click the `.glb`):
  - Root type, scale, `meshes/generate_lods`, `meshes/create_shadow_meshes`, light baking mode.
  - Per mesh: save to file (`.res`), which is needed if a `UnitDef.mesh` should reference a mesh resource
    directly for the MultiMesh.
  - Per animation: loop mode, save to file, and slicing of one long take into clips.
  - Materials: extract to `.tres` files so you can edit them and they survive re-import.
- **Name suffixes** in Blender object names (from the importer, written with a hyphen in Blender):
  `-col` (mesh plus a trimesh static collider), `-convcol`, `-colonly` / `-convcolonly` (collider only),
  `-noimp` (skip), `-navmesh`, `-rigid`, `-vehicle`, `-wheel`. Animation names ending in `-loop` or
  `-cycle` are imported looping.
- **Import scripts** for repeatable fixes (set in the import dock under *Import Script*):

```gdscript
@tool
extends EditorScenePostImport
## Post-import: force unshaded-friendly settings and strip lights for unit models.

func _post_import(scene: Node) -> Object:
	_process_node(scene)
	return scene  # must return the (possibly modified) root


func _process_node(n: Node) -> void:
	if n is Light3D or n is Camera3D:
		n.get_parent().remove_child(n)
		n.queue_free()
		return
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c: Node in n.get_children():
		_process_node(c)
```

- `EditorScenePostImportPlugin` (via an editor plugin) can hook every import project-wide.
- Unit meshes for the MultiMesh: **one mesh, one surface, one material** (a palette atlas), 300 to 800
  triangles, origin at the feet, facing -Z (or compensate with yaw).

## 9. Animation

- **AnimationPlayer**: keyframes any property (transforms, materials, method calls, audio). Use it for
  gates (idle rune glow, shatter), UI juice and boss cutscenes. Animations live in an
  **AnimationLibrary** and are imported from glTF automatically.
- **AnimationTree**: blending state machines and blend spaces driving an AnimationPlayer. Use it for the
  hero and bosses (idle/run/attack/cast/hit/death). Drive it with
  `anim_tree.set(&"parameters/conditions/attack", true)` or
  `(anim_tree.get(&"parameters/playback") as AnimationNodeStateMachinePlayback).travel(&"cast")`.
  `AnimationMixer` is the shared base class for both (4.2+).
- **Tweens** (`create_tween()`) for code-driven juice (scale pops, number counters). 4.7 adds
  `Tween.tween_await(signal)`.
- **Skeleton cost:** each `Skeleton3D` with skinning costs CPU pose evaluation plus GPU skinning per
  instance, and skinned meshes don't batch. Budget: hero plus up to about 10 skeletal bosses and elites on
  screen. Crowd units use shader animation (see `crowds-multimesh.md`). Reduce cost with fewer bones
  (under 30 for enemies), `AnimationTree`/`AnimationPlayer` `callback_mode_process = PHYSICS` or a lower
  update rate for distant characters, and by disabling `AnimationTree.active` off-screen (use
  `VisibleOnScreenNotifier3D`).
- 4.6 adds a new IK framework (`IKModifier3D`: `TwoBoneIK3D`, `FABRIK3D`, `CCDIK3D`, …) on top of
  `SkeletonModifier3D`, useful for boss heads tracking the warband (Hydra). 4.8 adds `BoneSpaceAdjuster3D`
  and Makima interpolation.
- Root motion is usually not wanted for runner units. Keep animations in place.

## Sources

- https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- https://docs.godotengine.org/en/stable/classes/class_camera3d.html
- https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html (KEEP_WIDTH for portrait)
- https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html
- https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html
- https://docs.godotengine.org/en/stable/tutorials/3d/particles/index.html
- https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html
- https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html
- https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html
- https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html
- https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html
- https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html
- https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/node_type_customization.html
- https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html
- https://docs.godotengine.org/en/stable/tutorials/animation/introduction.html
- https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html
- https://godotengine.org/releases/4.5/ (Mobile F16)
- https://godotengine.org/releases/4.6/ (glow, AgX, IK)
- https://godotengine.org/releases/4.8/ (texture streaming, ASTC, Trail3D)
