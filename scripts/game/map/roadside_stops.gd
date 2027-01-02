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
		# (square to the road's own line where it stands, a stretch either
		# side, and for a station a straight stretch: a forecourt can't bend
		# with the road, so along a curve it moves to where the road runs
		# straight)
		var t: Vector3 = at[1]
		var line := _straight(tg, q, t, 0.0 if String(e.get("kind", "fuel")) == "fuel" else 1.0)
		if line.is_empty():
			continue
		q = line[0]
		t = line[1]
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


## Where along the road near `q` (running `d`) it runs straightest within
## 48 m either way: [point, its way] ([] if nowhere bends less than
## `slack`, 0 for a station's forecourt and 1 to take the nearest place as it
## is). Straight means the 16 m before and after it turn by under 4 degrees.
static func _straight(tg: TownGen, q: Vector3, d: Vector3, slack: float) -> Array:
	for off: float in [0.0, 8.0, -8.0, 16.0, -16.0, 24.0, -24.0, 32.0, -32.0, 40.0, -40.0, 48.0, -48.0]:
		var here := _nearest(tg, q + d * off)
		if here.is_empty():
			continue
		var p: Vector3 = here[0]
		var dir: Vector3 = here[1]
		var a := _nearest(tg, p - dir * 16.0)
		var b := _nearest(tg, p + dir * 16.0)
		if a.is_empty() or b.is_empty():
			continue
		var pa: Vector3 = a[0]
		var pb: Vector3 = b[0]
		var turn := (p - pa).normalized().dot((pb - p).normalized())
		if turn > cos(deg_to_rad(4.0)) or slack >= 1.0:
			return [p, (pb - pa).normalized()]
	return []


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
## islands nearest it, the shop behind with its parking bays, the price sign
## on the verge island where the traffic sees it coming, the hedge and trees
## round its plot. All of it or none: no room, no station. Laid out in the
## station's own frame: x along the road, z away from it, from `base` on the
## verge line (see BuildingRoadside.APRON_Z).
static func _fuel(tg: TownGen, base: Vector3, n: Vector3, road: Vector3, brand: int) -> bool:
	var mg: MapGen = tg.mg
	var axis := atan2(n.x, n.z)
	# (the frame's +x: the road's way as seen standing on the forecourt facing
	# the shop, whichever way the road was drawn)
	var t := Vector3(n.z, 0, -n.x)
	var at := func(x: float, z: float) -> Vector3:
		return base + t * x + n * z
	var fc := base + n * 11.0
	if not mg._is_free(fc, Vector2(14.0, 11.0), axis, 0.5) or tg._road_dist(fc, 12.0) < 12.0:
		return false
	var shop: Vector3 = at.call(7.0, 18.2)
	var entrances: Array[Vector3] = []
	var plan := tg._plan(shop, 10.0, 7.0, 0.0, true)
	plan.erase("storeys")
	plan["flat"] = true
	if not mg._house(shop, 10.0, 7.0, axis, 1.0, false, 0.15, entrances, false, plan):
		return false
	tg._d("fuel_shopfront", shop - n * 3.5, axis, Vector2(brand, 10.0))
	# (the apron runs on up to the road's edge, as a station's does: no verge
	# between the pumps and the traffic but the kerbed islands)
	var apron := base + n * BuildingRoadside.APRON_Z
	tg._d("forecourt", apron, axis, Vector3(28.0, 0, 23.5))
	tg._pave(apron, axis, Vector3(28.0, 0, 23.5))
	# the road past it sealed along its frontage and a way either side, as a
	# station's owner has it done: no dust over the pumps
	tg._d("road_seal", base - n * (ROAD_HALF + 1.5), TownGen.yaw_along(road), Vector3(48.0, 0, ROAD_HALF * 2.0 + 0.4))
	var cc: Vector3 = at.call(-2.0, 7.0)
	tg._d("fuel_canopy", cc, axis, Vector3(brand, 15.0, 9.0))
	for z: float in [-1.9, 1.9]:
		tg._d("fuel_island", cc + n * z, axis, brand)
	tg._d("fuel_pylon", at.call(-12.0, -0.8), TownGen.yaw_along(n), brand)
	# its odds and ends: the air and water post by the way in, the gas cage
	# and ice chest on the shop's pavement, the vent stack at the back, tyres
	# by the shop's end
	tg._d("fuel_kit", at.call(-12.5, 13.0), axis + PI * 0.5, Vector2(brand, 0))
	tg._d("fuel_kit", at.call(3.2, 14.15), axis, Vector2(brand, 1))
	tg._d("fuel_kit", at.call(11.2, 14.2), axis, Vector2(brand, 2))
	tg._d("fuel_kit", at.call(1.5, 18.0), axis - PI * 0.5, Vector2(brand, 3))
	tg._d("fuel_kit", at.call(12.9, 19.5), axis - PI * 0.5, Vector2(brand, 4))
	tg._d("bins", at.call(1.2, 20.5), axis - PI * 0.5, 21)
	tg._reserve(fc, Vector2(14.0, 11.0), axis)
	tg.keep_clear.append([apron, Vector2(14.0, 11.75), axis])
	# a car at the pumps, now and then a second; one or two in the bays
	var car_yaw := axis + PI * 0.5
	var lanes: Array[float] = [3.2, 7.0, 10.8]
	var first := tg.rng.randi() % 3
	for i: int in 3:
		if i == first or tg.rng.randf() < 0.3:
			mg._spawn("car", at.call(-2.0 + tg.rng.randf_range(-1.5, 1.5), lanes[i]), car_yaw + (PI if tg.rng.randf() < 0.5 else 0.0), -1, {"variant": tg.rng.randi() % 5})
	var bays: Array[float] = [7.25, 9.75, 12.25]
	var free := tg.rng.randi() % 3
	for i: int in 3:
		if i != free and (i == (free + 1) % 3 or tg.rng.randf() < 0.5):
			mg._spawn("car", at.call(bays[i], 11.2), axis + tg.rng.randf_range(-0.04, 0.04), -1, {"variant": tg.rng.randi() % 5})
	if tg.rng.randf() < 0.6:
		mg._spawn("car", at.call(-9.75 + (tg.rng.randi() % 3) * 2.5, 19.3), axis + PI + tg.rng.randf_range(-0.04, 0.04), -1, {"variant": tg.rng.randi() % 5})
	# a hedge round the back and sides of its plot, trees behind it
	for x: int in range(-12, 16, 4):
		mg._try("low_wall", at.call(float(x), 23.6), axis, -1, {"size": Vector3(4.0, 1.0, 0.6), "variant": 1})
	for sx: float in [-1.0, 1.0]:
		for z: int in range(6, 24, 4):
			mg._try("low_wall", at.call(sx * 15.4, float(z)), axis + PI * 0.5, -1, {"size": Vector3(4.0, 1.0, 0.6), "variant": 1})
	for i: int in 4:
		mg._try("tree", at.call(tg.rng.randf_range(-16.0, 16.0), tg.rng.randf_range(26.0, 30.0)), tg.rng.randf() * TAU, -1)
	for sx: float in [-1.0, 1.0]:
		if tg.rng.randf() < 0.7:
			mg._try("tree", at.call(sx * tg.rng.randf_range(18.0, 21.0), tg.rng.randf_range(4.0, 20.0)), tg.rng.randf() * TAU, -1)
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
