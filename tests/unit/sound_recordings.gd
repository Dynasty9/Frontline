extends UnitTest
## The recorded effects (assets/audio/sfx): every file belongs to a sound the
## game knows, the beds loop and nothing else does, and a shell's whistle lasts
## as long as the time it's given before the shell lands.

const LOOPS := ["drone", "rotor", "prop", "jet_engine", "falling_air", "wind", "rain", "fire", "rpg_burn"]


func _recorded() -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(Sfx.RECORDED_DIR):
		if f.ends_with(".wav.import"):
			out.append(f.trim_suffix(".wav.import"))
	return out


func test_every_recording_is_a_sound_the_game_plays() -> void:
	var names: Array[String] = []
	for r: Array in Sfx._recipes():
		names.append(String(r[0]))
	var recorded := _recorded()
	check(not recorded.is_empty(), "there are recordings")
	for n in recorded:
		check(names.has(n), "%s is one of Sfx's sounds" % n)


func test_only_the_beds_loop() -> void:
	for n in _recorded():
		var w := load(Sfx.RECORDED_DIR + n + ".wav") as AudioStreamWAV
		check(w != null and w.get_length() > 0.0, "%s loads" % n)
		if w != null:
			eq(w.loop_mode, AudioStreamWAV.LOOP_FORWARD if LOOPS.has(n) else AudioStreamWAV.LOOP_DISABLED, "%s's loop" % n)


func test_a_whistle_lasts_until_the_shell_lands() -> void:
	for pair: Array in [["whistle", 1.4], ["arty_whistle", 2.0]]:
		var w := load(Sfx.RECORDED_DIR + String(pair[0]) + ".wav") as AudioStreamWAV
		check(absf(w.get_length() - float(pair[1])) < 0.02, "%s lasts %.1f s (%.2f)" % [pair[0], pair[1], w.get_length()])
