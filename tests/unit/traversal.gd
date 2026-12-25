extends UnitTest
func test_terrain_traversal_keeps_movement_classes_and_water_crossings_safe() -> void:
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
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	# A uniform 29-degree ramp admits tracks and infantry, but not wheels.
	var heights := PackedFloat32Array()
	heights.resize(17 * 17)
	for z in 17:
		for x in 17:
			heights[z * 17 + x] = x * 4.0 * 0.55
	w.terrain.install_landform(heights)
	var c := Vector3(0.5, 0, 0.5)
	assert(w.nav.walkable(c))
	assert(w.nav.vkind_at(c) == Nav.SOLID)
	assert(w.nav.vkind_at(c, true) == Nav.FREE)
	w.nav.finalize()
	assert(w.nav.find_path(Vector3(-10, 0, 0), Vector3(10, 0, 0), true).is_empty())
	assert(not w.nav.find_path(Vector3(-10, 0, 0), Vector3(10, 0, 0), true, -1, 0, true).is_empty())
	var tank := Vehicle.new()
	tank.world = w
	tank.vkind = "tank"
	tank.vdef = Defs.VEHICLES.tank
	tank.position = c
	tank.hull.move_by(Vector3(2, 0, 0), 0.5)
	assert(tank.position.x > c.x + 0.9, "Tracked movement uses its own grid")
	var routed := [false]
	w.nav.request_path(tank, tank.position + Vector3(2, 0, 0), true, 0, 0, func(points: PackedVector3Array): routed[0] = not points.is_empty())
	assert(routed[0], "Queued vehicle routes select the tracked graph")
	tank.free()
	var truck := Vehicle.new()
	truck.world = w
	truck.vkind = "supply"
	truck.vdef = {"base": "supply"}
	truck.position = c
	truck.hull.move_by(Vector3(2, 0, 0), 0.5)
	assert(truck.position.x == c.x, "Supply trucks cannot bypass forbidden terrain")
	truck.free()
	# A narrow ridge beside a flat centre still blocks a hull's footprint.
	assert(w.terrain.vehicle_slopes.size() == 4096)
	for i in w.terrain.slopes.size():
		assert(w.terrain.vehicle_slopes[i] >= w.terrain.slopes[i])
	w.free()
	_footprint()
	_water()
	_regions()
	_corners()


func _water() -> void:
	var w := World.new()
	w.srv = true
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	# Deliberately label a deep bed shallow: actual depth must still win.
	for z in 64:
		for x in range(30, 34):
			w.terrain.base[z * 64 + x] = TerrainMap.SHALLOW
	for z in 128:
		for x in range(60, 68):
			w.terrain.dh[z * 128 + x] = -2.0
	for z in 64:
		for x in range(30, 34):
			w.nav.terrain_changed(z * 64 + x)
	var a := Vector3(-4.5, 0, 0.5)
	var b := Vector3(4.5, 0, 0.5)
	assert(not w.nav.walkable(Vector3(0.5, 0, 0.5)))
	assert(not w.nav.can_step(a, b), "A long tick cannot jump across deep water")
	assert(not w.nav.can_step(a, b, true), "Vehicle steps also check the whole crossing")
	w.nav.finalize()
	assert(w.nav.find_path(a, b).is_empty(), "Disconnected shores reject routes")
	var man := Soldier.new()
	man.world = w
	man.eid = 123
	man.position = a
	man.path = PackedVector3Array([b])
	man._move_tick(2.0, 8.0)
	assert(man.position == a, "An old route cannot walk through a newly deep channel")
	w.nav.cancel_path(man.eid)
	man.unhide(Vector3(0.5, 0, 0.5))
	assert(w.nav.walkable(man.position), "Disembarking finds a safe bank")
	man.free()
	# A ford and a bridge are both valid crossings, without changing the other water.
	for z in range(60, 68):
		for x in range(60, 68):
			w.terrain.dh[z * 128 + x] = -0.85
	for z in range(31, 33):
		for x in range(30, 34):
			w.nav.terrain_changed(z * 64 + x)
	while w.nav.hnav_i.has_work():
		w.nav.update_hier(100)
	assert(w.nav.can_step(a, b))
	assert(not w.nav.find_path(a, b).is_empty(), "Opening a ford updates connectivity")
	assert(w.water.depth_at(Vector3(0.5, 0, 0.5)) < WaterMap.MAX_WADE_DEPTH)
	var wader := Soldier.new()
	wader.world = w
	wader.position = Vector3(0.5, -0.85, 0.5)
	wader.posture = Soldier.Post.PRONE
	wader.suppression = 90.0
	# Entering water cancels a pending clearance maneuver before it moves the soldier.
	var before_wade := wader.position
	wader._prone_back_goal = wader.position + Vector3(0, 0, 0.5)
	wader._prone_back_speed = 0.4
	wader._prone_settle = 0.2
	wader._weapon_tick(0.03, false, Soldier.FireMode.NORMAL)
	assert(wader.posture == Soldier.Post.STAND, "Suppression cannot make a wading soldier lie underwater")
	assert(wader.position == before_wade and wader._prone_back_goal == Vector3.INF and wader._prone_back_speed == 0.0 and wader._prone_settle == 0.0, "Water must cancel the pending prone retreat before stepping")
	wader.free()
	w.water.deck.resize(4096)
	var bridge := Vector3(0.5, 0, 5.5)
	var idx := w.terrain.idx_of(bridge)
	w.terrain.base[idx] = TerrainMap.WATER
	w.water.deck[idx] = 1
	w.nav.terrain_changed(idx)
	assert(w.nav.walkable(bridge) and is_zero_approx(w.water.depth_at(bridge)), "Bridge decks override submerged beds")
	w.water.deck[idx] = 0
	w.nav.terrain_changed(idx)
	assert(not w.nav.walkable(bridge), "Removing a bridge closes the crossing")
	w.free()


func _regions() -> void:
	var grid := NavRaster.new(8)
	for y in 8:
		grid.set_point_solid(Vector2i(4, y), true)
	grid.build_regions()
	assert(grid.disconnected(Vector2i(1, 1), Vector2i(6, 1)))
	grid.set_point_solid(Vector2i(4, 3), false)
	assert(not grid.disconnected(Vector2i(1, 1), Vector2i(6, 1)), "A new passage merges regions immediately")
	grid.set_point_solid(Vector2i(4, 3), true)
	assert(grid.reference_grid().get_id_path(Vector2i(1, 1), Vector2i(6, 1)).is_empty())


func _footprint() -> void:
	var w := World.new()
	w.srv = true
	w.settings = {"seed": 1}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	var heights := PackedFloat32Array()
	heights.resize(17 * 17)
	for z in 17:
		for x in 17:
			heights[z * 17 + x] = 10.0 if x >= 9 else 0.0
	w.terrain.install_landform(heights)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	var p := Vector3(-1.5, 0, 0.5)
	var i := w.terrain.idx_of(p)
	w.nav.terrain_changed(i)
	assert(w.terrain.slopes[i] < Nav.WHEEL_SLOPE, "The centre of the hull is flat")
	assert(w.nav.vkind_at(p, true) == Nav.SOLID, "The adjacent cliff still blocks the hull footprint")
	w.free()


## A blocked cell, for every movement class (as a wall or a cliff leaves it).
func _block(w: World, c: Vector2i) -> void:
	var i := c.y * Nav.N + c.x
	w.nav.ikind[i] = Nav.SOLID
	w.nav.vkind[i] = Nav.SOLID
	w.nav.tkind[i] = Nav.SOLID
	w.nav.sync_cell(i)
	for g: NavRaster in [w.nav.inf, w.nav.veh, w.nav.tracked]:
		g.set_point_solid(c, true)
	for h: HNav in [w.nav.hnav_i, w.nav.hnav_v, w.nav.hnav_t]:
		h.mark_dirty(c)


## Going past a blocked cell's corner is allowed; going through it, or
## between two blocked cells that meet at a corner, is not. And the planner
## smooths routes by the same rule the men walk and the crews drive by, so
## no route it hands out has a leg they then refuse (they'd ask for the same
## route again and never move).
func _corners() -> void:
	var w := World.new()
	w.srv = true
	w.settings = {"seed": 5}
	w.rng.seed = int(OS.get_environment("FL_TRAVERSAL_SEED")) if OS.has_environment("FL_TRAVERSAL_SEED") else 5
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	_block(w, Vector2i(32, 32))  # the cell from (0, 0) to (1, 1)
	var past := [Vector3(0.98, 0, 1.12), Vector3(1.12, 0, 0.98)]  # by its corner, outside it
	var through := [Vector3(0.88, 0, 1.02), Vector3(1.02, 0, 0.88)]  # across its corner
	for vehicle in [false, true]:
		assert(w.nav.can_step(past[0], past[1], vehicle), "Passing a blocked cell's corner is a step a unit can take")
		assert(not w.nav.can_step(through[0], through[1], vehicle), "Cutting through a blocked cell's corner is not")
		assert(w.nav._line_free(past[0], past[1], vehicle) and not w.nav._line_free(through[0], through[1], vehicle), "Smoothing judges corners as movement does")
	_block(w, Vector2i(33, 33))
	for vehicle in [false, true]:
		assert(not w.nav.can_step(past[0], past[1], vehicle), "Nobody slips between two blocked cells meeting at a corner")
	# scattered obstacles: every leg of every route is one the unit can take
	for k in 260:
		_block(w, Vector2i(w.rng.randi_range(4, 59), w.rng.randi_range(4, 59)))
	w.nav.finalize()
	for mode in 3:
		var vehicle := mode > 0
		var tracks := mode == 2
		var g: NavRaster = w.nav.tracked if tracks else (w.nav.veh if vehicle else w.nav.inf)
		var routes := 0
		for k in 200:
			var a := Vector2i(w.rng.randi_range(4, 59), w.rng.randi_range(4, 59))
			var b := Vector2i(w.rng.randi_range(4, 59), w.rng.randi_range(4, 59))
			if g.is_point_solid(a) or g.is_point_solid(b):
				continue
			var from := w.nav.center(a) + Vector3(0.21, 0, -0.17)
			var pts := w.nav.find_path(from, w.nav.center(b), vehicle, -1, 0.0, tracks)
			if pts.is_empty():
				continue
			routes += 1
			var prev := from
			for q in pts:
				assert(w.nav.can_step(prev, q, vehicle, tracks), "Route leg %s -> %s (%s) must be one the unit can take" % [prev, q, ["foot", "wheels", "tracks"][mode]])
				prev = q
		assert(routes > 100, "Most trips across scattered obstacles find a route")
	w.free()


## Nav.can_step answers most steps natively (NavCells.step) and leaves the
## rest to its sweep: wherever the native check answers, the sweep agrees,
## over men, wheels and tracks, blocked cells and water, long looks and short
## steps. A vehicle's is left to the sweep only where it comes to water.
func test_native_step_check_agrees_with_the_sweep() -> void:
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
	w.settings = {"seed": 7}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 120:  # ponds and shallows, labelled on the ground and worked out by Nav
		var i := rng.randi_range(0, 64 * 64 - 1)
		w.terrain.base[i] = TerrainMap.WATER if rng.randf() < 0.5 else TerrainMap.SHALLOW
		w.nav.terrain_changed(i)
	for k in 260:  # blocked for some movers and not others
		var i := rng.randi_range(0, 64 * 64 - 1)
		var roll := rng.randi_range(0, 3)
		w.nav.ikind[i] = Nav.SOLID if roll == 0 else Nav.FREE
		w.nav.vkind[i] = Nav.SOLID if roll <= 1 else Nav.FREE
		w.nav.tkind[i] = Nav.SOLID if roll <= 2 else Nav.FREE
		w.nav.sync_cell(i)
	var decided := 0
	var clear := 0
	var long_looks := 0
	for k in 30000:
		var a := Vector3(rng.randf_range(-33.0, 33.0), 0, rng.randf_range(-33.0, 33.0))
		var length := rng.randf_range(0.0, 1.5) if k % 4 != 0 else rng.randf_range(0.0, 18.0)
		var turn := rng.randf_range(0.0, TAU)
		var b := a + Vector3(cos(turn), 0, sin(turn)) * length
		if k % 50 == 0:
			b = Vector3(floorf(a.x) + 1.0, 0, floorf(a.z) + 1.0)  # (exactly through a corner)
		var vehicle := k % 3 != 0
		var tracks := vehicle and k % 2 == 0
		var plain: int = w.nav.step_cells.step(a, b, vehicle, tracks)
		if plain == 2:
			assert(not vehicle or _line_meets_water(w, a, b), "Only water leaves a vehicle's look to the sweep: %s -> %s" % [a, b])
			continue
		decided += 1
		clear += int(plain == 1)
		long_looks += int(vehicle and length > 7.0)
		assert((plain == 1) == w.nav._sweep(a, b, vehicle, tracks), "The native step check must agree with the sweep: %s -> %s (vehicle %s, tracks %s)" % [a, b, vehicle, tracks])
	assert(decided > 24000 and clear > 16000, "Most steps are answered natively (%d of 30000, %d clear)" % [decided, clear])
	assert(long_looks > 1500, "A vehicle's long looks ahead are too (%d)" % long_looks)


func _line_meets_water(w: World, a: Vector3, b: Vector3) -> bool:
	var steps := maxi(1, ceili(Vector2(b.x - a.x, b.z - a.z).length() * 2.0))
	for j in range(1, steps + 1):
		if w.terrain.kind_at(a.lerp(b, float(j) / steps)) in [TerrainMap.WATER, TerrainMap.SHALLOW]:
			return true
	return false


## Nav._line_free walks a route's smoothing lines natively (NavCells.line)
## unless they meet water: wherever the native walk answers, the script's
## walk agrees, over men, wheels and tracks, every kind of cell that isn't
## free, fires, corners and lines up to twenty metres.
func test_native_line_check_agrees_with_the_walk() -> void:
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
	w.settings = {"seed": 7}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for k in 40:
		var i := rng.randi_range(0, 64 * 64 - 1)
		w.terrain.base[i] = TerrainMap.WATER if rng.randf() < 0.5 else TerrainMap.SHALLOW
		w.nav.terrain_changed(i)
	for k in 90:  # low, slow and blocked, for some movers and not others
		var i := rng.randi_range(0, 64 * 64 - 1)
		w.nav.ikind[i] = rng.randi_range(0, 3)
		w.nav.vkind[i] = rng.randi_range(0, 3)
		w.nav.tkind[i] = rng.randi_range(0, 3)
		w.nav.sync_cell(i)
	for k in 30:  # fires
		var i := rng.randi_range(0, 64 * 64 - 1)
		w.nav.heat[i] = 1
		w.nav.sync_cell(i)
	var decided := 0
	var clear := 0
	for k in 20000:
		var a := Vector3(rng.randf_range(-31.0, 31.0), 0, rng.randf_range(-31.0, 31.0))
		var turn := rng.randf_range(0.0, TAU)
		var b := a + Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(0.0, 20.0)
		if k % 50 == 0:
			b = Vector3(floorf(a.x) + 3.0, 0, floorf(a.z) + 3.0)  # (exactly through corners)
		var vehicle := k % 3 != 0
		var tracks := vehicle and k % 2 == 0
		var ca := w.nav.cell_of(a)
		var mind_fire := not vehicle and w.nav.heat[ca.y * Nav.N + ca.x] == 0
		var plain: int = w.nav.step_cells.line(a, b, vehicle, tracks, mind_fire)
		if plain == 2:
			continue
		decided += 1
		clear += int(plain == 1)
		assert((plain == 1) == w.nav._line_walk(a, b, vehicle, tracks, mind_fire, false), "The native line check must agree with the walk: %s -> %s (vehicle %s, tracks %s)" % [a, b, vehicle, tracks])
	assert(decided > 8000 and clear > 2000, "Most lines are answered natively (%d of 20000, %d clear)" % [decided, clear])
	w.free()


## A squad's open ground is asked for in one call (NavCells.places_round):
## every cell of the square it answers, plainly or by leaving it to the
## scripts, is what asking of that cell by itself says, in the middle of the
## map and cut off at its edge, among walls, water and fires.
func test_the_ground_round_a_squad_is_what_each_cell_says() -> void:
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
	w.settings = {"seed": 7}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for k in 60:
		var i := rng.randi_range(0, 64 * 64 - 1)
		w.terrain.base[i] = TerrainMap.WATER if rng.randf() < 0.5 else TerrainMap.SHALLOW
		w.nav.terrain_changed(i)
	for k in 200:
		var i := rng.randi_range(0, 64 * 64 - 1)
		w.nav.ikind[i] = rng.randi_range(0, 3)
		w.nav.sync_cell(i)
	for k in 60:
		var i := rng.randi_range(0, 64 * 64 - 1)
		w.nav.heat[i] = 1
		w.nav.sync_cell(i)
	var clear := 0
	var asked := 0
	var wrong := 0
	for k in 600:
		var c := Vector3(rng.randf_range(-32.0, 32.0), rng.randf_range(0.0, 3.0), rng.randf_range(-32.0, 32.0))
		if k % 3 == 0:
			c = w.nav.center(w.nav.cell_of(c))
		var radius := 6.5 if k % 2 == 0 else 5.5
		var got := w.nav.places_round(c, radius)
		var mid := w.nav.cell_of(c)
		var reach := ceili(radius)
		var n := 0
		for z in range(maxi(0, mid.y - reach), mini(64, mid.y + reach + 1)):
			for x in range(maxi(0, mid.x - reach), mini(64, mid.x + reach + 1)):
				var q := w.nav.center(Vector2i(x, z))
				var off := q - c
				off.y = 0.0
				var there := off.length_squared() <= radius * radius and w.nav.walkable(q) and w.nav._line_free(c, q, false)
				var said := got[n]
				n += 1
				if said == 2:
					asked += 1
				elif (said == 1) != there:
					wrong += 1
				clear += int(said == 1)
		eq(got.size(), n, "an answer for each cell of the square")
	eq(wrong, 0, "cells the one call answers otherwise than asking of each")
	check(clear > 8000 and asked > 0, "it finds ground, and leaves some to the scripts (%d clear, %d left)" % [clear, asked])
	w.free()
