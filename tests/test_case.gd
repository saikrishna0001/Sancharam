extends RefCounted
## Base class for tests run by tests/run_tests.gd. Test methods start with `test_`.

var failures: PackedStringArray = PackedStringArray()
var _current: String = ""


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [_current, message])


func check_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	check(actual == expected, "%s expected %s, got %s" % [message, str(expected), str(actual)])


func check_near(actual: float, expected: float, epsilon: float = 0.0001, message: String = "") -> void:
	check(absf(actual - expected) <= epsilon, "%s expected %f, got %f" % [message, expected, actual])


func check_vec_near(actual: Variant, expected: Variant, epsilon: float = 0.0001, message: String = "") -> void:
	check((actual - expected).length() <= epsilon, "%s expected %s, got %s" % [message, str(expected), str(actual)])
