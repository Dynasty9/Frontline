extends UnitTest
## A player's commander: how he falls under his canopy and where that lands
## him, how his feet take him over ground that lets him and along what
## doesn't, that his hands cross the wire as a vehicle's controls do, and
## that his keys step on nobody else's.


func _hands(throttle := 0.0, strafe := 0.0, lift := 0.0, yaw := 0.0) -> PilotInput:
	var p := PilotInput.new()
	p.throttle = throttle
	p.strafe = strafe
	p.lift = lift
	p.aim_yaw = yaw
	p.snap()
	return p


func test_under_the_canopy_he_falls_at_its_rate_and_slips_it_where_he_pushes() -> void:
	var dt := 1.0 / 30.0
	var p := Vector3(10.0, 110.0, -20.0)
	for i in 30:
		p = CommanderBody.chute_step(p, _hands(), dt)
	near(p.y, 110.0 - CommanderBody.DESCENT, 0.001, "a second's fall")
	near(Vector2(p.x - 10.0, p.z + 20.0).length(), 0.0, 0.001, "hands off, straight down")
	# pushing forward while he looks west (a quarter turn to the left of up the map)
	var west := _hands(1.0, 0.0, 0.0, PI * 0.5)
	var q := Vector3(10.0, 110.0, -20.0)
	for i in 30:
		q = CommanderBody.chute_step(q, west, dt)
	near(q.x, 10.0 - CommanderBody.GLIDE, 0.01, "a second's slip to the west")
	near(q.z, -20.0, 0.01, "and none north or south")
	near(q.y, p.y, 0.001, "falling no faster for it")
	# forward and sideways together is no faster than either
	var both := CommanderBody.wish(_hands(1.0, 1.0))
	near(both.length(), 1.0, 0.001, "a diagonal is no quicker")
	check(both.x > 0.5 and both.z < -0.5, "forward and to his right, looking up the map (%s)" % both)


func test_the_landing_mark_is_where_the_fall_ends() -> void:
	var dt := 1.0 / 30.0
	var hands := _hands(0.6, -1.0, 0.0, 1.1)
	var from := Vector3(-40.0, 73.0, 15.0)
	var mark := CommanderBody.landing(from, hands, from.y)
	var p := from
	while p.y > 0.0:
		p = CommanderBody.chute_step(p, hands, dt)
	check(Defs.flat(p - mark).length() < 0.3, "he comes down on the mark (%.2f m off)" % Defs.flat(p - mark).length())
	near(CommanderBody.landing(from, _hands(), from.y).x, from.x, 0.0001, "unsteered, right under him")


func test_on_foot_he_walks_runs_and_creeps() -> void:
	var open := func(_a: Vector3, _b: Vector3) -> bool: return true
	var dt := 1.0 / 30.0
	var walk := _hands(1.0)
	var p := Vector3.ZERO
	for i in 30:
		p = CommanderBody.foot_step(p, walk, CommanderBody.foot_speed(walk), dt, open)
	near(p.z, -Soldier.SPEEDS[0], 0.01, "a second's walk, the way he looks")
	check(CommanderBody.foot_speed(_hands(1.0, 0.0, 1.0)) > CommanderBody.foot_speed(walk), "the climb key runs")
	check(CommanderBody.foot_speed(_hands(1.0, 0.0, -1.0)) < CommanderBody.foot_speed(walk), "the descend key creeps")
	eq(CommanderBody.foot_step(p, _hands(), 3.4, dt, open), p, "hands off, he stands")


func test_a_blocked_cell_stops_him_or_turns_him_along_it() -> void:
	var dt := 1.0 / 30.0
	# a wall along x = 1: nothing goes east of it
	var wall := func(_a: Vector3, b: Vector3) -> bool: return b.x < 1.0
	var p := Vector3(0.95, 0.0, 0.0)
	# straight at it (looking east, a quarter turn to the right): he stops
	var east := _hands(1.0, 0.0, 0.0, -PI * 0.5)
	for i in 30:
		p = CommanderBody.foot_step(p, east, 3.4, dt, wall)
	check(p.x < 1.0, "he doesn't go through it (%.2f)" % p.x)
	near(p.z, 0.0, 0.001, "nor anywhere else, square on")
	# at a slant (north-east): he slides north along it
	var slant := _hands(1.0, 0.0, 0.0, -PI * 0.25)
	for i in 30:
		p = CommanderBody.foot_step(p, slant, 3.4, dt, wall)
	check(p.x < 1.0, "still this side of it (%.2f)" % p.x)
	check(p.z < -1.5, "and along it, the way he was heading (%.2f)" % p.z)
	# boxed in, he stays put
	var boxed := func(_a: Vector3, _b: Vector3) -> bool: return false
	eq(CommanderBody.foot_step(p, slant, 3.4, dt, boxed), p, "nowhere to go")


func test_his_hands_cross_the_wire_as_a_vehicles_controls_do() -> void:
	eq(PilotInput.BYTES, 11, "the same eleven bytes a tick")
	var p := _hands(1.0, -1.0, -1.0, 2.2)
	p.seq = 4242
	p.aim_pitch = -0.31
	p.buttons = PilotInput.FIRE | PilotInput.MISSILE | PilotInput.SMOKE
	p.snap()
	var b := StreamPeerBuffer.new()
	p.write(b)
	eq(b.get_size(), PilotInput.BYTES, "bytes")
	b.seek(0)
	var q := PilotInput.read(b)
	for f in ["seq", "throttle", "strafe", "lift", "aim_yaw", "aim_pitch", "buttons"]:
		eq(q.get(f), p.get(f), f)
	near(CommanderBody.aim_dir(q).y, sin(p.aim_pitch), 0.0001, "he looks as far down as the player does")


func test_his_keys_clash_with_nobodys() -> void:
	for id: String in ["commander_drop", "commander_leave"]:
		check(Keys.get_bind(id, 0) != Keys.NONE, "%s is bound to begin with" % id)
		check(Keys.clashes(id, Keys.get_bind(id, 0)).is_empty(), "%s clashes with nothing (%s)" % [id, str(Keys.clashes(id, Keys.get_bind(id, 0)))])
	check("commander_drop" in PlayerInput.KEY_ACTIONS, "the drop key reaches the battle")


func test_the_canopy_is_one_mesh_of_cloth_and_lines() -> void:
	var m := Canopy.mesh()
	eq(m.get_surface_count(), 2, "the cloth and the lines")
	check(m == Canopy.mesh(), "shared by every man under one")
	var box := m.get_aabb()
	check(box.size.x > Canopy.RADIUS * 1.8 and box.size.x < Canopy.RADIUS * 2.1, "as wide as a personnel canopy (%.1f m)" % box.size.x)
	check(box.position.y > -0.01, "all of it above the risers")
