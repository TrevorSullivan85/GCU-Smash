extends Node
## Autoload "Lobby": owns controller -> player slot assignment for the whole
## session, and listens for controllers connecting/disconnecting at any time.

signal slots_changed
signal toast(text: String)

const PLAYER_COLORS: Array[Color] = [
	Color("ff5a5a"), Color("4fa3ff"), Color("ffd34d"), Color("5ad46a"),
	Color("ff8a3d"), Color("b77bff"), Color("3de0d0"), Color("ff7bc6"),
]

var model := LobbyModel.new()
## Lobby slot for each match player index (set when a match starts).
var match_slots: Array[int] = []
var stocks := 3


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if not OS.has_feature("editor") and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _input(event: InputEvent) -> void:
	var e := event as InputEventJoypadButton
	if e == null or not e.pressed:
		return
	if e.button_index == JOY_BUTTON_A and model.slot_of_device(e.device) < 0:
		var slot := model.press_join(e.device, Input.get_joy_guid(e.device))
		if slot >= 0:
			toast.emit("P%d: %s" % [slot + 1, Input.get_joy_name(e.device)])
			slots_changed.emit()
			get_viewport().set_input_as_handled()
	elif e.button_index == JOY_BUTTON_B and not model.in_match:
		if model.press_leave(e.device) >= 0:
			slots_changed.emit()
			get_viewport().set_input_as_handled()


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		var slot := model.device_connected(device, Input.get_joy_guid(device))
		if slot >= 0:
			toast.emit("P%d reconnected" % (slot + 1))
		else:
			toast.emit("Controller connected: %s" % Input.get_joy_name(device))
	else:
		var slot := model.device_disconnected(device)
		toast.emit("P%d controller disconnected" % (slot + 1) if slot >= 0 else "Controller disconnected")
	slots_changed.emit()


## Device currently bound to a lobby slot, or -1 (reads as neutral input).
func device_for_slot(slot: int) -> int:
	var s: LobbyModel.Slot = model.slots[slot]
	return s.device if s != null and s.connected else -1


func color_for_slot(slot: int) -> Color:
	return PLAYER_COLORS[slot % PLAYER_COLORS.size()]


func start_match() -> void:
	match_slots = model.joined_slots()
	model.start_match()
	get_tree().change_scene_to_file("res://game/match.tscn")


func end_match() -> void:
	model.end_match()
	match_slots.clear()
	slots_changed.emit()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://game/character_select.tscn")
