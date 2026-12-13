"""
batch_export_gltf.py — export every child collection of an `EXPORT` collection to its own .glb.

Convention (see SKILL.md):
    Scene
    └── EXPORT                  <- root collection (name configurable with --root)
        ├── unit_militia        -> <out>/unit_militia.glb
        └── unit_militia_LOD1   -> <out>/unit_militia_LOD1.glb
Objects outside EXPORT (blockout, references, cameras, lights) are never exported.

Usage (headless, from a shell):
    blender -b art-src/blend/units/unit_militia.blend --python batch_export_gltf.py -- \
        --out game/art/models/units

    Options after the `--`:
      --out DIR          output folder (required). Created if missing.
      --root NAME        root collection name (default: EXPORT)
      --only NAME ...    export only these collection names
      --images MODE      AUTO | JPEG | WEBP | NONE   (default AUTO; use NONE when Godot assigns
                         the shared palette material so the PNG isn't duplicated in every .glb)
      --vertex-color M   MATERIAL | ACTIVE | NAME | NONE (default MATERIAL)
      --dry-run          print what would be exported, write nothing

Per-collection overrides (Collection Properties > Custom Properties):
    gltf_animations : int 0/1  force animations off/on (default: on if the collection holds an
                      armature that has actions, else off)
    gltf_subdir     : str      sub-folder below --out

Also usable from Blender's Text Editor: set ARGS_FALLBACK below and press Run Script.

Written for Blender 4.2+ / 5.x and the bundled glTF exporter (parameter names checked against
glTF-Blender-IO main, exporter 5.4.x). Not yet run in this project — test on a copy first.
"""

import argparse
import os
import sys

import bpy

ARGS_FALLBACK = ["--out", "//exports"]  # used when run inside Blender without `--` args


# --------------------------------------------------------------------------------------------
# Argument parsing
# --------------------------------------------------------------------------------------------
def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ARGS_FALLBACK
    p = argparse.ArgumentParser(description="Batch glTF export of EXPORT/* collections")
    p.add_argument("--out", required=True)
    p.add_argument("--root", default="EXPORT")
    p.add_argument("--only", nargs="*", default=None)
    p.add_argument("--images", default="AUTO", choices=["AUTO", "JPEG", "WEBP", "NONE"])
    p.add_argument("--vertex-color", default="MATERIAL",
                   choices=["MATERIAL", "ACTIVE", "NAME", "NONE"])
    p.add_argument("--dry-run", action="store_true")
    return p.parse_args(argv)


# --------------------------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------------------------
def find_layer_collection(layer_coll, name):
    """Depth-first search for the LayerCollection wrapping collection `name`."""
    if layer_coll.collection.name == name:
        return layer_coll
    for child in layer_coll.children:
        found = find_layer_collection(child, name)
        if found:
            return found
    return None


def ensure_object_mode():
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")


def collection_has_animation(coll):
    for ob in coll.all_objects:
        if ob.type == "ARMATURE":
            ad = ob.animation_data
            if ad and (ad.action or len(ad.nla_tracks)):
                return True
            # Actions with fake user that target armatures also count.
            if any(a.use_fake_user for a in bpy.data.actions):
                return True
    return False


class VisibilityGuard:
    """Make the collection's objects selectable for export, restore state afterwards."""

    def __init__(self, view_layer, coll):
        self.view_layer = view_layer
        self.coll = coll
        self.saved_objs = []
        self.saved_lc = None

    def __enter__(self):
        lc = find_layer_collection(self.view_layer.layer_collection, self.coll.name)
        if lc is None:
            raise RuntimeError(f"Collection '{self.coll.name}' is not in view layer "
                               f"'{self.view_layer.name}'")
        self.saved_lc = (lc, lc.exclude, lc.hide_viewport)
        lc.exclude = False
        lc.hide_viewport = False
        for ob in self.coll.all_objects:
            self.saved_objs.append((ob, ob.hide_get(), ob.hide_viewport, ob.hide_select))
            ob.hide_viewport = False
            ob.hide_select = False
            ob.hide_set(False)
        return self

    def __exit__(self, *exc):
        for ob, hidden, hide_vp, hide_sel in self.saved_objs:
            ob.hide_viewport = hide_vp
            ob.hide_select = hide_sel
            ob.hide_set(hidden)
        lc, exclude, hide_vp = self.saved_lc
        lc.exclude = exclude
        lc.hide_viewport = hide_vp
        return False


def select_only(view_layer, objects):
    for ob in view_layer.objects:
        ob.select_set(False)
    for ob in objects:
        ob.select_set(True)
    if objects:
        view_layer.objects.active = objects[0]


def export_collection(coll, out_dir, args):
    want_anim = coll.get("gltf_animations")
    want_anim = bool(want_anim) if want_anim is not None else collection_has_animation(coll)
    subdir = coll.get("gltf_subdir", "")
    target_dir = os.path.join(out_dir, subdir)
    filepath = os.path.join(target_dir, coll.name + ".glb")

    objects = [ob for ob in coll.all_objects]
    if not objects:
        print(f"  [skip] {coll.name}: empty")
        return None

    print(f"  [export] {coll.name} -> {filepath}  ({len(objects)} objects, "
          f"animations={'on' if want_anim else 'off'})")
    if args.dry_run:
        return filepath

    os.makedirs(target_dir, exist_ok=True)
    view_layer = bpy.context.view_layer
    with VisibilityGuard(view_layer, coll):
        select_only(view_layer, objects)
        bpy.ops.export_scene.gltf(
            filepath=filepath,
            export_format="GLB",
            use_selection=True,
            export_extras=True,               # custom properties -> glTF extras -> Godot metadata
            export_yup=True,
            export_apply=True,                # evaluated mesh (modifiers applied)
            export_texcoords=True,
            export_normals=True,
            export_tangents=False,            # no normal maps in the palette style
            export_vertex_color=args.vertex_color,
            export_materials="EXPORT",
            export_image_format=args.images,
            export_skins=True,
            export_def_bones=True,            # deform bones only (Rigify-safe)
            export_morph=False,
            export_animations=want_anim,
            export_animation_mode="ACTIONS",
            export_merge_animation="ACTION",
            export_force_sampling=True,
            export_optimize_animation_size=True,
            export_reset_pose_bones=True,
            export_anim_slide_to_zero=True,
            export_gpu_instances=False,
            export_draco_mesh_compression_enable=False,
        )
    return filepath


# --------------------------------------------------------------------------------------------
# Main
# --------------------------------------------------------------------------------------------
def main():
    args = parse_args()
    out_dir = bpy.path.abspath(args.out)

    root = bpy.data.collections.get(args.root)
    if root is None:
        print(f"ERROR: no collection named '{args.root}' in {bpy.data.filepath}")
        if bpy.app.background:
            sys.exit(2)
        return

    ensure_object_mode()
    targets = [c for c in root.children if not args.only or c.name in args.only]
    print(f"Exporting {len(targets)} collection(s) from {bpy.data.filepath or '<unsaved>'}")

    written, failed = [], []
    for coll in targets:
        try:
            path = export_collection(coll, out_dir, args)
            if path:
                written.append(path)
        except Exception as exc:  # keep going, report at the end
            print(f"  [FAIL] {coll.name}: {exc}")
            failed.append(coll.name)

    print(f"Done: {len(written)} written, {len(failed)} failed")
    if failed and bpy.app.background:
        sys.exit(1)


if __name__ == "__main__":
    main()
