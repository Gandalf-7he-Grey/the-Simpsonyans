extends RefCounted
## Tiny assertion helper shared by every test suite (no third-party test framework needed).

var failures: Array[String] = []
var current := ""


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append("%s: %s" % [current, message])


func check_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		failures.append("%s: expected %s, got %s %s" % [current, str(expected), str(actual), message])
