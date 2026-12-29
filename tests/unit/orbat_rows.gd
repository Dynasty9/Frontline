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
