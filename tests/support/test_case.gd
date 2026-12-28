class_name TestCase
extends RefCounted
## Base for tests. Every method whose name starts with "test_" is run, on a fresh
## instance. Tests may use await.

var failures: PackedStringArray = []
var checks: int = 0
## Lets integration tests add nodes and wait for frames.
var tree: SceneTree


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func equal(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s: expected %s, got %s" % [message, expected, actual])


func near(actual: float, expected: float, message: String, tolerance: float = 0.001) -> void:
	check(absf(actual - expected) <= tolerance, "%s: expected about %s, got %s" % [message, expected, actual])
