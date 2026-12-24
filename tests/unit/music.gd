extends UnitTest
## The soundtrack follows the fighting: quiet pieces, combat pieces while it's
## hot, a breather after a whole one, and silence when it's told to stop.


## A player of its own (a headless run leaves the game's own one switched off),
## stepped by hand.
func _music() -> Node:
	var m: Node = (load("res://scripts/autoload/music.gd") as GDScript).new()
	add_child(m)
	m.set_process(false)
	m.enabled = true
	m._battle_on = true
	return m


## Steps it `seconds` on, waiting for each piece to be read as it goes.
func _run(m: Node, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		m._step(0.25)
		while m._loading != "":
			await get_tree().process_frame
			m._step(0.0)
		t += 0.25


func test_every_piece_is_there_and_long_enough_to_fade() -> void:
	var m := _music()
	for mood: String in m.PIECES:
		for piece: String in m.PIECES[mood]:
			var s: AudioStream = load(m._path(piece))
			check(s != null and s.get_length() > m.TAIL * 2.0, "%s loads and has a length" % piece)
	m.free()


func test_battle_music_follows_the_fighting() -> void:
	var m := _music()
	m.play_cue("battle")
	await _run(m, 5.0)
	eq(m._mood, "calm", "a battle opens quietly")
	m.heat = 1.0
	await _run(m, 5.0)
	eq(m._mood, "combat", "a fight brings the combat music in")
	m.heat = 0.35
	await _run(m, 40.0)
	eq(m._mood, "combat", "a slackening fight keeps it")
	m.heat = 0.0
	await _run(m, 20.0)
	eq(m._mood, "calm", "it goes when the fight is over")
	m.free()


func test_a_long_fight_gets_a_breather() -> void:
	var m := _music()
	m.play_cue("battle")
	m.heat = 1.0
	await _run(m, 5.0)
	var first: String = m._piece
	await _run(m, m._left + 1.0)
	eq(m._mood, "calm", "after a whole combat piece it eases off, however hot it is")
	await _run(m, m.BREATHER + 2.0)
	eq(m._mood, "combat", "and comes back")
	check(m._piece != first, "with the other piece (%s, then %s)" % [first, m._piece])
	m.free()


func test_quiet_pieces_leave_a_rest_between_them() -> void:
	var m := _music()
	m.play_cue("battle")
	await _run(m, 1.0)
	await _run(m, m._left + 5.0)
	eq(m._piece, "", "silence after a quiet piece")
	check(not m._decks[0].player.playing and not m._decks[1].player.playing, "and nothing still sounding")
	await _run(m, m.CALM_REST.y + m.TAIL)
	eq(m._mood, "calm", "then another")
	check(m._piece != "", "is playing")
	m.free()


func test_endings_play_once_and_the_setting_silences_a_battle() -> void:
	var m := _music()
	m.play_cue("battle")
	await _run(m, 1.0)
	m.sting("victory")
	await _run(m, 1.0)
	eq(m._piece, "victory", "the ending takes over")
	await _run(m, 60.0)
	eq(m._cue, "", "and is played once")
	eq(m._piece, "", "with nothing after it")
	m._battle_on = false
	m.play_cue("battle")
	m.heat = 1.0
	await _run(m, 10.0)
	eq(m._piece, "", "no music in battle with the setting off")
	m.free()
