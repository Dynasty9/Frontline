extends UnitTest
## Vehicles don't drive through each other: one keeps its distance behind
## another, stops against its hull or slides along it (HullContact.settle).


func _world() -> World:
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
	w.terrain.install_landform(heights)
	w.nav.recompute_all()
	return w


func _tank(w: World, at: Vector3, yaw := 0.0) -> Vehicle:
	var v := Vehicle.new()
	v.world = w
	v.eid = 900 + w.vehicles.size()
	v.vkind = "tank"
	v.vdef = Defs.VEHICLES["tank"]
	v.position = at
	v.rotation.y = yaw
	w.vehicles.append(v)
	return v


func _clear_up(w: World) -> void:
	for v in w.vehicles:
		v.free()
	w.free()


func _depth(a: Vehicle, b: Vehicle) -> float:
	var ha := Vector2(a._hull_size().x, a._hull_size().z) * 0.5
	var hb := Vector2(b._hull_size().x, b._hull_size().z) * 0.5
	return Defs.obb_depth(Vector2(a.position.x, a.position.z), ha, a.rotation.y, Vector2(b.position.x, b.position.z), hb, b.rotation.y)


## A tick's move, then what the hull meets.
func _go(v: Vehicle, by: Vector3, turn := 0.0) -> void:
	v.world.sim_ticks += 1
	var from := v.position
	var yaw := v.rotation.y
	v.speed = by.length()
	v.position += by
	v.rotation.y += turn
	v.hull.settle(from, yaw, true)


func test_a_hull_stops_against_another_and_slides_along_it() -> void:
	var w := _world()
	var there := _tank(w, Vector3.ZERO)
	var long: float = there._hull_size().z
	var wide: float = there._hull_size().x
	var v := _tank(w, Vector3(0.0, 0.0, -long - 1.0))
	for i in 20:
		_go(v, Vector3(0.0, 0.0, 0.2))
	assert(_depth(v, there) <= HullContact.GRAZE + 0.01, "nose to tail it stops against it (%.2f m in)" % _depth(v, there))
	assert(v.hull.met == there, "and knows what it met")
	assert(v.position.z < -long + 0.2, "it hasn't gone on through")
	# alongside, edging in: it goes on along the other's side
	v.position = Vector3(wide + 0.1, 0.0, -2.0)
	for i in 20:
		_go(v, Vector3(-0.05, 0.0, 0.2))
	assert(v.position.z > 1.5, "it slides along its side (got to %.1f)" % v.position.z)
	assert(_depth(v, there) <= HullContact.GRAZE + 0.01, "without going into it")
	# turning on the spot beside it
	v.position = Vector3(wide + 0.1, 0.0, 0.0)
	for i in 30:
		_go(v, Vector3.ZERO, 0.03)
	assert(_depth(v, there) <= HullContact.GRAZE + 0.01, "its tail doesn't swing into it")
	_clear_up(w)


func test_one_already_inside_another_can_drive_out() -> void:
	var w := _world()
	var there := _tank(w, Vector3.ZERO)
	var v := _tank(w, Vector3(0.5, 0.0, -2.0))
	var from := v.position.z
	for i in 60:
		_go(v, Vector3(0.0, 0.0, -0.2))
	assert(v.position.z < from - 10.0, "it backs out freely")
	assert(_depth(v, there) < 0.0, "and stands clear")
	_clear_up(w)


## Nearer than its gap behind one that's moving, a driver drops back.
func test_a_driver_too_close_behind_drops_back() -> void:
	var w := _world()
	var ahead := _tank(w, Vector3.ZERO)
	ahead.speed = 6.0
	var fwd := Defs.dir_of(0.0)
	var v := _tank(w, -fwd * (ahead._hull_size().z + 0.5))
	v.speed = 6.0
	var others: Array[Vehicle] = [ahead]
	var close := v.driver.traffic_limit(fwd, 10.0, others)
	assert(close < 2.0, "half a metre off its tail it all but stops (%.1f m/s)" % close)
	v.position = -fwd * (ahead._hull_size().z + 2.5)
	near(v.driver.traffic_limit(fwd, 10.0, others), 5.4, 0.01, "at its gap it keeps station")
	_clear_up(w)


## Two that meet head-on draw aside, each to his right, while there's still
## room: turning only once they were nose to nose, both stopped dead and the
## columns behind them ran up.
func test_two_meeting_head_on_pass_without_stopping() -> void:
	var w := _world()
	var south := Defs.dir_of(0.0)
	var pair: Array[Vehicle] = [_tank(w, -south * 26.0), _tank(w, south * 26.0, PI)]
	var roads: Array[PackedVector3Array] = [PackedVector3Array([south * 28.0]), PackedVector3Array([-south * 28.0])]
	var met := 0
	var slowest := INF
	for tick in 330:
		w.sim_ticks += 1
		for k in 2:
			var v := pair[k]
			var from := v.position
			var yaw := v.rotation.y
			v.driver.follow(roads[k], 0, 1.0 / 30.0, 6.0)
			v.hull.settle(from, yaw, true)
			met += int(v.hull.met != null)
		if tick > 60 and pair[0].position.dot(south) < 12.0:
			slowest = minf(slowest, minf(pair[0].speed, pair[1].speed))
	assert(pair[0].position.dot(south) > 12.0 and pair[1].position.dot(south) < -12.0, "both get by (%.1f, %.1f)" % [pair[0].position.dot(south), pair[1].position.dot(south)])
	assert(met == 0, "without their hulls meeting (%d ticks)" % met)
	assert(slowest > 2.0, "or either having to stop (%.1f m/s)" % slowest)
	_clear_up(w)
