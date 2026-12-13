# VFX assets made in Blender for a mobile Godot game

Readability pillar: effects must say *what happened and where* in a split second on a small
screen (gate pickup, AoE radius, boss breath sweep telegraph, fire vs holy damage). Mobile
constraints: **overdraw** (large transparent quads stacked on each other) is the main cost, not
triangles. Keep effect meshes tight around the visible shape and use additive or alpha-clipped
materials sparingly.

## 1. The toolbox: mesh + animated shader

Most stylized effects are a simple mesh with UVs laid out so that one shader can animate a gradient
or mask along U or V. Blender's job is the mesh and its UVs (and sometimes vertex colors).

| Effect | Mesh | UV layout | Animated in Godot by |
|---|---|---|---|
| Sword/axe slash arc | partial ring strip (90-200°), 12-24 segments, 1-2 rows; tapered width | U along the arc 0->1, V across the width | scrolling U offset / dissolve threshold on a gradient mask; scale/rotate the node |
| Spell ring / AoE telegraph | flat ring or disc, 24-48 segments | U around (0..1), V radial (inner 0 -> outer 1) | V-based edge glow, U-scroll for runes, scale-in tween |
| Shockwave (stomp, Holy Nova) | flat ring or short open cone | V radial | expanding scale + fading alpha |
| Beam / breath sweep | open cylinder or cross of two quads, 6-8 sides | U along length, V around | U-scroll noise, length scale |
| Meteor trail / projectile | stretched cone or cross-quads | U along length | U-scroll + vertex-color fade at tail |
| Gate glow / rune plane | quad with rune mask texture | 0..1 | pulse emission |
| Pickup burst / hit spark | 4-8 point star or flat card | 0..1 | flipbook or scale pop |
| Ground decal (crater, scorch) | quad slightly above ground | 0..1 | fade out |

Modeling tips:
- **Spin tool / Screw modifier** for arcs and rings (set angle and steps), **Curve + bevel** for
  arcs with custom profiles, then convert to mesh (curves do not export to glTF).
- **Taper** slash arcs (start thin, thick in the middle, thin at the end) by scaling edge loops,
  or put the taper in vertex color alpha so the shader multiplies it.
- **Vertex colors** for falloff: alpha 0 at the ends/edges, 1 in the body; RGB as a mask channel.
  Export with *Use Vertex Color: Active* if no Principled input uses them (they are data for a
  custom Godot shader).
- **Pivot** where the effect originates: slash arcs at the character's center, rings at their
  center on y = 0, beams at the emitter.
- **Unwrap with Follow Active Quads** on strips to get straight, evenly spaced U.
- Keep triangle counts tiny (20-300). Overdraw dominates; a thinner mesh with fewer transparent
  pixels beats a cheap quad covering half the screen.
- Name meshes `vfx_<effect>` and export them in one `vfx_kit.blend` -> one `.glb` per effect, or a
  single `vfx_kit.glb` with all meshes and pick them out in Godot.

## 2. Materials for effects (Godot side)

Effects use custom `ShaderMaterial`s in Godot, not imported glTF materials. Export with
`export_materials='PLACEHOLDER'` (or NONE) and assign Godot materials.

Typical shader parameters: `render_mode unshaded, blend_add` (or `blend_mix` with alpha),
`cull_disabled` only for thin strips seen from both sides, `depth_draw_never`; uniforms for
`progress` (0..1 animated by an AnimationPlayer/Tween), gradient texture (GradientTexture1D),
noise texture, color. One shader can drive slash arcs, rings and beams with different meshes.

Mobile tips:
- Prefer alpha **scissor** (cutout) for chunky stylized shapes — no sorting, less blending cost.
- Limit full-screen-sized transparent layers to one at a time (boss breath).
- Emission > 1 only matters if glow is enabled; on Mobile renderer glow costs a few ms — test.

## 3. Trails: baked mesh vs Godot Trail3D

Godot **4.8 added a native `Trail3D` node** (sword swipes, exhaust, tracks). For weapon trails that
follow animated motion (hero sword, Battlemage staff), prefer `Trail3D` attached to a bone via
`BoneAttachment3D` — no Blender asset needed beyond a gradient texture.
Use a baked arc mesh (above) for **crowd units** (hundreds of attacks; one shared mesh in a
MultiMesh or pooled instances is cheaper and fully art-directed) and for stylized swooshes that
should look identical every time. Check the 4.8 docs for Trail3D's exact properties.

## 4. Flipbook textures

When a mesh+shader can't do it (explosion puffs, magic sparkles, smoke, lightning):

1. **Make the animation in Blender**: EEVEE (fast) with emission shaders; geometry nodes or
   simulation for puffs; or simple animated meshes. Camera orthographic, square, framing the
   effect with margin. Film > **Transparent** on.
2. **Resolution**: 64-128 px per frame for crowd-scale effects, 256 px for hero/boss effects.
   16 frames (4x4) is the default budget; 8 frames (4x2) for small sparks; 36-64 only for hero
   moments.
3. **Render** PNG RGBA to `//render/<effect>/####.png` (Render > Render Animation).
4. **Pack** with `scripts/flipbook_pack.py --cols 4` -> `<effect>_4x4.png` (512x512 for 16 frames
   of 128 px).
5. **Godot**: StandardMaterial3D with Billboard Mode = *Particle Billboard*, Particles Anim
   H Frames / V Frames = grid, on a GPUParticles3D/CPUParticles3D with Animation Speed; or a custom
   shader that picks the frame from a `progress` uniform/instance data.
6. **Import**: VRAM compressed is fine for soft effects (they hide artifacts); keep mipmaps on to
   avoid shimmering on small far billboards; use premultiplied-alpha or additive blending to avoid
   dark halos on transparent edges.

Alternative to rendering: paint frames in a 2D tool, or use free/purchased stylized flipbooks
(check licenses).

## 5. Effect-specific notes for this game's design

- **Rune gates**: the gate frame is a mesh (prop budget); the number/text is a Godot `Label3D` or
  a texture atlas of digits, not modeled geometry. Positive/negative states via shader color.
- **AoE telegraphs** (Siege Giant boulders, Bone Dragon sweep): ground rings/arcs with a filling
  `progress` (wedge masked by U), drawn above ground with depth test, high contrast red/orange.
- **Unit conversion (cultists)**, **reassembly (skeletons)**, **regrowth (hydra)**: short shader
  effects on the unit material (dissolve by noise, color flash) rather than separate meshes.
- **Element runes on arrows** (`+Fire`): projectile mesh variants share one mesh; element = color +
  tiny trail.

## Sources

- Godot 4.8 release coverage (Trail3D, texture streaming): https://www.gamingonlinux.com/2026/12/godot-4-8-is-out-with-built-in-3d-trails-and-texture-streaming-to-save-vram/
- Godot 4.8 release coverage (Trail3D): https://linuxiac.com/godot-4-8-game-engine-released-with-texture-streaming-native-3d-trails/
- Godot StandardMaterial3D (billboard, particles anim): https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html
- Godot particle systems: https://docs.godotengine.org/en/stable/tutorials/3d/particles/index.html
- Godot spatial shader reference (render modes): https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
- glTF-Blender-IO docs (vertex color export, curves not exported): https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/docs/blender_docs/scene_gltf2.rst
- Blender manual, Screw modifier: https://docs.blender.org/manual/en/latest/modeling/modifiers/generate/screw.html
- Blender manual, film transparent: https://docs.blender.org/manual/en/latest/render/cycles/render_settings/film.html
