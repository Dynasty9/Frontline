extends UnitTest
## The minimap's men are laid out as squares and handed to the renderer in one
## go: each must be the square draw_rect drew for him (the dark edge, then his
## colour), in the same order, with a parachutist's canopy between the men
## before him and those after.

class DotsMap extends HudMinimap:
	var got_pts := PackedVector2Array()
	var got_cols := PackedColorArray()
	var flushes := 0
	func _draw_content(_ph := -1) -> void:
		_draw_units(hud.world, 1.0)
	func _flush_dots() -> void:
		if _dot_n > 0:
			got_pts.append_array(_dot_pts.slice(0, _dot_n * 4))
			got_cols.append_array(_dot_cols.slice(0, _dot_n * 4))
			flushes += 1
		super()


func test_the_men_squares_are_the_rectangles_drawn_one_by_one() -> void:
	MapDims.configure(1024)
	var world := World.new()
	world.local_team = 0
	var hud := Hud.new()
	hud.world = world
	var map := DotsMap.new()
	map.hud = hud
	map.size = Vector2(240, 240)
	add_child(map)
	# (team, selected, life, act) of each man, in the order of the soldiers
	var men: Array = [
		[0, false, Soldier.Life.ALIVE, Soldier.Act.IDLE],
		[1, false, Soldier.Life.ALIVE, Soldier.Act.IDLE],
		[0, true, Soldier.Life.ALIVE, Soldier.Act.IDLE],
		[1, false, Soldier.Life.DOWNED, Soldier.Act.IDLE],
		[-1, false, Soldier.Life.ALIVE, Soldier.Act.IDLE],
		[0, false, Soldier.Life.ALIVE, Soldier.Act.CHUTE],
		[1, false, Soldier.Life.DEAD, Soldier.Act.IDLE],
		[0, false, Soldier.Life.ALIVE, Soldier.Act.IDLE],
	]
	for i: int in men.size():
		var s := Soldier.new()
		s.position = Vector3(-400.0 + i * 97.3, 0.0, 310.0 - i * 61.9)
		s.team = int(men[i][0])
		s.selected = bool(men[i][1])
		s.life = int(men[i][2])
		s.act = int(men[i][3])
		world.soldiers.append(s)
	map.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	# what the minimap drew before, a rectangle at a time
	var want: Array = []
	var r := 1.3
	for s: Soldier in world.soldiers:
		if s.life == Soldier.Life.HIDDEN or s.life == Soldier.Life.DEAD:
			continue
		var c: Color
		var rr := r
		if s.selected:
			c = Color(1, 1, 1)
			rr = r * 1.3
		elif s.team < 0:
			c = Color(0.9, 0.9, 0.85)
		elif s.team == world.local_team:
			c = Defs.TEAM_COLORS[s.team].lightened(0.4)
		else:
			c = Defs.TEAM_COLORS[s.team].lightened(0.12)
		if s.life == Soldier.Life.DOWNED:
			c.a = 0.55
		var p := map._pt(s.position)
		want.append([Rect2(p - Vector2(rr + 0.9, rr + 0.9), Vector2(rr * 2.0 + 1.8, rr * 2.0 + 1.8)), Color(0, 0, 0, 0.65)])
		want.append([Rect2(p - Vector2(rr, rr), Vector2(rr * 2.0, rr * 2.0)), c])
	check(map.got_pts.size() == want.size() * 4, "Two squares for each man shown (%d corners for %d squares)" % [map.got_pts.size(), want.size()])
	var same := true
	for q: int in mini(want.size(), map.got_pts.size() / 4):
		var rect: Rect2 = want[q][0]
		var col: Color = want[q][1]
		var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		for k: int in 4:
			same = same and map.got_pts[q * 4 + k].is_equal_approx(corners[k]) and map.got_cols[q * 4 + k] == col
	check(same, "Each square has the rectangle's corners and colour, in the order drawn")
	check(map.flushes == 2, "The parachutist's canopy goes between the men before him and after him (%d batches)" % map.flushes)
	var idx_ok := true
	for q: int in want.size():
		var v := q * 4
		var tri := map._dot_idx.slice(q * 6, q * 6 + 6)
		idx_ok = idx_ok and tri == PackedInt32Array([v, v + 1, v + 2, v, v + 2, v + 3])
	check(idx_ok, "Each square is two triangles over its own four corners")
	for s: Soldier in world.soldiers:
		s.free()
	world.soldiers.clear()
	map.free()
	hud.free()
	world.free()
