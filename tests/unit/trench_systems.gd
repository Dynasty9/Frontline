extends UnitTest
## The trenches on a map are drawn system by system (TrenchNet.System), and a
## section dug, finished or caved in has only its own system made again: the
## whole map's worth held a frame for 70 ms and more each time.


func _trench(w: World, id: int, p: Vector3, yaw := 0.0) -> Structure:
	var st := Structure.new()
	st.world = w
	st.srv = true
	st.eid = id
	st.team = 0
	st.skind = StructureKind.TRENCH
	st.position = p
	st.yaw = yaw
	st.built = true
	st.progress = 1.0
	w.add_child(st)
	w._register(st)
	st.on_spawned()
	w._shash_add(st)
	w.terrain.structure_changed(st)
	return st


## Three systems: a bay, its traverse and the next bay; one on the slant; and
## two close by each other that don't touch.
func _world() -> World:
	var w := World.new()
	w.has_view = false
	w.srv = true
	w.nav = Nav.new()
	w.terrain = TerrainMap.new(w)
	w.nav.terrain = w.terrain
	w.loaded = true
	_trench(w, 6, Vector3.ZERO)
	_trench(w, 7, Vector3(6, 0, 0))
	_trench(w, 8, Vector3(9, 0, 3), PI * 0.5)
	_trench(w, 9, Vector3(-40, 0, 8), PI * 0.25)
	_trench(w, 10, Vector3(40, 0, 40))
	_trench(w, 11, Vector3(40, 0, 43))
	return w


func _net(w: World) -> TrenchNet:
	var net := TrenchNet.new(w)
	net._ready()
	return net


## What's on screen: each system's meshes, by its key.
func _shown(net: TrenchNet) -> Dictionary:
	var out := {}
	for key: String in net._drawn:
		var meshes := []
		for mi: GeometryInstance3D in (net._drawn[key] as TrenchNet.System).nodes:
			check(mi.visible, "a system that's up is in sight")
			# (the clods on its banks are copies of one lump: where each lies)
			if mi is MultiMeshInstance3D:
				meshes.append((mi as MultiMeshInstance3D).multimesh.buffer)
			else:
				meshes.append((mi as MeshInstance3D).mesh.surface_get_arrays(0))
		out[key] = meshes
	return out


func _rastered(net: TrenchNet) -> TrenchNet.Raster:
	var raster := TrenchNet.Raster.new(net.segments())
	raster.run()
	return raster


## Frames stepped (the view threads given time) till `done` holds.
func _step_until(net: TrenchNet, done: Callable) -> bool:
	for i in 2000:
		if done.call():
			return true
		net._step(0.0)
		OS.delay_msec(1)
	return done.call()


func test_only_the_system_that_changed_is_made_again() -> void:
	var w := _world()
	var net := _net(w)
	net.rebuild()
	eq(net._drawn.size(), 3, "trenches that join or lie close together are one system")
	var before := {}
	for key: String in net._drawn:
		before[key] = (net._drawn[key] as TrenchNet.System).nodes.duplicate()

	# one more bay on the first, and a new trench out on its own
	_trench(w, 12, Vector3(-6, 0, 0))
	_trench(w, 13, Vector3(-40, 0, -60))
	net._rebuilt(_rastered(net), false)
	eq(net._to_make.size(), 2, "the two that changed are to be made, and no others")
	net._step(0.0)
	eq(net._to_make.size(), 1, "one at a time (off the main thread)")
	check(net._making != null, "the first is being made")
	eq(net._drawn.keys(), before.keys(), "what was up stays until all of it is ready")
	check(_step_until(net, func() -> bool: return net._making == null and net._to_make.size() == 1 and net._drawn.size() == 3), "the first made, the second waits")
	check(_step_until(net, func() -> bool: return net._drawn.size() == 4), "then it's all shown")
	var kept := 0
	for key: String in net._drawn:
		if before.has(key):
			kept += 1
			eq((net._drawn[key] as TrenchNet.System).nodes, before[key], "a system nothing was dug in is left as it was")
	eq(kept, 2, "both the others are kept")

	# dug in steps or all at once, it comes to the same trenches
	var fresh := _net(w)
	fresh.rebuild()
	eq(_shown(net), _shown(fresh), "the same meshes as the network made afresh")

	# a trench gone takes its meshes with it
	var lone: Structure = w.entities[13]
	lone.gone = true
	net.rebuild()
	eq(net._drawn.size(), 3, "a system that's gone isn't drawn")
	net.free()
	fresh.free()
	w.free()


func test_a_rebuild_asked_for_midway_is_up_to_date() -> void:
	var w := _world()
	var net := _net(w)
	net._rebuilt(_rastered(net), false)
	net._step(0.0)
	_trench(w, 12, Vector3(-40, 0, -60))
	net.rebuild()
	check(net._to_make.is_empty(), "nothing is left to make")
	var fresh := _net(w)
	fresh.rebuild()
	eq(_shown(net), _shown(fresh), "everything dug by then is drawn")
	net.free()
	fresh.free()
	w.free()
