extends TestCase


func test_sin_cardinal_angles() -> void:
	check_eq(Fx.sin_deg(0), 0)
	check_eq(Fx.sin_deg(30), 5000)
	check_eq(Fx.sin_deg(90), 10000)
	check_eq(Fx.sin_deg(180), 0)
	check_eq(Fx.sin_deg(270), -10000)
	check_eq(Fx.sin_deg(360), 0)
	check_eq(Fx.sin_deg(-90), -10000)
	check_eq(Fx.cos_deg(0), 10000)
	check_eq(Fx.cos_deg(60), 5000)
	check_eq(Fx.cos_deg(180), -10000)


func test_sin_table_matches_float_sin() -> void:
	for deg in range(-360, 721):
		var expected := roundi(sin(deg_to_rad(float(deg))) * 10000.0)
		check(absi(Fx.sin_deg(deg) - expected) <= 1, "sin(%d): %d vs %d" % [deg, Fx.sin_deg(deg), expected])


func test_approach() -> void:
	check_eq(Fx.approach(0, 10, 3), 3)
	check_eq(Fx.approach(9, 10, 3), 10)
	check_eq(Fx.approach(0, -10, 3), -3)
	check_eq(Fx.approach(-9, -10, 3), -10)
	check_eq(Fx.approach(5, 5, 3), 5)


func test_input_roundtrip() -> void:
	check_eq(SimInput.encode(0, 0, 0), SimInput.NEUTRAL)
	for b in [0, SimInput.BTN_ATTACK, SimInput.BTN_JUMP | SimInput.BTN_SHIELD, 0xFF]:
		for sx in [-100, -37, 0, 1, 100]:
			for sy in [-100, 0, 55, 100]:
				var code := SimInput.encode(b, sx, sy)
				check_eq(SimInput.buttons(code), b)
				check_eq(SimInput.stick_x(code), sx)
				check_eq(SimInput.stick_y(code), sy)


func test_input_clamps_stick() -> void:
	var code := SimInput.encode(0, 500, -500)
	check_eq(SimInput.stick_x(code), 100)
	check_eq(SimInput.stick_y(code), -100)
