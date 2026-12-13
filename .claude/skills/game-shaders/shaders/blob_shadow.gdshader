// blob_shadow.gdshader -- soft round contact shadow for crowd units (one quad per unit).
// Put on a MultiMesh of small horizontal quads (QuadMesh rotated flat or PlaneMesh) that mirrors the
// unit MultiMesh transforms (position only, y = ground + 0.01). Far cheaper than shadow maps for
// hundreds of units: no shadow pass, no shadow sampling, a few pixels of blending each.
// Keep quads SMALL (radius ~0.6x unit width): blending cost scales with covered pixels.
// Renderers: all. Original code.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 shadow_color : source_color = vec4(0.10, 0.06, 0.18, 1.0); // hued, not black
uniform float opacity : hint_range(0.0, 1.0) = 0.45;
uniform float softness : hint_range(0.01, 1.0) = 0.6; // fraction of the radius that fades

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = 1.0 - smoothstep(1.0 - softness, 1.0, r);
	// Per-instance strength via MultiMesh color alpha (e.g. fade when a unit jumps or dies).
	ALBEDO = shadow_color.rgb;
	ALPHA = a * opacity * COLOR.a;
}
