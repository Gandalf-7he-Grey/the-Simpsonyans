extends SceneTree
## Runs every test_* method of every suite. Exit code 0 = all passed.
##   godot4 --headless --path godot_game -s res://tests/run_tests.gd

const SUITES := [
	"res://tests/test_health.gd",
	"res://tests/test_flagbox.gd",
	"res://tests/test_levels.gd",
	"res://tests/test_score_board.gd",
	"res://tests/test_dev_mode.gd",
]


func _initialize() -> void:
	var passed := 0
	var failed: Array[String] = []
	for path in SUITES:
		var script: GDScript = load(path)
		if script == null:
			failed.append("%s: could not load" % path)
			continue
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var suite = script.new()
			suite.current = "%s::%s" % [path.get_file(), name]
			suite.call(name)
			if suite.failures.is_empty():
				passed += 1
			else:
				failed.append_array(suite.failures)
	for line in failed:
		printerr("FAIL ", line)
	print("%d passed, %d failed" % [passed, failed.size()])
	quit(0 if failed.is_empty() else 1)
