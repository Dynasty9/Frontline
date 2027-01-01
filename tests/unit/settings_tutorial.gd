extends "res://tests/lib/settings_test.gd"
## Whether the tutorial has been offered, as the settings remember it: never
## (a fresh install: offer it), skipped or started (don't again), finished.
## Returning players are spared both the tutorial and the skirmish adviser
## if their settings predate those features.


func test_fresh_install_has_not_been_offered_it() -> void:
	eq(int(_read("none.cfg").v.tutorial), SettingsScript.TUTORIAL_NEW, "no settings file: never offered")


func test_settings_from_before_the_tutorial_count_as_skipped() -> void:
	_write("old.cfg", {"preset": "high", "shadows": 2})
	eq(int(_read("old.cfg").v.tutorial), SettingsScript.TUTORIAL_SEEN, "an existing player isn't interrupted")


func test_adviser_is_for_new_players_unless_explicitly_chosen() -> void:
	eq(_read("none.cfg").v.adviser, true, "new commanders get advice")
	eq(_saved_settings({"preset": "high"}).adviser, false, "returning players are left alone")
	for enabled in [false, true]:
		eq(_saved_settings({"adviser": enabled}).adviser, enabled, "respect the saved preference")


func test_what_was_saved_is_kept() -> void:
	_write("done.cfg", {"preset": "high", "tutorial": SettingsScript.TUTORIAL_DONE})
	eq(int(_read("done.cfg").v.tutorial), SettingsScript.TUTORIAL_DONE, "finished stays finished")
	_write("new.cfg", {"preset": "high", "tutorial": SettingsScript.TUTORIAL_NEW})
	eq(int(_read("new.cfg").v.tutorial), SettingsScript.TUTORIAL_NEW, "and a first launch that was closed before answering is offered it again")


func test_offered_only_on_a_plain_first_launch() -> void:
	check(SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_NEW, false, false), "a first launch to the menu")
	check(not SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_SEEN, false, false), "not once it's been answered")
	check(not SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_DONE, false, false), "nor once it's been played")
	check(not SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_NEW, true, false), "never on a launch that's a test")
	check(not SettingsScript.offer_tutorial(SettingsScript.TUTORIAL_NEW, false, true), "nor with no screen to show it on")


## (and one more setting that came from a saved file: High's antialiasing)
func test_a_saved_high_takes_fsr_2() -> void:
	for aa: int in [5, 6]:
		var file := "high_%d.cfg" % aa
		_write(file, {"preset": "high", "aa": aa, "upscaler": 1, "cfg_version": 3})
		var s := _read(file)
		eq(int(s.v.aa), int(SettingsScript.PRESETS.high.aa), "a High saved with AA %d takes High's antialiasing" % aa)
		eq(int(s.v.upscaler), int(SettingsScript.PRESETS.high.upscaler), "and its FSR 2 (AA %d)" % aa)
	_write("high_v1.cfg", {"preset": "high", "aa": 5, "upscaler": 1})
	eq(int(_read("high_v1.cfg").v.upscaler), 2, "a High from before v2 ends on FSR 2 as well")
	_write("custom_msaa.cfg", {"preset": "custom", "aa": 6, "upscaler": 1, "cfg_version": 3})
	eq(int(_read("custom_msaa.cfg").v.aa), 6, "a custom setup keeps the MSAA it chose")
	eq(int(_read("custom_msaa.cfg").v.upscaler), 1, "and its upscaler")
	_write("high_v4.cfg", {"preset": "high", "aa": 5, "upscaler": 1, "cfg_version": 4})
	eq(int(_read("high_v4.cfg").v.aa), 5, "a setup saved since is left alone")


## (and Ultra's and Cinematic's texture filtering, 16x to 8x)
func test_a_saved_cinematic_filters_8x() -> void:
	for p: String in ["ultra", "cinematic"]:
		_write("%s_v4.cfg" % p, {"preset": p, "aniso": 4, "cfg_version": 4})
		eq(int(_read("%s_v4.cfg" % p).v.aniso), 3, "%s saved at 16x takes 8x" % p)
	_write("custom_16x.cfg", {"preset": "custom", "aniso": 4, "cfg_version": 4})
	eq(int(_read("custom_16x.cfg").v.aniso), 4, "a custom setup keeps its 16x")
	_write("cinematic_v5.cfg", {"preset": "cinematic", "aniso": 4, "cfg_version": 5})
	eq(int(_read("cinematic_v5.cfg").v.aniso), 4, "a setup saved since is left alone")
	for p: String in ["ultra", "cinematic"]:
		_write("%s_v5.cfg" % p, {"preset": p, "ao_q": 3, "cfg_version": 5})
		eq(int(_read("%s_v5.cfg" % p).v.ao_q), 2, "%s saved with ultra occlusion takes high" % p)
	_write("custom_ao.cfg", {"preset": "custom", "ao_q": 3, "cfg_version": 5})
	eq(int(_read("custom_ao.cfg").v.ao_q), 3, "a custom setup keeps its ultra occlusion")
	_write("cinematic_v6.cfg", {"preset": "cinematic", "ao_q": 3, "cfg_version": 6})
	eq(int(_read("cinematic_v6.cfg").v.ao_q), 3, "a setup saved since is left alone")
