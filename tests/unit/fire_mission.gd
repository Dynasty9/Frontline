extends UnitTest
## The firing tables (FireMission) and the fire-mission controls that lay them.


func test_a_mortar_fires_high_angle_and_takes_longer_the_farther_it_fires() -> void:
	for id: String in ["mortar", "pit", "howitzer"]:
		var g := FireMission.gun(id)
		var last := 0.0
		var r := float(g.min)
		while r <= float(g.max):
			var el := FireMission.elevation(id, r)
			check(el >= deg_to_rad(45.0) and el < deg_to_rad(89.0), "%s fires the upper register at %d m (%.1f deg)" % [id, int(r), rad_to_deg(el)])
			var v := float((g.charges as Array)[FireMission.charge_for(id, r)])
			check(v * v / FireMission.G >= r, "%s's charge at %d m reaches it" % [id, int(r)])
			var t := FireMission.time_of_flight(id, r)
			check(t > 3.0 and t < 12.0, "%s flies a believable %.1f s to %d m" % [id, t, int(r)])
			if r > float(g.min) and FireMission.charge_for(id, r) == FireMission.charge_for(id, r - 5.0):
				check(t <= last + 0.001, "on one charge, a nearer target is the steeper, longer flight (%s at %d m)" % [id, int(r)])
			last = t
			r += 5.0
	check(FireMission.time_of_flight("rockets", 200.0) > FireMission.time_of_flight("rockets", 80.0), "rockets take longer to go farther")
	check(is_equal_approx(FireMission.apex_of(8.0), FireMission.G * 8.0), "a shell up 8 s climbs g*T^2/8")


func test_rounds_fall_in_an_ellipse_longer_in_range_than_across() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var along := Vector3(1, 0, 0)  # fired eastwards
	var pe := Vector2(4.0, 1.5)
	var n := 4000
	var in_r := 0
	var in_d := 0
	var sx := 0.0
	var sz := 0.0
	for i in n:
		var p := FireMission.fall(rng, Vector3(50, 0, 20), along, pe, Vector3.ZERO)
		if absf(p.x - 50.0) <= pe.x:
			in_r += 1
		if absf(p.z - 20.0) <= pe.y:
			in_d += 1
		sx += p.x - 50.0
		sz += p.z - 20.0
	# half the rounds fall within one probable error, along each axis
	check(absf(float(in_r) / n - 0.5) < 0.04, "half inside the range PE (%.2f)" % (float(in_r) / n))
	check(absf(float(in_d) / n - 0.5) < 0.04, "half inside the deflection PE (%.2f)" % (float(in_d) / n))
	check(absf(sx / n) < 0.3 and absf(sz / n) < 0.15, "centred on the aim point")
	# and the same seed falls the same way (the server replays it)
	var a := RandomNumberGenerator.new()
	a.seed = 3
	var b := RandomNumberGenerator.new()
	b.seed = 3
	check(FireMission.fall(a, Vector3.ZERO, along, pe, Vector3.ZERO) == FireMission.fall(b, Vector3.ZERO, along, pe, Vector3.ZERO), "deterministic by seed")


func test_a_second_mission_on_the_same_ground_is_registered() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var fresh := 0.0
	var again := 0.0
	for i in 400:
		var b1 := FireMission.mission_bias(rng, [], Vector3(0, 0, 0), 10.0, 4.0, Vector3(0, 0, -1))
		var b2 := FireMission.mission_bias(rng, [Vector3(0, 0, 0), 10.0, b1], Vector3(10, 0, 5), 40.0, 4.0, Vector3(0, 0, -1))
		var b3 := FireMission.mission_bias(rng, [Vector3(0, 0, 0), 10.0, b1], Vector3(200, 0, 0), 40.0, 4.0, Vector3(0, 0, -1))
		fresh += b1.length()
		again += b2.length()
		check(b2.is_equal_approx(b1 * FireMission.REGISTER_KEEP), "near the last mission, the adjusted lay")
		check(b3 != b1 * FireMission.REGISTER_KEEP, "far away, a fresh lay")
	check(again < fresh * 0.5, "registered fire lands much closer")


func test_sheaves_lay_the_rounds_where_asked() -> void:
	var at := Vector3(10, 0, 10)
	var pts := FireMission.sheaf_points(FireMission.POINT, at, at, 4, 12.0, 50.0)
	check(pts.size() == 4 and pts.all(func(p: Vector3) -> bool: return p == at), "converged: every round on the spot")
	pts = FireMission.sheaf_points(FireMission.LINE, Vector3(0, 0, 0), Vector3(40, 0, 0), 4, 12.0, 50.0)
	check(pts.size() == 4 and pts[0].is_equal_approx(Vector3(5, 0, 0)) and pts[3].is_equal_approx(Vector3(35, 0, 0)), "linear: evenly along the line (%s)" % str(pts))
	pts = FireMission.sheaf_points(FireMission.LINE, Vector3(0, 0, 0), Vector3(400, 0, 0), 2, 12.0, 50.0)
	check(absf(pts[1].x - pts[0].x - 25.0) < 0.01 and absf((pts[0].x + pts[1].x) * 0.5 - 25.0) < 0.01, "a line no longer than the gun can lay, from where it starts")
	pts = FireMission.sheaf_points(FireMission.AREA, at, at, 8, 12.0, 50.0)
	var far := 0.0
	for p: Vector3 in pts:
		far = maxf(far, Defs.flat(p - at).length())
		check(Defs.flat(p - at).length() <= 12.0, "open: inside its circle")
	check(far > 8.0, "open: spread out over it")
	check(FireMission.sheaf_of("rockets", FireMission.POINT, false) == FireMission.AREA, "a launcher can't converge")
	check(FireMission.sheaf_of("mortar", "", false) == FireMission.POINT and FireMission.sheaf_of("mortar", FireMission.AREA, true) == FireMission.LINE, "a mortar converges by default, a drag lays a line")
	check(FireMission.rounds_of("mortar", 0) == 4 and FireMission.rounds_of("mortar", 99) == int(FireMission.GUNS.mortar.most), "rounds: the gun's own, at most its most")
	var q := FireMission.queue(5, "pit", at, "he", {"rounds": 3, "sheaf": FireMission.LINE, "to": at + Vector3(30, 0, 0)})
	check(q.size() == 3 and int(q[0][2]) == 5 and q[0][3] and not q[1][3] and q[2][4], "a crew's queue: one mission, first and last marked")
	check(FireMission.queue(1, "mortar", at, "illum", {"rounds": 8}).size() == 2, "star shells go up two")
	check(FireMission.azimuth_mils(Vector3.ZERO, Vector3(0, 0, -10)) == 0 and FireMission.azimuth_mils(Vector3.ZERO, Vector3(10, 0, 0)) == 1600, "bearings in mils from north")


class CommandWorld extends World:
	var commands: Array[Dictionary] = []
	func _ready() -> void:
		pass
	func ground_y(_pos: Vector3) -> float:
		return 0.0
	func send_cmd(command: Dictionary) -> void:
		commands.append(command)

class MapCamera extends RtsCamera:
	func _ready() -> void:
		pass
	func ground_point(screen: Vector2) -> Vector3:
		return Vector3(screen.x, 0, screen.y)


func _button(inp: PlayerInput, at: Vector2, pressed: bool, shift := false, which := MOUSE_BUTTON_LEFT) -> void:
	inp.debug_mouse = at
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.position = at
	event.pressed = pressed
	event.shift_pressed = shift
	inp._unhandled_input(event)


func test_aiming_a_fire_mission_click_drag_sheaf_and_rounds() -> void:
	var world := CommandWorld.new()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.local_team = 0
	add_child(world)
	world.cam = MapCamera.new()
	world.add_child(world.cam)
	var inp := PlayerInput.new()
	inp.world = world
	world.add_child(inp)
	inp.sel_structure = 42
	# a click: one spot, the pit's own rounds, converged
	inp.ability = "pit_he"
	_button(inp, Vector2(100, 100), true)
	_button(inp, Vector2(100, 100), false)
	var c: Dictionary = world.commands.back()
	check(c.t == "fire_mission" and c.building == 42 and c.pos == Vector3(100, 0, 100), "a click fires on the spot")
	check(c.sheaf == FireMission.POINT and int(c.rounds) == 6 and not c.has("to"), "converged, the pit's six rounds")
	check(inp.ability == "", "and the aiming is done")
	# a drag: a linear sheaf along it
	inp.ability = "pit_smoke"
	_button(inp, Vector2(100, 100), true)
	inp.debug_mouse = Vector2(140, 100)
	check(inp.fm_sheaf_now() == FireMission.LINE, "dragging shows a line")
	_button(inp, Vector2(140, 100), false)
	c = world.commands.back()
	check(c.sheaf == FireMission.LINE and c.to == Vector3(140, 0, 100) and c.kind == "smoke", "a drag lays a line of smoke")
	# Shift+wheel sets the rounds; the fire-mission key opens the sheaf
	inp.ability = "pit_he"
	_button(inp, Vector2(100, 100), true, true, MOUSE_BUTTON_WHEEL_DOWN)
	_button(inp, Vector2(100, 100), true, true, MOUSE_BUTTON_WHEEL_DOWN)
	check(inp.fm_rounds_now() == 4, "two fewer rounds")
	inp.fm_toggle_sheaf()
	check(inp.fm_sheaf_now() == FireMission.AREA, "open sheaf")
	_button(inp, Vector2(100, 100), true)
	_button(inp, Vector2(102, 101), false)
	c = world.commands.back()
	check(c.sheaf == FireMission.AREA and int(c.rounds) == 4, "a small wobble is still a click")
	# a battery behind the lines: a drag lays it along a line too
	inp.ability = "support:artillery"
	_button(inp, Vector2(200, 200), true)
	inp.debug_mouse = Vector2(200, 260)
	_button(inp, Vector2(200, 260), false)
	c = world.commands.back()
	check(c.t == "support" and c.sheaf == FireMission.LINE and c.to == Vector3(200, 0, 260), "the 155s along the dragged line")
	inp.ability = "support:barrage"
	inp.fm_sheaf = FireMission.POINT
	check(inp.fm_sheaf_now() == FireMission.AREA, "rockets never converge")
	world.free()
