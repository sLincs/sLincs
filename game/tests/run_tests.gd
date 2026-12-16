extends SceneTree
## Headless test runner: godot --headless --path game -s res://tests/run_tests.gd
## Runs every test_* method in res://tests/test_*.gd. Exit code 1 on any failure
## or engine/script error during a test.

class ErrorCounter:
	extends Logger
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


var _started := false


# Run on the first frame, once the root window is in the tree (so UI _ready() fires).
func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run_all()
	return false


func _run_all() -> void:
	var counter := ErrorCounter.new()
	OS.add_logger(counter)
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	var files := Array(DirAccess.get_files_at("res://tests")).filter(
		func(f: String) -> bool: return f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd")
	files.sort()
	var passed := 0
	var failed := PackedStringArray()
	for f in files:
		var load_errors := counter.count
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate() or counter.count > load_errors:
			failed.append("%s: failed to load (see log above)" % f)
			continue
		for m in script.get_script_method_list():
			var test_name: String = m.name
			if not test_name.begins_with("test_") or (only != "" and not only in f + ":" + test_name):
				continue
			var suite: TestCase = script.new()
			var errors_before := counter.count
			suite.call(test_name)
			if counter.count > errors_before:
				suite.failures.append("engine/script error (see log above)")
			if suite.failures.is_empty():
				passed += 1
			else:
				failed.append("%s:%s\n    %s" % [f, test_name, "\n    ".join(suite.failures)])
	for line in failed:
		print("FAIL ", line)
	print("%d passed, %d failed" % [passed, failed.size()])
	OS.remove_logger(counter)
	quit(1 if failed.size() > 0 or passed == 0 else 0)
