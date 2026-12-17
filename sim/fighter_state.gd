class_name FighterState
extends RefCounted
## Mutable per-fighter state. Everything that changes during a match lives
## here (or in MatchState) so a snapshot fully captures the game for rollback.
##
## Rules: every field is an int and must be listed in FIELDS, which defines the
## serialization order. Adding a field without listing it breaks rollback.

enum Act { IDLE, AIR, ATTACK, HITSTUN, DEAD, OUT }

const FIELDS: Array[StringName] = [
	&"character", &"x", &"y", &"vx", &"vy", &"kbx", &"kby", &"kb_decay_x", &"kb_decay_y",
	&"facing", &"damage10", &"stocks", &"act", &"act_frame", &"attack_id", &"hit_mask",
	&"hitstun", &"ground", &"jumps_left", &"fast_falling", &"drop_timer", &"invuln",
	&"respawn_timer", &"prev_buttons",
]

var character := 0
## Position of the feet (bottom-center), sim units.
var x := 0
var y := 0
## Self-propelled velocity (walking, jumping, gravity).
var vx := 0
var vy := 0
## Launch velocity from knockback; decays separately from self velocity.
var kbx := 0
var kby := 0
var kb_decay_x := 0
var kb_decay_y := 0
var facing := 1
var damage10 := 0
var stocks := 0
var act: int = Act.IDLE
## Frames spent in the current act (1 on the first frame).
var act_frame := 0
var attack_id := -1
## Bit i set = this attack instance already hit player i.
var hit_mask := 0
var hitstun := 0
## Index of the platform we're standing on, -1 when airborne.
var ground := -1
var jumps_left := 0
var fast_falling := 0
## While > 0, soft platforms are ignored (dropping through).
var drop_timer := 0
var invuln := 0
var respawn_timer := 0
var prev_buttons := 0


func is_alive() -> bool:
	return act != Act.DEAD and act != Act.OUT


func write_to(buf: StreamPeerBuffer) -> void:
	for f in FIELDS:
		buf.put_64(get(f))


func read_from(buf: StreamPeerBuffer) -> void:
	for f in FIELDS:
		set(f, buf.get_64())
