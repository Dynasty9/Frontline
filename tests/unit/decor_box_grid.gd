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


## A block whose fences come to hundreds of thousands of corners is made as
## several meshes, each small enough for its step (Mats.STEP_CAP), and its
## shadow too: the same triangles in the same order, on a worker or not, and
## each part's lighter versions still its own.
func test_big_merged_meshes_are_cut_small() -> void:
	var was_async := Mats.async_meshes
	# a thin rail (it goes from the far levels) and a part that's always drawn,
	# each of some 10,000 corners, in turn
	var rail := _dense_box(Vector3(2.0, 0.04, 0.04))
	var block := _dense_box(Vector3(2.0, 3.0, 3.0))
	for async: bool in [false, true]:
		Mats.async_meshes = async
		var bake := Mats.Bake.new()
		for i: int in 20:
			bake.part(rail if i % 2 == 0 else block, Mats.get_mat("brick"), Transform3D(Basis(), Vector3(i * 3, 0, 0)), Color(0.1 + i * 0.04, 0.4, 0.3))
		bake.part(Res.box(Vector3(2, 1, 3)), Mats.get_mat("concrete"), Transform3D(Basis(), Vector3(0, 0, 9)))
		var want: Array = bake.groups.values().duplicate()
		var corners := 0
		for g: Dictionary in want:
			corners += (g.v as PackedVector3Array).size()
		assert((want[0].v as PackedVector3Array).size() > Mats.STEP_CAP * 2, "the test's block is big enough to cut")
		var root := Node3D.new()
		var steps: Array[Callable] = bake.commit_steps(root)
		Mats.steps_block = true
		for step: Callable in steps:
			step.call()
		Mats.steps_block = false
		var seen := PackedVector3Array()
		var colours := PackedColorArray()
		var shadow := PackedVector3Array()
		var lighter := 0
		for child in root.get_children():
			var mi := child as MeshInstance3D
			var arrays := mi.mesh.surface_get_arrays(0)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			assert(v.size() <= Mats.STEP_CAP and v.size() % 3 == 0, "a mesh of %d corners" % v.size())
			if mi.has_meta(&"shadow_proxy"):
				shadow.append_array(v)
				continue
			seen.append_array(v)
			colours.append_array(arrays[Mesh.ARRAY_COLOR])
			for part: Array in (mi.mesh.get_meta(&"lod_parts", {}) as Dictionary).get(0, []):
				assert(int(part[0]) >= 0 and int(part[0]) + int(part[1]) <= v.size(), "a part's lighter versions lie in its own mesh")
				lighter += 1
		var all := PackedVector3Array()
		for g: Dictionary in want:
			all.append_array(g.v)
		assert(seen.size() == corners and seen == all, "the same corners in the same order")
		assert(shadow == all, "the shadow has them all too")
		assert(colours.size() == corners, "each with its colour")
		assert(lighter == _lod_parts(want), "%d parts with lighter versions, not %d" % [lighter, _lod_parts(want)])
		root.free()
	Mats.async_meshes = was_async


## A part with lighter versions is never cut through, even one over the cap.
func test_cuts_keep_parts_whole() -> void:
	var v := PackedVector3Array()
	v.resize(300)
	var chain := [[0.1, PackedInt32Array()]]
	assert(Mats._cut_ends({"v": v}, 300) == PackedInt32Array([300]), "nothing to cut")
	assert(Mats._cut_ends({"v": v}, 100) == PackedInt32Array([99, 198, 297, 300]), "whole triangles")
	var g := {"v": v, "lod": [[30, 30, chain, 1.0], [90, 60, chain, 1.0], [150, 120, chain, 1.0]]}
	assert(Mats._cut_ends(g, 100) == PackedInt32Array([90, 150, 270, 300]), "between the parts: %s" % Mats._cut_ends(g, 100))


static func _dense_box(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = 20
	box.subdivide_height = 18
	box.subdivide_depth = 18
	return box


static func _lod_parts(groups: Array) -> int:
	var n := 0
	for g: Dictionary in groups:
		n += (g.get("lod", []) as Array).size()
	return n


## A vehicle surface needs UVs, ordinary concrete does not. Putting them in
## one mesh must keep the same surface arrays as a mesh per material.
func test_merged_surfaces_keep_their_own_uv_layout() -> void:
	var separate := []
	for single: bool in [false, true]:
		var bake := Mats.Bake.new(single)
		var box := Res.box(Vector3(2, 1, 3))
		for kind: String in [VehicleMaterials.key("paint", "marine"), "concrete"]:
			bake.part(box, Mats.get_mat(kind), Transform3D.IDENTITY, Color.CORAL, false)
		var root := Node3D.new()
		bake.commit(root)
		var surfaces := []
		for child: MeshInstance3D in root.get_children():
			for i in child.mesh.get_surface_count():
				surfaces.append(child.mesh.surface_get_arrays(i))
		root.free()
		eq(surfaces.size(), 2, "one surface per material")
		if single:
			check(surfaces == separate, "both layouts keep the same triangles, normals, colours and UVs")
		else:
			separate = surfaces
			check(surfaces[0][Mesh.ARRAY_TEX_UV] != null, "paint carries UVs")
			check(surfaces[1][Mesh.ARRAY_TEX_UV] == null, "concrete has none")


## Without a worker thread (the Mac, the browser) a step of decor's merged
## meshes that has taken a while gathering its arrays, or sharing its corners,
## stops there (false) and carries on at its next call: one frame's work split
## over up to three, the same meshes in the end.
func test_merged_meshes_without_a_worker_are_made_over_a_few_calls() -> void:
	var was_async := Mats.async_meshes
	var was_bench := Mats.bench
	Mats.bench = true
	var was_split := Mats.split_after_us
	Mats.async_meshes = false
	Mats.split_after_us = 0  # (every one hands back, however quick)
	var made: Array = []
	for blocking: bool in [true, false]:
		var bake := Mats.Bake.new()
		var box: Mesh = Res.box(Vector3(2, 1, 3))
		bake.part(box, Mats.get_mat("concrete"), Transform3D(Basis(), Vector3(1, 0, 0)), Color(0.5, 0.4, 0.3))
		bake.part(box, Mats.get_mat("brick"), Transform3D(Basis(), Vector3(0, 2, 0)), Color(0.7, 0.2, 0.2))
		var root := Node3D.new()
		var steps: Array[Callable] = bake.commit_steps(root)
		Mats.steps_block = blocking
		for step: Callable in steps:
			var before := root.get_child_count()
			var done: Variant = step.call()
			if not blocking:
				assert(done is bool and not done, "a step made its mesh in the call that gathered it")
				assert(root.get_child_count() == before, "a mesh went in before its last call")
				done = step.call()
				assert(done is bool and not done, "a step made its mesh in the call that shared its corners")
				assert(root.get_child_count() == before, "a mesh went in before its last call")
				done = step.call()
			assert(done is bool and done, "a step wasn't done at its last call")
		Mats.steps_block = false
		var got: Array = []
		for child in root.get_children():
			var mi := child as MeshInstance3D
			got.append([mi.name if mi.has_meta(&"shadow_proxy") else &"", mi.cast_shadow, mi.material_override, int(mi.mesh.get_meta(&"bench_h", 0)), mi.mesh.get_surface_count()])
		made.append(got)
		root.free()
	Mats.async_meshes = was_async
	Mats.split_after_us = was_split
	Mats.bench = was_bench
	assert(made[0].size() == 3, "two materials and a shadow proxy, got %d" % made[0].size())
	assert(made[0] == made[1], "meshes made over a few calls differ: %s against %s" % [made[1], made[0]])
