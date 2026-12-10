extends UnitTest
## The ground's baked light (Landform.bake_surface) is worked out a band of
## rows to a worker thread, each band on samples of its own: it must be the
## image one thread makes, and each cell what the landform's own height and
## sunlight give.


func _ridges(size: int) -> Landform:
	var land := Landform.new(size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	land.heights.resize(land.n * land.n)
	for z in land.n:
		for x in land.n:
			land.heights[z * land.n + x] = maxf(0.0, 30.0 + sin(x * 0.45) * 26.0 + cos(z * 0.3) * 18.0 + rng.randf() * 3.0)
	land.prepare_crags(true)
	return land


func test_the_bake_on_the_workers_is_the_bake_on_one_thread() -> void:
	# (not a whole number of bands: 37 rows of 8)
	var land := _ridges(296)
	check(not land.rocky.is_empty(), "The test ground must have bare rock for the crags")
	var sun := Vector3(0.6, 0.35, -0.3).normalized()
	var alone := land.bake_surface(sun, false)
	var shared := land.bake_surface(sun)
	check(alone.get_width() == 37 and alone.get_height() == 37, "The bake is a cell to every 8 m: %d x %d" % [alone.get_width(), alone.get_height()])
	check(alone.get_data() == shared.get_data(), "The workers' bands must make the image one thread makes")
	check(alone.has_mipmaps(), "The ground's shader reads the bake's mipmaps")


func test_the_bake_over_frames_is_the_bake_in_one_go() -> void:
	# (what a battle's load does, so no frame of the loading screen holds still
	# for it): the drainage too, worked out on a worker
	var land := _ridges(296)
	var sun := Vector3(0.6, 0.35, -0.3).normalized()
	var later := land.bake_surface_later(sun)
	var steps := 0
	var img: Image = null
	while img == null and steps < 100000:
		img = later.step()
		steps += 1
		OS.delay_usec(100)
	check(img != null, "The bake over frames must finish")
	check(not land.drainage.is_empty(), "The bake over frames must leave the drainage it worked out")
	var again := Landform.new(296)
	again.heights = land.heights
	again.prepare_crags(true)
	var whole := again.bake_surface(sun)
	check(img != null and img.get_data() == whole.get_data(), "The bake over frames must make the image the bake in one go makes")
	check(img != null and img.has_mipmaps(), "The ground's shader reads the bake's mipmaps")


func test_a_band_samples_the_ground_as_the_landform_does() -> void:
	var land := _ridges(296)
	var sun := Vector3(-0.5, 0.2, 0.7).normalized()
	var band := Landform.SurfaceBand.new(land, 37, 16, sun)
	var differing := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 400:
		var p := Vector3(rng.randf_range(-170.0, 170.0), 0, rng.randf_range(-170.0, 170.0))
		if band.height(p) != land.height(p):
			differing += 1
	check(differing == 0, "A band's height must be the landform's: %d of 400 differ" % differing)
	var baked := land.bake_surface(sun)
	var toward := Vector3(sun.x, 0, sun.z)
	var slope := sun.y / toward.length()
	toward = toward.normalized()
	var shaded := 0
	for cell: Vector2i in [Vector2i(3, 3), Vector2i(18, 9), Vector2i(30, 22), Vector2i(11, 33), Vector2i(36, 36)]:
		var p := Vector3((cell.x + 0.5) * 8.0 - land.half, 0, (cell.y + 0.5) * 8.0 - land.half)
		var expected := Color(0, 0, land._sunlight(p, land.height(p), toward, slope))
		var pixel := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		pixel.set_pixel(0, 0, expected)
		check(baked.get_pixel(cell.x, cell.y).b == pixel.get_pixel(0, 0).b, "Cell %s takes the landform's sunlight" % cell)
		if expected.b < 0.5:
			shaded += 1
	print("SURFACE_BAKE shaded=%d of 5" % shaded)
