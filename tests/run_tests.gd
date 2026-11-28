extends SceneTree
## tests/unit/test_*.gd を自動検出して実行する軽量テストランナー
## 実行: godot --headless --audio-driver Dummy --path . -s tests/run_tests.gd

const UNIT_DIR := "res://tests/unit"


func _init() -> void:
	var test_files: Array[String] = _collect_test_files()
	if test_files.is_empty():
		push_error("[run_tests] FAIL: No test files found in %s" % UNIT_DIR)
		quit(1)
		return

	var total_failures: int = 0
	for file_name: String in test_files:
		var script_path: String = "%s/%s" % [UNIT_DIR, file_name]
		var script_res: Resource = ResourceLoader.load(script_path)
		var script := script_res as GDScript
		if script == null:
			push_error("[run_tests] FAIL: Could not load script %s" % script_path)
			total_failures += 1
			continue

		var instance: Variant = script.new()
		if not instance.has_method("run"):
			push_error("[run_tests] FAIL: %s does not define run()" % script_path)
			total_failures += 1
			continue

		var failures: Array[String] = instance.call("run")
		if failures.is_empty():
			print("[run_tests] PASS: %s" % file_name)
		else:
			total_failures += failures.size()
			for msg: String in failures:
				push_error("[run_tests] FAIL (%s): %s" % [file_name, msg])

	if total_failures == 0:
		print("[run_tests] All %d test file(s) passed." % test_files.size())
		quit(0)
	else:
		push_error("[run_tests] %d failure(s) detected." % total_failures)
		quit(1)


func _collect_test_files() -> Array[String]:
	var files: Array[String] = []
	var dir: DirAccess = DirAccess.open(UNIT_DIR)
	if dir == null:
		return files

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.begins_with("test_") and entry.ends_with(".gd") and entry != "test_case.gd":
			files.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	files.sort()
	return files
