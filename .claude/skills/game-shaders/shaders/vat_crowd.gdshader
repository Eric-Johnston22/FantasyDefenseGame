// vat_crowd.gdshader -- Vertex Animation Texture playback for instanced (MultiMesh) crowds.
// Plays baked skeletal animation (run, attack, die...) with zero bones: each vertex reads its
// position (and normal) for the current frame from a texture. Per-instance clip, speed and phase.
// Renderers: Forward+, Mobile, Compatibility (vertex texture fetch is core in GLES3 / Vulkan).
// Original code for Fantasy Warband Runner.
//
// TEXTURE LAYOUT (what the Blender bake must produce -- see references/crowd-and-instancing-shaders.md):
//   pos_tex : width = vertex count, height = total frames of ALL clips stacked vertically.
//             texel (v, f) = object-space position of vertex v at frame f.
//             Format: EXR/half-float (RGBAH, import "Lossless", mipmaps OFF)  -> set pos_is_normalized = false
//             or 8/16-bit PNG remapped to [bounds_min, bounds_max]           -> set pos_is_normalized = true
//   nrm_tex : same layout, normal * 0.5 + 0.5 (8-bit is fine). Optional: disable use_vat_normals.
//   Vertex index: baked into UV2.x as (index + 0.5) / vertex_count, because Godot's glTF importer may
//   reorder/split vertices, so VERTEX_ID is not guaranteed to match the bake order.
//   Keep vertex count <= 4096 (common mobile max texture size) -- trivially true for low-poly units.
//
// PER-INSTANCE DATA (MultiMesh use_custom_data = true):
//   x = first frame (row) of the clip in pos_tex
//   y = frame count of the clip
//   z = loop clips: phase 0..1  |  one-shot clips: start stamp = fmod(t, 64) + 1 (see fw_elapsed)
//   w = playback fps; POSITIVE = loop, NEGATIVE = play once and hold the last frame (death, cheer)
//   COLOR.rgb = team tint (use_colors = true), masked by albedo alpha.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "fw_common.gdshaderinc"

group_uniforms VAT;
uniform sampler2D pos_tex : filter_nearest, repeat_disable;
// Not hint_normal: we decode it ourselves. Import with VRAM compression OFF (Lossless) and
// Normal Map = Disabled so Godot doesn't repack channels.
uniform sampler2D nrm_tex : filter_nearest, repeat_disable;
uniform bool pos_is_normalized = false;
uniform vec3 bounds_min = vec3(-1.0);
uniform vec3 bounds_max = vec3(1.0);
uniform bool use_vat_normals = true;
uniform bool interpolate_frames = true; // 2 fetches instead of 1; smoother at low bake fps
uniform float sim_time = 0.0;

group_uniforms Look;
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir_world = vec3(0.45, 1.0, 0.35);
uniform vec4 sun_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform vec4 shade_color : source_color = vec4(0.42, 0.40, 0.62, 1.0);
uniform float band_softness : hint_range(0.001, 0.5) = 0.08;
group_uniforms;

varying float v_ndl;

vec3 decode_pos(vec4 texel) {
	if (pos_is_normalized) {
		return mix(bounds_min, bounds_max, texel.rgb);
	}
	return texel.rgb;
}

void vertex() {
	ivec2 size = textureSize(pos_tex, 0);
	int vtx = int(UV2.x * float(size.x));

	float first = INSTANCE_CUSTOM.x;
	float count = max(INSTANCE_CUSTOM.y, 1.0);
	float fps = INSTANCE_CUSTOM.w;
	float frame_f;
	if (fps >= 0.0) {
		// Looping: global TIME plus a per-instance phase. TIME rolls over (Project Settings >
		// Rendering > Limits > Time > Time Rollover Secs; Godot recommends < 64 s on mobile). The loop is
		// seamless across the wrap if rollover * fps is a multiple of count; otherwise a rare pop.
		frame_f = mod(TIME * fps + INSTANCE_CUSTOM.z * count, count);
	} else {
		// One-shot: frames since the start stamp, clamped to the last frame.
		frame_f = min(fw_elapsed(sim_time, INSTANCE_CUSTOM.z) * -fps, count - 1.0);
	}
	float f0 = floor(frame_f);
	float f1 = (fps >= 0.0) ? mod(f0 + 1.0, count) : min(f0 + 1.0, count - 1.0);
	float blend = interpolate_frames ? fract(frame_f) : 0.0;

	ivec2 t0 = ivec2(vtx, int(first + f0));
	ivec2 t1 = ivec2(vtx, int(first + f1));
	vec3 p0 = decode_pos(texelFetch(pos_tex, t0, 0));
	vec3 p1 = decode_pos(texelFetch(pos_tex, t1, 0));
	VERTEX = mix(p0, p1, blend);

	if (use_vat_normals) {
		vec3 n0 = texelFetch(nrm_tex, t0, 0).rgb * 2.0 - 1.0;
		vec3 n1 = texelFetch(nrm_tex, t1, 0).rgb * 2.0 - 1.0;
		NORMAL = normalize(mix(n0, n1, blend));
	}

	vec3 n_ws = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_ndl = dot(n_ws, normalize(sun_dir_world));
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	vec3 base = mix(tex.rgb, tex.rgb * COLOR.rgb, tex.a);
	float lit = smoothstep(-band_softness, band_softness, v_ndl);
	ALBEDO = base * mix(shade_color.rgb, sun_color.rgb, lit);
}
