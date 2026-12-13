// fresnel_shield.gdshader -- magic barrier bubble (Paladin Shield Wall, boss wards, troll regen aura).
// Mesh: SphereMesh (or a half-sphere / curved wall). Additive, so draw order doesn't matter and it
// brightens rather than hides what's behind it.
// Hits: per instance, one ripple at a time:
//   shield.set_instance_shader_parameter("hit_pos", shield.to_local(hit_world_pos).normalized())
//   shield.set_instance_shader_parameter("hit_t", 0.0) and tween 0 -> 1 over ~0.4 s
// Optional soft intersection glow where the shield cuts the ground/units needs the depth texture.
// On the Mobile renderer reading DEPTH breaks the render pass (subpass) and forces a full depth
// copy -- leave SHIELD_DEPTH_INTERSECTION undefined on phones unless profiling says it's fine.
// Renderers: all. Original code.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

// #define SHIELD_DEPTH_INTERSECTION

#include "fw_common.gdshaderinc"

uniform vec4 shield_color : source_color = vec4(0.35, 0.75, 1.0, 1.0);
uniform float base_strength : hint_range(0.0, 1.0) = 0.06;   // faint fill facing the camera
uniform float fresnel_power : hint_range(0.5, 8.0) = 3.0;
uniform float fresnel_strength : hint_range(0.0, 3.0) = 1.2;
uniform float hex_scale = 9.0;
uniform float hex_line : hint_range(0.0, 0.2) = 0.04;
uniform float hex_strength : hint_range(0.0, 2.0) = 0.35;
uniform float ripple_width : hint_range(0.01, 0.5) = 0.15;
uniform float ripple_strength : hint_range(0.0, 4.0) = 2.0;
instance uniform vec3 hit_pos = vec3(0.0, 0.0, -1.0); // unit vector, local space
instance uniform float hit_t : hint_range(0.0, 1.0) = 1.0;   // 1 = no active ripple
instance uniform float shield_alpha : hint_range(0.0, 1.0) = 1.0; // fade in/out

#ifdef SHIELD_DEPTH_INTERSECTION
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float intersect_width = 0.25;
#endif

varying vec3 v_local_dir;

void vertex() {
	v_local_dir = normalize(VERTEX);
}

void fragment() {
	float fres = fw_fresnel(NORMAL, VIEW, fresnel_power);

	// Hex cells on the sphere's UV (stretches at the poles; keep the poles out of view).
	float hex_d = fw_hex_edge_dist(UV * vec2(hex_scale * 2.0, hex_scale));
	float hex = 1.0 - smoothstep(0.0, hex_line, hex_d);

	// Ripple: a ring expanding over the sphere surface from the hit direction.
	float ang_dist = acos(clamp(dot(v_local_dir, normalize(hit_pos)), -1.0, 1.0)) / PI; // 0..1
	float ring = 1.0 - smoothstep(0.0, ripple_width, abs(ang_dist - hit_t * 0.8));
	float ripple = ring * (1.0 - hit_t);

	float intensity = base_strength + fres * fresnel_strength;
	intensity += hex * hex_strength * (0.3 + fres + ripple * 2.0);
	intensity += ripple * ripple_strength;

#ifdef SHIELD_DEPTH_INTERSECTION
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc.z = raw * 2.0 - 1.0; // OpenGL depth range
	#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float scene_z = -view.z / view.w;
	float frag_z = -VERTEX.z;
	float contact = 1.0 - fw_saturate((scene_z - frag_z) / intersect_width);
	intensity += contact * 1.5;
#endif

	ALBEDO = shield_color.rgb * intensity * shield_alpha;
}
