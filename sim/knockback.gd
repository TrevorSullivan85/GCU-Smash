class_name Knockback
## Smash-style knockback scaling in integer math.
##
## Reference formula (all values in "percent" / Smash units):
##   kb = ((p/10 + p*d/20) * 200/(w+100) * 1.4 + 18) * kbg/100 + bkb
## where p is the victim's percent AFTER the hit and d is the hit's damage.
## We work in "milli-knockback" (kb * 1000) to keep precision without floats.

## Launch speed in sim units/frame per unit of knockback: 0.18 px/frame.
## (Smash uses 0.03 units/frame; our stage is ~6x Smash units in pixels.)
const SPEED_PER_KB_NUM := 18
const SPEED_PER_KB_DEN := 100
## Launch speed lost per frame, in sim units (0.3 px/frame^2).
const LAUNCH_DECAY := 300
## Hitstun frames = kb * 0.4
const HITSTUN_NUM := 4
const HITSTUN_DEN := 10
const MAX_DAMAGE10 := 9999


## Knockback * 1000. `victim_damage10` is the victim's damage after the hit.
static func milli_kb(victim_damage10: int, hit_damage10: int, weight: int, kbg: int, bkb: int) -> int:
	var p_m := victim_damage10 * 100  # percent * 1000
	var a_m := p_m / 10 + (p_m * hit_damage10) / 200  # (p/10 + p*d/20) * 1000
	var b_m := (a_m * 200 * 14) / ((weight + 100) * 10) + 18000
	return (b_m * kbg) / 100 + bkb * 1000


## Initial launch speed in sim units per frame.
static func launch_speed(kb_m: int) -> int:
	return (kb_m * SPEED_PER_KB_NUM) / SPEED_PER_KB_DEN


static func hitstun_frames(kb_m: int) -> int:
	return (kb_m * HITSTUN_NUM) / (HITSTUN_DEN * 1000)
