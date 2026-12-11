extends UnitTest
## Whether the tutorial has been offered, as the settings remember it: never
## (a fresh install: offer it), skipped or started (don't again), finished.
## Someone who was playing before there was a tutorial is never interrupted.

const SettingsScript := preload("res://scripts/autoload/settings.gd")

var _dir := ""
var _made: Array = []


func before_each() -> void:
	super()
	_dir = OS.get_temp_dir().path_join("frontline_unit_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)


func after_each() -> void:
	for s in _made:
		s.free()
	_made = []
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	DirAccess.remove_absolute(_dir)
	super()


## Settings as a fresh copy of the game would read them from `file` (not the
## game's own: nothing here touches the player's).
func _read(file: String) -> Node:
	var s: Node = SettingsScript.new()
	s.no_save = true
	_made.append(s)
	s._load(_dir.path_join(file))
	return s


func _write(file: String, values: Dictionary) -> void:
	var cf := ConfigFile.new()
	cf.set_value("main", "preset", "high")
	for k in values:
		cf.set_value("main", k, values[k])
	cf.save(_dir.path_join(file))


func test_fresh_install_has_not_been_offered_it() -> void:
	eq(int(_read("none.cfg").v.tutorial), SettingsScript.TUTORIAL_NEW, "no settings file: never offered")


func test_settings_from_before_the_tutorial_count_as_skipped() -> void:
	_write("old.cfg", {"shadows": 2})
	eq(int(_read("old.cfg").v.tutorial), SettingsScript.TUTORIAL_SEEN, "an existing player isn't interrupted")


func test_what_was_saved_is_kept() -> void:
	_write("done.cfg", {"tutorial": SettingsScript.TUTORIAL_DONE})
	eq(int(_read("done.cfg").v.tutorial), SettingsScript.TUTORIAL_DONE, "finished stays finished")
	_write("new.cfg", {"tutorial": SettingsScript.TUTORIAL_NEW})
	eq(int(_read("new.cfg").v.tutorial), SettingsScript.TUTORIAL_NEW, "and a first launch that was closed before answering is offered it again")


func test_offered_only_on_a_plain_first_launch() -> void:
	check(SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_NEW, false, false), "a first launch to the menu")
	check(not SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_SEEN, false, false), "not once it's been answered")
	check(not SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_DONE, false, false), "nor once it's been played")
	check(not SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_NEW, true, false), "never on a launch that's a test")
	check(not SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_NEW, false, true), "nor with no screen to show it on")


## (and one more setting that came from a saved file: High's antialiasing)
func test_a_saved_high_drops_msaa_under_smaa() -> void:
	_write("high_msaa.cfg", {"aa": 6})
	eq(int(_read("high_msaa.cfg").v.aa), int(SettingsScript.PRESETS.high.aa), "a High saved with MSAA 2x + SMAA takes High's SMAA only")
	var cf := ConfigFile.new()
	cf.set_value("main", "preset", "custom")
	cf.set_value("main", "aa", 6)
	cf.save(_dir.path_join("custom_msaa.cfg"))
	eq(int(_read("custom_msaa.cfg").v.aa), 6, "a custom setup keeps the MSAA it chose")
