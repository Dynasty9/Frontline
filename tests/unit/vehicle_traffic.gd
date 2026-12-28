extends UnitTest
## A driver gathers the vehicles about him once a tick and asks where each is
## before whether it's off the ground: he steers round, and keeps his distance
## behind, exactly those he did when each look gathered its own.


func _small_world() -> World:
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
	return w


func _vehicle(w: World, kind: String, rng: RandomNumberGenerator) -> Vehicle:
	var v := Vehicle.new()
	v.world = w
	v.eid = 900 + w.vehicles.size()
	v.team = rng.randi_range(0, 1)
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	w.vehicles.append(v)
	return v


## The same two answers, each look round on its own: [where he steers, his
## speed while he passes, how fast he may go].
func _by_the_book(v: Vehicle, la: Vector3, fwd: Vector3, vmax: float) -> Array:
	var w := v.world
	var me := v._hull_size()
	var side := fwd.cross(Vector3.UP)
	var out := la
	var cap := INF
	var best := INF
	var look := 8.0 + absf(v.speed) * 1.5
	var by_him := w.vehicles_near(v.position + fwd * look * 0.5, look)
	for o in w.vehicles:
		if o == v or o.gone or o.is_air() or (o.position.y - w.ground_y(o.position)) > 1.0:
			continue
		var rel := Defs.flat(o.position - v.position)
		var ahead := rel.dot(fwd)
		var standing: bool = absf(o.speed) < 0.8
		var head_on := not standing and Defs.dir_of(o.rotation.y).dot(fwd) <= -0.7
		if ahead <= 0.5 or ahead > best or (ahead > look + 24.0 if head_on else (ahead > look or not o in by_him)):
			continue
		if not standing and Defs.dir_of(o.rotation.y).dot(fwd) > 0.3:
			continue
		var lat := rel.dot(side)
		var clear: float = (me.x + o._hull_size().x) * 0.5 + 1.0
		if absf(lat) > clear:
			continue
		var go := 1.0
		if standing:
			go = -signf(lat) if absf(lat) > 0.3 else 1.0
			if w.nav.vkind_at(v.position + fwd * ahead + side * go * clear, v.is_tracked()) == Nav.SOLID:
				go = -go
			cap = 3.0
		elif ahead > look and w.nav.vkind_at(v.position + fwd * ahead + side * (lat + clear), v.is_tracked()) == Nav.SOLID:
			continue
		best = ahead
		out = Defs.flat(v.position) + fwd * maxf(ahead, 4.0) + side * (lat + go * clear)
	var lim := vmax
	look = 6.0 + absf(v.speed) * 1.8
	for o in w.vehicles_near(v.position + fwd * look * 0.5, look):
		if o == v or o.gone or o.is_air() or (o.position.y - w.ground_y(o.position)) > 1.0:
			continue
		if Defs.dir_of(o.rotation.y).dot(fwd) < 0.3 or absf(o.speed) < 0.8:
			continue
		var rel := Defs.flat(o.position - v.position)
		var ahead := rel.dot(fwd)
		var oh := o._hull_size()
		if ahead <= 0.0 or absf(rel.dot(side)) > (me.x + oh.x) * 0.5 + 0.8:
			continue
		var gap := ahead - (me.z + oh.z) * 0.5
		lim = minf(lim, maxf(absf(o.speed) * clampf(gap / 2.5, 0.25, 0.9), (gap - 2.5) * 0.9))
	return [out, cap, lim]


func test_one_look_round_gives_way_as_two_did() -> void:
	var w := _small_world()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 400:
		var i := rng.randi_range(0, 64 * 64 - 1)
		w.nav.vkind[i] = Nav.SOLID
		w.nav.tkind[i] = Nav.SOLID if k % 2 else Nav.FREE
	for kind: String in ["tank", "truck", "tank", "technical", "truck", "attack_heli", "tank", "truck", "technical", "tank", "truck", "tank", "technical", "tank"]:
		if Defs.VEHICLES.has(kind):
			_vehicle(w, kind, rng)
	assert(w.vehicles.size() >= World.VGRID_MIN, "enough for the grid of vehicles")
	var steered := 0
	var slowed := 0
	for round_n in 300:
		w.sim_ticks += 1
		for v in w.vehicles:
			v.position = Vector3(rng.randf_range(-24.0, 24.0), 0.0, rng.randf_range(-24.0, 24.0))
			v.position.y = w.ground_y(v.position) + (2.0 if rng.randf() < 0.1 else 0.0)
			v.rotation.y = rng.randf_range(-PI, PI)
			v.speed = 0.0 if rng.randf() < 0.3 else rng.randf_range(-3.0, 14.0)
		for v in w.vehicles:
			var fwd := Defs.dir_of(v.rotation.y)
			var la := v.position + fwd * 9.0
			var want := _by_the_book(v, la, fwd, 12.0)
			var others := v.driver.others_ahead(fwd)
			assert(not v in others, "he isn't in his own way")
			assert(v.driver.avoid(la, fwd, others) == want[0] and v.avoid_cap == want[1], "he steers round the same one")
			assert(v.driver.traffic_limit(fwd, 12.0, others) == want[2], "and keeps the same distance")
			steered += int(want[0] != la)
			slowed += int(want[2] < 12.0)
	assert(steered > 300 and slowed > 100, "there was traffic (%d steered round, %d followed)" % [steered, slowed])
	for v in w.vehicles:
		v.free()
	w.vehicles.clear()
	w.free()


## The point down the road he steers for: so far from him along it, level,
## and the road's end once that's nearer.
func test_the_point_down_the_road() -> void:
	var w := _small_world()
	var v := _vehicle(w, "truck", RandomNumberGenerator.new())
	v.position = Vector3(1.0, 3.0, 2.0)
	var road := PackedVector3Array([Vector3(1.0, 5.0, 8.0), Vector3(1.0, 1.0, 20.0), Vector3(9.0, 0.5, 20.0)])
	assert(v.driver.lookahead(road, 0, 10.0).is_equal_approx(Vector3(1.0, 0.0, 12.0)), "10 m on, along the second leg")
	assert(v.driver.lookahead(road, 0, 60.0) == Vector3(9.0, 0.0, 20.0), "the end of the road")
	v.free()
	w.vehicles.clear()
	w.free()


## The one a crew puts its front plate towards: the nearest enemy its side can
## see that could knock it out.
func test_the_threat_a_crew_watches() -> void:
	var w := _small_world()
	var rng := RandomNumberGenerator.new()
	var me := _vehicle(w, "tank", rng)
	me.team = 0
	var friend := _vehicle(w, "tank", rng)
	friend.team = 0
	friend.position = Vector3(3, 0, 0)
	var lorry := _vehicle(w, "truck", rng)
	lorry.team = 1
	lorry.vis_mask = 1
	lorry.position = Vector3(5, 0, 0)
	var unseen := _vehicle(w, "tank", rng)
	unseen.team = 1
	unseen.vis_mask = 0
	unseen.position = Vector3(7, 0, 0)
	var far := _vehicle(w, "tank", rng)
	far.team = 1
	far.vis_mask = 1
	far.position = Vector3(20, 0, 0)
	w._rebuild_uhash()
	assert(VehicleBrain._threat_near(me, 60.0) == far, "the tank it can see, not a friend, a lorry or one nobody has seen")
	assert(VehicleBrain._threat_near(me, 15.0) == null, "nor one out of reach")
	for v in w.vehicles:
		v.free()
	w.vehicles.clear()
	w.free()
