# UVs, texturing and materials for stylized mobile (Blender -> glTF -> Godot 4)

Default strategy for this game: **one shared palette/gradient atlas texture, one material, flat
or vertex-color-tinted color, no normal maps**. That gives near-zero texture memory, perfect
batching (every unit/prop/kit piece can share the same material), and a consistent art direction.
Detail textures and bakes are exceptions reserved for heroes and bosses.

## 1. Palette / gradient atlas texturing

How it works: a small image (e.g. 256x256 or 512x512) is a grid of color swatches; some swatches
are vertical gradients (dark at bottom, light at top, or warm-to-cool). Each face's UVs are scaled
down and placed inside the swatch whose color it should have. No painting, no seams to hide.

Authoring the palette:
- Grid of **square swatches of at least 8x8 px** (16x16 is safer) so mipmaps and texture
  compression can't bleed neighbor colors. Leave a spare row/column for future colors.
- Organize by meaning: rows per material family (skin tones, metals, wood, cloth, foliage, stone,
  magic/emissive), columns for light-to-dark ramps. Put the **team colors** in a dedicated row so a
  shader or palette swap can recolor factions/cosmetics.
- Gradient swatches: give height-based shading for free (map a tree trunk's UVs vertically across
  a dark-to-light gradient → baked "ambient occlusion" look).
- Biome variants: same layout, different colors (`palette_forest.png`, `palette_marsh.png`) — the
  kit meshes don't change.

UV workflow in Blender:
1. Mark seams only where needed (or none — for flat colors any projection works).
2. Select faces of one color → UV > *Project from View* or *Smart UV Project* → scale the island
   down to a tiny size (S 0) → move it into the center of the target swatch. Scaling to a point
   gives a perfectly flat color; scaling to a vertical line along a gradient swatch gives a gradient.
3. Use the UV editor with the palette image displayed and *UV Sync Selection* off.
4. Helpers: free add-on **UV-Colorize** (palette material + click-to-assign), paid **HueAtlas**
   (faces remember swatches even if you reorganize the palette). Verify add-on compatibility with
   your Blender version first.

Godot import settings for the palette PNG (Import dock):
- Compression: **Lossless** (or VRAM Compressed only if swatches are >=16 px and you've tested for
  color shift; ETC2/ASTC blocks are 4x4+ texels and can blend neighbors).
- Mipmaps: on is fine with big swatches and centered UVs; if colors smear at distance, turn
  mipmaps off for the palette.
- Filter: Nearest in the material (`texture_filter`) gives crisp swatch edges.

## 2. Texel density (when you do use painted textures)

Only relevant for heroes/bosses/hero props with painted detail. Suggested targets on mobile:
- Hero and boss: ~256 px/m (a 1.8 m hero fits a 512 texture with room).
- Big environment pieces seen up close: 64-128 px/m.
- Keep density consistent within a class so nothing looks blurrier than its neighbor.
Blender has no built-in texel density readout; the *Texel Density Checker* add-on provides one.
Check that your copy supports your Blender version.

## 3. Vertex colors (Color Attributes)

Blender calls them *Color Attributes* (since 3.2). Uses here:
- **Baked AO / gradient tint** multiplied over the palette (cheap depth on units and kit pieces).
- **Per-part masks** for shader effects: e.g. R = team-color mask, G = emissive rune mask, B = wind
  sway weight for foliage, A = hit-flash mask. A shader then reads `COLOR` in Godot.
- **VFX**: alpha falloff along a slash arc or ring edge.

Export rules:
- The glTF exporter's **Use Vertex Color** option: *Material* (default) exports COLOR_0 only when
  the material actually uses a Color Attribute node — glTF spec treats COLOR_0 as a base color
  multiplier. *Active* exports the active color attribute even if no material uses it (use this
  when the color is a data mask for a custom Godot shader). *Name* picks a specific attribute.
  *Export all vertex colors* writes extra sets as COLOR_1, COLOR_2...
- In Godot, vertex color as albedo is a material flag (`vertex_color_use_as_albedo`). The `-vcol`
  import suffix on a material name forces it; a custom shader just reads `COLOR`.
- Store masks as linear data: be aware Blender color attributes may be byte (sRGB) or float;
  use *Float* / *Linear* when values are data, and verify Godot's sRGB flag on the material.

## 4. Baking — when it's worth it on mobile

| Bake | Worth it? | How |
|---|---|---|
| AO into **vertex colors** | Yes for kit pieces, big props, bosses | Cycles > Bake > Ambient Occlusion, Output Target *Active Color Attribute*. Multiply in material. Zero runtime cost. |
| AO into texture | Rarely — needs unique UVs, breaks shared atlas | Only for heroes/bosses with their own texture. |
| Normal map (high->low) | Usually no for this style | Costs tangents per vertex, texture memory, fragment ALU. Consider only for a boss's hero surface. |
| Lighting into palette (gradient) | Yes, by design | Gradient swatches fake light/AO for free. |
| Curvature / edge wear | Only for painted hero textures | Bake then paint over. |
| Lightmaps (UV2) | Probably no | Lanes are procedurally assembled and moving; use Godot's sun + ambient. |

Bake tips (Cycles): Selected to Active with cage/extrusion for high->low; set samples low for AO
(32-64); bake target must be selected in the node tree (image texture node active) or Color
Attribute active; denoise AO bakes are often unnecessary at low res.

## 5. Materials: what survives glTF export

The glTF exporter reads the Principled BSDF (and a few helper nodes) and converts it to glTF PBR
metallic-roughness + extensions. Godot then converts glTF materials to `StandardMaterial3D`.

| Blender (Principled BSDF / nodes) | glTF | Godot StandardMaterial3D | Notes |
|---|---|---|---|
| Base Color (value or Image Texture) | baseColorFactor / Texture | Albedo | Image must connect (optionally via Mix with Color Attribute) — arbitrary node math is lost. |
| Color Attribute node multiplied into Base Color | COLOR_0 | Vertex color as albedo | Use the Mix (Multiply) node pattern the exporter recognizes. |
| Metallic, Roughness (values or packed texture B/G) | metallicRoughness | Metallic / Roughness | Stylized: Metallic 0, Roughness 0.7-1.0. |
| Normal Map node | normalTexture | Normal map | Needs tangents. |
| Emission color + strength | emissive (+ KHR_materials_emissive_strength when >1) | Emission (+ energy) | Runes, mage orbs, gate glyphs. Emission > 1 needs glow/bloom to read. |
| Alpha input | alphaMode | Transparency | Opaque by default; **Mask** requires a Math Round / cutoff node on Alpha; anything else becomes **Blend**. |
| AO | occlusionTexture | AO | Only through a custom *glTF Material Output* node group (the Principled AO isn't a socket). |
| Backface Culling (material settings) | doubleSided = !culling | Cull mode | Turn culling ON, otherwise Godot imports cull disabled. |
| Image Texture mapping via Mapping node (offset/scale/rotation) | KHR_texture_transform | UV1 offset/scale | Simple transforms only. |
| Specular, Clearcoat, Sheen, Transmission, IOR, Volume, Anisotropy, Dispersion | various KHR_ extensions | partially | Godot ignores or approximates several; don't rely on them on mobile. |
| Unlit (specific node setup the exporter recognizes) | KHR_materials_unlit | Shading mode Unshaded | Easier: set Unshaded in Godot (material override). |
| Arbitrary node trees (noise, color ramps, math, Geometry Nodes shading) | **lost** | — | Bake to texture or vertex color first. |
| World lighting, area lights, Eevee-only settings, Render Method | **lost** | — | Lighting is set up in Godot. |

Practical policy:
- In Blender, a material named `M_palette`: Image Texture (palette) -> Principled Base Color,
  Metallic 0, Roughness 0.85, culling on. All stylized assets use it.
- In Godot, **don't use the imported per-file material copies**. Create one
  `materials/m_palette.tres` (StandardMaterial3D or a ShaderMaterial) and map it in the import
  settings (Advanced Import > Materials > use external) or via the post-import script, so every
  model shares one material resource (required for batching and easy art-direction changes).
- Export option *Images: None* + Godot-side material assignment avoids duplicating the palette PNG
  inside every `.glb`.

Godot-side shading for mobile (set on the shared material):
- Specular mode Disabled or Toon, Diffuse Toon or Lambert for a stylized look.
- Shading Mode **Per-Vertex** is a cheap option for crowd materials (lighting computed per vertex).
- Unshaded + gradient swatches + a fake directional tint in a custom shader is the cheapest of all.
- Rim light / hit flash / team color: implement in one shared `ShaderMaterial` reading vertex-color
  masks and per-instance data (`INSTANCE_CUSTOM` for MultiMesh).

## Sources

- glTF Blender IO exporter documentation (materials, vertex color options, extensions): https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/docs/blender_docs/scene_gltf2.rst
- Godot 4.8 available formats (backface culling note, Blender tips): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html
- Godot 4.8 node type customization (`-vcol`, `-alpha` material suffixes): https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/node_type_customization.html
- Godot StandardMaterial3D docs: https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html
- itch.io devlog, implementing low-poly style (palette atlas): https://itch.io/blog/1127405/blog-implementing-low-poly-style-in-game-dev
- UV-Colorize add-on: https://github.com/RouBroeck/UV-Colorize
- HueAtlas: https://superhivemarket.com/products/hueatlas
- Texture Gradient Palette pack (gradient-atlas approach): https://tenebra23.itch.io/texture-gradient-palette
- Blender manual, render baking: https://docs.blender.org/manual/en/latest/render/cycles/baking.html
- Blender manual, color attributes: https://docs.blender.org/manual/en/latest/modeling/meshes/properties/object_data.html
