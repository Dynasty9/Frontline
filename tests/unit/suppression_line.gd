extends UnitTest
## A round rattles the men within 3 m of its flight. World.soldiers_by_line
## finds them from the cells along the line rather than all those in a circle
## round it: it must miss nobody near the line, and must give them in the
## order soldiers_near round the line's middle does, so the same men are
## rattled in the same order and the dice fall as they did.


func test_the_cells_along_a_line_hold_every_man_near_it_in_the_circles_order() -> void:
	var world := World.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 400:
		var man := Soldier.new()
		man.world = world
		man.eid = i + 1
		man.position = Vector3(rng.randf_range(-90.0, 90.0), rng.randf_range(0.0, 3.0), rng.randf_range(-90.0, 90.0))
		world.soldiers.append(man)
	world._rebuild_uhash()
	var lines: Array[Array] = [
		[Vector3(-80, 1.5, 0), Vector3(80, 1.5, 0)],  # along a row of cells
		[Vector3(5, 1.5, -80), Vector3(5, 1.5, 80)],  # along a column
		[Vector3(-70, 1.4, -60), Vector3(75, 0.2, 66)],  # across them
		[Vector3(12, 1.5, 12), Vector3(12, 1.5, 12)],  # no length at all
		[Vector3(-3, 1.6, 40), Vector3(-5, 0.0, 41)],  # a short one, falling
	]
	for i in 40:
		lines.append([Vector3(rng.randf_range(-90, 90), rng.randf_range(0.5, 2.0), rng.randf_range(-90, 90)),
			Vector3(rng.randf_range(-90, 90), rng.randf_range(-1.0, 3.0), rng.randf_range(-90, 90))])
	var near_total := 0
	for l: Array in lines:
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var found := world.soldiers_by_line(a, b, 3.0)
		var circle := world.soldiers_near((a + b) * 0.5, a.distance_to(b) * 0.5 + 3.0)
		# (as Combat._suppress measures them: a man's chest against the line)
		var close_by := func(s: Soldier) -> bool: return Defs.dist_point_segment(s.position + Vector3(0, 1.0, 0), a, b) < 3.0
		var from_line: Array = found.filter(close_by)
		var from_circle: Array = circle.filter(close_by)
		eq(from_line, from_circle, "the men near %s - %s, in the same order" % [a, b])
		near_total += from_circle.size()
	check(near_total > 50, "the lines pass plenty of men (%d)" % near_total)
	for s: Soldier in world.soldiers:
		s.free()
	world.free()
