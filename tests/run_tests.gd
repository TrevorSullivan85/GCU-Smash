extends SceneTree
## Headless test runner.
##   godot --headless --path . -s res://tests/run_tests.gd
## Runs every test_* method in res://tests/test_*.gd. Exits 1 on failure.
## Note: a GDScript runtime error aborts a test without failing it here, so
## tools/run_tests.* also fail the run if "SCRIPT ERROR" appears in the log.

const TEST_DIR := "res://tests/"


func _initialize() -> void:
	# Defer until the tree is active and autoloads (Lobby) are in it.
	_run.call_deferred()


func _run() -> void:
	var files := Array(DirAccess.get_files_at(TEST_DIR))
	files.sort()
	var passed := 0
	var failed := 0
	for file: String in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load(TEST_DIR + file)
		if script == null or not script.can_instantiate():
			printerr("FAIL %s: could not load script" % file)
			failed += 1
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var test: TestCase = script.new()
			test.current_test = name
			test.call(name)
			if test.failures.is_empty():
				passed += 1
				print("  ok   %s::%s" % [file.get_basename(), name])
			else:
				failed += 1
				print("  FAIL %s::%s" % [file.get_basename(), name])
				for f in test.failures:
					printerr("       " + f)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
