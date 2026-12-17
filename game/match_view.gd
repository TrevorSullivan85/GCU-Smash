extends Node2D
## Runs a match: reads controllers, steps the deterministic Simulation at a
## fixed 60 Hz in _physics_process, and draws the resulting state.
##
## Everything in here is presentation (floats are fine). Game rules belong in
## sim/ -- this node must never write to MatchState except via Simulation.step.

const Act := FighterState.Act
const SHOW_HITBOXES := true

var sim: Simulation
var state: MatchState
var paused := false
## Lobby slot for each player index, fixed for the whole match.
var _slots: Array[int] = []

var _camera: Camera2D
var _hud_labels: Array[Label] = []
var _overlay: Label


func _ready() -> void:
	sim = Simulation.new(StageData.proving_grounds(), [FighterParams.placeholder()])
	_slots = Lobby.match_slots.duplicate()
	state = sim.new_match(_slots.size(), Lobby.stocks)

	_camera = Camera2D.new()
	_camera.position = Vector2(0, -150)
	add_child(_camera)
	_camera.make_current()

	var hud := CanvasLayer.new()
	add_child(hud)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -110
	bar.offset_bottom = -16
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 12)
	hud.add_child(bar)
	for i in state.fighters.size():
		var label := Label.new()
		label.custom_minimum_size = Vector2(140, 0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 26)
		label.add_theme_color_override("font_color", Lobby.color_for_slot(_slots[i]))
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 8)
		bar.add_child(label)
		_hud_labels.append(label)

	_overlay = Label.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_overlay.add_theme_font_size_override("font_size", 40)
	_overlay.add_theme_color_override("font_outline_color", Color.BLACK)
	_overlay.add_theme_constant_override("outline_size", 12)
	hud.add_child(_overlay)

	Lobby.slots_changed.connect(_update_overlay)
	_update_hud()
	_update_overlay()


func _physics_process(_delta: float) -> void:
	if paused or state.finished or Lobby.model.has_orphans():
		return
	var inputs := PackedInt32Array()
	inputs.resize(state.fighters.size())
	for i in state.fighters.size():
		inputs[i] = PadReader.read(Lobby.device_for_slot(_slots[i]))
	sim.step(state, inputs)
	_update_hud()
	if state.finished:
		_update_overlay()
	queue_redraw()


func _process(delta: float) -> void:
	_update_camera(delta)


func _unhandled_input(event: InputEvent) -> void:
	var e := event as InputEventJoypadButton
	if e == null or not e.pressed or Lobby.model.slot_of_device(e.device) < 0:
		return
	if e.button_index == JOY_BUTTON_START:
		if state.finished:
			Lobby.end_match()
		else:
			paused = not paused
			_update_overlay()
	elif e.button_index == JOY_BUTTON_BACK and paused:
		Lobby.end_match()


func _update_overlay() -> void:
	if state.finished:
		if state.winner >= 0:
			_overlay.text = "P%d WINS!\n\nPress START" % (_slots[state.winner] + 1)
		else:
			_overlay.text = "NO CONTEST\n\nPress START"
	elif Lobby.model.has_orphans():
		var names := PackedStringArray()
		for slot in Lobby.model.orphaned_slots():
			names.append("P%d" % (slot + 1))
		_overlay.text = "%s controller disconnected\n\nReconnect it, or press A on another controller to take over" \
				% ", ".join(names)
	elif paused:
		_overlay.text = "PAUSED\n\nSTART: resume    SELECT/VIEW: quit"
	else:
		_overlay.text = ""


func _update_hud() -> void:
	for i in state.fighters.size():
		var f := state.fighters[i]
		var slot := _slots[i]
		if f.act == Act.OUT:
			_hud_labels[i].text = "P%d\nOUT" % (slot + 1)
		else:
			_hud_labels[i].text = "P%d\n%d%%\n%s" % [slot + 1, f.damage10 / 10, "● ".repeat(f.stocks).strip_edges()]


func _update_camera(delta: float) -> void:
	var stage := sim.stage
	var main: StageData.Platform = stage.platforms[0]
	var rect := Rect2(_px(main.left, main.top - Fx.px(350)), Vector2.ZERO)
	rect = rect.expand(_px(main.right, main.bottom))
	for f in state.fighters:
		if f.is_alive():
			rect = rect.expand(_px(f.x, f.y)).expand(_px(f.x, f.y - Fx.px(120)))
	rect = rect.grow(120)
	var view := get_viewport_rect().size
	var z := minf(view.x / rect.size.x, view.y / rect.size.y)
	z = clampf(z, 0.35, 1.2)
	var t := 1.0 - exp(-delta * 4.0)
	_camera.position = _camera.position.lerp(rect.get_center(), t)
	_camera.zoom = _camera.zoom.lerp(Vector2(z, z), t)


func _draw() -> void:
	var stage := sim.stage
	# Blast zones.
	var blast := Rect2(_px(stage.blast_left, stage.blast_top),
			_px(stage.blast_right - stage.blast_left, stage.blast_bottom - stage.blast_top))
	draw_rect(blast, Color(1, 0.3, 0.3, 0.35), false, 4.0)
	# Platforms.
	for plat in stage.platforms:
		var r := Rect2(_px(plat.left, plat.top), _px(plat.right - plat.left, plat.bottom - plat.top))
		draw_rect(r, Color("5d6b85") if plat.solid else Color("8fa3bf"))
		draw_line(r.position, Vector2(r.end.x, r.position.y), Color("c9d6ea"), 4.0)

	for i in state.fighters.size():
		var f := state.fighters[i]
		if not f.is_alive():
			continue
		if f.invuln > 0 and (f.invuln / 4) % 2 == 0:
			continue
		var p: FighterParams = sim.roster[f.character]
		var color := Lobby.color_for_slot(_slots[i])
		if f.act == Act.HITSTUN:
			color = color.lightened(0.5)
		var body := Rect2(_px(f.x - p.width / 2, f.y - p.height), _px(p.width, p.height))
		draw_rect(body, color)
		# Eye shows facing.
		var eye := _px(f.x + f.facing * p.width / 4, f.y - p.height * 3 / 4)
		draw_circle(eye, 6.0, Color.WHITE)
		draw_string(ThemeDB.fallback_font, body.position + Vector2(0, -10),
				"P%d" % (_slots[i] + 1), HORIZONTAL_ALIGNMENT_CENTER, body.size.x, 22, color)
		if SHOW_HITBOXES and f.act == Act.ATTACK:
			var atk: AttackData = p.attacks[f.attack_id]
			if atk.is_active(f.act_frame):
				var hx := f.x + atk.box_x if f.facing >= 0 else f.x - atk.box_x - atk.box_w
				draw_rect(Rect2(_px(hx, f.y + atk.box_y), _px(atk.box_w, atk.box_h)), Color(1, 0.2, 0.2, 0.5))


static func _px(x: int, y: int) -> Vector2:
	return Vector2(x, y) / float(Fx.ONE)
