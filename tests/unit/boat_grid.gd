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


## The nearest water as nearest_boat found it before it asked the blocks
## first: ring by ring out from p, every cell of each ring looked at.
func _nearest_ring_by_ring(nav: Nav, p: Vector3, r: float, body: int) -> Vector3:
	var c := nav.boat_cell(p)
	if not nav.boat.is_point_solid(c) and (body < 0 or nav._body_of(c) == body):
		return nav.boat_center(c)
	for k in range(1, int(r / Nav.BR) + 1):
		var best := Vector2i(-1, -1)
		var bd := 1e9
		for dz in range(-k, k + 1):
			for dx: Variant in [-k, k] if absi(dz) != k else range(-k, k + 1):
				var q := c + Vector2i(dx, dz)
				if q.x < 0 or q.y < 0 or q.x >= nav.boat_n or q.y >= nav.boat_n or nav.boat.is_point_solid(q):
					continue
				if body >= 0 and nav._body_of(q) != body:
					continue
				var d := float(dx * dx + dz * dz)
				if d < bd:
					bd = d
					best = q
		if best.x >= 0:
			return nav.boat_center(best)
	return Vector3.INF


## Each body of water's bounds hold every one of its cells and are no wider
## than they need be, however the decks over it come and go: the search for
## one body's water skips the rings short of them, and answers at once when
## they're out of reach.
func test_each_body_of_water_lies_within_its_bounds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var w := _field()
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 0.03
	for z in SIDE:
		for x in SIDE:
			var v := noise.get_noise_2d(x, z)
			if v > 0.25:
				_paint(w, x, z, TerrainMap.WATER if v > 0.32 else TerrainMap.SHALLOW)
	w.nav.build_boat_grid(w.water)
	var bad := 0
	var bodies := 0
	for k in 4:
		if k > 0:
			w.water.set_deck(Vector3(rng.randf_range(-50, 50), 0, rng.randf_range(-50, 50)), Vector2(rng.randf_range(1.5, 5), rng.randf_range(6, 40)), rng.randf() * TAU, true)
		var n := w.nav
		var want := PackedInt32Array()
		for i in n._boat_body_box.size() / 4:
			want.append_array([n.boat_n, n.boat_n, -1, -1])
		for cz in n.boat_n:
			for cx in n.boat_n:
				var b := n._body_of(Vector2i(cx, cz))
				if b < 0:
					continue
				want[b * 4] = mini(want[b * 4], cx)
				want[b * 4 + 1] = mini(want[b * 4 + 1], cz)
				want[b * 4 + 2] = maxi(want[b * 4 + 2], cx)
				want[b * 4 + 3] = maxi(want[b * 4 + 3], cz)
		bodies = maxi(bodies, want.size() / 4)
		if want != n._boat_body_box:
			bad += 1
	eq(bad, 0, "times a body's bounds weren't the box round its cells")
	check(bodies > 1, "the field has several bodies of water (%d)" % bodies)


## The nearest water within reach, from anywhere (on it, beside it, far
## inland, in another body of water), is the same cell the ring-by-ring
## search finds, however the decks over it come and go.
func test_the_nearest_water_is_found_as_ring_by_ring() -> void:
	var rng := RandomNumberGenerator.new()
	var wrong := 0
	var asked := 0
	var inland := 0
	for round_i in 4:
		rng.seed = 200 + round_i
		var w := _field()
		var noise := FastNoiseLite.new()
		noise.seed = 10 + round_i
		noise.frequency = 0.02 + 0.015 * round_i
		for z in SIDE:
			for x in SIDE:
				var v := noise.get_noise_2d(x, z)
				if v > 0.25:
					_paint(w, x, z, TerrainMap.WATER if v > 0.32 else TerrainMap.SHALLOW)
		w.nav.build_boat_grid(w.water)
		for k in 6:
			if k > 0:
				w.water.set_deck(Vector3(rng.randf_range(-50, 50), 0, rng.randf_range(-50, 50)), Vector2(rng.randf_range(1.5, 5), rng.randf_range(6, 40)), rng.randf() * TAU, true)
			for q in 120:
				var p := Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70))
				var r := rng.randf_range(2.0, 120.0)
				var body := -1 if rng.randf() < 0.5 else w.nav.water_body(Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)))
				var want := _nearest_ring_by_ring(w.nav, p, r, body)
				if w.nav.nearest_boat(p, r, body) != want:
					wrong += 1
				asked += 1
				inland += 1 if want == Vector3.INF else 0
	eq(wrong, 0, "of %d searches, found other water than ring by ring" % asked)
	check(inland > 20 and inland < asked - 20, "some searches find no water and some do (%d of %d none)" % [inland, asked])
