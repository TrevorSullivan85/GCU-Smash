extends TestCase


func _reference(p: float, d: float, w: float, kbg: float, bkb: float) -> float:
	return ((p / 10.0 + p * d / 20.0) * 200.0 / (w + 100.0) * 1.4 + 18.0) * kbg / 100.0 + bkb


func test_matches_reference_formula() -> void:
	for p10 in [0, 40, 155, 800, 1500, 3000]:
		for d10 in [30, 80, 150, 250]:
			for w in [70, 100, 130]:
				var got := Knockback.milli_kb(p10, d10, w, 100, 40) / 1000.0
				var want := _reference(p10 / 10.0, d10 / 10.0, w, 100.0, 40.0)
				check(absf(got - want) < 0.01, "p=%d d=%d w=%d: %f vs %f" % [p10, d10, w, got, want])


func test_knockback_grows_with_percent() -> void:
	var prev := -1
	for p10 in range(0, 3000, 50):
		var kb := Knockback.milli_kb(p10, 150, 100, 100, 40)
		check(kb > prev, "kb should increase with percent at %d" % p10)
		prev = kb


func test_heavier_fighters_take_less_knockback() -> void:
	var light := Knockback.milli_kb(1000, 150, 70, 100, 40)
	var heavy := Knockback.milli_kb(1000, 150, 130, 100, 40)
	check(light > heavy, "light %d should exceed heavy %d" % [light, heavy])


func test_base_knockback_applies_at_zero_percent() -> void:
	# At 0% with kbg 0 the result is exactly bkb.
	check_eq(Knockback.milli_kb(0, 100, 100, 0, 50), 50000)


func test_hitstun_is_40_percent_of_knockback() -> void:
	check_eq(Knockback.hitstun_frames(100000), 40)
	check_eq(Knockback.hitstun_frames(25000), 10)
