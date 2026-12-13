"""
vat_bake.py — bake armature animation of one mesh into a Vertex Animation Texture (VAT) for
Godot 4 MultiMesh crowds. Dependency-free alternative to the OpenVAT extension.

Outputs in --out:
    <name>_vat.exr          RGBA half-float. Texel (x, y):  x = v % width,
                            y = frame * rows_per_frame + v // width   (row 0 = top of image)
                            RGB = vertex position, object space, Godot/glTF axes (Y up).
    <name>_vat_normal.exr   (with --normals) same layout, RGB = object-space normal.
    <name>_vat.json         width, rows_per_frame, frame_count, fps, vertex_count, bounds, clips.
    <name>_vat.glb          static mesh (rest pose, no skin/animation) with UV2.x = (index + 0.5) / vertex_count.

Matches game-shaders/shaders/vat_crowd.gdshader (canonical contract, see its header comment):
    INSTANCE_CUSTOM = (clip start_frame, clip frame_count, phase or start stamp, +fps loop / -fps once)
    The shader needs texture width == vertex count (one row per frame); this script enforces it.

Usage:
    blender -b art-src/blend/units/unit_militia.blend --python vat_bake.py -- \
        --mesh unit_militia --armature rig_humanoid_small \
        --clips idle_loop run_loop attack_a hit die \
        --fps 30 --out <godot_project>/art/vat [--normals] [--max-width 2048] [--name unit_militia]

    --clips omitted -> every Action with a fake user whose name doesn't start with "_".
    Loop clips (name ends with "loop"/"cycle") drop their last sample, assuming the last frame
    equals the first (Cyclic Animation). One-shot clips include the end frame.

Requirements on the .blend:
    * the mesh is deformed by an Armature modifier pointing at --armature;
    * no modifier changes vertex count (apply Mirror etc. BEFORE baking): evaluated vertex count
      must equal the base mesh vertex count, because UV2 stores base vertex indices;
    * the mesh has its atlas UV as the first UV map; this script adds "VAT_index" as the second;
    * each clip is an Action on the armature with a sensible frame range (Manual Frame Range).

Written for Blender 4.2+ / 5.x (handles slotted actions from 4.4+). Not yet run in this project:
test on a copy and verify the round trip in Godot (see the reference doc's validation section).
"""

import argparse
import json
import math
import os
import sys

import bpy
import numpy as np

VAT_UV_NAME = "VAT_index"


# ------------------------------------------------------------------------------------------
def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser(description="Bake a VAT for Godot MultiMesh crowds")
    p.add_argument("--mesh", required=True, help="mesh object name")
    p.add_argument("--armature", required=True, help="armature object name")
    p.add_argument("--clips", nargs="*", default=None, help="action names, in order")
    p.add_argument("--fps", type=float, default=30.0, help="sampling rate of the bake")
    p.add_argument("--out", required=True, help="output folder")
    p.add_argument("--name", default=None, help="output base name (default: mesh name)")
    p.add_argument("--max-width", type=int, default=2048, help="max texture width in texels")
    p.add_argument("--normals", action="store_true", help="also bake a normal texture")
    p.add_argument("--no-mesh-export", action="store_true", help="skip writing the .glb")
    return p.parse_args(argv)


# ------------------------------------------------------------------------------------------
# Action assignment that works with legacy and slotted actions
# ------------------------------------------------------------------------------------------
def assign_action(obj, action):
    ad = obj.animation_data or obj.animation_data_create()
    ad.action = action
    if hasattr(ad, "action_slot") and hasattr(action, "slots") and len(action.slots):
        if ad.action_slot is None:
            # pick the first slot meant for objects (Blender 4.4+: target_id_type; older: id_root)
            for slot in action.slots:
                kind = getattr(slot, "target_id_type", getattr(slot, "id_root", "OBJECT"))
                if kind in ("OBJECT", "UNSPECIFIED"):
                    ad.action_slot = slot
                    break


def clip_samples(action, scene_fps, bake_fps, looping):
    """Return the list of (scene) frame times to sample for this action."""
    start, end = action.frame_range  # honours Manual Frame Range when set
    duration_s = (end - start) / scene_fps
    n = max(1, int(round(duration_s * bake_fps)))
    count = n if looping else n + 1
    step = (end - start) / n if n else 0.0
    return [start + i * step for i in range(count)]


# ------------------------------------------------------------------------------------------
def read_evaluated(mesh_obj, depsgraph, want_normals):
    ev = mesh_obj.evaluated_get(depsgraph)
    me = ev.to_mesh()
    try:
        n = len(me.vertices)
        co = np.empty(n * 3, dtype=np.float32)
        me.vertices.foreach_get("co", co)
        nr = None
        if want_normals:
            nr = np.empty(n * 3, dtype=np.float32)
            me.vertices.foreach_get("normal", nr)
        return co.reshape(n, 3), (nr.reshape(n, 3) if nr is not None else None)
    finally:
        ev.to_mesh_clear()


def to_godot_axes(v):
    """Blender (x, y, z) Z-up -> glTF/Godot (x, z, -y) Y-up, matching the glTF exporter."""
    return np.stack([v[:, 0], v[:, 2], -v[:, 1]], axis=1)


def save_exr(name, rgba_top_down, filepath, scene):
    """Save an (H, W, 4) float array as half-float EXR with row 0 at the top of the file."""
    h, w, _ = rgba_top_down.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=True, float_buffer=True)
    try:
        img.colorspace_settings.name = "Non-Color"
    except TypeError:
        pass  # colorspace naming differs in some OCIO configs; data is still linear float
    # Blender stores pixels bottom-up: flip so the file's top row is our row 0.
    img.pixels.foreach_set(np.ascontiguousarray(rgba_top_down[::-1]).ravel())

    settings = scene.render.image_settings
    saved = {k: getattr(settings, k) for k in ("file_format", "color_mode", "color_depth",
                                                "exr_codec") if hasattr(settings, k)}
    saved_media = getattr(settings, "media_type", None)
    try:
        if hasattr(settings, "media_type"):  # Blender 5.0+
            settings.media_type = "IMAGE"
        settings.file_format = "OPEN_EXR"
        settings.color_mode = "RGBA"
        settings.color_depth = "16"          # half float
        settings.exr_codec = "ZIP"           # lossless
        img.save_render(filepath, scene=scene)
    finally:
        for k, v in saved.items():
            try:
                setattr(settings, k, v)
            except (TypeError, AttributeError):
                pass
        if saved_media is not None:
            settings.media_type = saved_media
        bpy.data.images.remove(img)

    # Self-check: reload and compare a few texels (catches colour-management surprises).
    chk = bpy.data.images.load(filepath, check_existing=False)
    try:
        px = np.empty(w * h * 4, dtype=np.float32)
        chk.pixels.foreach_get(px)
        px = px.reshape(h, w, 4)[::-1]
        err = float(np.max(np.abs(px[:, :, :3] - rgba_top_down[:, :, :3])))
        scale = float(np.max(np.abs(rgba_top_down[:, :, :3]))) or 1.0
        if err > 0.002 * max(scale, 1.0):
            print(f"WARNING: {os.path.basename(filepath)} round-trip error {err:.5f} — check "
                  f"colour management / EXR settings")
        else:
            print(f"  verified {os.path.basename(filepath)} (max error {err:.5f})")
    finally:
        bpy.data.images.remove(chk)


def add_vat_uv(mesh_obj, vertex_count):
    me = mesh_obj.data
    if not me.uv_layers:
        raise RuntimeError("mesh has no UV map; the atlas UV must be UV map 0")
    uvl = me.uv_layers.get(VAT_UV_NAME)
    if uvl is None:
        if len(me.uv_layers) != 1:
            raise RuntimeError(f"expected exactly 1 UV map before baking, found {len(me.uv_layers)}")
        uvl = me.uv_layers.new(name=VAT_UV_NAME, do_init=False)
    loops = len(me.loops)
    vi = np.empty(loops, dtype=np.int32)
    me.loops.foreach_get("vertex_index", vi)
    uv = np.zeros((loops, 2), dtype=np.float32)
    # normalized vertex index in U, sampled at texel centre: (v + 0.5) / vertex_count.
    # vat_crowd.gdshader recovers it with int(UV2.x * texture_width). V unused (glTF flips V anyway).
    uv[:, 0] = (vi.astype(np.float32) + 0.5) / float(vertex_count)
    uvl.data.foreach_set("uv", uv.ravel())
    me.uv_layers.active_index = 0  # keep the atlas UV active for editing
    if hasattr(me.uv_layers[0], "active_render"):
        me.uv_layers[0].active_render = True


def export_static_mesh(mesh_obj, arm_obj, filepath):
    view_layer = bpy.context.view_layer
    prev_pose = arm_obj.data.pose_position
    arm_obj.data.pose_position = "REST"  # export the bind pose
    try:
        for ob in view_layer.objects:
            ob.select_set(False)
        mesh_obj.hide_set(False)
        mesh_obj.select_set(True)
        view_layer.objects.active = mesh_obj
        bpy.ops.export_scene.gltf(
            filepath=filepath,
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_texcoords=True,
            export_normals=True,
            export_tangents=False,
            export_materials="EXPORT",
            export_skins=False,
            export_animations=False,
            export_morph=False,
            export_extras=True,
        )
    finally:
        arm_obj.data.pose_position = prev_pose


# ------------------------------------------------------------------------------------------
def main():
    args = parse_args()
    scene = bpy.context.scene
    mesh_obj = bpy.data.objects.get(args.mesh)
    arm_obj = bpy.data.objects.get(args.armature)
    if mesh_obj is None or mesh_obj.type != "MESH":
        sys.exit(f"ERROR: mesh object '{args.mesh}' not found")
    if arm_obj is None or arm_obj.type != "ARMATURE":
        sys.exit(f"ERROR: armature object '{args.armature}' not found")
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    name = args.name or mesh_obj.name
    out_dir = bpy.path.abspath(args.out)
    os.makedirs(out_dir, exist_ok=True)

    clip_names = args.clips or [a.name for a in bpy.data.actions
                                if a.use_fake_user and not a.name.startswith("_")]
    actions = []
    for cn in clip_names:
        act = bpy.data.actions.get(cn)
        if act is None:
            sys.exit(f"ERROR: action '{cn}' not found")
        actions.append(act)
    if not actions:
        sys.exit("ERROR: no clips to bake")

    scene_fps = scene.render.fps / scene.render.fps_base
    base_verts = len(mesh_obj.data.vertices)

    # Remember state to restore afterwards
    ad = arm_obj.animation_data or arm_obj.animation_data_create()
    prev_action = ad.action
    prev_slot = getattr(ad, "action_slot", None)
    prev_mutes = [(t, t.mute) for t in ad.nla_tracks]
    prev_frame = scene.frame_current
    for t in ad.nla_tracks:
        t.mute = True  # only the assigned action should drive the pose

    positions, normals, clips_meta = [], [], []
    frame_cursor = 0
    try:
        for act in actions:
            looping = act.name.lower().endswith(("loop", "cycle"))
            assign_action(arm_obj, act)
            times = clip_samples(act, scene_fps, args.fps, looping)
            for t in times:
                f = math.floor(t)
                scene.frame_set(int(f), subframe=float(t - f))
                depsgraph = bpy.context.evaluated_depsgraph_get()
                co, nr = read_evaluated(mesh_obj, depsgraph, args.normals)
                if len(co) != base_verts:
                    sys.exit(f"ERROR: evaluated mesh has {len(co)} verts, base mesh {base_verts}. "
                             "Apply topology-changing modifiers (Mirror, Subdivision...) first.")
                positions.append(to_godot_axes(co))
                if args.normals:
                    normals.append(to_godot_axes(nr))
            clips_meta.append({"name": act.name, "start_frame": frame_cursor,
                               "frame_count": len(times), "loop": looping})
            print(f"  baked {act.name}: {len(times)} frames (loop={looping})")
            frame_cursor += len(times)
    finally:
        ad.action = prev_action
        if prev_slot is not None and hasattr(ad, "action_slot"):
            try:
                ad.action_slot = prev_slot
            except (TypeError, RuntimeError):
                pass
        for t, m in prev_mutes:
            t.mute = m
        scene.frame_set(prev_frame)

    # ---- pack textures --------------------------------------------------------------------
    total_frames = len(positions)
    if base_verts > args.max_width:
        raise RuntimeError(
            f"{base_verts} vertices > --max-width {args.max_width}: vat_crowd.gdshader needs texture "
            "width == vertex count (one row per frame). Reduce the mesh or raise --max-width (<= 4096).")
    width = base_verts
    rows_per_frame = math.ceil(base_verts / width)
    height = total_frames * rows_per_frame
    if height > 4096:
        print(f"WARNING: texture height {height} > 4096; lower --fps, shorten clips or split files")
    elif height > 2048:
        print(f"WARNING: texture height {height} > 2048 (GLES3 guaranteed minimum)")

    idx = np.arange(base_verts)
    cols, row_in_frame = idx % width, idx // width

    def pack(frames):
        tex = np.zeros((height, width, 4), dtype=np.float32)
        tex[:, :, 3] = 1.0
        for fi, data in enumerate(frames):
            tex[fi * rows_per_frame + row_in_frame, cols, :3] = data
        return tex

    pos_tex = pack(positions)
    allpos = np.concatenate(positions, axis=0)
    bounds_min, bounds_max = allpos.min(axis=0).tolist(), allpos.max(axis=0).tolist()

    exr_path = os.path.join(out_dir, f"{name}_vat.exr")
    save_exr(f"{name}_vat", pos_tex, exr_path, scene)
    if args.normals:
        save_exr(f"{name}_vat_normal", pack(normals),
                 os.path.join(out_dir, f"{name}_vat_normal.exr"), scene)

    meta = {
        "name": name,
        "vertex_count": base_verts,
        "width": width,
        "height": height,
        "rows_per_frame": rows_per_frame,
        "frame_count": total_frames,
        "fps": args.fps,
        "axes": "godot_y_up",
        "position_space": "object_absolute",
        "has_normals": bool(args.normals),
        "bounds_min": bounds_min,
        "bounds_max": bounds_max,
        "clips": clips_meta,
        "blender_version": bpy.app.version_string,
        "source_file": os.path.basename(bpy.data.filepath),
    }
    with open(os.path.join(out_dir, f"{name}_vat.json"), "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=2)

    # ---- mesh with VAT index UV -----------------------------------------------------------
    add_vat_uv(mesh_obj, base_verts)
    if not args.no_mesh_export:
        export_static_mesh(mesh_obj, arm_obj, os.path.join(out_dir, f"{name}_vat.glb"))

    mem = width * height * 8 * (2 if args.normals else 1)
    print(f"VAT done: {base_verts} verts, {total_frames} frames, {width}x{height} texels, "
          f"~{mem / 1024:.0f} KiB GPU memory (RGBA16F). Bounds {bounds_min} .. {bounds_max}")
    print("Remember: save the .blend if you want to keep the VAT_index UV map.")


if __name__ == "__main__":
    main()
