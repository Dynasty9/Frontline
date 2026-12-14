extends UnitTest
## Who each man is (Personality): made the same from the same seed, spread
## across every temper and background, read off one consistent model, and
## every line table shaped as the lookup expects.


func test_a_man_is_the_same_man_from_the_same_seed() -> void:
	for eid: int in [1, 7, 400, 12345]:
		eq(Personality.roll(3, eid, 0), Personality.roll(3, eid, 0), "eid %d" % eid)
	check(Personality.roll(3, 5, 0) != Personality.roll(4, 5, 0), "another battle, another man")
	check(Personality.roll(3, 5, 0) != Personality.NONE, "never the no-personality value")


func test_every_temper_and_background_turns_up_and_agrees_with_where_he_is_from() -> void:
	for team in 2:
		var tempers := [0, 0, 0, 0, 0, 0]
		var bgs := [0, 0, 0, 0, 0, 0]
		var nerve := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		for eid in 3000:
			var p := Personality.roll(11, eid, team)
			var bg := Personality.bg_of(p)
			bgs[bg] += 1
			nerve[bg] += Personality.axis(p, 0)
			tempers[Personality.temper_of(Personality.axis(p, 0), Personality.axis(p, 1), Personality.axis(p, 2), Personality.axis(p, 3))] += 1
		for i in 6:
			check(bgs[i] > 60, "side %d background %s turns up (%d)" % [team, Personality.BG_NAMES[team][i], bgs[i]])
			check(tempers[i] > 30, "side %d temper %s turns up (%d)" % [team, Personality.TEMPER_NAMES[i], tempers[i]])
		# most men are ordinary: steady is the commonest temper, and cold men are few
		check(tempers[Personality.STEADY] > tempers[Personality.COLD] * 3, "side %d steady %d vs cold %d" % [team, tempers[Personality.STEADY], tempers[Personality.COLD]])
		# a career soldier keeps his nerve better than a student
		check(nerve[Personality.CAREER] / bgs[Personality.CAREER] > nerve[Personality.SCHOOL] / bgs[Personality.SCHOOL] + 0.3, "side %d career nerve over student" % team)
		print("PERSONALITY side %d tempers %s backgrounds %s" % [team, str(tempers), str(bgs)])


func test_the_temper_is_read_off_the_inclinations() -> void:
	eq(Personality.temper_of(0.0, 0.0, -0.6, 0.0), Personality.COLD, "no heart: cold")
	eq(Personality.temper_of(-0.5, 0.0, 0.2, 0.0), Personality.NERVOUS, "no nerve: nervous")
	eq(Personality.temper_of(0.2, 0.5, 0.0, -0.3), Personality.RECKLESS, "all drive, no discipline: reckless")
	eq(Personality.temper_of(0.3, 0.4, 0.0, 0.3), Personality.BRAVE, "drive and nerve: brave")
	eq(Personality.temper_of(0.0, -0.4, 0.0, 0.0), Personality.CAUTIOUS, "no drive: cautious")
	eq(Personality.temper_of(0.1, 0.0, 0.1, 0.1), Personality.STEADY, "the rest: steady")
	check(Personality.hunter(Personality.FARM, 0.0, 0.0), "a farm boy hunts")
	check(not Personality.hunter(Personality.CITY, 0.0, 0.0), "a city kid doesn't")


func test_every_line_table_has_the_shape_the_lookup_reads() -> void:
	eq(Personality.LINES.size(), Personality.ROUT + 1, "a temper table for every spoken moment")
	eq(Personality.BG_LINES.size(), Personality.QUARRY_REBUKE + 1, "a background entry for every moment")
	for m in Personality.LINES.size():
		eq((Personality.LINES[m] as Array).size(), 6, "moment %d: six tempers" % m)
		for t in 6:
			check(not (Personality.LINES[m][t] as Array).is_empty(), "moment %d temper %d has lines" % [m, t])
	for m in Personality.BG_LINES.size():
		var e: Array = Personality.BG_LINES[m]
		if e.is_empty():
			continue
		eq(e.size(), 2, "moment %d: both sides" % m)
		for side in 2:
			eq((e[side] as Array).size(), 6, "moment %d side %d: six backgrounds" % [m, side])
			for b in 6:
				for t: Variant in e[side][b]:
					check(t is String, "moment %d side %d bg %d: a line" % [m, side, b])
	eq(Personality.QUARRY_LINES.size(), Personality.Q_COYOTE + 1, "lines for every animal")


func test_a_line_comes_from_the_usual_ones_or_his_own() -> void:
	var s := Soldier.new()
	s.team = 0
	s.pers = Personality.roll(2, 9, 0)
	s._unpack_pers()
	var usual := ["Reloading!"]
	var mine: Array = Personality.LINES[Personality.RELOAD][s.temper]
	var seen := {}
	for r in 4096:
		var t := Personality.line(s, Personality.RELOAD, usual, r * 16)
		check(t in usual or t in mine, "'%s' is one of his reload lines" % t)
		seen[t] = true
	eq(seen.size(), 1 + mine.size(), "every one of them is heard")
	# a man without a personality says the usual
	s.pers = Personality.NONE
	eq(Personality.line(s, Personality.RELOAD, usual, 12345), "Reloading!", "no personality: the usual line")
	eq(Personality.named("{n}'s down!", "Kowalski"), "Kowalski's down!", "the name goes in")
	s.free()


func test_a_bored_man_finds_an_animal_only_in_front_of_him() -> void:
	var wl := Wildlife.new()
	wl.level = 1
	var hare := Wildlife.Runner.new(true)
	hare.on = true
	hare.p = Vector3(0, 0, -30)
	var rat := Wildlife.Runner.new(false)
	rat.on = true
	rat.p = Vector3(2, 0, -20)
	wl._runners = [hare, rat]
	var fwd := Vector3(0, 0, -1)
	var q := wl.quarry(Vector3.ZERO, fwd, 70.0, false)
	eq(q.size(), 2, "something in front of him")
	eq(int(q[1]), Personality.Q_RAT, "the nearest: the rat")
	q = wl.quarry(Vector3.ZERO, fwd, 70.0, true)
	eq(int(q[1]) if not q.is_empty() else -1, Personality.Q_HARE, "a hunter passes the rat over for the hare")
	check(wl.quarry(Vector3.ZERO, -fwd, 70.0, false).is_empty(), "nothing behind him")
	check(wl.quarry(Vector3.ZERO, fwd, 15.0, false).is_empty(), "nothing out of range")
	hare.state = Wildlife.Runner.FLEE
	rat.p = Vector3(0, 0, -5)
	check(wl.quarry(Vector3.ZERO, fwd, 70.0, false).is_empty(), "not one already running, nor one at his feet")
	wl.level = 0
	check(wl.quarry(Vector3.ZERO, fwd, 70.0, false).is_empty(), "no wildlife, no shot")
	wl.free()


func test_a_man_changed_by_a_fight_packs_back_the_same() -> void:
	for eid: int in [3, 77, 901]:
		var p := Personality.roll(5, eid, 1)
		var q := Personality.pack(Personality.bg_of(p), Personality.axis(p, 0), Personality.axis(p, 1), Personality.axis(p, 2), Personality.axis(p, 3))
		eq(q, p, "eid %d: unpacked and packed again, the same man" % eid)
	var hard := Personality.pack(Personality.FARM, 0.9, 0.2, 0.1, 0.6)
	eq(Personality.bg_of(hard), Personality.FARM, "his background stays")
	check(absf(Personality.axis(hard, 0) - 0.9) < 0.01, "his nerve as set")
	check(hard != Personality.NONE, "never the no-personality value")


func test_men_talk_over_what_happened_and_not_about_a_man_to_his_face() -> void:
	eq(Personality.MEMORY_TALK.size(), Personality.M_BROKE + 1, "talk for every kind of memory")
	for k in Personality.MEMORY_TALK.size():
		eq((Personality.MEMORY_TALK[k] as Array).size(), 2, "memory %d: about him, and his own" % k)
		check(not (Personality.MEMORY_TALK[k][0] as Array).is_empty(), "memory %d: something to say about him" % k)
	var a := Soldier.new()
	a.eid = 10
	a.sname = "Novak"
	var b := Soldier.new()
	b.eid = 11
	b.sname = "Reyes"
	var m := [0.0, Personality.M_LOST, 12, "Hale", "Dorsey", 0]
	for r in 64:
		var ex := Personality.memory_talk(m, a, b, r * 977)
		check(ex.size() >= 2, "an exchange")
		for t: Variant in ex:
			check(not "{" in String(t), "every name filled in: '%s'" % t)
	check(Personality.memory_talk([0.0, Personality.M_ND, 11, "Reyes", "", 0], a, b, 5).is_empty(), "not about Reyes to Reyes' face")
	var own := Personality.memory_talk([0.0, Personality.M_FIRST_KILL, 10, "Novak", "", 0], a, b, 3)
	check((Personality.MEMORY_TALK[Personality.M_FIRST_KILL][1] as Array).has(_unfilled(own, Personality.MEMORY_TALK[Personality.M_FIRST_KILL][1])), "Novak talks about his own")
	a.free()
	b.free()


func _unfilled(ex: Array, pool: Array) -> Array:
	for p: Variant in pool:
		if (p as Array).size() == ex.size():
			return p
	return []


func test_every_feeling_has_a_mark_and_every_moment_has_lines() -> void:
	eq(HudOverlay.MOOD_COLS.size(), Personality.MOOD_MERCY + 1, "a colour for every feeling")
	for t: Array in [Personality.HESITATE_LINES, Personality.MOURN_LINES, Personality.MERCY_LINES, Personality.MERCY_THANKS, Personality.HARDEN_LINES, Personality.BREAK_LINES, Personality.FRIEND_LOST]:
		check(not (t as Array).is_empty(), "lines to say")
	check("{n}" in String(Personality.MOURN_LINES[0]), "he says his friend's name")


func test_every_shouted_moment_has_many_ways_to_say_it() -> void:
	var consts: Dictionary = (load("res://scripts/game/soldiers/barks.gd") as GDScript).get_script_constant_map()
	check(consts.size() >= 40, "barks listed (%d)" % consts.size())
	for k: StringName in consts:
		var v: Array = consts[k]
		var sets: Array = v if v[0] is Array else [v]
		for lines: Array in sets:
			check(lines.size() >= 6, "%s has %d lines" % [k, lines.size()])
			var seen := {}
			for t: Variant in lines:
				check(t is String and t != "", "%s line %s" % [k, t])
				check(not seen.has(t), "%s says '%s' twice" % [k, t])
				seen[t] = true
	for t: String in Barks.MOVE_TO:
		check(t.count("%s") == 1, "MOVE_TO '%s' names the place once" % t)
