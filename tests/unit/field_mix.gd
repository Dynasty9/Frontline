extends UnitTest
## What the player hears on foot: the place round him and the camera on his
## chest (FieldMix), and what stands between him and a bang (Surroundings).


class TestCombat extends Combat:
	var test_space: PhysicsDirectSpaceState3D

	func space() -> PhysicsDirectSpaceState3D:
		return test_space


func _on(bus: StringName) -> Array[bool]:
	var out: Array[bool] = []
	var b := AudioServer.get_bus_index(bus)
	for i in AudioServer.get_bus_effect_count(b):
		out.append(AudioServer.is_bus_effect_enabled(b, i))
	return out


func test_it_costs_nothing_off_his_feet() -> void:
	var f := Sfx.field
	f.switch(false, true)
	check(not _on(&"Effects").slice(f._first, f._first + 5).has(true), "the effects are off when he isn't on foot")
	check(not _on(&"Ambience")[f._first_amb], "and the birds aren't pushed down")
	f.switch(true, false)
	eq(_on(&"Effects").slice(f._first, f._first + 5), [true, true, false, false, false] as Array[bool], "without the camera, only the place is heard")
	f.switch(true, true)
	check(not _on(&"Effects").slice(f._first, f._first + 5).has(false), "with it, all of it")
	f.switch(false, false)


func test_a_wall_answers_later_and_quieter_the_further_off() -> void:
	eq(FieldMix.echo_level(INF), 0.0, "nothing there, no echo")
	eq(FieldMix.echo_level(3.0), 0.0, "a wall at his elbow is part of the sound")
	check(FieldMix.echo_level(12.0) > FieldMix.echo_level(40.0), "further off is fainter")
	check(FieldMix.echo_level(40.0) > 0.0, "but still heard")
	var f := FieldMix.new()
	f.place(0.0, 0.5, 20.0, 17.15, INF, 0.0, true)
	check(is_equal_approx(f._echo.tap1_delay_ms, 100.0), "there and back over 17 m takes a tenth of a second (%f)" % f._echo.tap1_delay_ms)
	check(f._echo.tap1_level_db > -12.0 and f._echo.tap2_level_db <= -59.0, "from his left and not his right")


func test_a_room_rings_and_open_ground_does_not() -> void:
	var f := FieldMix.new()
	f.place(0.0, 0.0, 60.0, INF, INF, 0.0, true)
	var open := f._reverb.wet
	f.place(0.0, 0.8, 15.0, 12.0, 20.0, 0.0, true)
	var street := f._reverb.wet
	f.place(1.0, 1.0, 3.0, 12.0, 20.0, 0.0, true)
	check(open < street and street < f._reverb.wet, "open ground, a street, a room: %f %f %f" % [open, street, f._reverb.wet])
	check(f._echo.tap1_level_db <= -59.0, "no echo off a street from under a roof")


## An echo that slid from one delay to another would whine: it's silent first.
func test_an_echo_fades_out_before_it_moves() -> void:
	var f := FieldMix.new()
	f.place(0.0, 0.5, 20.0, 12.0, INF, 0.0, true)
	var was := f._echo.tap1_delay_ms
	var moved := false
	for i in 120:
		var loud := f._echo.tap1_level_db
		f.place(0.0, 0.5, 20.0, 30.0, INF, 1.0 / 60.0)
		if f._echo.tap1_delay_ms != was:
			check(loud < -45.0, "it moved while it could be heard (%f dB)" % loud)
			was = f._echo.tap1_delay_ms
			moved = true
	check(moved and f._echo.tap1_level_db > -20.0, "and comes back from where the wall is now")


func test_a_wall_hides_a_bang_behind_it() -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = Defs.L_COVER
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10.0, 6.0, 0.4)
	cs.shape = box
	wall.add_child(cs)
	wall.position = Vector3(0.0, 3.0, -20.0)
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var world := World.new()
	world.has_view = false
	world.fires = Fires.new(world)
	var c := TestCombat.new(world)
	c.test_space = get_viewport().world_3d.direct_space_state
	world.combat = c
	var s := Surroundings.new()
	s.world = world
	s._last = Vector3(0.0, 1.6, 0.0)
	check(s.behind(Vector3(0.0, 0.0, -40.0)), "behind the wall")
	check(s.behind(Vector3(0.0, 0.0, -40.0)), "and the same asked again")
	check(not s.behind(Vector3(0.0, 0.0, -19.0)), "a shell that burst on the wall's near side")
	check(not s.behind(Vector3(30.0, 0.0, -40.0)), "round the side of it")
	check(not s.behind(Vector3(0.0, 0.0, -3.0)), "at his feet")
	s._last = Vector3.INF
	s.free()
	world.free()
	wall.queue_free()
