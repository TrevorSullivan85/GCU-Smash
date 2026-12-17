class_name TestCase
extends RefCounted
## Minimal base class for headless tests. Any method named test_* is run.

var failures: Array[String] = []
var current_test := ""


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [current_test, message])


func check_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s: expected <%s> got <%s> %s" % [current_test, str(expected), str(actual), message])
