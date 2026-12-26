extends SceneTree
## Packs what bake_scans.py made of a set (SET.glb, the objects on their shared
## picture) into the parts BakedParts loads, each object a part of its own with
## where it lies on the picture and lighter versions added.
##   godot --headless --path . --script tools/generated/pack_scans.gd -- BAKED_DIR SET ...


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for made: String in args.slice(1):
		_pack(args[0].path_join(made + ".glb"), "res://assets/scans/%s.res" % made)
	quit()


func _pack(from: String, to: String) -> void:
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	if doc.append_from_file(from, state) != OK:
		push_error("%s: nothing read" % from)
		return
	var scene := doc.generate_scene(state)
	var parts := {}
	for piece: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := (piece as MeshInstance3D).mesh
		var arrays := mesh.surface_get_arrays(0)
		var light := ImporterMesh.new()
		light.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		light.generate_lods(60.0, 25.0, [])
		var lods := []
		var line := ""
		for li in light.get_surface_lod_count(0):
			lods.append([light.get_surface_lod_size(0, li), light.get_surface_lod_indices(0, li)])
			line += "/%d" % (light.get_surface_lod_indices(0, li).size() / 3)
		parts[String(piece.name)] = {"v": arrays[Mesh.ARRAY_VERTEX], "n": arrays[Mesh.ARRAY_NORMAL],
			"uv": arrays[Mesh.ARRAY_TEX_UV], "i": arrays[Mesh.ARRAY_INDEX], "lods": lods}
		print("%s %d%s %s" % [piece.name, (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, line, mesh.get_aabb()])
	scene.free()
	var baked := Resource.new()
	baked.set_meta(&"parts", parts)
	ResourceSaver.save(baked, to, ResourceSaver.FLAG_COMPRESS)
