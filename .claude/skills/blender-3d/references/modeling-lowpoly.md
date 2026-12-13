# Low-poly stylized modeling for a mobile crowd-runner

Goal: assets that read instantly from a high, behind-the-army portrait camera on a 6-inch screen,
at a triangle cost that lets hundreds of units and a boss share one frame.

## 1. Readability first (design constraints that drive modeling)

- **Camera test before detail.** Put a camera in the blockout file matching the game camera
  (portrait 9:19.5, high angle ~45-60° behind the army, FOV like the game). Judge every asset
  through it at the size it will actually appear (a crowd unit may be 30-60 px tall).
- **Silhouette > surface.** Units are identified by silhouette and color block: militia = round
  shield + spear, archer = bow arc + hood, knight = helmet plume + tower shield, mage = tall hat
  + staff orb. Exaggerate those parts 1.5-2x; delete anything smaller than a few pixels on screen.
- **Chunky proportions.** Big heads/hands/weapons (2.5-3.5 heads tall) survive downscaling.
- **Faction color blocking.** Player units share a team color region (cloak/shield) taken from a
  palette row, enemies use a contrasting set; this is a texturing decision but plan the faces now
  (a separate face loop for the team-color region).
- **Top surfaces matter most.** The camera sees shoulders, helmets, shields from above — spend
  polygons there, not on soles or chins.

## 2. Blockout

1. Scale reference: a `ref_scale_human-noimp` object (1.8 m capsule) and the lane width
   (e.g. 8-10 m) in every file. Unit scale 1.0, Metric, Length meters.
2. Block with primitives (cube/cylinder with 6-8 sides, UV sphere with 8x6). Low side counts are
   the style; a 6-sided cylinder reads as round at crowd size.
3. Check silhouette in the game camera with Workbench *Flat* lighting + *Single* color (pure
   silhouette), then with object colors.
4. For kits: block the lane at full length with placeholder gates/enemies to validate spacing and
   sightlines before modeling any piece.
5. Keep the blockout in the file (hidden collection `blockout`, outside `EXPORT`).

## 3. Modeling techniques for the style

- **Box modeling + Mirror modifier** (clipping on, bisect) for characters; apply Mirror before
  UV-packing only if the two halves must differ in UV (palette atlases usually don't care — mirrored
  halves can share the same atlas spot).
- **Faceted vs smooth.** Two common looks:
  - *Flat/faceted*: Shade Flat. Every face gets its own vertices on export (3 verts per tri worst
    case) — vertex count can be ~2-3x higher than smooth. Fine for props, costly for VAT (VAT
    texture width = vertex count). For VAT units, prefer smooth shading + a few marked sharp edges,
    or compute flat normals in the Godot shader from screen-space derivatives (see VAT reference).
  - *Soft stylized*: Shade Auto Smooth (Blender 4.1+: the modifier-based *Smooth by Angle*, ~30-40°)
    plus Mark Sharp on key creases. Apply or keep the modifier — export has Apply Modifiers on.
- **Bevel sparingly**: one-segment bevels on silhouette edges catch light and read as stylized;
  don't bevel small details.
- **N-gons and triangles**: fine on rigid parts; glTF export triangulates everything anyway. Use
  quads only where joints bend so you control how loops deform. Triangulate (modifier, Beauty) on
  deforming parts if you need deterministic triangulation identical to what you previewed.
- **Weapons/shields as separate objects while modeling** (easy swaps between unit types), joined into
  the body mesh for VAT crowd units (one mesh = one draw), parented to a bone for heroes/bosses.
- **Decimate** (Collapse/Planar) to hit budget on props and LODs; never on hand-made deforming topology.
- **Remove hidden faces**: inside of shield-arm contact, bottom of feet hidden by ground, interior
  faces of merged parts. Each is free triangles.

## 4. Topology for deformation (rigged characters)

- **Joint loops**: 2-3 edge loops around elbows/knees (one at the joint center, one on each side for
  volume), 1-2 around shoulders, hips, neck. Crowd units with 300-700 tris get ~2 per joint; heroes 3.
- **Shoulders** are the hardest area — put a loop that follows the deltoid diagonally; keep arm
  poly flow continuous into the torso.
- **Rigid parts** (helmets, pauldrons, shields, weapons) need *no* deformation loops: weight them 100%
  to one bone; they will look crisper than skin deformation and cost less.
- **Faces**: no facial rig for units. Heroes/bosses: eyes as separate geometry or texture; a jaw bone
  at most (dragon/hydra mouths).
- **Rest pose**: A-pose (arms ~45°) deforms shoulders better than T-pose for stylized characters;
  pick one pose for the whole family since shared animations require identical rest poses.
- **Bind check**: after weighting, pose extremes (arm up, deep crouch, attack wind-up) and fix
  candy-wrapper twists with an extra loop or twist weighting rather than adding bones.

## 5. Budgets by class (triangles after triangulation)

See SKILL.md for the table. Practical notes:
- Measure with the Statistics overlay (Viewport Overlays > Statistics) — it shows triangles of the
  evaluated mesh; or run `scripts/validate_assets.py` which counts evaluated triangles.
- Count **vertices too**: GPU cost and VAT texture width depend on exported vertex count, which
  grows with UV seams, hard edges and flat shading. Rough rule for palette-atlas units: exported
  vertices ~= 0.7-1.2x triangle count when smooth; up to 3x when fully flat-shaded.
- Hydra: each head is a bone chain on one skinned mesh, not N separate meshes (fewer draws);
  regrowth = scale bones from 0.
- Siege Giant / Bone Dragon: spend triangles on silhouette parts visible from behind/above
  (spine ridge, wings), keep undersides crude.

## 6. LODs

Godot 4 can **generate LODs automatically on import** (Import dock > Meshes > Generate LODs) and
picks them by screen size; this is the default for heroes, bosses, props and kit pieces.
Hand-made LODs are still useful for:
- **Crowd VAT meshes**: the MultiMesh shader reads the VAT by a per-vertex index stored in UV2.
  Godot's auto LOD only builds simplified *index* buffers over the same vertices, so the VAT
  lookup should still work, but simplification is based on the rest pose and can collapse joints
  badly. Safer: author `unit_X_LOD1` (~40-50% tris) by hand or Decimate, bake its own VAT, and
  use a second MultiMesh for far units (the camera layout makes "far" mostly the back of the army
  and distant enemies). Treat this as a profiling decision, not a default.
- **Background trees/rocks**: LOD1 as a crossed-quad or single-card imposter.

Godot also has visibility ranges (HLOD-style fade between nodes) usable for kit sections.

## 7. Modular kits for lanes and environments

The runner lane is a sequence of segments streamed in front of the camera, so the environment is
a kit, not a level.

- **Grid**: pick a module (e.g. 2 m) and lane-tile length (e.g. 16 or 20 m). Every tile starts and
  ends on the same cross-section profile so tiles of any biome theme connect.
- **Pivot**: tile origin at the center of the entry edge, at road height (z = 0). Godot code places
  tile N+1 at tile N's origin + length along forward. Props: origin at base center.
- **Snapping**: Snap to Increment with absolute grid alignment; use the Array modifier for
  fences/railings/rows of pillars then apply or keep (exported evaluated).
- **Variants**: `lane_forest_straight_a`, `_b`, `_bridge`, `_gate_socket`, `_boss_arena`. Sockets
  for gameplay (gate positions, prop spawn points) as Empties named `socket_gate_0` — Godot imports
  them as Node3D markers (enable *Custom Properties* to carry extra metadata as glTF extras).
- **One shared atlas across the whole kit** → the entire visible lane can be a handful of draw calls.
  Put kit pieces you repeat a lot (trees, rocks, torches) into Godot MultiMeshes.
- **Collision**: gameplay probably only needs the lane plane and walls; author simple boxes named
  `*-colonly` (Godot replaces them with StaticBody3D shapes) rather than `-col` on detailed meshes.
- **Bridges/Kraken arena**: keep collision separate from visuals so visuals can be broken/animated.
- **Skirt geometry**: since the camera is high, hide the world edge with cliffs/trees that are
  backface-culled and have no back faces.
- **Biome swaps**: same kit topology, different palette atlas row (Elven forest greens, Dwarf mine
  ochres, Undead marsh desaturated teal, Dragon peaks warm reds) → one mesh, many themes by
  swapping a texture or shifting UVs in a shader.

## 8. Clean-up before handoff

- Merge by distance (M > By Distance) with a tiny threshold; check for non-manifold where it matters.
- Recalculate normals outside (Shift+N), check Face Orientation overlay.
- Delete unused UV maps, color attributes, vertex groups, shape keys, materials (File > Clean Up >
  Purge Unused Data).
- Apply transforms; origin placement as above.

## Sources

- Godot 4.8 import configuration (Generate LODs, shadow meshes): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html
- Godot mesh LOD docs: https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html
- Godot visibility ranges: https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html
- Unity legacy guide, modeling characters for optimal performance: https://docs.unity3d.com/462/Documentation/Manual/ModelingOptimizedCharacters.html
- Android geometry optimization guidance: https://developer.android.com/games/optimize/geometry
- 80.lv, crafting a low-poly model kit: https://80.lv/articles/001agt-002mrs-crafting-a-low-poly-model-kit
- Sketchfab art spotlight, modular environment hexes: https://sketchfab.com/blogs/community/art-spotlight-modular-environment-hexes
- Blender manual, modeling: https://docs.blender.org/manual/en/latest/modeling/index.html
