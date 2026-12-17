class_name FighterParams
extends RefCounted
## Immutable per-character tuning. Never mutated during a match, so it is not
## part of the rollback state. Speeds in sim units/frame, accels in units/frame^2.

const ATK_JAB := 0
const ATK_NAIR := 1
const ATK_STRONG := 2

var name := "Placeholder"
var width := Fx.px(50)
var height := Fx.px(100)
var weight := 100

var walk_speed := 6000
var ground_accel := 1200
var ground_friction := 900
var air_speed := 5000
var air_accel := 500
var air_friction := 150
var gravity := 600
var max_fall := 11000
var fast_fall := 16000
var jump_velocity := 16000
var air_jump_velocity := 14500
var air_jumps := 1

## Indexed by ATK_* constants.
var attacks: Array[AttackData] = []


static func placeholder() -> FighterParams:
	var p := FighterParams.new()
	p.attacks = [
		# Quick poke: low damage, low knockback, doesn't scale much.
		AttackData.make("jab", 3, 3, 14, Rect2i(10, -70, 55, 30), 40, 40, 25, 30),
		# Neutral air: hits around the body.
		AttackData.make("nair", 4, 8, 26, Rect2i(-45, -95, 90, 90), 80, 45, 25, 70),
		# Strong side attack: the kill move.
		AttackData.make("strong", 12, 4, 44, Rect2i(15, -80, 75, 50), 150, 40, 40, 100),
	]
	return p
