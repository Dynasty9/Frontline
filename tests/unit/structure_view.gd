extends UnitTest
class ViewStub extends Structure:
	var builds := 0
	func set_view_active(value: bool) -> void:
		view_active = value
		if value:
			builds += 1

	# (a stub has no model to build, in slices or otherwise: a slice's thread
	# started for each one ran the frame past its budget on a busy runner)
	func can_slice_model() -> bool:
		return false

func test_only_nearby_scenery_delays_loading_and_scenery_follows_the_camera() -> void:
	var world := World.new()
	var view := StructureView.new()
	view.world = world
	view.focus_at(Vector3.ZERO)
	var nearby := ViewStub.new()
	nearby.eid = 1
	nearby.view_active = false
	var far := ViewStub.new()
	far.eid = 2
	far.position = Vector3(1400, 0, 0)
	far.view_active = false
	view.add(nearby)
	view.add(far)
	check(view.warming() and view.pending.size() == 1, "Only nearby scenery should delay initial loading")
	view._process(0.016)
	check(nearby.builds == 1 and far.builds == 0 and not view.warming(), "Distant scenery must remain unbuilt")
	view.focus_at(far.position)
	view._process(0.016)
	check(not nearby.view_active and far.view_active, "Moving across the map must switch active scenery")
	view.focus_at(Vector3.ZERO)
	view.remove(nearby)
	nearby.free()
	view._process(0.016)
	check(view.pending.is_empty() and not view.resident.has(1), "Despawn during queued construction must leave no stale reference")
	far.position = Vector3.ZERO
	view.remove(far)
	check(view.cells.is_empty() and view.memberships.is_empty(), "Removing a moved structure must clear its original spatial membership")
	far.free()
	# (the limit is on new models, not on time: a slow machine ran out of that)
	view.visible_budget_us = 10_000_000
	var cached: Array[ViewStub] = []
	for i in 6:
		var st := ViewStub.new()
		st.eid = i + 10
		st.view_active = false
		st.model = Node3D.new()
		st.add_child(st.model)
		cached.append(st)
		view.add(st)
	view._process(0.016)
	for st in cached:
		check(st.view_active, "Showing cached scenery must not consume the new-model construction limit")
		view.remove(st)
		st.free()
	view.free()
	world.has_view = true
	var actual := Structure.new()
	actual.world = world
	actual.skind = "tall_wall"
	actual.built = false
	actual.defer_view = true
	world.add_child(actual)
	actual.on_spawned()
	check(actual.model == null and not actual.body.is_valid(), "Deferred scenery must not allocate models or cosmetic bodies")
	actual.set_view_active(true)
	check(actual.model != null and not actual.body.is_valid(), "An unfinished visible wall must draw without completed collision")
	actual.set_view_active(false)
	actual.built = true
	actual.set_view_active(true)
	check(actual.body.is_valid() and PhysicsServer3D.body_get_collision_layer(actual.body) == Defs.L_COVER, "Construction completed off-screen must gain collision when revisited")
	actual.team = 0
	actual._recolor()
	check(actual.is_processing(), "Capturing neutral scenery must resume ownership and fog updates")
	actual.set_view_active(false)
	check(not actual.model.visible and PhysicsServer3D.body_get_collision_layer(actual.body) == 0, "Inactive scenery must leave rendering and cosmetic collision")
	actual.srv = true
	PhysicsServer3D.body_set_collision_layer(actual.body, Defs.L_COVER)
	actual.set_view_active(true)
	actual.set_view_active(false)
	check(PhysicsServer3D.body_get_collision_layer(actual.body) == Defs.L_COVER, "Hiding host scenery must retain authoritative projectile collision")
	var host_view := StructureView.new()
	host_view.world = world
	actual.eid = 3
	actual.position = Vector3(1400, 0, 0)
	actual.set_view_active(true)
	host_view.add(actual)
	host_view.focus_at(Vector3.ZERO)
	check(not actual.view_active and PhysicsServer3D.body_get_collision_layer(actual.body) == Defs.L_COVER, "Initial host residency hides distant models without changing combat")
	actual.position = Vector3(1500, 0, 0)
	actual.set_view_active(true)
	host_view.remove(actual)
	host_view.add(actual)
	check(not actual.view_active, "A moved off-screen host structure must not bypass residency")
	host_view.free()
	world.free()
	check_camera_residency()
	Sfx._ensure()


func check_camera_residency() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child(viewport)
	var camera := Camera3D.new()
	camera.far = 700.0
	camera.fov = 40.0
	viewport.add_child(camera)
	var world := World.new()
	var view := StructureView.new()
	view.world = world
	camera.position = Vector3(0, 100, 100)
	camera.look_at(Vector3.ZERO)
	view.focus_at(Vector3.ZERO, camera)
	check(view.active.size() < 81, "A close view should not retain the old kilometre-wide square")
	view.focus_at(Vector3.ZERO)
	check(view.active.size() == 81, "Removing the camera must restore fallback residency at the same position")
	view.focus_at(Vector3.ZERO, camera)
	check(view.active.size() < 81, "Restoring the camera must invalidate fallback residency")
	for screen in [Vector2i(1280, 720), Vector2i(720, 1280)]:
		viewport.size = screen
		for fov in [40.0, 75.0]:
			camera.fov = fov
			for distance in [30.0, 210.0]:
				for pitch in [20.0, 80.0]:
					for yaw in [0.0, 1.3]:
						camera.position = Vector3(0, distance * sin(deg_to_rad(pitch)), distance * cos(deg_to_rad(pitch))).rotated(Vector3.UP, yaw)
						camera.look_at(Vector3.ZERO)
						view.focus_at(Vector3.ZERO, camera)
						for x in range(-900, 901, 60):
							for z in range(-900, 901, 60):
								for height in [0.0, 32.0, 96.0]:
									var point := Vector3(x, height, z)
									if camera.is_position_in_frustum(point):
										var cell := Vector2i(floori(x / StructureView.CELL), floori(z / StructureView.CELL))
										check(view.active.has(cell), "Visible scenery must remain resident through tilt, rotation, zoom and resize")
	world.has_view = false
	world.terrain = TerrainMap.new(world)
	var elevated := ViewStub.new()
	elevated.eid = 3
	elevated.position = Vector3(0, 220, 0)
	elevated.view_active = false
	view.add(elevated)
	viewport.size = Vector2i(1280, 720)
	camera.fov = 20.0
	camera.position = Vector3(0, 220, 30)
	camera.look_at(elevated.position)
	view.focus_at(elevated.position, camera)
	world.terrain.landform.peak = 240.0
	view.focus_at(elevated.position, camera)
	check(camera.is_position_in_frustum(elevated.position) and view.resident.has(3), "Visible trees on high terrain must survive cell frustum culling")
	# Eight cold models exceed the four-per-frame prefetch budget.
	world.cam = RtsCamera.new()
	world.cam.world = world
	viewport.add_child(world.cam)
	camera.current = true
	world.loaded = true
	# (what the frame shows is checked, not how fast: on a busy runner the
	# frame's camera work alone could use up the 6 ms, and the crowd waited)
	view.visible_budget_us = 1_000_000
	view._process(0.016)
	var crowd: Array[ViewStub] = []
	for i in 8:
		var st := ViewStub.new()
		st.eid = 500 + i
		st.position = elevated.position + Vector3(i * 0.2, 0, 0)
		st.view_active = false
		view.add(st)
		crowd.append(st)
	view._process(0.016)
	for st in crowd:
		check(st.view_active, "Every visible structure must be ready on the first frame of a camera cut")
		view.remove(st)
		st.free()
	view.remove(elevated)
	elevated.free()
	view.free()
	world.free()
	viewport.free()


## The loading screen waits for the scenery near the camera, not for what
## stands farther off in view; that is built once the battle is under way,
## and fades in rather than appearing between one frame and the next, its
## block merged only once it has.
func test_loading_waits_for_near_scenery_and_later_pieces_fade_in() -> void:
	var world := World.new()
	var view := StructureView.new()
	view.world = world
	view.focus_at(Vector3.ZERO)
	var off := ViewStub.new()
	off.eid = 1
	off.position = Vector3(StructureView.LOAD_NEAR + 100.0, 0, 0)
	off.view_active = false
	view.add(off)
	check(view.resident.has(1) and view.pending.has(1), "the far piece is in view, waiting to be built")
	check(not view.warming(), "a piece beyond LOAD_NEAR doesn't hold the loading screen up")
	var near_st := ViewStub.new()
	near_st.eid = 2
	near_st.position = Vector3(StructureView.LOAD_NEAR - 50.0, 0, 0)
	near_st.view_active = false
	view.add(near_st)
	check(view.warming(), "a piece within LOAD_NEAR does")
	view.remove(near_st)
	near_st.free()
	world.loaded = true
	view._take(1)  # (as the battle's own pass takes it, to build)
	off.model = Node3D.new()
	off.add_child(off.model)
	var part := MeshInstance3D.new()
	off.model.add_child(part)
	view._fade_in(off)
	var cell := view._draw_cell(off)
	check(is_equal_approx(part.transparency, 1.0), "a piece built in the battle starts unseen")
	check(view._pending_cells.has(cell), "and its block waits for it to fade in")
	view._fading[1][1] = Time.get_ticks_msec() - int(StructureView.FADE_MS) - 1
	view._fade_step()
	check(is_equal_approx(part.transparency, 0.0) and view._fading.is_empty() and not view._pending_cells.has(cell), "faded in, it is drawn whole and its block may merge")
	view.remove(off)
	off.free()
	view.free()
	world.free()


func test_client_finishes_construction_in_either_update_order() -> void:
	var world := World.new()
	world.has_view = true
	var finished := Structure.new()
	finished.world = world
	finished.skind = StructureKind.BARRACKS
	finished.team = 0
	finished.hp = finished.max_hp * 0.75
	var snapshot := StreamPeerBuffer.new()
	finished.write_state(snapshot)
	finished.free()
	for props_first: bool in [true, false]:
		var site := Structure.new()
		site.world = world
		site.apply_props({"skind": StructureKind.BARRACKS, "team": 0, "built": false, "progress": 0.9})
		world.add_child(site)
		site.on_spawned()
		var frame := site._scaffold
		check(frame != null and site.model.position.y < 0.0, "Barracks should rise inside scaffolding")
		site.set_view_active(false)
		check(not site.model.visible and not frame.visible, "Hiding the site must hide its scaffold too")
		site.set_view_active(true)
		check(site.model.visible and frame.visible, "Revisiting an unfinished site must show its scaffold again")
		var props := {"built": true, "progress": 1.0}
		if props_first:
			var delayed := StreamPeerBuffer.new()
			site.write_state(delayed)
			site.apply_props(props)
			check(site._scaffold == null and site.body != null, "Completion must take effect before the next snapshot")
			delayed.seek(0)
			site.read_state(delayed)
			check(site.built and site.progress == 1.0 and site._scaffold == null, "A delayed snapshot must not restart construction")
		snapshot.seek(0)
		site.read_state(snapshot)
		if not props_first:
			site.apply_props(props)
		check(site._scaffold == null and frame != null and frame.is_queued_for_deletion(), "Completion must remove the scaffold")
		check(site.model.position.y == 0.0, "The finished building must sit at ground level")
		check(site.body != null, "The finished building must have collision")
		check(absf(site.hp / site.max_hp - 0.75) < 0.001, "A finished building must still receive damage updates")
	world.free()
