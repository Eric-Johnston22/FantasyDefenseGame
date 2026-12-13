// vfx_flipbook_billboard.gdshader -- draw material for GPUParticles3D sprites: camera-facing billboard,
// per-particle spin, flipbook (sprite-sheet) animation with optional frame blending, soft alpha fade,
// additive or premultiplied "alpha-add" blending in ONE material.
// Works with ParticleProcessMaterial or spell_orbit_particles.gdshader (both write INSTANCE_CUSTOM:
// x = spin, y = age, z = flipbook progress 0..1).
// Mobile overdraw rules (see references/vfx-particles.md): small sprites, few layers, trim the quad to
// the visible shape (Godot can't, so keep sheets tightly cropped), additive over alpha-blend when possible.
// Renderers: all. Original code.
shader_type spatial;
// blend_premul_alpha lets ONE material do both: rgb*alpha with alpha=1 -> normal blend; alpha=0 -> pure add.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D sheet : source_color, hint_default_white, filter_linear_mipmap, repeat_disable;
uniform int h_frames = 4;
uniform int v_frames = 4;
uniform bool loop_frames = false;
uniform bool blend_frames = true;      // +1 fetch, removes stepping on slow/large sprites
uniform float emission_boost = 1.5;    // >1 so glow catches spell cores
uniform float additive : hint_range(0.0, 1.0) = 1.0; // 1 = additive glow, 0 = normal alpha (smoke)

vec2 frame_uv(vec2 uv, float frame) {
	float h = float(h_frames);
	float v = float(v_frames);
	vec2 cell = vec2(mod(frame, h), floor(frame / h));
	return (uv + cell) / vec2(h, v);
}

varying vec2 v_uv0;
varying vec2 v_uv1;
varying float v_blend;

void vertex() {
	// Billboard: replace the rotation part with the camera's, keep the particle's position and scale.
	mat4 bb = mat4(MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1], MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	bb = bb * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	// Spin around the view axis.
	float c = cos(INSTANCE_CUSTOM.x);
	float s = sin(INSTANCE_CUSTOM.x);
	bb = bb * mat4(vec4(c, s, 0.0, 0.0), vec4(-s, c, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);

	float total = float(h_frames * v_frames);
	float f = INSTANCE_CUSTOM.z * total;
	f = loop_frames ? mod(f, total) : clamp(f, 0.0, total - 1.0);
	float f0 = floor(f);
	float f1 = loop_frames ? mod(f0 + 1.0, total) : min(f0 + 1.0, total - 1.0);
	v_uv0 = frame_uv(UV, f0);
	v_uv1 = frame_uv(UV, f1);
	v_blend = blend_frames ? fract(f) : 0.0;
}

void fragment() {
	vec4 t0 = texture(sheet, v_uv0);
	vec4 tex = t0;
	if (blend_frames) {
		// Uniform branch: same path for the whole draw.
		tex = mix(t0, texture(sheet, v_uv1), v_blend);
	}
	vec4 col = tex * COLOR; // COLOR = particle color (process shader / color ramp)
	vec3 rgb = col.rgb * emission_boost * col.a;
	ALBEDO = rgb;
	// Premultiplied: ALPHA controls how much the background is darkened. 0 = pure additive.
	// (PREMUL_ALPHA_FACTOR is only needed for SHADED premultiplied materials; this one is unshaded.)
	ALPHA = col.a * (1.0 - additive);
}
