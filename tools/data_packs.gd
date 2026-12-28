extends SceneTree
## Packs folders of JSON tables for the browser, each as a pack of its own that
## the browser build then leaves out (.github/scripts/viewer_build.py): Sea
## Battles' ships, which the game fetches when it needs them (SeaDownload).
## The textures' packs are web_packs.gd's.
##
##   godot --headless --path . -s tools/data_packs.gd -- OUT_DIR name=folder+folder ...


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0])
	for i in range(1, args.size()):
		var pair := String(args[i]).split("=")
		var packer := PCKPacker.new()
		var failed := packer.pck_start(out.path_join(pair[0] + ".pck")) != OK
		var count := 0
		for folder: String in pair[1].split("+"):
			for table in _tables("res://" + folder):
				failed = failed or packer.add_file(table, table) != OK
				count += 1
		if failed or count == 0 or packer.flush() != OK:
			push_error("Could not write the %s pack" % pair[0])
			quit(1)
			return
		print("PACK %s tables=%d" % [pair[0], count])
	quit()


func _tables(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".json"):
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_tables(dir.path_join(sub)))
	return found
