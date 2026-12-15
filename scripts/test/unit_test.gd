class_name UnitTest
extends Node
## A file of unit tests: logic checked straight on the classes that hold it (a
## World with no map, an HNav on a small grid, a FlightModel on its own), with
## no battle loaded and no game started for it. Every method named test_* is a
## test. The runner (scripts/test/unit_runner.gd) runs all of them in one Godot,
## each on a fresh instance of its file added to the tree, so a test may add
## children, await frames, and leave nothing behind: what it built goes with it.
##
##   extends UnitTest
##
##   func test_despawn_leaves_the_index() -> void:
##       var w := World.new()
##       var floor := ...
##       w.despawn(floor)
##       check(not floor in w.structures_near(Vector3.ZERO, 20.0), "despawn removes it")
##
## A test fails on any error while it runs: a failed check (or eq / near), a
## failed assert(), a push_error, or a script error. A failed check carries on,
## so one run reports every check that failed, not only the first. Static
## settings a test changes (MapDims, HNav's grid, Settings...) are put back
## after it.


## Runs before and after each test, on its fresh instance.
func before_each() -> void:
	pass


func after_each() -> void:
	pass


## A check that must hold. It reports `message` and carries on if not.
func check(ok: bool, message: String) -> void:
	if not ok:
		_fail(message)


## `actual` must equal `expected`.
func eq(actual: Variant, expected: Variant, what := "") -> void:
	if actual != expected:
		_fail("%s: expected %s, got %s" % [what if what != "" else "value", var_to_str(expected), var_to_str(actual)])


## `actual` must be within `tolerance` of `expected` (floats or vectors).
func near(actual: Variant, expected: Variant, tolerance: float, what := "") -> void:
	var off: float = absf(float(actual) - float(expected)) if actual is float or actual is int else (actual - expected).length()
	if not off <= tolerance:
		_fail("%s: expected %s within %s, got %s (off by %s)" % [what if what != "" else "value", expected, tolerance, actual, off])



## Reports a failed check at the line of the test that made it (the error
## itself is raised here, so the logger would name this file).
func _fail(message: String) -> void:
	for frame: Variant in get_stack():
		if not String(frame.source).ends_with("unit_test.gd"):
			push_error("%s (%s:%d)" % [message, String(frame.source).get_file(), int(frame.line)])
			return
	push_error(message)
