extends UnitTest
## A soldier's walking step runs in his body (SoldierBody.walk), with the
## same sums as the GDScript step (Soldier._walk_script): two men walking
## the same route over the same ground, one each way, are where each other
## is, facing the same way, tick for tick, to the bit.


func _world(hills: bool) -> World:
	MapDims.N = 64
	MapDims.HALF = 32.0
	MapDims.SIZE = 64.0
	TerrainMap.N = 64
	TerrainMap.H = 32.0
	TerrainMap.DN = 128
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var w := World.new()
	w.srv = true
	w.has_view = false
	w.settings = {"seed": 3}
	w.rules = Rules.new(w)
	w.rng.seed = 4
	w.terrain = TerrainMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	if hills:
		var heights := PackedFloat32Array()
		heights.resize(17 * 17)
		for z in 17:
			for x in 17:
				heights[z * 17 + x] = sin(x * 0.7) * 2.0 + cos(z * 0.5) * 1.5
		w.terrain.install_landform(heights)
	# a road, mud, woods, rubble and a crater along the way
	var t := w.terrain
	for x in range(-20, 20):
		t.base[t.idx_of(Vector3(x, 0, -6))] = TerrainMap.ROAD
		t.base[t.idx_of(Vector3(x, 0, -3))] = TerrainMap.MUD
		t.woods[t.idx_of(Vector3(x, 0, 0))] = 1
		t.rubble[t.idx_of(Vector3(x, 0, 3))] = 1
		t.crater[t.idx_of(Vector3(x, 0, 6))] = 1
	w.nav.recompute_all()
	# slow going (Nav.SLOW) across the middle
	for z in range(-2, 2):
		var i := (z + 32) * 64 + 32
		w.nav.ikind[i] = Nav.SLOW
		w.nav.sync_cell(i)
	return w


func _man(w: World, at: Vector3) -> Soldier:
	var s := Soldier.new()
	s.world = w
	s.eid = 1
	s.team = 0
	s.hp = 100.0
	s.max_hp = 100.0
	s.position = at
	w.add_child(s)
	return s


## Both men's routes, walked a tick at a time on worlds alike; every tick
## they must be where each other is.
func _walk_both(hills: bool, route: PackedVector3Array, cover: bool, ticks: int) -> int:
	var worlds: Array[World] = [_world(hills), _world(hills)]
	var men: Array[Soldier] = []
	for w in worlds:
		var s := _man(w, route[0])
		s.path = route
		s.path_i = 1
		s.move_mode = 1
		if cover:
			s.goal_kind = MoveGoal.COVER
			s.body.suppression = 40.0
		men.append(s)
	var dt := 1.0 / 30.0
	var native_ticks := 0
	var slid := false
	for k in ticks:
		var moving: Array[bool] = []
		for j in 2:
			var w := worlds[j]
			w.time = k * dt
			w.bind_ground()
			Soldier.native_walk = j == 0
			if j == 0 and men[0].path_i < men[0].path.size():
				# (walked there, not handed back to the scripts)
				var probe := _man(w, men[0].position)
				probe.path = men[0].path
				probe.path_i = men[0].path_i
				var r: int = probe.body.walk(probe.path_i, 0, 0.0, 0.0,
						w.time, 0.0, 0.0, 99.0)
				if r & 15 != 5:
					native_ticks += 1
				probe.free()
			moving.append(men[j]._move_tick_work(dt, 3.2))
		Soldier.native_walk = true
		var a := men[0]
		var b := men[1]
		slid = slid or a.slide_t > 0.0
		if a.position != b.position or a.rotation != b.rotation or a.path_i != b.path_i or moving[0] != moving[1] \
				or a.slide_t != b.slide_t or a.vaulting != b.vaulting or a._last_dir != b._last_dir or a._gy != b._gy:
			_fail("tick %d: native %s %s %d %s, script %s %s %d %s" % [k, a.position, a.rotation, a.path_i, moving[0],
					b.position, b.rotation, b.path_i, moving[1]])
			break
	eq(men[0].path_i, men[1].path_i, "the same way along the route")
	if cover:
		check(slid, "he slid into his cover")
	for w in worlds:
		w.free()
	return native_ticks


func test_the_native_step_walks_as_the_script_step_on_flat_ground() -> void:
	var route := PackedVector3Array([Vector3(-15, 0, -8), Vector3(-12, 0, -6), Vector3(5, 0, -6), Vector3(4, 0, 8),
			Vector3(-10, 0, 1), Vector3(12, 0, 0.5)])
	check(_walk_both(false, route, false, 700) > 300, "he walked natively")


func test_and_over_hills() -> void:
	var route := PackedVector3Array([Vector3(-20, 0, -20), Vector3(-5, 0, -10), Vector3(10, 0, 4), Vector3(-3, 0, 12)])
	check(_walk_both(true, route, false, 600) > 300, "he walked natively")


func test_and_sliding_into_cover() -> void:
	var route := PackedVector3Array([Vector3(-15, 0, -14), Vector3(-6, 0, -14), Vector3(-2, 0, -12)])
	_walk_both(false, route, true, 200)


## Shut doors on his way: the native step asks only the square he's on before
## it walks on by itself, and the script's looks round each door as it did.
## Both stop at the same door, open it after as long, and take their looks on
## the same ticks, with the door's square passed, walked into and left behind.
func test_and_a_shut_door_stops_him_as_it_does_in_the_script() -> void:
	var route := PackedVector3Array([Vector3(-18, 0, -8), Vector3(-8, 0, -8), Vector3(8, 0, -8.4), Vector3(9, 0, 8)])
	for held_up: bool in [false, true]:
		var worlds: Array[World] = [_world(false), _world(false)]
		var men: Array[Soldier] = []
		var doors: Array[Structure] = []
		for w in worlds:
			var door := Structure.new()
			door.world = w
			door.position = Vector3(0, 0, -8.2)
			door.yaw = PI / 2.0  # (its doorway across his way)
			door.door_shut = true
			w.add_door(door)
			doors.append(door)
			var s := _man(w, route[0])
			s.path = route
			s.path_i = 1
			s.move_mode = 1
			men.append(s)
		var stood := 0
		var by_script := 0
		for k in 500:
			for j in 2:
				var w := worlds[j]
				w.time = k / 30.0
				w.bind_ground()
				if held_up and k == 20:
					men[j].body.hesit_t = 0.25  # (held up: he doesn't look till he's off again)
				Soldier.native_walk = j == 0
				var was := men[j].position
				men[j]._move_tick_work(1.0 / 30.0, 3.2)
				if j == 0 and was == men[j].position and men[j].door_wait > 0.0:
					stood += 1
				if j == 0 and w.door_cells.has(World.door_cell(was)):
					by_script += 1
			Soldier.native_walk = true
			var a := men[0]
			var b := men[1]
			if a.position != b.position or a.rotation != b.rotation or a.path_i != b.path_i or a._door_t != b._door_t \
					or a.door_wait != b.door_wait or doors[0].door_shut != doors[1].door_shut:
				_fail("tick %d: native %s, looked %s, waits %s; script %s, looked %s, waits %s" % [k, a.position, a._door_t,
						a.door_wait, b.position, b._door_t, b.door_wait])
				break
		check(by_script > 0, "he came by the door's square")
		check(stood > 10, "he stopped at the door")
		check(not doors[0].door_shut, "and opened it")
		check(men[0].position.x > 5.0, "and went on through")
		for d in doors:
			d.free()
		for w in worlds:
			w.free()


## The ground the native step reads is TerrainMap's own cells as they were
## when the soldier loop took them: each change reads changed from the next
## hold, a change through the map's own writers lets them go at once (the step
## is then the script's), and nothing is held once it's let go.
func test_the_ground_it_reads_is_the_maps_own() -> void:
	var w := _world(false)
	w.bind_ground()
	var p := Vector3(10.5, 0, 10.5)
	eq(w.ground_view.foot_mul(p), w.terrain.speed_mul(p, false), "open ground")
	for change: Callable in [
			func() -> void: w.terrain.base[w.terrain.idx_of(p)] = TerrainMap.MUD,
			func() -> void: w.terrain.woods[w.terrain.idx_of(p)] = 3,
			func() -> void: w.terrain.riprap[w.terrain.idx_of(p)] = 1,
			func() -> void: w.terrain.base[w.terrain.idx_of(p)] = TerrainMap.ROAD,
			func() -> void: w.terrain.rubble[w.terrain.idx_of(p)] = 1,
			func() -> void: w.terrain.base[w.terrain.idx_of(p)] = TerrainMap.SHALLOW,
			func() -> void: w.terrain.ford[w.terrain.idx_of(p)] = 1]:
		change.call()
		w.bind_ground()
		eq(w.ground_view.foot_mul(p), w.terrain.speed_mul(p, false), "kind %d" % w.terrain.kind_at(p))
	w.terrain.trench[w.terrain.idx_of(p)] = 1
	w.bind_ground()
	eq(w.ground_view.foot_mul(p), -1.0, "trench ground is the scripts'")
	check(w.ground_view.still_the_maps(w.terrain.base, w.terrain.ford, w.terrain.trench, w.terrain.crater,
			w.terrain.rubble, w.terrain.riprap, w.terrain.woods, w.terrain.slopes), "held: the map's own cells")
	w.terrain.refresh_cells(PackedInt32Array([w.terrain.idx_of(p)]))
	check(not w.ground_view.is_held(), "the map's writer lets them go")
	eq(w.ground_view.foot_mul(Vector3.ZERO), -1.0, "let go: nothing")
	w.bind_ground()
	var q := Vector3(40.5, 0, 40.5)
	w.terrain.crater[w.terrain.idx_of(q)] = 1
	w.terrain._refresh_cell(w.terrain.idx_of(q))
	check(not w.ground_view.is_held(), "a cell refreshed lets them go")
	w.free()
