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


## Cylinders and cones are made here (MeshArrays.cylinder_made) rather than
## asked of the renderer, which waits for the graphics card: on a Mac that
## was most of a 20-28 ms frame for each new shape street furniture used.
## They must be what the engine's CylinderMesh makes, packed as it packs them.
func test_cylinders_made_here_match_the_engines() -> void:
	var shapes := 0
	for segs: int in [3, 4, 5, 6, 7, 8, 10, 12, 16, 20, 32]:
		for rings: int in [0, 1, 2]:
			for caps: Array in [[true, true, false], [true, false, false], [false, true, false], [false, false, false], [false, true, true], [true, true, true]]:
				for r: Array in [[1.0, 1.0, 1.0], [0.0, 0.27, 1.4], [0.3, 0.5, 2.0], [0.5, 0.0, 0.7]]:
					var cm := CylinderMesh.new()
					cm.flip_faces = caps[2]
					cm.top_radius = r[0]
					cm.bottom_radius = r[1]
					cm.height = r[2]
					cm.radial_segments = segs
					cm.rings = rings
					cm.cap_top = caps[0]
					cm.cap_bottom = caps[1]
					var what := "%d sides, %d rings, caps %s, %s" % [segs, rings, caps, r]
					var want := cm.get_mesh_arrays()
					var got := MeshArrays.cylinder_made(cm)
					shapes += 1
					for a: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
						var w: Variant = want[a]
						var g: Variant = got[a]
						check(w.size() == g.size(), "%s: array %d has %d, not %d" % [what, a, g.size(), w.size()])
						if w.size() != g.size():
							continue
						var worst := 0.0
						for i in w.size():
							var d: float = (w[i] - g[i]).length() if (w[i] is Vector3 or w[i] is Vector2) else absf(float(w[i]) - float(g[i]))
							worst = maxf(worst, d)
						check(worst < 1e-6, "%s: array %d off by %f" % [what, a, worst])
	check(shapes == 792, "every shape tried")
	var second_uvs := CylinderMesh.new()
	second_uvs.add_uv2 = true
	check(MeshArrays.cylinder_made(second_uvs).is_empty(), "a second UV set: left to the renderer")


## Spheres too (MeshArrays.sphere_made): whole and hemispheres.
func test_spheres_made_here_match_the_engines() -> void:
	for segs: int in [3, 4, 6, 8, 10, 12, 14, 16, 32]:
		for rings: int in [1, 2, 4, 5, 8]:
			for shape: Array in [[1.0, 2.0, false, false], [1.0, 1.0, true, false], [0.0485, 0.0485, true, false], [0.3, 0.9, false, false], [0.5, 1.0, false, true]]:
				var sm := SphereMesh.new()
				sm.radius = shape[0]
				sm.height = shape[1]
				sm.is_hemisphere = shape[2]
				sm.flip_faces = shape[3]
				sm.radial_segments = segs
				sm.rings = rings
				_same_as_engines(sm.get_mesh_arrays(), MeshArrays.sphere_made(sm), "sphere %d sides, %d rings, %s" % [segs, rings, shape])


func test_tori_made_here_match_the_engines() -> void:
	for segs: int in [3, 4, 6, 8, 12, 16, 32]:
		for rings: int in [3, 4, 8, 12, 16, 32, 64]:
			for shape: Array in [[1.0, 2.0, false], [0.5, 0.6, false], [2.0, 1.0, false], [0.03, 0.045, true], [0.25, 0.3, false]]:
				var tm := TorusMesh.new()
				tm.inner_radius = shape[0]
				tm.outer_radius = shape[1]
				tm.flip_faces = shape[2]
				tm.ring_segments = segs
				tm.rings = rings
				_same_as_engines(tm.get_mesh_arrays(), MeshArrays.torus_made(tm), "torus %d sides, %d rings, %s" % [segs, rings, shape])
	var even := TorusMesh.new()
	even.inner_radius = 1.0
	even.outer_radius = 1.0
	check(MeshArrays.torus_made(even).is_empty(), "equal radii are left to the engine")


func _same_as_engines(want: Array, got: Array, what: String) -> void:
	check(not got.is_empty(), "%s: made" % what)
	if got.is_empty():
		return
	for a: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		var w: Variant = want[a]
		var g: Variant = got[a]
		check(w.size() == g.size(), "%s: array %d has %d, not %d" % [what, a, g.size(), w.size()])
		if w.size() != g.size():
			continue
		var worst := 0.0
		for i in w.size():
			var d: float = (w[i] - g[i]).length() if (w[i] is Vector3 or w[i] is Vector2) else absf(float(w[i]) - float(g[i]))
			worst = maxf(worst, d)
		check(worst < 1e-6, "%s: array %d off by %f" % [what, a, worst])
