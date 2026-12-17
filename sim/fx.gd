class_name Fx
## Fixed-point helpers for the simulation.
##
## The sim is integer-only so it produces bit-identical results on every
## platform (Windows and Steam Deck/Linux) -- a hard requirement for rollback
## netcode. Float trig from the C library can differ by an ULP between
## platforms, so angles go through a hard-coded integer sine table instead.

## Sim units per pixel. Positions/velocities are ints in these units.
const ONE := 1000

## Trig results are scaled by this (sin(90) == TRIG_SCALE).
const TRIG_SCALE := 10000

## round(sin(deg) * 10000) for deg in 0..90. Do not regenerate at runtime.
const SIN_DEG := [
	0, 175, 349, 523, 698, 872, 1045, 1219, 1392, 1564, 1736, 1908, 2079, 2250, 2419,
	2588, 2756, 2924, 3090, 3256, 3420, 3584, 3746, 3907, 4067, 4226, 4384, 4540, 4695, 4848,
	5000, 5150, 5299, 5446, 5592, 5736, 5878, 6018, 6157, 6293, 6428, 6561, 6691, 6820, 6947,
	7071, 7193, 7314, 7431, 7547, 7660, 7771, 7880, 7986, 8090, 8192, 8290, 8387, 8480, 8572,
	8660, 8746, 8829, 8910, 8988, 9063, 9135, 9205, 9272, 9336, 9397, 9455, 9511, 9563, 9613,
	9659, 9703, 9744, 9781, 9816, 9848, 9877, 9903, 9925, 9945, 9962, 9976, 9986, 9994, 9998,
	10000,
]


## Integer sine of an integer angle in degrees, scaled by TRIG_SCALE.
static func sin_deg(deg: int) -> int:
	var d := posmod(deg, 360)
	if d <= 90:
		return SIN_DEG[d]
	if d <= 180:
		return SIN_DEG[180 - d]
	if d <= 270:
		return -SIN_DEG[d - 180]
	return -SIN_DEG[360 - d]


static func cos_deg(deg: int) -> int:
	return sin_deg(deg + 90)


static func px(pixels: int) -> int:
	return pixels * ONE


## Move `value` toward `target` by at most `step` (step >= 0).
static func approach(value: int, target: int, step: int) -> int:
	if value < target:
		return mini(value + step, target)
	if value > target:
		return maxi(value - step, target)
	return value


static func sign_of(v: int) -> int:
	if v > 0:
		return 1
	if v < 0:
		return -1
	return 0
