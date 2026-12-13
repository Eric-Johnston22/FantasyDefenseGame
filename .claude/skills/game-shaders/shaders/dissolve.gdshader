// dissolve.gdshader -- noise dissolve with a glowing burn edge, for single meshes
// (bosses, hero death/teleport, enemy spawn-in, rune gate break-up). Toon-banded lighting included.
// Drive per node without duplicating the material:
//   node.set_instance_shader_parameter("dissolve", t)   # 0 = solid, 1 = gone
// Uses alpha scissor (Godot emits the discard for us). Costs: loses early-Z for this mesh, so only
// assign this material while dissolving (swap back to the opaque material when dissolve == 0).
// Renderers: all. Original code.
shader_type spatial;
render_mode cull_back;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 1.5;
// 0 = pure noise; 1 = mostly directional (burns bottom-to-top along local Y).
uniform float directional : hint_range(0.0, 1.0) = 0.35;
uniform float height_min = 0.0;   // local-space Y range of the mesh, for the directional term
uniform float height_max = 2.0;
uniform float edge_width : hint_range(0.0, 0.3) = 0.06;
uniform vec4 edge_color : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform float edge_emission = 4.0; // >1 so glow picks it up
instance uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

varying float v_height01;

void vertex() {
	v_height01 = clamp((VERTEX.y - height_min) / max(height_max - height_min, 1e-4), 0.0, 1.0);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALBEDO = albedo_color.rgb * tex.rgb;

	float n = texture(noise_tex, UV * noise_scale).r;
	float field = mix(n, v_height01 * 0.8 + n * 0.2, directional);
	// Remap so dissolve 0 = fully visible and 1 = fully gone, edge included.
	float cut = dissolve * (1.0 + edge_width + 0.01) - edge_width * 0.5;
	float d = field - cut;

	float burn = 1.0 - smoothstep(0.0, edge_width, d);
	EMISSION = edge_color.rgb * burn * edge_emission * step(0.0001, dissolve);
	ALPHA = d > 0.0 ? 1.0 : 0.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}

void light() {
	float lit = smoothstep(-0.05, 0.05, dot(NORMAL, LIGHT)) * smoothstep(0.4, 0.6, ATTENUATION);
	DIFFUSE_LIGHT += mix(0.3, 1.0, lit) * LIGHT_COLOR / PI;
}
