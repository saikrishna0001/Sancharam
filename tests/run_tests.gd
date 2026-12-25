extends SceneTree
## Minimal headless test runner (no addon needed).
##   godot --headless --path . -s tests/run_tests.gd
## Runs every tests/test_*.gd; each extends tests/test_case.gd and has test_* methods.
## Exit code 0 = all passed, 1 = failures.


func _init() -> void:
	var total: int = 0
	var failed: int = 0
	var files: PackedStringArray = DirAccess.get_files_at("res://tests")
	for file: String in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + file)
		var suite: Object = script.new()
		for method: Dictionary in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			total += 1
			suite.set("_current", file.get_basename() + "." + name)
			var before: int = (suite.get("failures") as PackedStringArray).size()
			suite.call(name)
			if (suite.get("failures") as PackedStringArray).size() > before:
				failed += 1
		for f: String in suite.get("failures") as PackedStringArray:
			print("FAIL ", f)
	print("TESTS %d run, %d failed" % [total, failed])
	quit(1 if failed > 0 else 0)
