// vfx_scroll_mesh.gdshader -- the workhorse for mesh-based VFX: sword-slash arcs, beams, meteor tails,
// ground shockwave rings, breath cones. Model the shape in Blender (U along the motion, V across),
// then scroll/erode a texture over it. Cheaper and more art-directable than particle trails, and it
// works on the Compatibility renderer (which lacks GPUParticles trails).
// Drive per instance from an AnimationPlayer or tween:
//   fx.set_instance_shader_parameter("life", t)  # 0 -> 1 over the effect's duration
// Renderers: all. Original code.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D mask_tex : hint_default_white, filter_linear_mipmap, repeat_enable; // streaky noise
uniform sampler2D gradient_tex : source_color, hint_default_white, filter_linear, repeat_disable; // color over V or life
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform vec2 scroll = vec2(-2.0, 0.0);  // UV units/sec
uniform vec2 mask_tiling = vec2(2.0, 1.0);
uniform float intensity = 2.0;
// Erosion: the effect "burns away" as life goes 0 -> 1 (threshold rises over the mask).
uniform float erode_softness : hint_range(0.01, 0.5) = 0.15;
// Head/tail shaping along U: bright leading edge, fading tail.
uniform float head_sharpness = 6.0;
instance uniform float life : hint_range(0.0, 1.0) = 0.0;

// First half of life: the head sweeps along U (0 -> 1). Second half: the whole shape erodes away.
float head_mask(float u, float sweep, float k) {
	float behind = sweep - u;                 // > 0 for parts the head has already passed
	float ahead_cut = step(0.0, behind);      // nothing drawn in front of the head
	return ahead_cut * exp(-behind * k * 0.3) // bright at the head, decaying tail
		+ ahead_cut * 0.15;                   // faint residue along the whole swept path
}

void fragment() {
	float m = texture(mask_tex, UV * mask_tiling + scroll * TIME).r;
	float sweep = min(life * 2.0, 1.0) * 1.05;
	float erode_t = max(life * 2.0 - 1.0, 0.0);
	float head = head_mask(UV.x, sweep, head_sharpness);
	// Fade at the V borders so the mesh edge never shows as a hard line.
	float border = smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.8, UV.y);
	// Threshold rises from -softness (all visible) to 1 (all gone) as erode_t goes 0 -> 1.
	float th = erode_t * (1.0 + erode_softness);
	float erode = smoothstep(th - erode_softness, th, m);
	float a = m * head * border * erode;
	vec3 grad = texture(gradient_tex, vec2(clamp(1.0 - a, 0.01, 0.99), 0.5)).rgb;
	ALBEDO = grad * tint.rgb * a * intensity;
}
