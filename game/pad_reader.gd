class_name PadReader
## Reads one controller and quantizes it to a SimInput code.
##
## This is the float -> int boundary: analog values are quantized here, before
## they reach the sim, so the sim (and any future netcode) only sees ints.

const DEADZONE := 0.2

const ATTACK_BUTTONS := [JOY_BUTTON_A]
const SPECIAL_BUTTONS := [JOY_BUTTON_B]
const JUMP_BUTTONS := [JOY_BUTTON_X, JOY_BUTTON_Y]
const SHIELD_BUTTONS := [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]


static func read(device: int) -> int:
	if device < 0:
		return SimInput.NEUTRAL
	var stick := Vector2(
		Input.get_joy_axis(device, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
	if stick.length() < DEADZONE:
		stick = Vector2.ZERO
	var sx := roundi(clampf(stick.x, -1.0, 1.0) * SimInput.STICK_MAX)
	var sy := roundi(clampf(stick.y, -1.0, 1.0) * SimInput.STICK_MAX)
	# D-pad overrides the stick (full deflection).
	if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT):
		sx = -SimInput.STICK_MAX
	elif Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT):
		sx = SimInput.STICK_MAX
	if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP):
		sy = -SimInput.STICK_MAX
	elif Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN):
		sy = SimInput.STICK_MAX

	var buttons := 0
	if _any(device, ATTACK_BUTTONS):
		buttons |= SimInput.BTN_ATTACK
	if _any(device, SPECIAL_BUTTONS):
		buttons |= SimInput.BTN_SPECIAL
	if _any(device, JUMP_BUTTONS):
		buttons |= SimInput.BTN_JUMP
	if _any(device, SHIELD_BUTTONS) \
			or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.5 \
			or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.5:
		buttons |= SimInput.BTN_SHIELD
	return SimInput.encode(buttons, sx, sy)


static func _any(device: int, list: Array) -> bool:
	for b in list:
		if Input.is_joy_button_pressed(device, b):
			return true
	return false
