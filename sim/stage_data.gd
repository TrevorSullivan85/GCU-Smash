class_name StageData
extends RefCounted
## Immutable stage geometry in sim units. y grows downward (Godot convention).


class Platform:
	var left: int
	var right: int
	var top: int
	var bottom: int
	## Solid platforms block from all sides; soft ones only from above and can
	## be dropped through.
	var solid: bool

	func _init(p_left: int, p_right: int, p_top: int, p_bottom: int, p_solid: bool) -> void:
		left = p_left
		right = p_right
		top = p_top
		bottom = p_bottom
		solid = p_solid


var name := ""
var platforms: Array[Platform] = []
var blast_left := 0
var blast_right := 0
var blast_top := 0
var blast_bottom := 0
## Respawn points, one per player slot (wraps if fewer than players).
var respawn_points: Array[Vector2i] = []
## Half-width of the line players start on, at the main platform's top.
var spawn_half_span := 0


## Starting position (feet) for player `index` of `count`.
func spawn_position(index: int, count: int) -> Vector2i:
	var main: Platform = platforms[0]
	if count <= 1:
		return Vector2i((main.left + main.right) / 2, main.top)
	var x := -spawn_half_span + (2 * spawn_half_span * index) / (count - 1)
	return Vector2i(x, main.top)


func respawn_position(index: int) -> Vector2i:
	return respawn_points[index % respawn_points.size()]


## Battlefield-like layout: one solid main platform and three soft platforms.
static func proving_grounds() -> StageData:
	var s := StageData.new()
	s.name = "Proving Grounds"
	s.platforms = [
		Platform.new(Fx.px(-480), Fx.px(480), Fx.px(0), Fx.px(160), true),
		Platform.new(Fx.px(-330), Fx.px(-120), Fx.px(-160), Fx.px(-150), false),
		Platform.new(Fx.px(120), Fx.px(330), Fx.px(-160), Fx.px(-150), false),
		Platform.new(Fx.px(-105), Fx.px(105), Fx.px(-320), Fx.px(-310), false),
	]
	s.blast_left = Fx.px(-1440)
	s.blast_right = Fx.px(1440)
	s.blast_top = Fx.px(-1200)
	s.blast_bottom = Fx.px(840)
	s.spawn_half_span = Fx.px(400)
	for i in 8:
		# Spread respawn points over the stage, hovering above it.
		var x := Fx.px(-350) + (Fx.px(700) * i) / 7
		s.respawn_points.append(Vector2i(x, Fx.px(-420)))
	return s
