extends UnitTest
## What lies along the water (Waterside): stones on a river's bank, the wrack
## on a beach, lilies on a pond, each where it belongs and nowhere else.

const SEA_X := 300  # the synthetic sea's waterline (cells from the map's middle)


## A chunk's job over a mask of its own making: `paint(x, z)` gives a cell's
## [depth, shore, sea, water] (bytes), x and z in metres from the map's middle.
func _job(cell: Vector2i, paint: Callable, ponds := PackedVector3Array()) -> Grass.ChunkJob:
	var n := MapDims.N
	var half := n >> 1
	var mask := PackedByteArray()
	mask.resize(n * n * 4)
	# (only round the chunk: the rest of the map is dry land)
	var x0 := cell.x * int(Grass.CHUNK) - 4
	var z0 := cell.y * int(Grass.CHUNK) - 4
	for z in range(z0, z0 + int(Grass.CHUNK) + 8):
		for x in range(x0, x0 + int(Grass.CHUNK) + 8):
			var v: Array = paint.call(x, z)
			var i := ((z + half) * n + x + half) * 4
			for c in 4:
				mask[i + c] = int(v[c])
	var job := Grass.ChunkJob.new()
	job.cell = cell
	job.seed = 3
	job.level = 2
	job.half = MapDims.HALF
	job.water = mask
	job.ponds = ponds
	job.noise = FastNoiseLite.new()
	job.noise.seed = 11
	job.noise.frequency = 0.05
	return job


## A river running north-south through x 0..20: a 5 m bank either side, a
## shelf 3 m wide, then deep.
func _river(x: int, _z: int) -> Array:
	var into := 10.0 - absf(x + 0.5 - 10.0)
	if into <= -5.0:
		return [0, 0, 0, 0]
	if into <= 0.0:
		return [0, int((1.0 + into / 5.0) * 255.0), 0, 0]
	return [int(clampf(0.05 + into * 0.18, 0.0, 2.0) / 3.0 * 255.0), 255, 0, 255]


## A beach: the sea east of SEA_X, 14 m of sand rising behind it.
func _sea(x: int, _z: int) -> Array:
	var into := x + 0.5 - SEA_X
	if into <= -14.0:
		return [0, 0, 0, 0]
	if into <= 0.0:
		return [0, int((1.0 + into / 14.0) * 255.0), 255, 0]
	return [int(clampf(0.05 + into * 0.06, 0.0, 3.0) / 3.0 * 255.0), 255, 255, 255]


func _pond(x: int, z: int) -> Array:
	var into := 20.0 - Vector2(x + 0.5 - 16.0, z + 0.5 - 16.0).length()
	if into <= -6.0:
		return [0, 0, 0, 0]
	if into <= 0.0:
		return [0, int((1.0 + into / 6.0) * 255.0), 0, 0]
	return [int(clampf(0.05 + into * 0.14, 0.0, 1.55) / 3.0 * 255.0), 255, 0, 255]


func test_stones_keep_to_a_rivers_edge() -> void:
	var job := _job(Vector2i(0, 0), _river)
	Waterside.place(job)
	var lumps: Array = job.shore_xf[GroundClutter.LUMP]
	assert(lumps.size() > 20, "A stretch of bank has its cobbles (%d)" % lumps.size())
	for xf: Transform3D in lumps:
		var into := 10.0 - absf(xf.origin.x - 10.0)
		assert(into > -2.5 and into < 3.5, "From two strides up the bank to knee deep, no further (%.1f)" % into)
	for xf: Transform3D in job.stone_xf:
		var into := 10.0 - absf(xf.origin.x - 10.0)
		assert(into > -1.5 and into < 2.5, "A boulder stands at the water's edge (%.1f)" % into)
	assert((job.shore_xf[GroundClutter.BLOCK] as Array).is_empty(), "No broken masonry by a river")
	for xf: Transform3D in job.shore_xf[Waterside.LOG]:
		var into := 10.0 - absf(xf.origin.x - 10.0)
		assert(into > -0.6 and into < 2.0, "A snag lies along the water's edge (%.1f)" % into)
		assert(absf(xf.basis.x.normalized().x) < 0.75, "the way the bank runs, not across it")
	assert((job.lily_xf[0] as Array).is_empty(), "And no lilies on running water")
	# (the same chunk again is the same stones)
	var again := _job(Vector2i(0, 0), _river)
	Waterside.place(again)
	assert(again.shore_xf == job.shore_xf and again.stone_xf == job.stone_xf, "The seed lays them, every time alike")


func test_dry_land_has_nothing() -> void:
	var job := _job(Vector2i(4, 4), func(_x: int, _z: int) -> Array: return [0, 0, 0, 0])
	Waterside.place(job)
	assert((job.shore_xf[0] as Array).is_empty() and (job.shore_xf[1] as Array).is_empty() and (job.shore_xf[2] as Array).is_empty() and (job.shore_xf[3] as Array).is_empty() and job.stone_xf.is_empty() and (job.lily_xf[0] as Array).is_empty())


func test_the_tide_leaves_its_line_on_a_beach() -> void:
	var cell := Vector2i(floori(float(SEA_X - 10) / Grass.CHUNK), 0)
	var job := _job(cell, _sea)
	Waterside.place(job)
	var weed := 0
	# (the weed's tangles, and the shells and pebbles among them)
	var lumps: Array = (job.shore_xf[GroundClutter.LUMP] as Array) + (job.shore_xf[Waterside.TANGLE] as Array)
	var colours: Array = (job.shore_cd[GroundClutter.LUMP] as Array) + (job.shore_cd[Waterside.TANGLE] as Array)
	var tangles := (job.shore_xf[GroundClutter.LUMP] as Array).size()
	for i in lumps.size():
		var xf: Transform3D = lumps[i]
		var col: Color = colours[i]
		# (how high the sand stands there, as the beach is cut: WaterMap.Raster._beds)
		var above := lerpf(Waterside.BEACH_LIP, Waterside.BEACH_TOP, clampf((SEA_X - xf.origin.x) / 14.0, 0.0, 1.0))
		# (what lies up past the swash's shingle is what a tide left: on its line or the storm's)
		var wander := Waterside.wrack_wander(xf.origin.z)
		if xf.origin.x < SEA_X and above > Waterside.WRACK + wander - 0.035:
			var off := minf(absf(above - Waterside.WRACK - wander), absf(above - Waterside.STORM - wander * 0.6))
			assert(off < 0.035, "Along the tide's line or the storm's, as they wander (%.3f off)" % off)
			if i >= tangles:
				assert(col.r < 0.14, "Weed is dark, wet or dry")
				weed += 1
	assert(weed > 8, "A line of it (%d pieces)" % weed)
	assert(not (job.shore_xf[Waterside.LOG] as Array).is_empty(), "With driftwood in it now and then")
	# (a tangle is straps lying on the sand, not a lump: wide, low, and all of it seen from above)
	var mesh := Waterside._tangle()
	var box := mesh.get_aabb()
	assert(maxf(box.size.x, box.size.z) > 0.6 and minf(box.size.x, box.size.z) > 0.3 and box.size.y < 0.7, "A tangle spreads over the sand (%s)" % box.size)
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for t in range(0, verts.size(), 3):
		assert((verts[t + 1] - verts[t]).cross(verts[t + 2] - verts[t]).y <= 0.0, "Every strap faces up")
	assert(job.stone_xf.is_empty(), "No mossy boulders on the sand")
	assert((job.lily_xf[0] as Array).is_empty(), "No lilies in the sea")


func test_the_sand_is_stained_along_the_same_line() -> void:
	var g := Waterside.WRACK_GLSL
	assert(g.contains("WRACK_TIDE = %.3f" % Waterside.WRACK) and g.contains("WRACK_STORM = %.3f" % Waterside.STORM), "The lines' heights")
	# (the wander, term for term: evaluated here as the shader writes it)
	var re := RegEx.new()
	re.compile("([0-9.]+) \\* sin\\(z \\* ([0-9.]+) \\+ ([0-9.]+)\\)")
	var terms := re.search_all(g)
	assert(terms.size() == 3)
	for z: float in [0.0, 13.7, -250.0, 411.3]:
		var sum := 0.0
		for m in terms:
			sum += float(m.get_string(1)) * sin(z * float(m.get_string(2)) + float(m.get_string(3)))
		assert(absf(sum - Waterside.wrack_wander(z)) < 1e-6, "The stain and the weed wander together")
	assert(Atmosphere.GROUND_SHADER.contains("wrack_wander(p.y)") and Atmosphere.GROUND_SHADER.contains("WRACK_TIDE"), "The ground draws it")
	# (and it lies above where the surf wets the sand, or it would be washed away)
	check(Waterside.WRACK > WaterView.SURGE * 0.82 * 1.1, "Past the reach of the highest tongue of the swash")


func test_lilies_raft_on_a_ponds_shallows() -> void:
	var job := _job(Vector2i(0, 0), _pond, PackedVector3Array([Vector3(16, 20, 16)]))
	Waterside.place(job)
	var pads: Array = job.lily_xf[0]
	assert(pads.size() > 30, "A pond has its lilies (%d)" % pads.size())
	for xf: Transform3D in pads:
		var into := 20.0 - Vector2(xf.origin.x - 16.0, xf.origin.z - 16.0).length()
		assert(into > 0.8 and into < 12.0, "Over water a stride or so deep: clear of the bank and of the middle (%.1f)" % into)
		assert(absf(xf.origin.y - WaterMap.LEVEL) < 0.03, "Afloat")
	assert((job.lily_xf[1] as Array).size() * 4 < pads.size(), "A flower among many pads, not one to each")
	# (the same water with no pond named is a river's backwater: none)
	var river := _job(Vector2i(0, 0), _pond)
	Waterside.place(river)
	assert((river.lily_xf[0] as Array).is_empty())


func test_stones_lie_wet_in_the_water() -> void:
	var s := GroundClutter.SHADER
	assert(s.contains("uniform float water_level = -1000.0"), "Ordinary debris knows no water")
	assert(s.contains("bool dug = water_level < -900.0 &&"), "A river's bed is no shell hole: its stones stay")
	var side := Waterside.new()
	side.setup()
	assert(is_equal_approx(float(side.material.get_shader_parameter("water_level")), WaterMap.LEVEL))


## No meadow grass on a beach's sand: its cells are blocked from the water up
## to where the turf begins, and free beyond.
func test_no_grass_grows_on_a_beachs_sand() -> void:
	var n := MapDims.N
	var mask := PackedByteArray()
	mask.resize(n * n * 4)
	var row := (n >> 1) * n
	# (one row across a beach: the shore's ramp falling away inland, all of it the sea's)
	for x in 40:
		var i := (row + (n >> 1) + x) * 4
		mask[i + 1] = 255 - x * 6
		mask[i + 2] = 255
	var job := Grass.BlockedJob.new()
	job.water = mask
	job.run()
	check(job.blocked[row + (n >> 1) + 20] == 1, "The beach's sand is kept clear of grass")
	check(job.blocked[row + (n >> 1) + 30] == 1, "The sand's upper half is clear too, up to the turf")
	check(job.blocked[row + (n >> 1) + 39] == 0, "The meadow behind the beach keeps its grass")


## Crabs: every per-kind table has a row for them, and there's a crab to draw.
func test_crabs_have_their_place_among_the_wildlife() -> void:
	var kinds := Wildlife.PERCH_M + 1
	for table: Array in [Wildlife.CAPS, Wildlife.HIT_R, Wildlife.REST_Y, Wildlife.REST_ROLL, Wildlife.LOD_LEN]:
		eq(table.size(), kinds, "A row for every kind of creature")
	var mesh := WildlifeModels.crab_mesh()
	var box := mesh.get_aabb()
	check(box.size.x > box.size.z * 1.5, "A crab is wider than it's long (legs out to the sides): %s" % box.size)
	check(box.position.y > -0.001 and box.size.y < 0.06, "It stands on the sand, low to it")
	check(Wildlife.CRITTER_SHADER.contains("PAL[36]") and Wildlife.CRITTER_SHADER.contains("WAVE[6]"), "The critter shader has a crab's colours and gait")


func test_sanderlings_have_their_feathers() -> void:
	var kinds := Wildlife.BALD_EAGLE + 1
	check(Wildlife.FEATHER.size() == kinds, "Every bird sheds feathers of its own colour when it's hit")
	check(Wildlife.BIRD_SHADER.contains("PAL[%d]" % (kinds * 6)) and Wildlife.BIRD_SHADER.contains("0, %d);" % Wildlife.BALD_EAGLE), "And has its row in the bird shader's palette")



## Reeds stand along a river's bank, but none come up through the deck of a
## bridge that lands there.
func test_no_reeds_under_a_bridge() -> void:
	var marked := Grass.BlockedJob.new()
	marked.water = _job(Vector2i(0, 0), _river).water
	marked.boxes = [[Vector2(10.0, 16.0), Vector2(17.0, 3.0), 0.0]]
	marked.run()
	var beside := 0
	for x in range(-5, 25):
		if Grass.reedy_in(marked.blocked, Vector3(x + 0.5, 0, 26.5)):
			beside += 1
		for z in range(13, 19):
			var p := Vector3(x + 0.5, 0, z + 0.5)
			check(Grass.blocked_in(marked.blocked, p) and not Grass.reedy_in(marked.blocked, p), "a reed may grow through the deck at %s" % p)
	check(beside > 0, "and the open bank keeps its reeds")
