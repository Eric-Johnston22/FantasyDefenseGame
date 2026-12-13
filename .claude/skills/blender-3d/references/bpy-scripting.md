# Blender Python (bpy) automation for the asset pipeline

Scripts in `../scripts/` (copy them into the repo, e.g. `tools/blender/`, and pin them there):

| Script | Purpose |
|---|---|
| `batch_export_gltf.py` | export each `EXPORT/<name>` collection to `<name>.glb` with project settings |
| `validate_assets.py` | naming / transforms / budgets / weights / actions; exit code for CI |
| `vat_bake.py` | bake VAT EXR + JSON + static mesh with VAT index UV |
| `flipbook_pack.py` | pack a rendered frame sequence into a sprite sheet |

None of them has been executed in this repository yet (no Blender on the machine that wrote
them). Run each once on a copy of a real asset and fix any API drift before trusting them in CI.

## 1. Running Blender headless

```bash
# Windows (Git Bash / PowerShell): use the full path or add Blender to PATH
"C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b art-src/blend/units/unit_militia.blend \
    --python tools/blender/validate_assets.py -- --strict

# Loop over every .blend (bash)
for f in art-src/blend/**/*.blend; do
  blender -b "$f" --python tools/blender/validate_assets.py -- || echo "FAILED: $f"
  blender -b "$f" --python tools/blender/batch_export_gltf.py -- --out game/art/models
done
```

- `-b` = background (no UI). Arguments after `--` are ignored by Blender and read by the script
  via `sys.argv[sys.argv.index("--") + 1:]`.
- `--python-exit-code 1` makes Blender return 1 if the script raises an uncaught exception.
- `--factory-startup` ignores user prefs/add-ons — useful for reproducible CI, but then enable any
  needed add-on in the script (`bpy.ops.preferences.addon_enable(module="...")`); the glTF
  exporter is bundled and on by default.
- Inside a script, `bpy.app.background` tells you whether to `sys.exit(code)`.
- Paths: `bpy.path.abspath("//relative")` resolves relative to the `.blend`.

## 2. glTF exporter: parameter names (verified against glTF-Blender-IO main, exporter 5.4.x)

```python
bpy.ops.export_scene.gltf(
    filepath="/abs/path/unit_militia.glb",
    export_format="GLB",                 # GLB | GLTF_SEPARATE | GLTF_EMBEDDED (pref-gated)
    use_selection=True,                  # or use_visible / use_active_collection (+ _with_nested)
    export_extras=True,                  # custom props -> glTF extras
    export_yup=True,
    export_apply=True,                   # apply modifiers
    export_texcoords=True, export_normals=True, export_tangents=False,
    export_vertex_color="MATERIAL",      # MATERIAL | ACTIVE | NAME | NONE
    export_all_vertex_colors=False,
    export_materials="EXPORT",           # EXPORT | PLACEHOLDER | VIEWPORT | NONE
    export_image_format="AUTO",          # AUTO | JPEG | WEBP | NONE
    export_skins=True, export_def_bones=True, export_morph=False,
    export_animations=True,
    export_animation_mode="ACTIONS",     # ACTIONS | ACTIVE_ACTIONS | BROADCAST | NLA_TRACKS | SCENE
    export_merge_animation="ACTION",     # ACTION | NLA_TRACK | NONE
    export_force_sampling=True,
    export_optimize_animation_size=True,
    export_reset_pose_bones=True,
    export_anim_slide_to_zero=True,
    export_frame_range=False,
    export_gpu_instances=False,
    export_draco_mesh_compression_enable=False,
)
```

Older tutorials use `export_colors` (pre-vertex-color rework) and `export_nla_strips` (now a
no-op compatibility property). If a parameter raises `TypeError: ... keyword "x" unrecognized`,
check the installed exporter version (Preferences > Add-ons > glTF 2.0) and the operator's
properties: `bpy.ops.export_scene.gltf.get_rna_type().properties.keys()`.

## 3. Blender API changes that break pipeline scripts

| Version | Change | What to write instead |
|---|---|---|
| 4.0 | Armature bone layers / bone groups removed | `armature.collections` (Bone Collections), `bone.collections` |
| 4.1 | `mesh.use_auto_smooth`, `calc_normals_split()` removed | `mesh.corner_normals` (read-only), *Smooth by Angle* modifier, `shade_auto_smooth` operator |
| 4.2 | Add-ons -> Extensions; legacy add-on module names changed | `bpy.ops.preferences.addon_enable(module="bl_ext.<repo>.<id>")` for extensions |
| 4.2 | Material `blend_method` superseded by `surface_render_method` (EEVEE Next) | glTF alpha mode comes from the node tree anyway |
| 4.4 | Slotted actions: `action.slots`, `animation_data.action_slot`, `action.layers[].strips[].channelbags[]` | assign the slot explicitly when assigning an action |
| 5.0 | `Action.fcurves`, `Action.groups`, `Action.id_root` removed | `bpy_extras.anim_utils.action_get_channelbag_for_slot(action, slot).fcurves` or iterate layers/strips/channelbags |
| 5.0 | Image output settings gained `media_type` (image / multilayer / video) | set `image_settings.media_type = "IMAGE"` before `file_format` (guard with `hasattr`) |

Version-tolerant F-Curve iteration (used in `validate_assets.py`):

```python
def iter_action_fcurves(action):
    layers = getattr(action, "layers", None)          # 4.4+
    if layers is not None and len(layers):
        for layer in layers:
            for strip in layer.strips:
                for bag in getattr(strip, "channelbags", []):
                    yield from bag.fcurves
        return
    yield from getattr(action, "fcurves", [])         # < 4.4 (removed in 5.0)
```

Assigning an action so it actually plays (4.4+):

```python
ad = arm.animation_data or arm.animation_data_create()
ad.action = action
if hasattr(ad, "action_slot") and ad.action_slot is None and len(action.slots):
    ad.action_slot = action.slots[0]
```

## 4. Useful snippets

Evaluated triangle count (modifiers applied, no data change):

```python
dg = bpy.context.evaluated_depsgraph_get()
ev = obj.evaluated_get(dg)
me = ev.to_mesh()
me.calc_loop_triangles()
tris = len(me.loop_triangles)
ev.to_mesh_clear()
```

Fast bulk reads/writes — always use `foreach_get` / `foreach_set` with numpy, never Python loops
over vertices for big meshes:

```python
import numpy as np
co = np.empty(len(me.vertices) * 3, dtype=np.float32)
me.vertices.foreach_get("co", co)
```

Apply transforms on all meshes in a collection (needs objects selectable):

```python
for ob in bpy.data.collections["EXPORT"].all_objects:
    ob.select_set(ob.type in {"MESH", "ARMATURE"})
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
```

Rename Blender duplicates and enforce snake_case:

```python
import re
for ob in bpy.data.objects:
    new = re.sub(r"\.\d{3}$", "", ob.name).replace(" ", "_").lower()
    if new != ob.name and new not in bpy.data.objects:
        ob.name = new
```

Limit weights + normalize for every skinned mesh (crowd units: limit=2):

```python
for ob in bpy.data.objects:
    if ob.type == "MESH" and ob.vertex_groups:
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
        bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
```

Bake AO into the active color attribute (Cycles) for a kit piece:

```python
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 64
scene.render.bake.target = "VERTEX_COLORS"   # "Active Color Attribute" in the UI
bpy.ops.object.bake(type="AO")
```

Mark every clip as fake-user and push to NLA (so ACTIONS export mode sees them):

```python
for act in bpy.data.actions:
    if not act.name.startswith("_"):
        act.use_fake_user = True
```

## 5. Add-on vs script

Small team guidance: keep pipeline logic in plain scripts run headless (easy to diff, CI-able).
Wrap them in an add-on panel (one button per script calling the same functions) only when artists
other than the script author use them daily. Blender 4.2+ extensions need a
`blender_manifest.toml`; a plain `.py` legacy add-on still installs via Preferences.

## 6. CI idea

A pre-commit hook or CI job that runs `validate_assets.py` on changed `.blend` files and
`batch_export_gltf.py` to regenerate `.glb`s, failing on validation errors. Pin the Blender version
used by CI to the team's version (5.2 LTS recommended) and record `bpy.app.version_string` in
export metadata (the VAT JSON already does).

## Sources

- glTF-Blender-IO exporter operator source (parameter names): https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/addons/io_scene_gltf2/__init__.py
- glTF-Blender-IO docs: https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/docs/blender_docs/scene_gltf2.rst
- Blender Python API 5.0 change log: https://docs.blender.org/api/5.0/change_log.html
- Blender 5.x ActionChannelbag API: https://docs.blender.org/api/5.3/bpy.types.ActionChannelbagFCurves.html
- Blender Artists, accessing F-Curves in 5.0: https://blenderartists.org/t/how-to-access-fcurves-in-blender-5-0/1623022/8
- Blender 5.2 Python API release notes: https://developer.blender.org/docs/release_notes/5.2/python_api/
- Blender command line arguments: https://docs.blender.org/manual/en/latest/advanced/command_line/arguments.html
- Blender Python API overview: https://docs.blender.org/api/current/
