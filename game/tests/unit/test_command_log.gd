extends GutTest


func _sample_log() -> CommandLog:
	var log_ := CommandLog.new(99)
	for t in 10:
		log_.record(InputCommand.make(t, t * 100 - 500, 1 if t == 4 else InputCommand.NO_ABILITY))
	return log_


func test_records_dense_steer_and_sparse_abilities() -> void:
	var log_ := _sample_log()
	assert_eq(log_.length(), 10)
	assert_eq(log_.ability_ticks, PackedInt32Array([4]))
	var c := InputCommand.new()
	log_.command_at(4, c)
	assert_eq([c.tick, c.steer_x, c.ability_id], [4, -100, 1])
	log_.command_at(5, c)
	assert_eq(c.ability_id, InputCommand.NO_ABILITY, "ability must not leak into the next tick")


func test_dict_roundtrip() -> void:
	var a := _sample_log()
	var b := CommandLog.from_dict(a.to_dict())
	assert_eq(b.run_seed, 99)
	assert_eq(b.steer, a.steer)
	assert_eq(b.ability_ticks, a.ability_ticks)
	assert_eq(b.ability_ids, a.ability_ids)


func test_dict_survives_json() -> void:
	var a := _sample_log()
	var parsed: Variant = JSON.parse_string(JSON.stringify(a.to_dict()))
	var b := CommandLog.from_dict(parsed as Dictionary)
	assert_eq(b.steer, a.steer)
	assert_eq(b.run_seed, 99)
