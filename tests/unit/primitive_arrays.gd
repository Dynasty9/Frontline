extends UnitTest
## Spheres and tori merged into a model are worked out in script from a unit
## shape read back once (Mats._sphere_arrays, _torus_arrays), not each read
## back from the renderer: they must come out as the renderer gives them.


func _same(a: Array, b: Array, what: String) -> void:
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		var va: PackedVector3Array = a[slot]
		var vb: PackedVector3Array = b[slot]
		check(vb.size() > 0, "%s: the renderer gave array %d back" % [what, slot])
		eq(va.size(), vb.size(), "%s: corners (array %d)" % [what, slot])
		var worst := 0.0
		for i in mini(va.size(), vb.size()):
			worst = maxf(worst, va[i].distance_to(vb[i]))
		check(worst < 1e-5, "%s: array %d off by %f" % [what, slot, worst])
	eq(a[Mesh.ARRAY_INDEX], b[Mesh.ARRAY_INDEX], what + ": triangles")


func test_spheres_and_tori_match_the_renderers() -> void:
	for r: float in [0.0048, 0.04, 1.3]:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 8
		s.rings = 4
		_same(Mats._sphere_arrays(s), s.surface_get_arrays(0), "sphere %s" % r)
	for d: Array in [[0.03, 0.05, 8, 6], [0.4, 0.25, 12, 4], [1.0, 3.0, 16, 8]]:
		var t := TorusMesh.new()
		t.inner_radius = d[0]
		t.outer_radius = d[1]
		t.rings = d[2]
		t.ring_segments = d[3]
		_same(Mats._torus_arrays(t), t.surface_get_arrays(0), "torus %s" % str(d))


func test_prisms_match_the_renderers() -> void:
	for d: Array in [[Vector3(0.32, 0.06, 0.012), 0.5, 0, 0], [Vector3(10.4, 3.39, 0.25), 0.5, 0, 0], [Vector3(4.26, 1.02, 0.25), 0.2, 1, 2]]:
		var p := PrismMesh.new()
		p.size = d[0]
		p.left_to_right = d[1]
		p.subdivide_width = d[2]
		p.subdivide_depth = d[3]
		var a := Mats._prism_arrays(p)
		var b := p.surface_get_arrays(0)
		var what := "prism %s" % str(d)
		var va: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var vb: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
		eq(va.size(), vb.size(), what + ": corners")
		var worst := 0.0
		var worst_n := 0.0
		var na: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var nb: PackedVector3Array = b[Mesh.ARRAY_NORMAL]
		for i in mini(va.size(), vb.size()):
			worst = maxf(worst, va[i].distance_to(vb[i]))
			worst_n = maxf(worst_n, na[i].distance_to(nb[i]))
		check(worst < 1e-5, "%s: corners off by %f" % [what, worst])
		# (stored as the renderer packs them: within its 16-bit steps of the exact one)
		check(worst_n < 1e-3, "%s: normals off by %f" % [what, worst_n])
		eq(a[Mesh.ARRAY_INDEX], b[Mesh.ARRAY_INDEX], what + ": triangles")
