// aoe_telegraph.gdshader -- ground warning indicator built from SDFs: circle, ring, cone, line.
// Mesh: a flat PlaneMesh (size = 2*radius, or length x width for Line) lifted ~0.02 above the lane.
// The lane is flat, so a plain quad beats a Decal node (no projection, no per-surface decal limit on Mobile).
// One shared material per SHAPE; color/progress are per-instance so pooled telegraphs never duplicate it:
//   tele.set_instance_shader_parameter("progress", 0..1)   # wind-up; 1 = impact now
//   tele.set_instance_shader_parameter("tint", Color(1, 0.2, 0.1))  # enemy = red/orange, ally = blue/gold
// Shape space: p in [-1,1]^2 from UV; cone/line point toward UV v = 0 (rotate the node to aim).
// Readability rules baked in: crisp bright outline (always visible), faint fill (doesn't hide units),
// an inner "fill-up" disc that shows TIME TO IMPACT, and a pulse in the last 20%.
// Renderers: all. Original code.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "fw_common.gdshaderinc"

uniform int shape : hint_enum("Circle", "Ring", "Cone", "Line") = 0;
uniform float ring_inner : hint_range(0.0, 0.95) = 0.55;        // Ring: inner radius (fraction)
uniform float cone_half_angle : hint_range(0.05, 3.1) = 0.6;     // Cone: radians
uniform float line_half_width : hint_range(0.05, 1.0) = 1.0;     // Line: fraction of quad width
uniform float edge_width : hint_range(0.002, 0.2) = 0.05;     // outline thickness in shape units
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.18;
uniform float progress_alpha : hint_range(0.0, 1.0) = 0.35;
uniform float pulse_speed = 14.0;
instance uniform vec4 tint : source_color = vec4(1.0, 0.25, 0.1, 1.0);
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;

float shape_sdf(vec2 p) {
	if (shape == 1) {
		float outer = fw_sd_circle(p, 1.0);
		return max(outer, -fw_sd_circle(p, ring_inner));
	} else if (shape == 2) {
		// Cone apex at the quad center, opening toward +y.
		return fw_sd_sector(p, cone_half_angle, 1.0);
	} else if (shape == 3) {
		// Line/rectangle: starts at the bottom edge (y = -1) and runs to the top.
		return fw_sd_round_box(p, vec2(line_half_width, 1.0), 0.05);
	}
	return fw_sd_circle(p, 1.0);
}

// The same shape scaled down by `t`, around the shape's origin, for the fill-up indicator.
float progress_sdf(vec2 p, float t) {
	t = max(t, 1e-3);
	if (shape == 3) {
		// Line fills from its start (bottom) toward the far end.
		vec2 q = p;
		q.y = (q.y + 1.0) / t - 1.0;
		return max(fw_sd_round_box(q, vec2(line_half_width, 1.0), 0.05) * t, shape_sdf(p));
	}
	return max(shape_sdf(p / t) * t, shape_sdf(p));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float d = shape_sdf(p);

	float fill = fw_fill(d);
	float edge = fw_stroke(d + edge_width * 0.5, edge_width); // stroke sits just inside
	float prog = fw_fill(progress_sdf(p, progress));

	float urgency = smoothstep(0.8, 1.0, progress);
	float pulse = 1.0 + urgency * 0.6 * (0.5 + 0.5 * sin(TIME * pulse_speed));

	float a = fill * fill_alpha + prog * progress_alpha + edge;
	ALBEDO = tint.rgb * pulse;
	ALPHA = clamp(a, 0.0, 1.0) * tint.a;
}
