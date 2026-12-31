extends SceneTree
## Makes a rifle modelled by tools/weapons (its glTF and pictures) into what the
## first-person view loads: a mesh for each part that moves, and its pictures.
##
##   godot --headless --path . --script tools/weapons/pack_rifle.gd -- SOURCE_DIR NAME

const LooseRounds := preload("res://tools/weapons/loose_rounds.gd")
const TO := "res://assets/arms/first_person/%s/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var source := args[0]
	var rifle := args[1]
	var folder := TO % rifle
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(source.path_join(rifle + ".glb"), state) != OK:
		push_error("%s: nothing read" % rifle)
		quit(1)
		return
	var total := 0
	for node: GLTFNode in state.get_nodes():
		if node.mesh < 0:
			continue
		var arrays := (state.get_meshes()[node.mesh] as GLTFMesh).mesh.get_surface_arrays(0)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.resource_name = "%s %s" % [rifle, node.original_name]
		var saved := ResourceSaver.save(mesh, folder + node.original_name + ".res", ResourceSaver.FLAG_COMPRESS)
		if String(node.original_name).begins_with("mag") and rifle != "pistol":
			LooseRounds.apart(mesh, folder + node.original_name)
		var triangles := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		total += triangles
		print("%s: %d triangles, %s, saved %d" % [node.original_name, triangles, mesh.get_aabb(), saved])
	print("%d triangles in all" % total)
	for picture: String in ["colour", "surface", "normal"]:
		var made := Image.load_from_file(source.path_join("%s_%s.png" % [rifle, picture]))
		if made != null:
			made.save_jpg(folder + picture + ".jpg", 0.94 if picture == "normal" else 0.9)
	quit()
