extends SceneTree
## Writes the website's asset packs: one .pck per heavy texture folder, holding
## each texture as the project has it imported, under its own path. The
## browser build that goes beside them carries the same textures shrunk to
## thumbnails (.github/scripts/viewer_build.py), so it starts on its own, and a
## page that needs the real ones fetches the pack first (InfantryAssets mounts
## whatever arrived over the thumbnails). "data:" before the folders (joined
## with "+") packs their JSON tables instead, which the browser build then
## leaves out: Sea Battles' ships, which the game fetches when it needs them
## (SeaDownload).
##
##   godot --headless --path . -s tools/web_packs.gd -- OUT_DIR name=folder name=data:folder+folder ...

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
		var trimmed := PackedStringArray()
		if pair[1].begins_with("data:"):
			for folder: String in pair[1].trim_prefix("data:").split("+"):
				for source in _files("res://" + folder, ".json"):
					failed = failed or packer.add_file(source, source) != OK
					count += 1
			pair[1] = ""
		for source in _files("res://" + pair[1], ".import") if pair[1] else PackedStringArray():
			var config := ConfigFile.new()
			if config.load(source) != OK or String(config.get_value("remap", "importer", "")) != "texture":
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
		print("PACK %s files=%d" % [pair[0], count])
	quit()


func _files(dir: String, ending: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(ending):
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if dir.path_join(sub) == LEFT_OUT:
			continue
		found.append_array(_files(dir.path_join(sub), ending))
	return found
