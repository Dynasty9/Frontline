extends UnitTest
## Where engineers would throw a field bridge (BuildSites.field_bridge_span and
## field_bridge_yaw) comes out the same however quickly it's found: the walk
## across the water that stops once a span is longer than the narrowest so far
## picks the very way across, at every spot on a winding river, that walking
## every span to its end did.

const SIDE := 160


func _world() -> World:
	MapDims.N = SIDE
	MapDims.HALF = SIDE * 0.5
	MapDims.SIZE = float(SIDE)
	TerrainMap.N = SIDE
	TerrainMap.H = SIDE * 0.5
	TerrainMap.DN = SIDE * TerrainMap.DRES
	var w := World.new()
	w.srv = true
	w.has_view = false
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.water.ponds = [{"c": Vector3.ZERO, "r": 1.0}]
	w.water.deck.resize(SIDE * SIDE)
	# a river winding down the map, narrow here and wide there, with shallows
	# along its edges, and a lake off one bank
	for z in SIDE:
		var mid := 80.0 + sin(z * 0.06) * 22.0
		var half := 7.0 + 6.0 * absf(cos(z * 0.045))
		for x in SIDE:
			var off := absf(x - mid)
			if off < half:
				w.terrain.base[z * SIDE + x] = TerrainMap.WATER
			elif off < half + 2.5:
				w.terrain.base[z * SIDE + x] = TerrainMap.SHALLOW
			elif Vector2(x - 120, z - 40).length() < 18.0:
				w.terrain.base[z * SIDE + x] = TerrainMap.WATER
	# and a bridge across it already
	w.water.set_deck(Vector3(80 + sin(110 * 0.06) * 22.0 - 80, 0, 110 - 80), Vector2(4, 40), PI * 0.5, true)
	return w


## The span as it was found before: every half metre to the bank or as far
## as a field bridge reaches, through the water's own questions.
func _span_walked(w: World, pos: Vector3, yaw: float) -> Array:
	if not w.water.wet_at(pos):
		return []
	var f := Defs.dir_of(yaw)
	var reach := PackedFloat32Array()
	for sd: float in [-1.0, 1.0]:
		var d := 0.0
		var dry := -1.0
		while d < BuildSites.FIELD_BRIDGE_MAX:
			d += 0.5
			var q := pos + f * (sd * d)
			if w.water.on_deck(q):
				return []
			if not w.water.wet_at(q):
				dry = d
				break
		if dry < 0.0:
			return []
		reach.append(dry + 2.0)
	var length := reach[0] + reach[1]
	if length > BuildSites.FIELD_BRIDGE_MAX:
		return []
	var mid := pos + f * ((reach[1] - reach[0]) * 0.5)
	return [Vector3(mid.x, 0.0, mid.z), length]


func _yaw_walked(w: World, pos: Vector3) -> float:
	var best := INF
	var best_len := INF
	for i in 24:
		var y := i * PI / 24.0
		var sp := _span_walked(w, pos, y)
		if not sp.is_empty() and float(sp[1]) < best_len - 0.01:
			best_len = sp[1]
			best = y
	return best


func test_the_way_across_is_the_one_every_span_walked_found() -> void:
	var w := _world()
	var spots := 0
	var decked := 0
	for z in range(-78, 78, 3):
		for x in range(-78, 78, 3):
			var p := Vector3(x + 0.25, 0, z + 0.75)
			if not w.water.wet_at(p):
				continue
			spots += 1
			for i in 24:
				var y := i * PI / 24.0
				var full := _span_walked(w, p, y)
				eq(BuildSites.field_bridge_span(w, p, y), full, "the span at %s, yaw %d" % [p, i])
				if full.is_empty() and w.water.on_deck(p + Defs.dir_of(y) * 10.0):
					decked += 1
				# (told how long is too long, it finds a shorter one all the same,
				# and a longer one it may give up on)
				for limit: float in [9.0, 17.5, 30.0]:
					var cut := BuildSites.field_bridge_span(w, p, y, limit)
					if not full.is_empty() and float(full[1]) < limit:
						eq(cut, full, "a span under %.1f m at %s, yaw %d" % [limit, p, i])
					elif not cut.is_empty():
						eq(cut, full, "a span not cut short at %s, yaw %d" % [p, i])
			eq(BuildSites.field_bridge_yaw(w, p), _yaw_walked(w, p), "the way across at %s" % p)
	check(spots > 300, "many spots on the water (%d)" % spots)
	check(decked > 0, "some ways across meet the bridge")
	w.free()
