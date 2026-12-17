extends TestCase
## Guards the properties rollback netcode depends on.

const PLAYERS := 8
const FRAMES := 1200


func _play(inputs: Array[PackedInt32Array]) -> MatchState:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(PLAYERS, 3)
	for frame_inputs in inputs:
		sim.step(s, frame_inputs)
	return s


func test_same_inputs_produce_identical_state() -> void:
	var inputs := SimFixture.scripted_inputs(42, FRAMES, PLAYERS)
	var a := _play(inputs)
	var b := _play(inputs)
	check_eq(a.serialize(), b.serialize())
	check_eq(a.checksum(), b.checksum())
	var other := _play(SimFixture.scripted_inputs(43, FRAMES, PLAYERS))
	check(other.checksum() != a.checksum(), "different inputs should diverge")


func test_serialize_roundtrip() -> void:
	var s := _play(SimFixture.scripted_inputs(7, 600, PLAYERS))
	var copy := MatchState.deserialize(s.serialize())
	check_eq(copy.serialize(), s.serialize())
	check_eq(copy.checksum(), s.checksum())
	check_eq(copy.frame, s.frame)


func test_rollback_and_resimulate_matches_straight_run() -> void:
	var inputs := SimFixture.scripted_inputs(99, FRAMES, PLAYERS)
	var sim := SimFixture.make_sim()
	var s := sim.new_match(PLAYERS, 3)
	var snapshot := PackedByteArray()
	var rollback_frame := 500
	for i in FRAMES:
		if i == rollback_frame:
			snapshot = s.serialize()
		sim.step(s, inputs[i])
	var expected := s.checksum()

	# Restore, run with mispredicted inputs (repeat last known input), then roll
	# back again and replay the real inputs -- as a rollback layer would.
	var r := MatchState.deserialize(snapshot)
	for i in range(rollback_frame, rollback_frame + 30):
		sim.step(r, inputs[rollback_frame - 1])
	r = MatchState.deserialize(snapshot)
	for i in range(rollback_frame, FRAMES):
		sim.step(r, inputs[i])
	check_eq(r.checksum(), expected)


func test_snapshot_is_independent_of_live_state() -> void:
	var sim := SimFixture.make_sim()
	var s := sim.new_match(2, 3)
	var snap := s.clone()
	sim.step(s, SimFixture.only(2, 0, SimInput.encode(SimInput.BTN_JUMP, 50, 0)))
	check(snap.checksum() != s.checksum(), "stepping live state must not touch snapshot")
	check_eq(snap.frame, 0)


func test_state_fields_are_all_serialized() -> void:
	# Every script variable on FighterState must be in FIELDS, or rollback
	# silently loses it.
	var listed := {}
	for f in FighterState.FIELDS:
		listed[String(f)] = true
	for prop in FighterState.new().get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			check(listed.has(prop["name"]), "FighterState.%s missing from FIELDS" % prop["name"])
			check_eq(prop["type"], TYPE_INT, "FighterState.%s must be int" % prop["name"])


func test_sim_sources_are_integer_only() -> void:
	var banned := RegEx.create_from_string(
		"\\bfloat\\b|\\b\\d+\\.\\d+|\\bVector2\\b|\\bRect2\\b|randf|randi|\\bTime\\.|\\bOS\\.|\\bInput\\.|\\bEngine\\."
		+ "|(?<![\\w.])(sin|cos|tan|sqrt|pow|atan2?|exp|log|lerp|snapped)\\(")
	var dir := "res://sim/"
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".gd"):
			continue
		var lines := FileAccess.get_file_as_string(dir + file).split("\n")
		for n in lines.size():
			var code := lines[n]
			var hash_pos := code.find("#")
			if hash_pos >= 0:
				code = code.substr(0, hash_pos)
			var m := banned.search(code)
			check(m == null, "%s:%d uses non-deterministic '%s'" % [file, n + 1, m.get_string() if m else ""])
