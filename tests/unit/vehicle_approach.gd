extends UnitTest
## Told to face a given way at the end of a move, a crew gets there nose first
## or backs in, whichever keeps its front plate that way (VehicleApproach).
## The hull starts at the origin heading north (yaw 0, towards -Z).

const NORTH := 0.0
const SOUTH := PI
# a battle tank: hull turn 30°/s at three quarters, 6.5 m/s, reverse 0.32
var TURN := deg_to_rad(30.0) * 0.75


func _tank(dest: Vector3, face: float) -> String:
	return VehicleApproach.choose(Vector3.ZERO, NORTH, PackedVector3Array([dest]), face, true, TURN, 6.5, 0.32, 0.67)


func test_backs_away_from_the_way_it_faces() -> void:
	# pulling back from a fight: it keeps its front to the enemy
	eq(_tank(Vector3(0, 0, 20), NORTH), VehicleApproach.REV, "20 m back, still facing north")
	eq(_tank(Vector3(0, 0, 45), NORTH), VehicleApproach.REV, "45 m back, still facing north")


func test_turns_round_when_it_is_to_face_where_it_goes() -> void:
	eq(_tank(Vector3(0, 0, 20), SOUTH), VehicleApproach.FWD, "20 m back, to face south")


func test_turns_and_backs_when_told_to_face_back_the_way_it_came() -> void:
	# moving up with the threat behind it: it turns to the threat and backs up
	eq(_tank(Vector3(0, 0, -30), SOUTH), VehicleApproach.REV, "30 m ahead, to face south")


func test_too_far_to_back_all_the_way() -> void:
	eq(_tank(Vector3(0, 0, 200), NORTH), VehicleApproach.FWD, "200 m back is driven, not backed")


func test_a_sideways_move_is_driven() -> void:
	eq(_tank(Vector3(50, 0, 0), NORTH), VehicleApproach.FWD, "50 m to the side")


func test_near_enough_only_turns() -> void:
	eq(_tank(Vector3(1, 0, 1), SOUTH), VehicleApproach.PIVOT, "a metre off: turns on the spot")


func test_soft_skin_cares_less_about_its_rear() -> void:
	# a truck with no armour is charged far less for showing its back, so a
	# short move ahead with the facing behind is simply driven
	var mode := VehicleApproach.choose(Vector3.ZERO, NORTH, PackedVector3Array([Vector3(0, 0, -30)]), SOUTH, false, 0.0, 11.0, 0.4, 0.0)
	eq(mode, VehicleApproach.FWD, "unarmoured, 30 m ahead, to face south")


func test_lead_in_lines_up_the_last_stretch() -> void:
	var route := PackedVector3Array([Vector3(30, 0, -30), Vector3(60, 0, -60)])
	var open := func(_a: Vector3, _b: Vector3) -> bool: return true
	# to face north, nose first: the last 12 m run north into the spot
	var fwd := VehicleApproach.lead_in(Vector3.ZERO, route, NORTH, false, open)
	eq(fwd[fwd.size() - 1], Vector3(60, 0, -60), "still ends on the spot")
	near(fwd[fwd.size() - 2], Vector3(60, 0, -48), 0.01, "lead-in south of the spot")
	# backing in to face north: it comes from the north, backing south
	var rev := VehicleApproach.lead_in(Vector3.ZERO, route, NORTH, true, open)
	near(rev[rev.size() - 2], Vector3(60, 0, -72), 0.01, "lead-in north of the spot")
	# blocked: the route as it was
	var shut := func(_a: Vector3, _b: Vector3) -> bool: return false
	eq(VehicleApproach.lead_in(Vector3.ZERO, route, NORTH, false, shut), route, "no lead-in through a wall")
