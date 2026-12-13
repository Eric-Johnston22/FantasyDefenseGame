extends GutTest


func test_encode_decode_roundtrip() -> void:
	var c := InputCommand.make(17, -250, 2)
	var d := InputCommand.decode(c.encode())
	assert_eq([d.tick, d.steer_x, d.ability_id], [17, -250, 2])


func test_make_clamps_steer() -> void:
	assert_eq(InputCommand.make(0, 5000).steer_x, InputCommand.STEER_MAX)
	assert_eq(InputCommand.make(0, -5000).steer_x, -InputCommand.STEER_MAX)


func test_set_steer_normalized_quantizes_and_clamps() -> void:
	var c := InputCommand.new()
	c.set_steer_normalized(0.12345)
	assert_eq(c.steer_x, 123)
	c.set_steer_normalized(3.0)
	assert_eq(c.steer_x, 1000)
	c.set_steer_normalized(-1.0)
	assert_almost_eq(c.steer_normalized(), -1.0, 0.0001)


func test_default_has_no_ability() -> void:
	assert_eq(InputCommand.new().ability_id, InputCommand.NO_ABILITY)
