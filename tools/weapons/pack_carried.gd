extends SceneTree
## Makes a gun modelled by tools/weapons into the one everybody else sees its
## owner carry (BakedParts): the same shape cut down to what shows across a
## street, with lighter versions for further off.
##
##   godot --headless --path . --script tools/weapons/pack_carried.gd -- SOURCE_DIR NAME BORE

const PARTS: Array[String] = ["body", "bolt", "pump", "slide", "magazine"]
const MOST := 1800  # triangles, close to


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(args[0].path_join(args[1] + ".glb"), state) != OK:
		push_error("%s: nothing read" % args[1])
		quit(1)
		return
	# (its bore 2 cm over the grip, as the other guns he may carry have it)
	var drop := Vector3(0.0, 0.02 - float(args[2]), 0.0)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var index := PackedInt32Array()
	for node: GLTFNode in state.get_nodes():
		if node.mesh < 0 or String(node.original_name) not in PARTS:
			continue
		var arrays := (state.get_meshes()[node.mesh] as GLTFMesh).mesh.get_surface_arrays(0)
		var first := v.size()
		for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			v.append(p + drop)
		n.append_array(arrays[Mesh.ARRAY_NORMAL])
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			index.append(first + i)
	var whole := []
	whole.resize(Mesh.ARRAY_MAX)
	whole[Mesh.ARRAY_VERTEX] = v
	whole[Mesh.ARRAY_NORMAL] = n
	whole[Mesh.ARRAY_INDEX] = index
	var levels := ImporterMesh.new()
	levels.add_surface(Mesh.PRIMITIVE_TRIANGLES, whole)
	levels.generate_lods(60.0, 25.0, [])
	var full := PackedInt32Array()
	var lighter: Array = []
	for i in levels.get_surface_lod_count(0):
		var these := levels.get_surface_lod_indices(0, i)
		if these.size() > MOST * 3:
			continue
		if full.is_empty():
			full = these
		else:
			lighter.append([levels.get_surface_lod_size(0, i), these])
	# (only the corners the kept triangles use)
	var known := {}
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	for level: PackedInt32Array in [full] + lighter.map(func(l: Array) -> PackedInt32Array: return l[1]):
		for i in level:
			if not known.has(i):
				known[i] = corners.size()
				corners.append(v[i])
				normals.append(n[i])
	var again := func(level: PackedInt32Array) -> PackedInt32Array:
		var out := PackedInt32Array()
		for i in level:
			out.append(known[i])
		return out
	for l: Array in lighter:
		l[1] = again.call(l[1])
	var baked := Resource.new()
	baked.resource_name = args[1]
	baked.set_meta(&"parts", {"metal": {"v": corners, "n": normals, "i": again.call(full), "lods": lighter}})
	var saved := ResourceSaver.save(baked, "res://assets/arms/%s.res" % args[1], ResourceSaver.FLAG_COMPRESS)
	print("%s: %d triangles, then %s, %s" % [args[1], full.size() / 3, lighter.map(func(l: Array) -> int: return (l[1] as PackedInt32Array).size() / 3), "saved" if saved == OK else "NOT SAVED"])
	quit()
