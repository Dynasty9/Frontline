extends UnitTest
## Routes searched for between ticks (Nav.send_paths, take_paths and the native
## RoutePlanner) against the ones the scripts find (Nav.find_path): a way where
## they find one and none where they don't, as cheap, every leg one that can be
## walked, and handed over on the next tick whatever happens meanwhile.

const SIDE := 128


func _nav(rng: RandomNumberGenerator) -> Nav:
	MapDims.N = SIDE
	MapDims.HALF = SIDE * 0.5
	Nav.N = SIDE
	Nav.H = SIDE * 0.5
	HNav.C = 16
	HNav.NC = SIDE / 16
	var nav := Nav.new()
	for i in 2600:
		_lay(nav, Vector2i(rng.randi_range(0, SIDE - 1), rng.randi_range(0, SIDE - 1)), rng.randf() < 0.75, rng.randf_range(0.6, 4.0))
	nav.finalize()
	return nav


## One cell of all three grids, as Nav._recompute sets it.
func _lay(nav: Nav, c: Vector2i, wall: bool, weight: float) -> void:
	var i := c.y * SIDE + c.x
	var rim := c.x < 3 or c.y < 3 or c.x >= SIDE - 3 or c.y >= SIDE - 3
	nav.ikind[i] = Nav.SOLID if wall else Nav.FREE
	nav.vkind[i] = nav.ikind[i]
	nav.tkind[i] = nav.ikind[i]
	for g: NavRaster in [nav.inf, nav.veh, nav.tracked] as Array[NavRaster]:
		g.set_cell(c, i, wall or (rim and g != nav.inf), weight)
	for h: HNav in [nav.hnav_i, nav.hnav_v, nav.hnav_t] as Array[HNav]:
		h.mark_dirty(c)
	nav.sync_cell(i)


func _repair(nav: Nav) -> void:
	while nav.hnav_i.has_work() or nav.hnav_v.has_work() or nav.hnav_t.has_work():
		nav.update_hier(3)


## What a route costs over the grid, walked in short steps.
func _cost(nav: Nav, from: Vector3, route: PackedVector3Array, g: NavRaster) -> float:
	var total := 0.0
	var at := from
	for p in route:
		var steps := maxi(1, ceili(at.distance_to(p) * 4.0))
		for k in steps:
			total += at.distance_to(p) / steps * g.get_point_weight_scale(nav.cell_of(at.lerp(p, (k + 0.5) / steps)))
		at = p
	return total


func _ask(nav: Nav, unit: Entity, to: Vector3, vehicle: bool, team: int, care: float, got: Dictionary) -> void:
	nav.request_path(unit, to, vehicle, team, care, func(p: PackedVector3Array) -> void: got[unit.eid] = p)


func test_routes_searched_for_between_ticks_are_the_scripts_routes() -> void:
	if not ClassDB.class_exists("RoutePlanner"):
		check(false, "RoutePlanner missing from the native library")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var nav := _nav(rng)
	var units: Array[Entity] = []
	for i in 48:
		var unit := Entity.new()
		unit.eid = i + 1
		units.append(unit)
	var routes := 0
	var none := 0
	var blocked := 0
	var same := 0
	var same_blocked := 0
	var planned := 0.0
	var scripted := 0.0
	for turn in 30:
		for i in 8:
			_lay(nav, Vector2i(rng.randi_range(0, SIDE - 1), rng.randi_range(0, SIDE - 1)), rng.randf() < 0.6, 1.0)
		for i in 14:  # (and one walled yard, with no way in or out)
			for c: Vector2i in [Vector2i(20 + i, 20), Vector2i(20 + i, 33), Vector2i(20, 20 + i), Vector2i(33, 20 + i)] as Array[Vector2i]:
				_lay(nav, c, true, 1.0)
		if turn % 3 == 1:
			var dm := PackedFloat32Array()
			dm.resize(HNav.NCC)
			for i in 12:
				dm[rng.randi_range(0, HNav.NCC - 1)] = rng.randf_range(0.0, 4.0)
			for h: HNav in [nav.hnav_i, nav.hnav_v] as Array[HNav]:
				h.set_danger(turn % 2, dm)
		_repair(nav)
		var got := {}
		var asked: Array[Array] = []
		for unit in units:
			unit.position = Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60))
			var to := Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60))
			var vehicle := unit.eid % 3 == 0
			var care := float(unit.eid % 2)
			asked.append([unit, to, vehicle, turn % 2, care])
			_ask(nav, unit, to, vehicle, turn % 2, care, got)
		var at_once := got.size()
		nav.send_paths()
		check(got.size() == at_once, "No route comes back on the tick it was sent")
		nav.take_paths()
		check(got.size() > at_once + 12, "turn %d: they come back on the next (%d did)" % [turn, got.size() - at_once])
		for tick in 3:  # (the rest: over a tick's share, or going by another's route or another way round a wall)
			nav.send_paths()
			nav.take_paths()
		if got.size() != units.size():
			check(false, "turn %d: %d of %d routes came back" % [turn, got.size(), units.size()])
			return
		for q: Array in asked:
			var unit: Entity = q[0]
			var route: PackedVector3Array = got[unit.eid]
			var theirs := nav.find_path(unit.position, q[1], q[2], q[3], q[4])
			routes += 1
			if route.is_empty() or theirs.is_empty():
				none += 1
				if route.is_empty() != theirs.is_empty():
					check(false, "turn %d, %s to %s: %s, but the scripts find %s" % [turn, unit.position, q[1], route, theirs])
					return
				continue
			var g := nav.veh if q[2] else nav.inf
			if g.is_point_solid(nav.cell_of(unit.position)):
				blocked += 1
				same_blocked += int(route == theirs)
				continue
			var prev := unit.position
			for p in route:
				if not nav._line_free(prev, p, q[2]) and nav.cell_of(prev) != nav.cell_of(p) and prev.distance_to(p) > 1.8:
					check(false, "turn %d: a leg that can't be walked, %s to %s" % [turn, prev, p])
					return
				prev = p
			same += int(route == theirs)
			planned += _cost(nav, unit.position, route, g)
			scripted += _cost(nav, unit.position, theirs, g)
	print("ROUTE_PLANNER %d routes, %d with no way, %d from a blocked cell (%d the same), %d others the same, cost %.1f against %.1f" % [routes, none, blocked, same_blocked, same, planned, scripted])
	check(routes - none > 1000 and blocked > 100 and none > 10, "Enough of each kind to tell")
	check(absf(planned / scripted - 1.0) < 0.005, "The routes cost what the scripts' do")
	for unit in units:
		unit.free()


func test_ground_changing_under_a_search_does_not_change_its_answer() -> void:
	if not ClassDB.class_exists("RoutePlanner"):
		return
	var answers: Array[Dictionary] = []
	for run in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 97
		var nav := _nav(rng)
		var units: Array[Entity] = []
		var got := {}
		for turn in 12:
			for i in 20:
				var unit := Entity.new()
				unit.eid = turn * 100 + i
				unit.position = Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60))
				units.append(unit)
				_ask(nav, unit, Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)), false, 0, 1.0, got)
			nav.send_paths()
			if run == 1:
				OS.delay_msec(4)  # (the threads get everything done first; else the walls go up meanwhile)
			for i in 30:
				_lay(nav, Vector2i(rng.randi_range(0, SIDE - 1), rng.randi_range(0, SIDE - 1)), rng.randf() < 0.6, 1.0)
			nav.update_hier(3)
			nav.take_paths()
		for i in 20:
			_repair(nav)
			nav.send_paths()
			nav.take_paths()
		answers.append(got)
		for unit in units:
			unit.free()
	check(answers[0].size() == 240, "Every route comes back (%d)" % answers[0].size())
	check(answers[0] == answers[1] and answers[0] == answers[2], "The same routes however the threads are timed")


func test_an_order_given_or_called_off_meanwhile_drops_the_old_route() -> void:
	if not ClassDB.class_exists("RoutePlanner"):
		return
	var rng := RandomNumberGenerator.new()
	var nav := _nav(rng)
	for z in SIDE:
		for x in SIDE:
			_lay(nav, Vector2i(x, z), false, 1.0)
	_repair(nav)
	var unit := Entity.new()
	unit.eid = 1
	unit.position = Vector3(-40, 0, -40)
	var got: Array[String] = []
	nav.request_path(unit, Vector3(40, 0, 40), false, -1, 0.0, func(_p: PackedVector3Array) -> void: got.append("old"))
	nav.send_paths()
	nav.request_path(unit, Vector3(40, 0, -40), false, -1, 0.0, func(_p: PackedVector3Array) -> void: got.append("new"))
	nav.take_paths()
	eq(got, ["new"] as Array[String], "He's given the route he wants now, not the one sent for before")
	nav.request_path(unit, Vector3(40, 0, 40), false, -1, 0.0, func(_p: PackedVector3Array) -> void: got.append("called off"))
	nav.send_paths()
	nav.cancel_path(unit.eid)
	nav.take_paths()
	eq(got, ["new"] as Array[String], "Nor one called off")
	unit.free()


func test_a_blocked_start_beside_a_shut_in_cell_still_finds_the_way() -> void:
	if not ClassDB.class_exists("RoutePlanner"):
		return
	var nav := _nav(RandomNumberGenerator.new())
	for z in SIDE:
		for x in SIDE:
			_lay(nav, Vector2i(x, z), false, 1.0)
	# he stands in the wall's cell (64, 64), nearest to the cell on its left,
	# which walls all round shut in; the ground ahead of him is open
	for c: Vector2i in [Vector2i(64, 64), Vector2i(62, 63), Vector2i(62, 64), Vector2i(62, 65), Vector2i(63, 63), Vector2i(63, 65), Vector2i(64, 65)] as Array[Vector2i]:
		_lay(nav, c, true, 1.0)
	_repair(nav)
	var tank := Vehicle.new()
	tank.eid = 1
	tank.position = Vector3(0.2, 0, 0.4)
	var goal := Vector3(0.2, 0, -40)
	var script_way := nav.find_path(tank.position, goal, true)
	var got: Array[PackedVector3Array] = []
	nav.request_path(tank, goal, true, -1, 0.0, func(p: PackedVector3Array) -> void: got.append(p))
	nav.send_paths()
	nav.take_paths()
	check(not script_way.is_empty() and got.size() == 1 and got[0] == script_way, "He gets the way the scripts find (%s, not %s)" % [got, script_way])
	tank.free()
