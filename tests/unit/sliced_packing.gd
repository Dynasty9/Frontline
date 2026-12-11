extends UnitTest
## A big merged mesh built in slices (SlicedBuild) is packed for the renderer
## with the main thread let go (Mats.pack): its slice ends there, the main
## thread's frame goes on, and the next slice picks the work up again with
## the mesh made as it would have been at once.


func _big_arrays() -> Array:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	for i in Mats.PACK_APART * 3:
		vs.append(Vector3(i % 97, (i * 7) % 13, i / 97) * 0.1)
		ns.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = ns
	return arrays


func test_a_big_mesh_is_packed_with_the_main_thread_let_go() -> void:
	if not SlicedBuild.allowed():
		return  # (the renderer on the main thread: no slicing; unit-sliced.test.mjs runs this)
	var was := Mats.async_meshes
	Mats.async_meshes = true
	var am := ArrayMesh.new()
	var phases: Array[String] = []
	var work := func() -> void:
		phases.append("before")
		Mats.pack(am, _big_arrays(), {})
		phases.append("packed")
	var job := SlicedBuild.new(work)
	# (a slice long enough for all the work: it hands back at the packing all the same)
	var first := job.slice(5_000_000)
	var slices := 1
	while not job.slice(5_000_000):
		slices += 1
	Mats.async_meshes = was
	check(not first, "the slice packing a big mesh handed back before it was done")
	eq(phases, ["before", "packed"], "the work's steps")
	eq(am.get_surface_count(), 1, "the packed mesh's surfaces")
	eq(am.surface_get_array_len(0), Mats.PACK_APART * 3, "its corners")
	check(slices >= 1, "a further slice took the work up again")


func test_a_small_mesh_is_packed_in_the_slice() -> void:
	if not SlicedBuild.allowed():
		return
	var was := Mats.async_meshes
	Mats.async_meshes = true
	var am := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var job := SlicedBuild.new(func() -> void: Mats.pack(am, arrays, {}))
	var done := job.slice(5_000_000)
	Mats.async_meshes = was
	check(done, "a small mesh's packing finished in its slice")
	eq(am.get_surface_count(), 1, "the packed mesh's surfaces")
