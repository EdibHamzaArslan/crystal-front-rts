class_name TestCase
extends Node
## Base class for headless tests. Methods named test_* are run by tests/test_runner.gd.

var failures: Array[String] = []

func _fail(msg: String) -> void:
	failures.append(msg)
	push_error("ASSERT: " + msg)

func assert_true(cond: bool, msg := "") -> void:
	if not cond:
		_fail("expected true. " + msg)

func assert_eq(a, b, msg := "") -> void:
	if typeof(a) != typeof(b) and not (a is float or a is int) and not (b is float or b is int):
		_fail("type mismatch: %s vs %s. %s" % [a, b, msg])
	elif a != b:
		_fail("expected %s == %s. %s" % [a, b, msg])

func assert_almost(a: float, b: float, eps := 0.01, msg := "") -> void:
	if absf(a - b) > eps:
		_fail("expected %s ≈ %s (eps %s). %s" % [a, b, eps, msg])

## Awaits physics frames until `s` seconds of game time have passed (respects Engine.time_scale).
func wait_seconds(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().physics_frame
		t += get_physics_process_delta_time() * Engine.time_scale
