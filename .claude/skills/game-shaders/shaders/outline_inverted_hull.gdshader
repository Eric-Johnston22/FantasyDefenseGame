// outline_inverted_hull.gdshader -- constant-pixel-width outline via the inverted hull method.
// Assign as `next_pass` of the main material (or as GeometryInstance3D.material_overlay).
// Cost: draws the mesh a second time (2x vertices, +1 draw call per mesh). Fine for the hero,
// bosses and gates; DO NOT put on hundreds of crowd units -- use rim light / team-color contrast instead.
// Hard-edged (flat-shaded) low-poly meshes split normals at edges and the hull cracks open.
// Fix: bake smoothed normals into vertex COLOR (rgb = n*0.5+0.5) in Blender and enable `use_color_normals`.
// Original code for Fantasy Warband Runner.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, specular_disabled;

uniform vec4 outline_color : source_color = vec4(0.08, 0.05, 0.12, 1.0); // dark, slightly hued, not pure black
uniform float width_px : hint_range(0.0, 10.0) = 2.5;  // outline width in screen pixels
uniform float max_world_width = 0.05;                   // clamp so close-ups don't get fat lines
uniform bool use_color_normals = false;

void vertex() {
	vec3 n = NORMAL;
	if (use_color_normals) {
		n = normalize(COLOR.rgb * 2.0 - 1.0);
	}
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 n_view = normalize(MODELVIEW_NORMAL_MATRIX * n);
	vec2 n_clip = (PROJECTION_MATRIX * vec4(n_view, 0.0)).xy;
	float len = length(n_clip);
	if (len > 1e-5) {
		n_clip /= len;
		// Pixel offset -> NDC offset (2/size), times w to undo the perspective divide.
		vec2 offset = n_clip * width_px * 2.0 / VIEWPORT_SIZE * clip.w;
		// Clamp in world units: a world offset d at view depth w is d * P[1][1] / w in NDC,
		// i.e. d * P[1][1] in clip space (perspective camera).
		float max_clip = max_world_width * PROJECTION_MATRIX[1][1];
		if (length(offset) > max_clip) {
			offset = normalize(offset) * max_clip;
		}
		clip.xy += offset;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
