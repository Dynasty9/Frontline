extends UnitTest
## A release's own data folder is filled once from Godot's shared folder that
## games before it used (scripts/autoload/data_folder.gd): settings, sign-in,
## key bindings and replays come over; logs, caches and test output don't.

const DataFolderScript := preload("res://scripts/autoload/data_folder.gd")

var _root := ""


func before_each() -> void:
	super()
	_root = OS.get_temp_dir().path_join("frontline_data_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_root.path_join("old/replays"))
	DirAccess.make_dir_recursive_absolute(_root.path_join("old/shader_cache"))
	DirAccess.make_dir_recursive_absolute(_root.path_join("old/logs"))
	for f: String in ["settings.cfg", "account.cfg", "keybinds.cfg", "update-42.zip", "replays/one.flr", "shader_cache/x.bin", "logs/godot.log"]:
		_put(_root.path_join("old").path_join(f), f)


func after_each() -> void:
	_remove(_root)
	super()


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _remove(path: String) -> void:
	for f: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d: String in DirAccess.get_directories_at(path):
		_remove(path.path_join(d))
	DirAccess.remove_absolute(path)


func test_the_old_folders_files_come_over_once() -> void:
	var old := _root.path_join("old")
	var now := _root.path_join("new")
	check(DataFolderScript.move_in(old, now), "A release with no folder of its own must fill it from the old one")
	for f: String in ["settings.cfg", "account.cfg", "keybinds.cfg", "replays/one.flr"]:
		check(FileAccess.file_exists(now.path_join(f)), "%s must come over" % f)
	for f: String in ["update-42.zip", "shader_cache/x.bin", "logs/godot.log"]:
		check(not FileAccess.file_exists(now.path_join(f)), "%s must be left behind" % f)
	check(FileAccess.file_exists(old.path_join("account.cfg")), "Small files are copied, so a copy run from source still has them")
	# a player who clears their settings later doesn't get the old ones back
	DirAccess.remove_absolute(now.path_join("settings.cfg"))
	_put(old.path_join("settings.cfg"), "changed")
	check(not DataFolderScript.move_in(old, now), "It must happen only once")
	check(not FileAccess.file_exists(now.path_join("settings.cfg")), "Settings cleared since must stay cleared")


func test_a_folder_already_in_use_is_left_alone() -> void:
	var old := _root.path_join("old")
	var now := _root.path_join("new")
	DirAccess.make_dir_recursive_absolute(now)
	_put(now.path_join("settings.cfg"), "mine")
	check(not DataFolderScript.move_in(old, now), "A folder with settings of its own must not be filled")
	eq(FileAccess.get_file_as_string(now.path_join("settings.cfg")), "mine", "Its settings must stay as they are")


func test_the_old_folder_is_godots_shared_one() -> void:
	check(DataFolderScript.old_folder().contains("app_userdata"), "The old folder is Godot's app_userdata")
	check(DataFolderScript.old_folder().ends_with("Frontline"), "named after the game")
