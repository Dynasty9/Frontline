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
	assert(WaterView.SEA_CASCADES[0][0] == 1.0 and WaterView.SEA_CASCADES[0][1] == 0.0, "The first is the wind's own waves, running before it")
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
	assert(Vfx.bow_slam(0.0, 1.0, 0) == 0.0, "Level water throws nothing")
	assert(Vfx.bow_slam(0.3, 0.1, 0) == 0.0, "Nor does a boat dawdling, whatever the sea")
	assert(Vfx.bow_slam(0.05, 0.6, 0) > 0.0, "A light boat slaps into a small wave")
	assert(Vfx.bow_slam(0.05, 0.6, 2) == 0.0, "A ship shoulders it aside")
	assert(Vfx.bow_slam(0.12, 0.6, 2) > 0.0, "and plunges into a big one")
	assert(Vfx.bow_slam(0.06, 0.6, 1) < Vfx.bow_slam(0.09, 0.6, 1), "The more water, the harder")
	assert(Vfx.bow_slam(0.06, 0.25, 1) < Vfx.bow_slam(0.06, 0.6, 1), "The faster, the harder")
	assert(Vfx.bow_slam(5.0, 1.0, 0) == 1.0, "Never more than all of it")


func test_sand_follows_the_same_breakers() -> void:
	var g := WaterView.SWASH_GLSL
	assert(g.contains("time * %.2f) / %.2f" % [WaterView.SURF_C, WaterView.SURF_L]), "The breakers' speed and spacing")
	assert(g.contains("%.3f * 0.82" % WaterView.SURGE), "How high the run-up stands")
	assert(g.contains("y - (%.3f)" % WaterMap.LEVEL), "Measured from the sea's level")
	# the shoreline and the fronts' bends, as the surface has them
	for part: String in ["22.0 * sin(p.y * 0.0105 + ", "9.0 * sin(p.y * 0.031 + ", "4.0 * sin(p.y * 0.077 + ", "1.8 * sin(p.y * 0.043 + ", "0.7 * sin(p.y * 0.13 + "]:
		assert(g.contains(part) and WaterView.WATER_SHADER.contains(part), part)
	assert(Atmosphere.GROUND_SHADER.contains("swash_film(p, wpos.y, surf_coast, water_time)"), "The ground asks it")


func _shader_colour(src: String, name: String) -> Color:
	var re := RegEx.new()
	re.compile(name + "[^=;]*= vec3[(]([0-9.]+), ([0-9.]+), ([0-9.]+)[)]")
	var m := re.search(src)
	assert(m != null, "The water's shader gives %s a colour" % name)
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

