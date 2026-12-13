"""
validate_assets.py — check a .blend against this project's naming, transform and budget rules.

Usage:
    blender -b art-src/blend/units/unit_militia.blend --python validate_assets.py -- [--strict] [--json report.json]

Exit codes (background mode): 0 = clean, 1 = errors (or warnings with --strict), 2 = setup problem.
From Blender's Text Editor: just Run Script; the report prints to the system console.

What it checks (objects inside EXPORT/* collections only):
  * collection / object / action / bone naming (snake_case, Godot suffixes, no ".001")
  * applied transforms on meshes and armatures (rotation 0, scale 1)
  * triangle budget per asset class (prefix of the export collection) and estimated exported
    vertex count (matters for VAT width)
  * material count, backface culling, UV map present
  * vertex weights: <= 4 influences (warn > 2 for crowd units), groups without matching bone
  * armature deform-bone budget, Rigify-style prefixes in exported bones
  * actions: naming, fake user, root bone translating forward (should be in place)

Budgets are starting points from SKILL.md; override per collection with custom properties
`tri_budget` (int), `bone_budget` (int), `material_budget` (int).

Written for Blender 4.2+ / 5.x (handles both legacy and slotted/layered Action APIs).
Not yet run in this project — test on a copy of a .blend first.
"""

import argparse
import json
import re
import sys

import bpy

try:
    import numpy as np
except ImportError:  # numpy ships with Blender, but stay robust
    np = None

# ------------------------------------------------------------------------------------------
# Rules — edit here to match the project's art bible
# ------------------------------------------------------------------------------------------
ROOT_COLLECTION = "EXPORT"

# prefix -> (tri_budget, deform_bone_budget, material_budget, max_influences_warn)
BUDGETS = {
    "unit_":  (700,    20, 1, 2),
    "elite_": (1200,   20, 1, 2),
    "enemy_": (2500,   30, 1, 2),
    "hero_":  (6000,   50, 2, 4),
    "boss_":  (20000,  90, 3, 4),
    "prop_":  (800,     6, 1, 4),
    "gate_":  (1200,    0, 2, 4),
    "lane_":  (3000,    0, 1, 4),
    "kit_":   (3000,    0, 1, 4),
    "env_":   (600,     0, 1, 4),
    "vfx_":   (300,     0, 1, 4),
}
DEFAULT_BUDGET = (1500, 30, 1, 4)
HARD_MAX_INFLUENCES = 4

SUFFIXES = "col|convcol|colonly|convcolonly|occ|occonly|noimp|navmesh|rigid|vehicle|wheel"
RE_SNAKE = re.compile(r"^[a-z][a-z0-9_]*$")
RE_OBJECT = re.compile(rf"^[a-z][a-z0-9_]*(_LOD\d)?([-_$]({SUFFIXES}))?$")
RE_ACTION = re.compile(r"^_?[a-z][a-z0-9_]*(-noimp)?$")  # leading "_" = work/test clip
RE_BONE = re.compile(r"^[a-z][a-z0-9_]*(\.(L|R))?(\.\d{3})?$")
RE_BLENDER_DUP = re.compile(r"\.\d{3}$")
ROOT_BONE = "root"
ROOT_FORWARD_TOLERANCE = 0.05  # metres of root Y travel tolerated inside a clip

EPS = 1e-4


# ------------------------------------------------------------------------------------------
class Report:
    def __init__(self):
        self.errors, self.warnings, self.infos = [], [], []

    def error(self, where, msg):
        self.errors.append(f"{where}: {msg}")

    def warn(self, where, msg):
        self.warnings.append(f"{where}: {msg}")

    def info(self, where, msg):
        self.infos.append(f"{where}: {msg}")

    def dump(self):
        for tag, items in (("INFO", self.infos), ("WARN", self.warnings), ("ERROR", self.errors)):
            for line in items:
                print(f"[{tag}] {line}")
        print(f"\n{len(self.errors)} error(s), {len(self.warnings)} warning(s)")


def budget_for(coll):
    base = DEFAULT_BUDGET
    for prefix, values in BUDGETS.items():
        if coll.name.startswith(prefix):
            base = values
            break
    tri, bones, mats, infl = base
    return (int(coll.get("tri_budget", tri)), int(coll.get("bone_budget", bones)),
            int(coll.get("material_budget", mats)), infl)


# ------------------------------------------------------------------------------------------
# Action API compatibility (Blender < 4.4 legacy, 4.4+ slotted/layered, 5.0 legacy removed)
# ------------------------------------------------------------------------------------------
def iter_action_fcurves(action):
    layers = getattr(action, "layers", None)
    if layers is not None and len(layers):
        for layer in layers:
            for strip in layer.strips:
                for bag in getattr(strip, "channelbags", []):
                    yield from bag.fcurves
        return
    legacy = getattr(action, "fcurves", None)  # removed in Blender 5.0
    if legacy is not None:
        yield from legacy


# ------------------------------------------------------------------------------------------
# Mesh checks
# ------------------------------------------------------------------------------------------
def evaluated_counts(ob, depsgraph):
    """Return (triangles, estimated exported vertex count) of the evaluated mesh."""
    ev = ob.evaluated_get(depsgraph)
    me = ev.to_mesh()
    try:
        me.calc_loop_triangles()
        tris = len(me.loop_triangles)
        est_verts = len(me.vertices)
        # Estimate glTF vertex splitting: unique (vertex, uv0, corner normal) combos.
        if np is not None and len(me.loops):
            n = len(me.loops)
            vi = np.empty(n, dtype=np.int64)
            me.loops.foreach_get("vertex_index", vi)
            cols = [vi.astype(np.float64)]
            if me.uv_layers:
                uv = np.empty(n * 2, dtype=np.float32)
                me.uv_layers[0].data.foreach_get("uv", uv)
                cols += [np.round(uv[0::2], 4), np.round(uv[1::2], 4)]
            normals = getattr(me, "corner_normals", None)  # Blender 4.1+
            if normals is not None and len(normals) == n:
                nr = np.empty(n * 3, dtype=np.float32)
                normals.foreach_get("vector", nr)
                cols += [np.round(nr[0::3], 3), np.round(nr[1::3], 3), np.round(nr[2::3], 3)]
            key = np.stack(cols, axis=1)
            est_verts = len(np.unique(key, axis=0))
        return tris, est_verts
    finally:
        ev.to_mesh_clear()


def check_transforms(ob, rep):
    if any(abs(r) > EPS for r in ob.rotation_euler) and ob.rotation_mode != "QUATERNION":
        rep.error(ob.name, "unapplied rotation (Ctrl+A > Rotation)")
    if ob.rotation_mode == "QUATERNION" and abs(ob.rotation_quaternion[0] - 1.0) > EPS:
        rep.error(ob.name, "unapplied quaternion rotation")
    if any(abs(s - 1.0) > EPS for s in ob.scale):
        rep.error(ob.name, f"unapplied scale {tuple(round(s, 4) for s in ob.scale)}")


def check_mesh(ob, coll, budget, depsgraph, rep):
    tri_budget, _, mat_budget, infl_warn = budget
    tris, est_verts = evaluated_counts(ob, depsgraph)
    rep.info(ob.name, f"{tris} tris, ~{est_verts} exported verts")
    if tris > tri_budget:
        rep.error(ob.name, f"{tris} tris exceeds budget {tri_budget} for '{coll.name}'")
    elif tris > 0.9 * tri_budget:
        rep.warn(ob.name, f"{tris} tris is within 10% of budget {tri_budget}")

    me = ob.data
    mats = [s.material for s in ob.material_slots if s.material]
    if len(mats) > mat_budget:
        rep.error(ob.name, f"{len(mats)} materials > budget {mat_budget} (each = a draw call)")
    if not mats and not ob.name.endswith(("colonly", "occonly", "navmesh", "noimp")):
        rep.warn(ob.name, "no material (Godot will use a default)")
    for m in mats:
        if RE_BLENDER_DUP.search(m.name):
            rep.error(m.name, "duplicate-style material name (.001) — merge/rename")
        if hasattr(m, "use_backface_culling") and not m.use_backface_culling:
            rep.warn(m.name, "backface culling off -> Godot imports cull disabled (double-sided)")
    if mats and not me.uv_layers:
        rep.error(ob.name, "no UV map (palette atlas needs UV0)")
    if len(me.uv_layers) > 2:
        rep.warn(ob.name, f"{len(me.uv_layers)} UV maps — delete unused ones")

    # Vertex weights
    arm_mod = next((m for m in ob.modifiers if m.type == "ARMATURE" and m.object), None)
    if arm_mod:
        bones = {b.name for b in arm_mod.object.data.bones if b.use_deform}
        for vg in ob.vertex_groups:
            if vg.name not in bones:
                rep.warn(ob.name, f"vertex group '{vg.name}' has no matching deform bone")
        group_ok = {vg.index for vg in ob.vertex_groups if vg.name in bones}
        worst = 0
        for v in me.vertices:
            n = sum(1 for g in v.groups if g.group in group_ok and g.weight > 1e-3)
            worst = max(worst, n)
        if worst > HARD_MAX_INFLUENCES:
            rep.error(ob.name, f"vertices with {worst} influences (max {HARD_MAX_INFLUENCES}); "
                               "Weights > Limit Total")
        elif worst > infl_warn:
            rep.warn(ob.name, f"vertices with {worst} influences; aim for <= {infl_warn} here")


def check_armature(ob, budget, rep):
    _, bone_budget, _, _ = budget
    deform = [b for b in ob.data.bones if b.use_deform]
    rep.info(ob.name, f"{len(deform)} deform bones / {len(ob.data.bones)} total")
    if len(deform) > bone_budget:
        rep.error(ob.name, f"{len(deform)} deform bones exceeds budget {bone_budget}")
    for b in deform:
        if b.name.startswith(("DEF-", "ORG-", "MCH-")):
            rep.warn(b.name, "Rigify prefix on exported bone — rename or use a clean game rig")
        elif not RE_BONE.match(b.name):
            rep.warn(b.name, "bone name not lowercase snake_case with optional .L/.R")
    if not ob.name.startswith("rig_"):
        rep.warn(ob.name, "armature object should be named rig_<family>")


def check_actions(rep):
    for act in bpy.data.actions:
        where = f"action '{act.name}'"
        if not RE_ACTION.match(act.name):
            rep.error(where, "name must be snake_case, e.g. run_loop, attack_a, die")
        if not act.use_fake_user and act.users == 0:
            rep.warn(where, "no users and no fake user — will be lost on save")
        if act.name.startswith("_"):
            continue  # test/work clips are not checked further
        # Root motion check: root bone location Y (Blender forward axis) should not travel.
        path = f'pose.bones["{ROOT_BONE}"].location'
        for fc in iter_action_fcurves(act):
            if fc.data_path == path and fc.array_index == 1 and len(fc.keyframe_points) > 1:
                ys = [k.co[1] for k in fc.keyframe_points]
                if max(ys) - min(ys) > ROOT_FORWARD_TOLERANCE:
                    rep.warn(where, f"root moves {max(ys) - min(ys):.2f} m on Y — keep clips in place")
        looping = act.name.endswith(("loop", "cycle"))
        if looping and hasattr(act, "use_cyclic") and not act.use_cyclic:
            rep.warn(where, "loop clip without Cyclic Animation enabled (Action properties)")


# ------------------------------------------------------------------------------------------
def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--strict", action="store_true", help="treat warnings as errors")
    ap.add_argument("--json", default=None, help="write report as JSON to this path")
    args = ap.parse_args(argv)

    rep = Report()
    root = bpy.data.collections.get(ROOT_COLLECTION)
    if root is None:
        print(f"ERROR: no '{ROOT_COLLECTION}' collection — nothing marked for export")
        if bpy.app.background:
            sys.exit(2)
        return

    scene = bpy.context.scene
    if abs(scene.unit_settings.scale_length - 1.0) > EPS:
        rep.error("scene", f"Unit Scale is {scene.unit_settings.scale_length}, must be 1.0")

    depsgraph = bpy.context.evaluated_depsgraph_get()
    for coll in root.children:
        if not RE_SNAKE.match(coll.name):
            rep.error(f"collection '{coll.name}'", "must be snake_case (it becomes the file name)")
        budget = budget_for(coll)
        for ob in coll.all_objects:
            if RE_BLENDER_DUP.search(ob.name):
                rep.error(ob.name, "ends with .NNN — rename (breaks Godot suffixes and node names)")
            elif ob.type in {"MESH", "ARMATURE"} and not (RE_OBJECT.match(ob.name) or
                                                          ob.name.startswith("rig_")):
                rep.warn(ob.name, "object name not snake_case[_LODn][-suffix]")
            if ob.type == "MESH":
                check_transforms(ob, rep)
                check_mesh(ob, coll, budget, depsgraph, rep)
            elif ob.type == "ARMATURE":
                check_transforms(ob, rep)
                check_armature(ob, budget, rep)
            elif ob.type == "EMPTY" and not ob.name.startswith(("socket_", "marker_")):
                rep.warn(ob.name, "empty exported as Node3D — name it socket_* or exclude it")
            elif ob.type in {"LIGHT", "CAMERA"}:
                rep.warn(ob.name, f"{ob.type.lower()} inside EXPORT — usually unwanted in Godot")
    check_actions(rep)

    rep.dump()
    if args.json:
        with open(bpy.path.abspath(args.json), "w", encoding="utf-8") as fh:
            json.dump({"file": bpy.data.filepath, "errors": rep.errors,
                       "warnings": rep.warnings, "info": rep.infos}, fh, indent=2)

    failed = bool(rep.errors) or (args.strict and bool(rep.warnings))
    if bpy.app.background:
        sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
