extends SceneTree
## Writes the website's asset packs: one .pck per heavy texture folder, holding
## each texture as the project has it imported, under its own path. The
## browser build that goes beside them carries the same textures shrunk to
## thumbnails (.github/scripts/viewer_build.py), so it starts on its own, and a
## page that needs the real ones fetches the pack first (InfantryAssets mounts
## whatever arrived over the thumbnails). A folder of sounds goes the same way,
## with the .json that says where its lines are; those the game goes without.
##
##   godot --headless --path . -s tools/web_packs.gd -- OUT_DIR name=folder ...

## The cabs a player sits in: nobody does on the site (see viewer_build.py).
const LEFT_OUT := "res://assets/vehicles/cockpits"

## Shapes that go in their folder's pack, not in the browser build: only the
## character the site fetches wears them (see viewer_build.py).
const SHAPES: Array[String] = ["res://assets/gear/gear.res"]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0])
	for i in range(1, args.size()):
		var pair := String(args[i]).split("=")
		var packer := PCKPacker.new()
		var failed := packer.pck_start(out.path_join(pair[0] + ".pck")) != OK
		var count := 0
		var sounds := 0
		var trimmed := PackedStringArray()
		for source in _imports("res://" + pair[1]):
			var config := ConfigFile.new()
			if config.load(source) != OK:
				continue
			var importer := String(config.get_value("remap", "importer", ""))
			if importer == "oggvorbisstr":
				sounds += 1
			elif importer != "texture":
				continue
			# The .import says where the imported texture is; both go in, as an
			# export stores them: of a texture kept compressed on the graphics
			# card, only the desktop form the browser build carries.
			var remap_v := out.path_join("%s-%d.import" % [pair[0], count])
			var kept := PackedStringArray()
			for line in FileAccess.get_file_as_string(source).split("\n"):
				if not line.begins_with("path.etc2") and not line.begins_with("path.astc"):
					kept.append(line)
			var file := FileAccess.open(remap_v, FileAccess.WRITE)
			file.store_string("\n".join(kept))
			file.close()
			trimmed.append(remap_v)
			failed = failed or packer.add_file(source, remap_v) != OK
			for dest: String in config.get_value("deps", "dest_files", []):
				if not dest.contains(".etc2.") and not dest.contains(".astc."):
					failed = failed or packer.add_file(dest, dest) != OK
			count += 1
		if sounds > 0:
			for file in DirAccess.get_files_at("res://" + pair[1]):
				if file.ends_with(".json"):
					var index := "res://" + pair[1].path_join(file)
					failed = failed or packer.add_file(index, index) != OK
		for shape in SHAPES:
			if shape.get_base_dir() == "res://" + pair[1]:
				failed = failed or packer.add_file(shape, shape) != OK
		failed = failed or count == 0 or packer.flush() != OK
		for remap_v in trimmed:
			DirAccess.remove_absolute(remap_v)
		if failed:
			push_error("Could not write the %s pack" % pair[0])
			quit(1)
			return
		print("PACK %s textures=%d sounds=%d" % [pair[0], count - sounds, sounds])
	quit()


func _imports(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".import"):
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if dir.path_join(sub) == LEFT_OUT:
			continue
		found.append_array(_imports(dir.path_join(sub)))
	return found
