extends UnitTest
## A vehicle with a player at its controls sees as far as it was built to: the
## commander's view all round from the hatch, and the gunner's down the gun's
## line as far as its sights lay a round. Left to its crew it watches only the
## ground round it.

func _tank(piloted: bool) -> Vehicle:
	var v := Vehicle.new()
	v.vkind = "tank"
	v.vdef = Defs.VEHICLES["tank"]
	v.position = Vector3(10.0, 0.0, 20.0)
	v.piloted = piloted
	return v


func test_a_crew_watches_the_ground_round_it_and_a_player_sees_down_the_gun() -> void:
	var v := _tank(true)
	v.rotation.y = 0.0  # facing up the map (-z), the gun with the hull
	var eyes := Vision.piloted_eyes(v)
	var crew := float(v.vdef.get("sight", Vision.VEHICLE))
	assert(is_equal_approx(eyes[0].w, crew * Vision.PILOT_ROUND), "the commander's view from the hatch, all round")
	assert(eyes.size() > 1, "and the gunner's, down the gun")
	var far := 0.0
	var edge := eyes[0].w  # how far out the watched ground is unbroken
	for i in range(1, eyes.size()):
		var e := eyes[i]
		assert(absf(e.x - v.position.x) < 0.01, "along the gun's line")
		var out := v.position.z - e.z
		assert(out - e.w <= edge + 0.01, "each round of ground reaches back to the last (%.0f m out, %.0f m wide, after %.0f m)" % [out, e.w, edge])
		edge = maxf(edge, out + e.w)
		far = maxf(far, out + e.w)
		assert(e.w < out, "a narrow field, not another all-round view")
	assert(far > Vision.piloted_reach(v) - 2.0 and far < Vision.piloted_reach(v) + 2.0, "as far as her sights reach (%.0f m)" % far)
	v.free()


func test_an_unarmed_vehicle_has_only_the_view_from_her_cab() -> void:
	var v := Vehicle.new()
	v.vkind = "truck"
	v.vdef = Defs.VEHICLES["truck"]
	v.piloted = true
	assert(Vision.piloted_reach(v) == 0.0)
	assert(Vision.piloted_eyes(v).size() == 1)
	v.free()
