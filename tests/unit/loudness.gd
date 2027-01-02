extends UnitTest
## The mix's window on loudness (Loudness): loud sounds push quiet ones down for
## a moment, the faintest give up their players, and a shot aimed at the player
## stands out.


func test_every_sound_it_lists_is_one_the_game_plays() -> void:
	var names: Array[String] = []
	for r: Array in Sfx._recipes():
		names.append(String(r[0]))
	for n: String in Loudness.BASE:
		check(names.has(n) or Sfx.RECORDINGS.has(n), "%s is one of Sfx's sounds" % n)


func test_a_shell_pushes_the_rifles_down_and_they_come_back() -> void:
	var l := Loudness.new()
	var rifle := Loudness.at_ear("rifle", -4.0, 60.0)
	l.heard(rifle)
	eq(l.gain(rifle), 0.0, "on its own it's as loud as ever")
	l.heard(Loudness.at_ear("big_boom", 4.0, 30.0))
	check(l.gain(rifle) < -6.0, "under a shell it sinks (%f dB)" % l.gain(rifle))
	check(l.gain(rifle) >= -Loudness.MOST, "but never out of hearing")
	for i in 90:
		l.tick(1.0 / 60.0)
	eq(l.gain(rifle), 0.0, "a second and a half later it's back")


func test_only_a_big_one_close_by_is_played_up() -> void:
	check(Loudness.lift(Loudness.at_ear("explosion", 2.0, 30.0)) > 3.0, "a shell at 30 m")
	eq(Loudness.lift(Loudness.at_ear("explosion", 2.0, 250.0)), 0.0, "not one far off")
	eq(Loudness.lift(Loudness.at_ear("rifle", -4.0, 10.0)), 0.0, "nor a rifle")


func test_what_nobody_could_hear_is_not_played() -> void:
	var l := Loudness.new()
	var step := Loudness.at_ear("step", -14.0, 1.6)
	check(not l.lost(step), "a step in a quiet field")
	l.heard(Loudness.at_ear("big_boom", 4.0, 20.0))
	check(l.lost(step), "not as a big shell bursts")


func test_the_faintest_sound_gives_up_its_player() -> void:
	var was := [Sfx._loud, Sfx._over]
	var later := Time.get_ticks_msec() + 60000
	Sfx._loud = PackedFloat32Array([120.0, 80.0, 100.0])
	Sfx._over = PackedInt64Array([later, later, later])
	eq(Sfx._free_player(90.0), 1, "the faintest, not the shell")
	eq(Sfx._free_player(70.0), -1, "and nothing for one fainter still")
	Sfx._over[2] = 0
	eq(Sfx._free_player(70.0), 2, "one that's done is free to any")
	Sfx._loud = was[0]
	Sfx._over = was[1]


func test_a_muzzle_that_points_at_him_stands_out() -> void:
	var ear := Vector3(0.0, 1.6, 0.0)
	var from := Vector3(0.0, 1.4, -80.0)
	eq(Fx.aimed_at(from, Vector3(0.5, 1.0, 5.0), ear), 1.0, "aimed at him")
	eq(Fx.aimed_at(from, Vector3(-60.0, 1.0, -40.0), ear), 0.0, "aimed at somebody else")
