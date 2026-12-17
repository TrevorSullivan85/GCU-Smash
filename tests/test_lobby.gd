extends TestCase


func test_join_takes_lowest_free_slot_and_ignores_duplicates() -> void:
	var m := LobbyModel.new()
	check_eq(m.press_join(3, "xbox"), 0)
	check_eq(m.press_join(0, "deck"), 1)
	check_eq(m.press_join(3, "xbox"), -1, "same controller can't join twice")
	check_eq(m.player_count(), 2)
	check_eq(m.press_leave(3), 0)
	check_eq(m.press_join(7, "ps"), 0, "freed slot is reused first")


func test_max_eight_players() -> void:
	var m := LobbyModel.new()
	for d in 8:
		check_eq(m.press_join(d, "pad"), d)
	check_eq(m.press_join(8, "pad"), -1)
	check_eq(m.player_count(), 8)


func test_unplug_in_select_frees_slot() -> void:
	var m := LobbyModel.new()
	m.press_join(0, "a")
	m.press_join(1, "b")
	check_eq(m.device_disconnected(0), 0)
	check_eq(m.joined_slots(), [1] as Array[int])
	check(not m.has_orphans(), "no orphans outside a match")
	check_eq(m.device_disconnected(5), -1, "unknown device is ignored")


func test_unplug_mid_match_orphans_slot() -> void:
	var m := LobbyModel.new()
	m.press_join(0, "a")
	m.press_join(1, "b")
	m.start_match()
	check_eq(m.device_disconnected(1), 1)
	check_eq(m.player_count(), 2, "player keeps their slot")
	check(m.has_orphans(), "slot is orphaned")
	check_eq(m.slot_of_device(1), -1)


func test_same_controller_reconnecting_reclaims_automatically() -> void:
	var m := LobbyModel.new()
	m.press_join(0, "a")
	m.press_join(1, "b")
	m.start_match()
	m.device_disconnected(1)
	check_eq(m.device_connected(1, "b"), 1)
	check(not m.has_orphans(), "reclaimed")
	check_eq(m.slot_of_device(1), 1)


func test_different_controller_needs_a_press_to_take_over() -> void:
	var m := LobbyModel.new()
	m.press_join(0, "a")
	m.press_join(1, "b")
	m.press_join(2, "c")
	m.start_match()
	m.device_disconnected(2)
	m.device_disconnected(1)
	check_eq(m.device_connected(4, "b"), -1, "new device id is not auto-assigned")
	check_eq(m.press_join(4, "b"), 1, "A claims lowest orphaned slot")
	check_eq(m.press_join(5, "z"), 2)
	check(not m.has_orphans(), "all reclaimed")


func test_no_new_players_mid_match() -> void:
	var m := LobbyModel.new()
	m.press_join(0, "a")
	m.press_join(1, "b")
	m.start_match()
	check_eq(m.press_join(2, "c"), -1)
	check_eq(m.press_leave(0), -1, "can't leave mid-match")
	check_eq(m.player_count(), 2)


func test_end_match_drops_orphans() -> void:
	var m := LobbyModel.new()
	m.press_join(0, "a")
	m.press_join(1, "b")
	m.start_match()
	m.device_disconnected(0)
	m.end_match()
	check_eq(m.joined_slots(), [1] as Array[int])
	check(not m.in_match, "back in select")
