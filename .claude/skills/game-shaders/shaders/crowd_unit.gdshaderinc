// crowd_unit.gdshaderinc -- body of the instanced crowd-unit shader (team tint, bob/sway, hit flash,
// optional dissolve). Included by crowd_unit.gdshader (alive) and crowd_unit_dying.gdshader (dissolve).
// Original code for Fantasy Warband Runner.
//
// WHY TWO SHADERS: a shader that *contains* `discard` loses early-Z / hidden-surface removal for every
// pixel it draws, even when the discard never fires. Keep the big "alive" MultiMesh discard-free and move
// dying units into a small separate MultiMesh that uses the dissolve variant.
//
// MULTIMESH SETUP (set before instance_count):
//   multimesh.transform_format = MultiMesh.TRANSFORM_3D
//   multimesh.use_colors = true        -> COLOR.rgb = team tint (multiplied with mesh vertex colors, if any)
//                                         COLOR.a   = 1 - burn amount (1 = not burning, 0 = fully ablaze),
//                                         so instances that never write alpha don't burn
//   multimesh.use_custom_data = true   -> INSTANCE_CUSTOM:
//       x = bob phase 0..1 (randomize per unit so the crowd doesn't march in lockstep)
//       y = hit stamp   = fmod(t, 64) + 1 when last hit; 0 = never (see fw_elapsed in fw_common)
//       z = death stamp = fmod(t, 64) + 1 at death; only read by the dying variant; 0 = alive
//       w = movement 0..1 (0 idle, 1 running) -- scales bob/sway/lean
//   MultiMeshInstance3D: cast_shadow = OFF (use blob_shadow.gdshader), one shared ShaderMaterial.
//   Script each frame: material.set_shader_parameter("sim_time", fmod(run_time, 64.0))
//
// LIGHTING: unshaded + hand-rolled per-vertex toon lighting from a fixed sun direction. No Godot light
// loop, no shadow sampling, 1 texture fetch per pixel. Low-poly units hide per-vertex interpolation.

#include "fw_common.gdshaderinc"

group_uniforms Clock;
uniform float sim_time = 0.0; // wrapped gameplay time, see FW_TIME_WRAP

group_uniforms Look;
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
// Palette/atlas workflow: paint team-colorable areas near-white and set their alpha to 1 (mask).
uniform float team_tint_strength : hint_range(0.0, 1.0) = 1.0;
uniform vec3 sun_dir_world = vec3(0.45, 1.0, 0.35); // direction TOWARD the sun
uniform vec4 sun_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform vec4 shade_color : source_color = vec4(0.42, 0.40, 0.62, 1.0);
uniform float band_threshold : hint_range(-1.0, 1.0) = 0.0;
uniform float band_softness : hint_range(0.001, 0.5) = 0.08;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.5;

group_uniforms Motion;
// Footfalls/sec at movement = 1. Keep (Time Rollover Secs x step_rate) an EVEN integer, e.g. rollover 32 s and
// 2.25 -> 72, so the cycle stays seamless when TIME wraps (Godot recommends rollover < 64 s on mobile).
uniform float step_rate = 2.25;
uniform float bob_height = 0.07;    // model units
uniform float sway_amount = 0.05;   // side shear per unit height
uniform float lean_amount = 0.12;   // forward lean per unit height when running
uniform float squash_amount = 0.10;

group_uniforms Feedback;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_duration = 0.12;
uniform float flash_pop = 0.12;     // scale punch on hit
// Per-MultiMeshInstance3D (i.e. per unit TYPE): rune enchantment glow, e.g. "+Fire to arrows".
// set_instance_shader_parameter("rune_glow", Color(1, 0.4, 0.1, 0.8)) on the archers' MultiMeshInstance3D.
instance uniform vec4 rune_glow : source_color = vec4(0.0);

group_uniforms Burning;
// Status look for Burning (fire DoT): flame tongues licking up the body. Driven by COLOR.a.
uniform vec4 burn_deep : source_color = vec4(1.0, 0.3, 0.04, 1.0);
uniform vec4 burn_bright : source_color = vec4(1.0, 0.86, 0.3, 1.0);
uniform float burn_rise_speed = 9.0;   // radians/s of the upward scroll
uniform float burn_tongue_freq = 9.0;  // tongues per model unit of height (x 1/TAU)

group_uniforms LOD;
// Fade cosmetic motion and rim out with distance. This reduces visual noise, it does NOT reduce
// vertex cost -- for that, render far rows from a second MultiMesh with a lower-poly mesh.
uniform float lod_near = 16.0;
uniform float lod_far = 34.0;

#ifdef CROWD_DISSOLVE
group_uniforms Dissolve;
uniform sampler2D dissolve_noise : hint_default_white, filter_linear, repeat_enable;
uniform float dissolve_noise_scale = 2.0;
uniform float dissolve_duration = 0.6;
uniform float dissolve_edge_width = 0.08;
uniform vec4 dissolve_edge_color : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform float sink_depth = 0.4;
#endif
group_uniforms;

varying float v_ndl;
varying float v_rim;
varying flat float v_flash;
varying flat float v_burn;
varying flat float v_phase;
varying vec3 v_local; // mesh-space position before animation (flame pattern)
#ifdef CROWD_DISSOLVE
varying flat float v_dissolve;
#endif

void vertex() {
	vec4 cd = INSTANCE_CUSTOM;
	v_burn = 1.0 - COLOR.a;
	v_phase = cd.x;
	v_local = VERTEX;
	float movement = clamp(cd.w, 0.0, 1.0);

	// Instance origin in world space. In Godot 4, MODEL_MATRIX inside a MultiMesh draw already
	// includes the per-instance transform.
	vec3 origin_ws = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float lod = 1.0 - smoothstep(lod_near, lod_far, distance(origin_ws, CAMERA_POSITION_WORLD));

	// --- Procedural run cycle (pivot at the feet, +Y up, -Z forward) ---
	float t = (TIME * step_rate + cd.x) * TAU;
	float h = max(VERTEX.y, 0.0);
	float hop = abs(sin(t * 0.5));                  // one hop per footfall
	float squash = 1.0 + (hop - 0.5) * squash_amount * movement * lod;
	VERTEX.y *= squash;
	VERTEX.xz /= sqrt(squash);                      // preserve volume
	VERTEX.x += sin(t * 0.5) * sway_amount * h * movement * lod;
	VERTEX.z -= lean_amount * h * movement;
	VERTEX.y += hop * bob_height * movement;

	// --- Hit flash with a scale "pop" ---
	float flash = 1.0 - fw_saturate(fw_elapsed(sim_time, cd.y) / flash_duration);
	VERTEX *= 1.0 + flash * flash_pop;
	v_flash = flash;

#ifdef CROWD_DISSOLVE
	float dis = fw_saturate(fw_elapsed(sim_time, cd.z) / dissolve_duration);
	if (cd.z <= 0.0) {
		dis = 0.0;
	}
	VERTEX.y -= dis * dis * sink_depth;
	v_dissolve = dis;
#endif

	// --- Per-vertex toon lighting terms (world space; assumes uniform instance scale) ---
	vec3 n_ws = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 p_ws = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 v_ws = normalize(CAMERA_POSITION_WORLD - p_ws);
	v_ndl = dot(n_ws, normalize(sun_dir_world));
	v_rim = fw_fresnel(n_ws, v_ws, 3.0) * lod;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	vec3 base = tex.rgb;
	base = mix(base, base * COLOR.rgb, tex.a * team_tint_strength);

	float lit = smoothstep(band_threshold - band_softness, band_threshold + band_softness, v_ndl);
	vec3 col = base * mix(shade_color.rgb, sun_color.rgb, lit);
	col += rim_color.rgb * v_rim * rim_strength * (0.4 + 0.6 * lit);

	// Rune enchantment: pulsing glow concentrated on the silhouette.
	float pulse = 0.65 + 0.35 * sin(TIME * 6.0);
	col += rune_glow.rgb * rune_glow.a * pulse * (0.25 + v_rim * 1.5);

	// Burning: wavering vertical tongues (3 around the body) with pulses rising through them, over a
	// deep-orange glow. The glow goes under the hit flash, the tongues over it: a burning enemy under
	// constant arrow fire still reads as burning. Branch is per instance (flat varying).
	float tongue = 0.0;
	if (v_burn > 0.001) {
		float around = atan(v_local.z, v_local.x) * 3.0 + v_phase * TAU;
		float sway = sin(v_local.y * 5.0 - TIME * 7.0 + v_phase * 11.0) * 0.9;
		float column = 0.5 + 0.5 * sin(around + sway);
		float rise = 0.5 + 0.5 * sin(v_local.y * burn_tongue_freq - TIME * burn_rise_speed + around * 0.5);
		tongue = smoothstep(0.45, 0.95, column * 0.65 + rise * 0.55);
		col = mix(col, burn_deep.rgb, v_burn * 0.6);
	}

	col = mix(col, flash_color.rgb, v_flash);
	col = mix(col, mix(burn_deep.rgb, burn_bright.rgb, tongue), v_burn * tongue);

#ifdef CROWD_DISSOLVE
	float n = texture(dissolve_noise, UV * dissolve_noise_scale).r;
	float edge = n - v_dissolve * 1.05; // *1.05 guarantees full removal at the end
	if (edge < 0.0) {
		discard;
	}
	float glow = 1.0 - smoothstep(0.0, dissolve_edge_width, edge);
	col = mix(col, dissolve_edge_color.rgb * 1.8, glow * step(0.001, v_dissolve));
#endif

	ALBEDO = col;
}
