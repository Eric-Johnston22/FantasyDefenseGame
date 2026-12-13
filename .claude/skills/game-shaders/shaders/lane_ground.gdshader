// lane_ground.gdshader -- the runner lane: world-space tiling, optional treadmill scroll, edge
// darkening that frames the play space, and a "reveal" fog that hides what's far ahead.
// World-space UVs mean lane chunks of any length tile seamlessly with no UV work in Blender.
// Opaque, one or two texture fetches, toon-banded lighting. Renderers: all. Original code.
//
// Reveal fog: set once per frame from the warband script (a global uniform also works, see the
// reference doc):  lane_mat.set_shader_parameter("reveal_center", warband.global_position)
// Prefer Environment depth/height fog for plain distance fog: it's supported on Mobile and costs
// nothing extra per material. This custom fog is for a gameplay-shaped "unknown ahead" effect.
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform sampler2D ground_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float tile_size = 4.0;          // world units per texture repeat
uniform float detail_scale = 0.37;      // co-prime-ish with tile_size to break visible repetition
uniform float detail_strength : hint_range(0.0, 1.0) = 0.25;
uniform vec2 scroll_speed = vec2(0.0, 0.0); // treadmill mode: units/sec (leave 0 if the world is static)

group_uniforms Lane;
uniform float lane_half_width = 4.0;    // world X distance from lane center to edge
uniform float lane_center_x = 0.0;
uniform float edge_darken : hint_range(0.0, 1.0) = 0.45;
uniform vec4 path_color : source_color = vec4(0.9, 0.8, 0.55, 1.0);
uniform float path_strength : hint_range(0.0, 1.0) = 0.15; // subtle runic path down the middle

group_uniforms Fog;
uniform vec3 reveal_center = vec3(0.0);
uniform float reveal_distance = 40.0;   // fully visible within this many units ahead
uniform float reveal_fade = 25.0;
uniform vec4 fog_color : source_color = vec4(0.18, 0.16, 0.28, 1.0);
group_uniforms;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wuv = v_world.xz / tile_size + scroll_speed * TIME / tile_size;
	vec3 col = texture(ground_tex, wuv).rgb;
	float detail = texture(detail_tex, wuv * detail_scale).r;
	col *= mix(1.0, detail * 2.0, detail_strength);

	float x = abs(v_world.x - lane_center_x) / lane_half_width; // 0 center, 1 edge
	col *= 1.0 - edge_darken * smoothstep(0.6, 1.05, x);
	col = mix(col, path_color.rgb, path_strength * (1.0 - smoothstep(0.05, 0.2, x)));

	// Fog of war ahead (-Z is forward). Fades albedo toward fog color; also kill lighting via EMISSION.
	float ahead = reveal_center.z - v_world.z;
	float fog = smoothstep(reveal_distance, reveal_distance + reveal_fade, ahead);
	ALBEDO = mix(col, vec3(0.0), fog);
	EMISSION = fog_color.rgb * fog;
	ROUGHNESS = 1.0;
}

void light() {
	float lit = smoothstep(-0.1, 0.15, dot(NORMAL, LIGHT)) * smoothstep(0.4, 0.6, ATTENUATION);
	DIFFUSE_LIGHT += mix(0.45, 1.0, lit) * LIGHT_COLOR / PI;
}
