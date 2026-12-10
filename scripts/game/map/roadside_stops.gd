class_name RoadsideStops
extends RefCounted
## What a premade map's country roads have beside them besides farms (maps/
## <key>.json "stops"): a filling station with its canopy, pumps and price
## sign; a roadside store with its car park; a billboard facing the
## traffic. Each is given by where it stands, near a road; it faces the
## nearest road from the side it's on. Pairs in the file keep both sides'
## country the same. From a stream of their own, after the farms.

const ROAD_HALF := 3.0  # a country road's half-width (TownGen._road_width_at)


static func lay(tg: TownGen, stops: Array, seed_value: int) -> void:
	var own := RandomNumberGenerator.new()
	own.seed = seed_value * 31 + 977
	var keep := tg.rng
	tg.rng = own
	var brand := own.randi() % BuildingRoadside.BRANDS.size()
	for e: Dictionary in stops:
		var c := Vector3(float(e.c.x), 0, float(e.c.y))
		var at := _nearest(tg, c)
		if at.is_empty():
			continue
		var q: Vector3 = at[0]
		var t: Vector3 = TrenchNet.snap_dir(at[1])
		var n := TownGen._perp(t)
		if (c - q).dot(n) < 0.0:
			n = -n
		var base := q + n * (ROAD_HALF + 1.5)
		match String(e.get("kind", "fuel")):
			"fuel":
				if _fuel(tg, base, n, t, brand):
					tg.world.stat("roadside_fuel")
				# (the next one along is another company's)
				brand = (brand + 1) % BuildingRoadside.BRANDS.size()
			"store":
				if _store(tg, base, n, t):
					tg.world.stat("roadside_store")
			"billboard":
				_billboard(tg, base, n, t)
	tg.rng = keep


## The nearest point on any road to c, and the road's way there: [point,
## direction] ([] if no road comes within 60 m).
static func _nearest(tg: TownGen, c: Vector3) -> Array:
	var best := 60.0
	var out := []
	for poly: PackedVector3Array in tg.world.roads[2]:
		for i: int in range(0, poly.size() - 1):
			var a := Defs.flat(poly[i])
			var b := Defs.flat(poly[i + 1])
			var ab := b - a
			var len2 := ab.length_squared()
			if len2 < 0.01:
				continue
			var f := clampf((c - a).dot(ab) / len2, 0.0, 1.0)
			var p := a + ab * f
			var dd := p.distance_to(c)
			if dd < best:
				best = dd
				out = [p, ab.normalized()]
	return out


## A filling station: the forecourt off the road, the canopy over two pump
## islands nearest it, the shop behind, the price sign at the road's edge
## where the traffic sees it coming. All of it or none: no room, no station.
static func _fuel(tg: TownGen, base: Vector3, n: Vector3, t: Vector3, brand: int) -> bool:
	var mg: MapGen = tg.mg
	var axis := atan2(n.x, n.z)
	var fc := base + n * 11.0
	if not mg._is_free(fc, Vector2(14.0, 11.0), axis, 0.5) or tg._road_dist(fc, 12.0) < 12.0:
		return false
	var shop := base + n * 18.2 + t * 5.0
	var entrances: Array[Vector3] = []
	var plan := tg._plan(shop, 10.0, 7.0, 0.0, true)
	plan.erase("storeys")
	plan["flat"] = true
	if not mg._house(shop, 10.0, 7.0, axis, 1.0, false, 0.15, entrances, false, plan):
		return false
	tg._d("awning", shop - n * 3.5, axis, Vector3(9.4, int(plan.get("color", -1)) + 1, tg.rng.randi() % 5))
	# (the apron runs on up to the road's edge, as a station's does: no verge
	# between the pumps and the traffic)
	var apron := fc - n * 0.75
	tg._d("forecourt", apron, axis, Vector3(28.0, 0, 23.5))
	tg._pave(apron, axis, Vector3(28.0, 0, 23.5))
	var cc := base + n * 7.0 - t * 2.0
	tg._d("fuel_canopy", cc, axis, Vector3(brand, 15.0, 9.0))
	for z: float in [-1.9, 1.9]:
		tg._d("fuel_island", cc + n * z, axis, brand)
	tg._d("fuel_pylon", base + n * 0.6 - t * 12.5, TownGen.yaw_along(n), brand)
	tg._reserve(fc, Vector2(14.0, 11.0), axis)
	# a car or two left at the pumps, one by the shop
	var car_yaw := axis + PI * 0.5
	for z: float in [-3.8, 0.0, 3.8]:
		if tg.rng.randf() < 0.4:
			mg._try("car", cc + n * z + t * tg.rng.randf_range(-3.0, 3.0), car_yaw + (PI if tg.rng.randf() < 0.5 else 0.0), -1, {"variant": tg.rng.randi() % 5})
	if tg.rng.randf() < 0.6:
		mg._try("car", base + n * 18.0 - t * 8.5, axis + PI, -1, {"variant": tg.rng.randi() % 5})
	tg._d("bins", shop - n * 2.2 + t * 6.2, axis, 21)
	return true


## A store on the road out: a broad single shop with its car park in front,
## the hedge and fences of its plot round the back.
static func _store(tg: TownGen, base: Vector3, n: Vector3, t: Vector3) -> bool:
	var mg: MapGen = tg.mg
	var axis := atan2(n.x, n.z)
	if not mg._is_free(base + n * 13.0, Vector2(13.0, 13.0), axis, 0.5) or tg._road_dist(base + n * 13.0, 9.0) < 9.0:
		return false
	tg._parking(base, n, t, 24.0)
	tg._depth = 14.0
	tg._lot_house(base + n * 11.5, n, t, 18.0, true)
	return true


## A billboard by the road, turned a little toward the traffic coming one way.
static func _billboard(tg: TownGen, base: Vector3, n: Vector3, t: Vector3) -> void:
	var p := base + n * 2.0
	if not tg.mg._is_free(p, Vector2(3.2, 0.6), TownGen.yaw_along(t), 0.3):
		return
	tg._d("hoarding", p, Defs.yaw_of(-n) + (0.35 if tg.rng.randf() < 0.5 else -0.35), 6.0)
	tg.world.stat("roadside_billboard")
