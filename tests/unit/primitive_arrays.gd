extends UnitTest
## Spheres and tori merged into a model are worked out in script from a unit
## shape read back once (MeshArrays._sphere_arrays, _torus_arrays), not each read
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
		_same(MeshArrays._sphere_arrays(s), s.surface_get_arrays(0), "sphere %s" % r)
	for d: Array in [[0.03, 0.05, 8, 6], [0.4, 0.25, 12, 4], [1.0, 3.0, 16, 8]]:
		var t := TorusMesh.new()
		t.inner_radius = d[0]
		t.outer_radius = d[1]
		t.rings = d[2]
		t.ring_segments = d[3]
		_same(MeshArrays._torus_arrays(t), t.surface_get_arrays(0), "torus %s" % str(d))


func test_prisms_match_the_renderers() -> void:
	for d: Array in [[Vector3(0.32, 0.06, 0.012), 0.5, 0, 0], [Vector3(10.4, 3.39, 0.25), 0.5, 0, 0], [Vector3(4.26, 1.02, 0.25), 0.2, 1, 2]]:
		var p := PrismMesh.new()
		p.size = d[0]
		p.left_to_right = d[1]
		p.subdivide_width = d[2]
		p.subdivide_depth = d[3]
		var a := MeshArrays._prism_arrays(p)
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


## Every primitive's arrays worked out on the CPU (MeshArrays.stored_arrays: no
## read-back, no wait on the render thread) are what the renderer gives back.
func test_primitives_worked_out_here_match_the_renderers() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.3, 1.2, 2.0)
	var flipped := BoxMesh.new()
	flipped.flip_faces = true
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 9
	cyl.top_radius = 0.2
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.rings = 2
	var dome := SphereMesh.new()
	dome.radius = 0.3
	dome.height = 0.3
	dome.is_hemisphere = true
	dome.radial_segments = 10
	dome.rings = 3
	var prism := PrismMesh.new()
	prism.size = Vector3(1, 2, 3)
	prism.left_to_right = 0.2
	var torus := TorusMesh.new()
	torus.rings = 12
	var shapes: Array[PrimitiveMesh] = [box, flipped, cyl, cone, dome, SphereMesh.new(), prism, torus, QuadMesh.new(), CapsuleMesh.new(), PlaneMesh.new()]
	for m: PrimitiveMesh in shapes:
		var want := m.surface_get_arrays(0)
		var got := MeshArrays.stored_arrays(m)
		var what := "%s %s" % [m.get_class(), m.get_instance_id()]
		for a in Mesh.ARRAY_MAX:
			check((want[a] == null) == (got[a] == null), "%s: array %d there in one only" % [what, a])
			if want[a] == null or got[a] == null:
				continue
			var w: Array = Array(want[a])
			var g: Array = Array(got[a])
			eq(g.size(), w.size(), "%s: array %d's size" % [what, a])
			var worst := 0.0
			for i in mini(w.size(), g.size()):
				var d: float = (w[i] - g[i]).length() if (w[i] is Vector3 or w[i] is Vector2) else absf(float(w[i]) - float(g[i]))
				worst = maxf(worst, d)
			check(worst < 1e-6, "%s: array %d off by %f" % [what, a, worst])
