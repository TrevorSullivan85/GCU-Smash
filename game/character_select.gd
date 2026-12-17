extends Control
## "Press A to join" screen for 2-8 players. Joining/leaving is handled by the
## Lobby autoload; this screen only displays slots and starts the match.

const MIN_PLAYERS := 2

var _cards: Array[PanelContainer] = []
var _labels: Array[Label] = []
var _footer: Label
var _toast: Label
var _toast_time := 0.0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("141a26")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 24)
	root.offset_left = 40
	root.offset_right = -40
	root.offset_top = 32
	root.offset_bottom = -32
	add_child(root)

	var title := Label.new()
	title.text = "CHOOSE YOUR FIGHTER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	root.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	root.add_child(grid)
	for i in LobbyModel.MAX_PLAYERS:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 22)
		card.add_child(label)
		grid.add_child(card)
		_cards.append(card)
		_labels.append(label)

	_footer = Label.new()
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.add_theme_font_size_override("font_size", 26)
	root.add_child(_footer)

	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate = Color(1, 1, 1, 0.8)
	root.add_child(_toast)

	Lobby.slots_changed.connect(_refresh)
	Lobby.toast.connect(_on_toast)
	_refresh()


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""


func _min_players() -> int:
	# Debug builds can start solo for testing with one controller.
	return 1 if OS.is_debug_build() else MIN_PLAYERS


func _unhandled_input(event: InputEvent) -> void:
	var e := event as InputEventJoypadButton
	if e == null or not e.pressed or e.button_index != JOY_BUTTON_START:
		return
	if Lobby.model.slot_of_device(e.device) >= 0 and Lobby.model.player_count() >= _min_players():
		Lobby.start_match()


func _refresh() -> void:
	for i in LobbyModel.MAX_PLAYERS:
		var s: LobbyModel.Slot = Lobby.model.slots[i]
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(10)
		style.set_content_margin_all(12)
		if s == null:
			style.bg_color = Color("1f2738")
			_labels[i].text = "P%d\n\nPress A to join" % (i + 1)
			_labels[i].modulate = Color(1, 1, 1, 0.5)
		else:
			style.bg_color = Lobby.color_for_slot(i).darkened(0.55)
			style.border_color = Lobby.color_for_slot(i)
			style.set_border_width_all(4)
			_labels[i].text = "P%d\n\nPLACEHOLDER\n\n%s\n(B to leave)" % [i + 1, Input.get_joy_name(s.device)]
			_labels[i].modulate = Color.WHITE
		_cards[i].add_theme_stylebox_override("panel", style)

	var count := Lobby.model.player_count()
	var pads := Input.get_connected_joypads().size()
	if count >= _min_players():
		_footer.text = "%d players ready - press START to fight!" % count
	elif pads == 0:
		_footer.text = "Connect a controller"
	else:
		_footer.text = "Need at least %d players" % _min_players()


func _on_toast(text: String) -> void:
	_toast.text = text
	_toast_time = 3.0
