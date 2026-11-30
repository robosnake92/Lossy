extends RefCounted
## Base for headless test scripts. Subclasses override run() and call the
## check helpers; run_all.gd aggregates checks and failures.

var checks: int = 0
var failures: PackedStringArray = PackedStringArray()


func run() -> void:
	failures.append("test case does not override run()")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func check_eq(got: Variant, want: Variant, message: String) -> void:
	check(got == want, "%s (got: %s, want: %s)" % [message, got, want])


func check_near(got: float, want: float, tolerance: float, message: String) -> void:
	check(absf(got - want) <= tolerance, "%s (got: %s, want: %s ± %s)" % [message, got, want, tolerance])
