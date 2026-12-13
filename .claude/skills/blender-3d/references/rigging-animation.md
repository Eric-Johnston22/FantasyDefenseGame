# Rigging and animation for mobile crowds, heroes and bosses

Two runtime paths exist in this game, and rigs must serve both:
- **Crowd units** (most of the screen): skeletal animation is authored in Blender, then **baked to
  vertex animation textures** (see `vertex-animation-textures.md`). The skeleton never ships.
- **Heroes and bosses** (a handful on screen): real skeletal animation via glTF -> `Skeleton3D` +
  `AnimationPlayer`/`AnimationTree`.

## 1. Rig choice: Rigify vs simple custom rig

| | Simple custom rig | Rigify |
|---|---|---|
| Setup time | 30-90 min per family once | Minutes to generate, more to understand |
| Bones exported | exactly what you build (15-50) | only `DEF-` bones should be exported; many ORG/MCH/control bones exist |
| Game-engine friendliness | high — clean hierarchy, your names | needs care: DEF chains are split per module, names prefixed `DEF-` |
| Animator comfort | basic IK/FK via constraints you add | full IK/FK switching, pickers, foot roll |
| Best for | crowd unit families, quadrupeds, Hydra necks | heroes with lots of animation, if the animator wants it |

Recommendation for a solo/small team: **custom minimal rigs** for crowd families and bosses;
consider Rigify only for heroes. If you do use Rigify:
- Export with **Export Deformation Bones Only** (`export_def_bones=True`) — glTF/Godot need only
  the DEF bones.
- Rigify's DEF bones are parented into separate chains per module, which can break retargeting and
  look odd in Godot; community tools exist to produce a clean game skeleton from a Rigify rig
  (e.g. *Rigodotify* for Godot naming/ordering, *GameRig*, paid *RigPort*). Check each against your
  Blender version — reports of breakage on newer releases exist.
- Alternative: keep a clean **deform skeleton** as the exported armature and drive it from Rigify
  with Copy Transforms constraints; bake the action onto the deform skeleton before export.

## 2. Bone budgets

| Class | Deform bones | Notes |
|---|---|---|
| Crowd humanoid (militia, archer, goblin, skeleton, cultist) | 15-20 | bake-only, so the count only affects authoring and bake |
| Big enemy (orc, troll) | 18-30 | |
| Hero | 30-50 | no fingers beyond 1 bone per hand (or a mitten + thumb) |
| Boss | 40-90 | Hydra: 5 heads x 6-8 neck bones; Dragon: wings 2x6, tail 6-8 |
| Prop (chest lid, cage door) | 1-6 | or animate object transforms, no armature |

Weights: **max 4 influences per vertex** (glTF standard set; Godot can also take 8 but don't).
Crowd units: aim for 1-2 influences — rigid weighting looks crisp at low poly and bakes cleanly.

## 3. Shared skeletons ("body families") for animation reuse

Decide families up front so one animation set serves many unit types:

| Family skeleton | Units sharing it |
|---|---|
| `rig_humanoid_small` | militia, archer, knight, mage, goblin, skeleton, cultist, prisoners |
| `rig_humanoid_large` | orc brute, troll, siege giant (scaled/variant) |
| `rig_flyer` | harpies |
| per-boss rigs | Hydra, Bone Dragon, Lich King, Kraken |

Suggested `rig_humanoid_small` (19 bones): `root`, `hips`, `spine`, `chest`, `head`,
`upper_arm.L/.R`, `forearm.L/.R`, `hand.L/.R`, `thigh.L/.R`, `shin.L/.R`, `foot.L/.R`,
`weapon.R` (child of `hand.R`), `shield.L` (child of `hand.L`). Neck is merged into head; toes into feet.

Rules for sharing:
- **Identical bone names, hierarchy and rest pose** for every mesh bound to the family. Different
  body proportions are OK if you keep bone *orientation* identical and accept slight foot sliding;
  otherwise make a separate family.
- In Blender, keep one **`anim_humanoid_small.blend`** holding the armature and all its Actions;
  unit files **link/append** the armature (or reference actions via Library Overrides / Link) so
  animation edits propagate.
- Weapon/prop bones (`weapon.R`, `shield.L`) let one animation set drive spear, sword, bow or staff
  — weapon meshes are parented/weighted to those bones.
- Godot side (heroes/bosses only): animations can be imported as an **AnimationLibrary** (import as
  *Animation Library* mode) and shared by multiple AnimationPlayers when skeletons match. Godot's
  retargeting (BoneMap + SkeletonProfile, Rest Fixer options such as *Overwrite Axis*, *Unique
  Node*) helps when rests differ — notably for humanoids mapped to `SkeletonProfileHumanoid`.
  Common English bone names auto-map more reliably.

## 4. Weight painting workflow

1. Parent mesh to armature with *Automatic Weights* as a starting point (works best with clean,
   closed meshes; fails with intersecting parts — weight those manually).
2. Rigid parts (helmet, shield, pauldrons, weapons): select in Edit Mode, assign 1.0 to one bone
   group, remove from others.
3. Joints: 50/50 at the center loop, falloff over one loop on each side.
4. Clean up: Weights > **Limit Total** (4, or 2 for crowd units), **Normalize All**, **Clean**
   (remove zero weights), mirror with *X-Mirror* / Mirror Vertex Groups.
5. Test with an extreme-pose test action (`_test_rom`, not exported).
6. Delete vertex groups that don't match a deform bone (they bloat the export and confuse validation).

## 5. Actions, NLA and clip organization (Blender 4.4+ / 5.x)

- **One Action per clip** on the armature, with **Fake User** (shield icon) so it's saved even when
  not assigned.
- Blender 4.4 introduced **slotted actions** (one Action can contain animation for several
  data-blocks, each in a slot). For game clips keep it simple: one Action, one slot targeting the
  armature object. The glTF exporter merges animations per Action (pre-4.4 it merged by name).
- Push each action to the NLA (*Push Down* or *Stash*) — the exporter's **Actions** mode exports
  the active action and actions stashed in NLA tracks. **NLA Tracks** mode exports one glTF
  animation per NLA track (useful when a clip is composed of several strips).
- Clip frame range: set the Action's **Manual Frame Range** (Action properties) so each clip
  exports exactly its frames; enable *Cyclic Animation* on loop clips so the last frame equals the
  first without duplication.
- Keep a consistent scene **fps = 30** (or 24). Godot's import FPS should match; above ~30 adds
  little for these clips.
- 5.x scripting: `action.fcurves` no longer exists — see `bpy-scripting.md` for the channelbag API.

## 6. Naming for Godot import

- Clip names come from the Action name (or NLA track name in NLA mode).
- Loop: Godot sets loop mode on animations whose names **start or end with `loop` or `cycle`**
  (separators `-`, `_`, `$`, case-insensitive). Use `run_loop`, `idle_loop`, `cheer_loop`.
- Alternatively set loop mode per animation in Godot's Advanced Import Settings, or in a
  post-import script keyed on a list of names — more explicit and survives renames.
- Avoid `|`, `/`, `:` and spaces in names (Godot paths, filenames for saved animations).
- Never name a clip with `-noimp` unless you want it dropped (useful for `_test_rom-noimp`).

## 7. Root motion vs in-place

In-place for everything gameplay-driven: the simulation moves the army; animations only cycle.
- Keep `root` at the origin; hips bob vertically only.
- For attacks with a lunge (orc charge, giant stomp), animate the lunge on `hips`/body and return,
  or move the actor in code with a curve; this keeps VAT clips self-contained.
- Godot supports root motion (`AnimationTree.root_motion_track`) for heroes/bosses if a cinematic
  move truly needs it (e.g. Kraken lunge). Animate on the `root` bone in that case and mark which
  clips use it.

## 8. Readable, punchy animation for a phone screen

- **Timing (30 fps)**: run cycle 12-16 frames (2 steps), idle breathing 24-48, attack 10-18
  (anticipation 3-5 f, strike 1-3 f, hold 2-3 f, recovery 4-6 f), hit reaction 6-10, death 18-30.
- **Exaggerate poses** — 1.5x the rotation you'd use for realism; read the clip at 60 px tall.
- **Strong key poses, few in-betweens**; use *Constant* or very short eases on strikes for snap.
- **Squash & stretch** via bone scale is allowed (glTF exports scale tracks) but costs VAT nothing
  and skeletal very little.
- **Desync the crowd**: one run cycle is fine if each instance gets a random time offset (VAT shader
  per-instance offset). Make the cycle clean enough that offsets don't look glitchy.
- **Silhouette in motion**: weapon arcs should be wide and leave the body silhouette.
- **Death**: units fall away from the camera's view axis or pop into a puff (VFX hides the cut);
  hundreds of slow deaths would clutter — keep `die` short (<= 1 s) and fade/scale out.
- **Spawn**: a quick scale-pop clip (`spawn`, 6-10 f) makes gate multiplications feel good.
- **Retarget between families** in Blender rather than Godot when possible: Copy Rotation
  constraints from source to target armature, bake (*Object > Animation > Bake Action*, Visual
  Keying, Clear Constraints), then clean.

## 9. Export settings specific to animation

- Animation mode **Actions**; **Sampling Animations** on (required for constraints/IK to be baked).
- **Optimize Animation Size** on; **Force keeping channels** only if Godot needs a constant track.
- **Reset pose bones between actions** on (prevents un-keyed bones inheriting the previous clip).
- **Export Deformation Bones Only** on.
- Shape keys (Morph targets): avoid on crowd units; OK for boss faces. If used, Godot docs say
  enable *Export Deformation Bones Only* to avoid wrong shading.

## Sources

- glTF Blender IO exporter docs (animation modes, slots behavior, deform bones): https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/docs/blender_docs/scene_gltf2.rst
- Godot 4.8 retargeting 3D skeletons: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html
- Godot 4.8 node type customization (`loop`/`cycle`, `-noimp`): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/node_type_customization.html
- Godot 4.8 import configuration (animation FPS, Animation Library mode): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html
- Godot root motion (AnimationTree): https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html
- Blender 5.0 animation & rigging release notes: https://developer.blender.org/docs/release_notes/5.0/animation_rigging/
- Blender 5.2 animation & rigging release notes: https://developer.blender.org/docs/release_notes/5.2/animation_rigging/
- Blender bug report on Rigify DEF chains in engines: https://developer.blender.org/T57536
- Rigodotify: https://github.com/catprisbrey/Rigodotify
- GameRig: https://github.com/Arminando/GameRig
- RigPort: https://superhivemarket.com/products/rigport
- Blender manual, Rigify: https://docs.blender.org/manual/en/latest/addons/rigging/rigify/index.html
- Blender manual, weight paint tools: https://docs.blender.org/manual/en/latest/sculpt_paint/weight_paint/tools.html
