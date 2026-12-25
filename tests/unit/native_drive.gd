extends UnitTest
## A vehicle's drive down an open road runs natively (HullStep), with the same
## sums as the GDScript it stands in for (VehicleDriver.follow): the same tick
## driven both ways, from thousands of places among other vehicles, walls and
## kinds of ground, ends in the same place, heading and speed, to the bit.


func _world(rng: RandomNumberGenerator) -> World:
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
	var heights := PackedFloat32Array()
	heights.resize(17 * 17)
	for z in 17:
		for x in 17:
			heights[z * 17 + x] = sin(x * 0.7) * 2.0 + cos(z * 0.5) * 1.5
	w.terrain.install_landform(heights)
	for x in 64:
		w.terrain.base[20 * 64 + x] = TerrainMap.ROAD
		w.terrain.base[30 * 64 + x] = TerrainMap.MUD
		w.terrain.woods[40 * 64 + x] = 1
	w.nav.recompute_all()
	for k in 60:
		var i := rng.randi_range(0, 64 * 64 - 1)
		w.nav.vkind[i] = Nav.SOLID
		w.nav.tkind[i] = Nav.SOLID if k % 2 else Nav.FREE
		w.nav.sync_cell(i)
	return w


func _vehicle(w: World, kind: String) -> Vehicle:
	var v := Vehicle.new()
	v.world = w
	v.eid = 900 + w.vehicles.size()
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	w.vehicles.append(v)
	return v


## Where a tick's drive left it.
func _state(v: Vehicle, i: int) -> Array:
	return [i, v.position, v.rotation.y, v.speed, v.yaw_rate, v.velocity, v.rev, v.grounded_at]


func test_both_ways_of_driving_end_in_the_same_place() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var w := _world(rng)
	for kind: String in ["tank", "truck", "technical", "btr", "tank", "truck", "technical", "humvee"]:
		_vehicle(w, kind)
	var native := 0
	var passed := 0
	var dt := 1.0 / 30.0
	for round_n in 500:
		for v in w.vehicles:
			v.position = Vector3(rng.randf_range(-24.0, 24.0), 0.0, rng.randf_range(-24.0, 24.0))
			v.position.y = w.terrain.landform.height(v.position)
			v.rotation.y = rng.randf_range(-PI, PI)
			v.speed = 0.0 if rng.randf() < 0.4 else rng.randf_range(-2.0, 12.0)
		w.sim_ticks += 1
		for v in w.vehicles:
			# a road that sets off more or less ahead of it
			var road := PackedVector3Array()
			var at := v.position
			var way := v.rotation.y
			for leg in rng.randi_range(1, 4):
				way += rng.randf_range(-0.9, 0.9)
				at += Defs.dir_of(way) * rng.randf_range(1.0, 14.0)
				road.append(at)
			var from := v.position
			var yaw := v.rotation.y
			var speed := v.speed
			var turning := rng.randf_range(-0.4, 0.4)
			var cap := INF if rng.randf() < 0.8 else rng.randf_range(1.0, 6.0)
			var ends: Array = []
			for by_hand: bool in [true, false]:
				v.position = from
				v.rotation.y = yaw
				v.speed = speed
				v.yaw_rate = turning
				v.velocity = Vector3.ZERO
				v.column.cap = cap
				v.driver._plan = VehicleDriver.TurnPlan.FWD
				if by_hand:
					v.driver._plan_sig = Vector4.INF
				VehicleDriver.native_drive = not by_hand
				if by_hand:
					ends.append(_state(v, v.driver.follow(road, 0, dt, v._top_speed)))
					if v.driver._plan != VehicleDriver.TurnPlan.FWD:
						break  # (a turn to plan first: always the script's)
				else:
					var i := v.driver._down_the_road(road, 0, dt, v._top_speed * v.driver._going(from, v.is_tracked()))
					if i >= 0:
						native += 1
						passed += int(v.driver.others_ahead(Defs.dir_of(yaw)).size() > 0)
						eq(_state(v, i), ends[0], "%s, round %d" % [v.vkind, round_n])
			# (put back for the next one to mind)
			v.position = from
			v.rotation.y = yaw
			v.speed = speed
	VehicleDriver.native_drive = true
	check(native > 1500, "most drives are native (%d)" % native)
	check(passed > 100, "some with others ahead (%d)" % passed)
	for v in w.vehicles:
		v.free()
	w.vehicles.clear()
	w.free()


## Standing where it was set down, a tick changes nothing but its velocity.
func test_one_standing_stays_put() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var w := _world(rng)
	var v := _vehicle(w, "tank")
	v.grounded_at = v.position
	v.velocity = Vector3.ONE
	v.driver._coast(1.0 / 30.0)
	eq([v.position, v.velocity], [Vector3.ZERO, Vector3.ZERO], "it stands where it stood")
	v.free()
	w.vehicles.clear()
	w.free()
