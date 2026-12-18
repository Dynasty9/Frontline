extends Node
## The game's own data folder: settings, the sign-in, key bindings, replays,
## screenshots and battle records.
##
## A release keeps them in a folder named Frontline (project.godot's custom
## user folder: %APPDATA%\Frontline, ~/Library/Application Support/Frontline,
## ~/.local/share/Frontline). Games before it kept them in Godot's shared
## folder (…/Godot/app_userdata/Frontline), which every copy of the game run
## from source shares too, so a test run on a player's computer read, spent and
## could sign out the player's real sign-in. The first time a release starts
## with an empty folder of its own, it brings everything worth keeping over
## from the old one: small files are copied, folders moved. A copy run from
## source (an editor build) still uses the old folder, so tests and tools
## find their files where they always have.
##
## It runs as the first autoload, in _init, before anything else opens a file.

## Left in the new folder once it's been filled from the old one, so a player
## who later clears their settings doesn't get the old ones back.
const MARKER := ".from-godot-folder"
## What isn't worth bringing over: logs, caches the engine rebuilds, the
## helper servers' scratch files, half-finished update downloads, test output.
const SKIP := ["logs", "shader_cache", "vulkan", "local_servers", "objectdb_snapshots", "perf.png", "perf_report.txt"]


func _init() -> void:
	if OS.has_feature("web"):
		return
	var now := OS.get_user_data_dir()
	var before := old_folder()
	if before != now:
		move_in(before, now)


## Where games before this one kept their data: Godot's shared folder.
static func old_folder() -> String:
	var godot := "godot" if OS.get_name() in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"] else "Godot"
	return OS.get_data_dir().path_join(godot).path_join("app_userdata").path_join(String(ProjectSettings.get_setting("application/config/name", "Frontline")))


## Brings `from`'s files into `to`, once: only when `to` has no settings of its
## own yet and hasn't been filled before. True when it moved anything.
static func move_in(from: String, to: String) -> bool:
	if not DirAccess.dir_exists_absolute(from) or FileAccess.file_exists(to.path_join(MARKER)) or FileAccess.file_exists(to.path_join("settings.cfg")):
		return false
	DirAccess.make_dir_recursive_absolute(to)
	var d := DirAccess.open(from)
	if d == null:
		return false
	d.include_hidden = true
	var moved := false
	for f: String in d.get_files():
		if f in SKIP or (f.begins_with("update") and f.ends_with(".zip")) or f.ends_with(".new") or FileAccess.file_exists(to.path_join(f)):
			continue
		# copied, not moved: an older game (or one run from source) still finds them
		moved = DirAccess.copy_absolute(from.path_join(f), to.path_join(f)) == OK or moved
	for sub: String in d.get_directories():
		if sub in SKIP or d.is_link(sub) or DirAccess.dir_exists_absolute(to.path_join(sub)):
			continue
		# folders (replays above all) can be large: moved in one rename when
		# they can be, else copied file by file
		if DirAccess.rename_absolute(from.path_join(sub), to.path_join(sub)) == OK or _copy_tree(from.path_join(sub), to.path_join(sub)):
			moved = true
	var mark := FileAccess.open(to.path_join(MARKER), FileAccess.WRITE)
	if mark != null:
		mark.store_line(from)
		mark.close()
	return moved


static func _copy_tree(from: String, to: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(to) != OK:
		return false
	var d := DirAccess.open(from)
	if d == null:
		return false
	var ok := true
	for f: String in d.get_files():
		ok = DirAccess.copy_absolute(from.path_join(f), to.path_join(f)) == OK and ok
	for sub: String in d.get_directories():
		if not d.is_link(sub):
			ok = _copy_tree(from.path_join(sub), to.path_join(sub)) and ok
	return ok
