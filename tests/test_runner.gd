extends Node
## Discovers tests/test_*.gd, runs every test_* method, prints PASSED n / FAILED n: names, exits 0/1.

const TEST_TIMEOUT := 120.0  # real seconds per test, ignores time scale

var _logger := preload("res://tests/error_logger.gd").new()

func _ready() -> void:
	OS.add_logger(_logger)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var files: Array[String] = []
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_runner.gd":
			if only == "" or f.get_basename() == only:
				files.append(f)
	files.sort()
	var passed := 0
	var failed: Array[String] = []
	for f in files:
		_logger.take()
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate() or not _logger.take().is_empty():
			failed.append(f.get_basename() + " (load error)")
			continue
		var t: TestCase = script.new()
		add_child(t)
		for m in t.get_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			t.failures.clear()
			_logger.take()
			var full := "%s.%s" % [f.get_basename(), name]
			var guard := get_tree().create_timer(TEST_TIMEOUT, true, false, true)
			guard.timeout.connect(_on_timeout.bind(full))
			if t.has_method("before_each"):
				await t.before_each()
			await Callable(t, name).call()
			if t.has_method("after_each"):
				await t.after_each()
			guard.timeout.disconnect(_on_timeout)
			for e in _logger.take():
				t.failures.append("error: " + e)
			if t.failures.is_empty():
				passed += 1
			else:
				failed.append(full)
				for msg in t.failures:
					print("  FAIL %s: %s" % [full, msg])
		t.queue_free()
		await get_tree().process_frame
		Engine.time_scale = 1.0
		get_tree().paused = false
		if has_node("/root/Game"):
			get_node("/root/Game").reset()
	if failed.is_empty():
		print("PASSED %d" % passed)
		get_tree().quit(0)
	else:
		print("FAILED %d: %s" % [failed.size(), ", ".join(failed)])
		get_tree().quit(1)

func _on_timeout(full: String) -> void:
	print("FAILED 1: %s (timeout after %d s)" % [full, TEST_TIMEOUT])
	get_tree().quit(1)
