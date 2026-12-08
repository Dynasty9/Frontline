extends UnitTest
## Men and vehicles push the grass aside and down round them (GrassTrample):
## pressed where they stand, a lane behind that stands up again over seconds,
## and never for a man the local player isn't shown.


class FakeWorld:
	var soldiers: Array = []
	var vehicles: Array = []


func _man(at: Vector3) -> Soldier:
	var s := Soldier.new()
	s.position = at
	return s


func test_a_man_presses_the_grass_round_him_and_it_stands_up_again() -> void:
	var t := GrassTrample.new()
	t.centre_on(Vector2.ZERO)
	t.press(Vector3(10.2, 0, -5.3), 0.6, 0.8)
	check(t.value_at(Vector3(10.2, 0, -5.3)) > 0.6, "pressed where he stands (%.2f)" % t.value_at(Vector3(10.2, 0, -5.3)))
	check(t.value_at(Vector3(10.2, 0, -5.3)) <= 0.81, "a man's push isn't a vehicle's")
	eq(t.value_at(Vector3(13.0, 0, -5.3)), 0.0, "standing three metres off")
	t.upload()
	# (seconds of frames at 60 a second)
	for i in roundi(60 * GrassTrample.RECOVER * 0.5):
		t.recover(1.0 / 60.0)
	check(not t._dirty, "standing back up costs no repainting: the shaders work it out from the time")
	var halfway := t.value_at(Vector3(10.2, 0, -5.3))
	check(halfway > 0.3 and halfway < 0.65, "coming back up a few seconds on (%.2f)" % halfway)
	for i in roundi(60 * GrassTrample.RECOVER * 3.5):
		t.recover(1.0 / 60.0)
	check(t.value_at(Vector3(10.2, 0, -5.3)) < 0.06, "stood up again after some seconds")
	for i in roundi(60 * GrassTrample.SETTLED):
		t.recover(1.0 / 60.0)
	eq(t.value_at(Vector3(10.2, 0, -5.3)), 0.0, "and once it's settled, wiped clean")
	eq(Array(t._tile_quiet).min(), INF, "leaving nothing to decay")


func test_the_map_keeps_its_paint_as_the_camera_pans() -> void:
	var t := GrassTrample.new()
	t.centre_on(Vector2.ZERO)
	t.press(Vector3(20, 0, 20), 0.6, 1.0)
	var before := t.value_at(Vector3(20, 0, 20))
	t.centre_on(Vector2(40.0, 33.0))
	check(t.origin != -Vector2.ONE * GrassTrample.SIZE * GrassTrample.RES * 0.5, "the window moved")
	near(t.value_at(Vector3(20, 0, 20)), before, 0.01, "the same ground still pressed")
	eq(t.value_at(Vector3(-30, 0, -30)), 0.0, "ground left behind isn't")
	var r := t.rect()
	check(r.w >= 1.0, "the shaders are told it's on, and the time")
	near(r.z * GrassTrample.SIZE * GrassTrample.RES, 1.0, 0.0001, "and its size")


func test_only_men_the_player_is_shown_push_it_and_a_lost_one_lets_it_stand() -> void:
	var world := FakeWorld.new()
	var seen := _man(Vector3(5, 0, 5))
	var hidden := _man(Vector3(-5, 0, 5))
	hidden.visible = false
	world.soldiers = [seen, hidden]
	var t := GrassTrample.new()
	# (a quarter of the men are looked at every EVERY frames)
	for i in GrassTrample.SCAN * GrassTrample.EVERY:
		t.update(world, Vector2.ZERO, 1.0 / 60.0)
	check(t.value_at(seen.position) > 0.6, "a man in view presses it")
	eq(t.value_at(hidden.position), 0.0, "a man out of view doesn't")
	# he's lost from view: where he was stands up at once, not over seconds
	seen.visible = false
	for i in GrassTrample.SCAN * GrassTrample.EVERY:
		t.update(world, Vector2.ZERO, 1.0 / 60.0)
	check(t.value_at(seen.position) < 0.05, "a lost man leaves no flattened patch (%.2f)" % t.value_at(seen.position))
	seen.free()
	hidden.free()


func test_a_vehicle_presses_its_footprint_flat_along_its_hull() -> void:
	var t := GrassTrample.new()
	t.centre_on(Vector2.ZERO)
	# a hull 3.5 m wide and 7 m long, heading along z (yaw 0)
	var foot := GrassTrample.footprint(Vector3(3.5, 2.4, 7.0))
	t.press(Vector3.ZERO, foot.x, 1.0, foot.y, 0.0)
	check(t.value_at(Vector3(0, 0, 3.2)) > 0.9, "flat under its front")
	check(t.value_at(Vector3(0, 0, -3.2)) > 0.9, "and its back")
	check(t.value_at(Vector3(1.4, 0, 0)) > 0.9, "and its side")
	eq(t.value_at(Vector3(4.0, 0, 0)), 0.0, "not off its side")


func test_the_grass_and_bush_shaders_read_it() -> void:
	for source: String in [Grass.GRASS_SHADER, Grass.BUSH_SHADER]:
		check(source.contains("uniform sampler2D trample_tex"), "the trample map is a uniform")
		check(source.contains("trample(") and source.contains("trample_at"), "and bends the plants")


func test_from_high_up_it_stands_down_and_the_shaders_skip_it() -> void:
	var world := FakeWorld.new()
	var man := _man(Vector3(5, 0, 5))
	world.soldiers = [man]
	var t := GrassTrample.new()
	t.centre_on(Vector2.ZERO)
	eq(t.rect().w, 0.0, "nothing pressed: the shaders don't read it")
	for i in GrassTrample.SCAN * GrassTrample.EVERY:
		t.update(world, Vector2.ZERO, 1.0 / 60.0)
	check(t.value_at(man.position) > 0.6, "near the ground a man presses it")
	check(t.rect().w >= 1.0, "and the shaders read it")
	# the camera climbs to the command height
	t.update(world, Vector2.ZERO, 1.0 / 60.0, false)
	eq(t.value_at(man.position), 0.0, "it all stands up")
	eq(t.rect().w, 0.0, "and the shaders skip it")
	t.cost_us = -1
	t.update(world, Vector2.ZERO, 1.0 / 60.0, false)
	eq(t.cost_us, -1, "doing nothing up there")
	man.free()
