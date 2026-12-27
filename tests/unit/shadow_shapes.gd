extends UnitTest
## A shadow proxy's shape (ShadowShapes): the same triangles from far fewer
## corners, thinned with distance, each piece of a block on its own.


## A box's triangles as a plain list, at `at`.
func box(size: Vector3, at: Vector3) -> PackedVector3Array:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.subdivide_width = 7
	mesh.subdivide_height = 7
	mesh.subdivide_depth = 7
	var out := PackedVector3Array()
	for corner in mesh.get_faces():
		out.append(corner + at)
	return out


func triangles(places: PackedVector3Array, indices: PackedInt32Array) -> Dictionary:
	var out := {}
	for t in range(0, indices.size(), 3):
		var corners := [places[indices[t]], places[indices[t + 1]], places[indices[t + 2]]]
		corners.sort()
		out[corners] = int(out.get(corners, 0)) + 1
	return out


func test_the_shape_is_kept_from_fewer_corners() -> void:
	var list := box(Vector3(6, 3, 6), Vector3.ZERO)
	var pieces: Array[PackedVector3Array] = [list]
	var shape := ShadowShapes.of(pieces)
	var places: PackedVector3Array = shape.arrays[Mesh.ARRAY_VERTEX]
	var every := PackedInt32Array(range(list.size()))
	eq(triangles(places, shape.arrays[Mesh.ARRAY_INDEX]), triangles(list, every), "the same triangles up close")
	check(places.size() * 4 < list.size(), "%d corners joined from %d" % [places.size(), list.size()])
	check(shape.arrays[Mesh.ARRAY_NORMAL] == null, "and no normals, which a shadow map doesn't read")


func test_flat_walls_thin_out_and_keep_their_outline() -> void:
	var pieces: Array[PackedVector3Array] = [box(Vector3(6, 3, 6), Vector3.ZERO)]
	var shape := ShadowShapes.of(pieces)
	var places: PackedVector3Array = shape.arrays[Mesh.ARRAY_VERTEX]
	check(not shape.lods.is_empty(), "a wall has levels of detail")
	var full: PackedInt32Array = shape.arrays[Mesh.ARRAY_INDEX]
	var nearest: float = shape.lods.keys().min()
	var level: PackedInt32Array = shape.lods[nearest]
	check(level.size() * 2 <= full.size() + 6, "the first draws half the triangles")
	var bounds := AABB(places[level[0]], Vector3.ZERO)
	for i in level:
		bounds = bounds.expand(places[i])
	check(bounds.is_equal_approx(AABB(Vector3(-3, -1.5, -3), Vector3(6, 3, 6))), "and still reaches every corner: %s" % bounds)


func test_no_triangle_spans_two_pieces() -> void:
	# (side by side, sharing a face's corners)
	var pieces: Array[PackedVector3Array] = [box(Vector3(4, 3, 4), Vector3.ZERO), PackedVector3Array(), box(Vector3(4, 3, 4), Vector3(4, 0, 0))]
	var shape := ShadowShapes.of(pieces)
	eq(shape.spans.size(), 3, "a span for each piece")
	eq(shape.spans[1].y, 0, "an empty piece has nothing")
	var lists: Array = shape.lods.values()
	check(not lists.is_empty(), "the block has levels")
	lists.append(shape.arrays[Mesh.ARRAY_INDEX])
	var split: int = shape.spans[2].x
	for indices: PackedInt32Array in lists:
		for t in range(0, indices.size(), 3):
			var first := indices[t] < split
			if (indices[t + 1] < split) != first or (indices[t + 2] < split) != first:
				check(false, "a triangle joins two pieces")
				return


func test_a_model_casts_its_shape_once_it_is_made() -> void:
	var list := box(Vector3(6, 3, 6), Vector3.ZERO)
	var normals := PackedVector3Array()
	normals.resize(list.size())
	normals.fill(Vector3.UP)
	var proxy := ShadowProxies.shadow_proxy_node(list, normals)
	add_child(proxy)
	var mesh := proxy.mesh as ArrayMesh
	eq(mesh.surface_get_array_len(0), list.size(), "cast from the plain list at first")
	for frame in 240:
		if mesh.surface_get_array_len(0) < list.size():
			break
		await get_tree().process_frame
	check(mesh.surface_get_array_len(0) * 4 < list.size(), "then from its shape, in the same mesh")
	eq(mesh.surface_get_array_index_len(0), list.size(), "with every triangle")
	proxy.queue_free()
