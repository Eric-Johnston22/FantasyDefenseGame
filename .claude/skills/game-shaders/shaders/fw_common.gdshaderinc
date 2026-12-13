// fw_common.gdshaderinc -- shared math helpers for Fantasy Warband Runner shaders.
// Original code for this project. Include with:  #include "fw_common.gdshaderinc"
// Every name is prefixed fw_ because Godot's preprocessor forbids redefining functions.
// Guarded so two includes in one shader do not collide.

#ifndef FW_COMMON_INCLUDED
#define FW_COMMON_INCLUDED

// Gameplay clock wrap (seconds). Scripts write `sim_time = fmod(elapsed, FW_TIME_WRAP)` into
// the material each frame and stamp events (hit, death, clip start) with the same wrapped value.
// 64 s keeps ~0.03 s resolution even when instance data is stored as 16-bit halves
// (the Compatibility renderer packs MultiMesh color/custom data into 16 bits).
#define FW_TIME_WRAP 64.0

// EVENT STAMP ENCODING: 0.0 = "no event" (so zero-initialized MultiMesh custom data is inert),
// otherwise stamp = wrapped_sim_time + 1.0  (range 1..65).  GDScript:
//   func fw_stamp(t: float) -> float: return fmod(t, 64.0) + 1.0
// Returns seconds elapsed since the event, robust to the wrap; 1e4 ("long ago") for no event.
float fw_elapsed(float now, float stamp) {
	if (stamp <= 0.0) {
		return 1e4;
	}
	return mod(now - (stamp - 1.0) + FW_TIME_WRAP, FW_TIME_WRAP);
}

// Linear remap of v from [a,b] to [c,d] (unclamped).
float fw_remap(float v, float a, float b, float c, float d) {
	return c + (v - a) * (d - c) / (b - a);
}

float fw_saturate(float v) {
	return clamp(v, 0.0, 1.0);
}

// 2D rotation matrix.
mat2 fw_rot2(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

// Cheap hash: vec2 -> [0,1). Fine for visuals; not for gameplay randomness.
float fw_hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Value noise in [0,1]. Prefer a tiling noise TEXTURE on mobile (1 fetch vs ~4 hashes + math);
// use this for prototypes or where a texture slot is not available.
float fw_value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = fw_hash21(i);
	float b = fw_hash21(i + vec2(1.0, 0.0));
	float c = fw_hash21(i + vec2(0.0, 1.0));
	float d = fw_hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// ---- Signed distance functions (negative inside, positive outside) ----

float fw_sd_circle(vec2 p, float r) {
	return length(p) - r;
}

// Box with half-size b and corner radius r.
float fw_sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Pie/cone sector pointing along +Y, half-angle `half_angle` (radians), radius r.
// Approximate (exact on the arc, scaled-angle on the sides) -- good enough for telegraphs.
float fw_sd_sector(vec2 p, float half_angle, float r) {
	float ang = abs(atan(p.x, p.y));
	float d_arc = length(p) - r;
	float d_side = (ang - half_angle) * length(p);
	return max(d_arc, d_side);
}

// Anti-aliased fill from an SDF using screen-space derivatives (fragment stage only).
float fw_fill(float d) {
	float w = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(-w, w, d);
}

// Anti-aliased outline of thickness `t` centered on the SDF zero line.
float fw_stroke(float d, float t) {
	return fw_fill(abs(d) - t * 0.5);
}

// Distance to the edge of the nearest hex cell (0 at the edge, ~0.5 at the center).
// Hex grid with unit spacing between cell centers. Original derivation: union of two
// rectangular lattices (offset by half a cell), nearest center picked per lattice.
float fw_hex_edge_dist(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec2 ca = (floor(p / s) + 0.5) * s;
	vec2 cb = round(p / s) * s;
	vec2 da = p - ca;
	vec2 db = p - cb;
	vec2 h = dot(da, da) < dot(db, db) ? da : db;
	vec2 ah = abs(h);
	return 0.5 - max(ah.x, dot(ah, vec2(0.5, 0.8660254)));
}

// Fresnel term: 0 facing the camera, 1 at grazing angles. N and V in the same space.
float fw_fresnel(vec3 n, vec3 v, float power) {
	return pow(1.0 - clamp(dot(n, v), 0.0, 1.0), power);
}

#endif
