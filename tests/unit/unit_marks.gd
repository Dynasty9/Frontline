extends UnitTest

## The selection's and the hover's marks on the ground (UnitMarks): a ring under
## each selected man, four ticks round each selected vehicle; the squad or
## vehicle under the hand marked lighter, in the enemy's colour if it's his;
## nothing marked that the fog of war hides; and the hover mark flickers on.

func _man(world: World, eid: int, sid: int, team: int, at: Vector3) -> Soldier:
	var s := Soldier.new()
	s.world = world
	s.eid = eid
	s.sid = sid
	s.team = team
	s.position = at
	world.soldiers.append(s)
	world.entities[eid] = s
	return s


func test_selection_and_hover_marks_follow_the_selection_the_hand_and_the_fog() -> void:
	var world := World.new()
	world.has_view = false
	world.local_team = 0
	var input := PlayerInput.new()
	input.world = world
	world.input = input
	for i in 4:
		_man(world, i + 1, 7, 0, Vector3(i * 2.0, 0, 0))
	for i in 3:
		_man(world, 10 + i, 8, 0, Vector3(i * 2.0, 0, 20))
	var hidden := _man(world, 20, 9, 1, Vector3(0, 0, -40))
	var seen := _man(world, 21, 9, 1, Vector3(3, 0, -40))
	hidden.visible = false  # (the fog of war: not in anyone's sight)
	var v := Vehicle.new()
	v.world = world
	v.eid = 30
	v.team = 0
	v.vdef = {"size": Vector3(3.0, 2.4, 7.0)}
	v.position = Vector3(20, 0, 0)
	world.vehicles.append(v)
	world.entities[v.eid] = v
	var marks := UnitMarks.new()
	marks.world = world
	add_child(marks)

	# nothing selected, nothing under the hand: no marks at all
	marks._process(0.016)
	check(marks.marked_men == 0 and marks._rings.multimesh.visible_instance_count == 0, "no selection, no rings")
	check(marks._ticks.multimesh.visible_instance_count == 0, "and no ticks")

	# a squad and the vehicle selected: a ring a man, four ticks round the hull
	input.sel_squads = [7]
	input.sel_vehicles = [30]
	input._update_selection()
	v.selected = true
	marks._process(0.016)
	check(marks.marked_men == 4 and marks._rings.multimesh.visible_instance_count == 4, "a ring under each selected man (%d)" % marks.marked_men)
	check(marks.marked_vehicles == 1 and marks._ticks.multimesh.visible_instance_count == 4, "four corner ticks round the vehicle")
	check(marks.hover_marked == 0, "nothing is under the hand yet")
	var ring := marks._man_place(world.soldiers[1])
	check(Vector2(ring.origin.x, ring.origin.z).distance_to(Vector2(2, 0)) < 0.001, "the ring is at the man's feet")
	check(ring.origin.y > 0.0 and ring.origin.y < 0.2, "lying just above the ground")
	var ticks := marks._vehicle_places(v)
	for t in ticks:
		var off := Vector2(t.origin.x - 20.0, t.origin.z)
		check(absf(off.x) > 1.0 and absf(off.y) > 2.5, "each tick sits out at a corner of the hull (%s)" % off)
	check(UnitMarks._mark_col(UnitMarks.SEL, true, false, 1.0).r == UnitMarks.SEL, "selected marks take the accent")

	# the hand on another of his own squads: its men marked, lighter, flickering on
	input.hover = world.soldiers[5]
	marks._process(0.016)
	check(marks.marked_men == 7 and marks.hover_marked == 3, "the squad under the hand is marked too (%d, %d)" % [marks.marked_men, marks.hover_marked])
	check(marks.hostile_marked == 0, "and it's his own")
	var light := UnitMarks._mark_col(UnitMarks.HOVER, false, true, 1.0)
	var sel := UnitMarks._mark_col(UnitMarks.SEL, true, false, 1.0)
	check(light.g < sel.g, "the hover's line is lighter than the selection's")
	check(marks.hover_alpha < 1.0, "the hover mark comes on dim")
	var flick: Array[float] = []
	for i in 10:
		marks._process(UnitMarks.FLICKER / 8.0)
		flick.append(marks.hover_alpha)
	check(flick.has(1.0) and flick.slice(0, 7).has(0.25), "flickers on and off (%s)" % [flick])
	check(flick[9] == 1.0, "and then holds")

	# the hand on the enemy: only the man in sight is marked, in the enemy's colour
	input.hover = seen
	marks._process(0.016)
	check(marks.hover_marked == 1 and marks.hostile_marked == 1, "only the enemy in sight is marked (%d)" % marks.hover_marked)
	check(marks._hostile_team == 1, "in his side's colour")
	seen.visible = false
	marks._process(0.016)
	check(marks.hover_marked == 0, "an enemy the fog hides is never marked")

	# the hand on the selected vehicle: still one set of ticks, heavier
	input.hover = v
	marks._process(0.016)
	check(marks.marked_vehicles == 1 and marks._ticks.multimesh.visible_instance_count == 4, "a selected vehicle under the hand isn't marked twice")
	check(UnitMarks._mark_col(UnitMarks.SEL, true, true, 1.0).g > sel.g, "selected and under the hand: heavier")

	# a large selection grows the layer and keeps every mark
	for i in 40:
		_man(world, 100 + i, 7, 0, Vector3(i, 0, 60))
	input.hover = null
	input._update_selection()
	marks._process(0.016)
	check(marks._rings.multimesh.visible_instance_count == 44 and marks._rings.multimesh.instance_count >= 44, "every man of a large selection keeps his ring")

	# what it costs a frame: the 44 men and the vehicle, one squad under the hand
	input.hover = world.soldiers[5]
	input.sel_vehicles = [30]
	var spent := 0
	for i in 200:
		for s: Soldier in world.soldiers:
			s.position.x += 0.01  # (moving, as men do)
		var t0 := Time.get_ticks_usec()
		marks._process(0.016)
		spent += Time.get_ticks_usec() - t0
	print("UNIT_MARKS men=%d vehicles=%d us_per_frame=%.1f" % [marks.marked_men, marks.marked_vehicles, spent / 200.0])

	marks.queue_free()
	for s in world.soldiers:
		s.free()
	v.free()
	input.free()
	world.free()
