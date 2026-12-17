class_name SimFixture
## Helpers for building and driving simulations in tests.


static func make_sim() -> Simulation:
	var roster: Array[FighterParams] = [FighterParams.placeholder()]
	return Simulation.new(StageData.proving_grounds(), roster)


static func neutral(count: int) -> PackedInt32Array:
	var a := PackedInt32Array()
	a.resize(count)
	a.fill(SimInput.NEUTRAL)
	return a


## Inputs where `player` uses `code` and everyone else is neutral.
static func only(count: int, player: int, code: int) -> PackedInt32Array:
	var a := neutral(count)
	a[player] = code
	return a


static func run(sim: Simulation, s: MatchState, frames: int, inputs: PackedInt32Array = PackedInt32Array()) -> void:
	var inp := inputs if not inputs.is_empty() else neutral(s.fighters.size())
	for i in frames:
		sim.step(s, inp)


## Place a fighter standing on the main platform at x (pixels).
static func place_on_ground(f: FighterState, x_px: int, facing: int = 1) -> void:
	f.x = Fx.px(x_px)
	f.y = 0
	f.vx = 0
	f.vy = 0
	f.ground = 0
	f.facing = facing
	f.act = FighterState.Act.IDLE
	f.act_frame = 0


## Deterministic pseudo-random input script (LCG), for replay tests.
static func scripted_inputs(seed: int, frames: int, players: int) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var r := seed
	var held := PackedInt32Array()
	held.resize(players)
	held.fill(SimInput.NEUTRAL)
	for fr in frames:
		var frame_inputs := PackedInt32Array()
		frame_inputs.resize(players)
		for p in players:
			r = (r * 1103515245 + 12345) & 0x7FFFFFFF
			if (r >> 8) % 6 == 0:  # change input ~every 6 frames
				r = (r * 1103515245 + 12345) & 0x7FFFFFFF
				var buttons := (r >> 4) & 0x7 if (r >> 12) % 3 == 0 else 0
				var sx := ((r >> 9) % 201) - 100
				var sy := ((r >> 17) % 201) - 100
				held[p] = SimInput.encode(buttons, sx, sy)
			frame_inputs[p] = held[p]
		out.append(frame_inputs)
	return out
