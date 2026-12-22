extends UnitTest
## Read settings on a fresh instance, away from the running game's preferences.
## Keep temporary files and instances alive until the test finishes, even when
## an assertion interrupts it.

const SettingsScript := preload("res://scripts/autoload/settings.gd")

var _was_no_save := false
var _dir := ""
var _made: Array[Node] = []


func before_each() -> void:
	super()
	_was_no_save = Settings.no_save
	Settings.no_save = true
	_dir = OS.get_temp_dir().path_join("frontline_settings_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	eq(DirAccess.make_dir_recursive_absolute(_dir), OK, "Create the settings test directory")


func after_each() -> void:
	Settings.no_save = _was_no_save
	for s in _made:
		s.free()
	_made.clear()
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	DirAccess.remove_absolute(_dir)
	super()


func _fresh_settings() -> Node:
	var s: Node = SettingsScript.new()
	s.no_save = true
	_made.append(s)
	return s


func _read(file: String, initial := {}) -> Node:
	var s := _fresh_settings()
	s.v.merge(initial, true)
	s._load(_dir.path_join(file))
	return s


func _write(file: String, values: Dictionary) -> void:
	var cf := ConfigFile.new()
	for key: String in values:
		cf.set_value("main", key, values[key])
	eq(cf.save(_dir.path_join(file)), OK, "Write the test settings")


## For migrations, start from the specified values before loading an older file.
func _saved_settings(values: Dictionary, initial := {}) -> Dictionary:
	_write("saved.cfg", values)
	return _read("saved.cfg", initial).v
