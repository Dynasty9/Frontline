extends UnitTest
## The wind sea (WaterView): the baked patch of waves and how the surface lays it down.

func _mean(img: Image) -> Color:
	var sum := Color(0, 0, 0, 0)
	for y in img.get_height():
		for x in img.get_width():
			sum += img.get_pixel(x, y)
	return sum / float(img.get_width() * img.get_height())


func _apart(a: Image, b: Image) -> float:
	var sum := 0.0
	for y in range(0, a.get_height(), 4):
		for x in range(0, a.get_width(), 4):
			var d := a.get_pixel(x, y) - b.get_pixel(x, y)
			sum += absf(d.r) + absf(d.g)
	return sum


func test_sheet_gives_a_layer_for_every_moment() -> void:
	var layers := WaterView.sea_layers()
	assert(layers.size() == WaterView.SEA_FRAMES)
	for layer in layers:
		assert(layer.get_width() == layers[0].get_width() and layer.get_height() == layer.get_width(), "Every moment the same square patch")
		assert(layer.has_mipmaps(), "Each with mipmaps of its own, so the far sea averages out")
	# (a patch of level sea: as much of it slopes one way as the other)
	var mean := _mean(layers[0])
	assert(absf(mean.r - 0.5) < 0.02 and absf(mean.g - 0.5) < 0.02, "The slopes even out over the patch")
	assert(mean.b < 0.2, "Whitecaps are the exception, not the sea")


func test_waves_loop_without_a_jump() -> void:
	var layers := WaterView.sea_layers()
	var step := _apart(layers[0], layers[1])
	var seam := _apart(layers[WaterView.SEA_FRAMES - 1], layers[0])
	assert(step > 0.0, "The waves move")
	assert(seam < step * 1.5, "The last moment runs into the first like any other two")
	assert(_apart(layers[0], layers[WaterView.SEA_FRAMES / 2]) > step * 1.2, "Half a loop on it's another sea")


func test_cascades_are_the_same_sea_at_other_sizes() -> void:
	var sizes: Array = []
	for c: Array in WaterView.SEA_CASCADES:
		assert(c.size() == 3 and c[0] > 0.0 and c[2] > 0.0)
		assert(not sizes.has(c[0]), "No two the same size: they'd only repeat each other")
		sizes.append(c[0])
	check(WaterView.SEA_CASCADES[0][0] == 1.0 and WaterView.SEA_CASCADES[0][1] == 0.0, "The first is the wind's own waves, running before it")
	var view := WaterView.new(null)
	var glsl := view.waves_glsl(4)
	view.free()
	for i in WaterView.SEA_CASCADES.size():
		assert(glsl.contains("SEA_DIR_%d" % i) and glsl.contains("SEA_SIZE_%d" % i) and glsl.contains("SEA_SHOWN_%d" % i))


func test_surface_draws_the_wind_sea_at_every_quality() -> void:
	for wq in 4:
		var w := WaterView.WATER_SHADER.replace("__WQ__", str(wq))
		assert(w.contains("uniform sampler2DArray sea_waves") and w.contains("sea_patch(p, SEA_DIR_0"), "The sea's waves come from the baked patch")
	# (the browser's renderer has no texture unit left for it)
	var declared := WaterView.WATER_SHADER.find("uniform sampler2DArray sea_waves")
	var guard := WaterView.WATER_SHADER.rfind("#if CURRENT_RENDERER == RENDERER_COMPATIBILITY", declared)
	assert(guard >= 0 and declared - guard < 200 and WaterView.WATER_SHADER.substr(guard, declared - guard).contains("#define BAKED_SEA 0"), "Not on the browser's renderer")
	assert(WaterView.WATER_SHADER.contains("smoothstep(0.0, 0.08, rm.y)"), "A look thrown down into the water isn't marched for a mirror image")


func test_shade_is_taken_below_the_surface() -> void:
	for wq in 4:
		var w := WaterView.WATER_SHADER.replace("__WQ__", str(wq))
		assert(w.contains("LIGHT_VERTEX = VERTEX + sight * sunk"), "The sun's shadow is looked up down in the water")
	var at := WaterView.WATER_SHADER.find("LIGHT_VERTEX")
	var guard := WaterView.WATER_SHADER.rfind("#if", at)
	assert(WaterView.WATER_SHADER.substr(guard, 60).contains("CURRENT_RENDERER != RENDERER_COMPATIBILITY"), "Not where the water is lit per vertex: the browser")
	assert(WaterView.WATER_SHADER.substr(at, 200).contains("(1.0 - foam)"), "Foam floats: it takes the shade at the surface")


func test_bow_slams_by_weight_and_speed() -> void:
	assert(VehicleFx.bow_slam(0.0, 1.0, 0) == 0.0, "Level water throws nothing")
	assert(VehicleFx.bow_slam(0.3, 0.1, 0) == 0.0, "Nor does a boat dawdling, whatever the sea")
	assert(VehicleFx.bow_slam(0.05, 0.6, 0) > 0.0, "A light boat slaps into a small wave")
	assert(VehicleFx.bow_slam(0.05, 0.6, 2) == 0.0, "A ship shoulders it aside")
	assert(VehicleFx.bow_slam(0.12, 0.6, 2) > 0.0, "and plunges into a big one")
	assert(VehicleFx.bow_slam(0.06, 0.6, 1) < VehicleFx.bow_slam(0.09, 0.6, 1), "The more water, the harder")
	assert(VehicleFx.bow_slam(0.06, 0.25, 1) < VehicleFx.bow_slam(0.06, 0.6, 1), "The faster, the harder")
	assert(VehicleFx.bow_slam(5.0, 1.0, 0) == 1.0, "Never more than all of it")


func test_sand_follows_the_same_breakers() -> void:
	var g := WaterView.SWASH_GLSL
	assert(g.contains("time * %.2f) / %.2f" % [WaterView.SURF_C, WaterView.SURF_L]), "The breakers' speed and spacing")
	assert(g.contains("%.3f * 0.82" % WaterView.SURGE), "How high the run-up stands")
	assert(g.contains("y - (%.3f)" % WaterMap.LEVEL), "Measured from the sea's level")
	# the shoreline and the fronts' bends, as the surface has them
	for part: String in ["22.0 * sin(p.y * 0.0105 + ", "9.0 * sin(p.y * 0.031 + ", "4.0 * sin(p.y * 0.077 + ", "1.8 * sin(p.y * 0.043 + ", "0.7 * sin(p.y * 0.13 + "]:
		assert(g.contains(part) and WaterView.WATER_SHADER.contains(part), part)
	assert(Atmosphere.GROUND_SHADER.contains("swash_film(p, wpos.y, surf_coast, water_time)"), "The ground asks it")
	assert(Atmosphere.GROUND_SHADER.contains("swash_edge(p, wpos.y + ") and g.contains("vec2 swash_edge(vec2 p, float y, vec3 coast, float time)"), "And for the froth at the wave's edge")
	# (the surface's own run-up, written out again for the sand and for whoever asks in GDScript)
	assert(g.contains("float up = %.3f * swash_rise(s) * swash_lobes(p.y, floor(run))" % WaterView.SURGE), "The froth stands where the water does")
	assert(WaterView.WATER_SHADER.contains("return swash_rise(s) * swash_lobes(p.y, floor(run))"), "As the surface draws it")
	assert(WaterView.SWASH_LOBES.contains("return s / %.2f * exp(1.0 - s / %.2f);" % [WaterView.SWASH_PEAK, WaterView.SWASH_PEAK]), "Rising as a wedge and draining away")
	# (and in GDScript, for the birds that run from it: a wave every SURF_L / SURF_C seconds, up to SURGE and away again)
	var high := 0.0
	var low := 1.0
	for i in 200:
		var h := WaterView.swash_height(-1.0, 40.0, 0.7, i * 0.1)
		high = maxf(high, h)
		low = minf(low, h)
	assert(high > 0.5 * WaterView.SURGE and high <= 1.11 * WaterView.SURGE, "The run-up stands up the sand (%.3f)" % high)
	assert(low < 0.03, "And drains off it again (%.3f)" % low)
	assert(WaterView.swash_height(-12.0, 40.0, 0.7, 3.0) == 0.0 and WaterView.swash_height(10.0, 40.0, 0.7, 3.0) == 0.0, "Only on the beach")
	assert(WaterView.SWASH_LOBES.contains("0.76 + 0.24 * sin(along * 0.41 + wave * 2.4) * sin(along * 0.13 + wave * 1.3) + 0.1 * sin(along * 1.3 + wave * 4.1)"), "In the same tongues")


func _shader_colour(src: String, nm: String) -> Color:
	var re := RegEx.new()
	re.compile(nm + "[^=;]*= vec3[(]([0-9.]+), ([0-9.]+), ([0-9.]+)[)]")
	var m := re.search(src)
	assert(m != null, "The water's shader gives %s a colour" % nm)
	return Color(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3)))


func test_water_scatters_little_light_and_that_blue_green() -> void:
	# (a sea that throws back a fifth of the sunlight, most of it green, is paint)
	var sea := _shader_colour(WaterView.WATER_SHADER, "uniform vec3 sea_tint")
	var shoal := _shader_colour(WaterView.WATER_SHADER, "uniform vec3 shoal_tint")
	var fresh := _shader_colour(WaterView.WATER_SHADER, "uniform vec3 fresh_tint")
	assert(maxf(sea.r, maxf(sea.g, sea.b)) < 0.12, "The deep sea is dark: its colour is the sky's")
	assert(sea.b > sea.g and sea.g > sea.r * 3.0, "and what it does scatter is blue-green")
	assert(shoal.g > sea.g * 2.0 and shoal.g < 0.25, "Over sand it's paler and greener, not turquoise")
	assert(maxf(fresh.r, maxf(fresh.g, fresh.b)) < 0.12 and fresh.g > fresh.b, "Fresh water is dark and greenish")


func test_spray_is_the_smoke_broken_into_drops() -> void:
	assert(Vfx.SMOKE_SHADER.count("// __SPRAY__") == 1, "The smoke's shader has one place for the drops")
	var at := Vfx.SMOKE_SHADER.find("// __SPRAY__")
	for word in ["nuv", "age", "float a ="]:
		var found := Vfx.SMOKE_SHADER.find(word)
		assert(found >= 0 and found < at, "The drops use the puff's own %s" % word)
	assert(Vfx.SPRAY_GRAIN.contains("a = min(a *"), "and only thin it, never add to it")



func test_reeds_keep_to_the_edge_of_fresh_water() -> void:
	# a river running east-west: its bank, eleven rows of shallow water (a ford,
	# say), the far bank; and a strip of sea with its sand
	var n := MapDims.N
	var c := n >> 1
	var mask := PackedByteArray()
	mask.resize(n * n * 4)
	for x in range(c - 20, c + 20):
		for row: Array in [[c - 4, 150, 0, 0, 0], [c - 1, 255, 0, 0, 0], [c + 11, 255, 0, 0, 0], [c + 39, 200, 255, 0, 0]]:
			var j: int = (int(row[0]) * n + x) * 4
			mask[j + 1] = row[1]
			mask[j + 2] = row[2]
		for z in range(c, c + 11):
			var k := (z * n + x) * 4
			mask[k] = 20
			mask[k + 1] = 255
			mask[k + 3] = 255
		var s := ((c + 40) * n + x) * 4
		mask[s] = 20
		mask[s + 1] = 255
		mask[s + 2] = 255
		mask[s + 3] = 255
	var job := Grass.BlockedJob.new()
	job.water = mask
	job.run()
	var at := func(z: int) -> int: return job.blocked[z * n + c]
	assert(at.call(c - 1) == Grass.REEDY and at.call(c) == Grass.REEDY and at.call(c + 10) == Grass.REEDY, "Reeds along the bank and in the shallows under it")
	assert(at.call(c + 5) == 1, "None out across a ford")
	assert(at.call(c + 39) == 1 and at.call(c + 40) == 1, "None on the sea's sand or in the sea")
	assert(at.call(c - 30) == 0, "The meadow beyond is the meadow")
	var p := Vector3(0.5, 0, -0.5)
	assert(Grass.reedy_in(job.blocked, p) and Grass.blocked_in(job.blocked, p), "Where reeds stand no meadow grass grows")
	# (and in stretches the meadow comes down the bank: not one bare strip)
	var grown := 0
	var bare := 0
	var far := PackedByteArray()
	far.resize(n * n * 4)
	for x in n:
		far[((c - 4) * n + x) * 4 + 1] = 150
	job = Grass.BlockedJob.new()
	job.water = far
	job.run()
	for x in n:
		if job.blocked[(c - 4) * n + x] == 0:
			grown += 1
		else:
			bare += 1
	assert(grown > n / 4 and bare > n / 8, "Turf on some stretches of the bank, bare mud on others")


func test_a_rivers_bank_is_not_a_kerb() -> void:
	var g := Atmosphere.GROUND_SHADER
	assert(g.contains("float ragged = wm.g + fresh"), "The bank's width wanders")
	assert(g.contains("bank = mix(silt, bank, damp"), "Its mud is dark only where it's wet")
	assert(g.contains("vec3 river_bed"), "The bed is silt and weed, to show through the shallows")
	assert(g.contains("float weedy = wm.b * wm.a"), "And the sea's bed has weed on it")
	assert(WaterView.WATER_SHADER.contains("float shelving = 0.055 * pow(clamp(into, 0.0, 120.0), 1.5)"), "The sea darkens evenly out from the beach")
	assert(WaterView.WATER_SHADER.contains("float calm = mix(rthick, below / max(eye.y, 0.35), salt)"), "by the water there at rest, not a breaker's bore")


func test_a_bank_runs_down_into_the_water_in_one_slope() -> void:
	# a row across a river's bank, a sample every hand's breadth: 6 m up the bank to 6 m out
	var r := WaterMap.Raster.new()
	r.res = 10
	r.h = 0.0
	r.level = WaterMap.LEVEL
	r.wade = WaterMap.WADE
	r.row_z = 17.0
	var n := 121
	r.into.resize(n)
	r.bed.resize(n)
	r.hit.resize(n)
	for x in n:
		r.into[x] = (x - 60) * 0.1 + 0.005
		r.hit[x] = 1
	# as the kinds and the mask reckon it: dry to the line, wet past it
	r.carving = false
	r._beds(0, n - 1, -2.3, 3.0, 5.0)
	assert(r.bed[59] > WaterMap.LEVEL + 0.05 and r.bed[60] < WaterMap.LEVEL - 0.04, "The waterline is a step: what's water is plain")
	var reckoned := r.bed.duplicate()
	# as it's cut into the ground: one slope through the waterline, and uneven
	r.carving = true
	r._beds(0, n - 1, -2.3, 3.0, 5.0)
	for x in range(1, n):
		assert(absf(r.bed[x] - r.bed[x - 1]) < 0.04, "No step a hand high for the grid to show (%.2f at %d)" % [r.bed[x] - r.bed[x - 1], x])
	assert(r.bed[45] > WaterMap.LEVEL and r.bed[75] < WaterMap.LEVEL, "Dry a stride up the bank, wet a stride out")
	for x in n:
		if absf(r.into[x]) > WaterMap.Raster.MARGIN:
			assert(is_equal_approx(r.bed[x], reckoned[x]), "Beyond the margin the ground is as it was")
	# and the waterline wanders: along the bank it doesn't cross the level at one distance
	var crossings := {}
	for z in 40:
		r.row_z = z * 1.5
		r._beds(0, n - 1, -2.3, 3.0, 5.0)
		for x in range(1, n):
			if r.bed[x - 1] >= WaterMap.LEVEL and r.bed[x] < WaterMap.LEVEL:
				crossings[x] = true
	assert(crossings.size() >= 2, "Little bays and points, not a ruled edge")


func test_still_water_gathers_weed_and_a_ford_breaks_white() -> void:
	var w := WaterView.WATER_SHADER
	assert(w.contains("if (salt < 0.5 && river < 0.5 && m.a > 0.5)"), "Duckweed lies on ponds: not on the current, not on the sea")
	assert(w.contains("riffle = lane_k * (1.0 - smoothstep(0.1, 0.22, m.r))"), "A river breaks into riffles where it runs shallow")
	assert(w.contains("swash_lobes(p.y, floor(run))") and WaterView.SWASH_GLSL.contains("swash_lobes(p.y, floor(run))"), "The swash runs up in tongues, the sand's wet film with it")
	assert(w.contains("m.g < 0.62"), "Fresh water is drawn in under the bank, for the ground to end it")


func test_reeds_carry_seed_heads() -> void:
	var grass := Grass.new()
	var reed := grass._make_reed()
	grass.free()
	var uv: PackedVector2Array = reed.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var heads := 0
	for v in uv:
		if v.x > 0.75:
			heads += 1
	assert(heads >= 24 and heads * 4 < uv.size(), "A few stems of a stand carry a head (%d of %d corners)" % [heads, uv.size()])
	assert(Grass.GRASS_SHADER.contains("head = step(0.75, UV.x)") and Grass.GRASS_SHADER.contains("mix(col, head_col"), "Which the shader browns")
