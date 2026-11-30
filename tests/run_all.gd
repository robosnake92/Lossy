extends SceneTree
## Headless test runner: godot --headless --audio-driver Dummy --fixed-fps 240 -s tests/run_all.gd
## Discovers tests/test_*.gd, runs each, exits nonzero on any failure.
## Add `-- --only <substring>` to run just the matching test files, and
## `-- --slow` to include test_slow_*.gd (long acceptance runs).

const TestCase := preload("res://tests/test_case.gd")
const TESTS_DIR := "res://tests"


## Collects engine and script errors so a test file that logs one fails.
class ErrorCollector extends Logger:
	var errors: PackedStringArray = PackedStringArray()
	var _mutex := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		errors.append("%s (%s:%d)" % [rationale if rationale != "" else code, file, line])
		_mutex.unlock()

	func take() -> PackedStringArray:
		_mutex.lock()
		var out := errors
		errors = PackedStringArray()
		_mutex.unlock()
		return out


func _initialize() -> void:
	# _initialize() runs before autoloads join the tree; tests depend on them.
	await process_frame
	var files := _test_files()
	if files.is_empty():
		push_error("no test files found in " + TESTS_DIR)
		quit(1)
		return
	var total_checks := 0
	var failed := false
	var collector := ErrorCollector.new()
	OS.add_logger(collector)
	for path in files:
		collector.take()
		var script: GDScript = load(path)
		var test: TestCase = script.new() as TestCase if script != null and script.can_instantiate() else null
		if test == null:
			failed = true
			print("FAIL %s (script failed to load)" % path.get_file())
			continue
		await test.run()
		for error in collector.take():
			test.failures.append("logged error: " + error)
		total_checks += test.checks
		if test.failures.is_empty():
			print("PASS %s (%d checks)" % [path.get_file(), test.checks])
		else:
			failed = true
			print("FAIL %s" % path.get_file())
			for failure in test.failures:
				print("  - " + failure)
	print("----")
	print("%d test files, %d checks: %s" % [
			files.size(), total_checks, "FAILED" if failed else "all passed"])
	quit(1 if failed else 0)


func _test_files() -> PackedStringArray:
	var filter := ""
	var include_slow := false
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--only" and i + 1 < args.size():
			filter = args[i + 1]
		elif args[i] == "--slow":
			include_slow = true
	var found := PackedStringArray()
	var dir := DirAccess.open(TESTS_DIR)
	if dir == null:
		return found
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd") and file != "test_case.gd":
			if file.begins_with("test_slow_") and not include_slow:
				continue
			if filter == "" or file.contains(filter):
				found.append(TESTS_DIR.path_join(file))
	found.sort()
	return found
