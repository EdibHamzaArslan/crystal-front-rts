extends Logger
## Collects engine/script errors so the runner can fail a test that hit one.

var _mutex := Mutex.new()
var _errors: Array[String] = []

func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var text := rationale if rationale != "" else code
	_mutex.lock()
	_errors.append("%s (%s:%d %s)" % [text, file, line, function])
	_mutex.unlock()

func take() -> Array[String]:
	_mutex.lock()
	var out := _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return out
