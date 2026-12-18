class_name AccountFile
extends RefCounted
## The saved sign-in's file (Online keeps the account in it): sealed with a
## key of this computer's, so the file copied elsewhere signs nobody in.


## Writes `cf` sealed, beside the old file and then moved over it, so a game
## closed mid-write can't leave half a file (and the player signed out).
static func write(path: String, cf: ConfigFile) -> void:
	var fresh := path + ".new"
	if cf.save_encrypted_pass(fresh, key()) != OK:
		return
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(fresh), ProjectSettings.globalize_path(path)) != OK:
		cf.save_encrypted_pass(path, key())
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fresh))


## The file: sealed, or as plain text as games before sealing kept it (it's
## sealed the next time it's written). null if there's none.
static func read(path: String) -> ConfigFile:
	var cf := ConfigFile.new()
	if sealed(path) and cf.load_encrypted_pass(path, key()) == OK:
		return cf
	cf = ConfigFile.new()
	if FileAccess.file_exists(path) and cf.load(path) == OK:
		return cf
	return null


## Whether a file was written sealed (Godot's encrypted files begin "GDEC"):
## opening a plain one as sealed is an engine error, not just a failure.
static func sealed(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() >= 4 and f.get_buffer(4) == "GDEC".to_ascii_buffer()


## What the file is sealed with: this computer's id, so it's no use on
## another one. A browser has no such id (asking for one is an engine error,
## which the game would report on every sign-in), and its storage is the
## site's own anyway, so there the seal is a fixed one.
static func key() -> String:
	if OS.has_feature("web"):
		return "frontline-account:web"
	return "frontline-account:" + OS.get_unique_id()
