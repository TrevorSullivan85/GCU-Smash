class_name SimInput
## One player's input for one frame, packed into a single int.
##
## This is the only thing the sim reads from the outside world, and the only
## thing a rollback netcode layer needs to send per player per frame.
##   bits 0-7   buttons (BTN_*)
##   bits 8-15  stick X + 128   (-100 = full left, +100 = full right)
##   bits 16-23 stick Y + 128   (-100 = full up,   +100 = full down)

const BTN_ATTACK := 1
const BTN_SPECIAL := 2
const BTN_JUMP := 4
const BTN_SHIELD := 8

const STICK_MAX := 100

## encode(0, 0, 0)
const NEUTRAL := (128 << 8) | (128 << 16)


static func encode(buttons: int, stick_x: int, stick_y: int) -> int:
	var sx := clampi(stick_x, -STICK_MAX, STICK_MAX) + 128
	var sy := clampi(stick_y, -STICK_MAX, STICK_MAX) + 128
	return (buttons & 0xFF) | (sx << 8) | (sy << 16)


static func buttons(code: int) -> int:
	return code & 0xFF


static func stick_x(code: int) -> int:
	return ((code >> 8) & 0xFF) - 128


static func stick_y(code: int) -> int:
	return ((code >> 16) & 0xFF) - 128
