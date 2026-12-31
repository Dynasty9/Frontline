extends UnitTest
## The soldiers' view reads the camera's frustum once a frame for the whole
## army (SoldierViewBatch.frame_planes) rather than having every man ask the
## camera, which works it out afresh each time. Which men count as in frame,
## and so which are drawn as their own model or the shared distant figure,
## must not change.

func test_frame_planes_agree_with_the_camera() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 55.0
	cam.position = Vector3(12.0, 48.0, -30.0)
	cam.look_at(Vector3(40.0, 0.0, 25.0), Vector3.UP)
	var army := SoldierViewBatch.new()
	army.frame_cam = cam
	army.frame_cam_pos = cam.global_position
	army.frame_planes = cam.get_frustum()
	var inside := 0
	var outside := 0
	# a lattice round where the camera looks, near the frustum's edges included
	for ix in 41:
		for iz in 41:
			for iy in 3:
				var p := Vector3(-60.0 + ix * 5.0, iy * 1.5, -60.0 + iz * 5.0)
				var expected := cam.is_position_in_frustum(p)
				assert(army.in_frame(p) == expected, "In frame must agree with the camera at %s" % p)
				if expected:
					inside += 1
				else:
					outside += 1
	assert(inside > 200 and outside > 200, "The lattice must reach both sides of the frustum's edges")
	army.free()
	cam.queue_free()


## A man whose middle is just out of the picture still has his legs or rifle
## in it: he keeps his own model rather than the plain distant figure, and
## gives it up once he is wholly out.
func test_a_man_at_the_pictures_edge_keeps_his_own_model() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0.0, 1.0, 20.0)
	var world := World.new()
	var army := SoldierViewBatch.new()
	world.soldier_view = army
	army.frame_cam = cam
	army.frame_cam_pos = cam.global_position
	army.frame_planes = cam.get_frustum()
	var man := Soldier.new()
	man.world = world
	# (the left edge of the picture at his distance)
	var edge := cam.project_position(Vector2(0.0, get_viewport().get_visible_rect().size.y * 0.5), 20.0)
	for out: float in [-3.0, 1.0, 6.0]:
		man.position = Vector3(edge.x - out, 0.0, 0.0)
		for shared: bool in [true, false]:
			army.frame_cam = cam if shared else null
			man._choose_view_lod(cam)
			check(man.view_lod == (out > 5.0), "%.0f m past the picture's edge he is drawn %s" % [out, "as the distant figure" if man.view_lod else "as himself"])
	man.free()
	army.free()
	world.free()
	cam.queue_free()
