extends TestCase
## Smoke tests: the game scenes load, enter the tree and tick without errors.
## (Controllers can't be simulated headlessly, so devices are fake ids that
## read as neutral input.)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _lobby() -> Node:
	return _root().get_node("/root/Lobby")


func test_character_select_builds_eight_cards() -> void:
	var scene: Control = load("res://game/character_select.tscn").instantiate()
	_root().add_child(scene)
	check_eq(scene._cards.size(), 8)
	scene.queue_free()


func test_match_scene_runs_frames() -> void:
	var lobby := _lobby()
	lobby.model = LobbyModel.new()
	lobby.model.press_join(100, "fake")
	lobby.model.press_join(101, "fake")
	lobby.model.start_match()
	lobby.match_slots = lobby.model.joined_slots()
	var scene: Node2D = load("res://game/match.tscn").instantiate()
	_root().add_child(scene)
	for i in 10:
		scene._physics_process(1.0 / 60.0)
		scene._process(1.0 / 60.0)
	check_eq(scene.state.frame, 10)
	check_eq(scene.state.fighters.size(), 2)

	# Unplugging mid-match pauses the simulation until the slot is reclaimed.
	lobby.model.device_disconnected(101)
	scene._physics_process(1.0 / 60.0)
	check_eq(scene.state.frame, 10, "paused while a controller is missing")
	lobby.model.device_connected(101, "fake")
	scene._physics_process(1.0 / 60.0)
	check_eq(scene.state.frame, 11)

	scene.queue_free()
	lobby.model = LobbyModel.new()
	lobby.match_slots.clear()
