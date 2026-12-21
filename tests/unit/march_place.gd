extends UnitTest
## A marching man whose place round the leader is behind a wall makes for the
## nearest spot to it a short search from the leader reaches. The search reads
## the grid straight and keeps each open cell's distance, natively where there
## is the extension, and both ways must still come to the same spot as the
## search done step by step.


## The search as it was: every open cell's distance worked out again at each
## step, and the grid asked through NavRaster.
static func _by_the_book(sq: Squad, from: Vector3, ideal: Vector3) -> Vector3:
	var nav: Nav = sq.world.nav
	if nav.walkable(ideal) and nav._line_free(from, ideal, false):
		return ideal
	var g: NavRaster = nav.inf
	var start := nav.cell_of(from)
	var aim := nav.cell_of(ideal)
	if g.is_point_solid(start):
		return from
	var best := start
	var bd := Vector2(start - aim).length_squared()
	var seen := {start: true}
	var open: Array[Vector2i] = [start]
	var steps := 0
	while not open.is_empty() and steps < 64:
		var bi := 0
		var bo := INF
		for i in open.size():
			var dq := Vector2(open[i] - aim).length_squared()
			if dq < bo:
				bo = dq
				bi = i
		var c: Vector2i = open[bi]
		open.remove_at(bi)
		steps += 1
		if bo < bd:
			bd = bo
			best = c
			if c == aim:
				break
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var q := Vector2i(c.x + dx, c.y + dz)
				if seen.has(q) or g.is_point_solid(q):
					continue
				if dx != 0 and dz != 0 and (g.is_point_solid(Vector2i(c.x + dx, c.y)) or g.is_point_solid(Vector2i(c.x, c.y + dz))):
					continue
				seen[q] = true
				open.append(q)
	return ideal if best == aim else nav.center(best)


func test_a_man_behind_a_wall_makes_for_the_same_spot() -> void:
	var w := World.new()
	w.has_view = false
	w.nav = Nav.new()
	var nav: Nav = w.nav
	var n := Nav.N
	var h := n / 2
	var sq := Squad.new()
	sq.world = w
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	# walls, houses and blocks round the middle of the map and along its edge
	# (a search there runs into the edge, which is solid too)
	var kinds := nav.ikind
	var solid := nav.inf.solid
	for i in 260:
		var at := Vector2i(h + rng.randi_range(-60, 60), h + rng.randi_range(-60, 60))
		if i % 5 == 0:
			at = Vector2i(rng.randi_range(0, 6), h + rng.randi_range(-60, 60))
		var size := Vector2i(rng.randi_range(1, 12), rng.randi_range(1, 12))
		if rng.randf() < 0.5:
			size = Vector2i(size.x, 1) if rng.randf() < 0.5 else Vector2i(1, size.y)
		for z in range(at.y, mini(at.y + size.y, n)):
			for x in range(at.x, mini(at.x + size.x, n)):
				kinds[z * n + x] = Nav.SOLID
				solid[z * n + x] = 1
	nav.ikind = kinds
	nav.inf.solid = solid
	var flooded := 0
	var moved := 0
	for i in 3000:
		var from := Vector3(rng.randf_range(-62, 62), 0, rng.randf_range(-62, 62))
		if i % 5 == 0:
			from = Vector3(rng.randf_range(-h, -h + 8), 0, rng.randf_range(-62, 62))
		var ideal := from + Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-14, 14))
		var want := _by_the_book(sq, from, ideal)
		var got := SquadMarch.reachable_place(sq, from, ideal)
		assert(got == want, "the place from %s for %s: %s, by the book %s" % [from, ideal, got, want])
		var a := nav.cell_of(from)
		var b := nav.cell_of(ideal)
		if not nav.inf.is_point_solid(a):
			var cell := nav.inf.nearest_reached(a, b)
			var in_script := nav.inf._nearest_reached(a, b)
			assert(cell == in_script, "from cell %s for %s: %s, in script %s" % [a, b, cell, in_script])
		if not nav.walkable(ideal):
			flooded += 1
		if got != ideal and got != from:
			moved += 1
	# (most of them had to look for the way round)
	assert(flooded > 300, "only %d places behind a wall" % flooded)
	assert(moved > 300, "only %d men sent to another spot" % moved)
