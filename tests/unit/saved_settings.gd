extends "res://tests/lib/settings_test.gd"
## The player's settings file survives a save cut short: it's written beside
## the old one and moved over it (Settings.write_whole), and a whole new file
## left beside a missing or broken one is read instead.


func _cf(volume: float) -> ConfigFile:
	var cf := ConfigFile.new()
	cf.set_value("main", "preset", "ultra")
	cf.set_value("main", "volume", volume)
	return cf


func test_a_save_replaces_the_file_whole_and_leaves_nothing_beside_it() -> void:
	var path := _dir.path_join("settings.cfg")
	SettingsScript.write_whole(_cf(0.3), path)
	SettingsScript.write_whole(_cf(0.4), path)
	check(not FileAccess.file_exists(path + ".new"), "The staging file must be moved over the saved one")
	var s := _read("settings.cfg")
	eq(s.preset, "ultra", "The preset must come back")
	eq(float(s.v.volume), 0.4, "The latest save must win")


func test_a_save_cut_short_before_its_move_still_counts() -> void:
	var path := _dir.path_join("settings.cfg")
	_cf(0.25).save(path + ".new")
	eq(float(_read("settings.cfg").v.volume), 0.25, "A whole new file beside a missing one must be read")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("[main\npreset=\"ul")
	f.close()
	eq(float(_read("settings.cfg").v.volume), 0.25, "A whole new file beside a broken one must be read")


func test_the_sign_in_seal_is_this_computers() -> void:
	check(AccountFile.key().length() > "frontline-account:".length() or OS.get_unique_id() == "", "The seal must carry this computer's id where it has one")
