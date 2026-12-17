extends TestCase

const Act := FighterState.Act


func test_new_match_layout_for_2_to_8_players() -> void:
	var sim := SimFixture.make_sim()
	var main: StageData.Platform = sim.stage.platforms[0]
	for n in range(1, 9):
		var s := sim.new_match(n, 3)
		check_eq(s.fighters.size(), n)
		var prev_x := -(1 << 40)
		for f in s.fighters:
			check_eq(f.stocks, 3)
			check_eq(f.damage10, 0)
			check_eq(f.ground, 0)
			check_eq(f.y, main.top)
			check(f.x > prev_x, "spawns should be distinct and left-to-right (n=%d)" % n)
			check(f.x > main.left and f.x < main.right, "spawn on stage (n=%d)" % n)
			prev_x = f.x


func test_fighter_falls_and_lands() -> void:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(1, 3)
	var f := s.fighters[0]
	f.y = Fx.px(-200)
	f.ground = -1
	f.act = Act.AIR
	SimFixture.run(sim, s, 60)
	check_eq(f.ground, 0)
	check_eq(f.y, 0)
	check_eq(f.act, Act.IDLE)


func test_walking_off_ledge_becomes_airborne() -> void:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(1, 3)
	var f := s.fighters[0]
	SimFixture.place_on_ground(f, 440)
	var right := SimFixture.only(1, 0, SimInput.encode(0, 100, 0))
	var left_ground := false
	for i in 30:
		sim.step(s, right)
		if f.ground < 0:
			left_ground = true
	check(left_ground, "should walk off the ledge")
	check_eq(f.act, Act.AIR)
	check(f.y > 0, "should be falling below the stage top")
	check(f.x - FighterParams.placeholder().width / 2 >= sim.stage.platforms[0].right,
			"solid stage side should push the fighter out")


func test_jump_double_jump_and_no_triple_jump() -> void:
	var sim := SimFixture.make_sim()
	var p := FighterParams.placeholder()
	var s := sim.new_match(1, 3)
	var f := s.fighters[0]
	var jump := SimFixture.only(1, 0, SimInput.encode(SimInput.BTN_JUMP, 0, 0))
	var idle := SimFixture.neutral(1)
	sim.step(s, jump)
	check_eq(f.vy, -p.jump_velocity + p.gravity)
	check_eq(f.act, Act.AIR)
	check_eq(f.jumps_left, 1)
	sim.step(s, jump)  # holding doesn't re-trigger
	check_eq(f.jumps_left, 1)
	sim.step(s, idle)
	sim.step(s, jump)
	check_eq(f.vy, -p.air_jump_velocity + p.gravity)
	check_eq(f.jumps_left, 0)
	sim.step(s, idle)
	var vy_before := f.vy
	sim.step(s, jump)
	check_eq(f.vy, vy_before + p.gravity, "third jump must not fire")


func test_drop_through_soft_platform() -> void:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(1, 3)
	var f := s.fighters[0]
	var plat: StageData.Platform = sim.stage.platforms[1]
	f.x = (plat.left + plat.right) / 2
	f.y = plat.top
	f.ground = 1
	SimFixture.run(sim, s, 5)
	check_eq(f.ground, 1, "should stand on soft platform")
	sim.step(s, SimFixture.only(1, 0, SimInput.encode(0, 0, 100)))
	check_eq(f.ground, -1)
	SimFixture.run(sim, s, 60)
	check_eq(f.ground, 0, "should land on the main stage")


func test_cannot_drop_through_solid_stage() -> void:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(1, 3)
	SimFixture.run(sim, s, 20, SimFixture.only(1, 0, SimInput.encode(0, 0, 100)))
	check_eq(s.fighters[0].ground, 0)
	check_eq(s.fighters[0].y, 0)


func _jab_setup(victim_damage10: int) -> Array:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(2, 3)
	SimFixture.place_on_ground(s.fighters[0], 0, 1)
	SimFixture.place_on_ground(s.fighters[1], 60, -1)
	s.fighters[1].damage10 = victim_damage10
	return [sim, s]


func test_jab_hits_exactly_once() -> void:
	var setup := _jab_setup(0)
	var sim: Simulation = setup[0]
	var s: MatchState = setup[1]
	var jab := FighterParams.placeholder().attacks[FighterParams.ATK_JAB]
	sim.step(s, SimFixture.only(2, 0, SimInput.encode(SimInput.BTN_ATTACK, 0, 0)))
	SimFixture.run(sim, s, jab.total)
	check_eq(s.fighters[1].damage10, jab.damage10, "multi-frame hitbox must hit once")
	check(s.fighters[1].kbx > 0, "victim launched away from attacker")


func test_hit_causes_hitstun_on_the_active_frame() -> void:
	var setup := _jab_setup(0)
	var sim: Simulation = setup[0]
	var s: MatchState = setup[1]
	var jab := FighterParams.placeholder().attacks[FighterParams.ATK_JAB]
	sim.step(s, SimFixture.only(2, 0, SimInput.encode(SimInput.BTN_ATTACK, 0, 0)))
	SimFixture.run(sim, s, jab.startup - 2)
	check_eq(s.fighters[1].damage10, 0, "no hit before startup")
	SimFixture.run(sim, s, 1)
	check_eq(s.fighters[1].damage10, jab.damage10, "hit on startup frame")
	check_eq(s.fighters[1].act, Act.HITSTUN)
	check(s.fighters[1].hitstun > 0, "hitstun set")


func _strong_kbx(victim_damage10: int) -> int:
	var setup := _jab_setup(victim_damage10)
	var sim: Simulation = setup[0]
	var s: MatchState = setup[1]
	sim.step(s, SimFixture.only(2, 0, SimInput.encode(SimInput.BTN_SPECIAL, 0, 0)))
	for i in 30:
		sim.step(s, SimFixture.neutral(2))
		if s.fighters[1].act == Act.HITSTUN:
			return s.fighters[1].kbx
	return 0


func test_knockback_scales_with_damage() -> void:
	var low := _strong_kbx(0)
	var high := _strong_kbx(1000)
	check(low > 0, "strong attack should connect")
	check(high > low * 2, "100%% launch (%d) should far exceed 0%% launch (%d)" % [high, low])


## Strong attack from center stage. Returns [stock lost, launched past the
## side blast zone]. (With no recovery move yet, a victim launched off-stage
## can still fall to the bottom blast zone, so "launched past" is what tests
## knockback scaling.)
func _strong_from_center(victim_damage10: int) -> Array[bool]:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(2, 3)
	SimFixture.place_on_ground(s.fighters[0], 0, 1)
	SimFixture.place_on_ground(s.fighters[1], 70, -1)
	var v := s.fighters[1]
	v.damage10 = victim_damage10
	sim.step(s, SimFixture.only(2, 0, SimInput.encode(SimInput.BTN_SPECIAL, 0, 0)))
	for i in 400:
		sim.step(s, SimFixture.neutral(2))
		if not v.is_alive():
			break
	# Position is left where the fighter died until respawn.
	return [v.stocks < 3, v.stocks < 3 and v.x > sim.stage.blast_right]


func test_strong_attack_launch_scales_to_ko() -> void:
	var at0 := _strong_from_center(0)
	check(not at0[0], "should stay on stage at 0%")
	check(not _strong_from_center(500)[1], "should not be launched past the blast zone at 50%")
	var at150 := _strong_from_center(1500)
	check(at150[0] and at150[1], "should be launched past the side blast zone at 150%")


func test_blast_zone_costs_a_stock_and_respawns() -> void:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(2, 3)
	var f := s.fighters[1]
	f.damage10 = 875
	f.x = sim.stage.blast_right + 1
	f.ground = -1
	sim.step(s, SimFixture.neutral(2))
	check_eq(f.stocks, 2)
	check_eq(f.act, Act.DEAD)
	check_eq(s.finished, 0)
	SimFixture.run(sim, s, Simulation.RESPAWN_FRAMES)
	check_eq(f.act, Act.AIR)
	check_eq(f.damage10, 0)
	check(f.invuln > 0, "respawn invulnerability")
	check_eq(Vector2i(f.x, f.y), sim.stage.respawn_position(1))


func test_every_blast_edge_kills() -> void:
	var sim := SimFixture.make_sim()
	var st := sim.stage
	var spots := [
		Vector2i(st.blast_left - 1, 0), Vector2i(st.blast_right + 1, 0),
		# Gravity moves a fighter ~1px before the check, so go a bit past.
		Vector2i(0, st.blast_top - Fx.px(20)), Vector2i(0, st.blast_bottom + 1),
	]
	for spot: Vector2i in spots:
		var s := sim.new_match(2, 3)
		s.fighters[0].x = spot.x
		s.fighters[0].y = spot.y
		s.fighters[0].ground = -1
		s.fighters[0].act = Act.AIR
		sim.step(s, SimFixture.neutral(2))
		check_eq(s.fighters[0].stocks, 2, "at %s" % spot)


func test_invulnerable_fighter_cannot_be_hit() -> void:
	var setup := _jab_setup(0)
	var sim: Simulation = setup[0]
	var s: MatchState = setup[1]
	s.fighters[1].invuln = 100
	sim.step(s, SimFixture.only(2, 0, SimInput.encode(SimInput.BTN_ATTACK, 0, 0)))
	SimFixture.run(sim, s, 20)
	check_eq(s.fighters[1].damage10, 0)


func test_losing_last_stock_ends_match() -> void:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(3, 1)
	s.fighters[0].x = sim.stage.blast_right + 1
	s.fighters[2].y = sim.stage.blast_bottom + 1
	sim.step(s, SimFixture.neutral(3))
	check_eq(s.fighters[0].act, Act.OUT)
	check_eq(s.fighters[2].act, Act.OUT)
	check_eq(s.finished, 1)
	check_eq(s.winner, 1)
	var frame := s.frame
	sim.step(s, SimFixture.neutral(3))
	check_eq(s.frame, frame, "finished match must not advance")


func test_eliminated_player_stays_out() -> void:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(3, 1)
	s.fighters[0].x = sim.stage.blast_right + 1
	sim.step(s, SimFixture.neutral(3))
	check_eq(s.finished, 0, "two players remain")
	SimFixture.run(sim, s, Simulation.RESPAWN_FRAMES * 2)
	check_eq(s.fighters[0].act, Act.OUT)


func test_eight_player_chaos_keeps_invariants() -> void:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(8, 3)
	var script := SimFixture.scripted_inputs(1234, 1800, 8)
	for inputs in script:
		sim.step(s, inputs)
		for f in s.fighters:
			check(f.damage10 >= 0 and f.damage10 <= Knockback.MAX_DAMAGE10, "damage in range")
			check(f.stocks >= 0 and f.stocks <= 3, "stocks in range")
			if f.ground >= 0:
				check_eq(f.y, sim.stage.platforms[f.ground].top, "grounded fighter sits on platform top")
	check(s.frame > 0, "simulation advanced")
