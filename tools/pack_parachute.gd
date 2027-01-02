extends SceneTree
## Packs tools/parachute_heap.py's canopy for the game: the silk, with lighter
## versions for further off, its cords, and the picture of its gores.
##
##   godot --headless --path . --script tools/pack_parachute.gd -- SOURCE_DIR

const TO := "res://assets/gear/parachute/"


func _initialize() -> void:
	var source := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO))
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(source.path_join("parachute.glb"), state) != OK:
		push_error("nothing read")
		quit(1)
		return
	for node: GLTFNode in state.get_nodes():
		if node.mesh < 0:
			continue
		var arrays := (state.get_meshes()[node.mesh] as GLTFMesh).mesh.get_surface_arrays(0)
		var levels := ImporterMesh.new()
		levels.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		if node.original_name != "cords":  # (widened as they shrink from view: a cord with a side gone would show as dots)
			levels.generate_lods(60.0, 25.0, [])
		print("%s: %d triangles, %d lighter versions" % [node.original_name, (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, levels.get_surface_lod_count(0)])
		ResourceSaver.save(levels.get_mesh(), TO + node.original_name + ".res", ResourceSaver.FLAG_COMPRESS)
	Image.load_from_file(source.path_join("parachute.png")).save_jpg(TO + "gores.jpg", 0.85)
	quit()
