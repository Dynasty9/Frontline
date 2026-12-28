extends UnitTest

## The groups with men in them this frame.
func _drawn(view: SoldierViewBatch) -> Array[SoldierViewBatch.DrawGroup]:
	var out: Array[SoldierViewBatch.DrawGroup] = []
	for group: SoldierViewBatch.DrawGroup in view.groups.values():
		if group.count > 0:
			out.append(group)
	return out


func test_soldier_batches_draw_distant_poses_cheaply_with_mesh_detail() -> void:
	var world := World.new()
	world.has_view = false
	var batch := SoldierViewBatch.new()
	batch.world = world
	add_child(batch)
	batch.prepare("rifleman", 0)
	var pose: int = batch._types["rifleman"][0]
	batch._make_pose(pose, "rifleman", 0, 0, 0)
	var mesh: ArrayMesh = batch.poses[pose]
	check(mesh.get_surface_count() == 1, "A distant pose must require only one material draw per pass")
	var importer := ImporterMesh.from_mesh(mesh)
	var levels := 0
	for surface in importer.get_surface_count():
		levels += importer.get_surface_lod_count(surface)
	check(levels > 0, "Shared poses must contain generated mesh detail levels")
	for i in 40:
		var s := Soldier.new()
		s.world = world
		s.eid = i + 1
		s.utype = "rifleman"
		s.team = 0
		s.view_lod = true
		s.position = Vector3(i % 20, 0, 0 if i < 20 else 640)
		world.add_child(s)
		world.soldiers.append(s)
	batch._process(0.016)
	check(batch.groups.size() == 2, "Widely separated men must use separate spatial batches")
	for group: SoldierViewBatch.DrawGroup in batch.groups.values():
		var mm: MultiMesh = group.mm
		check(group.count == 20 and mm.visible_instance_count == 20, "Every soldier must survive a batch capacity increase")
		if DisplayServer.get_name() != "headless":
			for i in 20:
				check(mm.get_instance_transform(i).origin == Vector3(i, 0, 0), "Resizing and cell offsets must preserve every transform")
	for s: Soldier in world.soldiers:
		s.gone = true
	world.time = 6.0
	batch._process(0.016)
	check(batch.groups.is_empty(), "Unused spatial batches must release their render resources")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child(viewport)
	var camera := Camera3D.new()
	camera.far = 300.0
	viewport.add_child(camera)
	camera.position = Vector3(0, 50, 100)
	camera.look_at(Vector3.ZERO)
	var planes := camera.get_frustum()
	check(not SoldierDraw.sees_square(Vector2i(0, 20), planes), "Cells behind the camera must skip render uploads")
	for x in range(-300, 301, 20):
		for z in range(-300, 301, 20):
			for height in [-4.0, 2.0, 12.0]:
				var point := Vector3(x, height, z)
				if camera.is_position_in_frustum(point):
					var cell := Vector2i(floori(x / SoldierViewBatch.CELL), floori(z / SoldierViewBatch.CELL))
					check(SoldierDraw.sees_square(cell, planes), "Visible soldiers must keep their batch through cell boundaries")
	world.cam = RtsCamera.new()
	world.cam.cam = camera
	for s: Soldier in world.soldiers:
		s.gone = false
	batch._process(0.016)
	check(_drawn(batch).size() == 1 and _drawn(batch)[0].count == 20, "Off-screen men must not be uploaded into visible batches")
	camera.position.z += 640.0
	camera.look_at(Vector3(0, 0, 640))
	batch._process(0.016)
	check(_drawn(batch).size() == 1 and _drawn(batch)[0].origin.z == 640.0 and _drawn(batch)[0].count == 20, "Panning must restore the other cell's complete batch")
	world.cam.free()
	world.cam = null
	viewport.free()
	batch.free()
	world.free()


## Under the loading screen the distant poses are begun as many a frame as fit
## the time (the screen waits for the last of them); in play, one a frame.
func test_a_loading_battle_poses_its_distant_men_many_a_frame() -> void:
	var world := World.new()
	var view := SoldierViewBatch.new()
	view.world = world
	add_child(view)
	view.set_process(false)
	view.prepare("rifleman", 0)
	view._prototype("rifleman", 0)
	world.loaded = true
	view._bake_poses()
	check(view._warmup.size() == 14 and view._baking.size() == 1, "in play a frame begins one pose: began %d" % view._baking.size())
	world.loaded = false
	view.loading_pose_us = 60000000
	view._bake_poses()
	check(view._warmup.is_empty(), "a loading frame with time to spare begins every pose waiting: %d left" % view._warmup.size())
	view.loading_pose_us = 0
	view.prepare("rifleman", 1)
	view._prototype("rifleman", 1)
	var before := view._warmup.size()
	view._bake_poses()
	check(view._warmup.size() == before - 1, "a loading frame out of time still begins one")
	while view.warming():
		await get_tree().process_frame
		view._bake_poses()
	check(view.poses.size() == 30 and view._stand_in.size() == 2, "every pose begun comes in: %d" % view.poses.size())
	view.free()
	world.free()
