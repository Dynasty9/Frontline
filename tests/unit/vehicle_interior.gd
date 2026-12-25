extends UnitTest
## The inside of a vehicle seen from its seat (VehicleInterior): which cab each
## vehicle has, that every cab builds with its dials and hands, that the wheel
## turns with the steering, and that the view leans with the hull and is
## knocked by the gun.

class Field extends World:
	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0


var field: Field
var rig: RtsCamera
var pilot: Pilot
var view: PilotView
var v: Vehicle


func _seat(kind: String) -> void:
	field = Field.new()
	add_child(field)
	field.terrain = TerrainMap.new(field)
	rig = RtsCamera.new()
	rig.cam = Camera3D.new()
	add_child(rig.cam)
	field.cam = rig
	v = Vehicle.new()
	v.world = field
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	field.add_child(v)
	pilot = Pilot.new()
	pilot.world = field
	view = PilotView.new()
	view.pilot = pilot
	view.world = field
	view.v = v
	view.views = [PilotView.OUTSIDE, PilotView.SEAT]
	view.hud = PilotHud.make(view)
	view.add_child(view.hud)
	add_child(view)
	view.set_process(false)


func _done() -> void:
	view.free()
	pilot.free()
	rig.cam.queue_free()
	rig.free()
	field.queue_free()


func test_each_vehicle_has_the_cab_it_should() -> void:
	var cabs := {"tank": "tank", "ifv": "tank", "btr": "tank", "humvee": "truck", "hemtt": "truck", "truck": "truck",
		"technical": "car", "aa_tech": "car", "gunship": "attack", "heli": "lift", "mohawk": "lift", "rhib": "boat",
		"quadbike": "", "prowler_at": "", "stomper": "", "battleship": ""}
	for kind: String in cabs:
		check(Defs.VEHICLES.has(kind), "there is a %s" % kind)
		_seat(kind)
		eq(VehicleInterior.cab_of(v), String(cabs[kind]), "%s's cab" % kind)
		_done()


func test_every_cab_builds_and_draws_its_dials() -> void:
	for kind: String in ["tank", "humvee", "technical", "gunship", "heli", "rhib"]:
		_seat(kind)
		view.next_view(PilotView.SEAT)
		var cab := view.interior
		check(cab != null, "%s: he sits in a cab" % kind)
		if cab == null:
			_done()
			continue
		eq(cab.screens.size(), (VehicleInterior.CABS[cab.cab]["panels"] as Array).size(), "%s: a picture for each panel" % kind)
		var drawn := [0]
		cab._faces[0].draw.connect(func() -> void: drawn[0] += 1)
		cab._faces[0].queue_redraw()
		for i in 2:
			await get_tree().process_frame
		check(int(drawn[0]) > 0, "%s: the dials draw" % kind)
		check(cab.global_position.distance_to(rig.cam.global_position) < 0.01, "%s: the cab is round his eye" % kind)
		view.next_view(PilotView.OUTSIDE)
		check(not cab.visible, "%s: no cab from outside" % kind)
		_done()


func test_the_open_seat_has_no_cab() -> void:
	_seat("quadbike")
	view.next_view(PilotView.SEAT)
	check(view.interior == null, "nothing round him on a quad bike")
	check(not view.hud.in_cab(), "and his dials stay on the glass")
	_done()


func test_the_wheel_turns_with_the_steering() -> void:
	_seat("humvee")
	view.next_view(PilotView.SEAT)
	var cab := view.interior
	var straight := cab.hold.basis
	pilot.controls.steer = 1.0
	for i in 60:
		cab.tick(0.05, pilot.controls)
	var top := cab.hold.basis * Vector3.UP
	check(top.x > 0.7, "steering right, the top of the wheel goes right (%.2f)" % top.x)
	pilot.controls.steer = 0.0
	for i in 60:
		cab.tick(0.05, pilot.controls)
	check(cab.hold.basis.is_equal_approx(straight), "and comes back")
	_done()


func test_his_hands_reach_the_controls() -> void:
	for kind: String in ["tank", "humvee", "gunship"]:
		_seat(kind)
		view.next_view(PilotView.SEAT)
		var cab := view.interior
		if cab.hands.is_empty():
			_done()
			continue  # (no character to take them from on this machine)
		var fist := cab.hands[0].transform * VehicleInterior.FIST
		var control := cab.hold.position + Vector3(0.0, float(VehicleInterior.CABS[cab.cab]["lift"]), 0.0)
		check(fist.distance_to(control) < 0.26, "%s: the right hand is on it (%.2f m off)" % [kind, fist.distance_to(control)])
		_done()


func test_the_view_leans_with_the_hull() -> void:
	_seat("humvee")
	view.next_view(PilotView.SEAT)
	view._place(0.016)
	var level := rig.cam.global_basis.y
	v.model = Node3D.new()
	v.add_child(v.model)
	v.model.rotation.z = 0.3
	view._place(0.0)
	var lean := level.angle_to(rig.cam.global_basis.y)
	check(lean > 0.1 and lean < 0.3, "his head goes part of the way over with her (%.2f)" % lean)
	near(view.interior.global_basis.y.angle_to(Vector3.UP), 0.3, 0.02, "and the cab all the way")
	_done()


func test_the_gun_kicks_the_view_and_it_settles() -> void:
	_seat("tank")
	view.next_view(PilotView.SEAT)
	view.gun_fired(Vector3.FORWARD)
	var most := 0.0
	for i in 20:
		most = maxf(most, view._shaken(0.01).length())
	check(most > 0.015, "the shot is felt (%.3f)" % most)
	for i in 200:
		view._shaken(0.01)
	check(view._jolt.length() < 0.001, "and gone in a couple of seconds")
	view.blast_near(v.position + Vector3(4.0, 0.0, 0.0), 1.0)
	check(view._jolt_v.length() > 0.05, "a shell close by is felt")
	view._jolt_v = Vector3.ZERO
	view.blast_near(v.position + Vector3(80.0, 0.0, 0.0), 1.0)
	eq(view._jolt_v, Vector3.ZERO, "one far off isn't")
	_done()


## The magazine leaves the rifle in his hand and is back in it at the end.
func test_he_changes_the_magazine_by_hand() -> void:
	var hands := CommanderHands.make(0, "ak", null, self)
	add_child(hands)
	if hands.support != null:
		hands.pose(0.016, 0.0, 0.0, 0.45, 0.0, 0.0, Vector2.ZERO)
		check(hands.magazine.position.length() > 0.15, "out of the rifle halfway through")
		hands.pose(0.016, 0.0, 0.0, 0.9, 0.0, 0.0, Vector2.ZERO)
		eq(hands.magazine.transform, Transform3D.IDENTITY, "home before the end")
		hands.pose(0.016, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		eq(hands.support.transform, Transform3D.IDENTITY, "and his hand back on the rifle")
	hands.free()
