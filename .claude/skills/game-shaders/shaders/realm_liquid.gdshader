// realm_liquid.gdshader -- stylized OPAQUE water / lava / swamp for realm set dressing (Elven forest
// streams, Dwarven-mine lava, Undead-marsh bog, Kraken bridge sea).
// Mobile-first choices: opaque (no blending, no screen/depth texture reads, no refraction), two
// scrolling fetches of ONE noise texture, banded colors, shoreline foam from vertex color painted in
// Blender (paint the shore BLACK in vertex color; meshes without vertex colors read as white = open water)
// instead of depth-based foam.
// Lava: set `emissive` > 0 and hot/cool colors; glow picks the bright crust cracks up.
// Renderers: all. Original code.
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 0.15;               // per world unit
uniform vec2 flow_a = vec2(0.03, 0.06);
uniform vec2 flow_b = vec2(-0.05, 0.02);
uniform vec4 deep_color : source_color = vec4(0.06, 0.25, 0.45, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.2, 0.6, 0.75, 1.0);
uniform vec4 foam_color : source_color = vec4(0.9, 0.97, 1.0, 1.0);
uniform float band_count = 3.0;                 // posterize the color ramp for a toon look
uniform float foam_threshold : hint_range(0.0, 1.0) = 0.72;
uniform float shore_foam_width : hint_range(0.0, 1.0) = 0.35;
uniform float emissive : hint_range(0.0, 8.0) = 0.0; // lava: 2-4
uniform float wave_height = 0.05;
uniform float wave_freq = 1.3;

varying vec2 v_wxz;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wxz = w.xz;
	// Gentle swell. Mesh needs enough vertices for this to show; flat quads ignore it (that's fine).
	VERTEX.y += sin(w.x * wave_freq + TIME) * cos(w.z * wave_freq * 0.7 + TIME * 0.8) * wave_height;
}

void fragment() {
	vec2 uv = v_wxz * noise_scale;
	float a = texture(noise_tex, uv + flow_a * TIME).r;
	float b = texture(noise_tex, uv * 1.7 + flow_b * TIME).r;
	float n = a * 0.6 + b * 0.4;

	float banded = floor(n * band_count) / max(band_count - 1.0, 1.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(banded, 0.0, 1.0));

	float foam = step(foam_threshold, n);
	foam = max(foam, step(1.0 - shore_foam_width, (1.0 - COLOR.r) * (0.7 + 0.3 * b)));
	col = mix(col, foam_color.rgb, foam);

	ALBEDO = col;
	ROUGHNESS = 0.6;
	EMISSION = col * emissive * (0.4 + 0.6 * foam);
}
