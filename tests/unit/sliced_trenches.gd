extends UnitTest
## Trenches are dug while the battle is on, and each spadeful changes the
## network's walls, banks, floor and boards. They're built a slice of time a
## frame (TrenchNet._job) and come out the same as built at once, the old ones
## shown until the new are whole. Run with Godot's render thread on (SLICED,
## lib/unit.mjs).


## A winding fire trench on sloping ground, its sections at different depths.
func _battlefield() -> World:
	var w := World.new()
	w.has_view = false
	w.loaded = true
	w.terrain = TerrainMap.new(w)
	var geology := w.terrain.landform
	geology.heights.resize(geology.n * geology.n)
	for z in geology.n:
		for x in geology.n:
			geology.heights[z * geology.n + x] = 12.0 + (x * Landform.STEP - geology.half) * 0.03 + sin(z * 0.2)
	var i := 0
	for bay: Array in TrenchNet.layout(Vector3(-16, 0, 4), Vector3(20, 0, 4)):
		var st := Structure.new()
		st.world = w
		st.skind = StructureKind.TRENCH
		st.eid = 30 + i
		st.team = 0
		st.position = bay[0]
		st.yaw = bay[1]
		st.size = Vector3(bay[2], 1.2, 1.5)
		st.max_hp = 100.0
		st.hp = 100.0
		st.built = i % 4 != 3
		st.progress = 0.5
		st._define_parts()
		w.structures.append(st)
		w._shash_add(st)
		i += 1
	return w


func _arrays(net: TrenchNet) -> Array:
	var out := []
	for mi: MeshInstance3D in [net.floor_mi, net.walls, net.berms, net.boards]:
		out.append(mi.mesh.surface_get_arrays(0) if mi.mesh is ArrayMesh else [])
	return out


func _leave(net: TrenchNet, w: World) -> void:
	net.free()
	for st: Structure in w.structures:
		st.free()
	w.structures.clear()
	w.free()


## Frames of the battle, till the network has nothing left to build. How many
## of them built a part of it.
func _play(net: TrenchNet) -> int:
	var slices := 0
	var until := Time.get_ticks_msec() + 20000
	while (net._dirty or net._raster != null or net._job != null) and Time.get_ticks_msec() < until:
		net._process(0.5)
		if net._job != null:
			slices += 1
		OS.delay_msec(1)
	return slices


func test_trenches_dug_in_battle_are_built_in_slices_and_come_out_the_same() -> void:
	if not SlicedBuild.allowed():
		return  # (the renderer on the main thread: no slicing; unit-sliced.test.mjs runs this)
	var w := _battlefield()
	var net := TrenchNet.new(w)
	add_child(net)
	check(_play(net) > 3, "the network is built over several frames")
	var whole := TrenchNet.new(w)
	add_child(whole)
	whole.rebuild()
	var built := _arrays(net)
	for part: Array in built:
		check(not part.is_empty(), "floor, walls, banks and boards are all there")
	check(built == _arrays(whole), "the same meshes as built at once")
	check(net.mask == whole.mask, "and the same hole in the ground")
	whole.free()
	_leave(net, w)


func test_the_trench_shown_stays_whole_while_its_next_stage_is_built() -> void:
	if not SlicedBuild.allowed():
		return
	var w := _battlefield()
	var net := TrenchNet.new(w)
	add_child(net)
	_play(net)
	var before := _arrays(net)
	var hole := net.img
	var dug: Structure = w.structures[3]
	dug.progress = 0.9
	net.mark_dirty()
	var until := Time.get_ticks_msec() + 20000
	while net._job == null and Time.get_ticks_msec() < until:
		net._process(0.5)
		OS.delay_msec(1)
	check(net._job != null, "the next stage is under way")
	net._process(0.02)
	check(_arrays(net) == before, "the last stage's meshes stand meanwhile")
	check(net.img == hole, "and its hole")
	# a section lost while the build goes on is still in it, whole: the next build leaves it out
	var gone: Structure = w.structures[0]
	w._shash_remove(gone)
	w.structures.erase(gone)
	gone.free()
	_play(net)
	var after := _arrays(net)
	check(after != before, "then the deeper trench takes over")
	net.mark_dirty()
	_play(net)
	check(_arrays(net)[0][Mesh.ARRAY_VERTEX].size() < after[0][Mesh.ARRAY_VERTEX].size(), "and the lost section is filled in by the next")
	_leave(net, w)


func test_leaving_the_battle_mid_build_leaves_nothing_running() -> void:
	if not SlicedBuild.allowed():
		return
	var w := _battlefield()
	var net := TrenchNet.new(w)
	add_child(net)
	var until := Time.get_ticks_msec() + 20000
	while net._job == null and Time.get_ticks_msec() < until:
		net._process(0.5)
		OS.delay_msec(1)
	var job := net._job
	check(job != null and not job.finished, "a build is under way")
	_leave(net, w)
	check(job != null and job.finished, "it's finished off, not left waiting")
