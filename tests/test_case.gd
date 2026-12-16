class_name TestCase
extends Node
## Minimal test base. Methods named test_* are run by tests/test_runner.gd;
## they may be coroutines (use await). Assertions record failures and continue.

var failures: Array[String] = []
var current_test := ""
var assertions := 0


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func fail(msg: String) -> void:
	failures.append("%s: %s" % [current_test, msg])


func assert_true(cond: bool, msg := "expected true") -> bool:
	assertions += 1
	if not cond:
		fail(msg)
	return cond


func assert_false(cond: bool, msg := "expected false") -> bool:
	return assert_true(not cond, msg)


func assert_eq(a: Variant, b: Variant, msg := "") -> bool:
	assertions += 1
	if typeof(a) != typeof(b) and not (typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]):
		fail("%s expected %s (%s) == %s (%s)" % [msg, a, type_string(typeof(a)), b, type_string(typeof(b))])
		return false
	if a != b:
		fail("%s expected %s == %s" % [msg, a, b])
		return false
	return true


func assert_almost(a: float, b: float, eps := 0.01, msg := "") -> bool:
	assertions += 1
	if absf(a - b) > eps:
		fail("%s expected %.4f ≈ %.4f (±%s)" % [msg, a, b, eps])
		return false
	return true


func assert_gt(a: float, b: float, msg := "") -> bool:
	assertions += 1
	if not (a > b):
		fail("%s expected %.4f > %.4f" % [msg, a, b])
		return false
	return true


func assert_lt(a: float, b: float, msg := "") -> bool:
	assertions += 1
	if not (a < b):
		fail("%s expected %.4f < %.4f" % [msg, a, b])
		return false
	return true


func physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func seconds(s: float) -> void:
	await physics_frames(int(ceil(s * Engine.physics_ticks_per_second)))
