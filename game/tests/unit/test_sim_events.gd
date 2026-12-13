extends GutTest


func test_push_and_drain_in_order() -> void:
	var e := SimEvents.new()
	e.push(&"gate_passed", 3, {"delta": 10})
	e.push(&"boss_phase", 9)
	var out := e.drain()
	assert_eq(out.size(), 2)
	assert_eq(out[0]["kind"], &"gate_passed")
	assert_eq(out[0]["tick"], 3)
	assert_eq(out[0]["delta"], 10)
	assert_eq(out[1]["kind"], &"boss_phase")
	assert_eq(e.drain().size(), 0, "drain empties the queue")


func test_cap_counts_dropped_events() -> void:
	var e := SimEvents.new()
	for i in SimEvents.RARE_CAP + 5:
		e.push(&"x", i)
	assert_eq(e.rare.size(), SimEvents.RARE_CAP)
	assert_eq(e.dropped, 5)


func test_push_does_not_mutate_caller_data() -> void:
	var e := SimEvents.new()
	var data := {"a": 1}
	e.push(&"x", 0, data)
	assert_false(data.has("kind"))
