# Exporting from Blender to Godot 4 (glTF 2.0)

Verified against the Godot **4.8** documentation (stable, Dec 2026) and the glTF-Blender-IO
exporter documentation/source. Re-check suffix lists and option names after engine upgrades.

## 1. Format choice

| Option | Use when | Notes |
|---|---|---|
| **.glb** (glTF binary) | default for this project | one file, smallest, textures embedded (or none) |
| .gltf + .bin + textures | you want text diffs or separate texture files | all files must travel together |
| .blend direct import | quick iteration by a solo dev with Blender on every machine | see §6 |
| FBX | avoid | Godot 4.3+ uses ufbx; no advantage over glTF from Blender |
| OBJ | static throwaway meshes only | no skin, no animation |

## 2. Axes, scale, transforms

- Blender is Z-up, glTF and Godot are Y-up. Exporter **+Y Up** (default on) converts
  (x, y, z) -> (x, z, -y). Blender **-Y** (the direction a model faces in Front view) becomes glTF
  **+Z**, the glTF/Godot "model front". Godot's `look_at()` and cameras use **-Z** forward; use
  `look_at(target, Vector3.UP, true)` (use_model_front) or rotate a wrapper node 180°.
- 1 Blender unit = 1 m = 1 Godot unit; Unit Scale 1.0. Never compensate scale in Godot except as a
  last resort (Import dock: *Root Scale* / *Apply Root Scale*).
- **Apply all transforms** on meshes and armatures (Ctrl+A). Unapplied object scale on an armature
  leaks into every bone track and is the #1 cause of "animations look wrong in Godot".
- Pivots: characters at the feet, props at base center, lane tiles at entry-edge center.
- Godot's import option *Apply Root Scale* bakes root scale into meshes/animations; leave scale 1.

## 3. Exporter settings (UI path File > Export > glTF 2.0) and Python names

| UI | Python (`bpy.ops.export_scene.gltf`) | This project |
|---|---|---|
| Format | `export_format='GLB'` (`GLTF_SEPARATE`; `GLTF_EMBEDDED` only if enabled in prefs) | GLB |
| Include > Limit to Selected / Visible / Active Collection | `use_selection`, `use_visible`, `use_active_collection` | selection per export collection |
| Include > Custom Properties | `export_extras=True` | on (glTF extras -> Godot metadata) |
| Transform > +Y Up | `export_yup=True` | on |
| Mesh > Apply Modifiers | `export_apply=True` | on |
| Mesh > UVs / Normals / Tangents | `export_texcoords`, `export_normals`, `export_tangents` | on / on / off (unless normal maps) |
| Mesh > Vertex Color | `export_vertex_color='MATERIAL'` (`ACTIVE`, `NAME`, `NONE`); `export_all_vertex_colors` | MATERIAL; ACTIVE for mask colors |
| Mesh > Attributes (custom `_`-prefixed) | `export_attributes` | off |
| Material | `export_materials='EXPORT'` (`PLACEHOLDER`, `VIEWPORT`, `NONE`) | EXPORT (or PLACEHOLDER + Godot material) |
| Images | `export_image_format='AUTO'` (`JPEG`, `WEBP`, `NONE`) | AUTO, or NONE when Godot assigns the palette |
| Shape Keys | `export_morph` | off unless used |
| Skinning | `export_skins` | on for skeletal |
| Armature > Export Deformation Bones Only | `export_def_bones=True` | on |
| Armature > Use Rest Position | `export_rest_position_armature` | on (default) |
| Armature > Flatten Bone Hierarchy | `export_hierarchy_flatten_bones` | off (only for undecomposable matrices) |
| Animation | `export_animations` | on for skeletal / off for static and VAT meshes |
| Animation mode | `export_animation_mode='ACTIONS'` (`ACTIVE_ACTIONS`, `BROADCAST`, `NLA_TRACKS`, `SCENE`) | ACTIONS |
| Merge animation | `export_merge_animation='ACTION'` (`NLA_TRACK`, `NONE`) | ACTION |
| Sampling | `export_force_sampling=True` | on |
| Optimize Animation Size | `export_optimize_animation_size=True` | on |
| Reset pose bones between actions | `export_reset_pose_bones=True` | on |
| Limit to Playback Range | `export_frame_range` | off (use per-action manual ranges) |
| Set all glTF Animation starting at 0 | `export_anim_slide_to_zero` | on if clips don't start at frame 0 |
| GPU Instances | `export_gpu_instances` | off |
| Shared accessors | `export_shared_accessors` | optional (smaller files with many materials) |
| Lighting mode | `export_import_convert_lighting_mode` | irrelevant (no lights exported) |
| Draco compression | `export_draco_mesh_compression_enable` | **off** — check Godot support before using compression |

Blender 4.2+ **Collection Exporters**: in a collection's properties you can add a glTF exporter
with stored settings and a file path, then *File > Export All Collections*. Good for artists who
prefer UI over scripts; `scripts/batch_export_gltf.py` gives the same result headless.

## 4. Godot import name suffixes (Godot 4.8 docs)

Suffixes work with `-`, `_` or `$` as separator and are case-insensitive. Put them on **object
names** (nodes) or **material/animation names** as listed. Note that Blender appends `.001` on
duplicate names — rename so the suffix stays at the end.

| Suffix | Applies to | Effect |
|---|---|---|
| `-noimp` | any node or animation | removed on import (same as Skip Import) |
| `-col` | mesh | keeps mesh, adds a child static collision using its triangles (concave) |
| `-convcol` | mesh | keeps mesh, adds a convex collision shape |
| `-colonly` | mesh | mesh removed, replaced by StaticBody3D with concave shape |
| `-convcolonly` | mesh | mesh removed, StaticBody3D with convex decomposition |
| `-occ` | mesh | keeps mesh, adds an Occluder3D from it |
| `-occonly` | mesh | converts to Occluder3D only |
| `-navmesh` | mesh | converted to a navigation mesh, original removed |
| `-rigid` | mesh | imported as RigidBody3D |
| `-vehicle`, `-wheel` | mesh | VehicleBody3D / VehicleWheel3D |
| `loop`, `cycle` (start or end of name) | animation | imported with looping enabled; hyphen optional |
| `-alpha` | material | alpha transparency mode |
| `-vcol` | material | vertex color as albedo (+ sRGB vertex color) |

Project settings: `nodes/use_node_type_suffixes = false` disables the node-type ones (`-noimp`
still works); `nodes/use_name_suffixes = false` disables suffix parsing (glTF importer may still
honor `loop`). Collada-only empty-to-shape mapping does not apply to glTF.

Use cases here: lane walls/blockers as `*-colonly` boxes; chests/runestones as `*-convcolonly`;
reference and helper objects `*-noimp`; loop clips `*_loop`.

Open question to verify per Godot version: whether the `loop` token is stripped from the imported
animation name. Reference clips by exact names in an exported constants file, or normalize names
in a post-import script (below) so code never depends on it.

## 5. Godot import configuration (per file or preset)

Import dock / Advanced Import Settings for `.glb`:
- Root Type `Node3D`; Apply Root Scale on (scale should be 1 anyway).
- Meshes: *Ensure Tangents* off unless normal maps (saves memory); *Generate LODs* on for heroes,
  bosses, props, kit pieces; off for VAT meshes; *Create Shadow Meshes* on; *Light Baking*
  Disabled/Dynamic for moving lane pieces.
- Skins: *Use Named Skins* on.
- Animation: Import on; FPS 30 (match Blender); Trimming on; Remove Immutable Tracks on.
- Animation-only files: import mode *Animation Library* to share clips across characters.
- Retarget (humanoid heroes): BoneMap + SkeletonProfileHumanoid, Rest Fixer options; see
  `rigging-animation.md`.
- Save import settings as **presets** ("unit_vat_mesh", "skeletal_hero", "prop_static") and set
  them as defaults for `.glb` in Project Settings > Import Defaults where possible.

Post-import script (Import dock > Import Script > Path). Runs after every reimport:

```gdscript
# res://tools/import/post_import_palette.gd
@tool
extends EditorScenePostImport

const SHARED_MATERIAL := preload("res://art/materials/m_palette.tres")

func _post_import(scene: Node) -> Object:
	_process(scene)
	return scene  # must return the scene

func _process(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mi.mesh.surface_set_material(i, SHARED_MATERIAL)  # one shared material for batching
	elif node is AnimationPlayer:
		var ap := node as AnimationPlayer
		for lib_name in ap.get_animation_library_list():
			var lib := ap.get_animation_library(lib_name)
			for anim_name in lib.get_animation_list():
				var anim := lib.get_animation(anim_name)
				var n := String(anim_name).to_lower()
				var loops := n.ends_with("loop") or n.ends_with("cycle")
				anim.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	for child in node.get_children():
		_process(child)
```

Glance-check: re-saving a material over the imported one is persisted because the post-import
script modifies the scene before Godot saves the imported resource. Prefer Advanced Import
Settings' external material mapping if you want zero code.

## 6. Direct `.blend` import (alternative)

- Godot calls Blender in the background to export glTF, then runs its glTF importer.
- Requires Blender 3.0+ (3.5+ recommended); set **Editor Settings > FileSystem > Import > Blender
  > Blender Path** (often auto-detected). Use official blender.org builds, not distro/Flatpak.
- Pros: save in Blender, alt-tab, done; no exported copies in version control.
- Cons: every teammate and any CI/export machine needs a matching Blender; not available in the
  Android/web editors; less control than a scripted export; slower imports for big files; a
  community report (Godot 4.6.x + Blender 5.x) of `.blend` imports failing until Blender was
  reinstalled.
- Disable with Project Settings > FileSystem > Import > Blender > Enabled = false if `.blend` files
  live in the project tree but you export glTF.
- Blender-specific import options exist (visible only, active collection only, apply modifiers,
  skins 4 influences, export deform bones only, unpack materials, always sample animation).

Recommendation: export `.glb` (scripted) for this project; keep `.blend` sources outside the Godot
project (or in a folder with an empty `.gdignore` file so Godot skips it).

## 7. File organization

The Godot-side layout is canonical in the godot-engine skill (`.claude/skills/godot-engine/SKILL.md`,
"Folder layout"). Blender sources sit next to the Godot project, outside `res://`:

```
art-src/                               (sibling of the Godot project; never inside res://)
  blend/{units,heroes,bosses,env,props,vfx,anim}/*.blend
  textures/palette_*.png               (masters)
tools/blender/*.py                     (copies of this skill's scripts, pinned per project)
<godot project>/                       (res://)
  art/models/{units,heroes,bosses,env,props,vfx}/*.glb (+ .import files committed)
  art/vat/<unit>_vat.exr, <unit>_vat.json, <unit>_vat.glb
  art/materials/m_palette.tres
  art/textures/palette_*.png
  shaders/vat_crowd.gdshader, fw_common.gdshaderinc   (from the game-shaders skill)
  tools/import/post_import_*.gd
```

- One `.blend` per asset (or per kit); asset name = file name = export collection name = `.glb` name.
- Commit `.import` files (they hold import settings); don't commit `.godot/`.
- Large binaries (`.blend`, `.exr`, `.glb`): use Git LFS.

## 8. Round-trip test (do once per asset type)

1. Export, open Godot, open the `.glb` (double-click shows the Advanced Import dialog).
2. Check scale against a 1 m cube, facing direction, feet on y = 0.
3. Play each animation; loops loop; check that no clip moves the root.
4. Check material count (1), mesh vertex count (Inspector > Mesh) vs Blender's estimate.
5. Drop into the greybox lane and check readability from the game camera on a phone.

## Sources

- Godot 4.8, node type customization (import suffixes): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/node_type_customization.html
- Godot 4.8, available 3D formats (.blend import, glTF/glb, FBX/ufbx): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html
- Godot 4.8, import configuration (presets, post-import scripts, Blender options): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html
- Godot 4.8, retargeting 3D skeletons: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html
- glTF-Blender-IO docs: https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/docs/blender_docs/scene_gltf2.rst
- glTF-Blender-IO operator source (parameter names): https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/addons/io_scene_gltf2/__init__.py
- Godot forum report, .blend import with Blender 5.x: https://forum.godotengine.org/t/cannot-import-any-blend-files-using-anything-but-blender-3-6/136537
- Godot project organization (.gdignore): https://docs.godotengine.org/en/stable/tutorials/best_practices/project_organization.html
- glTF 2.0 spec (coordinate system, +Z front): https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html
