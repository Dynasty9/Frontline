extends UnitTest
## The voices (Speech): a written line finds its recording by its own words,
## with grid squares, bearings and ranges put in from the voice's own.


func test_the_usual_shouts_are_voiced_on_both_sides() -> void:
	var lines := 0
	var silent := PackedStringArray()
	for moment: String in ["MOVE", "ENGAGE", "HOLD", "RELOAD", "FRAG", "GRENADE", "COVERING", "INCOMING", "PINNED", "HIT"]:
		var table: Array = Barks.new().get(moment)
		for text: String in table:
			for team in Speech.ARMIES.size():
				lines += 1
				if Speech.voice_for(team, 0, text) == "":
					silent.append("%s: %s" % [Speech.ARMIES[team], text])
	check(silent.size() < lines / 20, "Nearly every usual shout must be voiced; silent: %s" % ", ".join(silent))


func test_a_leader_running_an_attack_is_heard() -> void:
	# (written where they're said rather than in Barks: squad_brain.gd, attack_plan.gd)
	for text: String in ["Shift fire! Shift fire!", "Base of fire set!", "Assault! Go, go, go!", "Fall back! Covering fire!",
			"Alpha, base of fire! Bravo on me, we flank left!", "Objective secure! Consolidate!"]:
		for team in Speech.ARMIES.size():
			check(Speech.voice_for(team, 0, text) != "", "%s has no voice for: %s" % [Speech.ARMIES[team], text])


func test_an_order_is_answered_with_its_own_grid_square() -> void:
	for team in Speech.ARMIES.size():
		for who in Speech.VOICES_EACH:
			var voice := Speech.voice_for(team, who, "Moving to B3, out.")
			check(voice != "", "Every army must be able to answer a move order")
			var lines: Dictionary = Speech._index[voice]
			var said := Speech.pieces_of(voice, "Moving to B3, out.")
			eq(said[1], lines["#GB"][0], "The square's letter must be the voice's own")
			eq(said[2], lines["#G3"][0], "...and its number")


func test_a_contact_is_called_with_its_bearing_and_range() -> void:
	for bearing: String in ["North", "South East", "north-west"]:
		for text: String in ["Contact! %s, 125 metres!" % bearing, "Shots from the %s, 50 metres!" % bearing.to_lower()]:
			for team in Speech.ARMIES.size():
				check(Speech.voice_for(team, 1, text) != "", "%s has no voice for: %s" % [Speech.ARMIES[team], text])


func test_a_man_keeps_his_own_voice() -> void:
	for who in 8:
		eq(Speech.voice_for(0, who, "Moving!"), "coalition_%d" % (who % Speech.VOICES_EACH + 1), "Same man, same voice")


func test_a_line_with_no_recording_is_only_text() -> void:
	eq(Speech.voice_for(0, 3, "Miller is hit!"), "", "A name isn't recorded")
	eq(Speech.voice_for(-1, 3, "Moving!"), "", "Nor does a neutral man have an army's voice")
	eq(Speech.voice_for(0, 3, "Moving to D8 and E9, out."), "", "Nor a line nobody has read")


func test_every_recording_is_inside_its_file() -> void:
	for voice: String in Speech._index:
		var bank: AudioStream = load(Speech.FOLDER + voice + ".ogg")
		check(bank != null, "%s has no recordings" % voice)
		var length := bank.get_length()
		for text: String in Speech._index[voice]:
			for piece: Variant in Speech._index[voice][text]:
				if piece is Array:
					check(float(piece[1]) > 0.0 and float(piece[0]) + float(piece[1]) <= length + 0.05, "%s: %s" % [voice, text])


func test_every_mission_is_briefed_aloud() -> void:
	for mission: Dictionary in MissionList.playable():
		# (the famous battles' briefings are only text so far)
		if mission.has("battle"):
			continue
		var read := false
		for voice: String in Speech._index:
			read = read or (Speech._index[voice] as Dictionary).has("=" + String(mission.key))
		check(read, "No voice reads the briefing of %s" % mission.key)


func test_the_battle_makes_way_for_the_radio() -> void:
	Speech._make_way(1.0, true)
	eq(Speech._guns.volume_db, Speech.GUNS_UNDER_RADIO, "The guns must drop while a squad answers")
	Speech._make_way(1.0, false)
	eq(Speech._guns.volume_db, 0.0, "...and come back when it's done")
