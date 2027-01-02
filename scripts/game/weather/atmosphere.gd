class_name Atmosphere
extends Node3D
## Everything about the look of the battlefield: sky, sun, time of day,
## ground, roads, post-processing, and how the graphics settings apply.

const MOODS := {
	"day": {"elev": 52.0, "azim": -35.0, "sun": Color(1.0, 0.95, 0.86), "energy": 2.1, "zenith": Color(0.22, 0.42, 0.74),
		"horizon": Color(0.68, 0.76, 0.84), "fog": Color(0.66, 0.72, 0.8), "fog_d": 0.0012, "ambient": 0.55, "soft": 0.6, "clouds": 0.35, "exposure": 1.0},
	"golden": {"elev": 24.0, "azim": -60.0, "sun": Color(1.0, 0.82, 0.62), "energy": 2.3, "zenith": Color(0.24, 0.39, 0.64),
		"horizon": Color(0.92, 0.78, 0.62), "fog": Color(0.8, 0.74, 0.66), "fog_d": 0.0016, "ambient": 0.45, "soft": 0.8, "clouds": 0.3, "exposure": 1.05},
	"dawn": {"elev": 12.0, "azim": 70.0, "sun": Color(1.0, 0.72, 0.58), "energy": 1.9, "zenith": Color(0.2, 0.3, 0.52),
		"horizon": Color(0.9, 0.7, 0.62), "fog": Color(0.72, 0.68, 0.68), "fog_d": 0.0021, "ambient": 0.5, "soft": 1.0, "clouds": 0.25, "exposure": 1.15},
	# dusk: a hot low sun against the cold blue of the sky's half that has lost
	# it, so what the sun reaches burns orange and the shade goes blue (a brown
	# haze and a dim fill used to turn the whole field one muddy brown)
	"dusk": {"elev": 9.0, "azim": -95.0, "sun": Color(1.0, 0.6, 0.36), "energy": 2.7, "zenith": Color(0.15, 0.23, 0.48),
		"horizon": Color(0.86, 0.56, 0.42), "fog": Color(0.38, 0.41, 0.52), "fog_d": 0.002, "ambient": 0.55, "soft": 1.2, "clouds": 0.2, "exposure": 1.4},
	"overcast": {"elev": 60.0, "azim": -20.0, "sun": Color(0.86, 0.89, 0.94), "energy": 0.9, "zenith": Color(0.5, 0.53, 0.58),
		"horizon": Color(0.72, 0.74, 0.76), "fog": Color(0.66, 0.68, 0.7), "fog_d": 0.0035, "ambient": 0.85, "soft": 7.0, "clouds": 0.0, "exposure": 1.1},
	"night": {"elev": 42.0, "azim": 125.0, "sun": Color(0.55, 0.66, 0.98), "energy": 0.4, "zenith": Color(0.008, 0.012, 0.03),
		"horizon": Color(0.045, 0.06, 0.1), "fog": Color(0.05, 0.065, 0.1), "fog_d": 0.0022, "ambient": 0.2, "soft": 0.5, "clouds": 0.12, "exposure": 1.6},
	"rain": {"elev": 58.0, "azim": 15.0, "sun": Color(0.74, 0.78, 0.84), "energy": 0.75, "zenith": Color(0.27, 0.3, 0.34),
		"horizon": Color(0.46, 0.49, 0.52), "fog": Color(0.42, 0.45, 0.48), "fog_d": 0.0038, "ambient": 0.8, "soft": 6.0, "clouds": 0.0, "exposure": 1.2},
	# rain at dusk: a heavy, low grey-blue lid, the sun gone behind it low in
	# the west with only a faint warm band left along that horizon, the hills
	# lost in the rain, soft light with no shadows in it, and the street lamps
	# on, their light and the headlights' smeared down the wet roads
	"rain_dusk": {"elev": 6.0, "azim": -95.0, "sun": Color(0.72, 0.63, 0.57), "energy": 0.4, "zenith": Color(0.11, 0.13, 0.17),
		"horizon": Color(0.29, 0.3, 0.33), "fog": Color(0.24, 0.26, 0.3), "fog_d": 0.0052, "ambient": 0.55, "soft": 9.0, "clouds": 0.0, "exposure": 1.55},
	# rain at night: no moon or stars through the cloud, only the lamps, the
	# windows, the headlights and the fires, and every wet road doubling them
	"rain_night": {"elev": 72.0, "azim": 125.0, "sun": Color(0.56, 0.6, 0.7), "energy": 0.14, "zenith": Color(0.03, 0.036, 0.05),
		"horizon": Color(0.072, 0.084, 0.108), "fog": Color(0.068, 0.08, 0.104), "fog_d": 0.0042, "ambient": 0.26, "soft": 9.0, "clouds": 0.0, "exposure": 1.6},
	"hazy": {"elev": 38.0, "azim": 25.0, "sun": Color(1.0, 0.9, 0.76), "energy": 1.7, "zenith": Color(0.42, 0.52, 0.66),
		"horizon": Color(0.82, 0.8, 0.74), "fog": Color(0.8, 0.77, 0.7), "fog_d": 0.0042, "ambient": 0.65, "soft": 1.5, "clouds": 0.25, "exposure": 1.05},
	# a winter's day under a lid of snow cloud: no shadows to speak of, the light
	# coming off a pale sky and back off the snow, cold and blue-grey, and the
	# falling snow closing the distance in
	"snow": {"elev": 34.0, "azim": 30.0, "sun": Color(0.8, 0.85, 0.95), "energy": 0.55, "zenith": Color(0.5, 0.55, 0.63),
		"horizon": Color(0.76, 0.79, 0.83), "fog": Color(0.7, 0.73, 0.78), "fog_d": 0.0046, "ambient": 0.95, "soft": 9.0, "clouds": 0.0, "exposure": 1.0},
	# a sandstorm late in the afternoon: a low sun burning through the blown
	# sand, so that everything standing on the desert throws a long soft shadow,
	# and the desert itself gone a few hundred metres out in a wall of the same
	# colour as the sky
	"sandstorm": {"elev": 13.0, "azim": -43.0, "sun": Color(1.0, 0.85, 0.66), "energy": 3.0, "zenith": Color(0.42, 0.375, 0.31),
		"horizon": Color(0.63, 0.55, 0.44), "fog": Color(0.53, 0.46, 0.365), "fog_d": 0.0052, "ambient": 0.62, "soft": 1.6, "clouds": 0.0, "exposure": 1.05},
	# the same storm as the sun goes down in it: the light the red of a dying
	# fire and nearly level, the sky over it going dark, and what's burning on
	# the field soon brighter than the day
	"sand_dusk": {"elev": 9.0, "azim": -52.0, "sun": Color(1.0, 0.63, 0.38), "energy": 1.8, "zenith": Color(0.17, 0.175, 0.225),
		"horizon": Color(0.42, 0.31, 0.235), "fog": Color(0.29, 0.225, 0.185), "fog_d": 0.0052, "ambient": 0.6, "soft": 3.5, "clouds": 0.0, "exposure": 1.35},
	# a coast on the equator in the dry season, the middle of the afternoon: a
	# hard white-gold sun half way down the west, a sky bleached by salt haze and
	# the dust of a city with no paved streets left, and the far end of every
	# street gone pale in it
	"coast_day": {"elev": 38.0, "azim": -58.0, "sun": Color(1.0, 0.95, 0.85), "energy": 3.5, "zenith": Color(0.17, 0.38, 0.68),
		"horizon": Color(0.7, 0.77, 0.81), "fog": Color(0.62, 0.66, 0.67), "fog_d": 0.0042, "ambient": 0.36, "soft": 0.7, "clouds": 0.0, "exposure": 0.94},
	# the last hour of it: the sun low down the streets through the smoke of the day
	"coast_gold": {"elev": 17.0, "azim": -72.0, "sun": Color(1.0, 0.72, 0.43), "energy": 3.3, "zenith": Color(0.27, 0.32, 0.42),
		"horizon": Color(0.86, 0.64, 0.42), "fog": Color(0.68, 0.51, 0.35), "fog_d": 0.0052, "ambient": 0.38, "soft": 1.0, "clouds": 0.0, "exposure": 1.0},
	"coast_dusk": {"elev": 5.0, "azim": -86.0, "sun": Color(1.0, 0.5, 0.26), "energy": 2.0, "zenith": Color(0.09, 0.14, 0.24),
		"horizon": Color(0.62, 0.36, 0.22), "fog": Color(0.24, 0.21, 0.22), "fog_d": 0.004, "ambient": 0.4, "soft": 1.6, "clouds": 0.0, "exposure": 1.3},
	# a city with no electricity: a green-blue half light on the roofs, black in
	# the streets, and all the rest of it what's on fire, tracer and flares
	"coast_night": {"elev": 28.0, "azim": 150.0, "sun": Color(0.5, 0.78, 0.86), "energy": 0.3, "zenith": Color(0.004, 0.009, 0.014),
		"horizon": Color(0.022, 0.04, 0.046), "fog": Color(0.024, 0.04, 0.045), "fog_d": 0.0034, "ambient": 0.1, "soft": 0.6, "clouds": 0.0, "exposure": 1.45},
	"coast_dawn": {"elev": 9.0, "azim": 82.0, "sun": Color(1.0, 0.74, 0.5), "energy": 2.9, "zenith": Color(0.2, 0.32, 0.5),
		"horizon": Color(0.84, 0.7, 0.56), "fog": Color(0.56, 0.53, 0.49), "fog_d": 0.0056, "ambient": 0.4, "soft": 1.0, "clouds": 0.0, "exposure": 1.05},
}

# Atmospheric haze is scenery, not concealment. Keep its optical depth low at
# the command camera's focus, even when the player zooms all the way out.
# Fog of war and combat smoke have their own, unchanged gameplay rules.
const HAZE_STRENGTH := 0.25
## The plain fog is depth fog: none at all on the ground round the camera's
## focus, out to CLEAR_REACH past it, then thickening over HAZE_SPAN metres
## to what HAZE_STRENGTH's air would lay over that much distance. The fog's
## colour is the sky's light, far brighter than lit grass, so even the thin
## haze the old distance fog laid over the battlefield (about 2% of the light
## at the default view) paled every shadow and greyed every colour on it, more
## the further out the camera was zoomed: a grey film over a clear day. The
## battlefield is clear; only the scenery beyond it fades.
const HAZE_SPAN := 2500.0
## How far past the camera's focus the ground stays clear (m), by mood
## (otherwise CLEAR_REACH_ELSE): in rain, snow and haze the weather itself
## is in the air close by.
const CLEAR_REACH := {"rain": 40.0, "rain_dusk": 40.0, "rain_night": 40.0, "snow": 80.0, "hazy": 120.0, "sandstorm": 45.0, "sand_dusk": 45.0,
	"coast_day": 70.0, "coast_gold": 60.0, "coast_dusk": 60.0, "coast_night": 60.0, "coast_dawn": 50.0}
const CLEAR_REACH_ELSE := 300.0
## Moods whose air really does hide what's beyond the battlefield in view: how
## far past the clear reach the fog closes in (m), and how much of what's there
## it hides then. (Looks only, like the rest: who sees whom is Vision's.)
const MURK_SPAN := {"sandstorm": 480.0, "sand_dusk": 480.0, "coast_day": 900.0, "coast_gold": 800.0, "coast_dusk": 800.0, "coast_night": 700.0, "coast_dawn": 700.0}
const MURK := {"sandstorm": 0.99, "sand_dusk": 0.99, "coast_day": 0.82, "coast_gold": 0.86, "coast_dusk": 0.88, "coast_night": 0.92, "coast_dawn": 0.9}
const VOLUME_STRENGTH := 0.15
const HAZE_DISTANCE := 32.0
## How often a random battle's weather is snow (see pick_mood).
const SNOW_CHANCE := 0.06
## How often a random battle at dusk or by night is a wet one (see pick_mood).
const DARK_RAIN_CHANCE := 0.3
## The rainy moods after dark, and the time of day each is the wet one of.
const RAINY := {"rain_dusk": "dusk", "rain_night": "night"}


## Whether it rains in the mood: by day, at dusk or by night.
static func is_rain(m: String) -> bool:
	return m == "rain" or RAINY.has(m)


## Whether the mood is a night's, dry or wet.
static func is_night(m: String) -> bool:
	return m in ["night", "rain_night", "coast_night"]

var world: World
var mood := "golden"


## The battle's lighting mood: the one asked for, or one picked from the map
## seed (so the server knows it's raining without drawing anything).
static func pick_mood(settings: Dictionary) -> String:
	var pick := String(settings.get("mood", "random"))
	if not MOODS.has(pick):
		var r := RandomNumberGenerator.new()
		r.seed = int(settings.get("seed", 1)) * 7 + 3
		# weight the prettier moods a bit higher
		var bag := ["golden", "golden", "day", "day", "dawn", "dusk", "overcast", "hazy", "night", "rain"]
		pick = bag[r.randi() % bag.size()]
		# Now and then it snows instead: a second draw, so every other seed keeps
		# the weather it always had, and never over a seed that rains (the rain
		# damps the fires, Fires.wet, and snow changes no rules).
		if pick != "rain" and r.randf() < SNOW_CHANCE:
			pick = "snow"
		# And some dusks and nights it rains: a further draw, for those only, so
		# the rest keep theirs too.
		elif pick in ["dusk", "night"] and r.randf() < DARK_RAIN_CHANCE:
			pick = "rain_" + pick
		if not MOODS.has(pick):
			pick = MOODS.keys()[0]
	return pick
var env: Environment
var _fog_plan := FogPlan.new()  # the haze worked out each frame, set on env where it changed (_apply_haze)
## 0..1: the dust a nuclear burst has left hanging over the field (NukeFx)
var fallout_haze := 0.0
var _pall_on := false
var _pall_sat := 1.0  # the saturation the pall drains (restored when it's gone)
var we: WorldEnvironment
var sun: DirectionalLight3D
var rim: DirectionalLight3D
var sky_mat: ShaderMaterial
var _photo_sky: ShaderMaterial
var ground_mat: ShaderMaterial
## the ground's colour baked round the camera (Forward+): null where it's worked out every frame
var ground_cache: Node3D  # GroundCache, where it runs (GpuPasses)
var post_layer: CanvasLayer
var post_rect: ColorRect
var cam_attr: CameraAttributesPractical
var biome_img: Image
var biome_tex: ImageTexture
var detail_tex: ImageTexture
var _detail_img: Image  # detail_tex's top level, for CPU lookups that must match the shader
var _surface_img: Image  # the surface bake the ground shades with (see meadow_moisture)
var backdrop_tex: ImageTexture
var road_mat: ShaderMaterial
var grass: Grass
var mountain_clouds: Node3D
var light_probes: LightProbes  # (view) the skylight and bounce of streets and rooms
var window_lights: WindowLights  # (view) lamplight out of lit windows by dusk and night
var forest: DistantForest
var wildlife: Wildlife
var _d := {}
## The compositor passes (bounce light, contact shadows, lens and eye), once
## any is on (ScreenPasses).
var passes := ScreenPasses.new(self)
var heat := HeatHaze.new()  # what the heat haze bends the view over (only gathered while it's on)


var _phys_sky: ShaderMaterial
var _phys_on := false
var air: AirLayers  # the mist, haze and weather in the air (AirLayers)
var weather: WeatherGrid  # (air's) what's in the air over each part of the map
## How much of each mood the light is now: one at 1.0 while time stands still,
## two sharing it while Time passes blends one into the next (by_mood).
var weights := {}
## Counts relightings, for what follows the light by looking now and then
## (street lamps, the fog of war's shade).
var light_rev := 0


## `staged`: a frame goes by between its pieces (a client's loading screen,
## World._view_breath).
func setup(w: World, staged := false) -> void:
	world = w
	mood = w.mood if MOODS.has(w.mood) else pick_mood(w.settings)
	_d = MOODS[mood]
	weights = {mood: 1.0}
	_clock_start = mood
	RenderingServer.global_shader_parameter_set("window_glow", lamplight(mood))
	RenderingServer.global_shader_parameter_set("room_day", room_daylight(_d))
	_make_noise()
	CloudShadow.set_sky(biome_tex, float(_d.clouds))
	_build_env()
	CloudShadow.set_sun(sun)
	if staged:
		await w._view_breath("sky")
	await _build_ground(staged)
	if staged:
		await w._view_breath("ground")
	light_probes = LightProbes.new()
	add_child(light_probes)
	light_probes.setup(self)
	window_lights = WindowLights.new()
	window_lights.setup(self)
	add_child(window_lights)
	if OS.has_environment("FL_DEBUG_FLIP_SHOT"):
		_debug_flip(OS.get_environment("FL_DEBUG_FLIP_SHOT"), StringName(OS.get_environment("FL_DEBUG_FLIP")))
	_build_post()
	mountain_clouds = preload("res://scripts/game/weather/mountain_clouds.gd").new()
	add_child(mountain_clouds)
	mountain_clouds.setup(self)
	if staged:
		await w._view_breath("light probes, clouds")
	grass = Grass.new()
	grass.name = "Grass"
	grass.atmo = self
	add_child(grass)
	grass.set_deform(deform_tex)
	ground_mat.set_shader_parameter("battle_scars", grass.scar_tex)
	ground_mat.set_shader_parameter("scars_ready", true)
	if staged:
		await w._view_breath("grass")
	wildlife = Wildlife.new()
	wildlife.name = "Wildlife"
	wildlife.world = world
	add_child(wildlife)
	air = AirLayers.new()
	add_child(air)
	air.setup(self)
	weather = air.grid
	Settings.changed.connect(apply_settings)
	apply_settings()
	if Sfx.enabled and world.has_view:
		_wind = Sfx.make_ambience("wind", WIND_DB.x)
		add_child(_wind)
		Music.play_cue("battle")
	_setup_rain()
	_setup_snow()


# --- noise textures shared by the ground shader and grass placement -------------

func _make_noise() -> void:
	var n := FastNoiseLite.new()
	n.seed = int(world.settings.get("seed", 1)) % 100000
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 4
	biome_img = world.terrain.biome_img if world.terrain else n.get_seamless_image(512, 512, false, false, 0.1, true)
	biome_tex = ImageTexture.create_from_image(biome_img)
	var d := FastNoiseLite.new()
	d.seed = n.seed + 11
	d.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	d.frequency = 0.035
	d.fractal_type = FastNoiseLite.FRACTAL_FBM
	d.fractal_octaves = 5
	var di := d.get_seamless_image(256, 256, false, false, 0.1, true)
	_detail_img = di.duplicate()
	di.generate_mipmaps()
	detail_tex = ImageTexture.create_from_image(di)
	# (a scenario's level field, a fen or the steppe: the land round it is
	# lowland, not mountains)
	var lowland := is_lowland(world.settings)
	# (a mission fought on a real plain says how flat its own horizon is)
	var flatness := float(MissionList.find(String(world.settings.get("mission", ""))).get("horizon", Biomes.horizon(Biomes.of(world.settings))))
	# The country beyond the map is most of a second to work out, and nothing
	# is drawn of it under the loading screen: a worker makes it while the rest
	# of the view is put together, and the texture everything already holds
	# takes it once it's there (_take_backdrop).
	backdrop_tex = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGF))
	var country_seed := n.seed
	var job := func() -> void: _backdrop_img = BackdropCountry.lowland_image(country_seed, flatness) if lowland else BackdropCountry.backdrop_image(country_seed)
	if OS.has_feature("nothreads"):
		job.call()
		_take_backdrop(true)
	else:
		_backdrop_task = ViewJobs.add(job, "The country beyond the map")


var _backdrop_task := -1
var _backdrop_img: Image


## The country beyond the map, once its worker has made it (`wait`: now,
## since what comes next is drawn or baked from it).
func _take_backdrop(wait: bool) -> void:
	if _backdrop_task >= 0:
		if not wait and not ViewJobs.is_done(_backdrop_task):
			return
		ViewJobs.finish(_backdrop_task)
		_backdrop_task = -1
	if _backdrop_img != null:
		backdrop_tex.set_image(_backdrop_img)
		_backdrop_img = null


## 0..1 biome value at a world position (same data the ground shader uses).
func biome_at(p: Vector3) -> float:
	return GroundCover.biome_of(biome_img, p)


func grass_amount(p: Vector3) -> float:
	return GroundCover.grass_amount_of(world.terrain.landform, world.terrain.slopes, biome_img, p)


## The ground shader's meadow_moisture() on the CPU, for the grass clumps: 0 a
## dry crest, 1 a damp hollow or river bank. Before the surface is baked, 0.5.
func meadow_moisture(p: Vector3) -> float:
	return GroundCover.moisture_of(_surface_img, _detail_img, world.terrain.landform, _habitat, p)


## Grass stays green along the river and around the ponds: the drainage channel
## of the surface bake (alpha) is raised within a few tens of metres of fresh water.
func _wet_banks(img: Image) -> void:
	var water: WaterMap = world.water
	if water == null or water.mask == null:
		return
	var size := img.get_width()
	var cell := MapDims.SIZE / size
	var far := 1e9
	var distance := PackedFloat32Array()
	distance.resize(size * size)
	var mask_size := water.mask.get_width()
	var corners: Array[Vector2] = [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]
	for z in size:
		for x in size:
			var wet := false
			for o in corners:
				var mx := clampi(int((x + o.x) * cell), 0, mask_size - 1)
				var mz := clampi(int((z + o.y) * cell), 0, mask_size - 1)
				var m := water.mask.get_pixel(mx, mz)
				if m.a > 0.0 and m.b < 0.5:
					wet = true
					break
			distance[z * size + x] = 0.0 if wet else far
	# Two chamfer passes give every cell its distance (in cells) to fresh water.
	for z in size:
		for x in size:
			var i := z * size + x
			var d := distance[i]
			if x > 0:
				d = minf(d, distance[i - 1] + 1.0)
			if z > 0:
				d = minf(d, distance[i - size] + 1.0)
				if x > 0:
					d = minf(d, distance[i - size - 1] + 1.414)
				if x < size - 1:
					d = minf(d, distance[i - size + 1] + 1.414)
			distance[i] = d
	for z in range(size - 1, -1, -1):
		for x in range(size - 1, -1, -1):
			var i := z * size + x
			var d := distance[i]
			if x < size - 1:
				d = minf(d, distance[i + 1] + 1.0)
			if z < size - 1:
				d = minf(d, distance[i + size] + 1.0)
				if x < size - 1:
					d = minf(d, distance[i + size + 1] + 1.414)
				if x > 0:
					d = minf(d, distance[i + size - 1] + 1.414)
			distance[i] = d
	var changed := false
	for z in size:
		for x in size:
			var metres := distance[z * size + x] * cell
			if metres > 40.0:
				continue
			var c := img.get_pixel(x, z)
			var bank := (1.0 - smoothstep(4.0, 40.0, metres)) * 0.75
			if bank > c.a:
				c.a = bank
				img.set_pixel(x, z, c)
				changed = true
	if changed and img.has_mipmaps():
		img.clear_mipmaps()
		img.generate_mipmaps()



# --- environment ---------------------------------------------------------------------

## The physical sky for this mood (Settings > Graphics > Physical sky; not in
## the browser, whose renderer would march it per pixel on a phone's GPU).
func _use_phys_sky() -> bool:
	if not bool(Settings.get_v("phys_sky")) or OS.has_feature("web"):
		return false
	# (midday's photograph has its clouds painted in: under the volumetric ones
	# the sky is scattered at midday too, as Time passes does)
	return PhysicalSky.MOODS.has(mood) or (mood == "day" and _vclouds_wanted())


func _apply_sky() -> void:
	if _clock_on:
		_apply_clock_sky()
		return
	_phys_on = _use_phys_sky()
	if _phys_on:
		if _phys_sky == null:
			_phys_sky = PhysicalSky.make(mood)
		else:
			PhysicalSky.apply(_phys_sky, mood)
		if sun:
			PhysicalSky.set_sun(_phys_sky, sun)
		env.sky.sky_material = _phys_sky
		# a finer radiance map: the scattered sky is what vehicles and water reflect
		env.sky.radiance_size = Sky.RADIANCE_SIZE_256
		_apply_vclouds()
		return
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	if mood != "day" or _vclouds_wanted():
		env.sky.sky_material = sky_mat
		_apply_vclouds()
		return
	if _photo_sky == null:
		_photo_sky = ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = PHOTO_SKY_SHADER
		_photo_sky.shader = shader
		_photo_sky.set_shader_parameter("panorama", Pictures.of(PANORAMA))
	_photo_sky.set_shader_parameter("rotation", photo_rotation(float(_d.elev), float(_d.azim)))
	env.sky.sky_material = _photo_sky
	_apply_vclouds()  # (none in the photograph: the others' go)


## The photographed sky turned so that its sun stands where the light comes
## from (elevation, azimuth in degrees).
static func photo_rotation(elev: float, azim: float) -> Basis:
	# The HDR's brightest pixel is the sun, at (1218, 239) in its 2048 x 1024 panorama.
	var longitude := (1218.5 / 2048.0) * TAU
	var latitude := (239.5 / 1024.0) * PI
	var photographed := Vector3(sin(longitude) * sin(latitude), cos(latitude), -cos(longitude) * sin(latitude))
	var lit := Basis.from_euler(Vector3(deg_to_rad(-elev), deg_to_rad(azim), 0)).z
	return Basis(Quaternion(lit, photographed))


func _build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = _make_sky()
	_apply_sky()
	_set_env_look()
	we = WorldEnvironment.new()
	we.environment = env
	cam_attr = CameraAttributesPractical.new()
	we.camera_attributes = cam_attr
	add_child(we)

	sun = _make_sun()
	add_child(sun)
	# cool fill from the opposite side so silhouettes read against the ground
	rim = _make_rim()
	add_child(rim)
	if _phys_on:
		PhysicalSky.set_sun(_phys_sky, sun)
	_apply_vclouds()


## The sky dome: its shader, set for this battle's mood.
func _make_sky() -> Sky:
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = with_photo(SKY_SHADER)
	_sky_shader = sh
	sky_mat.shader = sh
	sky_mat.set_shader_parameter("ground_col", Color(0.24, 0.23, 0.2))
	sky_mat.set_shader_parameter("night_cloud", Color(0.06, 0.06, 0.06).linear_to_srgb())
	_set_sky_mood(sky_mat, _d.sun)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	return sky


## How the scene is lit and finished: ambient and reflected light from the
## sky, the tonemap, glow, fog and haze, the screen-space and global
## illumination effects' tuning, the volumetric fog and the colour grade.
func _set_env_look() -> void:
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(_d.ambient)
	env.ambient_light_sky_contribution = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = base_exposure()
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.6)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.8)
	env.set_glow_level(4, 0.6)
	env.set_glow_level(5, 0.4)
	env.fog_enabled = true
	env.fog_light_color = _d.fog
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = FOG_SCATTER_K
	env.fog_density = haze_amount(float(_d.fog_d) * HAZE_STRENGTH)
	env.fog_sky_affect = 0.35
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.4
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	env.ssil_radius = 6.0
	env.ssil_intensity = 0.9
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.4
	env.sdfgi_energy = 0.9
	env.volumetric_fog_density = by_mood(VOLUME_FOG, 0.0011) * VOLUME_STRENGTH
	env.volumetric_fog_albedo = (_d.fog as Color).lerp(Color(0.9, 0.9, 0.9), 0.55)
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 260.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_gi_inject = 0.4
	env.volumetric_fog_sky_affect = 0.15
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = by_mood(SATURATION, 1.1)


## The sun, placed and coloured for the mood, with its shadow cascades.
func _make_sun() -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	_place_sun(s)
	s.light_angular_distance = float(_d.soft)
	s.shadow_enabled = true
	s.shadow_bias = 0.04
	s.shadow_normal_bias = 1.2
	s.shadow_blur = 1.2
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	s.directional_shadow_max_distance = 800.0
	s.directional_shadow_blend_splits = true
	s.directional_shadow_fade_start = 0.85
	s.light_volumetric_fog_energy = 0.8
	return s


## The cool fill from the opposite side.
func _make_rim() -> DirectionalLight3D:
	var r := DirectionalLight3D.new()
	_place_rim(r)
	r.light_color = Color(0.6, 0.72, 0.95)
	r.shadow_enabled = false
	r.light_specular = 0.3
	r.light_volumetric_fog_energy = 0.0
	return r


## A painted sky's colours, clouds, stars and sun for the mood, the sun's
## colour as given.
func _set_sky_mood(m: ShaderMaterial, sun_col: Color) -> void:
	m.set_shader_parameter("zenith", _d.zenith)
	m.set_shader_parameter("horizon", _d.horizon)
	m.set_shader_parameter("far_side", by_mood(EARTH_SHADOW, 0.0))
	m.set_shader_parameter("sun_col", sun_col)
	m.set_shader_parameter("cloud_cover", by_mood(CLOUDINESS, 0.55))
	m.set_shader_parameter("stars", by_mood(STARS, 0.0))
	m.set_shader_parameter("dark_cloud", by_mood(DARK_CLOUD, 0.0))
	m.set_shader_parameter("sun_disc", by_mood(SUN_DISC, 1.0))
	m.set_shader_parameter("sun_glow", by_mood(SUN_GLOW, 1.0))


## The sun where the mood puts it, its colour and strength.
func _place_sun(s: DirectionalLight3D) -> void:
	s.rotation_degrees = Vector3(-float(_d.elev), float(_d.azim), 0)
	s.light_color = _d.sun
	s.light_energy = float(_d.energy)
	s.light_specular = _sun_specular()


## The fill light opposite the sun, dimmer under a grey sky.
func _place_rim(r: DirectionalLight3D) -> void:
	r.rotation_degrees = Vector3(-25.0, float(_d.azim) + 180.0, 0)
	r.light_energy = 0.12 if mood in ["overcast", "snow"] else 0.28


var trench_net: TrenchNet
var _blank_mask: ImageTexture


## Every shader that draws the ground surface skips the trench holes.
func set_trench_mask(t: Texture2D) -> void:
	for m: Variant in [ground_mat, road_mat]:
		if m:
			Mats.set_shared(m, &"trench_mask", t)
	Mats.set_ground_maps(null, t)
	if grass:
		grass.set_trench_mask(t)


var deform_tex: Texture2DArray
var _deform_tiles: TerrainTexture
var _deform_t := 0.0
var _surface_baked := false
var _surface_job: Landform.SurfaceBake = null  # the ground's light being baked
var _surface_began := 0
var _scenery_bake: SubViewport
var _scenery_material: ShaderMaterial
var _terrain_probe: ReflectionProbe
var GROUND_HALF := MapDims.HALF + 8.0
var GROUND_CHUNKS := ceili(GROUND_HALF * 2.0 / WebDecals.CHUNK_MAX)  # (WebDecals.chunk_side follows these)
## Chunks a side in a distant block of ground (see _build_ground), and how far
## from the camera a block's middle must be for it to stand in for its chunks:
## far enough that none of them is near enough for its fine grid (a chunk's
## middle is at most 1.5 chunks' diagonal from its block's, some 134 m).
const GROUND_GROUP := 4
const GROUND_GROUP_LOD := 400.0


const TERRAIN_MATERIALS := ["rock_face_03", "aerial_rocks_02", "aerial_grass_rock", "snow_02", "forest_leaves_02"]
## After the shore gravel (layer 5): dry turf (6), a 90 m drone survey of grazed
## grassland (7) and rutted soil (8), all in the same two samplers.
const MEADOW_MATERIALS := ["grass_ground", "rocky_terrain_02", "dirt_aerial_02"]
## Rain-cut gullies (9) and a close 1.3 m soil scan for excavated cuts (10).
## The gullies are baked by tools/bake_alpine_assets.py eroded_face.
const DETAIL_MATERIALS := ["eroded_face", "brown_mud"]
## Then the roads: the supply tracks' trail grit (11) and the gravel roads'
## loose aggregate (12), town scans (assets/town) with their height in alpha.
const TRACK_MATERIALS := ["rocky_trail_02", "gravel_floor_02"]
static var _material_arrays: Array[Texture2DArray] = []
static var _material_images: Array[Image] = []  # the layers read so far of the set being made


static func terrain_materials() -> Array[Texture2DArray]:
	while not _material_step(true):
		pass
	return _material_arrays


## The ground's material layers put together while the menu is up, a
## photograph a call and then the set of them: a fifth of a second of every
## first battle's loading screen otherwise. Only what the menu has read
## already (World.view_assets) is taken, so it waits for no file. True once
## both sets are made.
static func warm_materials() -> bool:
	return _material_step(false)


## One step of terrain_materials: a layer read, or a set of them made into its
## array. With `wait`, a file not yet in memory is read here and now.
static func _material_step(wait: bool) -> bool:
	if _material_arrays.size() == MATERIAL_SETS.size():
		return true
	# One sampler per channel set leaves room for water and deformation on WebGL 2.
	var paths := material_paths(MATERIAL_SETS[_material_arrays.size()])
	if _material_images.size() < paths.size():
		var path := paths[_material_images.size()]
		if not wait and not ResourceLoader.has_cached(path):
			return false
		var texture: Texture2D = load(path)
		var image := texture.get_image()
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)  # (the town's gravel, a photograph without height)
		_material_images.append(image)
		return false
	var array := Texture2DArray.new()
	var error := array.create_from_images(_material_images)
	assert(error == OK, "Terrain material layers must share size, format and mipmaps")
	_material_arrays.append(array)
	_material_images = []
	return _material_arrays.size() == MATERIAL_SETS.size()


const MATERIAL_SETS: Array[String] = ["color_height", "surface"]


## The files one of terrain_materials' two sets is read from, a layer each in
## the shader's order. (Twenty-six files between them, most of a second and a
## half of the first battle's loading: World.view_assets has them read while
## the menu is up.)
static func material_paths(suffix: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for nm: String in TERRAIN_MATERIALS:
		paths.append("res://assets/terrain/%s_%s.png" % [nm, suffix])
	paths.append("res://assets/town/gravelly_sand_color.jpg" if suffix == "color_height" else "res://assets/town/gravelly_sand_surface.png")
	for nm: String in MEADOW_MATERIALS + DETAIL_MATERIALS:
		paths.append("res://assets/terrain/%s_%s.png" % [nm, suffix])
	for nm: String in TRACK_MATERIALS:
		paths.append("res://assets/town/%s_%s.png" % [nm, suffix])
	return paths


const GROUND_FLAGS := CloudShadow.OWN_LIGHT | CloudShadow.PROBES_SPLIT
## Measuring: FL_GROUND_NO_PROBES=1 draws the ground without the light
## probes' term (wrong light under roofs and by walls), to price it;
## FL_GROUND_PROBES=pixel works all of it out once a pixel, as before the split.
static var _ground_draw_flags := _ground_flags()


static func _ground_flags() -> int:
	if OS.has_environment("FL_GROUND_NO_PROBES"):
		return GROUND_FLAGS & ~CloudShadow.PROBES_SPLIT
	if OS.get_environment("FL_GROUND_PROBES") == "pixel":
		return (GROUND_FLAGS & ~CloudShadow.PROBES_SPLIT) | CloudShadow.PROBES
	return GROUND_FLAGS


## How many rows of pixels the 3D view is drawn at (the window's, scaled by
## the 3D scale): the visible rect is in the UI's own units, which with the
## content scale on are fewer (700 for a 1080-row window).
func _drawn_height() -> float:
	var vp := get_viewport()
	return float(vp.get_texture().get_size().y) * vp.scaling_3d_scale


## The ground's and the roads' shaders as CloudShadow.make is given them (and
## ShaderBudget's test).
static func ground_source() -> String:
	var code := MapDims.shader(GROUND_SHADER.replace("// BACKDROP_HEIGHT", BACKDROP_HEIGHT).replace("// RAIN_DROPS", Mats.RAIN_DROPS + WetLights.GLSL))
	# FL_GROUND_NO_WET_STREAKS (measuring only): the ground built without the
	# wet lights' reflections, to time what their code alone costs it dry
	if OS.has_environment("FL_GROUND_NO_WET_STREAKS"):
		code = code.replace("EMISSION += wet_light_streaks(wpos, n, CAMERA_POSITION_WORLD, ROUGHNESS, wet_k);", "")
	return profiled_ground(code) if OS.has_environment("FL_GROUND_PROFILE") else code


## The ground shader's costly parts, each behind a bit of a `ground_skip`
## uniform, to time what each costs the graphics card (main.gd's
## --ground-profile): [name, the line that opens it, which of its
## occurrences]. Only for measuring: the bits change how the ground looks.
const GROUND_PARTS := [
	["all colour", "\tif (!IN_SHADOW_PASS) {", 0],
	["meadow", "\t\tif (meadow_turf > 0.001) {", 0],
	["mud", "\t\tif (mud_cover > 0.001) {", 0],
	["hollows", "\t\tif (hollow > 0.001) {", 0],
	["rock reads", "\t\tif (rocky) {", 0],
	["gullies", "\t\tif (gully_face > 0.001) {", 0],
	["stony shoulders", "\t\tif (terrain_detail && stony > 0.001) {", 0],
	["woodland litter", "\t\tif (terrain_detail) {", 0],
	["fans", "\t\tif (terrain_detail && fan > 0.001) {", 0],
	["roads", "\t\tif (woodland_ready && edge < ", 0],
	["field tracks", "\t\tif (woodland_ready && edge < ", 0],  # (the second: the first has its bit by now)
	["shell scars", "\t\tif (scars_ready && edge < ", 0],
	["crater normals", "\t\tif (!outside) {", 0],
	["sun light extras", "\tif (LIGHT_IS_DIRECTIONAL && cloud_is_sun(LIGHT, VIEW_MATRIX)) {", 0],
]


static func profiled_ground(code: String) -> String:
	var out := code.replace("void fragment() {", "uniform int ground_skip = 0;\n\nvoid fragment() {")
	for i in GROUND_PARTS.size():
		var line: String = GROUND_PARTS[i][1]
		var at := -1
		for k in int(GROUND_PARTS[i][2]) + 1:
			at = out.find(line, at + 1)
			if at < 0:
				break
		if at < 0:
			push_warning("ground profile: no %s" % GROUND_PARTS[i][0])
			continue
		var cond_at := out.find("if (", at) + 4
		out = out.substr(0, cond_at) + "(ground_skip & %d) == 0 && " % (1 << i) + out.substr(cond_at)
	return _ground_cuts(out)


## The colour work's cut points (--ground-profile): [name, bit]. Switched on,
## a cut skips the rest of the ground's colour work from there (each opens a
## block to the colour block's end: a fragment can't return), so what it
## saves is what everything after it costs.
static var ground_cuts: Array = []
const GROUND_CUT_COUNT := 12
const GROUND_CUT_BIT := 16


## Cut points at even steps down the colour block's own statements (not inside
## its inner blocks or #if sections), each behind a bit of ground_skip.
static func _line_with(lines: PackedStringArray, text: String, after: int) -> int:
	for i in range(after, lines.size()):
		if lines[i].contains(text):
			return i
	return lines.size()


static func _ground_cuts(code: String) -> String:
	ground_cuts = []
	var lines := code.split("\n")
	var start := -1
	for i in lines.size():
		if lines[i].contains("!IN_SHADOW_PASS) {") and lines[i].contains("ground_skip"):
			start = i
			break
	if start < 0:
		return code
	var depth := 1
	var pre := 0
	var spots: Array[int] = []
	var ended := true
	var end := -1
	for i in range(start + 1, lines.size()):
		var line := lines[i].strip_edges()
		if line.begins_with("#if"):
			pre += 1
		elif line.begins_with("#endif"):
			pre -= 1
		if depth == 1 and pre == 0 and ended and not line.is_empty() and not line.begins_with("//") and not line.begins_with("#") and not line.begins_with("}"):
			spots.append(i)
		var code_part := line.split("//")[0]
		depth += code_part.count("{") - code_part.count("}")
		if depth <= 0:
			end = i
			break
		if not code_part.strip_edges().is_empty():
			ended = code_part.strip_edges().ends_with(";") or code_part.strip_edges().ends_with("}") or code_part.strip_edges().ends_with("{")
	# FL_GROUND_CUT_FROM: only from the statement that holds this text on, for
	# a finer look at one stretch (e.g. "float e = 0.12", the normals)
	var from := OS.get_environment("FL_GROUND_CUT_FROM")
	if from != "":
		spots = spots.filter(func(i: int) -> bool: return i >= _line_with(lines, from, start))
	if spots.size() < 2 or end < 0:
		return code
	var picks: Array[int] = []
	for k in GROUND_CUT_COUNT:
		var at: int = spots[int(float(k) * spots.size() / GROUND_CUT_COUNT)]
		if not at in picks:
			picks.append(at)
	lines.insert(end, "\t\t" + "}".repeat(picks.size()))
	for k in range(picks.size() - 1, -1, -1):
		var at := picks[k]
		var bit := GROUND_CUT_BIT + k
		ground_cuts.push_front(["cut %d (line %d): %s" % [k, at - start, lines[at].strip_edges().left(48)], bit])
		lines.insert(at, "\t\tif ((ground_skip & %d) == 0) {" % (1 << bit))
	return "\n".join(lines)


static func road_source(wet := true) -> String:
	var src: String = ROAD_SHADER
	if not wet:
		src = src.replace("ALPHA = paved;", "").replace("if (paved <= 0.001) {", "if (paved <= 0.5) {")
	return Mats.code(MapDims.shader(src.replace("// STREET_SURFACE", Mats.ASPHALT_SHADER).replace("// RAIN_DROPS", Mats.RAIN_DROPS + WetLights.GLSL + (WetLights.MIRROR_GLSL if wet else NO_MIRROR))))


## WetLights.MIRROR_GLSL for a dry road, which mirrors nothing.
const NO_MIRROR := """
vec4 wet_mirror(vec3 vp, vec3 vn, mat4 proj, mat4 inv_proj, float wm_rough, float wm_wet) {
	return vec4(0.0);
}
"""
var _road_shaders: Array[Shader] = [null, null]  # the town's roads dry and wet, each made when first wanted


## Draws the town's roads for how wet they are. A wet road mirrors the street,
## so it reads the picture drawn so far, and the engine draws whatever does
## that after everything solid: over ground already lit under it, and blended.
## That's 1.0 to 1.3 ms a frame in a town at Cinematic (1728x1080 on the Mac)
## that a dry road needn't pay: it's solid, and hides the ground under it.
## (The browser mirrors nothing and keeps the one road; FL_ROAD_WET=1 keeps the
## wet one everywhere, to compare.)
func _pick_road(wet: float) -> void:
	var i := 1 if wet > 0.0 or Vfx.gl or OS.has_environment("FL_ROAD_WET") else 0
	if _road_shaders[i] == null:
		_road_shaders[i] = CloudShadow.make(road_source(i == 1), CloudShadow.PROBES)
	if road_mat.shader != _road_shaders[i]:
		road_mat.shader = _road_shaders[i]


## The battlefield's chunks of ground, each drawn on the grid its nearest
## point from the camera calls for (_ground_lod): 0 the finest, about half a
## metre, then 1, 2 and 4 m. Small far triangles cost the graphics card whole
## 2x2 blocks of pixels each; the 0.5 m grid out to 170 m was ~3 ms of a 17 ms
## frame at 1440p (RTX 3090) for craters a few pixels across.
var _ground_chunks: Array[MeshInstance3D] = []
var _chunk_level := PackedInt32Array()
var _level_meshes: Array[Mesh] = []
var _lod_eye := Vector3.INF
var _lod_min := 0  # (the Low preset starts at the 1 m grid)
## How far (from the camera to a chunk's nearest point) each grid reaches:
## the 0.5, 1 and 2 m grids; beyond the last, 4 m. Each finer grid's vertices
## slide onto the next one's over the last GROUND_LOD_BAND of its reach, so
## a chunk changing grid changes nothing on screen (the shader's lod_eye).
var ground_lod_ranges := Vector3(56.0, 112.0, 200.0)
const GROUND_LOD_BAND := 0.3
## (cells a chunk side on the coarsest grid: see _build_ground)
var _coarse_cells := 16


## Picks each chunk's grid for where the camera is. The chunk's nearest point
## decides it, so every vertex of a chunk on grid k is at least as far as the
## reach of grid k-1 and has fully slid onto grid k: neighbouring chunks on
## different grids meet without a crack, and nothing moves when one changes.
func _ground_lod() -> void:
	if _ground_chunks.is_empty() or ground_mat == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	if eye.distance_squared_to(_lod_eye) < 0.25:
		return
	_lod_eye = eye
	ground_mat.set_shader_parameter("lod_eye", eye)
	ground_mat.set_shader_parameter("lod_ranges", ground_lod_ranges)
	var n := GROUND_CHUNKS
	var cs := GROUND_HALF * 2.0 / n
	var reach := ground_lod_ranges.z
	var x0 := clampi(floori((eye.x - reach + GROUND_HALF) / cs), 0, n - 1)
	var x1 := clampi(floori((eye.x + reach + GROUND_HALF) / cs), 0, n - 1)
	var z0 := clampi(floori((eye.z - reach + GROUND_HALF) / cs), 0, n - 1)
	var z1 := clampi(floori((eye.z + reach + GROUND_HALF) / cs), 0, n - 1)
	for i in _chunk_level.size():
		# (those left outside the window go back to the coarsest grid)
		if _chunk_level[i] < 3:
			var cx := i / n
			var cz := i % n
			if cx < x0 or cx > x1 or cz < z0 or cz > z1:
				_set_chunk_level(i, 3)
	for cx in range(x0, x1 + 1):
		for cz in range(z0, z1 + 1):
			var i := cx * n + cz
			var mi := _ground_chunks[i]
			var box := mi.custom_aabb
			box.position += mi.position
			var near := eye.clamp(box.position, box.end)
			var d := eye.distance_to(near)
			var level := 0 if d < ground_lod_ranges.x else (1 if d < ground_lod_ranges.y else (2 if d < ground_lod_ranges.z else 3))
			_set_chunk_level(i, maxi(level, _lod_min))


func _set_chunk_level(i: int, level: int) -> void:
	if _chunk_level[i] != level:
		_chunk_level[i] = level
		_ground_chunks[i].mesh = _level_meshes[level]


## For measuring only (PerfRun._ground_profile): the grids' reaches, or as built
## with Vector3.ZERO.
func ground_grid_trial(ranges: Vector3) -> void:
	ground_lod_ranges = Vector3(56.0, 112.0, 200.0) if ranges == Vector3.ZERO else ranges
	_lod_eye = Vector3.INF
	_ground_lod()


## For measuring only (PerfRun._ground_profile): [name, ground_skip bit] of every
## part and cut of the ground shader that can be switched off.
func ground_profile_bits() -> Array:
	var bits: Array = []
	for i in GROUND_PARTS.size():
		bits.append([GROUND_PARTS[i][0], i])
	bits.append_array(ground_cuts)
	return bits


## For measuring only: whether the ground casts into the sun's shadow maps.
func ground_shadow_trial(on: bool) -> void:
	for n in get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).material_override == ground_mat:
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_ground(staged := false) -> void:
	_blank_mask = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_R8))
	ground_mat = ShaderMaterial.new()
	var cache := GpuPasses.ground_cache()
	ground_mat.shader = CloudShadow.make(cache.with_defines(ground_source(), cache.defines()) if cache else ground_source(), _ground_draw_flags)
	ground_mat.set_shader_parameter("vertex_lit", ProjectSettings.get_setting_with_override("rendering/shading/overrides/force_vertex_shading"))
	ground_mat.set_shader_parameter("biome_tex", biome_tex)
	ground_mat.set_shader_parameter("detail_tex", detail_tex)
	ground_mat.set_shader_parameter("backdrop_tex", backdrop_tex)
	var materials := terrain_materials()
	ground_mat.set_shader_parameter("material_colors", materials[0])
	ground_mat.set_shader_parameter("material_surfaces", materials[1])
	ground_mat.set_shader_parameter("meadow_grass", Pictures.of("res://assets/town/leafy_grass_color.jpg"))
	ground_mat.set_shader_parameter("sun_tint", _d.sun)
	ground_mat.set_shader_parameter("air_color", air_tint())
	ground_mat.set_shader_parameter("wet", 1.0 if soaked() else 0.0)
	var country := Biomes.of(world.settings)
	ground_mat.set_shader_parameter("land_damp", float(Biomes.MOISTURE.get(country, 0.0)))
	ground_mat.set_shader_parameter("land_straw", float(Biomes.STRAW.get(country, 0.0)))
	ground_mat.set_shader_parameter("land_sand", float(Biomes.SAND.get(country, 0.0)))
	ground_mat.set_shader_parameter("land_dry", 1.0 if Biomes.dry(country) else 0.0)
	ground_mat.set_shader_parameter("trench_mask", _blank_mask)
	var ring: Node3D = await _ground_ring_staged(GROUND_HALF, MapDims.HALF + 1800.0) if staged else _ground_ring(GROUND_HALF, MapDims.HALF + 1800.0)
	add_child(ring)
	if staged:
		await world._view_breath("ground: material, ring")
	# the battlefield itself: chunks of fine grid (culled one by one), all
	# sharing one mesh; the shader lifts or sinks each vertex to the ground height
	if world.terrain and world.terrain.deform_img:
		_deform_tiles = TerrainTexture.new(world.terrain.deform_img)
	else:
		_deform_tiles = TerrainTexture.new(Image.create(TerrainTexture.TILE, TerrainTexture.TILE, false, Image.FORMAT_RH))
	deform_tex = _deform_tiles.texture
	_deform_tiles.uploaded.connect(_deform_uploaded)
	ground_mat.set_shader_parameter("deform_tex", deform_tex)
	if cache:
		ground_cache = cache.new()
		ground_cache.name = "GroundCache"
		add_child(ground_cache)
		ground_cache.setup(ground_mat, cache.bake_source(CloudShadow.shader(ground_source(), GROUND_FLAGS, false)))
	Mats.set_ground_maps(deform_tex, null)
	_lod_min = 0 if int(Settings.get_v("lod")) >= 1 else 1
	var cs := GROUND_HALF * 2.0 / GROUND_CHUNKS
	# far off, a chunk is drawn on a 4 m grid (the craters there are specks);
	# nearer, on grids of half, a quarter and an eighth of its spacing, so
	# every finer grid's vertices fall on the next one's (_ground_lod)
	var far_step := 4.0
	_coarse_cells = maxi(1, int(round(cs / far_step)))
	_level_meshes.clear()
	for level in 4:
		var cells := _coarse_cells << (3 - level)
		_level_meshes.append(_grid_mesh(cs, cs / cells, -1.0, -1.0, level))
	# Further off still, GROUND_GROUP x GROUND_GROUP chunks are drawn as one
	# mesh on the same 4 m grid, so the corners meet theirs exactly. Seen from
	# a tilted-up camera a 3 km map is two thousand and more chunks to the
	# horizon, each its own draw in the view and in every shadow cascade; as
	# blocks it's a sixteenth of that. A block stands in for its chunks
	# (visibility_parent) from GROUND_GROUP_LOD out, by when none of them
	# would be drawing its fine grid anyway.
	var group_meshes := {}
	var groups := ceili(float(GROUND_CHUNKS) / GROUND_GROUP)
	for gx in groups:
		for gz in groups:
			var nx := mini(GROUND_GROUP, GROUND_CHUNKS - gx * GROUND_GROUP)
			var nz := mini(GROUND_GROUP, GROUND_CHUNKS - gz * GROUND_GROUP)
			var shape := Vector2i(nx, nz)
			if not group_meshes.has(shape):
				group_meshes[shape] = _grid_mesh(cs * nx, far_step * float(nx), cs * nz, far_step * float(nz))
			var block := MeshInstance3D.new()
			block.name = "GroundBlock_%d_%d" % [gx, gz]
			block.mesh = group_meshes[shape]
			block.material_override = ground_mat
			block.layers = 5 | Res.GROUND_DECAL_LAYER
			block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			block.position = Vector3(-GROUND_HALF + (gx * GROUND_GROUP + nx * 0.5) * cs, 0, -GROUND_HALF + (gz * GROUND_GROUP + nz * 0.5) * cs)
			block.set_meta(&"ground_size", Vector2(cs * nx, cs * nz))
			block.custom_aabb = _ground_rect_bounds(block.position, cs * nx, cs * nz)
			block.visibility_range_begin = GROUND_GROUP_LOD
			add_child(block)
	_ground_chunks.clear()
	_chunk_level.clear()
	_lod_eye = Vector3.INF
	for cx in GROUND_CHUNKS:
		for cz in GROUND_CHUNKS:
			var center := Vector3(-GROUND_HALF + (cx + 0.5) * cs, 0, -GROUND_HALF + (cz + 0.5) * cs)
			var bounds := _ground_chunk_bounds(center, cs)
			var block_name := "GroundBlock_%d_%d" % [cx / GROUND_GROUP, cz / GROUND_GROUP]
			var mi := MeshInstance3D.new()
			mi.mesh = _level_meshes[3]
			mi.material_override = ground_mat
			mi.layers = 5 | Res.GROUND_DECAL_LAYER
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.position = center
			mi.set_meta(&"ground_size", Vector2(cs, cs))
			mi.custom_aabb = bounds
			mi.visibility_parent = NodePath("../" + block_name)
			add_child(mi)
			_ground_chunks.append(mi)
			_chunk_level.append(3)
	if staged:
		await world._view_breath("ground: chunks")
	trench_net = TrenchNet.new(world)
	add_child(trench_net)
	if staged:
		await world._view_breath("ground: trenches")
	road_mat = ShaderMaterial.new()
	_pick_road(1.0 if soaked() else 0.0)
	road_mat.set_shader_parameter("detail_tex", detail_tex)
	road_mat.set_shader_parameter("paving_noise", Pictures.of("res://assets/town/aerial_asphalt_01_color.jpg"))
	road_mat.set_shader_parameter("street_detail", Pictures.of("res://assets/town/road_damaged_clean_color.jpg"))
	road_mat.set_shader_parameter("street_noise", Mats.noise_tex())
	road_mat.set_shader_parameter("paving_surface", Pictures.of("res://assets/town/road_damaged_clean_surface.png"))
	# see-through (its edges fade into the verges), so it draws with the smoke
	# and fire: before them, or it paints over every blast on a road (and under
	# the paving, paint and oil laid on it: Mats.paving)
	road_mat.render_priority = -4
	road_mat.set_shader_parameter("trench_mask", _blank_mask)
	road_mat.set_shader_parameter("deform_tex", deform_tex)
	road_mat.set_shader_parameter("wet", 1.0 if soaked() else 0.0)
	if staged:
		await world._view_breath("ground: roads")
	Mats.set_street_wet(1.0 if soaked() else 0.0)


func _build_post() -> void:
	post_layer = CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	post_rect = ColorRect.new()
	post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = POST_SHADER
	m.shader = sh
	post_rect.material = m
	post_layer.add_child(post_rect)


# --- rain (Rainfall), lightning and thunder ------------------------------------

var _rainfall: Rainfall
var lightning: Lightning
var _bolt_t := 12.0
var _flashing := false


func _setup_rain() -> void:
	var want := is_rain(mood) and world.has_view
	if not want:
		if _rainfall:
			_rainfall.queue_free()
			_rainfall = null
		if lightning:
			lightning.queue_free()
			lightning = null
			_flash_light(0.0)
		return
	if _rainfall:
		return
	_rainfall = Rainfall.new(deform_tex)
	add_child(_rainfall)
	lightning = Lightning.new(world)
	add_child(lightning)
	if OS.has_environment("FL_LIGHTNING_EVERY"):
		_bolt_t = float(OS.get_environment("FL_LIGHTNING_EVERY"))


func _rain_tick(dt: float) -> void:
	_rainfall.follow(world)
	# lightning every half a minute or so (FL_LIGHTNING_EVERY=S for a look at it)
	_bolt_t -= dt
	if _bolt_t <= 0.0:
		var every := float(OS.get_environment("FL_LIGHTNING_EVERY")) if OS.has_environment("FL_LIGHTNING_EVERY") else 0.0
		_bolt_t = every if every > 0.0 else randf_range(14.0, 38.0)
		lightning.haze = haze_extinction(env.fog_density) * 0.6
		lightning.strike_somewhere()
	lightning.tick(dt)
	_flash_light(lightning.flash)


## The light a strike throws over the battlefield while it flickers (0 puts
## things back): the clouds round the bolt light from within, the whole sky
## brightens, and the rim light swings round to shine from the bolt's side,
## cold and sharp, catching every wet face turned towards it. A near strike
## lights the field far more than one over the hills.
func _flash_light(k: float) -> void:
	if k <= 0.0:
		if _flashing:
			_flashing = false
			sun.light_energy = float(_d.energy)
			env.background_energy_multiplier = 1.0
			rim.rotation_degrees = Vector3(-25.0, float(_d.azim) + 180.0, 0)
			rim.light_color = Color(0.6, 0.72, 0.95)
			rim.light_energy = 0.28 if mood != "overcast" else 0.12
			rim.light_specular = 0.3
			sky_mat.set_shader_parameter("flash", Vector4(0, 1, 0, 0))
		return
	_flashing = true
	var near := lightning.flash_near
	var from := lightning.flash_dir
	sun.light_energy = float(_d.energy) + k * near * 0.4
	env.background_energy_multiplier = 1.0 + k * (0.15 + 0.45 * near)
	# (light from the bolt travels towards the camera's side of it, and down)
	var travel := Vector3(-from.x, -maxf(from.y, 0.25), -from.z).normalized()
	rim.global_transform.basis = Basis.looking_at(travel, Vector3.UP if absf(travel.y) < 0.98 else Vector3.FORWARD)
	rim.light_color = Lightning.TINT
	rim.light_energy = k * (0.3 + 1.4 * near)
	rim.light_specular = 0.6
	sky_mat.set_shader_parameter("flash", Vector4(from.x, from.y, from.z, k))



# --- snow: flakes drifting down around the camera ------------------------------

var _snowfall: Snowfall


func _setup_snow() -> void:
	_setup_sand()
	var want := mood == "snow" and world.has_view
	if not want:
		if _snowfall:
			_snowfall.queue_free()
			_snowfall = null
		return
	if _snowfall == null:
		_snowfall = Snowfall.new()
		add_child(_snowfall)


var _sand: BlowingSand


func _setup_sand() -> void:
	var want := mood in ["sandstorm", "sand_dusk"] and world.has_view
	if want and _sand == null:
		_sand = BlowingSand.new()
		add_child(_sand)
	elif not want and _sand:
		_sand.queue_free()
		_sand = null
	if _sand:
		_sand.shade(_d.fog)


## The illumination flares in the air, as each player sees them (FlareViews).
var flare_views: FlareViews


func _flares_tick() -> void:
	if flare_views == null:
		flare_views = FlareViews.new(world)
		flare_views.name = "Flares"
		add_child(flare_views)
	flare_views.tick()


## How much of the lamplight in windows shows in a mood: all of it at
## night, some at dusk and dawn, a little on a dark day, none in sunshine.
## How much of a sun's disc there is to see, by mood. Under a lid of cloud there
## is none, only a broad bright patch of sky round where it is, so the painted
## sky draws no disc there and the sunlight's mirror highlight goes too: a wet
## windscreen or a chrome bumper used to catch the disc as a white-hot spot that
## flared the lens across the frame. (The sunlight itself still lights.)
const SUN_DISC := {"overcast": 0.0, "rain": 0.0, "rain_dusk": 0.0, "rain_night": 0.0, "snow": 0.0, "hazy": 0.5, "sandstorm": 0.3, "sand_dusk": 0.25, "coast_day": 0.8, "coast_gold": 0.7}
## How much of the glow round the sun (or the moon) shows in the sky. Under
## the rain's lid by night none: the moon is lost behind it, and the cloud is
## one even dark grey-blue all round, not bright on the moon's side and black
## on the other (and the wet roads, mirroring the sky, showed the split as a
## bright film beside black puddles). At dusk a little of the sunset's side
## still shows through.
const SUN_GLOW := {"rain_night": 0.0, "rain_dusk": 0.5, "sandstorm": 0.4, "sand_dusk": 0.6}
## The sunlight's mirror highlight with no disc to mirror: none. Even a tenth of
## it was still a white-hot spot on wet glass (the engine hardly widens a
## highlight for a broad light, and a near-mirror's peak runs to thousands);
## what a wet windscreen shows under cloud is the cloud, from the sky's reflection.
const DISC_SPECULAR := 0.0
## (Rain after dark lights them as the dry dusk and night do, a little sooner
## at dusk: the cloud has taken the last of the daylight.)
const LAMPLIGHT := {"night": 1.0, "rain_night": 1.0, "dusk": 0.55, "rain_dusk": 0.65, "dawn": 0.35, "rain": 0.18, "overcast": 0.12, "snow": 0.15, "sandstorm": 0.1, "sand_dusk": 0.5,
	"coast_night": 0.4, "coast_dusk": 0.3, "coast_dawn": 0.1}  # (no mains: a paraffin lamp here and there)
## The painted sky's cloud, the volumetric haze's density, the colour
## grading's saturation and the stars, by mood (what
## isn't listed takes the default given where it's used).
const CLOUDINESS := {"overcast": 1.0, "rain": 1.0, "rain_dusk": 1.0, "rain_night": 1.0, "snow": 1.0, "sandstorm": 1.0, "sand_dusk": 1.0, "day": 0.3,
	"coast_day": 0.1, "coast_gold": 0.1, "coast_dusk": 0.1, "coast_night": 0.05, "coast_dawn": 0.1}
const VOLUME_FOG := {"hazy": 0.003, "snow": 0.0022, "sandstorm": 0.004, "sand_dusk": 0.004,
	"coast_day": 0.0022, "coast_gold": 0.003, "coast_dusk": 0.003, "coast_night": 0.0025, "coast_dawn": 0.0032}
const SATURATION := {"golden": 1.05, "dusk": 1.1, "dawn": 1.05, "rain_dusk": 0.9, "rain_night": 0.92, "sandstorm": 0.88, "sand_dusk": 0.88,
	"coast_day": 0.9, "coast_gold": 0.95, "coast_dusk": 0.95, "coast_night": 0.85, "coast_dawn": 0.92}
## How far the painted sky's horizon away from the sun cools into the earth's
## shadow: the warm glow all round used to light dusk's shade the same brown
## as its sunlight, and the whole field went one muddy colour.
const EARTH_SHADOW := {"dusk": 1.0}
const STARS := {"night": 1.0}
## How dark the cloud is, lit from below by nothing but the town: a night's,
## and the rain after dark's, with no stars to say so (the painted sky's
## cloud otherwise goes toward white).
const DARK_CLOUD := {"night": 1.0, "rain_night": 1.0, "rain_dusk": 0.6}


static func lamplight(m: String) -> float:
	return float(LAMPLIGHT.get(m, 0.0))


## The daylight that comes in at a house's window and lights the room behind
## it (what the glass shows of it: WindowRooms): the sky's light, and a share
## of the sun's off the street and the sill, in a room much dimmer than out of
## doors, warm at golden hour and next to nothing at night.
static func room_daylight(d: Dictionary) -> Vector3:
	var sky: Color = Color(d.horizon) * float(d.ambient) * 1.1
	# (the moon is no sun: by night its light hardly gets in)
	var sun_v: Color = Color(d.sun) * float(d.energy) * 0.2 * clampf(sin(deg_to_rad(float(d.elev))) * 1.5, 0.0, 1.0) * clampf(float(d.energy) - 0.5, 0.0, 1.0)
	return Vector3(sky.r + sun_v.r, sky.g + sun_v.g, sky.b + sun_v.b)


## A value kept per mood (table: mood -> value, `other` for the rest), as the
## light has it now: the mood's own, or a blend while time passes.
func by_mood(table: Dictionary, other: float) -> float:
	if weights.size() <= 1:
		return float(table.get(mood, other))
	var v := 0.0
	for m: Variant in weights:
		v += float(weights[m]) * float(table.get(m, other))
	return v


## The battle's weather changed (World.take_mood: god mode, on the host): the
## light turns to it, and with Time passes on the clock runs on from it, at its
## own hour. Photo mode, open meanwhile, gives this one back as it closes.
func set_battle_mood(m: String) -> void:
	if not MOODS.has(m):
		return
	_clock_start = m
	_clock_t0 = world.time if world else 0.0
	if world and world.photo and world.photo.active:
		return
	apply_mood(m)


## Switches the lighting mood live (the battle's weather, or photo mode's).
func apply_mood(m: String) -> void:
	if not MOODS.has(m):
		return
	mood = m
	_d = MOODS[m]
	weights = {m: 1.0}
	_clock_on = false  # (photo mode's, or the battle's own again: the clock's next step relights)
	_clock = {}
	RenderingServer.global_shader_parameter_set("window_glow", lamplight(mood))
	RenderingServer.global_shader_parameter_set("room_day", room_daylight(_d))
	_surface_baked = false
	_set_sky_mood(sky_mat, _d.sun)
	sky_mat.set_shader_parameter("photo_mix", 0.0)
	_apply_sky()
	env.ambient_light_energy = float(_d.ambient)
	# (the ground wets and dries at its own pace: _wet_tick)
	_set_wet(maxf(rain_wet, 0.0))
	_setup_rain()
	_setup_snow()
	env.tonemap_exposure = base_exposure()
	env.fog_light_color = _d.fog
	_apply_haze(world.cam.dist if world.cam else HAZE_DISTANCE)
	env.volumetric_fog_albedo = (_d.fog as Color).lerp(Color(0.9, 0.9, 0.9), 0.55)
	_apply_look()
	_place_sun(sun)
	if _phys_on:
		PhysicalSky.set_sun(_phys_sky, sun)
	_place_rim(rim)
	CloudShadow.set_strength(float(_d.clouds))
	_apply_vclouds()  # (after the sun has moved: the clouds are lit from it)
	ground_mat.set_shader_parameter("sun_tint", _d.sun)
	ground_mat.set_shader_parameter("air_color", air_tint())
	light_rev += 1
	if forest:
		forest.set_air(air_tint(), float(ground_mat.get_shader_parameter("terrain_air")) if ground_mat.get_shader_parameter("terrain_air") != null else 0.0)
	if mountain_clouds:
		mountain_clouds.apply_settings(self)
	if water_view:
		water_view.apply_mood(_d, mood)
	if air:
		air.apply_mood(mood)
	if world.fx and world.fx.vfx:
		world.fx.vfx.apply_lighting()
	if passes.cine:
		passes.cine.reset_adaptation = true  # a new light: the eye starts afresh
	if light_probes:
		light_probes.relight()


## The view has jumped (a cut in a mission's film): the air's light and the
## eye's adaptation start afresh, not from what the last shot looked at.
func cut() -> void:
	# (blended with none of the last frame's, not switched off: off, the fog
	# keeps the old shot's light, and shows it the moment it is on again)
	env.volumetric_fog_temporal_reprojection_amount = 0.0
	_fresh_air = 3
	if passes.cine:
		passes.cine.reset_adaptation = true


func apply_settings() -> void:
	var s := Settings
	ground_mat.set_shader_parameter("terrain_detail", int(s.get_v("lod")) >= 1)
	CloudShadow.refresh()
	if light_probes:
		light_probes.apply_settings()
	if forest:
		forest.apply_settings()
	if mountain_clouds:
		mountain_clouds.apply_settings(self)
	_update_terrain_probe()
	env.ssao_enabled = s.get_v("ssao")
	env.ssr_enabled = s.get_v("ssr") and not OS.has_environment("FL_DEBUG_SSR_OFF")  # (off: to tell its reflections from the roads' own in a render)
	env.ssr_max_steps = 48 if int(s.get_v("ao_q")) >= 2 else 24
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.4
	env.tonemap_mode = [Environment.TONE_MAPPER_AGX, Environment.TONE_MAPPER_ACES, Environment.TONE_MAPPER_FILMIC, Environment.TONE_MAPPER_REINHARDT][clampi(int(s.get_v("tonemap")), 0, 3)]
	env.tonemap_exposure = base_exposure()
	_apply_look()
	if world.cam and world.cam.cam:
		world.cam.cam.fov = clampf(float(s.get_v("fov")), 35.0, 75.0)
		world.cam.edge_pan = bool(s.get_v("edge_pan"))
	env.ssil_enabled = s.get_v("ssil")
	if OS.has_environment("FL_SSAO"):
		# (measuring: intensity, radius, power and share on direct light, to
		# match a look with fewer passes)
		var o := OS.get_environment("FL_SSAO").split_floats(",")
		if o.size() == 4:
			env.ssao_intensity = o[0]
			env.ssao_radius = o[1]
			env.ssao_power = o[2]
			env.ssao_light_affect = o[3]
	env.sdfgi_enabled = s.get_v("gi")
	env.volumetric_fog_enabled = s.get_v("vol_fog")
	env.glow_enabled = s.get_v("glow")
	var sh := int(s.get_v("shadows"))
	sun.shadow_enabled = sh > 0
	# Blending the cascades filters the shadow in two of them for every pixel in
	# the band where one hands over to the next: 0.8 ms a frame at 1728x1080 on
	# the Mac at Cinematic. Off at every level: with the cascades fitted to the
	# view and soft-filtered, a film zooming 40 to 120 m through the hand-overs
	# showed no line nor step in sharpness against the blended one.
	sun.directional_shadow_blend_splits = false
	match sh:
		1:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 140.0
			sun.light_angular_distance = 0.0
		2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_max_distance = 800.0
			sun.light_angular_distance = _sun_soft()
		3:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_max_distance = 1200.0
			sun.light_angular_distance = _sun_soft()
	# (Ultra and Cinematic too take the sun's soft shadows at medium: the high
	# filter's extra taps cost 0.9 ms a frame at 1728x1080 on the Mac, and its
	# penumbrae, enlarged three times round trees, bushes, trenches and rocks,
	# came out the same)
	var sun_filter: RenderingServer.ShadowQuality = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][sh]
	if OS.has_environment("FL_SUN_FILTER"):  # (measuring: 0 hard to 5 ultra)
		sun_filter = int(OS.get_environment("FL_SUN_FILTER")) as RenderingServer.ShadowQuality
	RenderingServer.directional_soft_shadow_filter_set_quality(sun_filter)
	# the cascades' own splits; the adaptive fit (_fit_shadows) moves them next frame
	sun.directional_shadow_split_1 = 0.1
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.5
	_fit_far = -1.0
	if int(s.get_v("light_shadows")) > 0:
		# soft shadows from the lights' own size (PCSS)
		var temporal := int(s.get_v("aa")) == 4 or int(s.get_v("upscaler")) == 2
		RenderingServer.positional_soft_shadow_filter_set_quality(
			[RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][light_filter(sh, temporal)])
	_light_shadows_t = 0.0
	if _clock_on:
		_clock_step = -INF  # (Physical sky, say, may have changed: the next step relights all of it)
	elif _use_phys_sky() != _phys_on:
		_apply_sky()
	_apply_cinematic()
	passes.apply_ssgi()
	passes.apply_contact()
	# (96 x 64 froxels at every level: 128 x 96 cost 0.8 ms a frame at 1728x1080
	# on the Mac and the glow and haze round fires at dusk came out the same)
	RenderingServer.environment_set_volumetric_fog_volume_size(96, 64)
	post_layer.visible = s.get_v("post")
	cam_attr.dof_blur_far_enabled = s.get_v("dof")
	cam_attr.dof_blur_near_enabled = s.get_v("dof")
	cam_attr.dof_blur_amount = 0.035  # (a hint of depth: at 0.06 the far ground and the town behind went to mush)
	if grass:
		grass.apply_settings()
	if wildlife:
		wildlife.apply_settings()


# --- time passing (Settings > Lighting & Look > Time passes; the clock is TimeOfDay) ---

var _clock_on := false  # the light is the clock's: Time passes on, a mood on the clock, photo mode shut
var _clock_start := "golden"  # the mood the clock runs from ...
var _clock_t0 := 0.0  # ... since this battle time (0, or the moment the weather was changed: set_battle_mood)
var _clock_step := -INF  # the step of battle time last lit
var _clock := {}  # the light now (TimeOfDay.light), while the clock runs
## FL_DEBUG_TOD prints each step. FL_DEBUG_TOD_AT=S lights the battle as it
## will be S seconds in, and FL_DEBUG_TOD_PACE=N runs the clock N times as
## fast: renders of a late battle without playing up to it.
var _debug_clock := OS.has_environment("FL_DEBUG_TOD")
var _clock_skip := OS.get_environment("FL_DEBUG_TOD_AT").to_float()
var _clock_pace := OS.get_environment("FL_DEBUG_TOD_PACE").to_float() if OS.has_environment("FL_DEBUG_TOD_PACE") else 1.0


## The clock's light, a step at a time. It depends on the battle's time (the
## host's, on every player's machine) and the mood the battle began in, and on
## nothing that came before: a client joining late, a replay sought back and
## forth and a seed played again all light alike.
func _time_tick() -> void:
	if _story_light():
		return
	if not bool(Settings.get_v("time_passes")) or not TimeOfDay.runs(_clock_start):
		if _clock_on:
			apply_mood(_clock_start)  # time stands still again, in the battle's own light
		return
	if world.photo and world.photo.active:
		return  # (photo mode has the light while it's open, and gives it back)
	var q := floorf(((world.time - _clock_t0) * _clock_pace + _clock_skip) / TimeOfDay.STEP) * TimeOfDay.STEP
	# (a client's clock steps back a moment when a snapshot lands: not worth a relight)
	if _clock_on and (q == _clock_step or (q < _clock_step and _clock_step - q <= TimeOfDay.STEP * 1.5)):
		return
	var t0 := Time.get_ticks_usec()
	_clock_on = true
	_clock_step = q
	_gpu_after_step = 0
	_apply_light(TimeOfDay.light(_clock_start, q))
	if _debug_clock:
		var sp: Vector2 = _clock.sun
		print("TIME OF DAY t=%.0f %05.2fh %s %s sun %.1f/%.1f light %.1f/%.1f x%.2f sky %s  %d us" % [world.time, float(_clock.hour), mood,
			str(weights), sp.x, sp.y, float(_d.elev), float(_d.azim), float(_d.energy),
			"phys" if _phys_on else ("photo" if env.sky.sky_material == _photo_sky else "painted"), Time.get_ticks_usec() - t0])


## FL_DEBUG_TOD: what the clock costs the graphics card. The frames just
## after a step (when the sky's lighting is worked out again), and just after
## the hills' shadows and the mountains' reflection are taken again, against
## the rest: median, 95th percentile and worst, every 30 steps.
var _gpu_after_step := 99
var _gpu_after_bake := 99
var _gpu_ms: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]


func _debug_gpu() -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(vp)
	# (the time read now is a frame or two old: count the few after)
	var k := 2 if _gpu_after_bake <= 8 else (1 if _gpu_after_step <= 3 else 0)
	_gpu_after_step += 1
	_gpu_after_bake += 1
	if ms > 0.0:
		_gpu_ms[k].append(ms)
	if k == 1 and _gpu_after_step == 4 and int(_clock_step / TimeOfDay.STEP) % 30 == 0 and _gpu_ms[0].size() > 10:
		var out := []
		for i: int in [1, 2, 0]:
			var a := _gpu_ms[i].duplicate()
			a.sort()
			if a.is_empty():
				a.append(0.0)
			out.append_array([a[a.size() >> 1], a[mini(a.size() - 1, int(a.size() * 0.95))], a[a.size() - 1], a.size()])
		print("TIME OF DAY gpu ms (median, p95, worst, frames): after a step %.2f %.2f %.2f (%d); after a re-bake %.2f %.2f %.2f (%d); the rest %.2f %.2f %.2f (%d)" % out)


## A mission's own light (its info's "light": [the mood it turns to, the
## world times it starts and ends turning, and the mood it turns from if that
## isn't the one the battle began in]): the afternoon going while the
## battle is fought, however long Time passes would have taken over it. Every
## player's game works it out from the same three figures. True if it has the
## light.
func _story_light() -> bool:
	var fall: Array = world.mission_info.get("light", [])
	if fall.size() < 3 or (world.photo and world.photo.active):
		return false
	var k := clampf(inverse_lerp(float(fall[1]), float(fall[2]), world.time), 0.0, 1.0)
	var step := floorf(k * STORY_STEPS)
	if _clock_on and step == _clock_step:
		return true
	_clock_on = true
	_clock_step = step
	_apply_light(TimeOfDay.between(String(fall[3]) if fall.size() > 3 else _clock_start, String(fall[0]), step / STORY_STEPS))
	if _sand:
		_sand.shade(_d.fog)
	return true


## How many relightings a mission's change of light is made in.
const STORY_STEPS := 120.0


## The light at a moment of the clock, set the cheap way: what's under the sun
## follows it on its own (_rebake_tick), and the eye isn't startled afresh.
func _apply_light(st: Dictionary) -> void:
	_clock = st
	mood = String(st.mood)
	weights = st.weights
	_d = st.d
	if float(st.lift) > 0.0:
		var physical := bool(Settings.get_v("phys_sky")) and not OS.has_feature("web")
		_d.exposure = float(_d.exposure) * (1.0 + float(TimeOfDay.TWILIGHT_LIFT["physical" if physical else "painted"]) * float(st.lift))
	RenderingServer.global_shader_parameter_set("window_glow", by_mood(LAMPLIGHT, 0.0))
	RenderingServer.global_shader_parameter_set("room_day", room_daylight(_d))
	sun.rotation_degrees = Vector3(-float(_d.elev), float(_d.azim), 0)
	sun.light_color = _d.sun
	sun.light_energy = float(_d.energy)
	sun.light_specular = _sun_specular()
	if int(Settings.get_v("shadows")) >= 1:
		sun.light_angular_distance = _sun_soft()
	rim.rotation_degrees = Vector3(-25.0, float(st.rim_azim), 0)
	_apply_clock_sky()
	env.ambient_light_energy = float(_d.ambient)
	env.tonemap_exposure = base_exposure()
	env.fog_light_color = _d.fog
	if air:
		air.apply_mood(mood)
	_apply_haze(world.cam.dist if world.cam else HAZE_DISTANCE)
	env.volumetric_fog_albedo = (_d.fog as Color).lerp(Color(0.9, 0.9, 0.9), 0.55)
	_apply_look()
	CloudShadow.set_strength(float(_d.clouds))
	if ground_mat:
		ground_mat.set_shader_parameter("sun_tint", _d.tint)
		ground_mat.set_shader_parameter("air_color", air_tint())
	light_rev += 1
	if forest:
		forest.set_air(air_tint(), float(ground_mat.get_shader_parameter("terrain_air")) if ground_mat.get_shader_parameter("terrain_air") != null else 0.0)
	if mountain_clouds:
		mountain_clouds.apply_settings(self)
	if water_view:
		water_view.apply_light(_d, weights)
	if world.fx and world.fx.vfx:
		world.fx.vfx.apply_lighting()


## With Physical sky on, the painted night fades in over the scattered sky
## as the sun sinks through these elevations after dusk (and out before dawn);
## below the lower one the sky is the painted night's alone.
const PHYS_NIGHT := Vector2(-11.0, -4.0)


## The clock's sky: the photograph at midday, fading into the physical sky
## (with Physical sky on) or the painted one either side; the painted sky
## again by night. Only what changed is set, and a sky's lighting of the
## battlefield is worked out again only when its parameters change: once a step.
func _apply_clock_sky() -> void:
	_set_painted(sky_mat)
	var sun_elev := (_clock.sun as Vector2).x
	var photo := 0.0 if _vclouds_wanted() else float(_clock.photo)
	# (a mission's turn of the light is from one weather to another: painted, as each is)
	var phys := bool(Settings.get_v("phys_sky")) and not OS.has_feature("web") and float(_clock.hour) >= 0.0
	var mat: ShaderMaterial = sky_mat
	if photo >= 0.999:
		if _photo_sky == null:
			_photo_sky = ShaderMaterial.new()
			var shader := Shader.new()
			shader.code = PHOTO_SKY_SHADER
			_photo_sky.shader = shader
			_photo_sky.set_shader_parameter("panorama", Pictures.of(PANORAMA))
		mat = _photo_sky
	elif phys and sun_elev > PHYS_NIGHT.x:
		if _phys_sky == null:
			_phys_sky = PhysicalSky.make("golden")
		PhysicalSky.apply_clock(_phys_sky, _clock)
		var night := 1.0 - smoothstep(PHYS_NIGHT.x, PHYS_NIGHT.y, sun_elev)
		_phys_sky.set_shader_parameter("night", night)
		_set_painted(_phys_sky)
		_phys_sky.set_shader_parameter("night_light", TimeOfDay.toward(float(_d.elev), float(_d.azim)))
		mat = _phys_sky
	# (set every step, whether it shows or not, so the sky holds nothing from earlier)
	mat.set_shader_parameter("panorama", Pictures.of(PANORAMA))
	mat.set_shader_parameter("rotation", photo_rotation(float(_d.elev), float(_d.azim)))
	if mat != _photo_sky:
		mat.set_shader_parameter("photo_mix", photo)
	_phys_on = mat == _phys_sky
	# (one size throughout, so the switches never re-allocate the sky's maps)
	var size := Sky.RADIANCE_SIZE_256 if phys else Sky.RADIANCE_SIZE_128
	if env.sky.radiance_size != size:
		env.sky.radiance_size = size
	if env.sky.sky_material != mat:
		env.sky.sky_material = mat
	_apply_vclouds()


## Volumetric clouds (Settings > Lighting & Look; photo mode's own while it's
## open): asked for, and a renderer that can draw them.
func _vclouds_wanted() -> bool:
	return bool(look_v("vol_clouds")) and VolumetricClouds.supported()


var _vc_on := false  # whether the sky is drawing them now
var _dome: CloudDome  # their picture of the whole sky, while it is
var _sky_shader: Shader  # the painted sky's own shader (sky_mat's without the clouds)


## Puts the volumetric clouds into the sky now showing, or takes them out, and
## lights them for the light now (the flat cloud layer gives way to them).
func _apply_vclouds() -> void:
	var on := _vclouds_wanted()
	_vc_on = on
	CloudShadow.set_spread(VolumetricClouds.SPREAD if on else 1.0)
	if on and _dome == null:
		_dome = CloudDome.new()
		add_child(_dome)
	elif not on and _dome:
		_dome.queue_free()
		_dome = null
	if _dome:
		_dome.set_params(VolumetricClouds.params(self))
	for m: ShaderMaterial in [sky_mat, _phys_sky]:
		if m == null:
			continue
		var base: Shader = _sky_shader if m == sky_mat else PhysicalSky.base_shader()
		if base == null:
			continue
		var want: Shader = VolumetricClouds.shader_for(base) if on else base
		if m.shader != want:
			m.shader = want
		VolumetricClouds.apply(m, self, _dome)
	if mountain_clouds:
		mountain_clouds.apply_settings(self)  # (the banks give way to them)
	if on:
		_vclouds_step(0.0)


## A frame of the volumetric clouds: where the eye is, and the next strip of
## their picture of the sky.
func _vclouds_step(dt: float) -> void:
	var cam: Camera3D = world.cam.cam if world and world.cam else null
	if cam == null or not cam.is_inside_tree():
		_dome.step(Vector3(0.0, 60.0, 0.0), true, dt)
		return
	var eye := cam.global_position
	VolumetricClouds.set_eye(eye)
	# is any sky in view: the highest corner of the picture looks over the horizon
	var view := cam.get_viewport().get_visible_rect().size
	var up := maxf(cam.project_ray_normal(Vector2.ZERO).y, cam.project_ray_normal(Vector2(view.x, 0.0)).y)
	_dome.step(eye, up > -0.03, dt)


## The painted sky's colours for the light now (on the painted sky, or the
## night layer of the physical one).
func _set_painted(m: ShaderMaterial) -> void:
	var up := float(_clock.up)
	_set_sky_mood(m, (_d.sun as Color) * up if up < 1.0 else _d.sun)
	if m != sky_mat:
		m.set_shader_parameter("ground_col", sky_mat.get_shader_parameter("ground_col"))
		m.set_shader_parameter("night_cloud", sky_mat.get_shader_parameter("night_cloud"))


## How much of a mirror highlight the sunlight throws: all of it under a clear
## sky, little under cloud (SUN_DISC).
func _sun_specular() -> float:
	return lerpf(DISC_SPECULAR, 1.0, by_mood(SUN_DISC, 1.0))


## How wide the sun's disc is for its shadows' softness, as the Shadows setting allows.
## Only Ultra widens it: a sun with a disc makes the engine search the shadow
## map round every pixel for how far it is from its caster (PCSS), about 0.8 ms
## a frame at 1080p on High, where the soft filter's blur alone already
## softens the edges.
func _sun_soft() -> float:
	var sh := int(Settings.get_v("shadows"))
	if sh <= 2:
		return 0.0
	return float(_d.soft)


## The hills' long shadows follow the sun. When the light has moved REBAKE_DEG
## since the ground's shadows were baked, the bake's sunlight is worked out
## again, a few hundred cells a frame; then the scenery round the map and the
## distant woods take the new light with it, and now and then the mountains'
## reflection in the water is captured again.
const REBAKE_DEG := 2.0
const REBAKE_BUDGET_US := 600
const PROBE_HOURS := 0.75
var _surface_tex: ImageTexture
var _habitat := Vector3.UP  # the sun the meadows grew under (the ground shader's sun_direction)
var _baked_light := Vector3.ZERO  # the light the ground's shadows were last baked for
var _rebake_at := -1  # the cell the re-bake has reached (-1: none under way)
var _rebake_img: Image
var _rebake_dir := Vector3.ZERO
var _probe_hour := -100.0


func _rebake_tick() -> void:
	if not _clock_on or not _surface_baked or _surface_img == null or _surface_tex == null:
		return
	if _rebake_at < 0:
		var to := sun.basis.z
		if to.angle_to(_baked_light) < deg_to_rad(REBAKE_DEG):
			return
		_rebake_dir = to
		var form: Landform = world.terrain.landform
		if form.peak <= 1.0 or form.heights.is_empty():
			_rebaked()  # (no hills on the map to shadow it: only the scenery round it)
			return
		_rebake_img = _surface_img.duplicate()
		_rebake_at = 0
	var t0 := Time.get_ticks_usec()
	var cells := _rebake_img.get_width() * _rebake_img.get_height()
	var budget := REBAKE_BUDGET_US * (400 if _clock_pace > 1.0 else 1)  # (a sped-up clock for renders keeps up)
	while _rebake_at < cells and Time.get_ticks_usec() - t0 < budget:
		var stop := mini(_rebake_at + 48, cells)
		world.terrain.landform.bake_sunlight(_rebake_img, _rebake_dir, _rebake_at, stop)
		_rebake_at = stop
	if _rebake_at < cells:
		return
	_rebake_at = -1
	_rebake_img.clear_mipmaps()
	_rebake_img.generate_mipmaps()
	_surface_img = _rebake_img
	_rebake_img = null
	_surface_tex.update(_surface_img)
	_rebaked()


func _rebaked() -> void:
	_gpu_after_bake = 0
	_baked_light = _rebake_dir
	_bake_scenery(_rebake_dir)
	if forest:
		forest.set_lighting(_scenery_bake.get_texture(), _rebake_dir)
	var h := float(_clock.get("hour", -100.0))
	if absf(fposmod(h - _probe_hour + 12.0, 24.0) - 12.0) > PROBE_HOURS:
		_probe_hour = h
		_update_terrain_probe(true)
	if _debug_clock:
		print("TIME OF DAY re-baked the ground's shadows for %.2fh" % h)


## Colour grading: the chosen look on top of the time of day, plus the
## player's contrast slider.
func _apply_look() -> void:
	apply_grade(int(Settings.get_v("look")), float(Settings.get_v("contrast")))


## A look (Settings.LOOKS) laid over the time of day, its contrast and
## saturation scaled: the player's setting, or photo mode's for its picture.
func apply_grade(look_i: int, contrast_mul: float, saturation_mul := 1.0) -> void:
	var li := clampi(look_i, 0, Settings.LOOKS.size() - 1)
	var lk: Array = Settings.LOOKS[li]
	env.adjustment_enabled = true
	env.adjustment_brightness = float(lk[0])
	env.adjustment_contrast = float(lk[1]) * contrast_mul
	var sat := float(lk[2])
	if li == 0:
		sat = by_mood(SATURATION, 1.1)
	env.adjustment_saturation = sat * saturation_mul
	if post_rect and post_rect.material:
		var pm := post_rect.material as ShaderMaterial
		pm.set_shader_parameter("tint", lk[3])
		# a black-and-white look stays black and white
		var k := clampf(sat * saturation_mul, 0.0, 1.0)
		pm.set_shader_parameter("tone_lo", Vector3.ONE.lerp(_tone(0), k))
		pm.set_shader_parameter("tone_hi", Vector3.ONE.lerp(_tone(1), k))


## Split toning: a camera's film, and every graded war film after it, puts a
## colour in the shade and its opposite in the light. Outdoors the eye half
## sees it already: what the sun doesn't reach is lit by the blue sky alone,
## what it does is lit by the sun as well. The grade leans into it, the
## stronger the lower and warmer the sun: teal shade and amber light at
## golden hour, hardly any under an overcast sky, a cold blue night. Each tone
## keeps its brightness (luma 1), so it moves colour, not exposure.
const TONES := {
	"day": [Vector3(0.97, 1.0, 1.05), Vector3(1.03, 1.0, 0.95)],
	"golden": [Vector3(0.94, 1.0, 1.09), Vector3(1.07, 0.99, 0.88)],
	"dawn": [Vector3(0.96, 0.99, 1.08), Vector3(1.05, 0.99, 0.92)],
	"dusk": [Vector3(0.9, 0.98, 1.16), Vector3(1.1, 0.98, 0.84)],
	"overcast": [Vector3(0.99, 1.0, 1.02), Vector3(1.01, 1.0, 0.99)],
	"rain": [Vector3(0.97, 1.0, 1.04), Vector3(1.0, 1.0, 1.0)],
	"hazy": [Vector3(0.99, 1.0, 1.02), Vector3(1.03, 1.0, 0.95)],
	"snow": [Vector3(0.96, 0.99, 1.06), Vector3(1.01, 1.0, 0.99)],
	"sandstorm": [Vector3(0.98, 1.0, 1.02), Vector3(1.05, 1.0, 0.92)],
	"sand_dusk": [Vector3(0.94, 0.97, 1.04), Vector3(1.08, 1.0, 0.86)],
	"night": [Vector3(0.94, 0.99, 1.1), Vector3(0.98, 1.0, 1.03)],
	# (bleach bypass, as the films of this war were printed: green in the
	# shade, straw in the light, a teal night with the fires left orange)
	"coast_day": [Vector3(0.95, 1.0, 1.04), Vector3(1.025, 1.0, 0.96)],
	"coast_gold": [Vector3(0.93, 1.0, 1.04), Vector3(1.1, 0.99, 0.82)],
	"coast_dusk": [Vector3(0.88, 0.99, 1.12), Vector3(1.12, 0.98, 0.8)],
	"coast_night": [Vector3(0.86, 1.02, 1.08), Vector3(1.04, 1.0, 0.94)],
	"coast_dawn": [Vector3(0.92, 1.0, 1.08), Vector3(1.05, 1.0, 0.92)],
	# (wet dark: cold shade, and the sodium lamps' warmth left to the lamps)
	"rain_dusk": [Vector3(0.96, 0.99, 1.07), Vector3(1.02, 1.0, 0.97)],
	"rain_night": [Vector3(0.94, 0.99, 1.1), Vector3(0.99, 1.0, 1.02)],
}


## The split tone's shade (0) or light (1) for the mood, blended as the
## moods are while the clock runs.
func _tone(i: int) -> Vector3:
	var v := Vector3.ZERO
	for m: Variant in weights:
		var t: Array = TONES.get(m, [Vector3.ONE, Vector3.ONE])
		v += (t[i] as Vector3) * float(weights[m])
	if v == Vector3.ZERO:
		return Vector3.ONE
	return v / v.dot(Vector3(0.2126, 0.7152, 0.0722))


func _exit_tree() -> void:
	_take_backdrop(true)  # (its worker writes to this, here or not)
	if _forest_planting != null:
		_forest_planting.finish()  # (nothing is left running on a worker)
		_forest_planting = null
	if _surface_job != null:
		_surface_job.cancel()
		_surface_job = null
	CloudShadow.set_strength(0.0)  # no clouds over the menu, or the next battle's loading
	CloudShadow.set_spread(1.0)
	RenderingServer.global_shader_parameter_set(&"rain_wet", 0.0)  # nor rain on the Field Manual's models
	RenderingServer.global_shader_parameter_set(&"snow_cover", 0.0)  # nor snow
	Mats.set_melt(PackedVector4Array())  # nor its thaws
	RenderingServer.global_shader_parameter_set(&"rain_fx", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"rain_cover_map", Vector4.ZERO)


## How soaked everything standing out in the weather is (the `rain_wet` global
## the shared surfaces read, Mats.SURFACE_SHADER): a battle that opens in the
## rain has been raining a while, so it starts soaked; rain that sets in
## mid-battle wets things over half a minute, and they dry over three once it
## stops.
const WET_IN := 30.0
const DRY_OUT := 180.0
var rain_wet := -1.0


## Whether the ground is soaked: in the rain (FL_DEBUG_WET=1 soaks it in any
## light, for renders of wet streets at night).
func soaked() -> bool:
	return is_rain(mood) or _debug_wet


var _debug_wet := OS.has_environment("FL_DEBUG_WET")


func _wet_tick(dt: float) -> void:
	var want := 1.0 if soaked() else 0.0
	var was := rain_wet
	if rain_wet < 0.0:
		rain_wet = want
	elif want > rain_wet:
		rain_wet = minf(want, rain_wet + dt / WET_IN)
	else:
		rain_wet = maxf(want, rain_wet - dt / DRY_OUT)
	if rain_wet != was:
		RenderingServer.global_shader_parameter_set(&"rain_wet", rain_wet)
		# the ground, the roads and the streets with it: puddles fill as the
		# rain sets in and shrink, the film dulling, as it dries (a step at a
		# time: each is a handful of materials)
		if absf(rain_wet - _wet_set) >= 0.02 or rain_wet == want:
			_set_wet(rain_wet)


var _wet_set := -1.0


## How wet the ground, the town's road ribbons and the street paving are drawn.
func _set_wet(v: float) -> void:
	if v == _wet_set:
		return
	_wet_set = v
	if ground_mat:
		ground_mat.set_shader_parameter("wet", v)
	if road_mat:
		_pick_road(v)
		Mats.set_shared(road_mat, &"wet", v)
	Mats.set_street_wet(v)


## How deep the snow lies on everything (the `snow_cover` global the ground,
## the roads, the grass, the trees and the shared surfaces read): a battle
## that opens in the snow has had it falling all night, so it starts covered;
## snow that sets in mid-battle settles over four minutes, first in the
## hollows and on the flat, and thaws over a quarter of an hour once it stops.
const SNOW_IN := 240.0
const THAW := 900.0
var snow_cover := -1.0
var snow_melt: SnowMelt
var snow_drift: SnowDrift


func _snow_tick(dt: float) -> void:
	var want := 1.0 if mood == "snow" else 0.0
	var was := snow_cover
	if snow_cover < 0.0:
		snow_cover = want
	elif want > snow_cover:
		snow_cover = minf(want, snow_cover + dt / SNOW_IN)
	else:
		snow_cover = maxf(want, snow_cover - dt / THAW)
	if snow_cover != was:
		RenderingServer.global_shader_parameter_set(&"snow_cover", snow_cover)
	# the heat of fires and engines melting it (looks only)
	if snow_cover > 0.0 and world and world.has_view and world.loaded:
		if snow_melt == null:
			snow_melt = SnowMelt.new(self)
		snow_melt.tick(dt)
		# and the wind heaping it against walls and hedges
		if snow_drift == null:
			snow_drift = SnowDrift.new()
			add_child(snow_drift)
			snow_drift.setup(self)
		snow_drift.tick(dt)


## The rain as it falls on things (the `rain_fx` global, Mats.RAIN_DROPS): it
## eases in and out over a couple of seconds as the weather changes (a battle
## that opens in the rain opens with it falling), and the Effects setting
## decides how much of it is drawn: none of it on Low; rings in the puddles and
## drops bursting on roofs, decks and helmets on Medium; more of both, and
## water running down the walls, on High. The browser lights the ground per
## vertex, where a ring's slope would never show, so there it has only the drops.
var _fall := -1.0
var _rain_clock := 0.0
var _cover: RainCover
var _cover_t := 0.0


func _rain_fx_tick(dt: float) -> void:
	# what the roofs keep dry, for as long as anything's wet (RainCover)
	if rain_wet > 0.0 and world.has_view:
		_cover_t -= dt
		if _cover_t <= 0.0:
			_cover_t = 1.0
			if _cover == null:
				_cover = RainCover.new()
			_cover.refresh(world)
	elif _cover:
		_cover.clear()
		_cover = null
	var want := 1.0 if is_rain(mood) and world.has_view else 0.0
	var was := _fall
	_fall = want if _fall < 0.0 else move_toward(_fall, want, dt / 2.0)
	if _fall <= 0.0:
		if was != 0.0:
			RenderingServer.global_shader_parameter_set(&"rain_fx", Vector4.ZERO)
		return
	# (the clock wraps at a whole number of every period the drops keep)
	_rain_clock = fmod(_rain_clock + dt, 600.0)
	RenderingServer.global_shader_parameter_set(&"rain_fx", rain_fx_for(_fall, int(Settings.get_v("effects")), CloudShadow.vertex_lit(), _rain_clock))


## The `rain_fx` global for rain falling this hard (0..1) at this Effects
## setting: rings, crowns, the High extras and the clock (Mats.RAIN_DROPS).
static func rain_fx_for(fall: float, effects: int, vertex_lit: bool, clock: float) -> Vector4:
	return Vector4(fall if effects >= 1 and not vertex_lit else 0.0, fall if effects >= 1 else 0.0, fall if effects >= 2 else 0.0, clock)


## How far the camera opens up over each mood's own exposure. The moods'
## exposures were set by eye against the AgX tonemapper, and
## measured they leave a sunlit town with its median pixel near 0.2 (sRGB),
## where a photograph of a sunlit street, and the shooters players compare
## this with, put it near 0.3 to 0.4: grass and walls that should read as
## mid-tones sat in the shadows. Night keeps its own (it is meant to be
## dark), and snow, which is bright already, opens up less.
const EXPOSURE_LIFT := {"night": 1.0, "coast_night": 1.0, "rain_night": 1.0, "snow": 1.05, "dusk": 1.2, "rain_dusk": 1.1, "sandstorm": 1.1, "sand_dusk": 1.15}
const EXPOSURE_LIFT_ELSE := 1.25  # (the rest)


## How much further the eye opens on this battle's own ground, whatever the
## hour (a mission's: black, churned earth under cloud gives little light back).
var ground_lift := 1.0:
	set(value):
		ground_lift = value
		if env:
			env.tonemap_exposure = base_exposure()


## How far a man's eyes open in a room, seen through them: with its roof on
## (Structure._roof_view) and the windows' light alone, it was near black by
## day. By night they're open already, and a dark house stays dark. They take
## ROOM_EASE seconds to it, and ROOM_LEAVE back in the daylight, which was
## glaring white till they had.
const ROOM_LIFT := {"night": 1.15, "rain_night": 1.15, "dusk": 1.7, "rain_dusk": 1.7, "sand_dusk": 1.7}
const ROOM_LIFT_ELSE := 2.7  # (by day)
const ROOM_EASE := 0.9
const ROOM_LEAVE := 0.35
const ROOM_AHEAD := 0.6  # (they close for the daylight this long before he's out in it: he sees the door coming)
const ROOM_OUT := 1.5  # how long the lens meters the daylight afresh once he's out (s)
var _in_room := 0.0  # 0 outside, 1 used to the room
var _room_t := 0.0  # the next look at what's over him
var _roofed := false
var _room_out := 0.0  # 1 as he goes out, and down to 0 (ROOM_OUT)
var _eye_was := Vector3.ZERO  # where his eyes were at the last look, and how long ago
var _eye_age := 0.0


## Whether `p` is in a room: inside a house's walls, under its roof.
static func in_room(w: World, p: Vector3) -> bool:
	for e: Structure in w.structures_near(p, 1.0):
		if e.skind == StructureKind.ROOF and p.y < e.position.y + e.size.y \
				and Defs.point_in_obb(Vector2(p.x, p.z), Vector2(e.position.x, e.position.z), Vector2(e.size.x, e.size.z) * 0.5, e.yaw):
			return true
	return false


## Eases the eyes to the room or back to the daylight (never while a picture
## is being taken: photo mode sets the exposure itself).
func _ease_room(dt: float) -> void:
	if world == null or (world.photo != null and world.photo.active):
		return
	_room_t -= dt
	_eye_age += dt
	if _room_t <= 0.0:
		_room_t = 0.05 if _in_room > 0.0 else 0.15
		var cam := get_viewport().get_camera_3d()
		var was := _roofed
		_roofed = cam != null and FogView.in_person(world) and in_room(world, cam.global_position)
		if cam != null:
			var at := cam.global_position
			LightProbes.light_rooms(world, at, FogView.in_person(world))
			var going := (at - _eye_was) / maxf(_eye_age, 0.001)
			if _roofed and _in_room > 0.0 and going.length() < 12.0:
				# (a wall in the way: he's only crossing the room)
				var ahead := at + going * ROOM_AHEAD
				_roofed = in_room(world, ahead) or (world.combat != null and world.combat.line_blocked(at, ahead))
			_eye_was = at
			_eye_age = 0.0
		if was and not _roofed:
			_room_out = 1.0
	_room_out = 0.0 if _roofed else move_toward(_room_out, 0.0, dt / ROOM_OUT)
	var to := move_toward(_in_room, 1.0 if _roofed else 0.0, dt / (ROOM_EASE if _roofed else ROOM_LEAVE))
	if to != _in_room:
		_in_room = to
		env.tonemap_exposure = base_exposure()


## How the lens meters what he sees (CinematicFx): 1 in a room, where it holds
## what it had outside; below 0, to -1, as he comes out, when it takes the
## daylight in at once; 0 as ever.
func metering() -> float:
	return 1.0 if _roofed else -_room_out


## Is he looking out from a room, his eyes used to it?
func eyes_in_room() -> bool:
	return _in_room > 0.5


## How much further his eyes are open for the room he's in.
func room_lift() -> float:
	return lerpf(1.0, by_mood(ROOM_LIFT, ROOM_LIFT_ELSE), smoothstep(0.0, 1.0, _in_room)) if _in_room > 0.0 else 1.0


## The exposure the time of day, the player's brightness and the room he's in
## give.
func base_exposure() -> float:
	return room_lift() * float(_d.exposure) * ground_lift * by_mood(EXPOSURE_LIFT, EXPOSURE_LIFT_ELSE) * float(Settings.get_v("brightness"))


## A part of the dents and craters map is on the graphics card (TerrainTexture):
## the ground's colour cache bakes it again, from the new map (told when it
## was marked instead, a tile could be baked from the old one and keep it).
func _deform_uploaded(rect: Rect2i) -> void:
	if ground_cache:
		# (deform cells to metres, and a cell over for the normals' reach)
		var d := float(TerrainMap.DRES)
		ground_cache.invalidate(Rect2(Vector2(rect.position) / d - Vector2.ONE * (MapDims.HALF + 1.0), Vector2(rect.size) / d + Vector2.ONE * 2.0))


func _process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(_dt)
	_ease_room(_dt)
	_ground_lod()
	if ground_cache:
		var cam := get_viewport().get_camera_3d()
		if cam:
			ground_cache.snow = maxf(snow_cover, 0.0)
			var seen: Array[Plane] = []
			seen.assign(cam.get_frustum())
			if OS.has_environment("FL_DEBUG_GC_VIEW") and Engine.get_process_frames() % 240 == 0:
				var fwd := -cam.global_basis.z
				var angles := PackedStringArray()
				for pl: Plane in seen:
					angles.append("%.1f" % rad_to_deg(acos(clampf(-pl.normal.dot(fwd), -1.0, 1.0))))
				print("gc view: visible %s, viewport %s, window %s, fov %.1f keep %d, planes off the view (deg) %s" % [get_viewport().get_visible_rect().size, (get_viewport() as Viewport).get_visible_rect().size, DisplayServer.window_get_size(), cam.fov, cam.keep_aspect, ", ".join(angles)])
			var aim := cam.global_position - cam.global_basis.z * 60.0
			ground_cache.step(cam.global_position, -cam.global_basis.z, seen, world.ground_y(aim) if world else 0.0,
				2.0 * tan(deg_to_rad(cam.fov) * 0.5) / maxf(_drawn_height(), 1.0))
	if _vc_on:
		_vclouds_step(_dt)
	if world:
		world.vp("atmosphere", t0)


## The battle somewhere else, heard now and then: a far-off gun (Sfx far_gun_*)
## or, once the fighting here is hot, a machine gun's burst, at random times and
## pitches, more often and louder the hotter the battle. (Looks and sounds only:
## the global generator, never the battle's seed.)
func _far_guns(dt: float, hush: float) -> void:
	_far_t -= dt
	if _far_t > 0.0:
		return
	var every: Vector2 = (FAR_GUN_EVERY[0] as Vector2).lerp(FAR_GUN_EVERY[1], _activity)
	_far_t = randf_range(every.x, every.y)
	var vol := lerpf(FAR_GUN_DB.x, FAR_GUN_DB.y, _activity) - hush + randf_range(-4.0, 0.0)
	if _activity > 0.3 and randf() < 0.3:
		Sfx.play_far("far_mg_%d" % (randi() % 3), vol - 6.0, randf_range(0.85, 1.1), 0.0, &"Ambience")
		return
	var snd := "far_gun_%d" % (randi() % 5)
	var pitch := randf_range(0.8, 1.15)
	var dark: float = smoothstep(0.3, 0.9, by_mood(LAMPLIGHT, 0.0))
	if dark <= 0.0 or debug_off == &"gun_flash":
		Sfx.play_far(snd, vol, pitch, 0.0, &"Ambience")
		return
	# After dark the gun is seen before it's heard: its flash on the skyline
	# over towards the other battle, and the sound a few seconds behind (a
	# kilometre every three), the louder the nearer.
	var secs := randf_range(1.5, 6.0)
	var ang := _front + randf_range(-0.9, 0.9)
	_gun_flash_at(Vector2(sin(ang), cos(ang)), dark * lerpf(0.5, 0.18, (secs - 1.5) / 4.5) * randf_range(0.6, 1.0))
	_heard.append([secs, snd, vol - (secs - 1.5) * 0.8, pitch])


## FL_DEBUG_TRACERS=S: a machine gun's burst across the camera's focus every S
## seconds, low over the ground and past whatever stands there (a look at what
## the tracers do in the mist and smoke).
var _debug_tracers := float(OS.get_environment("FL_DEBUG_TRACERS")) if OS.has_environment("FL_DEBUG_TRACERS") else 0.0
var _debug_tracer_t := 0.0


func _debug_burst(dt: float) -> void:
	_debug_tracer_t -= dt
	if _debug_tracer_t > 0.0:
		return
	_debug_tracer_t = _debug_tracers
	var f := world.cam.focus_pos
	var from := Vector3(f.x - 30.0, world.ground_y(f) + 1.0, f.z + randf_range(-1.0, 1.0))
	var to := Vector3(f.x + 30.0, world.ground_y(f) + 0.6, f.z + randf_range(-3.0, 3.0))
	var gf: GunFx = world.fx.gunfx
	gf.tracer(from, to, GunFx.TRACER_COLS[0], 780.0 * 0.011, 0.05, 780.0, 0.0, 6.0)


## The far guns' flashes on the skyline: towards it, its age, how bright.
var _gf_dir := Vector2(0, 1)
var _gf_age := 9.0
var _gf_k := 0.0
## Where the other battle is (radians round from +z): the flashes keep to that
## side of the sky. Sounds still to arrive: [seconds, name, dB, pitch].
var _front := randf() * TAU
var _heard: Array = []


func _gun_flash_at(dir: Vector2, k: float) -> void:
	_gf_dir = dir
	_gf_age = 0.0
	_gf_k = k


## A gun's flash lasts a blink: a sharp flare and the glow dying with it, and
## the battery's next gun a third of a second behind. (FL_DEBUG_GUNFLASH=K
## holds one up, K bright, for a look at it.)
func _gun_flash_tick(dt: float) -> void:
	for i in range(_heard.size() - 1, -1, -1):
		var h: Array = _heard[i]
		h[0] = float(h[0]) - dt
		if float(h[0]) <= 0.0:
			Sfx.play_far(h[1], h[2], h[3], 0.0, &"Ambience")
			_heard.remove_at(i)
	var k := 0.0
	if OS.has_environment("FL_DEBUG_GUNFLASH"):
		k = float(OS.get_environment("FL_DEBUG_GUNFLASH")) if debug_off != &"gun_flash" else 0.0
		var fwd := -world.cam.cam.global_basis.z  # (held up where the camera looks)
		_gf_dir = Vector2(fwd.x, fwd.z).normalized()
	elif _gf_age < 1.5:
		_gf_age += dt
		k = _gf_k * (exp(-_gf_age * 7.0) + 0.6 * exp(-absf(_gf_age - 0.35) * 14.0))
	if k <= 0.002 and _gf_k <= 0.0:
		return
	if k <= 0.002:
		k = 0.0
		_gf_k = 0.0
	var v := Vector4(_gf_dir.x, _gf_dir.y, 90.0, k)
	sky_mat.set_shader_parameter("gunflash", v)
	if _phys_sky:
		_phys_sky.set_shader_parameter("gunflash", v)


## Ambience levels (dB): wind from close in to zoomed right out (a bed under
## the battle, not over it: at -15 it swelled over everything like surf); the
## distant battle's guns from a lull to the thick of it.
const WIND_DB := Vector2(-24.0, -20.0)
const FAR_GUN_DB := Vector2(-17.0, -9.0)
## How long between the distant guns (s), from a lull (the odd one, far off)
## to the thick of it.
const FAR_GUN_EVERY := [Vector2(20.0, 50.0), Vector2(2.5, 7.0)]
const SNOW_HUSH_DB := 4.0

var _wind: AudioStreamPlayer
var _activity := 0.0
var _far_t := 8.0


func _view_process(_dt: float) -> void:
	if _debug_clock:
		_debug_gpu()
	_time_tick()
	_update_deform(_dt)
	_rebake_tick()
	CloudShadow.tick(_dt)
	CloudShadow.set_sun(sun)
	_wet_tick(_dt)
	_snow_tick(_dt)
	if world.cam == null:
		return
	if _wind:
		var z := clampf((world.cam.dist - 15.0) / 60.0, 0.0, 1.0)
		# snow lying deep soaks up sound: the wind and the battle are hushed
		var hush := snow_cover * SNOW_HUSH_DB if snow_cover > 0.0 else 0.0
		_wind.volume_db = lerpf(WIND_DB.x, WIND_DB.y, z) - hush
		var act := 0.0
		if world.director:
			var now := Time.get_ticks_msec() / 1000.0
			for i in range(world.director.hot.size() - 1, maxi(-1, world.director.hot.size() - 60), -1):
				var h: Array = world.director.hot[i]
				if now - float(h[2]) < 8.0:
					act += float(h[1])
		_activity = lerpf(_activity, clampf(act / 12.0, 0.0, 1.0), 1.0 - exp(-_dt * 0.8))
		_far_guns(_dt, hush)
		Music.heat = _activity
	_gun_flash_tick(_dt)
	if _debug_tracers > 0.0 and world.fx and world.fx.gunfx:
		_debug_burst(_dt)
	# (a world put together by hand, as a test fixture's, may have no flares)
	if world.flares and (not world.flares.list.is_empty() or (flare_views and not flare_views.views.is_empty())):
		_flares_tick()
	if _rainfall:
		_rain_tick(_dt / maxf(0.0001, Engine.time_scale) if Engine.time_scale > 0.001 else 0.016)
	if _snowfall:
		_snowfall.follow(world.cam.cam)
	if _sand:
		_sand.follow(world.cam.cam, world.cam.focus_pos)
	_apply_haze(world.cam.dist)
	if _fresh_air > 0:
		_fresh_air -= 1
		if _fresh_air == 0:
			env.volumetric_fog_temporal_reprojection_amount = AIR_CARRY
	var real_dt := _dt / maxf(0.0001, Engine.time_scale) if Engine.time_scale > 0.001 else 0.016
	_rain_fx_tick(real_dt)
	_fit_shadows()
	_light_shadows_tick(real_dt)
	if window_lights:
		window_lights.tick(real_dt)
	passes.tick(real_dt)
	# (that softness is for looking down on the battle: through a man's own eyes
	# it would blur the rifle in his hands and the dials in front of him, and
	# in a mission's film, whose lens is metres from what it shows, that itself)
	var film := world.get_node_or_null(^"MissionScene") as MissionScene
	var soft: bool = Settings.get_v("dof") and not FogView.in_person(world) and not (film != null and film.playing)
	cam_attr.dof_blur_far_enabled = soft
	# (a mission's film is shot close to what it's about, which must be sharp)
	cam_attr.dof_blur_near_enabled = soft and not world.on_film()
	if not soft:
		return
	if world.on_film():
		cam_attr.dof_blur_far_distance = FILM_SHARP
		cam_attr.dof_blur_far_transition = FILM_SHARP * 2.5
		return
	# a gentle depth of field about the camera's target: the far blur begins
	# well behind it and comes in slowly, so the middle distance stays sharp
	# and only the horizon softens; the near blur only takes what's right at
	# the lens (a branch, a blade of grass)
	var d := world.cam.dist
	cam_attr.dof_blur_far_distance = d * 2.2
	cam_attr.dof_blur_far_transition = d * 2.5
	cam_attr.dof_blur_near_distance = d * 0.35
	cam_attr.dof_blur_near_transition = d * 0.25


# --- cinematic lighting -------------------------------------------------------

## In a mission's film everything as near as this is sharp (m).
const FILM_SHARP := 170.0
## The sun's shadow reach for each Shadow quality (as apply_settings sets it).
const SHADOW_REACH := [0.0, 140.0, 800.0, 1200.0]
## How much of the last frame's air each frame keeps (the engine's own share).
const AIR_CARRY := 0.9
var _fresh_air := 0  # frames still to draw before the air is smoothed over time again (cut)
var _fit_far := -1.0  # the reach the adaptive fit last set (-1: not fitted)
var _fit_person := false  # and whether that was for someone's own eyes


## Adaptive shadows: the sun's cascades are fitted to the ground the camera can
## actually see, rather than reaching 800 m out whatever the zoom. A shadow
## map's texels are spread over its reach, so close in, where the far edge of
## the view is 80 m away, every cascade is several times as fine. This is the
## idea of sample distribution shadow maps (Lauritzen, Salvi and Lefohn,
## I3D 2011), worked out from the view's corner rays instead of reading the
## depth buffer back, and the splits follow the practical scheme of parallel-
## split shadow maps (Zhang et al. 2006): logarithmic near the camera, blended
## with even steps. The reach moves in steps of a tenth, so a still or panning
## camera keeps its fit and its shadows don't swim; only zooming re-fits.
func _fit_shadows() -> void:
	var sh := int(Settings.get_v("shadows"))
	if sh <= 0 or not bool(Settings.get_v("shadow_fit")) or world.cam == null or world.cam.cam == null:
		return
	var peak := world.terrain.landform.peak if world.terrain else 0.0
	var person := FogView.in_person(world)
	var fit := fit_cascades(world.cam.cam, world.cam.focus_pos.y, peak, SHADOW_REACH[clampi(sh, 0, 3)], 4 if sh >= 2 else 2, person)
	if absf(fit[0] - _fit_far) < 0.01 and person == _fit_person:
		return
	_fit_far = fit[0]
	_fit_person = person
	sun.directional_shadow_max_distance = fit[0]
	sun.directional_shadow_split_1 = fit[1]
	if fit.size() > 2:
		sun.directional_shadow_split_2 = fit[2]
		sun.directional_shadow_split_3 = fit[3]


## [reach, split 1, (split 2, split 3)] for a camera looking at ground at
## focus_y, on a map whose highest ground stands peak metres up. Seen by a
## `person` down there, his own hands and the dashboard are the nearest things
## to him, so the first of them stays close round him: shared out over the
## whole view, one texel of it was wider than his hand.
static func fit_cascades(c: Camera3D, focus_y: float, peak: float, reach: float, count: int, person := false) -> PackedFloat32Array:
	var size := c.get_viewport().get_visible_rect().size
	var fwd := -c.global_transform.basis.z
	# the far edge measured to below the focus (valleys beyond it are lower), the
	# near one to above it (what stands up out of the ground is nearer)
	var low := focus_y - 4.0 - 0.12 * peak
	var high := focus_y + 3.0
	var far := 0.0
	var near := reach
	for k in 5:
		var corner := Vector2(size.x * float(k & 1), size.y * float((k >> 1) & 1)) if k < 4 else Vector2(size.x * 0.5, 0.0)
		var o := c.project_ray_origin(corner)
		var d := c.project_ray_normal(corner)
		if d.y > -0.02 or o.y <= low:
			far = reach  # at or over the horizon: as far as shadows ever go
			continue
		far = maxf(far, (d * ((o.y - low) / -d.y)).dot(fwd))
		if o.y > high:
			near = minf(near, (d * ((o.y - high) / -d.y)).dot(fwd))
	far = clampf(far * 1.25, 30.0, reach)
	far = minf(reach, pow(1.1, ceilf(log(far) / log(1.1))))
	var out := PackedFloat32Array([far])
	var n := 1.0 if person else clampf(near * 0.6, 1.0, far * 0.3)
	var even := 0.05 if person else 0.3  # how near to equal shares, against each a multiple of the last
	for i in range(1, count):
		var f := float(i) / float(count)
		out.append(lerpf(n + (far - n) * f, n * pow(far / n, f), 1.0 - even) / far)
	return out


## How finely the fires' and flares' soft shadows are filtered (0 hard ..
## 3 soft high), for the sun's shadow quality `sh`. Their penumbra is sampled
## afresh in a turning pattern every frame; with a temporal resolve (FSR 2 or
## TAA) the frames blend it smooth, so the fewest samples look the same as the
## most (a fire's light flickers anyway), and with up to six lights lending
## shadows the high filter cost 3 ms of a night battle's frame on an M4 Pro.
## Without one, the samples are all there is, and it follows the sun's.
static func light_filter(sh: int, temporal: bool) -> int:
	if sh <= 0:
		return 0
	return 1 if temporal else sh


## Lights that may throw shadows (explosions, muzzle flashes, fires, flares,
## street lamps) are in this group; "Shadows from fire and flares" lends
## shadows to the brightest few near the camera.
const LIGHT_GROUP := &"fx_light"
var _light_shadows_t := 0.0
var _shadowed: Array[OmniLight3D] = []
## Shadows coming and going: light -> 1 (fading in) or 0 (fading out). A
## shadow handed to a light or taken away fades over SHADOW_FADE seconds
## rather than snapping on or off as the camera pans or the fires flicker.
var _shadow_fades := {}
const SHADOW_FADE := 0.35


func _light_shadows_tick(dt: float) -> void:
	if not _shadow_fades.is_empty():
		_fade_shadows(dt)
	_light_shadows_t -= dt
	if _light_shadows_t > 0.0:
		return
	_light_shadows_t = 0.1
	# (not in the browser: each shadow renders the scene six more times)
	var want: int = [0, 2, 6][clampi(int(Settings.get_v("light_shadows")), 0, 2)] if int(Settings.get_v("shadows")) > 0 and not OS.has_feature("web") else 0
	if want == 0 and _shadowed.is_empty():
		return
	var picked: Array[OmniLight3D] = []
	if want > 0:
		picked = pick_shadowed(get_tree().get_nodes_in_group(LIGHT_GROUP), world.cam.focus_pos, want, _shadowed)
	for l in _shadowed:
		if is_instance_valid(l) and not picked.has(l):
			if bool(l.get_meta(&"own_shadow", false)):
				l.shadow_opacity = 1.0
			else:
				_shadow_fades[l] = 0.0
	for l in picked:
		if not l.has_meta(&"own_shadow"):
			l.set_meta(&"own_shadow", l.shadow_enabled)
			# a flame or a flare is a body of fire, not a point: soft-edged shadows
			l.light_size = maxf(l.light_size, 0.35)
			l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
			l.shadow_bias = 0.08
			l.shadow_normal_bias = 1.5
		if not l.shadow_enabled:
			l.shadow_opacity = 0.0
		if l.shadow_opacity < 1.0:
			_shadow_fades[l] = 1.0
		l.shadow_enabled = true
	_shadowed = picked


func _fade_shadows(dt: float) -> void:
	for k: Variant in _shadow_fades.keys():
		if not is_instance_valid(k):
			_shadow_fades.erase(k)
			continue
		var l: OmniLight3D = k
		var to: float = _shadow_fades[l]
		l.shadow_opacity = move_toward(l.shadow_opacity, to, dt / SHADOW_FADE)
		if l.shadow_opacity == to:
			_shadow_fades.erase(l)
			if to == 0.0:
				l.shadow_enabled = false
				l.shadow_opacity = 1.0


## What a frozen A/B flip has turned off just now (FL_DEBUG_FLIP), or &"".
## FL_DEBUG_FLIP=what with FL_DEBUG_FLIP_SHOT=PATH: FL_DEBUG_FLIP_AT seconds
## into the battle (8) the battle holds still and the same frame is saved as
## it is, with `what` off, and as it is again (PATH_on.png, PATH_off.png,
## PATH_on2.png), then the game quits. `what` is a name the feature checks for
## (window_lights, room_lamps, headlight_shadows, sun_disc, gun_flash).
var debug_off := &""


func _debug_flip(path: String, what: StringName) -> void:
	var at := float(OS.get_environment("FL_DEBUG_FLIP_AT")) if OS.has_environment("FL_DEBUG_FLIP_AT") else 8.0
	while world == null or world.time < at:
		await get_tree().process_frame
	Engine.time_scale = 0.0
	for step: Array in [["on", &""], ["off", what], ["on2", &""]]:
		debug_off = step[1]
		# (what the atmosphere itself sets once, not every frame)
		if what == &"sun_disc":
			var none := debug_off == what
			sun.light_specular = 1.0 if none else _sun_specular()
			sky_mat.set_shader_parameter("sun_disc", 1.0 if none else by_mood(SUN_DISC, 1.0))
		for f in 45:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [path, step[0]])
	get_tree().quit()


## The n lights most worth a shadow: lit, within 150 m of the camera's focus,
## and scored by what they light and how near the focus they light it. Those
## in `keep` (the ones shadowed now) count for half again, so two fires much
## alike don't trade the shadow back and forth as their flames flicker.
static func pick_shadowed(lights: Array, focus: Vector3, n: int, keep: Array = []) -> Array[OmniLight3D]:
	var scored := []
	for node: Variant in lights:
		var l := node as OmniLight3D
		if l == null or l.light_energy < 0.4 or not l.is_visible_in_tree():
			continue
		var d2 := l.global_position.distance_squared_to(focus)
		if d2 > 22500.0:
			continue
		var score := l.light_energy * l.omni_range * l.omni_range / (400.0 + d2)
		scored.append([score * 1.5 if keep.has(l) else score, l])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var out: Array[OmniLight3D] = []
	for i in mini(n, scored.size()):
		out.append(scored[i][1])
	return out


## Photo mode's own camera-and-lens choices, over the player's settings while
## it's open (key -> value; never saved, and emptied when it closes).
var look_override := {}


## A camera-and-lens setting as the view has it now: photo mode's, else the player's.
func look_v(key: String) -> Variant:
	return look_override.get(key, Settings.get_v(key))


func _apply_cinematic() -> void:
	# (the volumetric clouds are one of photo mode's choices too)
	if _vclouds_wanted() != _vc_on:
		_apply_sky()
	else:
		_apply_vclouds()
	passes.apply_lens()


## How far the distant air's colour leans from the fog toward the horizon sky.
const AIR_SKY := 0.6


## No lower clamp: distant command cameras otherwise look through an ever
## thicker veil. Mood still sets the colour and relative amount of haze.
static func haze_distance_factor(distance: float) -> float:
	return minf(1.0, HAZE_DISTANCE / maxf(1.0, distance))


## The depth fog's full amount (Environment.fog_density in FOG_MODE_DEPTH)
## for air of this extinction (per metre) over HAZE_SPAN ...
static func haze_amount(extinction: float) -> float:
	return 1.0 - exp(-maxf(extinction, 0.0) * HAZE_SPAN)


## ... and back: the extinction that lays that amount over HAZE_SPAN.
static func haze_extinction(amount: float) -> float:
	return -log(maxf(1.0 - clampf(amount, 0.0, 0.999), 0.001)) / HAZE_SPAN


## Capture immutable terrain once; moving units and water never enter the capture.
func _update_terrain_probe(refresh := false) -> void:
	var enabled := bool(Settings.get_v("terrain_reflections"))
	if not enabled:
		if is_instance_valid(_terrain_probe):
			_terrain_probe.queue_free()
			_terrain_probe = null
		return
	if not _surface_baked:
		return
	if refresh and is_instance_valid(_terrain_probe):
		_terrain_probe.queue_free()
		_terrain_probe = null
	if not is_instance_valid(_terrain_probe):
		_terrain_probe = ReflectionProbe.new()
		_terrain_probe.size = Vector3(MapDims.SIZE * 2.0, 1200.0, MapDims.SIZE * 2.0)
		_terrain_probe.position = Vector3(0, 4, 0)
		_terrain_probe.max_distance = MapDims.SIZE + 1800.0
		_terrain_probe.cull_mask = 4
		_terrain_probe.enable_shadows = false
		_terrain_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_terrain_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		add_child(_terrain_probe)


## The colour of the air the distance fades into. Far land takes the sky's colour
## just above the horizon (the light scattered toward the eye along the way), so at
## golden hour it fades to warm gold and at dusk to rose, rather than a grey band
## under a coloured sky; the fog colour keeps it from glowing brighter than the land.
func air_tint() -> Color:
	return (_d.fog as Color).lerp(_d.horizon as Color, AIR_SKY)


## How much thicker the air over the far scenery is in the rain after dark:
## the hills a kilometre off are lost in it (scenery only: the battlefield's
## own haze keeps HAZE_STRENGTH).
const RAIN_VEIL := {"rain_dusk": 3.5, "rain_night": 3.0}
## ... and how much of the far hills it may hide (elsewhere never more than
## half, so the ranges keep their shape).
const RAIN_VEIL_MAX := {"rain_dusk": 0.97, "rain_night": 0.95}
## ... and whether it lies over the map's own far ground as well as the
## scenery round it (only past 500 m from the eye: never over the fight).
const RAIN_VEIL_INSIDE := {"rain_dusk": 1.0, "rain_night": 1.0}
## ... and how brightly it's lit (otherwise 0.65): as brightly as the fog the
## sky is lost in (FOG_SKY), so a far hill fades into the cloud behind it
## rather than standing dark against it.
const RAIN_VEIL_GLOW := {"rain_dusk": 1.0, "rain_night": 1.0}
## How much the fog lies over the sky too, by mood (otherwise 0.35, and the
## volume's 0.15).
const FOG_SKY := {"rain_dusk": 1.0, "rain_night": 1.0, "sandstorm": 0.75, "sand_dusk": 0.75, "coast_day": 0.15, "coast_gold": 0.5, "coast_dusk": 0.5, "coast_night": 0.6, "coast_dawn": 0.5}
## How much the fog brightens looking toward the sun (otherwise FOG_SCATTER_K).
## The engine does it for every directional light, the cool rim light as well,
## so under the rain's lid by night, with neither sun nor moon to see, it
## lit one side of the murk a cold blue and left the other black. Blown sand
## throws it forward hard: the storm glows on the sun's side and is dull on the
## other, which is what tells where the light comes from.
const FOG_SCATTER := {"rain_night": 0.0, "rain_dusk": 0.04, "sandstorm": 0.05, "sand_dusk": 0.09}
const FOG_SCATTER_K := 0.12


func _apply_haze(distance: float) -> void:
	var volume_k := haze_distance_factor(distance)
	var fog := _fog_plan
	fog.load_from(env)
	fog.fog_aerial_perspective = 0.0
	fog.fog_height_density = 0.0
	var k := 1.0
	var terrain_air := 0.0
	# (round a mountain battlefield or a lowland one alike: both have scenery to fade)
	if bool(Settings.get_v("alpine_haze")) and world != null and world.terrain:
		var downward := absf(sin(world.cam.rotation.x)) if world.cam else 0.0
		k += 1.5 * pow(1.0 - downward, 2.0)
		terrain_air = float(_d.fog_d) * 0.3 * pow(1.0 - downward, 2.0) * by_mood(RAIN_VEIL, 1.0)
		_alpine_fog(fog, downward)
	_set_ground_air(terrain_air)
	_set_depth_fog(fog, distance, k, volume_k)
	_fallout_pall(fog)
	fog.commit(env)


## The sky's tint over distant ranges, more the flatter the camera looks
## (`downward`: 0 level, 1 straight down).
func _alpine_fog(fog: FogPlan, downward: float) -> void:
	# Sky tint separates distant ranges; keep the low valley veil out of the overhead view.
	# (light enough that the far crags, snow and woods keep their detail)
	fog.fog_aerial_perspective = 0.26 * (1.0 - downward)
	fog.fog_height = 18.0
	fog.fog_height_density = 0.0008 * pow(1.0 - downward, 2.0)


## The air laid over the ground and the forest: the terrain's haze and the
## rain's veil.
func _set_ground_air(terrain_air: float) -> void:
	if ground_mat:
		set_changed(ground_mat, &"terrain_air", terrain_air)
		var air_max := by_mood(RAIN_VEIL_MAX, 0.48)
		set_changed(ground_mat, &"air_max", air_max)
		var inside := by_mood(RAIN_VEIL_INSIDE, 0.0)
		set_changed(ground_mat, &"air_inside", inside)
		set_changed(ground_mat, &"air_glow", by_mood(RAIN_VEIL_GLOW, 0.65))
		if forest and forest.material:
			set_changed(forest.material, &"air_max", air_max)
			set_changed(forest.material, &"air_inside", inside)
		if forest:
			forest.set_air(ground_mat.get_shader_parameter("air_color"), terrain_air)


## Sets a material's parameter only when it differs from what it holds: each
## set marks the material for the renderer to bring up to date again before the
## frame is drawn, changed or not, and these are set every frame.
static func set_changed(mat: ShaderMaterial, param: StringName, value: Variant) -> void:
	if mat.get_shader_parameter(param) != value:
		mat.set_shader_parameter(param, value)


## The depth fog from `distance` out, thickened by `k`, and the volumetric
## fog's share at this distance.
func _set_depth_fog(fog: FogPlan, distance: float, k: float, volume_k: float) -> void:
	# (the mode first: switching it resets the density)
	if env.fog_mode != Environment.FOG_MODE_DEPTH:
		env.fog_mode = Environment.FOG_MODE_DEPTH
	fog.fog_depth_curve = 1.0
	fog.fog_density = haze_amount(float(_d.fog_d) * HAZE_STRENGTH * k)
	fog.fog_depth_begin = distance + by_mood(CLEAR_REACH, CLEAR_REACH_ELSE)
	fog.fog_depth_end = fog.fog_depth_begin + by_mood(MURK_SPAN, HAZE_SPAN)
	fog.fog_density = maxf(fog.fog_density, by_mood(MURK, 0.0))
	# (in the rain after dark the far sky is the same murk as the far hills:
	# with the sky clear of the fog they stood out against it, lit paler)
	fog.fog_sky_affect = by_mood(FOG_SKY, 0.35)
	fog.fog_sun_scatter = by_mood(FOG_SCATTER, FOG_SCATTER_K)
	fog.volumetric_fog_sky_affect = by_mood(FOG_SKY, 0.15)
	fog.volumetric_fog_density = by_mood(VOLUME_FOG, 0.0011) * VOLUME_STRENGTH * volume_k
	if air:
		air.apply_env(fog)


## After a nuclear burst: a brown pall of dust over everything for a minute
## or two, draining the colour out of the land; put back once it's gone.
func _fallout_pall(fog: FogPlan) -> void:
	if fallout_haze > 0.001:
		var pall := Color(0.6, 0.47, 0.34)
		fog.fog_density += 0.00045 * fallout_haze
		fog.fog_light_color = fog.fog_light_color.lerp(pall, 0.45 * fallout_haze)
		fog.volumetric_fog_density += 0.0005 * fallout_haze
		fog.volumetric_fog_albedo = (_d.fog as Color).lerp(Color(0.9, 0.9, 0.9), 0.55).lerp(pall, 0.5 * fallout_haze)
		# (and drains the colour out of the land: a dead, dun world)
		if not _pall_on:
			_pall_sat = fog.adjustment_saturation
		fog.adjustment_saturation = _pall_sat * (1.0 - 0.35 * fallout_haze)
		_pall_on = true
	elif _pall_on:
		_pall_on = false
		fog.volumetric_fog_albedo = (_d.fog as Color).lerp(Color(0.9, 0.9, 0.9), 0.55)
		fog.adjustment_saturation = _pall_sat


## Builds the road strip mesh for a team (called by World when roads change).
func set_town(r: Rect2) -> void:
	Mats.set_shared(road_mat, &"town", Vector4(r.position.x, r.position.y, r.end.x, r.end.y))


## Bound a chunk by its own geology and the allowed deformation.
func _ground_chunk_bounds(center: Vector3, size: float) -> AABB:
	return _ground_rect_bounds(center, size, size)


## The same for a block of ground size_x by size_z metres.
func _ground_rect_bounds(center: Vector3, size_x: float, size_z: float) -> AABB:
	# Godot measures visibility ranges from the AABB centre. A map-wide
	# 512 m height allowance put that centre above even the near-detail range,
	# so small craters disappeared into the coarse grid at ground level.
	var low := 0.0
	var high := 0.0
	var form: Landform = world.terrain.landform
	if not form.heights.is_empty():
		low = INF
		var start := Vector2(center.x - size_x * 0.5 + form.half, center.z - size_z * 0.5 + form.half) / Landform.STEP
		var end := Vector2(center.x + size_x * 0.5 + form.half, center.z + size_z * 0.5 + form.half) / Landform.STEP
		# Include neighbouring geology samples: bilinear heights cannot exceed
		# their extrema. This runs at map setup, not every frame or explosion.
		for z in range(maxi(0, floori(start.y) - 1), mini(form.n, ceili(end.y) + 2)):
			for x in range(maxi(0, floori(start.x) - 1), mini(form.n, ceili(end.x) + 2)):
				var h := form.heights[z * form.n + x]
				low = minf(low, h)
				high = maxf(high, h)
		if maxf(absf(center.x) + size_x * 0.5, absf(center.z) + size_z * 0.5) >= MapDims.HALF:
			low = minf(low, 0.0)
	# Craters clamp to -1.4/+0.55 m; the outer 8 m apron can reach sea floor.
	return AABB(Vector3(-size_x * 0.5, low - 4.0, -size_z * 0.5), Vector3(size_x, high - low + 5.0, size_z))


## A square of ground `size` across in quads of `step` metres, centred on its
## origin (or a rectangle, size by size_z in steps of step_z).
## With a `level` (0-3), each vertex carries its grid index in UV and the
## level and spacing in UV2, for the shader's sliding between grids.
func _grid_mesh(size: float, step: float, size_z := -1.0, step_z := -1.0, level := -1) -> ArrayMesh:
	if size_z < 0.0:
		size_z = size
		step_z = step
	var n := int(round(size / step))
	var nz := int(round(size_z / step_z))
	# The map width is not necessarily a multiple of the requested spacing.
	# Both detail levels must end at exactly the same chunk boundary.
	step = size / n
	step_z = size_z / nz
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var idx := PackedInt32Array()
	v.resize((n + 1) * (nz + 1))
	nr.resize((n + 1) * (nz + 1))
	for z in nz + 1:
		for x in n + 1:
			v[z * (n + 1) + x] = Vector3(-size * 0.5 + x * step, 0, -size_z * 0.5 + z * step_z)
			nr[z * (n + 1) + x] = Vector3.UP
	idx.resize(n * nz * 6)
	var k := 0
	for z in nz:
		for x in n:
			var a := z * (n + 1) + x
			var b := a + 1
			var c := a + (n + 1)
			var d := c + 1
			idx[k] = a
			idx[k + 1] = b
			idx[k + 2] = c
			idx[k + 3] = b
			idx[k + 4] = d
			idx[k + 5] = c
			k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_INDEX] = idx
	if level >= 0:
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		uv.resize(v.size())
		uv2.resize(v.size())
		uv2.fill(Vector2(level, step))
		for z in nz + 1:
			for x in n + 1:
				uv[z * (n + 1) + x] = Vector2(x, z)
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Scenery beyond the playable boundary; its shader blends into the level map edge.
func _ground_ring(inner: float, outer: float) -> Node3D:
	var ring := Node3D.new()
	for spec: Array in _ring_patches(inner, outer):
		_add_ring_patch(ring, spec)
	return ring


## The same, a slice a frame (a joining player's loading screen: its nine
## hundred-odd patches were a third of a second of one frame on the PC).
func _ground_ring_staged(inner: float, outer: float) -> Node3D:
	var slice := Time.get_ticks_usec()
	var ring := Node3D.new()
	for spec: Array in _ring_patches(inner, outer):
		_add_ring_patch(ring, spec)
		if Time.get_ticks_usec() - slice > RING_SLICE_US:
			await world._view_breath("ground: ring patches")
			slice = Time.get_ticks_usec()
	return ring


const RING_SLICE_US := 30000


## The ring's patches, each [strip, its grid, the patch's cells].
func _ring_patches(inner: float, outer: float) -> Array[Array]:
	var rects := [Rect2(-outer, -outer, outer * 2.0, outer - inner), Rect2(-outer, inner, outer * 2.0, outer - inner),
		Rect2(-outer, -inner, outer - inner, inner * 2.0), Rect2(inner, -inner, outer - inner, inner * 2.0)]
	var spacing := 8.0 if int(Settings.get_v("lod")) >= 1 else 16.0
	# Split on the original grid lines, so neighbouring patches share an edge
	# even when a strip's width isn't a multiple of the vertex spacing.
	const PATCH_CELLS := 32
	var out: Array[Array] = []
	for r: Rect2 in rects:
		var nx := ceili(r.size.x / spacing)
		var nz := ceili(r.size.y / spacing)
		for z in range(0, nz, PATCH_CELLS):
			for x in range(0, nx, PATCH_CELLS):
				out.append([r, Vector2i(nx, nz), Rect2i(x, z, mini(PATCH_CELLS, nx - x), mini(PATCH_CELLS, nz - z))])
	return out


func _add_ring_patch(ring: Node3D, spec: Array) -> void:
	var patch := MeshInstance3D.new()
	patch.mesh = _scenery_patch(spec[0], spec[1], spec[2])
	patch.material_override = ground_mat
	var bounds := patch.mesh.get_aabb()
	bounds.position.y = -5.0
	bounds.size.y = 1029.0  # allow for shader-displaced mountains and sea floor
	patch.custom_aabb = bounds
	patch.layers = 5 | Res.GROUND_DECAL_LAYER
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.add_child(patch)


func _scenery_patch(strip: Rect2, grid: Vector2i, cells: Rect2i) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := cells.size.x + 1
	for z in range(cells.position.y, cells.end.y + 1):
		for x in range(cells.position.x, cells.end.x + 1):
			var p := strip.position + strip.size * Vector2(float(x) / grid.x, float(z) / grid.y)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, 0.0, p.y))
	for z in cells.size.y:
		for x in cells.size.x:
			var a := z * stride + x
			var c := a + stride + 1
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(c)
			st.add_index(a)
			st.add_index(c)
			st.add_index(a + stride)
	return st.commit()


# --- water ---------------------------------------------------------------------------

var water_view: WaterView
var water_tex: ImageTexture
var riprap_view: RipRapView  # the stone armouring the banks


## The surface of the rivers, ponds and sea (see WaterView), and the shores on
## the ground.
## (`air_later`: the air's survey is left to the caller, a frame later)
func build_water(w: WaterMap, air_later := false) -> void:
	if w.mask == null:
		return
	water_tex = ImageTexture.create_from_image(w.mask)
	var sea_x: float = float(w.coast.x) if not w.coast.is_empty() else 1e9
	ground_mat.set_shader_parameter("water_mask", water_tex)
	ground_mat.set_shader_parameter("sea_x", sea_x)
	ground_mat.set_shader_parameter("surf_coast", Vector3(float(w.coast.x), float(w.coast.s), 1.0) if not w.coast.is_empty() else Vector3.ZERO)
	ground_mat.set_shader_parameter("scenery_coast_phase", float(w.coast.s) if not w.coast.is_empty() else 0.0)
	if water_view == null:
		water_view = WaterView.new(world)
		add_child(water_view)
	water_view.build(w, detail_tex)
	ground_mat.set_shader_parameter("river_tips", water_view.river_tips)
	if world.terrain.landform.peak > 1.0:
		water_view.mat.set_shader_parameter("fresh_tint", Color(0.05, 0.11, 0.08))
		water_view.mat.set_shader_parameter("fresh_absorb", Vector3(0.9, 0.45, 0.5))
	water_view.apply_mood(_d, mood)
	if riprap_view == null:
		riprap_view = RipRapView.new()
		riprap_view.name = "RipRap"
		add_child(riprap_view)
	# (a battle still loading: its stones are laid out on a worker meanwhile)
	riprap_view.build(world, w.riprap, deform_tex, not world.loaded and world.has_view)
	if air and not air_later:
		air.survey()
	if grass:
		grass.request_rebuild(0.5)


## Where the snow lies on the mountains, which also tells every shader drawing the
## scenery (ground, woods, light bake) which country it is: out of reach on a map
## with no mountains, where the scenery is lowland hills instead (see backdrop()).
func snow_line() -> float:
	var form: Landform = world.terrain.landform
	return maxf(150.0, form.peak * 0.55) if form.peak > 1.0 and not is_lowland(world.settings) else 10000.0


## Whether the country round the battlefield is lowland rather than mountains:
## a scenario's level field, a fen, the steppe. (The ground's shader reads the
## backdrop as one or the other by snow_line, so the two must agree.)
static func is_lowland(settings: Dictionary) -> bool:
	return String(settings.get("scenario", "")) != "" or Biomes.LOWLAND.has(Biomes.of(settings))


## A cached horizon map lets distant cliffs shade their valleys without shadow-map draw calls.
func _bake_scenery(toward_light: Vector3) -> void:
	if _scenery_bake == null:
		_scenery_bake = SubViewport.new()
		_scenery_bake.name = "SceneryLighting"
		_scenery_bake.size = Vector2i(512, 512)
		_scenery_bake.disable_3d = true
		add_child(_scenery_bake)
		_scenery_material = ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = MapDims.shader(SCENERY_BAKE_SHADER.replace("// BACKDROP_HEIGHT", BACKDROP_HEIGHT))
		_scenery_material.shader = shader
		var rect := ColorRect.new()
		rect.size = Vector2(512, 512)
		rect.material = _scenery_material
		_scenery_bake.add_child(rect)
		ground_mat.set_shader_parameter("scenery_bake", _scenery_bake.get_texture())
	_scenery_material.set_shader_parameter("backdrop_tex", backdrop_tex)
	if water_view:
		_scenery_material.set_shader_parameter("river_tips", water_view.river_tips)
	_scenery_material.set_shader_parameter("deform_tex", deform_tex)
	_scenery_material.set_shader_parameter("sea_x", ground_mat.get_shader_parameter("sea_x"))
	_scenery_material.set_shader_parameter("scenery_coast_phase", ground_mat.get_shader_parameter("scenery_coast_phase"))
	_scenery_material.set_shader_parameter("snow_line", snow_line())
	_scenery_material.set_shader_parameter("sun_direction", toward_light)
	_scenery_bake.render_target_update_mode = SubViewport.UPDATE_ONCE


## (the ground's light, baking) Bakes it on the workers, over as many frames
## as it takes (the frames go on drawing meanwhile, and the load waits for
## it, see warming): true, and the image in _surface_img, once it's made.
## A second and a half of one frame, every battle's load, done in one go.
func _surface_ready(tm: TerrainMap) -> bool:
	if _surface_job != null and not _surface_job.sun.is_equal_approx(sun.basis.z):
		_surface_job.cancel()  # (the light changed while it baked)
		_surface_job = null
	if _surface_job == null:
		# Joining clients install their geology after the view is constructed.
		for child in get_children():
			if child is MeshInstance3D and child.material_override == ground_mat and child.has_meta(&"ground_size"):
				var size: Vector2 = child.get_meta(&"ground_size")
				child.custom_aabb = _ground_rect_bounds(child.position, size.x, size.y)
		_surface_job = tm.landform.bake_surface_later(sun.basis.z)
		_surface_began = Time.get_ticks_msec()
	var baked := _surface_job.step()
	if baked == null:
		return false
	_surface_job = null
	_surface_img = baked
	if OS.has_environment("FL_DEBUG_LOAD"):
		print("LOAD view: the ground's light baked in %d ms" % (Time.get_ticks_msec() - _surface_began))
	return true


## New shell holes go up to the GPU (a few times a second at most).
func _update_deform(dt: float) -> void:
	_deform_t -= dt
	var tm := world.terrain
	if tm == null or tm.deform_img == null:
		return
	# (before anything is baked from it, or drawn: a client's world is out of
	# sight until it has loaded, by when its ground has been baked)
	_take_backdrop(world.visible or not tm.landform.heights.is_empty() or String(world.settings.get("scenario", "")) != "")
	if forest == null and world.has_view and tm.landform.heights.is_empty() and String(world.settings.get("scenario", "")) != "":
		# A scenario's flat field has no geology to bake, but the lowland round it
		# still wants its light and shade, and its woods.
		_bake_scenery(sun.basis.z)
		forest = DistantForest.new()
		add_child(forest)
		forest.setup(self)
		forest.set_lighting(_scenery_bake.get_texture(), sun.basis.z)
	if not _surface_baked and not tm.landform.heights.is_empty() and _surface_ready(tm):
		_wet_banks(_surface_img)
		_surface_tex = ImageTexture.create_from_image(_surface_img)
		ground_mat.set_shader_parameter("surface_bake", _surface_tex)
		# the meadows dry on the slopes facing the battle's own sun (with the clock
		# running, the sun it began with), not wherever the sun is this minute
		_habitat = TimeOfDay.toward(float(MOODS[_clock_start].elev), float(MOODS[_clock_start].azim)) if _clock_on else sun.basis.z
		ground_mat.set_shader_parameter("sun_direction", _habitat)
		_surface_baked = true
		_baked_light = sun.basis.z
		_rebake_at = -1
		if grass:
			grass.request_rebuild(0.2)  # the clumps take their moisture from this bake
		_bake_scenery(sun.basis.z)
		if forest == null and not world.loaded and world.has_view:
			# (a battle still loading: the woods beyond the map are planted on a
			# worker while the rest comes in, see _forest_tick)
			if _forest_planting == null:
				_forest_planting = DistantForest.plant_later(int(world.settings.get("seed", 1)), snow_line() >= 9999.0, Biomes.distant_woods(world.settings))
		elif forest == null:
			forest = DistantForest.new()
			add_child(forest)
			forest.setup(self)
		if forest:
			forest.set_lighting(_scenery_bake.get_texture(), sun.basis.z)
		_update_terrain_probe(true)
		if air:
			air.survey()
		_probe_hour = float(_clock.get("hour", -100.0))
		var post := post_rect.material as ShaderMaterial
		post.set_shader_parameter("fringe", 0.00015)
		post.set_shader_parameter("grain", 0.006)
		post.set_shader_parameter("vignette", 0.15)
	if not tm.deform_dirty.is_empty() and _deform_t <= 0.0:
		ground_mat.set_shader_parameter("snow_line", snow_line())
		_deform_t = 0.22
		for rect: Rect2i in tm.deform_dirty:
			_deform_tiles.mark_dirty(rect)
			if world.phys:
				world.phys.update_deform(rect)
			if light_probes:
				light_probes.terrain_changed(rect)
		tm.deform_dirty.clear()
	_deform_tiles.flush()
	if _forest_planting != null and _forest_planting.done():
		_forest_tick()


## The woods beyond the map, being planted on a worker while a battle loads
## (DistantForest.plant_later): working out where a million places' worth of
## trees stand was most of a second in one frame, behind the loading screen.
var _forest_planting: DistantForest.Planting


## Whether something the first view needs is still being made (the loading
## screen stays up for it: the far woods never pop in over the hills).
func warming() -> bool:
	return _surface_job != null or _forest_planting != null or (riprap_view != null and riprap_view.warming()) or (light_probes != null and light_probes.warming(StructureView.LOAD_NEAR))


## The planting, done, becomes the forest: lit and hazed as the ground is now.
func _forest_tick() -> void:
	var planted := _forest_planting
	_forest_planting = null
	if forest != null:
		return
	forest = DistantForest.new()
	add_child(forest)
	forest.setup(self, planted)
	if _scenery_bake:
		forest.set_lighting(_scenery_bake.get_texture(), _baked_light)


func make_road_mesh(polys: Array, team: int) -> MeshInstance3D:
	var wides: Array = RoadRibbons.street_wides(world.decor) if team == 2 and world != null else []
	var bridges: Array = world.water.bridges if world != null and world.water != null else []
	return road_mesh(RoadRibbons.road_arrays(polys, team, wides, bridges), team)


## The mesh of a kind of road's ribbons, from RoadRibbons.road_arrays.
## In the browser it's tiles, one per ground chunk, under an empty holder:
## Compatibility draws at most 8 scorch marks on an instance, and one across
## the map showed only 8 on every road there was (WebDecals).
func road_mesh(arrays: Array, team: int) -> MeshInstance3D:
	var mi := _road_piece(arrays, team)
	if WebDecals.compat and not WebDecals.off and not arrays.is_empty():
		mi.mesh = null
		for tile in RoadRibbons.split_by_chunk(arrays):
			var piece := _road_piece(tile, team)
			piece.add_to_group(WebDecals.ROAD_TILES)
			mi.add_child(piece)
	return mi


func _road_piece(arrays: Array, team: int) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	if not arrays.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = road_mat
	mi.layers = 1 | Res.GROUND_DECAL_LAYER
	Mats.set_inst(mi, &"country", 1.0 if team == 2 else 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A signed deck boundary keeps the gravel ribbon out of the bridge's own paving.
func _road_deck_distance(p: Vector3) -> float:
	if world == null or world.water == null:
		return 10000.0
	return RoadRibbons.deck_distance(p, world.water.bridges)


## The photographed midday sky (Atmosphere._apply_sky turns it to the sun).
const PANORAMA := "res://assets/sky/kloofendal_partly_cloudy_2k.hdr"
const PHOTO_SKY_FN := """
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform mat3 rotation;
vec3 photo_sky(vec3 eye) {
	vec3 d = rotation * eye;
	vec2 uv = vec2(atan(d.x, -d.z) / TAU, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 sky = min(texture(panorama, vec2(fract(uv.x), uv.y)).rgb, vec3(16.0));
	return mix(sky, vec3(0.14, 0.16, 0.12), 1.0 - smoothstep(-0.20, -0.02, eye.y));
}
"""
const PHOTO_SKY_SHADER := "shader_type sky;\n" + PHOTO_SKY_FN + """
void sky() {
	COLOR = photo_sky(EYEDIR);
}
"""


## A sky shader that can fade into the photographed one (photo_mix 0..1), for
## Time passes: midday's photograph can't follow the sun far, so it gives way to
## (or comes in from) the painted or physical sky. At 0 it draws exactly as before.
static func with_photo(code: String) -> String:
	var at := code.rfind("COLOR = col;")
	var start := code.find("void sky()")
	assert(at > start and start > 0)
	return code.substr(0, start) + PHOTO_SKY_FN + "uniform float photo_mix = 0.0;\n" + code.substr(start, at - start) \
		+ "if (photo_mix > 0.0) {\n\t\tcol = mix(col, photo_sky(EYEDIR), photo_mix);\n\t}\n\t" + code.substr(at)

## The painted sky: a gradient, the sun's (or moon's) glow, stars and a layer
## of cloud. Its own sky (the night's, and every hour's without Physical sky),
## and the night the physical sky fades into after dusk (PhysicalSky).
static var PAINTED_SKY: String = preload("res://scripts/shaders/atmosphere/painted_sky.gdshaderinc").code

static var SKY_SHADER: String = """
shader_type sky;

// Bounded arithmetic keeps neighboring cloud cells continuous on both renderers.
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.07; a *= 0.5; } return v; }
""" + PAINTED_SKY + """
void sky() {
	vec3 col = painted_sky(EYEDIR, LIGHT0_DIRECTION, TIME);
	vec3 d = EYEDIR;
	float h = d.y;
	if (flash.w > 0.0) {
		// lightning lights the cloud base from within, brightest round the bolt,
		// and the denser cloud scatters most of it
		float toward = max(dot(d, flash.xyz), 0.0);
		float lit = pow(toward, 24.0) * 1.0 + pow(toward, 4.0) * 0.2 + 0.03;
		float cloud = smoothstep(0.35, 0.75, fbm(d.xz / (abs(h) + 0.18) * 1.9 + 3.7));
		col += vec3(0.78, 0.84, 1.0) * flash.w * lit * mix(0.2, 1.0, cloud) * smoothstep(-0.05, 0.12, h);
	}
	COLOR = col;
}
"""

# The long shader bodies live in scripts/shaders/atmosphere/*.gdshaderinc, so
# they open in Godot's shader editor with highlighting; here they're only put
# together with the shared pieces (water, snow, unit shade) as text, exactly as
# when they were written inline. The `// MARKER` lines in them are replaced
# when the shader is built (ground_source, road_source, _bake_scenery).

static var BACKDROP_HEIGHT: String = WaterView.SCENERY_COAST + WaterView.SCENERY_RIVERS + preload("res://scripts/shaders/atmosphere/backdrop_height.gdshaderinc").code

static var SCENERY_BAKE_SHADER: String = preload("res://scripts/shaders/atmosphere/scenery_bake.gdshaderinc").code

static var GROUND_SHADER: String = preload("res://scripts/shaders/atmosphere/ground_head.gdshaderinc").code + WaterView.SWASH_GLSL + Waterside.WRACK_GLSL + SnowMelt.GLSL + UnitShade.GLSL + """// CLOUD_SHADOW
// RAIN_DROPS
""" + SnowLie.GLSL + preload("res://scripts/shaders/atmosphere/ground.gdshaderinc").code

static var ROAD_SHADER: String = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, specular_schlick_ggx;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
global uniform float snow_cover;  // (see the ground shader)
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;
uniform vec4 town = vec4(0.0);  // min x, min z, max x, max z: streets here are asphalt
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
// TERRAIN_TEXTURE_HELPER
instance uniform float country = 0.0;
uniform sampler2D paving_noise : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
""" + ShaderBudget.DECAL_SLOT + """uniform sampler2D street_noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_surface : filter_linear_mipmap_anisotropic, repeat_enable;
""" + SnowMelt.GLSL + UnitShade.GLSL + preload("res://scripts/shaders/atmosphere/road.gdshaderinc").code

static var POST_SHADER: String = preload("res://scripts/shaders/atmosphere/post.gdshaderinc").code
