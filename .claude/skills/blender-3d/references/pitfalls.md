# Pitfalls checklist (Blender -> glTF -> Godot 4, mobile crowds)

Symptom -> cause -> fix. Scan this before debugging "it looks wrong in Godot".

## Transforms, scale, orientation
- [ ] **Model huge/tiny in Godot** -> Unit Scale != 1 or unapplied object scale -> Unit Scale 1.0, Ctrl+A > Scale, re-export.
- [ ] **Animations explode/stretch** -> armature object scale/rotation unapplied -> apply on armature *and* mesh before binding (re-bind if needed).
- [ ] **Character faces backwards** -> Blender -Y front becomes Godot +Z; `look_at` uses -Z -> `look_at(target, Vector3.UP, true)` or a 180° wrapper; never per-instance hacks.
- [ ] **Model floats / sinks** -> origin not at feet -> set origin to the base; lane tiles origin at entry edge.
- [ ] **Mirrored part has inverted normals** -> negative scale applied -> recalc normals (Shift+N), check Face Orientation overlay.

## Geometry and shading
- [ ] **Faceted look turned smooth (or vice versa)** after a 4.1+ upgrade -> Auto Smooth removed -> Shade Auto Smooth / Smooth by Angle modifier, or mark sharp edges.
- [ ] **Vertex count far above triangle count** -> flat shading + many UV islands split vertices -> smooth shading with marked sharps; merge UV islands into the same swatch where possible. Matters doubly for VAT (texture width = vertices).
- [ ] **Holes/see-through faces** -> backface culling on + flipped normals -> fix normals, don't just disable culling.
- [ ] **Everything double-sided in Godot (perf)** -> Backface Culling off in Blender material -> turn on, re-export.
- [ ] **Curves/text missing** -> glTF exports meshes only -> convert to mesh.
- [ ] **Hidden/inside faces costing triangles** -> delete faces under shields, feet soles, merged interiors.

## Materials and textures
- [ ] **Material looks different** -> node tree uses nodes glTF can't express (noise, color ramp, math) -> bake to palette/vertex color; or replace with Godot material.
- [ ] **Each model got its own copy of the material/texture** -> imported per-file materials -> map to shared `m_palette.tres` (Advanced Import or post-import script); export images NONE.
- [ ] **Palette colors bleed/shift** -> VRAM compression or mipmaps blending tiny swatches -> 16 px swatches, UVs centered, Lossless, maybe no mipmaps, nearest filter.
- [ ] **Vertex colors missing in Godot** -> exporter *Use Vertex Color = Material* and the material doesn't use them -> set *Active*, or use them via a Color Attribute node; `-vcol` material suffix.
- [ ] **Vertex colors appear when unwanted (tinting everything)** -> leftover color attribute exported -> delete it or set *None*.
- [ ] **Transparency wrong** -> alpha mode inferred from nodes (Blend unless a Round/cutoff node gives Mask) -> build the Mask setup or set in Godot.
- [ ] **Emission doesn't glow** -> glow disabled in Godot environment, or Mobile renderer glow off -> enable/test cost.

## Rigging and animation
- [ ] **Hundreds of extra bones in Godot** -> Rigify control/MCH bones exported -> *Export Deformation Bones Only*.
- [ ] **Skin glitches / spikes** -> >4 influences or unnormalized weights -> Limit Total 4 (2 for crowd), Normalize All.
- [ ] **A clip inherits pose from the previous clip** -> un-keyed bones -> *Reset pose bones between actions* on, key all bones at clip start.
- [ ] **Clip missing from export** -> Action has no users / not stashed -> Fake User + push to NLA; exporter mode Actions.
- [ ] **Clips merged weirdly or duplicated** -> slotted-action merging (4.4+) or name collisions -> one action per clip, one slot, unique names; *Merge Animation: Action*.
- [ ] **Loop has a hitch** -> last frame duplicates first -> Cyclic Animation / end range one frame before the repeat.
- [ ] **Clip doesn't loop in Godot** -> name doesn't start/end with `loop`/`cycle`, or suffix not recognized -> rename or set loop in post-import script.
- [ ] **Units slide forward then snap back** -> root motion in an in-place game -> keep root still (validator warns).
- [ ] **Shared animation looks broken on another unit** -> different rest pose/bone roll -> identical family skeleton, or Godot retarget with Rest Fixer.
- [ ] **Shape keys shading wrong** -> Godot docs: enable Export Deformation Bones Only when exporting shape keys.
- [ ] **Old script crashes on `action.fcurves`** -> removed in Blender 5.0 -> channelbag API (see `bpy-scripting.md`).

## VAT / crowds
- [ ] **Vertices scrambled** -> topology-changing modifier evaluated during bake, or VAT index UV not the second UV map -> apply Mirror etc. first; check UV order; validate with a debug color `UV2.x / vertex_count`.
- [ ] **Jitter/quantized motion** -> VAT texture compressed (Godot "Detect 3D" auto-switched to VRAM) or 8-bit PNG -> Lossless, Detect 3D disabled, EXR half.
- [ ] **Godot reads wrong row** -> image vertical flip (Blender bottom-up) -> bake script writes top-down; if using another tool, flip once, consistently.
- [ ] **VAT index off by one / wrong vertex on far LOD** -> mesh compression quantized UV2 -> disable mesh compression for VAT meshes; `round()` index.
- [ ] **Units vanish at screen edges while attacking** -> culling uses rest-pose AABB -> set mesh `custom_aabb` with margin.
- [ ] **All units animate in sync** -> no per-instance offset -> random `clip_start_time` in INSTANCE_CUSTOM.
- [ ] **Glitches after ~1 hour of play** -> shader `TIME` rollover (default 3600 s) -> drive `anim_time` uniform from script.
- [ ] **Texture too big on old devices** -> > 2048 texels in a dimension on GLES3/Compatibility -> wrap rows, lower bake fps, split clips.
- [ ] **OpenVAT stops working after a Blender update** -> extension lag (reported break with 5.2) -> pin Blender version, or use `vat_bake.py`.

## Export / import process
- [ ] **Helper objects appear in Godot** -> they're inside the export selection -> keep outside `EXPORT` or suffix `-noimp`.
- [ ] **Suffix ignored** -> Blender added `.001` after it -> rename; validator flags `.NNN`.
- [ ] **`.blend` import fails in Godot** -> Blender path wrong, non-official build, version mismatch -> set Editor Settings path; prefer exported `.glb`.
- [ ] **Godot imports the `.blend` sources you didn't want** -> `.blend` inside project -> move out, add `.gdignore`, or disable Blender import in Project Settings.
- [ ] **Re-export lost Godot-side tweaks** -> edits made in the imported scene -> use import settings, post-import scripts, or inherited/wrapper scenes; never edit imported resources directly.
- [ ] **Huge .glb** -> embedded duplicate textures, unused UVs/colors, shape keys, high sample rate -> images NONE, cleanup, Optimize Animation Size, 30 fps.

## Performance (verify on device)
- [ ] More than ~150 draw calls -> too many materials/surfaces, crowd not in MultiMesh -> merge materials (atlas), MultiMesh per unit type.
- [ ] Fill-rate bound in VFX-heavy moments -> big transparent quads -> tighter meshes, alpha scissor, fewer layers.
- [ ] Spikes when units spawn -> instancing scenes per unit -> pool, or MultiMesh instance count reserve.

## Sources

- Godot 4.8 available formats (Blender tips: culling, deform bones, emissive): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html
- Godot 4.8 node type customization (suffixes): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/node_type_customization.html
- glTF-Blender-IO docs (alpha modes, vertex color, animation options): https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/docs/blender_docs/scene_gltf2.rst
- Blender 5.0 API change log: https://docs.blender.org/api/5.0/change_log.html
- OpenVAT-for-Godot (limits, Blender 5.2 note, import settings): https://github.com/antzGames/OpenVAT-for-Godot
- Godot texture import (Detect 3D): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html
