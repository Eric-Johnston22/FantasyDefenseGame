extends GutTest
## SeededRng: reproducible, in-range, and algorithm-stable (golden values were cross-checked
## against an independent implementation on 2026-12-13). If a golden test fails, the RNG
## changed and every daily seed and replay changes with it: that needs a content_version bump.


func test_golden_sequence_is_stable() -> void:
	var r := SeededRng.new(42)
	var got: Array[int] = []
	for i in 5:
		got.append(r.next_u32())
	assert_eq(got, [1137218979, 2129100477, 3072479877, 1394805692, 2026291286] as Array[int])


func test_golden_hashes_are_stable() -> void:
	assert_eq(SeededRng.hash32(1), 824515495)
	assert_eq(SeededRng.hash32(-1), 539527247)
	assert_eq(SeededRng.derive(42, 3, 7), 899837874)
	assert_eq(SeededRng.daily_seed(2026, 12, 13), 3988622965)


func test_same_seed_same_sequence() -> void:
	var a := SeededRng.new(7)
	var b := SeededRng.new(7)
	for i in 100:
		assert_eq(a.next_u32(), b.next_u32())


func test_different_seeds_differ() -> void:
	var a := SeededRng.new(1)
	var b := SeededRng.new(2)
	var same: int = 0
	for i in 100:
		if a.next_u32() == b.next_u32():
			same += 1
	assert_lt(same, 3)


func test_zero_seed_still_produces_values() -> void:
	var r := SeededRng.new(0) # hash32(0) == 0, the one state xorshift can't leave
	assert_ne(r.next_u32(), 0)
	assert_ne(r.next_u32(), r.next_u32())


func test_randf_in_unit_interval() -> void:
	var r := SeededRng.new(3)
	var lo: float = 1.0
	var hi: float = 0.0
	for i in 10000:
		var v: float = r.randf()
		assert_true(v >= 0.0 and v < 1.0, "randf out of [0,1): %f" % v)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	assert_lt(lo, 0.01)
	assert_gt(hi, 0.99)


func test_randi_range_is_inclusive_and_bounded() -> void:
	var r := SeededRng.new(4)
	var seen := {}
	for i in 2000:
		var v: int = r.randi_range(-2, 3)
		assert_between(v, -2, 3)
		seen[v] = true
	assert_eq(seen.size(), 6, "every value in [-2, 3] should appear")


func test_state_save_and_restore() -> void:
	var r := SeededRng.new(5)
	r.next_u32()
	var saved: int = r.state
	var first: Array[int] = [r.next_u32(), r.next_u32(), r.next_u32()]
	r.state = saved
	var again: Array[int] = [r.next_u32(), r.next_u32(), r.next_u32()]
	assert_eq(again, first)


func test_derive_gives_independent_streams() -> void:
	assert_ne(SeededRng.derive(42, 1), SeededRng.derive(42, 2))
	assert_ne(SeededRng.derive(42, 1, 0), SeededRng.derive(42, 1, 1))
	assert_ne(SeededRng.derive(42, 1), SeededRng.derive(43, 1))
	assert_eq(SeededRng.derive(42, 1, 5), SeededRng.derive(42, 1, 5))


func test_daily_seed_changes_by_day() -> void:
	assert_ne(SeededRng.daily_seed(2026, 12, 13), SeededRng.daily_seed(2026, 12, 14))
	assert_ne(SeededRng.daily_seed(2026, 12, 13), SeededRng.daily_seed(2027, 12, 13))


func test_pick_weighted_respects_weights() -> void:
	var r := SeededRng.new(6)
	var counts := PackedInt32Array([0, 0, 0])
	var w := PackedFloat32Array([1.0, 0.0, 3.0])
	for i in 4000:
		counts[r.pick_weighted(w)] += 1
	assert_eq(counts[1], 0, "zero weight must never be picked")
	assert_between(float(counts[2]) / float(counts[0]), 2.5, 3.5)
