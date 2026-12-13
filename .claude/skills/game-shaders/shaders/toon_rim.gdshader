// toon_rim.gdshader -- cel/toon shading with a ramp, lit rim, toon specular and per-instance hit flash.
// Use for: hero, bosses, big enemies, props. (Crowd units use crowd_unit.gdshader, which is cheaper.)
// Renderers: Forward+, Mobile, Compatibility. light() runs per pixel per light; it is skipped if the
// material uses `vertex_lighting` or the project enables Rendering > Shading > Overrides > Force Vertex Shading.
// Original code for Fantasy Warband Runner.
shader_type spatial;
// (diffuse_*/specular_* render modes are irrelevant once a custom light() exists.)
render_mode cull_back;

group_uniforms Surface;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;

group_uniforms Toon;
// Optional ramp: left = shadow side, right = lit side. A GradientTexture1D with "Constant"
// interpolation gives hard bands; linear interpolation gives soft bands.
uniform bool use_ramp = false;
uniform sampler2D ramp_tex : source_color, hint_default_white, filter_linear, repeat_disable;
uniform float band_threshold : hint_range(-1.0, 1.0) = 0.05; // where light turns to shadow (in N.L)
uniform float band_softness : hint_range(0.001, 0.5) = 0.03; // width of the terminator line
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.5, 0.75, 1.0); // shadows lean cool/purple, never black

group_uniforms Specular;
uniform float spec_size : hint_range(0.0, 1.0) = 0.12; // 0 disables
uniform float spec_strength : hint_range(0.0, 2.0) = 0.6;

group_uniforms Rim;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform float rim_width : hint_range(0.0, 1.0) = 0.35;  // fraction of the silhouette
uniform float rim_strength : hint_range(0.0, 2.0) = 0.8;
uniform float rim_light_bias : hint_range(0.0, 1.0) = 0.6; // 1 = rim only on the lit side

group_uniforms Flash;
// Per-instance so every enemy can share ONE material (no material duplication -> no extra pipelines).
// Drive from script: node.set_instance_shader_parameter("hit_flash", 1.0) then tween to 0.
instance uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
group_uniforms;

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALBEDO = albedo_color.rgb * tex.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0; // we do our own specular in light()
	// Hit flash: push toward a flat bright color via EMISSION so it reads even in shadow.
	EMISSION = flash_color.rgb * hit_flash * 1.5;
	ALBEDO = mix(ALBEDO, flash_color.rgb, hit_flash * 0.6);
}

void light() {
	// NORMAL, LIGHT, VIEW are all view space here.
	float ndl = dot(NORMAL, LIGHT);
	float lit;
	if (use_ramp) {
		// Uniform branch: every pixel of the draw takes the same path, so it is cheap.
		lit = texture(ramp_tex, vec2(ndl * 0.5 + 0.5, 0.5)).r;
	} else {
		lit = smoothstep(band_threshold - band_softness, band_threshold + band_softness, ndl);
	}
	// ATTENUATION already contains distance falloff and shadow. Band it too so shadow edges stay crisp.
	float shadow = smoothstep(0.45, 0.55, ATTENUATION);
	lit *= shadow;

	// LIGHT_COLOR includes a factor of PI in Godot 4; divide it out for energy-neutral toon bands.
	vec3 light_rgb = LIGHT_COLOR / PI;
	// Shadow side gets a tinted fraction instead of zero -> stylized, readable, never pitch black.
	vec3 band = mix(shadow_tint.rgb * 0.35, vec3(1.0), lit);
	DIFFUSE_LIGHT += band * light_rgb;

	// Toon specular: hard Blinn-Phong highlight.
	if (spec_size > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float spec = step(1.0 - spec_size * spec_size, ndh) * lit;
		SPECULAR_LIGHT += spec * spec_strength * light_rgb;
	}

	// Rim: fresnel band, optionally masked to the lit side so it reads as "light wrapping".
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(1.0 - rim_width, 1.0 - rim_width + 0.05, fres);
	rim *= mix(1.0, clamp(ndl * 0.5 + 0.5, 0.0, 1.0), rim_light_bias);
	SPECULAR_LIGHT += rim * rim_strength * rim_color.rgb * light_rgb;
}
