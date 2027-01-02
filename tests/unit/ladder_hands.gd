extends UnitTest
## His hands on a ladder's rungs in first person (LadderHands), and the rungs
## they're on (Vantage.rungs).


func _tower(kind: StringName, size: Vector3) -> Structure:
	var st := Structure.new()
	st.skind = kind
	st.size = size
	st.yaw = 0.7
	st.position = Vector3(10, 0, -4)
	return st


func test_rungs_are_before_his_eyes_all_the_way_up() -> void:
	var sizes := {StructureKind.WATER_TOWER: Vector3(5.6, 13.7, 5.6), StructureKind.RADAR: Vector3(5.6, 17.0, 5.6), StructureKind.ROOF_LADDER: Vector3(8, 6, 7)}
	for kind: StringName in sizes:
		var st := _tower(kind, sizes[kind])
		var rungs := Vantage.rungs(st)
		var first: Transform3D = rungs[0]
		near(first.basis.determinant(), 1.0, 0.001, "%s: a proper frame" % kind)
		for i in 9:
			var feet := Vantage.climb_point(st, 0.05 + 0.08 * i, 0)
			var off := first.affine_inverse() * feet
			var step := first.basis.inverse() * (rungs[1] as Vector3)
			off -= step * (off.y / step.y)
			check(absf(off.x) < 0.03, "%s: in front of the middle of it (%.2f)" % [kind, off.x])
			check(off.z > 0.25 and off.z < 0.6, "%s: at arm's length, outside it (%.2f)" % [kind, off.z])
		st.free()
	var clock := _tower(StructureKind.CLOCKTOWER, Vector3(3.6, 22, 3.6))
	check(Vantage.rungs(clock).is_empty(), "stairs have none")
	clock.free()


func test_hand_over_hand() -> void:
	for apart: float in [0.24, 0.3, 0.32]:
		var was := [LadderHands.rung_of(4.0, apart, 0, 60), LadderHands.rung_of(4.0, apart, 1, 60)]
		for i in range(1, 400):
			var eye := 4.0 + i * 0.025
			var held := 0
			for hand in 2:
				var now := LadderHands.rung_of(eye, apart, hand, 60)
				var at := lerpf(now[0], now[1], now[2])
				var before := lerpf(was[hand][0], was[hand][1], was[hand][2])
				check(at >= before - 0.001 and at - before < 0.5, "he goes up, and no hand jumps (%.2f to %.2f)" % [before, at])
				check(absf(at - eye) * apart < 0.75, "within his reach")
				held += 1 if now[2] < 0.02 else 0
				was[hand] = now
			check(held >= 1, "one hand always has hold of it (at %.2f)" % eye)
	eq(LadderHands.rung_of(30.0, 0.3, 0, 20)[1], 19, "and there's nothing to hold over the top of it")


## Walking up to it, his hands come up from his sides once he's near enough, not
## all at once out where no arm of his could be.
func test_he_reaches_for_it_from_where_he_is() -> void:
	if not FirstPersonArms.has():
		return  # (not in this build)
	var h := LadderHands.make(0)
	add_child(h)
	h.pose(0.016, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 1.3)), Transform3D.IDENTITY, Vector3.UP * 0.3, 30)
	check(not h.visible, "not from a stride off")
	h.pose(0.5, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 1.15)), Transform3D.IDENTITY, Vector3.UP * 0.3, 30)
	for arm in h._arms:
		check((arm.transform * FirstPersonArms.PALM).y < -0.5, "a step off they're hardly up from his sides")
	h.pose(0.016, Transform3D.IDENTITY)
	var eye := Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.45))
	h.pose(0.016, eye, Transform3D.IDENTITY, Vector3.UP * 0.3, 30)
	check(h.visible, "within reach of it")
	for arm in h._arms:
		check((arm.transform * FirstPersonArms.PALM).y < -0.5, "his hands start from his sides")
	var was := [h._arms[0].transform.origin, h._arms[1].transform.origin]
	for i in 30:
		h.pose(0.016, eye, Transform3D.IDENTITY, Vector3.UP * 0.3, 30)
		for k in 2:
			var at: Vector3 = h._arms[k].transform.origin
			check(at.distance_to(was[k]) < 0.1, "and never jump (%.2f m)" % at.distance_to(was[k]))
			was[k] = at
	for arm in h._arms:
		var palm := eye * (arm.transform * FirstPersonArms.PALM)
		check(absf(palm.z) < 0.1, "up onto the rungs (%s)" % palm)
	h.queue_free()
