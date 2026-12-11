extends Node
## Cosmetic haze and transparent world symbols must stay readable at command zoom.

var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		TestRun.fail()


func _ready() -> void:
	TestRun.watch()
	Settings.no_save = true
	var atmo := Atmosphere.new()
	atmo.env = Environment.new()
	for mood: Variant in Atmosphere.MOODS:
		atmo.mood = mood
		atmo._d = Atmosphere.MOODS[mood]
		var previous := INF
		for distance: float in [10.0, 22.0, 32.0, 45.0, 120.0, 260.0, 600.0, 1200.0]:
			atmo._apply_haze(distance)
			var env := atmo.env
			check(env.fog_density > 0.0, "%s retains its atmosphere at %s m" % [mood, distance])
			check(env.fog_density < 1.0, "%s far scenery keeps its shape at %s m" % [mood, distance])
			# the plain fog is depth fog that starts past the battlefield: none over the ground in view
			check(env.fog_mode == Environment.FOG_MODE_DEPTH and env.fog_depth_begin >= distance + 40.0, "%s haze lies over the battlefield at %s m" % [mood, distance])
			var volume := env.volumetric_fog_density
			check(volume <= previous, "%s haze cannot grow as the camera pulls back" % mood)
			check(volume * distance <= 0.0481, "%s haze obscures too much at %s m" % [mood, distance])
			previous = volume
	# Switching from haze to another mood must also reset the volume density.
	atmo.mood = "day"
	atmo._d = Atmosphere.MOODS.day
	atmo._apply_haze(45.0)
	check(is_equal_approx(atmo.env.volumetric_fog_density, 0.0011 * Atmosphere.VOLUME_STRENGTH * Atmosphere.haze_distance_factor(45.0)), "day volume density resets after another mood")
	atmo.env.sky = Sky.new()
	atmo.sky_mat = ShaderMaterial.new()
	atmo._apply_sky()
	var daylight := atmo.env.sky.sky_material as ShaderMaterial
	check(daylight.get_shader_parameter("panorama") is Texture2D, "day sky binds a bundled panorama")
	check(not Atmosphere.PHOTO_SKY_SHADER.contains("TIME"), "static daylight does not invalidate the reflection cache each frame")
	var rotation: Basis = daylight.get_shader_parameter("rotation")
	var light := Basis.from_euler(Vector3(deg_to_rad(-52.0), deg_to_rad(-35.0), 0)).z
	var photo := rotation * light
	check(absf(acos(photo.y) / PI - 239.5 / 1024.0) < 0.001, "photographed sun aligns with the directional light elevation")
	for other: String in ["night", "rain", "golden", "day"]:
		atmo.mood = other
		atmo._d = Atmosphere.MOODS[other]
		atmo._apply_sky()
		check(atmo.env.sky.sky_material == (daylight if other == "day" else atmo.sky_mat), "sky switches with the lighting mood")
	var w := World.new()
	w.terrain = TerrainMap.new(w)
	w.terrain.landform.peak = 100.0
	atmo.world = w
	Settings.v.alpine_haze = false
	atmo._apply_haze(600.0)
	var thin := atmo.env.fog_density
	Settings.v.alpine_haze = true
	atmo._apply_haze(600.0)
	check(atmo.env.fog_density > thin, "Alpine haze can be enabled independently")
	w.cam = RtsCamera.new()
	w.add_child(w.cam)
	w.cam.rotation.x = -PI * 0.5
	atmo._apply_haze(600.0)
	check(is_equal_approx(atmo.env.fog_density, thin), "Overhead command views do not gain a thick haze blanket")
	Settings.v.alpine_haze = false
	atmo._apply_haze(600.0)
	check(is_equal_approx(atmo.env.fog_density, thin), "Disabling alpine haze restores command-camera clarity")
	w.free()
	atmo.free()
	MapSymbols.build_atlas(self)
	for friendly: Variant in [true, false]:
		for team: int in [0, 1, -1]:
			for glyph: Variant in MapSymbols.NATO_GLYPHS:
				var solid := MapSymbols._nato_key(friendly, team, glyph)
				var subtle := MapSymbols._nato_key(friendly, team, glyph, true)
				check(MapSymbols._cells.has(solid) and MapSymbols._cells.has(subtle), "both map and world variants exist for %s" % glyph)
				check(MapSymbols._cells[solid] != MapSymbols._cells[subtle], "world and map symbols never share an opaque atlas cell")
	for i in 3:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := MapSymbols.atlas.get_image()
		var solid: Rect2 = MapSymbols._cells[MapSymbols._nato_key(true, 0, "inf")]
		var subtle: Rect2 = MapSymbols._cells[MapSymbols._nato_key(true, 0, "inf", true)]
		# Above the diagonal crossing, but inside the rectangle's fill.
		var sample := Vector2i(MapSymbols.CELL * 0.5, MapSymbols.CELL * 0.5 - 6.0)
		var solid_alpha := img.get_pixelv(Vector2i(solid.position) + sample).a
		var subtle_alpha := img.get_pixelv(Vector2i(subtle.position) + sample).a
		check(solid_alpha > 0.7, "map counters remain solid")
		check(subtle_alpha < 0.2, "world counter interiors let the troops show through")
	if DisplayServer.get_name() != "headless":
		Sfx._ensure()
		while Music._task >= 0:
			await get_tree().process_frame
	print("VISIBILITYTEST %d checks, %d failures" % [checks, TestRun.failures])
	TestRun.quit(get_tree())
