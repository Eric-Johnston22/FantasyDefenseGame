---
name: blender-3d
description: Blender (5.x) art pipeline for this project's low-poly stylized mobile assets going into Godot 4 via glTF. Covers blockout and low-poly modeling, triangle/bone/texture budgets for crowd units, heroes, bosses, props and modular lane kits; palette/gradient atlas texturing, vertex colors, baking; what Principled BSDF settings survive glTF export; rigging (Rigify vs custom, shared skeletons, weight painting); animation clips/NLA, naming and loop hints for Godot import; vertex animation textures (VAT) for GPU-instanced MultiMesh crowds; glTF export settings, Godot import suffixes (-col, -noimp, -loop...), .blend direct import; bpy automation (batch export, naming/budget validation, VAT bake); VFX meshes and flipbooks; pitfalls. Use whenever creating, fixing, rigging, animating, baking, validating or exporting any 3D asset in Blender for this game, or when an imported model looks wrong in Godot (scale, rotation, normals, materials, animations, loops).
---

# Blender 3D for a mobile crowd-runner (Godot 4)

Project context (from `docs/game-brief.md`): portrait 3D fantasy crowd-runner, Godot 4.x,
Android + iOS mid-range phones, 60 fps goal / 30 fps floor, **hundreds of units on screen**
rendered through MultiMesh / instancing, low-poly stylized art made in Blender, exported as glTF.

Everything in this skill is biased toward that: few triangles, one shared texture, one material
per mesh where possible, in-place animations, and crowd units that never use a real skeleton at
runtime (they play baked vertex animation textures instead).

## Versions (as of December 2026) — check before trusting UI paths

| Tool | Current | Notes |
|---|---|---|
| Blender | **5.3** (Nov 2026, regular release) | Vulkan is now the default GPU backend on Windows/Linux; adds Gaussian splats, optional project system. |
| Blender LTS | **5.2 LTS** (Jul 2026, supported to Jul 2028) | Recommended pin for the pipeline: scripts and add-ons are most likely to be validated against it. |
| Godot | **4.8** stable (10 Dec 2026); 4.7.x previous | 4.8 adds a native `Trail3D` node (useful for slash trails) and experimental texture streaming. |
| glTF exporter | bundled with Blender (5.4.x on `main`) | Operator `bpy.ops.export_scene.gltf`; parameter names in `references/bpy-scripting.md`. |

Version-sensitive changes that bite older tutorials:
- **4.0**: bone layers/groups replaced by **Bone Collections**.
- **4.1**: mesh "Auto Smooth" removed; use **Shade Auto Smooth** / *Smooth by Angle* modifier, or
  mark sharp edges. Custom split normals still export.
- **4.2**: legacy add-ons moved to the **Extensions** platform (Rigify and glTF stay bundled);
  material *Blend Mode* replaced by *Render Method* (glTF infers alpha mode from the node tree, not
  that setting); **Collection Exporters** let a collection store its own glTF export settings.
- **4.4**: **Slotted Actions** (one action can animate several data-blocks via slots).
- **5.0**: Python `Action.fcurves`, `Action.groups`, `Action.id_root` **removed** — use channelbags
  (`bpy_extras.anim_utils.action_get_channelbag_for_slot`). Old scripts that touch `action.fcurves` break.
- Always state the Blender version in asset notes; open-source add-ons (OpenVAT, Rigify game
  exporters) can lag new Blender releases by weeks.

## Asset pipeline overview

```
concept / silhouette sheet
  -> blockout (primitives, correct scale, camera test from game angle)
  -> low-poly model (budget-checked, quads where it deforms, tris elsewhere)
  -> UV to palette atlas (shared texture) + optional vertex color tint/AO
  -> material: ONE Principled BSDF using the shared atlas (glTF-safe)
  -> rig (shared skeleton per body family) + weight paint (<=4 influences, ideally 1-2)
  -> animate in place, one Action per clip, named per convention
  -> validate (scripts/validate_assets.py)  -> fix
  -> export:  skeletal assets  -> .glb (heroes, bosses)
              crowd units      -> VAT bake (scripts/vat_bake.py) -> .glb + .exr + .json
              props / lane kit -> .glb (with -col / -colonly hints)
  -> Godot import (import presets / post-import script), test on a phone
```

Source-of-truth layout (Godot side is canonical in the godot-engine skill):

```
art-src/                   # NOT inside the Godot project (keeps .blend out of import)
  blend/units/unit_militia.blend
  blend/heroes/hero_paladin.blend
  blend/bosses/boss_hydra.blend
  blend/env/kit_elven_forest.blend
  blend/vfx/vfx_kit.blend
  textures/palette_main.png      # the shared atlas (master copy)
game/                      # Godot project root
  art/models/units/unit_militia.glb
  art/vat/unit_militia_vat.exr  (+ .json)
  art/textures/palette_main.png
```

Exporting `.glb` into the Godot project (rather than importing `.blend` directly) is the default
here: teammates/CI need no Blender install, and the diff is explicit. See
`references/export-to-godot.md` for the `.blend` direct-import alternative.

## Budgets (starting points — verify on the lowest target phone)

No authoritative mobile standard exists; these are conservative numbers derived from engine
guidance (a few hundred to ~1.5k tris per mesh when many characters are on screen, <~150-200
draw calls on low-end mobile) and the brief's "hundreds of units" requirement.

| Asset class | Tris LOD0 | LOD1 / far | Bones | Materials | Texture | Runtime tech |
|---|---|---|---|---|---|---|
| Crowd unit (militia, archer, goblin, skeleton) | **300-700** | 120-300 | 15-20 (bake only) | 1 (shared atlas) | palette atlas | VAT + MultiMesh |
| Promoted / elite unit (knight, mage) | 600-1,200 | 250-500 | same skeleton | 1 | palette atlas | VAT + MultiMesh |
| Big enemy (orc brute, troll) | 1,000-2,500 | 400-900 | 20-30 | 1 | atlas | VAT (packs) or skeletal (few) |
| Hero (Paladin, Battlemage) | 3,000-6,000 | auto LOD | 30-50 | 1-2 | atlas + optional 512 detail | Skeleton3D + AnimationTree |
| Boss (Hydra, Bone Dragon, Lich, Giant, Kraken) | 8,000-20,000 | auto LOD | 40-90 | 1-3 | atlas + 1024 detail | skeletal |
| Shootable prop (runestone, chest, cage) | 100-800 | — | 0-6 | 1 | atlas | MultiMesh / instanced scene |
| Rune gate | 300-1,200 | — | 0 | 1 (+ unlit glow) | atlas | scene; numbers via Label3D |
| Lane kit piece (road tile, 10-20 m) | 500-3,000 | auto LOD | 0 | 1 | atlas | instanced / MultiMesh |
| Background set dressing (trees, rocks) | 50-600 | billboard/imposter | 0 | 1 | atlas | MultiMesh |
| VFX mesh (slash arc, ring, beam) | 20-300 | — | 0 | 1 (unlit) | gradient / mask | animated shader |

Frame-level targets for a mid-range phone (tune with profiling): ~150k-300k visible triangles,
<150 draw calls, crowd = one MultiMesh draw per unit type per LOD, total texture memory for
characters+environment < ~64 MB. Bone influences: max 4 per vertex (glTF standard set); crowd
units ideally rigid 1-bone weights (also makes VAT bakes clean).

## Hard rules

1. **Scale**: 1 Blender unit = 1 m = 1 Godot unit. Unit Scale 1.0, Metric. A militia is ~1.1-1.3 m
   (chunky stylized proportions read better than realistic ones from a high camera).
2. **Orientation**: characters face **-Y in Blender** (they look at you in Front view, numpad 1).
   With +Y Up export, Blender -Y becomes glTF **+Z**, which is the glTF "front" and Godot's model
   front. Godot's `look_at()`/camera forward is **-Z**, so either use `look_at(..., true)`
   (use_model_front) or yaw a wrapper node 180°. Decide once, document it, never patch per
   instance. See `references/export-to-godot.md`.
3. **Apply transforms** (Ctrl+A > All Transforms) on meshes before rigging and before export:
   rotation 0, scale 1. Origin at the feet (characters) or the logical pivot (props, lane pieces
   at the tile's entry edge center).
4. **One material per mesh** using the shared palette atlas. Every extra material = extra draw call
   (and breaks MultiMesh batching per surface).
5. **Backface culling ON** in every Blender material (Godot imports glTF `doubleSided` = cull
   disabled when it's off, which costs fill rate).
6. **In-place animation**: gameplay code moves units; clips never translate the root forward.
7. **Name everything** per the conventions below; the validator enforces them.
8. **Never edit exported files**; re-export from `.blend`.

## Naming conventions

Files and collections use `snake_case`. Godot node and animation names come straight from Blender.

| Thing | Pattern | Example |
|---|---|---|
| .blend file | `<category>_<name>.blend` | `unit_militia.blend`, `boss_hydra.blend`, `kit_dwarf_mines.blend` |
| Export collection | child of a collection named `EXPORT`; collection name = output file stem | `EXPORT/unit_militia` -> `unit_militia.glb` |
| Mesh object | `<asset>` or `<asset>_<part>` | `unit_militia`, `boss_hydra_head_a` |
| LOD mesh | `<asset>_LOD<n>` (LOD0 has no suffix) | `unit_militia_LOD1` |
| Collision | Godot suffix on a dedicated mesh | `lane_bridge_a-colonly`, `chest-convcolonly` |
| Helper never exported | `-noimp` suffix or keep outside `EXPORT` | `ref_scale_human-noimp` |
| Armature object | `rig_<family>` | `rig_humanoid_small`, `rig_hydra` |
| Bones | lowercase, `.L` / `.R` suffix, no `DEF-`/`ORG-` prefixes in exported rig | `upper_arm.L`, `hand.R`, `weapon.R` |
| Action (clip) | `<clip>` or `<clip>_<variant>`; looping clips end with `_loop` (see note) | `idle_loop`, `run_loop`, `attack_a`, `hit`, `die` |
| Shared palette | `palette_<set>.png` | `palette_main.png` |
| Material | `M_<purpose>` | `M_palette`, `M_vfx_additive` |
| VAT outputs | `<asset>_vat.exr`, `<asset>_vat.json`, mesh `<asset>_vat.glb` | `unit_archer_vat.exr` |

Loop note: Godot marks an imported animation as looping when its name **starts or ends with
`loop` or `cycle`** (separator `-`, `_` or `$`, case-insensitive; hyphen optional for these two).
Use the `_loop` suffix consistently, and reference clips in code by the exact name Godot shows in
the AnimationPlayer (verify whether the suffix is kept in your Godot version — see
`references/export-to-godot.md`).

Core clip set per humanoid family (30 fps): `idle_loop` (24-48 f), `run_loop` (12-16 f),
`attack_a` (10-18 f), `attack_b`, `cast` (mages), `shoot` (archers), `hit` (6-10 f), `die`
(18-30 f, ends lying still), `cheer_loop` (victory), `spawn` (gate pop-in, 6-10 f).

## Export checklist (glTF 2.0 -> Godot 4)

Before export:
- [ ] Transforms applied (rot 0, scale 1) on meshes and armature; origin correct.
- [ ] Triangle count within budget (validator), no loose verts / zero-area faces.
- [ ] Normals: shading set intentionally (flat for faceted look, or smooth + sharp edges); no flipped faces (Face Orientation overlay all blue).
- [ ] UV map 0 = atlas UV. A second UV map only if needed (VAT index, lightmap).
- [ ] Exactly one material, Principled BSDF fed only by glTF-supported nodes; backface culling on.
- [ ] Armature: deform bones only in export (`export_def_bones=True` for Rigify-style rigs), <= 4 weights/vertex, normalized.
- [ ] Every clip is its own Action, has Fake User, named per convention; root not translating.
- [ ] Helper objects excluded (outside `EXPORT` collection or `-noimp`).

Exporter settings (File > Export > glTF 2.0, or `scripts/batch_export_gltf.py`):
- Format **glTF Binary (.glb)**; Include: *Limit to Selected* or per-collection export; Custom Properties on.
- Transform: **+Y Up** on.
- Data > Mesh: Apply Modifiers on, UVs on, Normals on, Tangents off (no normal maps) ; Vertex Color *Material* (default) — set to *Active* only if a shader reads COLOR_0 without the material using it.
- Data > Armature: **Export Deformation Bones Only** on (required for Rigify; recommended always).
- Animation mode **Actions**; Sampling on; Optimize Animation Size on; Reset pose bones between actions on; Shape keys only if used.
- Images: *Automatic* (PNG) — or *None* and assign the shared palette material in Godot.

After import in Godot:
- [ ] Model is 1:1 scale and faces the agreed direction; feet on ground.
- [ ] Material is the shared palette material (use import material override / extraction).
- [ ] Looping clips loop; `die` does not.
- [ ] Profile on device (Godot Monitors: draw calls, primitives).

## Workflow decision guide

- **Crowd unit?** Model + rig + animate normally, then bake VAT per mesh variant, merge weapon
  into the mesh, export a static mesh + EXR + JSON. → `references/vertex-animation-textures.md`
- **Hero / boss?** Skeletal glTF, AnimationTree in Godot. Bosses may split into parts
  (Hydra heads as separate bones chains, not separate skinned meshes). → `references/rigging-animation.md`
- **Environment?** Modular kit on a grid (e.g. 2 m), lane tiles of fixed length, snapping, palette
  atlas, collision via `-colonly` boxes. → `references/modeling-lowpoly.md`
- **Effect?** Unlit mesh with gradient UVs animated by shader, or flipbook sheet; prefer Godot
  4.8 `Trail3D` for weapon trails that follow motion. → `references/vfx-assets.md`

## Reference files

- `references/modeling-lowpoly.md` — blockout, silhouette, topology for deformation, budgets per class, LODs, modular lane kits.
- `references/texturing-materials.md` — palette/gradient atlas, texel density, vertex colors, baking AO/normals, Principled BSDF -> glTF -> Godot mapping.
- `references/rigging-animation.md` — Rigify vs custom rigs, shared skeletons, bone budgets, weight painting, actions/NLA, loops, root motion, retargeting, readable animation timing.
- `references/vertex-animation-textures.md` — VAT theory, OpenVAT vs custom bake, texture layout and limits, Godot MultiMesh shader, tradeoffs vs skeletal.
- `references/export-to-godot.md` — glTF settings, axes/scale, import suffixes (verified against Godot 4.8 docs), `.blend` import, import scripts, file organization.
- `references/bpy-scripting.md` — headless Blender, exporter parameter names, 5.x API changes, script usage.
- `references/vfx-assets.md` — slash arcs, rings, beams, shockwaves, flipbooks, Trail3D.
- `references/pitfalls.md` — consolidated pitfalls checklist.

Scripts (run with `blender -b <file.blend> --python <script> -- <args>`):
- `scripts/batch_export_gltf.py` — exports each `EXPORT/<name>` collection to `<name>.glb`.
- `scripts/validate_assets.py` — naming, transforms, budgets, materials, weights, actions; non-zero exit on errors (CI-friendly).
- `scripts/vat_bake.py` — bakes position (+ normal) VAT EXR, JSON metadata, adds the VAT index UV and exports the static mesh.
- `scripts/flipbook_pack.py` — packs a rendered frame sequence into one sprite-sheet PNG.

The scripts were written against the Blender 4.4+/5.x API and the current glTF exporter parameter
names but have **not** been run in this repository yet — do a dry run on a copy of a `.blend`
first and fix any API drift.

## Sources

- Godot 4.8 docs, node type customization (import suffixes): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/node_type_customization.html
- Godot 4.8 docs, available 3D formats: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html
- Godot 4.8 docs, import configuration: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html
- Blender glTF exporter docs (source): https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/docs/blender_docs/scene_gltf2.rst
- Blender 5.3 release coverage: https://phoronix.com/news/Blender-5.3-Released , https://www.cgchannel.com/?p=180007
- Blender 5.2 LTS: https://www.blender.org/releases/5-2/
- Blender 5.0 API change log (Action.fcurves removal): https://docs.blender.org/api/5.0/change_log.html
- Godot 4.8 release coverage: https://www.gamingonlinux.com/2026/12/godot-4-8-is-out-with-built-in-3d-trails-and-texture-streaming-to-save-vram/
- Unity legacy guidance on mobile character polycounts: https://docs.unity3d.com/462/Documentation/Manual/ModelingOptimizedCharacters.html
- PlayCanvas optimization guidelines (draw calls): https://developer.playcanvas.com/user-manual/optimization/guidelines/
- Android geometry optimization: https://developer.android.com/games/optimize/geometry
