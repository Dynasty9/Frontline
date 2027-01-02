@tool
extends EditorPlugin
## Puts the shaders the engine needs before any script runs into the Mac
## export, where its shader baker would have put them. The rest come packed
## together and are unpacked by a script (scripts/autoload/compiled_shaders.gd),
## too late for these: without them a first start took 12 seconds longer.

var _export := FirstShaders.new()


func _enter_tree() -> void:
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)


class FirstShaders extends EditorExportPlugin:
	const FROM := "res://assets/compiled_shaders/first"
	const TO := "res://.godot/shader_cache"

	func _get_name() -> String:
		return "FirstShaders"

	func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		if features.has("macos"):
			print("First shaders: %d files added" % _add(""))

	func _add(folder: String) -> int:
		var added := 0
		for file in DirAccess.get_files_at(FROM.path_join(folder)):
			var to := folder.path_join(file)
			add_file(TO.path_join(to), FileAccess.get_file_as_bytes(FROM.path_join(to)), false)
			added += 1
		for sub in DirAccess.get_directories_at(FROM.path_join(folder)):
			added += _add(folder.path_join(sub))
		return added
