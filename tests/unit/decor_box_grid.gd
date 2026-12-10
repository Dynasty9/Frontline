extends UnitTest
## Decor's paving boxes are made on the CPU (Decor.box_grid) instead of read
## back from a BoxMesh: the same points, normals, tangents, UVs and indices.
func test_box_grid_matches_godots_box_mesh() -> void:
	var decor: GDScript = load("res://scripts/game/structures/decor.gd")
	for size: Vector3 in [Vector3(1, 0.15, 1), Vector3(3.7, 0.2, 11.3), Vector3(0.3, 0.12, 25.0)]:
		for sw: int in [0, 2, 5]:
			for sd: int in [0, 3, 12]:
				var box := BoxMesh.new()
				box.size = size
				box.subdivide_width = sw
				box.subdivide_depth = sd
				var want := box.get_mesh_arrays()
				var got: Array = decor.box_grid(size, sw, sd)
				for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TANGENT, Mesh.ARRAY_INDEX]:
					var a: Variant = want[k]
					var b: Variant = got[k]
					assert(a.size() == b.size(), "array %d of %s %d %d: %d against %d" % [k, size, sw, sd, a.size(), b.size()])
					for i: int in a.size():
						var off := 0.0
						if a[i] is Vector3 or a[i] is Vector2:
							off = (a[i] - b[i]).length()
						else:
							off = absf(float(a[i]) - float(b[i]))
						assert(off < 1e-4, "array %d of %s %d %d differs at %d: %s against %s" % [k, size, sw, sd, i, a[i], b[i]])


## A street lamp's glowing lens is laid into the chunk's glow from the CPU's
## copy of the box: the same triangles SurfaceTool.append_from made of the
## BoxMesh (which read the box back from the renderer).
func test_lens_glow_matches_append_from() -> void:
	var decor := Decor.new()
	decor._glow = SurfaceTool.new()
	decor._glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var want := SurfaceTool.new()
	want.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := Node3D.new()
	h.position = Vector3(3, 0.5, -2)
	h.rotation.y = 0.7
	for lens: Array in [[Vector3(0.3, 0.12, 0.3), Vector3(0, 4.5, 0.6)], [Vector3(0.5, 0.1, 0.2), Vector3(0.2, 6.0, -0.4)]]:
		decor._lens(h, lens[0], lens[1])
		want.append_from(Res.box(lens[0]), 0, h.transform * Transform3D(Basis.IDENTITY, lens[1]))
	var a: Array = decor._glow.commit().surface_get_arrays(0)
	var b: Array = want.commit().surface_get_arrays(0)
	var ta := _triangles(a)
	var tb := _triangles(b)
	assert(ta.size() == tb.size(), "%d corners against %d" % [ta.size(), tb.size()])
	for i in ta.size():
		assert((ta[i][0] - tb[i][0]).length() < 1e-4 and (ta[i][1] - tb[i][1]).length() < 1e-3, "corner %d: %s against %s" % [i, ta[i], tb[i]])
	h.free()
	decor.free()


## [point, normal] of every corner of every triangle, in order.
static func _triangles(arrays: Array) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var out := []
	var index: Variant = arrays[Mesh.ARRAY_INDEX]
	if index == null:
		for i in points.size():
			out.append([points[i], normals[i]])
	else:
		for i: int in index:
			out.append([points[i], normals[i]])
	return out


## Decor's merged meshes made a step at a time are made on a worker thread
## (Mats.MeshJob) where the renderer has a thread of its own: the same meshes,
## shadow proxy and all, as made on the main thread.
func test_merged_meshes_made_on_a_worker_match() -> void:
	var was_async := Mats.async_meshes
	var was_bench := Mats.bench
	Mats.bench = true
	var made: Array = []
	for async: bool in [false, true]:
		Mats.async_meshes = async
		var bake := Mats.Bake.new()
		var box: Mesh = Res.box(Vector3(2, 1, 3))
		bake.part(box, Mats.get_mat("concrete"), Transform3D(Basis(), Vector3(1, 0, 0)), Color(0.5, 0.4, 0.3))
		bake.part(box, Mats.get_mat("brick"), Transform3D(Basis(), Vector3(0, 2, 0)), Color(0.7, 0.2, 0.2))
		bake.part(box, Mats.get_mat("brick"), Transform3D(Basis(), Vector3(4, 0, 1)))
		var root := Node3D.new()
		var steps: Array[Callable] = bake.commit_steps(root)
		Mats.steps_block = true
		for step: Callable in steps:
			var done: Variant = step.call()
			assert(not (done is bool) or done, "a step held with steps_block set")
		Mats.steps_block = false
		var got: Array = []
		for child in root.get_children():
			var mi := child as MeshInstance3D
			got.append([mi.name if mi.has_meta(&"shadow_proxy") else &"", mi.cast_shadow, mi.material_override, int(mi.mesh.get_meta(&"bench_h", 0)), mi.mesh.get_surface_count()])
		made.append(got)
		root.free()
	Mats.async_meshes = was_async
	Mats.bench = was_bench
	assert(made[0].size() == 3, "two materials and a shadow proxy, got %d" % made[0].size())
	assert(made[0] == made[1], "worker-made meshes differ: %s against %s" % [made[1], made[0]])
