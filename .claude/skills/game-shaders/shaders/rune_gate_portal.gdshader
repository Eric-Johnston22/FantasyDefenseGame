// rune_gate_portal.gdshader -- the shimmering "membrane" inside a rune gate (+12 Militia, x2 Archers, -8...).
// Mesh: a QuadMesh filling the gate frame (the stone/wood frame is a separate opaque mesh).
// Readability contract (pillar: "readable chaos"):
//   * The CENTER stays calm and fairly dark so the Label3D number in front of it has contrast.
//   * Energy and motion live at the EDGE (swirl + scrolling rune band).
//   * Good vs bad is not color-only: `corruption` adds a jagged, flickering, cracked edge for cursed
//     gates, so color-blind players can still tell them apart.
// Per-instance (one shared material for every gate in the run):
//   gate.set_instance_shader_parameter("gate_tint", Color(0.3, 0.75, 1.0))   # positive = blue/gold
//   gate.set_instance_shader_parameter("corruption", 1.0)                     # cursed gate
//   gate.set_instance_shader_parameter("activation", 1.0) then tween -> 0     # flash when passed through
// Cost: one transparent layer over a large screen area. Keep it ONE layer (no stacked quads), no screen
// texture reads, 2-3 texture fetches. Renderers: all. Original code.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "fw_common.gdshaderinc"

// Tiling grayscale noise. filter_linear WITHOUT mipmaps: the polar-coordinate seam (atan jump) would
// otherwise pick the smallest mip and draw a visible line.
uniform sampler2D noise_tex : hint_default_white, filter_linear, repeat_enable;
// Horizontal strip of rune glyphs (white on black, repeat on X). Optional.
uniform sampler2D rune_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec2 quad_aspect = vec2(1.0, 1.4);       // width, height of the quad (keeps the shape round)
uniform float corner_radius : hint_range(0.0, 1.0) = 0.9; // 1 = arch-like top/bottom
uniform float swirl_twist = 2.5;
uniform float swirl_speed = 0.35;
uniform float edge_band = 0.18;                  // width of the glowing rim (shape units)
uniform float rune_count = 10.0;
uniform float rune_speed = 0.08;
uniform float center_calm : hint_range(0.0, 1.0) = 0.75;
uniform float max_alpha : hint_range(0.0, 1.0) = 0.85;
uniform vec4 core_color : source_color = vec4(0.04, 0.05, 0.12, 1.0);
instance uniform vec4 gate_tint : source_color = vec4(0.3, 0.75, 1.0, 1.0);
instance uniform float corruption : hint_range(0.0, 1.0) = 0.0;
instance uniform float activation : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * quad_aspect;
	p.y = -p.y;
	vec2 half_size = quad_aspect - 0.02;
	float r_corner = corner_radius * min(half_size.x, half_size.y);
	float d = fw_sd_round_box(p, half_size, r_corner); // <0 inside the opening

	// Polar coords around the center for the swirl.
	float r = length(p) / max(quad_aspect.x, quad_aspect.y);
	float ang = atan(p.y, p.x);
	float swirl_a = ang / TAU + r * swirl_twist * 0.1 - TIME * swirl_speed;
	float n1 = texture(noise_tex, vec2(swirl_a, r * 0.6 - TIME * 0.15)).r;
	float n2 = texture(noise_tex, p * 0.35 + vec2(TIME * 0.05, -TIME * 0.11)).r;
	float energy = n1 * 0.65 + n2 * 0.35;

	// Corruption: jag the outline with noise and make it flicker.
	float flicker = 1.0;
	if (corruption > 0.0) {
		d += (n2 - 0.5) * 0.25 * corruption;
		flicker = mix(1.0, step(0.35, fract(sin(floor(TIME * 18.0)) * 43758.5)), corruption * 0.5);
	}

	float inside = fw_fill(d);
	// 0 at the rim, 1 deep inside.
	float depth_in = fw_saturate(-d / edge_band);
	float rim = (1.0 - depth_in) * inside;

	// Rune band runs along the rim, scrolling. Angle-based u is cheap and good enough for a rounded shape.
	float rune_u = (ang / TAU + 0.5) * rune_count + TIME * rune_speed * rune_count;
	float rune_v = fw_saturate(1.0 - depth_in * 1.2);
	float runes = texture(rune_tex, vec2(rune_u, rune_v)).r * rim;

	// Calm center: energy is suppressed toward the middle so the number stays legible.
	float calm = mix(1.0, smoothstep(0.0, 0.8, r), center_calm);
	vec3 col = core_color.rgb;
	col += gate_tint.rgb * energy * calm * 0.9;
	col += gate_tint.rgb * rim * (1.2 + energy) * flicker;
	col += mix(gate_tint.rgb, vec3(1.0), 0.5) * runes * 1.5;
	col = mix(col, vec3(1.0), activation * 0.7);

	float a = inside * mix(0.55, 1.0, rim) * max_alpha;
	a = max(a, activation * inside);
	// Cracks for cursed gates: dark veins cut into the membrane.
	if (corruption > 0.0) {
		float crack = 1.0 - smoothstep(0.0, 0.04, abs(n1 - 0.5));
		col = mix(col, vec3(0.0), crack * corruption * 0.8);
	}

	ALBEDO = col;
	ALPHA = a;
}
