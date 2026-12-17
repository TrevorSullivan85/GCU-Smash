class_name Simulation
extends RefCounted
## Deterministic, fixed-timestep game rules.
##
## step(state, inputs) advances exactly one 60 Hz frame. It reads only
## `state`, `inputs` and immutable config (stage, roster), uses integer math
## only, and iterates players in index order. Given the same starting state
## and inputs it produces the same result on every machine, which is what a
## rollback netcode layer needs: save state -> step with predicted inputs ->
## restore + re-step when real inputs arrive.

const Act := FighterState.Act

const RESPAWN_FRAMES := 90
const RESPAWN_INVULN := 120
## Stick deflection (out of 100) needed to walk / turn / fast-fall / drop.
const WALK_THRESHOLD := 20
const TILT_THRESHOLD := 30
const DOWN_THRESHOLD := 70
const DROP_FRAMES := 12

var stage: StageData
## FighterParams indexed by FighterState.character.
var roster: Array[FighterParams]


func _init(p_stage: StageData, p_roster: Array[FighterParams]) -> void:
	stage = p_stage
	roster = p_roster


func new_match(player_count: int, stocks: int, characters: Array[int] = []) -> MatchState:
	assert(player_count >= 1 and player_count <= 8)
	var s := MatchState.new()
	for i in player_count:
		var f := FighterState.new()
		f.character = characters[i] if i < characters.size() else 0
		var pos := stage.spawn_position(i, player_count)
		f.x = pos.x
		f.y = pos.y
		f.ground = 0
		f.facing = 1 if f.x <= 0 else -1
		f.stocks = stocks
		f.act = Act.IDLE
		f.jumps_left = roster[f.character].air_jumps
		s.fighters.append(f)
	return s


## Advance one frame. `inputs[i]` is SimInput-encoded input for player i.
func step(s: MatchState, inputs: PackedInt32Array) -> void:
	if s.finished:
		return
	s.frame += 1
	var n := s.fighters.size()
	for i in n:
		var code := inputs[i] if i < inputs.size() else SimInput.NEUTRAL
		_update_fighter(s.fighters[i], i, code)
	_resolve_hits(s)
	for f in s.fighters:
		_check_blast_zone(f)
	_check_finished(s)


# --- per-fighter update -----------------------------------------------------

func _update_fighter(f: FighterState, index: int, code: int) -> void:
	var btn := SimInput.buttons(code)
	var pressed := btn & ~f.prev_buttons
	f.prev_buttons = btn

	if f.act == Act.OUT:
		return
	if f.act == Act.DEAD:
		f.respawn_timer -= 1
		if f.respawn_timer <= 0:
			_respawn(f, index)
		return

	var p := roster[f.character]
	var sx := SimInput.stick_x(code)
	var sy := SimInput.stick_y(code)
	if f.invuln > 0:
		f.invuln -= 1
	if f.drop_timer > 0:
		f.drop_timer -= 1
	f.act_frame += 1

	match f.act:
		Act.HITSTUN:
			f.hitstun -= 1
			if f.hitstun <= 0:
				_set_act(f, Act.IDLE if f.ground >= 0 else Act.AIR)
			if f.ground >= 0:
				f.vx = Fx.approach(f.vx, 0, p.ground_friction)
		Act.ATTACK:
			if f.act_frame > p.attacks[f.attack_id].total:
				_set_act(f, Act.IDLE if f.ground >= 0 else Act.AIR)
				_actionable(f, p, sx, sy, pressed)
			elif f.ground >= 0:
				f.vx = Fx.approach(f.vx, 0, p.ground_friction)
			else:
				_air_drift(f, p, sx)
		_:
			_actionable(f, p, sx, sy, pressed)

	_integrate(f, p)


## IDLE / AIR: the player has control.
func _actionable(f: FighterState, p: FighterParams, sx: int, sy: int, pressed: int) -> void:
	var grounded := f.ground >= 0
	if pressed & SimInput.BTN_SPECIAL:
		if absi(sx) >= TILT_THRESHOLD:
			f.facing = Fx.sign_of(sx)
		_start_attack(f, FighterParams.ATK_STRONG)
		return
	if pressed & SimInput.BTN_ATTACK:
		_start_attack(f, FighterParams.ATK_JAB if grounded else FighterParams.ATK_NAIR)
		return
	if pressed & SimInput.BTN_JUMP:
		if grounded:
			f.vy = -p.jump_velocity
			f.ground = -1
			f.jumps_left = p.air_jumps
			f.fast_falling = 0
			_set_act(f, Act.AIR)
			_air_drift(f, p, sx)
			return
		if f.jumps_left > 0:
			f.jumps_left -= 1
			f.vy = -p.air_jump_velocity
			f.fast_falling = 0
			if absi(sx) >= WALK_THRESHOLD:
				f.vx = (sx * p.air_speed) / SimInput.STICK_MAX
			return

	if grounded:
		if sy >= DOWN_THRESHOLD and not stage.platforms[f.ground].solid:
			f.ground = -1
			f.drop_timer = DROP_FRAMES
			_set_act(f, Act.AIR)
			return
		if absi(sx) >= WALK_THRESHOLD:
			f.facing = Fx.sign_of(sx)
			f.vx = Fx.approach(f.vx, (sx * p.walk_speed) / SimInput.STICK_MAX, p.ground_accel)
		else:
			f.vx = Fx.approach(f.vx, 0, p.ground_friction)
	else:
		_air_drift(f, p, sx)
		if sy >= DOWN_THRESHOLD and f.vy > 0:
			f.fast_falling = 1


func _air_drift(f: FighterState, p: FighterParams, sx: int) -> void:
	if absi(sx) >= WALK_THRESHOLD:
		var target := (sx * p.air_speed) / SimInput.STICK_MAX
		f.vx = Fx.approach(f.vx, target, p.air_accel)
	else:
		f.vx = Fx.approach(f.vx, 0, p.air_friction)


func _start_attack(f: FighterState, attack_id: int) -> void:
	_set_act(f, Act.ATTACK)
	f.act_frame = 1
	f.attack_id = attack_id
	f.hit_mask = 0


func _set_act(f: FighterState, act: int) -> void:
	f.act = act
	f.act_frame = 0
	if act != Act.ATTACK:
		f.attack_id = -1
		f.hit_mask = 0


# --- movement & collision -----------------------------------------------------

func _integrate(f: FighterState, p: FighterParams) -> void:
	if f.ground < 0:
		if f.fast_falling:
			f.vy = p.fast_fall
		else:
			f.vy = mini(f.vy + p.gravity, p.max_fall)
	f.kbx = Fx.approach(f.kbx, 0, f.kb_decay_x)
	f.kby = Fx.approach(f.kby, 0, f.kb_decay_y)

	var half_w := p.width / 2
	var was_ground := f.ground
	var dx := f.vx + f.kbx
	var dy := f.vy + f.kby

	# X axis: push out of solid platforms.
	f.x += dx
	for plat in stage.platforms:
		if not plat.solid:
			continue
		var overlap_y := f.y > plat.top and f.y - p.height < plat.bottom
		var overlap_x := f.x + half_w > plat.left and f.x - half_w < plat.right
		if overlap_y and overlap_x:
			# Push out the side with the least penetration.
			var pen_left := f.x + half_w - plat.left
			var pen_right := plat.right - (f.x - half_w)
			f.x = plat.left - half_w if pen_left < pen_right else plat.right + half_w
			f.vx = 0
			f.kbx = 0

	# Y axis: land on tops, bonk on solid undersides.
	var old_y := f.y
	f.y += dy
	f.ground = -1
	if dy >= 0:
		var best := -1
		for i in stage.platforms.size():
			var plat := stage.platforms[i]
			if not plat.solid and f.drop_timer > 0:
				continue
			if f.x < plat.left or f.x > plat.right:
				continue
			if old_y <= plat.top and f.y >= plat.top:
				if best < 0 or plat.top < stage.platforms[best].top:
					best = i
		if best >= 0:
			f.y = stage.platforms[best].top
			f.ground = best
			f.vy = 0
			f.kby = 0
			f.fast_falling = 0
			f.jumps_left = p.air_jumps
			if was_ground < 0:
				_on_land(f)
	else:
		for plat in stage.platforms:
			if not plat.solid:
				continue
			if f.x + half_w <= plat.left or f.x - half_w >= plat.right:
				continue
			if old_y - p.height >= plat.bottom and f.y - p.height < plat.bottom:
				f.y = plat.bottom + p.height
				f.vy = 0
				f.kby = 0

	if f.ground < 0 and was_ground >= 0 and f.act == Act.IDLE:
		_set_act(f, Act.AIR)


func _on_land(f: FighterState) -> void:
	match f.act:
		Act.AIR:
			_set_act(f, Act.IDLE)
		Act.ATTACK:
			# Aerials end on landing (no landing lag yet).
			if f.attack_id == FighterParams.ATK_NAIR:
				_set_act(f, Act.IDLE)


# --- combat ------------------------------------------------------------------

func _resolve_hits(s: MatchState) -> void:
	# Collect first, then apply, so trades are symmetric regardless of index.
	var hits: Array[Vector2i] = []
	var n := s.fighters.size()
	for i in n:
		var a := s.fighters[i]
		if a.act != Act.ATTACK:
			continue
		var atk := roster[a.character].attacks[a.attack_id]
		if not atk.is_active(a.act_frame):
			continue
		var hx0: int
		if a.facing >= 0:
			hx0 = a.x + atk.box_x
		else:
			hx0 = a.x - atk.box_x - atk.box_w
		var hx1 := hx0 + atk.box_w
		var hy0 := a.y + atk.box_y
		var hy1 := hy0 + atk.box_h
		for j in n:
			if j == i or (a.hit_mask & (1 << j)):
				continue
			var v := s.fighters[j]
			if not v.is_alive() or v.invuln > 0:
				continue
			var vp := roster[v.character]
			var vx0 := v.x - vp.width / 2
			var vx1 := v.x + vp.width / 2
			var vy0 := v.y - vp.height
			if hx0 < vx1 and hx1 > vx0 and hy0 < v.y and hy1 > vy0:
				hits.append(Vector2i(i, j))
	for h in hits:
		var a := s.fighters[h.x]
		a.hit_mask |= 1 << h.y
		_apply_hit(a, s.fighters[h.y], roster[a.character].attacks[a.attack_id])


func _apply_hit(a: FighterState, v: FighterState, atk: AttackData) -> void:
	var vp := roster[v.character]
	v.damage10 = mini(v.damage10 + atk.damage10, Knockback.MAX_DAMAGE10)
	var kb_m := Knockback.milli_kb(v.damage10, atk.damage10, vp.weight, atk.kbg, atk.bkb)
	var speed := Knockback.launch_speed(kb_m)
	var dir := a.facing
	var c := Fx.cos_deg(atk.angle)
	var sn := Fx.sin_deg(atk.angle)
	v.kbx = (speed * c / Fx.TRIG_SCALE) * dir
	v.kby = -(speed * sn / Fx.TRIG_SCALE)
	v.kb_decay_x = absi(Knockback.LAUNCH_DECAY * c / Fx.TRIG_SCALE)
	v.kb_decay_y = absi(Knockback.LAUNCH_DECAY * sn / Fx.TRIG_SCALE)
	v.vx = 0
	v.vy = 0
	v.fast_falling = 0
	v.facing = -dir
	_set_act(v, Act.HITSTUN)
	v.hitstun = maxi(1, Knockback.hitstun_frames(kb_m))


# --- stocks ------------------------------------------------------------------

func _check_blast_zone(f: FighterState) -> void:
	if not f.is_alive():
		return
	if f.x >= stage.blast_left and f.x <= stage.blast_right \
			and f.y >= stage.blast_top and f.y <= stage.blast_bottom:
		return
	f.stocks -= 1
	f.vx = 0
	f.vy = 0
	f.kbx = 0
	f.kby = 0
	f.ground = -1
	f.hitstun = 0
	_set_act(f, Act.OUT if f.stocks <= 0 else Act.DEAD)
	if f.act == Act.DEAD:
		f.respawn_timer = RESPAWN_FRAMES


func _respawn(f: FighterState, index: int) -> void:
	var pos := stage.respawn_position(index)
	f.x = pos.x
	f.y = pos.y
	f.vx = 0
	f.vy = 0
	f.kbx = 0
	f.kby = 0
	f.damage10 = 0
	f.ground = -1
	f.fast_falling = 0
	f.drop_timer = 0
	f.jumps_left = roster[f.character].air_jumps
	f.invuln = RESPAWN_INVULN
	f.facing = 1 if f.x <= 0 else -1
	_set_act(f, Act.AIR)


func _check_finished(s: MatchState) -> void:
	var alive := s.alive_count()
	var n := s.fighters.size()
	if (n >= 2 and alive <= 1) or (n == 1 and alive == 0):
		s.finished = 1
		s.winner = -1
		for i in n:
			if s.fighters[i].act != Act.OUT:
				s.winner = i
