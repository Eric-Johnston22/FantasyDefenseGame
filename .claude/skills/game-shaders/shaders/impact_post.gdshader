// impact_post.gdshader -- full-screen "impact frame" for big moments (boss slam, Meteor landing, gate x2 burst):
// white/colored flash, radial chromatic split, vignette punch. Put on a ColorRect (anchors: full rect,
// mouse_filter = Ignore) in a CanvasLayer above the 3D view and below the HUD.
// Drive `strength` 1 -> 0 over 0.1-0.25 s from script; set the ColorRect hidden when strength == 0
// so it costs NOTHING between impacts (a visible screen-reading rect costs a full-screen copy + pass).
// Mobile: reading the screen texture forces Godot to copy the framebuffer. For low-end devices define
// IMPACT_NO_SCREEN_READ: you lose the chromatic split but keep flash + vignette as pure blending.
// Screen shake belongs on the Camera3D (offset/h_offset/v_offset), not in a shader.
// Renderers: all (canvas_item). Original code.
shader_type canvas_item;

// #define IMPACT_NO_SCREEN_READ

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.97, 0.9, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.55;
uniform float chroma_px = 10.0;          // max channel split in pixels at the screen edge
uniform vec2 focus = vec2(0.5, 0.5);     // impact point in screen UV (e.g. unproject the meteor hit)
uniform float vignette : hint_range(0.0, 1.0) = 0.5;

#ifndef IMPACT_NO_SCREEN_READ
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
#endif

void fragment() {
	vec2 dir = SCREEN_UV - focus;
	float dist = length(dir);
	float vig = smoothstep(0.35, 0.9, dist) * vignette * strength;

#ifndef IMPACT_NO_SCREEN_READ
	vec2 off = dir * chroma_px * SCREEN_PIXEL_SIZE * 2.0 * strength;
	vec3 scene;
	scene.r = texture(screen_tex, SCREEN_UV + off).r;
	scene.g = texture(screen_tex, SCREEN_UV).g;
	scene.b = texture(screen_tex, SCREEN_UV - off).b;
	vec3 col = mix(scene, flash_color.rgb, flash_amount * strength * (1.0 - dist));
	col *= 1.0 - vig;
	COLOR = vec4(col, 1.0);
#else
	// Pure overlay: additive-ish flash via alpha, darkened corners via a second term.
	float flash_a = flash_amount * strength * (1.0 - dist);
	vec3 col = mix(vec3(0.0), flash_color.rgb, flash_a / max(flash_a + vig, 1e-4));
	COLOR = vec4(col, clamp(flash_a + vig, 0.0, 1.0));
#endif
}
