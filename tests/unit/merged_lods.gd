extends UnitTest
## Merged meshes keep levels of detail made of their parts' own (MergeLods.LOD_LADDER):
## a scanned trunk's lighter versions, a crown thinned card by card, a kit
## part too thin to see dropped. Each level draws only corners of the merged
## mesh, lighter than the one before it, and survives being merged again.


## Every level's corners as [level count, indices are whole triangles in range
## and each level lighter than the last].
func _levels(mesh: ArrayMesh, si: int) -> Array:
	var d: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), si)
	var verts := int(d.get("vertex_count", 0))
	var wide := verts > 65536
	var last := int(d.get("index_count", 0))
	var ok := last == verts
	var lods: Array = d.get("lods", [])
	for l in lods:
		var data: PackedByteArray = l["index_data"]
		var n := data.size() / (4 if wide else 2)
		ok = ok and n % 3 == 0 and n < last
		for i in n:
			var j := data.decode_u32(i * 4) if wide else data.decode_u16(i * 2)
			if j >= verts:
				ok = false
				break
		last = n
	return [lods.size(), ok]


func test_a_merged_tree_has_levels_for_its_bark_and_crown() -> void:
	var kept := Mats.keep_flat
	Mats.keep_flat = true
	var tree: Node3D = TreeModels._tree_shape(0, false, false, 5)
	Mats.keep_flat = kept
	var surfaces := 0
	for c in tree.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.has_meta(&"shadow_proxy"):
			continue
		var levels := _levels(mi.mesh, 0)
		check(int(levels[0]) >= 2, "%s has levels of detail (%d)" % [mi.material_override.resource_name, levels[0]])
		check(bool(levels[1]), "its levels are whole triangles of its own corners, each lighter than the last")
		surfaces += 1
	check(surfaces >= 2, "the tree is bark and leaves")


func test_levels_survive_a_second_merge() -> void:
	var kept := Mats.keep_flat
	Mats.keep_flat = true
	var tree: Node3D = TreeModels._tree_shape(0, true, false, 7)
	var block := Node3D.new()
	for x: float in [0.0, 20.0]:
		for c in tree.get_children():
			var copy := c.duplicate() as Node3D
			copy.position = Vector3(x, 0, 0)
			block.add_child(copy)
	Mats.merge_static(block, [], true, true)
	Mats.keep_flat = kept
	var found := 0
	for c in block.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.is_queued_for_deletion() or mi.mesh == null or mi.has_meta(&"shadow_proxy"):
			continue
		var levels := _levels(mi.mesh, 0)
		if int(levels[0]) > 0:
			found += 1
			check(bool(levels[1]), "a remerged mesh's levels are whole triangles in range")
	check(found >= 2, "two trees merged into one mesh keep their levels (%d)" % found)
	block.free()


func test_a_thin_kit_part_goes_from_the_distant_levels() -> void:
	var bake := Mats.Bake.new()
	var trim := Res.box(Vector3(2, 0.05, 0.08))
	bake.part(Res.box(Vector3(4, 3, 4)), Mats.get_mat("plaster"), Transform3D.IDENTITY)
	bake.part(trim, Mats.get_mat("plaster"), Transform3D(Basis.IDENTITY, Vector3(0, 3.5, 0)))
	var root := Node3D.new()
	bake.commit(root)
	var mi: MeshInstance3D = null
	for c in root.get_children():
		if c is MeshInstance3D and not c.has_meta(&"shadow_proxy"):
			mi = c
	check(mi != null, "the parts merged")
	var d: Dictionary = RenderingServer.mesh_get_surface(mi.mesh.get_rid(), 0)
	var lods: Array = d.get("lods", [])
	check(lods.size() == 1, "one lighter level: the house without its trim (%d)" % lods.size())
	if lods.size() == 1:
		var trim_corners := (Mats._flat(trim, 0)[0] as PackedVector3Array).size()
		eq((lods[0]["index_data"] as PackedByteArray).size() / 2, int(d.get("index_count", 0)) - trim_corners, "the lighter level is the big box alone")
	root.free()


func test_a_part_thick_enough_is_never_dropped() -> void:
	eq(MergeLods.small_part(Res.box(Vector3(3, 3, 0.3)), Transform3D.IDENTITY, 36), null, "a wall 3 m high stays at every level")
	check(MergeLods.small_part(Res.box(Vector3(6, 0.1, 0.1)), Transform3D.IDENTITY, 36) != null, "a gutter goes once it's under half a pixel")


## An all-trim material group must disappear without an empty GPU index buffer.
func test_thin_only_surface_has_valid_empty_visual_level() -> void:
	var bake := Mats.Bake.new()
	bake.part(Res.box(Vector3(7.4, 0.08, 0.1)), Mats.get_mat("roof_tile"), Transform3D.IDENTITY)
	var holder := Node3D.new()
	bake.commit(holder)
	var checked := 0
	for child in holder.get_children():
		if not child is MeshInstance3D or child.has_meta(&"shadow_proxy"):
			continue
		var surface: Dictionary = RenderingServer.mesh_get_surface(child.mesh.get_rid(), 0)
		var lods: Array = surface.get("lods", [])
		check(not lods.is_empty(), "thin-only group keeps a valid far level instead of renderer rejection")
		for level in lods:
			var data: PackedByteArray = level.index_data
			check(data.size() == 6, "the vanished level is one degenerate 16-bit triangle")
			if data.size() == 6:
				eq(data.decode_u16(0), data.decode_u16(2), "same vertex")
				eq(data.decode_u16(2), data.decode_u16(4), "zero area")
		checked += 1
	check(checked > 0, "real emitted material surface")
	holder.free()


## A merged mesh with levels carries an index only for them (corner k drawn as
## corner k): read back for another merge, it comes back flat as it was made,
## its levels with it, without unpicking the index corner by corner.
func test_a_merged_mesh_with_levels_reads_back_flat() -> void:
	var kept := Mats.keep_flat
	Mats.keep_flat = true
	var bake := Mats.Bake.new()
	bake.part(Res.box(Vector3(4, 3, 4)), Mats.get_mat("plaster"), Transform3D.IDENTITY)
	bake.part(Res.box(Vector3(2, 0.05, 0.08)), Mats.get_mat("plaster"), Transform3D(Basis.IDENTITY, Vector3(0, 3.5, 0)))
	var root := Node3D.new()
	bake.commit(root)
	Mats.keep_flat = kept
	var mi: MeshInstance3D = null
	for c in root.get_children():
		if c is MeshInstance3D and not c.has_meta(&"shadow_proxy"):
			mi = c
	check(mi != null and mi.mesh.has_meta(&"flat") and mi.mesh.has_meta(&"lod_parts"), "the parts merged, kept flat, with levels")
	if mi == null or not mi.mesh.has_meta(&"flat"):
		root.free()
		return
	var made: PackedVector3Array = (mi.mesh.get_meta(&"flat") as Dictionary)[0][0]
	mi.mesh.remove_meta(&"flat")
	var back: Array = Mats._flat(mi.mesh, 0)
	var v: PackedVector3Array = back[0]
	eq(v.size(), made.size(), "every corner comes back, none unpicked twice")
	var same := v.size() == made.size()
	for k in mini(v.size(), made.size()):
		if not v[k].is_equal_approx(made[k]):
			same = false
			break
	check(same, "corner for corner as it was made")
	check(back[4] != null, "and its levels with it")
	root.free()


## A merged mesh's triangles share their corners (SharedCorners): the same
## triangles for it, its lighter versions' too, from a third of the corners.
func test_a_merged_meshs_triangles_share_their_corners() -> void:
	var box: Array = Mats._flat(BoxMesh.new(), 0)
	var v: PackedVector3Array = box[0]
	for shadow: bool in [false, true]:
		var arrays := MeshArrays.surface(v, box[1])
		var half := PackedInt32Array(range(18, 36))
		var lods := {0.3: half.duplicate()}
		SharedCorners.share(arrays, lods, shadow)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var used := {}
		for k in idx.size():
			used[idx[k]] = true
			check(v[idx[k]] == v[k] and (shadow or box[1][idx[k]] == box[1][k]), "corner %d is as it was" % k)
		eq(used.size(), 8 if shadow else 24, "a box has as many corners as it should")
		for k in half.size():
			check(v[lods[0.3][k]] == v[half[k]], "and its lighter version's corner %d" % k)
