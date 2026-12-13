# Stylized lighting: toon, rim, outlines, fake shadows

Target look: low-poly, readable, painterly-clean fantasy. Flat-ish color fields, 2–3 light bands, tinted
shadows, a bright rim that separates characters from the lane, and outlines only on important things.

Recipes: `shaders/toon_rim.gdshader`, `shaders/outline_inverted_hull.gdshader`, `shaders/blob_shadow.gdshader`,
and the per-vertex variant in `shaders/crowd_unit.gdshaderinc`.

## 1. Three ways to get toon lighting in Godot 4

| Approach | How | Pros | Cons | Use for |
|---|---|---|---|---|
| Built-in modes | `render_mode diffuse_toon, specular_toon;` or StandardMaterial3D *Diffuse Mode: Toon* | no custom code, works with all Godot lights and shadows | little control (no ramp, no tinted shadow) | quick props, prototypes |
| Custom `light()` | write `DIFFUSE_LIGHT`/`SPECULAR_LIGHT` yourself | full control, works with real lights and shadows, multiple lights | runs per light per pixel | hero, bosses, big enemies, props (`toon_rim`) |
| Unshaded + fake light | `render_mode unshaded;` and compute N·L against a uniform sun direction | cheapest: no light loop or shadow lookups. Can run per vertex | ignores scene lights (spell point lights won't affect it unless you fake that too) | **crowds** (`crowd_unit`, `vat_crowd`), distant scenery |

Keep the sun direction consistent between real and fake lighting. Set the crowd shader's `sun_dir_world` from the
DirectionalLight3D: `-light.global_transform.basis.z` points *from* the light, so the direction toward the sun is
`+basis.z`. A `global uniform` keeps every shader in sync.

## 2. Writing a toon `light()`

```glsl
void light() {
    float ndl = dot(NORMAL, LIGHT);                                   // view space, -1..1
    float lit = smoothstep(threshold - soft, threshold + soft, ndl);  // or a ramp texture lookup
    lit *= smoothstep(0.45, 0.55, ATTENUATION);                       // band the shadow edge too
    vec3 light_rgb = LIGHT_COLOR / PI;                                // Godot 4 LIGHT_COLOR includes PI
    DIFFUSE_LIGHT += mix(shadow_tint * 0.35, vec3(1.0), lit) * light_rgb;   // += : lights accumulate
}
```

Key points:
- Use **`+=`**. `light()` runs once per light, and the results add.
- `ATTENUATION` holds distance falloff and shadowing. Banding it with a narrow smoothstep keeps shadow edges
  crisp and toon-like. For omni and spot lights, consider `if (!LIGHT_IS_DIRECTIONAL)` to use a softer band.
- Albedo is applied by the engine (outside `light()`), so don't multiply `ALBEDO` into `DIFFUSE_LIGHT`.
- Ambient comes from the Environment (sky or color). For a stylized look set
  *Environment > Ambient Light > Source: Color* to a mid-value cool color. Either the light bands or the ambient
  should carry the shadow tint, not both.
- **Ramp textures** give artists control: a `GradientTexture1D` with Constant interpolation gives hard bands,
  and 3–4 stops give a "light / mid / shadow / core shadow" look. Sample it with
  `texture(ramp, vec2(ndl * 0.5 + 0.5, 0.5))`, with `repeat_disable` so the ends don't wrap.
- **Toon specular.** Use `step(1 - size², dot(N, normalize(L + V)))` and mask it by `lit`. Keep it small and
  use it on metal only (knights, dwarves).
- **Vertex shading override.** `light()` doesn't run with `render_mode vertex_lighting` or when *Rendering >
  Shading > Overrides > Force Vertex Shading* is on. The spatial docs say that setting is on by default on
  mobile, but the current ProjectSettings reference shows it as `false` with no `.mobile` override (only
  `force_lambert_over_burley.mobile = true`). Verify in the project's settings and on a device.

## 3. Rim light

Two flavors:
1. **Lit rim** (in `light()`): `fresnel × mask by N·L`. It reads as light wrapping around the silhouette from the
   sun side. This is the main character-separation tool in `toon_rim`.
2. **Ambient or "team" rim** (in `fragment()` → `EMISSION`, or added to ALBEDO when unshaded): constant
   fresnel. Use it for selection highlights, enchantments (rune glow in `crowd_unit`), and undead or ghost enemies.

Banded rim: `smoothstep(1 - width, 1 - width + 0.05, fresnel)` gives a crisp toon rim instead of a soft glow.

**Godot's built-in `RIM`/`RIM_TINT`** outputs exist for the standard lighting model. In a custom `light()` you
write the rim yourself.

## 4. Outlines

| Technique | How | Cost on mobile | Quality | Verdict |
|---|---|---|---|---|
| **Inverted hull** | second pass of the mesh, expanded along normals, front faces culled, flat color | 2× vertex work, +1 draw per mesh. No full-screen cost | clean silhouettes, constant pixel width possible. Misses inner creases. Breaks on split normals | **use** for hero, bosses, gates and pickups |
| Post-process edge detect | full-screen pass over depth (and normals) | needs the depth texture: breaks the Mobile subpass, plus a full-screen pass, plus a 3×3 or more sample kernel | catches everything, including inner lines | **avoid on mobile** |
| Fresnel "outline" | dark rim from N·V | free | mushy and inconsistent on flat faces | fine for tiny distant units |
| Baked lines | lines drawn into textures or modeled as geometry (Guilty Gear Xrd style inner lines) | free at runtime | best for authored detail | detail lines on hero and boss textures |

**Inverted hull details** (`outline_inverted_hull.gdshader`):
- Attach as the main material's `next_pass`, or as `material_overlay` to outline any mesh.
- Expand in **clip space** by `normal_clip × width_px × 2 / VIEWPORT_SIZE × w` for a constant pixel width
  regardless of distance. Clamp to a maximum world width so close-ups don't balloon.
- **Low-poly flat shading problem.** Hard edges have split vertex normals, so the hull tears into separate
  shells. Fix: in Blender, bake *smoothed* normals into the vertex color (rgb = n × 0.5 + 0.5) and enable
  `use_color_normals`. Alternatively use a dedicated smoothed outline mesh, or store them in `CUSTOM0` via glTF.
- Outline color: a dark, saturated version of the dominant hue, or one dark purple-brown for everything. Never
  pure black.
- Don't outline the crowd. 600 units × 2 passes is wasted vertex work, and outlines at small sizes turn the
  crowd into visual noise. Use team color and rim for separation instead.
- The Guilty Gear Xrd GDC 2015 talk (Motomura) is the classic deep dive on inverted hull lines, vertex-color
  line-width control and hand-tuned normals for toon shading.

## 5. Shadows for hundreds of units

- **Real shadows:** one DirectionalLight3D. Use *Directional Shadow Mode: Orthogonal* (single split, cheapest) or
  PSSM 2 splits, a short `shadow_max_distance` (the camera only sees ~30–40 m of lane), and a 2048 shadow atlas.
  Only the hero, bosses, big enemies, gates and large props cast shadows.
- **Crowd units: `cast_shadow = OFF`**, plus **blob shadows**: a MultiMesh of small flat quads at the units' feet
  with a radial falloff (`blob_shadow.gdshader`). It costs one extra instanced draw with tiny blended quads, and
  it reads well from the high runner camera.
- Blob tips: color the shadow a dark cool hue at 40–50% opacity. Scale it with unit size. Fade it (instance color
  alpha) when units jump or die. Sync the transforms from the same buffer pass that writes the unit MultiMesh.
- **Contact readability.** Blobs also anchor units to the ground, which matters for depth perception in a
  top-down-ish view, especially for flying harpies (a blob under a flyer shows its lane position).
- Baked lighting (LightmapGI) is supported on Mobile for static set dressing, and bakes in the editor only.
  Consider it for realm props if dynamic shadows cost too much.

## 6. Ambient, fog and color grading for style

- Use flat color ambient per realm: Elven forest green-cyan, Dwarven mines warm orange, Undead marsh sickly green,
  Dragon peaks cold blue. Tint shadows toward the ambient hue.
- Environment depth fog in the realm's sky color hides the far lane edge and the pop-in of the next chunk. Keep
  VFX and telegraphs `fog_disabled` so they stay readable.
- Tonemapping: use Linear or a gentle filmic curve for stylized color. Test emission brightness under the chosen
  tonemapper, because bright VFX can desaturate.
- Mobile's default 10-bit color buffer has limited HDR range. Very high emission values clip, so tune glow with
  moderate emission (about 1.5–4). See `vfx-particles.md`.

## Sources

- Godot docs, Spatial shaders (light() built-ins, render modes, vertex shading note): https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
- Godot ProjectSettings.xml (force_vertex_shading, force_lambert_over_burley.mobile): https://github.com/godotengine/godot/blob/master/doc/classes/ProjectSettings.xml
- Godot PR #83360 "Implement vertex shading" (4.4): https://github.com/godotengine/godot/pull/83360
- Godot docs, Standard Material 3D (toon diffuse/specular modes): https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html
- Godot docs, 3D lights and shadows: https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html
- Godot docs, Overview of renderers (light limits per mesh): https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- GDC 2015, Junya C. Motomura, "GuiltyGearXrd's Art Style: The X Factor Between 2D and 3D": https://gdcvault.com/play/1022031/GuiltyGearXrd-s-Art-Style-The
- Arc System Works, Guilty Gear toon line control techniques (lecture slides): https://docswell.com/s/ASW_Academy/5LVY67-GG-Toonline-Eng
