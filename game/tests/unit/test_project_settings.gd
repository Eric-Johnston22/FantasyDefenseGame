extends GutTest
## Guards project settings the whole game depends on (see godot-engine skill, "project.godot essentials").


func test_uses_mobile_renderer() -> void:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "mobile")


func test_is_portrait() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/handheld/orientation"), 1, "1 = portrait")
	var w: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var h: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	assert_gt(h, w, "viewport must be taller than wide")


func test_mouse_emulates_touch() -> void:
	assert_true(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse"))
