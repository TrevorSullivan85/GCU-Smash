class_name AttackData
extends RefCounted
## Immutable frame data for one attack. Distances are in sim units.

var name: String
## Frame numbers are 1-based: the frame the button is pressed is frame 1.
var startup: int
var active: int
var total: int
## Hitbox relative to the fighter's feet, as if facing right (+x forward, -y up).
var box_x: int
var box_y: int
var box_w: int
var box_h: int
## Damage in tenths of a percent (40 = 4.0%).
var damage10: int
## Launch angle in degrees: 0 = straight forward, 90 = straight up.
var angle: int
## Base knockback and knockback growth (Smash-style; kbg 100 = 1.0x).
var bkb: int
var kbg: int


static func make(p_name: String, p_startup: int, p_active: int, p_total: int,
		box_px: Rect2i, p_damage10: int, p_angle: int, p_bkb: int, p_kbg: int) -> AttackData:
	var a := AttackData.new()
	a.name = p_name
	a.startup = p_startup
	a.active = p_active
	a.total = p_total
	a.box_x = Fx.px(box_px.position.x)
	a.box_y = Fx.px(box_px.position.y)
	a.box_w = Fx.px(box_px.size.x)
	a.box_h = Fx.px(box_px.size.y)
	a.damage10 = p_damage10
	a.angle = p_angle
	a.bkb = p_bkb
	a.kbg = p_kbg
	return a


func is_active(frame: int) -> bool:
	return frame >= startup and frame < startup + active
