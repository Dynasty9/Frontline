extends UnitTest
## Bangs reach the player when the sound gets to him, measured from the ground
## he's looking at; the ground wave shakes the view when it gets there too, and
## it rocks smoothly rather than flickering.


func _ear_here() -> Camera3D:
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	Sfx.ear = Vector3.ZERO
	Sfx.ear_cam = cam
	return cam


func _ear_gone(cam: Camera3D) -> void:
	Sfx.ear = Vector3.INF
	Sfx.ear_cam = null
	cam.queue_free()


func test_a_bang_close_by_is_heard_at_once() -> void:
	var cam := _ear_here()
	eq(Sfx.travel_time(Vector3(10.0, 0.0, 0.0)), 0.0, "10 m away")
	eq(Sfx.travel_time(Vector3(0.0, 0.0, Sfx.TRAVEL_FROM - 1.0)), 0.0, "just inside the near limit")
	_ear_gone(cam)


func test_a_far_bang_arrives_at_the_speed_of_sound() -> void:
	var cam := _ear_here()
	var t := Sfx.travel_time(Vector3(343.0, 0.0, 0.0))
	check(is_equal_approx(t, 1.0), "343 m takes a second (%f)" % t)
	t = Sfx.travel_time(Vector3(0.0, 0.0, -171.5))
	check(is_equal_approx(t, 0.5), "171.5 m takes half (%f)" % t)
	eq(Sfx.travel_time(Vector3(3000.0, 0.0, 0.0)), Sfx.MAX_TRAVEL, "a long way off waits no longer than the cap")
	_ear_gone(cam)


func test_the_ground_counts_only_while_its_camera_draws() -> void:
	var cam := _ear_here()
	var other := Camera3D.new()
	add_child(other)
	other.position = Vector3(400.0, 0.0, 0.0)
	other.current = true
	# (another view is drawing: travel is from that camera, which stands beside the bang)
	eq(Sfx.travel_time(Vector3(400.0, 0.0, 0.0)), 0.0, "heard from the drawing camera")
	other.queue_free()
	_ear_gone(cam)


func test_a_distant_blast_shakes_the_view_when_its_sound_arrives() -> void:
	var rig := RtsCamera.new()
	rig.shake(0.5, 0.6)
	eq(rig._shake, 0.0, "nothing yet: the shock is on its way")
	eq(rig._kicks.size(), 1, "one shock on its way")
	rig.shake(0.3)
	check(is_equal_approx(rig._shake, 0.3), "a shock with no wait lands at once")
	rig.free()


func test_the_shake_rocks_smoothly() -> void:
	var rig := RtsCamera.new()
	rig._shake = 1.0
	var prev := rig._shake_offsets()
	var worst := 0.0
	var span := 0.0
	for i in 120:
		rig._shake_clock += 1.0 / 144.0  # (a fast screen: white noise flickered worst here)
		var o := rig._shake_offsets()
		worst = maxf(worst, (o - prev).length())
		span = maxf(span, o.length())
		prev = o
	check(span > 0.2, "it does move (%f)" % span)
	check(worst < span * 0.25, "frame to frame it moves a little at a time (%f of %f)" % [worst, span])
	rig._shake = 0.3
	check(rig._shake_offsets().length() < 0.3 * 0.3 * 2.0, "a knock moves by trauma squared")
	rig.free()


## The commander's ears are on the ground he's looking at. On foot, or in a
## seat, the ears are at the eyes: each of those views says so as it places the
## camera, or a thud at arm's length comes as late as one a hundred metres off.
func test_on_foot_and_in_a_seat_he_hears_from_where_he_is() -> void:
	for path: String in ["res://scripts/game/player/commander_view.gd", "res://scripts/game/player/pilot_view.gd"]:
		check("Sfx.ear = Vector3.INF" in FileAccess.get_file_as_string(path), path)
