// hit_flash_overlay.gdshader -- additive flash layered over ANY material (StandardMaterial3D imports included).
// Assign to GeometryInstance3D.material_overlay only while flashing, then set it back to null:
//   mesh.material_overlay = FLASH_MAT          # preloaded, shared
//   mesh.set_instance_shader_parameter("flash", 1.0)
//   create_tween().tween_method(func(v): mesh.set_instance_shader_parameter("flash", v), 1.0, 0.0, 0.12)
//   ...then mesh.material_overlay = null
// An overlay is a second draw of the mesh, so never leave it attached at flash = 0.
// Pre-warm: keep one hidden mesh with this overlay in the loading scene so its pipeline is compiled.
// (Shaders you own -- toon_rim, crowd_unit -- have the flash built in and need no overlay.)
// Renderers: all. Original code.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec4 flash_color : source_color = vec4(1.0, 0.95, 0.9, 1.0);
uniform float fresnel_boost : hint_range(0.0, 2.0) = 0.6; // brighter silhouette reads as "impact"
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = flash_color.rgb * flash * (0.8 + fres * fresnel_boost);
}
