extends UnitTest
## The lump every thrown clod, chip and splinter is drawn from (GunFx).


func test_a_thrown_lump_is_a_closed_shape_inside_its_box_with_faces_out() -> void:
	var mesh := GunFx._shard_mesh()
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if points.size() != 60:
		fail("The lump has %d corners, not twenty faces' worth" % points.size())
		return
	var edges := {}
	for t in range(0, points.size(), 3):
		var mid := (points[t] + points[t + 1] + points[t + 2]) / 3.0
		if normals[t].dot(mid) <= 0.0:
			fail("A face of the lump is lit from inside")
			return
		for e in 3:
			var a := points[t + e]
			var b := points[t + (e + 1) % 3]
			if absf(a.x) > 0.5001 or absf(a.y) > 0.5001 or absf(a.z) > 0.5001:
				fail("The lump reaches outside the box its size is given as")
				return
			var key := [a, b] if a < b else [b, a]
			edges[key] = int(edges.get(key, 0)) + 1
	for key in edges:
		if int(edges[key]) != 2:
			fail("The lump has a hole in it")
			return


func fail(message: String) -> void:
	push_error(message)
