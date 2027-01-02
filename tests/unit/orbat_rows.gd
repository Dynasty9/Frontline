extends UnitTest
## The order of battle works out what a squad's row says only for the rows on
## screen (HudOrbat._signature): an observer's list of both sides runs far
## past its window, and the squads out of sight used to have their state
## worked out ten times a second for nothing.


func test_states_are_worked_out_for_just_the_rows_drawn() -> void:
	var f := _field()
	var orbat: HudOrbat = f[2]
	var lines := 0
	for scroll: float in [0.0, 130.0, 260.0, 600.0, 1000.0]:
		orbat._scroll = scroll
		orbat.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		var drawn := []
		for row: Array in orbat._rows:
			if String(row[1]) == "sq":
				drawn.append(int(row[2]))
		drawn.sort()
		var states: Array = orbat._states.keys()
		states.sort()
		assert(not drawn.is_empty(), "Some squads must be on screen at scroll %d" % scroll)
		assert(states == drawn, "The states worked out must be the rows drawn at scroll %d: %s against %s" % [scroll, states, drawn])
		lines += drawn.size()
	assert(orbat._content_h > orbat.size.y * 3.0, "The list must run well past its window for this to show anything")
	assert(lines > 0)
	_free(f)


func test_only_what_shows_draws_the_list_again() -> void:
	var f := _field()
	var world: World = f[0]
	var orbat: HudOrbat = f[2]
	orbat._scroll = 0.0
	orbat.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var shown := orbat._signature()
	var on_screen: int = int(orbat._rows[0][2])
	var off_screen := -1
	for s: Soldier in world.soldiers:
		if not orbat._states.has(s.sid) and s.team == 1:
			off_screen = s.sid
	assert(off_screen > 0, "Some squad must be out of sight")
	# a man pinned down in a squad out of sight: nothing on screen changes
	for s: Soldier in world.soldiers:
		if s.sid == off_screen:
			s.flags |= Soldier.F_PINNED
	assert(orbat._signature() == shown, "A squad out of sight must not draw the list again")
	# a man hit in a squad on screen: his pips change
	for s: Soldier in world.soldiers:
		if s.sid == on_screen:
			s.life = Soldier.Life.DOWNED
			break
	assert(orbat._signature() != shown, "A squad on screen must draw the list again when its men change")
	shown = orbat._signature()
	# scrolled down to it, the squad out of sight is drawn as it is now
	orbat._scroll = orbat._content_h - orbat.size.y
	assert(orbat._signature() != shown, "A scroll must draw the list again")
	orbat.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(orbat._states.has(off_screen), "The squad scrolled to must be on screen")
	assert(bool(orbat._states[off_screen].pinned), "The squad scrolled to must show its men pinned")
	# a whole squad gone from the list, out of sight, still moves the rows under it
	orbat._scroll = 0.0
	orbat.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	shown = orbat._signature()
	for s: Soldier in world.soldiers:
		if s.sid == off_screen:
			s.life = Soldier.Life.DEAD
	assert(orbat._signature() != shown, "A squad leaving the list must draw it again")
	_free(f)


## The comparison takes of a squad's row only what the row shows
## (HudOrbat._row_shows): a man going to ground still counts as up, and a
## code nobody is looking at shows only its alarm, so neither draws the list
## again; an alarm, a man hit or the hand over the row does.
func test_what_a_row_does_not_show_does_not_draw_the_list_again() -> void:
	var f := _field()
	var world: World = f[0]
	var orbat: HudOrbat = f[2]
	orbat._scroll = 0.0
	orbat.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var row: Array = orbat._rows[0]
	var sid: int = int(row[2])
	var mem: Array = []
	for s: Soldier in world.soldiers:
		if s.sid == sid:
			mem.append(s)
	var shown := orbat._signature()
	# a man on screen gone to ground: still a man up
	(mem[0] as Soldier).life = Soldier.Life.HIDDEN
	assert(orbat._signature() == shown, "A man gone to ground must not draw the list again")
	# the squad pinned: its alarm shows
	for s: Soldier in mem:
		s.flags |= Soldier.F_PINNED
	var pinned := orbat._signature()
	assert(pinned != shown, "An alarm on a row on screen must draw the list again")
	var st: Dictionary = orbat._states[sid]
	var quiet := orbat._row_shows(st, mem, false, false)
	assert(String(quiet[3]) == "PINNED" and quiet[4] == UiKit.WARN, "A row nobody looks at must show only its alarm: %s" % [quiet])
	# the hand over the row: the whole code
	orbat._pointer = (row[0] as Rect2).get_center()
	var looked := orbat._signature()
	assert(looked != pinned, "The hand over a row must draw the list again")
	var full := orbat._row_shows(st, mem, true, false)
	assert(String(full[3]) == String(st.code), "A row looked at must show its whole code: %s against %s" % [full[3], st.code])
	# counted as the row counts them: up, down, dead
	(mem[1] as Soldier).life = Soldier.Life.DOWNED
	(mem[2] as Soldier).life = Soldier.Life.DEAD
	var counts := orbat._row_shows(st, mem, true, false)
	assert(int(counts[0]) == mem.size() - 2 and int(counts[1]) == 1, "The men up and down must be counted: %s" % [counts])
	assert(orbat._signature() != looked, "Men hit on a row on screen must draw the list again")
	_free(f)


## The sheet is drawn from the list the comparison just gathered and laid
## out (HudOrbat._gathered), not gathered a second time: it must come out as
## a sheet that gathers everything afresh does, wherever the list is scrolled.
func test_the_sheet_drawn_from_the_comparisons_list_is_the_fresh_one() -> void:
	var f := _field()
	var world: World = f[0]
	var orbat: HudOrbat = f[2]
	# some squads thinned out and a whole one gone
	for s: Soldier in world.soldiers:
		if s.sid == 103 or (s.sid == 207 and s.eid % 2 == 0):
			s.life = Soldier.Life.DEAD
	for scroll: float in [0.0, 130.0, 600.0, 1000.0]:
		orbat._scroll = scroll
		orbat.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		var reused := _rows_of(orbat)
		var reused_h := orbat._content_h
		assert(not reused.is_empty(), "Some rows must be drawn at scroll %d" % scroll)
		# the same frame as a comparison, the list is the comparison's; a frame later it isn't
		orbat._signature()
		assert(orbat._gathered(world.local_team), "Just compared, the list must be the comparison's")
		await get_tree().process_frame
		assert(not orbat._gathered(world.local_team), "A frame on, the sheet must gather afresh")
		# the sheet drawn on its own gathers afresh: the same rows, the same length
		orbat._gather.clear()
		orbat._paper.queue_redraw()
		await get_tree().process_frame
		assert(_rows_of(orbat) == reused, "The rows must be those of a fresh gathering at scroll %d" % scroll)
		assert(orbat._content_h == reused_h, "The list must be as long as a fresh gathering's at scroll %d" % scroll)
	# a scroll since the comparison: not its list
	orbat._signature()
	orbat._scroll += HudOrbat.ROW_H
	assert(not orbat._gathered(world.local_team), "Scrolled since, the sheet must gather afresh")
	_free(f)


## The squads are gathered from the men again only when someone joins or
## leaves the list, a squad or a side (Soldier.lineup_rev): kept otherwise,
## they must always be what a fresh walk over every man finds, in its order.
func test_the_kept_squads_are_a_fresh_gathering() -> void:
	var f := _field()
	var world: World = f[0]
	var orbat: HudOrbat = f[2]
	var both := [0, 1]
	var gathered := orbat._squads_by_sid(world, both)
	assert(_same_squads(gathered, _fresh(world, 0, 1)), "The first gathering must be the men's")
	assert(orbat._squads_by_sid(world, both) == gathered, "Nothing changed, the squads must be kept")
	var rev := Soldier.lineup_rev
	world.soldiers[3].sid = world.soldiers[3].sid
	world.soldiers[3].team = world.soldiers[3].team
	assert(Soldier.lineup_rev == rev, "Set to what it was, nothing must count as a change")
	# a man moved to another squad, one left out of any, one gone over to the other side,
	# some killed: each time the gathering must be a fresh one's
	var steps: Array[Callable] = [
		func() -> void: world.soldiers[3].sid = 207,
		func() -> void: world.soldiers[10].sid = 0,
		func() -> void: world.soldiers[40].team = 0,
		func() -> void: world.soldiers[41].life = Soldier.Life.DEAD,
	]
	for step: Callable in steps:
		step.call()
		for teams: Array in [both, [0], [1]]:
			var lo: int = teams[0]
			var hi: int = teams[teams.size() - 1]
			assert(_same_squads(orbat._squads_by_sid(world, teams), _fresh(world, lo, hi)),
				"The squads must be a fresh gathering's for sides %s" % [teams])
	# a man joining the battle and one leaving it
	var s := Soldier.new()
	s.eid = 9999
	s.sid = 101
	s.team = 0
	world._register(s)
	assert(_same_squads(orbat._squads_by_sid(world, both), _fresh(world, 0, 1)), "A man joining must be gathered")
	world._forget_soldier(world.soldiers[0])
	assert(_same_squads(orbat._squads_by_sid(world, both), _fresh(world, 0, 1)), "A man leaving must be gathered out")
	world._forget_soldier(s)
	s.free()
	_free(f)


func test_the_kept_symbols_are_the_squads_own() -> void:
	var f := _field()
	var world: World = f[0]
	var orbat: HudOrbat = f[2]
	# men of every kind the symbols go by, through both sides' squads
	var kinds: Array[String] = ["mortar_gunner", "engineer", "at_soldier", "aa_soldier", "mg_gunner", "fpv_op",
		"gpmg_gunner", "sniper", "rpg", "pk_gunner"]
	for i: int in kinds.size():
		world.soldiers[i * 13].utype = kinds[i]
	var both := [0, 1]
	# a mortarman moved into a rifle squad, the sniper out of any, a
	# machine gunner over to the other side, a man killed, an anti-tank man
	# joining a team and the first man leaving: every symbol laid out each time
	# must be the one his squad's men make now
	var steps: Array[Callable] = [
		func() -> void: pass,
		func() -> void: world.soldiers[0].sid = 105,
		func() -> void: world.soldiers[91].sid = 0,
		func() -> void: world.soldiers[52].team = 0,
		func() -> void: world.soldiers[26].life = Soldier.Life.DEAD,
	]
	for step: Callable in steps:
		step.call()
		_check_symbols(world, orbat, both)
	var s := Soldier.new()
	s.eid = 9999
	s.utype = "at_soldier"
	s.sid = 104
	s.team = 0
	world._register(s)
	_check_symbols(world, orbat, both)
	world._forget_soldier(world.soldiers[0])
	_check_symbols(world, orbat, both)
	world._forget_soldier(s)
	s.free()
	_free(f)


func test_the_kept_layout_is_a_fresh_one() -> void:
	var f := _field()
	var world: World = f[0]
	var orbat: HudOrbat = f[2]
	var tank := Vehicle.new()
	tank.vkind = "tank"
	tank.team = 0
	var heli := Vehicle.new()
	heli.vkind = "heli"
	heli.team = 1
	var vehs: Array = []
	# nothing, a man moved to another squad, a whole squad killed, the list
	# scrolled, vehicles joining, one gone over to the other side, one
	# leaving, a man joining: every layout must be the one laid out afresh
	var steps: Array[Callable] = [
		func() -> void: pass,
		func() -> void: world.soldiers[3].sid = 207,
		func() -> void: _kill_squad(world, 104),
		func() -> void: orbat._scroll = 40.0,
		func() -> void: vehs.append_array([tank, heli]),
		func() -> void: tank.team = 1,
		func() -> void: orbat._scroll = 0.0,
		func() -> void: vehs.erase(heli),
		func() -> void: world.soldiers[60].sid = 0,
	]
	for step: Callable in steps:
		step.call()
		for teams: Array in [[0, 1], [0], [1]]:
			var listed := vehs.filter(func(v: Vehicle) -> bool: return v.team in teams)
			var by_sid := orbat._squads_by_sid(world, teams)
			var sqs := orbat._living_squads(by_sid)
			var kept := orbat._layout(teams, sqs, listed, by_sid)
			var kept_end := orbat._layout_end
			assert(orbat._layout(teams, sqs, listed, by_sid) == kept and orbat._layout_end == kept_end,
				"Asked again, the same layout must come back")
			var fresh := orbat._lay_out(teams, sqs, listed, by_sid)
			assert(kept == fresh, "The layout for sides %s must be a fresh one's" % [teams])
			assert(kept_end == orbat._layout_end, "The layout must end where a fresh one does")
	tank.free()
	heli.free()
	_free(f)


func _kill_squad(world: World, sid: int) -> void:
	for s: Soldier in world.soldiers:
		if s.sid == sid:
			s.life = Soldier.Life.DEAD


## Every squad's symbol in the list's layout is the one a fresh look at its men gives.
func _check_symbols(world: World, orbat: HudOrbat, teams: Array) -> void:
	var lo: int = teams[0]
	var hi: int = teams[teams.size() - 1]
	var by_sid := orbat._squads_by_sid(world, teams)
	var fresh := _fresh(world, lo, hi)
	var lines := orbat._layout(teams, orbat._living_squads(by_sid), [], by_sid)
	var squads := 0
	for line: Array in lines:
		if int(line[0]) != HudOrbat.Line.SQUAD:
			continue
		squads += 1
		var sid: int = line[2]
		assert(line[3] == MapSymbols.squad_symbol(fresh[sid]), "Squad %d's symbol must be its men's" % sid)
	assert(squads > 0, "The list must lay out squads")


## Whether two gatherings hold the same squads of the same men, in the same order.
func _same_squads(a: Dictionary, b: Dictionary) -> bool:
	return a.keys() == b.keys() and a.values() == b.values()


## The squads of sides lo to hi as a walk over every man finds them.
func _fresh(world: World, lo: int, hi: int) -> Dictionary:
	var by_sid := {}
	for s: Soldier in world.soldiers:
		if s.sid != 0 and s.team >= lo and s.team <= hi:
			if not by_sid.has(s.sid):
				by_sid[s.sid] = []
			(by_sid[s.sid] as Array).append(s)
	return by_sid


func _rows_of(orbat: HudOrbat) -> Array:
	var rows := []
	for row: Array in orbat._rows:
		rows.append([row[0], String(row[1]), int(row[2])])
	return rows


## Both sides, twenty squads each (every fifth a two-man team), watched by an
## observer, with the list in a window of about a dozen rows.
func _field() -> Array:
	var world := World.new()
	world.local_team = -1
	var input := PlayerInput.new()
	input.world = world
	world.input = input
	var hud := Hud.new()
	hud.world = world
	var eid := 1
	for team: int in 2:
		for q: int in 20:
			var sid := 100 * (team + 1) + q
			for i: int in (2 if q % 5 == 4 else 6):
				var s := Soldier.new()
				s.eid = eid
				eid += 1
				s.sid = sid
				s.team = team
				world.soldiers.append(s)
				world.entities[s.eid] = s
	var orbat := HudOrbat.new()
	orbat.hud = hud
	add_child(orbat)
	orbat.open = true
	orbat.size = Vector2(HudOrbat.W, 322.0)
	return [world, hud, orbat, input]


func _free(f: Array) -> void:
	var world: World = f[0]
	(f[2] as HudOrbat).free()
	(f[1] as Hud).free()
	(f[3] as PlayerInput).free()
	for s: Soldier in world.soldiers:
		s.free()
	world.soldiers.clear()
	world.entities.clear()
	world.free()
