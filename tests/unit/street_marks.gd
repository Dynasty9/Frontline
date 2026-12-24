extends UnitTest
## The asphalt laid over the streets (junctions, their corners, crossings)
## carries where on the street it is in its UVs, for ploughed snow to lie on it
## as on the road round it (Decor.STREET_MARK, Mats "street_plough").
func test_a_junction_s_marks_say_its_arms_and_its_main_streets() -> void:
	var side := TownGen.ROAD_HW * 2.0 + 0.1
	var main := (TownGen.ROAD_HW + TownGen.PARK_LANE) * 2.0 + 0.1
	for arms: int in range(1, 16):
		for wide: int in 4:
			var size := Vector3(main if wide & 1 else side, arms + 0.02, main if wide & 2 else side)
			var middle := Decor._junction_mark(size)
			# (what the shader reads back, at the middle and out at the corners)
			for off: Vector2 in [Vector2.ZERO, Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z) * -0.5]:
				var band := ((middle + off + Vector2.ONE * 16.0) / Decor.STREET_BAND).floor()
				assert(int(band.x) - 1 == arms and int(band.y) - 1 == wide, "arms %d, wide %d read back as %s" % [arms, wide, band])
	# (a battle saved before the junctions said which: a crossroads)
	assert(Decor._junction_mark(Vector3(side, 0.02, side)).x == 16.0 * Decor.STREET_BAND)


func test_marked_paving_keeps_its_shape() -> void:
	var plain := MeshArrays.kept_mesh(Decor.box_grid(Vector3(4.0, 0.01, 2.0), 1, 1))
	var shape: PackedVector3Array = plain.get_meta(&"src")[Mesh.ARRAY_VERTEX].duplicate()
	var marked := Decor._marked(plain, func(v: Vector3) -> Vector2: return Decor._kerb_mark(1.2 - absf(v.z)))
	var arrays: Array = marked.get_meta(&"src")
	assert(arrays[Mesh.ARRAY_VERTEX] == shape)
	for i in shape.size():
		var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
		assert(absf(uv.y + Decor.STREET_MARK - (1.2 - absf(shape[i].z))) < 1e-4 and uv.y < -Decor.STREET_BAND)


## The shader's own numbers for the streets are the town's.
func test_the_shader_s_streets_are_the_town_s() -> void:
	var source: String = Mats.surface_source()
	for line: String in ["vec2(%s) + %s * vec2(" % [TownGen.ROAD_HW, TownGen.PARK_LANE], "length(half_size + %s - abs(p)) - %s" % [TownGen.CORNER_R, TownGen.CORNER_R],
			"length(mark + %.1f) - %s" % [Decor.STREET_MARK, TownGen.CORNER_R]]:
		assert(source.contains(line), "street_plough (surface_tail.gdshaderinc) is written for other streets: no %s" % line)


## A street block's paving is drawn as one mesh, which keeps the marks: left
## out of the merge, every junction read as the middle of a street and lost
## its wheel tracks and banks.
func test_merged_paving_keeps_its_marks() -> void:
	for kind: String in ["asphalt", "road_paint"]:
		var bake := Mats.Bake.new()
		var paved := MeshArrays.kept_mesh(Decor.box_grid(Vector3(4.0, 0.01, 2.0), 1, 1))
		var marked := Decor._marked(paved, func(v: Vector3) -> Vector2: return Decor._kerb_mark(1.2 - absf(v.z)))
		var plain := Res.triangles(PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK]), PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]))
		bake.part(plain, Mats.paving(kind), Transform3D.IDENTITY)
		bake.part(marked, Mats.paving(kind), Transform3D(Basis.IDENTITY, Vector3(7, 0, 0)))
		var groups: Array = bake.groups.values()
		assert(groups.size() == 1)
		var g: Dictionary = groups[0]
		assert(g.uv.size() == g.v.size(), "%s: %d marks for %d corners" % [kind, g.uv.size(), g.v.size()])
		for i: int in range(3, g.v.size()):
			assert(absf(g.uv[i].y + Decor.STREET_MARK - (1.2 - absf(g.v[i].z))) < 1e-3)
