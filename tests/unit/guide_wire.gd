extends UnitTest
## A wire-guided missile's control wires (GuideWire): paid out behind it, they
## settle to the ground and lie there a while once the missile has gone.


func _fly(w: GuideWire, from: Vector3, to: Vector3, secs: float) -> void:
	var steps := int(secs * 30.0)
	for i in steps + 1:
		w.pay_out(from.lerp(to, float(i) / float(steps)))
		w._process(1.0 / 30.0)


func test_the_wire_is_laid_along_the_flight_and_runs_to_the_tail() -> void:
	var w := GuideWire.new()
	w.start(null, Vector3(0, 2, 0))
	_fly(w, Vector3(0, 2, 0), Vector3(60, 8, 0), 1.5)
	var n := w._laid.size()
	check(n >= int(60.0 / GuideWire.STEP) - 2 and n <= int(62.0 / GuideWire.STEP) + 2, "a point every %.2f m of 60 m: %d" % [GuideWire.STEP, n])
	check(w._tail.distance_to(Vector3(60, 8, 0)) < 0.01, "the live end is at the tail")
	w.free()


func test_it_falls_from_where_it_was_laid_and_stops_on_the_ground() -> void:
	var w := GuideWire.new()
	w.start(null, Vector3(0, 10, 0))
	_fly(w, Vector3(0, 10, 0), Vector3(40, 10, 0), 1.0)
	# the first of it, laid a second ago, is down by about FALL m; the last is still up
	var first := w._point(0)
	var last := w._point(w._laid.size() - 1)
	check(first.y < 10.0 - GuideWire.FALL * 0.5, "the length by the launcher has started down (%.2f)" % first.y)
	check(last.y > 9.9, "the length just paid out still hangs where it was laid (%.2f)" % last.y)
	for i in 600:
		w._process(0.1)
	check(is_equal_approx(w._point(0).y, w._floor[0]), "it comes to rest on the ground")
	w.free()


func test_cut_it_lies_a_while_then_goes() -> void:
	var w := GuideWire.new()
	w.start(null, Vector3.ZERO)
	_fly(w, Vector3.ZERO, Vector3(20, 0, 0), 0.5)
	w.cut(Vector3(21, 0, 0))
	check(w._tail == Vector3.INF, "once cut there is no live end")
	var n := w._laid.size()
	w.pay_out(Vector3(40, 0, 0))
	check(w._laid.size() == n, "and nothing more is paid out")
	w._process(GuideWire.LIE * 0.5)
	check(not w.is_queued_for_deletion(), "it is still there halfway through")
	w._process(GuideWire.LIE * 0.6)
	check(w.is_queued_for_deletion(), "and gone at the end")
	w.free()


func test_the_glint_lies_on_the_reflection_cone() -> void:
	# (guide_wire's shader: lit where (to the sun + to the eye) is square to the wire)
	check(GuideWire.SHADER.contains("dot(to_sun + v, v_tan)"), "the glint follows the wire's reflection cone")
	check(GuideWire.SHADER.contains("unshaded"), "the wire lights nothing and takes no light but the sun's glint")


func test_past_the_cap_the_oldest_wires_fade_early() -> void:
	var wires: Array[GuideWire] = []
	for i in GuideWire.MAX_LYING + 2:
		var w := GuideWire.new()
		w.start(null, Vector3(i * 5.0, 0, 0))
		_fly(w, Vector3(i * 5.0, 0, 0), Vector3(i * 5.0, 0, 30), 0.3)
		w.cut(Vector3(i * 5.0, 0, 31))
		wires.append(w)
	for w in wires:
		w._process(GuideWire.FADE + 0.1)
	check(wires[0].is_queued_for_deletion() and wires[1].is_queued_for_deletion(), "the two oldest are still lying past the cap")
	check(not wires[2].is_queued_for_deletion(), "a wire inside the cap went early")
	for w in wires:
		w.free()


func test_a_wire_never_cut_goes_in_the_end() -> void:
	var w := GuideWire.new()
	w.start(null, Vector3.ZERO)
	_fly(w, Vector3.ZERO, Vector3(20, 0, 0), 0.5)
	w._process(GuideWire.MAX_AGE)
	check(w._cut_t < INF, "an uncut wire past its age was not cut")
	w._process(GuideWire.LIE + 0.1)
	check(w.is_queued_for_deletion(), "and is still there")
	w.free()
