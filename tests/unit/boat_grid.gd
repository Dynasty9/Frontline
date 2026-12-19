extends UnitTest
## Where boats can go (Nav's boat grid) and which waters join up, once a
## bridge has come down into the river or a deck has been laid over it. Only
## the water under the deck is looked at again (Nav.boats_under), and what
## comes out has to be what the whole map worked out afresh would give.

const SIDE := 128

class CountingNav extends Nav:
	var whole := 0
	func build_boat_grid(w: Variant) -> void:
		whole += 1
		super.build_boat_grid(w)


func _field() -> World:
	MapDims.N = SIDE
	MapDims.HALF = SIDE * 0.5
	MapDims.SIZE = float(SIDE)
	TerrainMap.N = SIDE
	TerrainMap.H = SIDE * 0.5
	TerrainMap.DN = SIDE * TerrainMap.DRES
	Nav.N = SIDE
	Nav.H = SIDE * 0.5
	HNav.C = 16
	HNav.NC = SIDE / 16
	var w := World.new()
	w.srv = true
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.water.ponds = [{"c": Vector3.ZERO, "r": 1.0}]  # (so the map counts as having water: the cells are painted below)
	w.water.deck.resize(SIDE * SIDE)
	w.nav = CountingNav.new()
	w.nav.terrain = w.terrain
	return w


## The ground's kind at a cell, with a bed to match, as carving leaves it.
func _paint(w: World, x: int, z: int, kind: int) -> void:
	var tm: TerrainMap = w.terrain
	tm.base[z * SIDE + x] = kind
	var bed := 0.0
	if kind == TerrainMap.WATER:
		bed = WaterMap.WADE - 1.0
	elif kind == TerrainMap.SHALLOW:
		bed = WaterMap.LEVEL - 0.1
	for dz in TerrainMap.DRES:
		for dx in TerrainMap.DRES:
			tm.dh[(z * TerrainMap.DRES + dz) * TerrainMap.DN + x * TerrainMap.DRES + dx] = bed


## The grid against one worked out from the ground cell by cell, and the
## bodies of water against a flood of it, numbered in the same order.
func _check_grid(w: World, what: String) -> void:
	var nav: Nav = w.nav
	var n := nav.boat_n
	var body := PackedInt32Array()
	body.resize(n * n)
	body.fill(-1)
	var solid_wrong := 0
	var weight_wrong := 0
	for bz in n:
		for bx in n:
			var wet := 0
			var deep := 0
			for k in 4:
				var base: int = w.terrain.base[(bz * 2 + (k >> 1)) * SIDE + bx * 2 + (k & 1)]
				wet += 1 if base >= TerrainMap.WATER else 0
				deep += 1 if base == TerrainMap.WATER else 0
			var c := Vector2i(bx, bz)
			if nav.boat.is_point_solid(c) != (wet < 4):
				solid_wrong += 1
			if wet == 4:
				body[bz * n + bx] = -2
				if nav.boat.get_point_weight_scale(c) != (1.0 if deep == 4 else 5.0):
					weight_wrong += 1
	eq(solid_wrong, 0, what + ": cells open or shut wrongly")
	eq(weight_wrong, 0, what + ": shallows not dear, or deep water dear")
	var label := 0
	var body_wrong := 0
	for i in n * n:
		if body[i] == -2:
			var stack: Array[int] = [i]
			body[i] = label
			while not stack.is_empty():
				var j: int = stack.pop_back()
				for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var q := Vector2i(j % n, j / n) + step
					if q.x >= 0 and q.y >= 0 and q.x < n and q.y < n and body[q.y * n + q.x] == -2:
						body[q.y * n + q.x] = label
						stack.append(q.y * n + q.x)
			label += 1
		if nav.water_body(nav.boat_center(Vector2i(i % n, i / n))) != body[i]:
			body_wrong += 1
	eq(body_wrong, 0, what + ": cells in the wrong body of water")


func test_a_bridge_down_joins_the_river_again() -> void:
	var w := _field()
	for z in SIDE:
		for x in range(50, 70):
			_paint(w, x, z, TerrainMap.WATER if x > 52 and x < 67 else TerrainMap.SHALLOW)
	w.nav.build_boat_grid(w.water)
	var up := Vector3(-4, 0, -40)
	var down := Vector3(-4, 0, 40)
	_check_grid(w, "the open river")
	eq(w.nav.water_body(up), w.nav.water_body(down), "one river")
	w.nav.whole = 0
	var mid := Vector3(-4, 0, 0)
	check(w.water.set_deck(mid, Vector2(3, 14), PI * 0.5, true) > 0, "a deck laid across it")
	_check_grid(w, "the river bridged")
	check(w.nav.water_body(up) != w.nav.water_body(down), "the bridge parts it for boats")
	check(w.nav.find_boat_path(up, down).is_empty() or w.nav.find_boat_path(up, down)[-1].z < 0.0, "no boat gets under it")
	check(w.water.set_deck(mid, Vector2(3, 6), PI * 0.5, false) > 0, "its middle dropped")
	_check_grid(w, "the bridge down")
	eq(w.nav.water_body(up), w.nav.water_body(down), "one river again")
	check(w.nav.find_boat_path(up, down)[-1].z > 30.0, "and a boat goes through")
	eq(w.nav.whole, 0, "the whole map's boat grid worked out again for one bridge")


## Ragged water of every shape, and decks at any angle laid over it and lifted.
func test_any_deck_on_any_water_matches_the_whole_map_afresh() -> void:
	var rng := RandomNumberGenerator.new()
	for round_i in 6:
		rng.seed = 100 + round_i
		var w := _field()
		var noise := FastNoiseLite.new()
		noise.seed = round_i
		noise.frequency = 0.03 + 0.02 * round_i
		for z in SIDE:
			for x in SIDE:
				var v := noise.get_noise_2d(x, z)
				if v > 0.02:
					_paint(w, x, z, TerrainMap.WATER if v > 0.08 else TerrainMap.SHALLOW)
		w.nav.build_boat_grid(w.water)
		_check_grid(w, "water %d" % round_i)
		var laid: Array[Array] = []
		for k in 10:
			if laid.size() > 2 and rng.randf() < 0.5:
				var off: Array = laid.pop_at(rng.randi() % laid.size())
				w.water.set_deck(off[0], off[1], off[2], false)
			else:
				var d: Array = [Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)), Vector2(rng.randf_range(1.5, 5), rng.randf_range(6, 30)), rng.randf() * TAU]
				laid.append(d)
				w.water.set_deck(d[0], d[1], d[2], true)
			_check_grid(w, "water %d, deck %d" % [round_i, k])
