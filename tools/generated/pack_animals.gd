extends SceneTree
## Packs what bake_animals.py made of each animal (NAME.glb: its body at each
## level of detail, and a stag's antlers) into the arrays PaintedBeasts loads,
## and what animals.json says of its joints into its shader's settings.
##   godot --headless --path . --script tools/generated/pack_animals.gd -- BAKED_DIR NAME ...


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for animal: String in args.slice(1):
		_pack(args[0].path_join(animal + ".glb"), "res://assets/animals/" + animal + ".res")
	quit()


func _pack(from: String, to: String) -> void:
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	if doc.append_from_file(from, state) != OK:
		push_error("%s: nothing read" % from)
		return
	var scene := doc.generate_scene(state)
	var levels := []
	for lv in 3:
		var all := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "joints": PackedVector2Array(), "i": PackedInt32Array()}
		for piece: Node in scene.find_children("*_%d" % lv, "MeshInstance3D", true, false):
			var arrays := (piece as MeshInstance3D).mesh.surface_get_arrays(0)
			var first := (all["v"] as PackedVector3Array).size()
			all["v"].append_array(arrays[Mesh.ARRAY_VERTEX])
			all["n"].append_array(arrays[Mesh.ARRAY_NORMAL])
			all["uv"].append_array(arrays[Mesh.ARRAY_TEX_UV])
			all["joints"].append_array(arrays[Mesh.ARRAY_TEX_UV2])
			for i: int in arrays[Mesh.ARRAY_INDEX]:
				all["i"].append(first + i)
		levels.append(all)
		print("%s %d: %d triangles, %d corners" % [to.get_file(), lv, (all["i"] as PackedInt32Array).size() / 3, (all["v"] as PackedVector3Array).size()])
	scene.free()
	var baked := Resource.new()
	baked.set_meta(&"levels", levels)
	baked.set_meta(&"joints", _joints(from.get_file().get_basename()))
	ResourceSaver.save(baked, to, ResourceSaver.FLAG_COMPRESS)


func _joints(animal: String) -> Dictionary:
	var told: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://tools/generated/animals.json")) as Dictionary)[animal]
	var out := {}
	if not told.has("hips"):
		for key: String in ["wave", "rough", "silver"]:
			if told.has(key):
				out[key] = told[key]
		return out
	for key: String in ["hips", "knees"]:
		var yz: Array = told[key]
		out[key] = Vector4(yz[0], yz[1], yz[2], yz[3])
	for key: String in ["neck", "poll", "tail"]:
		var yz: Array = told[key]
		out[key] = Vector2(yz[0], yz[1]) if not yz.is_empty() else Vector2.ZERO
	out["bends"] = Vector4(told["graze"], told["nod"], told["reach"], told["up"])
	return out
