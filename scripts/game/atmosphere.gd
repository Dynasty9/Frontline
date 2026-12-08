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
}

# Atmospheric haze is scenery, not concealment. Keep its optical depth low at
# the command camera's focus, even when the player zooms all the way out.
# Fog of war and combat smoke have their own, unchanged gameplay rules.
const HAZE_STRENGTH := 0.25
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
	return m == "night" or m == "rain_night"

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
var we: WorldEnvironment
var sun: DirectionalLight3D
var rim: DirectionalLight3D
var sky_mat: ShaderMaterial
var _photo_sky: ShaderMaterial
var ground_mat: ShaderMaterial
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
var _mood_asked := ""  # the Time of day setting as the battle began: changing it mid-battle switches the mood live
var cine: CinematicFx  # the lens and eye passes (Settings > Lighting & Look > Camera and lens), once one is on
var ssgi: SsgiFx  # bounce light (Settings > Graphics > Bounce light), once it is on
var contact: ContactShadowFx  # contact shadows (Settings > Graphics > Contact shadows), once they are on
var heat := HeatHaze.new()  # what the heat haze bends the view over (only gathered while it's on)
var _heat_t := 0.0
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


func setup(w: World) -> void:
	world = w
	mood = pick_mood(w.settings)
	_d = MOODS[mood]
	weights = {mood: 1.0}
	_clock_start = mood
	RenderingServer.global_shader_parameter_set("window_glow", lamplight(mood))
	_mood_asked = String(Settings.get_v("mood"))
	_make_noise()
	CloudShadow.set_sky(biome_tex, float(_d.clouds))
	_build_env()
	CloudShadow.set_sun(sun)
	_build_ground()
	light_probes = LightProbes.new()
	add_child(light_probes)
	light_probes.setup(self)
	window_lights = WindowLights.new()
	window_lights.setup(self)
	add_child(window_lights)
	if OS.has_environment("FL_DEBUG_FLIP_SHOT"):
		_debug_flip(OS.get_environment("FL_DEBUG_FLIP_SHOT"), StringName(OS.get_environment("FL_DEBUG_FLIP")))
	_build_post()
	mountain_clouds = preload("res://scripts/game/mountain_clouds.gd").new()
	add_child(mountain_clouds)
	mountain_clouds.setup(self)
	grass = Grass.new()
	grass.name = "Grass"
	grass.atmo = self
	add_child(grass)
	grass.set_deform(deform_tex)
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
	# (a scenario's level field: the land round it is lowland, not mountains)
	var lowland := String(world.settings.get("scenario", "")) != ""
	# The country beyond the map is most of a second to work out, and nothing
	# is drawn of it under the loading screen: a worker makes it while the rest
	# of the view is put together, and the texture everything already holds
	# takes it once it's there (_take_backdrop).
	backdrop_tex = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGF))
	var country_seed := n.seed
	var job := func() -> void: _backdrop_img = lowland_image(country_seed) if lowland else backdrop_image(country_seed)
	if OS.has_feature("nothreads"):
		job.call()
		_take_backdrop(true)
	else:
		_backdrop_task = WorkerThreadPool.add_task(job, false, "The country beyond the map")


var _backdrop_task := -1
var _backdrop_img: Image


## The country beyond the map, once its worker has made it (`wait`: now,
## since what comes next is drawn or baked from it).
func _take_backdrop(wait: bool) -> void:
	if _backdrop_task >= 0:
		if not wait and not WorkerThreadPool.is_task_completed(_backdrop_task):
			return
		WorkerThreadPool.wait_for_task_completion(_backdrop_task)
		_backdrop_task = -1
	if _backdrop_img != null:
		backdrop_tex.set_image(_backdrop_img)
		_backdrop_img = null


## Surveyed ridge groups are composed around the battle with gaps between their massifs.
static func backdrop_image(seed_value: int) -> Image:
	var forms: Resource = preload("res://assets/terrain/surveyed_alps.res")
	var names := ["mont_blanc", "matterhorn", "jungfrau"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1907
	var massifs: Array[Dictionary] = []
	var count := rng.randi_range(5, 7)
	var phase := rng.randf() * TAU
	for i in count:
		var angle := phase + float(i) * TAU / count + rng.randf_range(-0.15, 0.15)
		var radius := rng.randf_range(700.0, 1100.0)
		var direction := Vector2(cos(angle), sin(angle))
		var reach := (MapDims.HALF + rng.randf_range(650.0, 1050.0)) / maxf(absf(direction.x), absf(direction.y))
		massifs.append({"center": direction * reach, "radius": radius, "angle": rng.randf() * TAU,
			"height": rng.randf_range(240.0, 370.0), "data": forms.get_meta(names[rng.randi_range(0, 2)])})
	# Lower overlapping ranges close the horizon without joining the main peaks into a wall.
	for i in 10:
		var angle := phase + (float(i) + 0.5) * TAU / 10.0
		var direction := Vector2(cos(angle), sin(angle))
		var reach := (MapDims.HALF + 1450.0) / maxf(absf(direction.x), absf(direction.y))
		massifs.append({"center": direction * reach, "radius": rng.randf_range(600.0, 950.0), "angle": rng.randf() * TAU,
			"height": rng.randf_range(100.0, 190.0), "data": forms.get_meta(names[rng.randi_range(0, 2)])})
	var noise := FastNoiseLite.new()
	noise.seed = seed_value + 1907
	noise.frequency = 0.025
	var values := PackedFloat32Array()
	values.resize(512 * 512)
	var span := MapDims.SIZE + 3600.0
	var origin := Vector2.ONE * (MapDims.HALF + 1800.0)
	# Touch only each stamp's footprint, rather than testing every mountain at every pixel.
	for massif: Dictionary in massifs:
		var center: Vector2 = massif.center
		var radius: float = massif.radius
		var angle: float = massif.angle
		var amplitude: float = massif.height
		var data: PackedFloat32Array = massif.data
		var lo := Vector2i(((center - Vector2.ONE * radius + origin) / span * 512.0).floor()).clamp(Vector2i.ZERO, Vector2i(511, 511))
		var hi := Vector2i(((center + Vector2.ONE * radius + origin) / span * 512.0).ceil()).clamp(Vector2i.ZERO, Vector2i(511, 511))
		for z in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var p := (Vector2(x, z) + Vector2.ONE * 0.5) / 512.0 * span - origin
				var q := ((p - center) / radius).rotated(angle)
				if q.length_squared() >= 1.0:
					continue
				var uv := (q * 0.5 + Vector2.ONE * 0.5) * 511.0
				var sx := int(uv.x)
				var sz := int(uv.y)
				var h := lerpf(lerpf(data[sz * 512 + sx], data[sz * 512 + sx + 1], uv.x - sx),
					lerpf(data[(sz + 1) * 512 + sx], data[(sz + 1) * 512 + sx + 1], uv.x - sx), uv.y - sz) * amplitude
				values[z * 512 + x] += h * h * h * h
	for z in 512:
		for x in 512:
			var h := clampf((pow(values[z * 512 + x], 0.25) + (noise.get_noise_2d(x, z) * 0.5 + 0.5) * 18.0) / 440.0, 0.0, 1.0)
			# Invert the shader's elevation curve to preserve the surveyed ridge profiles.
			var curved := pow(h, 1.0 / 2.2)
			values[z * 512 + x] = 0.18 + 0.70 * (0.5 - sin(asin(1.0 - 2.0 * curved) / 3.0))
	var img := Image.create_from_data(512, 512, false, Image.FORMAT_RF, values.to_byte_array())
	var catchment: Image = img.duplicate()
	catchment.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	var elevations := catchment.get_data().to_float32_array()
	for i in elevations.size():
		elevations[i] = pow(smoothstep(0.18, 0.88, elevations[i]), 2.2) * 440.0
	return _with_drainage(values, elevations)


## Lowland country round a level field (see backdrop() in BACKDROP_HEIGHT): low
## swells past the boundary, a belt of hills behind them, a ridge against the sky,
## each layer taller and broader than the one in front, as a lowland horizon is
## built. The heights (metres / LOWLAND_SPAN) are baked here once, so the ground's
## shader reads one texel for them as it does for the mountains.
static func lowland_image(seed_value: int) -> Image:
	var layers: Array[FastNoiseLite] = []
	for i in 4:
		var noise := FastNoiseLite.new()
		noise.seed = seed_value + 2311 + i * 97
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.frequency = [1.0 / 260.0, 1.0 / 620.0, 1.0 / 900.0, 1.0 / 1500.0][i]
		layers.append(noise)
	# A second octave on the ridge so its crest line breaks into tops and saddles.
	layers[2].fractal_type = FastNoiseLite.FRACTAL_FBM
	layers[2].fractal_octaves = 3
	var span := MapDims.SIZE + 3600.0
	var elevations := PackedFloat32Array()
	elevations.resize(256 * 256)
	for z in 256:
		for x in 256:
			var p := (Vector2(x, z) + Vector2.ONE * 0.5) / 256.0 * span - Vector2.ONE * (MapDims.HALF + 1800.0)
			var edge := maxf(absf(p.x), absf(p.y)) - MapDims.HALF
			if edge <= 0.0:
				continue
			var rise := smoothstep(-0.4, 0.5, layers[3].get_noise_2d(p.x, p.y))
			var swell := (layers[0].get_noise_2d(p.x, p.y) * 0.5 + 0.5) * 9.0 * smoothstep(20.0, 260.0, edge)
			var hills := smoothstep(-0.4, 0.75, layers[1].get_noise_2d(p.x, p.y)) * 48.0 * lerpf(0.7, 1.3, rise) * smoothstep(120.0, 650.0, edge)
			var crest := 1.0 - absf(layers[2].get_noise_2d(p.x, p.y))
			var ridge := crest * crest * lerpf(50.0, 115.0, rise) * smoothstep(550.0, 1150.0, edge)
			elevations[z * 256 + x] = swell + hills + ridge
	var fine := Image.create_from_data(256, 256, false, Image.FORMAT_RF, elevations.to_byte_array())
	fine.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	var values := fine.get_data().to_float32_array()
	for i in values.size():
		values[i] /= LOWLAND_SPAN
	return _with_drainage(values, elevations)


## How tall the lowland's heights can run (m): its texels hold height / this.
const LOWLAND_SPAN := 200.0


## The scenery's map: heights (0..1) in red, and in green how much water drains
## through each place (from `elevations`, 256 x 256 metres), so the woods can climb its gullies.
static func _with_drainage(values: PackedFloat32Array, elevations: PackedFloat32Array) -> Image:
	var drainage := Landform.bake_drainage(elevations, 256, 4.0)
	var catchment := Image.create_from_data(256, 256, false, Image.FORMAT_RF, drainage.to_byte_array())
	catchment.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	drainage = catchment.get_data().to_float32_array()
	var packed := PackedFloat32Array()
	packed.resize(values.size() * 2)
	for i in values.size():
		packed[i * 2] = values[i]
		packed[i * 2 + 1] = drainage[i]
	var img := Image.create_from_data(512, 512, false, Image.FORMAT_RGF, packed.to_byte_array())
	img.generate_mipmaps()
	return img


## 0..1 biome value at a world position (same data the ground shader uses).
func biome_at(p: Vector3) -> float:
	return biome_of(biome_img, p)


## These lookups are static and take what they read, so that Grass can place a
## chunk's plants on a worker thread from its own copies (Grass.ChunkJob) while
## the main thread asks the same of the live ones. Lines two threads run at once
## keep to typed values and never divide whole numbers (AGENTS.md, Worker threads).
static func biome_of(img: Image, p: Vector3) -> float:
	return img.get_pixel(posmod(floori(p.x + MapDims.BIOME * 0.5), img.get_width()), posmod(floori(p.z + MapDims.BIOME * 0.5), img.get_height())).r


func grass_amount(p: Vector3) -> float:
	return grass_amount_of(world.terrain.landform, world.terrain.slopes, biome_img, p)


static func grass_amount_of(landform: Landform, slopes: PackedFloat32Array, biome: Image, p: Vector3) -> float:
	var habitat := 1.0
	if landform.peak > 1.0:
		var height := landform.height(p)
		var peak := landform.peak
		habitat *= 1.0 - smoothstep(peak * 0.36, peak * 0.52, height)
		# (TerrainMap.slope_at)
		var slope := 0.0
		if not slopes.is_empty():
			slope = slopes[clampi(floori(p.z + TerrainMap.H), 0, TerrainMap.N - 1) * TerrainMap.N + clampi(floori(p.x + TerrainMap.H), 0, TerrainMap.N - 1)]
		habitat *= 1.0 - smoothstep(0.25, 0.5, slope)
	return (1.0 - smoothstep(0.62, 0.74, biome_of(biome, p))) * habitat


## The ground shader's meadow_moisture() on the CPU, for the grass clumps: 0 a
## dry crest, 1 a damp hollow or river bank. Before the surface is baked, 0.5.
func meadow_moisture(p: Vector3) -> float:
	return moisture_of(_surface_img, _detail_img, world.terrain.landform, _habitat, p)


static func moisture_of(surface: Image, detail: Image, landform: Landform, toward: Vector3, p: Vector3) -> float:
	if surface == null or detail == null:
		return 0.5
	var size := surface.get_width()
	var s := _bilinear(surface, (p.x + MapDims.HALF) / MapDims.SIZE * size - 0.5, (p.z + MapDims.HALF) / MapDims.SIZE * size - 0.5, false)
	var hollow := clampf((s.g - 0.5) * 5.0, -1.0, 1.0)
	var damp := smoothstep(0.04, 0.5, s.a)
	var gx := (landform.height(p + Vector3.RIGHT) - landform.height(p - Vector3.RIGHT)) * 0.5
	var gz := (landform.height(p + Vector3.BACK) - landform.height(p - Vector3.BACK)) * 0.5
	var normal := Vector3(-gx, 1.0, -gz).normalized()
	var toward_sun := Vector2(toward.x, toward.z)
	var sunward := Vector2(normal.x, normal.z).dot(toward_sun / maxf(toward_sun.length(), 0.001))
	var warp := Vector2(_detail_of(detail, p.x / 5000.0, p.z / 5000.0), _detail_of(detail, p.x / 5000.0 + 0.43, p.z / 5000.0 + 0.43))
	var q := Vector2(p.x, p.z) + (warp - Vector2(0.5, 0.5)) * 260.0
	var soil := _detail_of(detail, q.x / 1900.0 + 0.27, q.y / 1900.0 + 0.27) * 0.65 + _detail_of(detail, q.x / 560.0 + 0.61, q.y / 560.0 + 0.61) * 0.35
	var thin := smoothstep(10.0, 55.0, landform.height(p)) * 0.35
	return clampf(0.62 + hollow * 0.32 + damp * 0.42 - sunward * 1.5 - Vector2(gx, gz).length() * 0.2 + (soil - 0.5) * 1.3 - thin, 0.0, 1.0)


## The shader's repeating detail noise at a UV, filtered as a texture is.
static func _detail_of(img: Image, u: float, v: float) -> float:
	var w := img.get_width()
	return _bilinear(img, u * w - 0.5, v * w - 0.5, true).r


static func _bilinear(img: Image, x: float, y: float, wrap: bool) -> Color:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := floori(x)
	var y0 := floori(y)
	var fx := x - x0
	var fy := y - y0
	var x1 := x0 + 1
	var y1 := y0 + 1
	if wrap:
		x0 = posmod(x0, w)
		x1 = posmod(x1, w)
		y0 = posmod(y0, h)
		y1 = posmod(y1, h)
	else:
		x0 = clampi(x0, 0, w - 1)
		x1 = clampi(x1, 0, w - 1)
		y0 = clampi(y0, 0, h - 1)
		y1 = clampi(y1, 0, h - 1)
	return img.get_pixel(x0, y0).lerp(img.get_pixel(x1, y0), fx).lerp(img.get_pixel(x0, y1).lerp(img.get_pixel(x1, y1), fx), fy)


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
		_photo_sky.set_shader_parameter("panorama", PANORAMA)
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
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = with_photo(SKY_SHADER)
	_sky_shader = sh
	sky_mat.shader = sh
	sky_mat.set_shader_parameter("zenith", _d.zenith)
	sky_mat.set_shader_parameter("horizon", _d.horizon)
	sky_mat.set_shader_parameter("far_side", by_mood(EARTH_SHADOW, 0.0))
	sky_mat.set_shader_parameter("ground_col", Color(0.24, 0.23, 0.2))
	sky_mat.set_shader_parameter("night_cloud", Color(0.06, 0.06, 0.06).linear_to_srgb())
	sky_mat.set_shader_parameter("sun_col", _d.sun)
	sky_mat.set_shader_parameter("cloud_cover", by_mood(CLOUDINESS, 0.55))
	sky_mat.set_shader_parameter("stars", by_mood(STARS, 0.0))
	sky_mat.set_shader_parameter("dark_cloud", by_mood(DARK_CLOUD, 0.0))
	sky_mat.set_shader_parameter("sun_disc", by_mood(SUN_DISC, 1.0))
	sky_mat.set_shader_parameter("sun_glow", by_mood(SUN_GLOW, 1.0))
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	_apply_sky()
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
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = _d.fog
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = FOG_SCATTER_K
	env.fog_density = float(_d.fog_d) * HAZE_STRENGTH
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
	we = WorldEnvironment.new()
	we.environment = env
	cam_attr = CameraAttributesPractical.new()
	we.camera_attributes = cam_attr
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-float(_d.elev), float(_d.azim), 0)
	sun.light_color = _d.sun
	sun.light_energy = float(_d.energy)
	sun.light_angular_distance = float(_d.soft)
	sun.light_specular = _sun_specular()
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 800.0
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.light_volumetric_fog_energy = 0.8
	add_child(sun)
	# cool fill from the opposite side so silhouettes read against the ground
	rim = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-25.0, float(_d.azim) + 180.0, 0)
	rim.light_color = Color(0.6, 0.72, 0.95)
	rim.light_energy = 0.12 if mood in ["overcast", "snow"] else 0.28
	rim.shadow_enabled = false
	rim.light_specular = 0.3
	rim.light_volumetric_fog_energy = 0.0
	add_child(rim)
	if _phys_on:
		PhysicalSky.set_sun(_phys_sky, sun)
	_apply_vclouds()


var trench_net: TrenchNet
var _blank_mask: ImageTexture


## Every shader that draws the ground surface skips the trench holes.
func set_trench_mask(t: Texture2D) -> void:
	for m in [ground_mat, road_mat]:
		if m:
			Mats.set_shared(m, &"trench_mask", t)
	Mats.set_ground_maps(null, t)
	if grass:
		grass.set_trench_mask(t)


var deform_tex: Texture2DArray
var _deform_tiles: TerrainTexture
var _deform_t := 0.0
var _surface_baked := false
var _scenery_bake: SubViewport
var _scenery_material: ShaderMaterial
var _terrain_probe: ReflectionProbe
var GROUND_HALF := MapDims.HALF + 8.0
var GROUND_CHUNKS := ceili(GROUND_HALF * 2.0 / 64.0)
const GROUND_LOD := 170.0  # beyond this from the camera a chunk is drawn on a coarser grid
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


static func terrain_materials() -> Array[Texture2DArray]:
	if _material_arrays.is_empty():
		# One sampler per channel set leaves room for water and deformation on WebGL 2.
		for suffix: String in MATERIAL_SETS:
			var images: Array[Image] = []
			for path: String in material_paths(suffix):
				var texture: Texture2D = load(path)
				var image := texture.get_image()
				if image.get_format() != Image.FORMAT_RGBA8:
					image.convert(Image.FORMAT_RGBA8)  # (the town's gravel, a photograph without height)
				images.append(image)
			var array := Texture2DArray.new()
			var error := array.create_from_images(images)
			assert(error == OK, "Terrain material layers must share size, format and mipmaps")
			_material_arrays.append(array)
	return _material_arrays


const MATERIAL_SETS: Array[String] = ["color_height", "surface"]


## The files one of terrain_materials' two sets is read from, a layer each in
## the shader's order. (Twenty-six files between them, most of a second and a
## half of the first battle's loading: World.view_assets has them read while
## the menu is up.)
static func material_paths(suffix: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for name: String in TERRAIN_MATERIALS:
		paths.append("res://assets/terrain/%s_%s.png" % [name, suffix])
	paths.append("res://assets/town/gravelly_sand_color.jpg" if suffix == "color_height" else "res://assets/town/gravelly_sand_surface.png")
	for name: String in MEADOW_MATERIALS + DETAIL_MATERIALS:
		paths.append("res://assets/terrain/%s_%s.png" % [name, suffix])
	for name: String in TRACK_MATERIALS:
		paths.append("res://assets/town/%s_%s.png" % [name, suffix])
	return paths


const GROUND_FLAGS := CloudShadow.OWN_LIGHT | CloudShadow.PROBES


## The ground's and the roads' shaders as CloudShadow.make is given them (and
## ShaderBudget's test).
static func ground_source() -> String:
	return MapDims.shader(GROUND_SHADER.replace("// BACKDROP_HEIGHT", BACKDROP_HEIGHT).replace("// RAIN_DROPS", Mats.RAIN_DROPS + WetLights.GLSL))


static func road_source() -> String:
	return Mats.code(MapDims.shader(ROAD_SHADER.replace("// STREET_SURFACE", Mats.ASPHALT_SHADER).replace("// RAIN_DROPS", Mats.RAIN_DROPS + WetLights.GLSL + WetLights.MIRROR_GLSL)))


func _build_ground() -> void:
	_blank_mask = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_R8))
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = CloudShadow.make(ground_source(), GROUND_FLAGS)
	ground_mat.set_shader_parameter("vertex_lit", ProjectSettings.get_setting_with_override("rendering/shading/overrides/force_vertex_shading"))
	ground_mat.set_shader_parameter("biome_tex", biome_tex)
	ground_mat.set_shader_parameter("detail_tex", detail_tex)
	ground_mat.set_shader_parameter("backdrop_tex", backdrop_tex)
	var materials := terrain_materials()
	ground_mat.set_shader_parameter("material_colors", materials[0])
	ground_mat.set_shader_parameter("material_surfaces", materials[1])
	ground_mat.set_shader_parameter("meadow_grass", preload("res://assets/town/leafy_grass_color.jpg"))
	ground_mat.set_shader_parameter("sun_tint", _d.sun)
	ground_mat.set_shader_parameter("air_color", air_tint())
	ground_mat.set_shader_parameter("wet", 1.0 if soaked() else 0.0)
	ground_mat.set_shader_parameter("trench_mask", _blank_mask)
	add_child(_ground_ring(GROUND_HALF, MapDims.HALF + 1800.0))
	# the battlefield itself: chunks of fine grid (culled one by one), all
	# sharing one mesh; the shader lifts or sinks each vertex to the ground height
	if world.terrain and world.terrain.deform_img:
		_deform_tiles = TerrainTexture.new(world.terrain.deform_img)
	else:
		_deform_tiles = TerrainTexture.new(Image.create(TerrainTexture.TILE, TerrainTexture.TILE, false, Image.FORMAT_RH))
	deform_tex = _deform_tiles.texture
	ground_mat.set_shader_parameter("deform_tex", deform_tex)
	Mats.set_ground_maps(deform_tex, null)
	var step := 0.5 if int(Settings.get_v("lod")) >= 1 else 1.0
	var cs := GROUND_HALF * 2.0 / GROUND_CHUNKS
	var cm := _grid_mesh(cs, step)
	# far off, a chunk is drawn on a 2 m grid (the craters there are specks)
	var far_step := maxf(step, 4.0)
	var cm_far := _grid_mesh(cs, far_step)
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
	for cx in GROUND_CHUNKS:
		for cz in GROUND_CHUNKS:
			var center := Vector3(-GROUND_HALF + (cx + 0.5) * cs, 0, -GROUND_HALF + (cz + 0.5) * cs)
			var bounds := _ground_chunk_bounds(center, cs)
			var block_name := "GroundBlock_%d_%d" % [cx / GROUND_GROUP, cz / GROUND_GROUP]
			for far in [false, true]:
				var mi := MeshInstance3D.new()
				mi.mesh = cm_far if far else cm
				mi.material_override = ground_mat
				mi.layers = 5 | Res.GROUND_DECAL_LAYER
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mi.position = center
				mi.set_meta(&"ground_size", Vector2(cs, cs))
				mi.custom_aabb = bounds
				if far:
					mi.visibility_range_begin = GROUND_LOD
				else:
					mi.visibility_range_end = GROUND_LOD
				mi.visibility_parent = NodePath("../" + block_name)
				add_child(mi)
	trench_net = TrenchNet.new(world)
	add_child(trench_net)
	road_mat = ShaderMaterial.new()
	road_mat.shader = CloudShadow.make(road_source(), CloudShadow.PROBES)
	road_mat.set_shader_parameter("detail_tex", detail_tex)
	road_mat.set_shader_parameter("paving_noise", preload("res://assets/town/aerial_asphalt_01_color.jpg"))
	road_mat.set_shader_parameter("street_detail", preload("res://assets/town/road_damaged_clean_color.jpg"))
	road_mat.set_shader_parameter("street_noise", Mats.noise_tex())
	road_mat.set_shader_parameter("paving_surface", preload("res://assets/town/road_damaged_clean_surface.png"))
	# see-through (its edges fade into the verges), so it draws with the smoke
	# and fire: before them, or it paints over every blast on a road
	road_mat.render_priority = -1
	road_mat.set_shader_parameter("trench_mask", _blank_mask)
	road_mat.set_shader_parameter("deform_tex", deform_tex)
	road_mat.set_shader_parameter("wet", 1.0 if soaked() else 0.0)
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


# --- rain: streaks around the camera, splashes, lightning and thunder ---------

var _rain: GeometryInstance3D  # (GPU or CPU particles: see Vfx.part)
var _splash: GeometryInstance3D
var _rain_snd: AudioStreamPlayer
var lightning: Lightning
var _bolt_t := 12.0
var _flashing := false


func _setup_rain() -> void:
	var want := is_rain(mood) and world.has_view
	if not want:
		if _rain:
			_rain.queue_free()
			_splash.queue_free()
			_rain = null
			_splash = null
		if _rain_snd:
			_rain_snd.queue_free()
			_rain_snd = null
		if lightning:
			lightning.queue_free()
			lightning = null
			_flash_light(0.0)
		return
	if _rain:
		return
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(55, 1, 55)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 2.0
	pm.initial_velocity_min = 26.0
	pm.initial_velocity_max = 32.0
	pm.gravity = Vector3.ZERO
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	var rain := GPUParticles3D.new()
	rain.amount = int(4500 * Settings.fx_mult())
	rain.lifetime = 1.6
	rain.preprocess = 1.6
	rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.65)
	rain.draw_pass_1 = q
	var rm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RAIN_SHADER
	rm.shader = sh
	rain.material_override = rm
	rain.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	rain.local_coords = false
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.visibility_aabb = AABB(Vector3(-70, -60, -70), Vector3(140, 80, 140))
	if Vfx.gl:
		rain.amount = int(rain.amount * 0.35)  # (CPU particles in the browser: see Vfx.part)
	_rain = Vfx.part(rain)
	add_child(_rain)
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(40, 0.02, 40)
	sp.direction = Vector3.UP
	sp.spread = 40.0
	sp.initial_velocity_min = 0.6
	sp.initial_velocity_max = 1.4
	sp.gravity = Vector3(0, -9.8, 0)
	sp.scale_min = 0.6
	sp.scale_max = 1.2
	var splash := GPUParticles3D.new()
	splash.amount = int(2500 * Settings.fx_mult())
	splash.lifetime = 0.25
	splash.process_material = sp
	var sq := QuadMesh.new()
	sq.size = Vector2(0.08, 0.08)
	splash.draw_pass_1 = sq
	var smat := ShaderMaterial.new()
	var splash_shader := Shader.new()
	splash_shader.code = MapDims.shader(SPLASH_SHADER)
	smat.shader = splash_shader
	smat.set_shader_parameter("deform_tex", deform_tex)
	smat.set_shader_parameter("water_level", WaterMap.LEVEL)
	splash.material_override = smat
	splash.local_coords = false
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splash.visibility_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 517, 100))
	if Vfx.gl:
		splash.amount = int(splash.amount * 0.35)
	_splash = Vfx.part(splash)
	add_child(_splash)
	if Sfx.enabled:
		_rain_snd = Sfx.make_ambience("rain", -11.0)
		add_child(_rain_snd)
	lightning = Lightning.new(world)
	add_child(lightning)
	if OS.has_environment("FL_LIGHTNING_EVERY"):
		_bolt_t = float(OS.get_environment("FL_LIGHTNING_EVERY"))


func _rain_tick(dt: float) -> void:
	var f := world.cam.focus_pos
	_rain.global_position = world.cam.cam.global_position + Vector3(0, 15, 0)
	_splash.global_position = Vector3(f.x, 0, f.z)
	# Individual splash vertices find the ground; distant droplets are subpixel.
	var nearby := world.cam.cam.global_position.distance_to(Vector3(f.x, world.ground_y(f), f.z)) < 140.0
	Vfx.set_emitting(_splash, nearby)
	_splash.visible = nearby
	# lightning every half a minute or so (FL_LIGHTNING_EVERY=S for a look at it)
	_bolt_t -= dt
	if _bolt_t <= 0.0:
		var every := float(OS.get_environment("FL_LIGHTNING_EVERY")) if OS.has_environment("FL_LIGHTNING_EVERY") else 0.0
		_bolt_t = every if every > 0.0 else randf_range(14.0, 38.0)
		lightning.haze = env.fog_density * 0.6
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


const RAIN_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// By day the falling rain is lit by the whole grey sky alike: a constant pale
// grey. After dark there's no sky to light it, and a drop shows only where a
// lamp, a headlight or a fire is behind or beside it: the glass bead throws
// the light on forward, so the rain sparkles in the beams and round the
// lamps and is invisible in between (window_glow: how dark it is).
global uniform float window_glow;
varying float thin;
void vertex() {
	// never narrower than a pixel and a half: a thinner streak falls between
	// pixels and sparkles on and off, so a far one widens and fades instead
	float d = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	float pixel = 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float w = max(1.0, 1.5 * pixel / 0.025);
	VERTEX.x *= w;
	thin = 1.0 / w;
}
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float a = (1.0 - x) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.6, UV.y);
	// A drop falling right past the lens would fill a column of the screen for a
	// frame: the eye never catches those, so streaks fade out within a few metres.
	a *= smoothstep(2.0, 6.0, -VERTEX.z) * thin;
	float day = 1.0 - clamp(window_glow, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	EMISSION = vec3(0.7, 0.75, 0.82) * 0.9 * day;
	ALPHA = a * mix(0.3, 0.18, day);
}
void light() {
	// (the drop as a lens: a little light all round, far more thrown on
	// toward an eye that looks into the light through it; kept as the
	// surface's own glint, so the sky's ambient doesn't grey it)
	float behind = max(dot(LIGHT, -VIEW), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (0.04 + 1.6 * pow(behind, 6.0)) * (1.0 - clamp(1.0 - window_glow, 0.0, 1.0) * 0.9);
}
"""


const SPLASH_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
uniform float water_level = -0.45;
global uniform float window_glow;  // (how dark it is: as the falling rain's, the splashes show only where lit)
// TERRAIN_TEXTURE_HELPER
varying float visibility;
void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float height = terrain_height(deform_tex, (center.xz + __MAP_HALF__) / __MAP_SIZE__);
	center.y += max(water_level, height) + 0.05;
	// (and none right at the lens, where a splash would be a blot)
	visibility = (1.0 - smoothstep(40.0, 120.0, distance(CAMERA_POSITION_WORLD, center))) * smoothstep(2.0, 5.0, distance(CAMERA_POSITION_WORLD, center))
		* (1.0 - step(__MAP_HALF__, max(abs(center.x), abs(center.z))));
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(center, 1.0));
	VERTEX *= scale;
}
void fragment() {
	// a crown of spray: a low, wide fan thrown up off the surface, thinning
	// toward its top, not a round blob
	vec2 c = UV * 2.0 - 1.0;
	float fan = (1.0 - smoothstep(0.0, 1.0, abs(c.x) / max(0.15, 1.0 - c.y * 0.4))) * smoothstep(-1.0, -0.2, -c.y) * (1.0 - smoothstep(0.2, 1.0, -c.y));
	float day = 1.0 - clamp(window_glow, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	// (by day's grey light a splash shows pale against the ground; once the
	// lamps are on it's dark enough that only the lit ones show at all)
	EMISSION = vec3(0.65, 0.72, 0.78) * day * (1.0 - smoothstep(0.25, 0.6, window_glow));
	ALPHA = fan * mix(0.35, 0.26, day) * visibility;
}
void light() {
	float behind = max(dot(LIGHT, -VIEW), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (0.05 + 1.2 * pow(behind, 4.0)) * (1.0 - clamp(1.0 - window_glow, 0.0, 1.0) * 0.9);
}
"""


# --- snow: flakes drifting down around the camera ------------------------------

var _snowfall: Snowfall


func _setup_snow() -> void:
	var want := mood == "snow" and world.has_view
	if not want:
		if _snowfall:
			_snowfall.queue_free()
			_snowfall = null
		return
	if _snowfall == null:
		_snowfall = Snowfall.new()
		add_child(_snowfall)


# --- illumination flares (Flares): drifting down, swinging under their chutes ----

static var _flare_canopy_mesh: ArrayMesh
static var _flare_cloth_shader: Shader
var _flare_glow_mat: ShaderMaterial
var _flare_line_mat: StandardMaterial3D
var _flare_views := {}  # flare id -> [root, hang, light, glow, trail, charge]
## Magnesium burns a hard, cold, bluish white, far whiter than fire; the light
## is the brightest thing on a night battlefield.
const FLARE_COLOR := Color(0.80, 0.88, 1.0)
## Energy at the charge, falling off with the square of the distance as real
## light does (measured, flare 47 m up: the ground under it about eight times
## the moonlit ground's brightness, a third of that 50 m out, the dark again
## past 100 m). Low, near the end of its burn, it glares and the shadows run long.
const FLARE_ENERGY := 3000.0
const FLARE_DECAY := 2.0
const FLARE_RANGE := 160.0
## (its light in the volumetric fog: the falloff makes it fierce close to the
## charge, a halo round it, and faint shafts further off)
const FLARE_FOG := 0.03
## Its light on its own smoke, where the smoke leaves the charge (linear), and
## how far from the charge that has halved: the smoke beside it blazes white,
## ten metres up the column it is a dim grey lit from below.
const FLARE_SMOKE_LIGHT := Vector3(6.0, 6.3, 6.8)
const FLARE_SMOKE_HALF := 1.6
## How bright the canopy's underside is in the charge's light (its own light
## is kept off it: four metres from 3000 it would burn to a flat white disc).
const FLARE_CLOTH_GLOW := 1.5


## Each flare in the air (world.flares, the same on every player's machine)
## drawn where it is now: the chute, the shroud lines and the burning charge
## swinging under them, its light (with a shadow, for the nearest, so the
## shadows of everything below swing and stretch as it goes), the white glare
## round it, and the smoke it trails.
func _flares_tick() -> void:
	world.flares.tick()
	if _debug_flares_hide:
		return  # (FL_DEBUG_FLARES_HIDE: the same battle with no flare drawn, for before/after renders)
	if _debug_flares and fmod(world.time, 0.5) < 0.034 and not world.flares.list.is_empty():
		_debug_flare_samples()
	var live := {}
	for f in world.flares.list:
		var id := int(f.id)
		var age := world.time - float(f.t0)
		if age < 0.0:
			continue
		live[id] = true
		var v: Array = _flare_views.get(id, [])
		if v.is_empty():
			v = _make_flare()
			_flare_views[id] = v
		var ph := float(f.ph)
		var life := float(f.life)
		var root: Node3D = v[0]
		var hang: Node3D = v[1]
		var b := Flares.brightness(age, life)
		var at := Flares.chute_at(f.p, age, ph)
		# (it comes down to the ground in the end, burnt out, the chute over it)
		at.y = maxf(at.y, world.ground_y(at) + (float(Defs.FLARE.line) + 0.3 if b > 0.0 else 0.3))
		root.position = at
		# the canopy, the lines and the charge swing together about the chute
		var down := Flares.swing(age, ph).normalized()
		hang.quaternion = Quaternion(Vector3.DOWN, down)
		# a magnesium flare flickers fast and unevenly as it burns
		var flick := 0.86 + 0.06 * sin(age * 23.0 + ph) + 0.05 * sin(age * 37.3 + ph * 3.0) + 0.04 * sin(age * 61.7)
		var l: OmniLight3D = v[2]
		l.light_energy = FLARE_ENERGY * b * flick
		l.visible = b > 0.0
		var glow: MeshInstance3D = v[3]
		glow.visible = b > 0.0
		glow.scale = Vector3.ONE * (2.4 + 0.25 * sin(age * 31.0)) * b
		var charge: MeshInstance3D = v[5]
		charge.visible = b > 0.0
		Mats.set_inst(v[6], &"glow", snappedf(FLARE_CLOTH_GLOW * b * (0.85 + 0.15 * flick), 0.02))
		# the smoke is lit from where the charge burns now (in the browser's
		# renderer a value is a material, so only every half metre there)
		var smoke: GeometryInstance3D = v[7]
		if is_instance_valid(smoke):
			var c := charge.global_position
			if Mats.per_material:
				c = c.snapped(Vector3.ONE * 0.5)
			Mats.set_inst(smoke, &"local_at", Vector4(c.x, c.y, c.z, FLARE_SMOKE_HALF))
			Mats.set_inst(smoke, &"local_light", FLARE_SMOKE_LIGHT * snappedf(b, 0.05))
		if age >= life and is_instance_valid(v[4]):
			for emitter: GeometryInstance3D in (v[4] as Node3D).get_children():
				Vfx.set_emitting(emitter, false)
	for id in _flare_views.keys():
		if not live.has(id):
			(_flare_views[id][0] as Node3D).queue_free()
			_flare_views.erase(id)


var _debug_flares := OS.has_environment("FL_DEBUG_FLARES")
var _debug_flares_hide := OS.has_environment("FL_DEBUG_FLARES_HIDE")


## FL_DEBUG_FLARES: where on the screen the ground lies 0, 25, 50, 100 and 200 m
## from the point under the first flare (on the far side of it from the camera, so
## all of them are in view), to measure its
## light's falloff in a render.
func _debug_flare_samples() -> void:
	var f: Dictionary = world.flares.list[0]
	var age := world.time - float(f.t0)
	var c := Flares.charge_at(f.p, age, float(f.ph))
	var cam := world.cam.cam
	var away := Vector3(c.x - cam.global_position.x, 0.0, c.z - cam.global_position.z).normalized()
	var sw := Flares.swing(age, float(f.ph))
	var line := "FLARESAMPLE t=%.2f age=%.1f/%.1f height=%.1f swing=(%.2f, %.2f) at=(%.0f, %.0f)" % [world.time, age, float(f.life), c.y - world.ground_y(c), sw.x, sw.z, c.x, c.z]
	for d: float in [0.0, 25.0, 50.0, 100.0, 200.0]:
		var q := Vector3(c.x, 0.0, c.z) + away * d
		q.y = world.ground_y(q)
		var sp := cam.unproject_position(q)
		line += " d%d=(%d,%d)%s" % [int(d), int(sp.x), int(sp.y), "" if cam.is_position_in_frustum(q) else "!"]
	print(line)


func _make_flare() -> Array:
	var line_l := float(Defs.FLARE.line)
	var root := Node3D.new()
	add_child(root)
	var hang := Node3D.new()
	root.add_child(hang)
	var chute := MeshInstance3D.new()
	chute.mesh = _flare_canopy()
	if _flare_cloth_shader == null:
		_flare_cloth_shader = Shader.new()
		_flare_cloth_shader.code = Mats.code(FLARE_CLOTH_SHADER)
	var cloth := ShaderMaterial.new()
	cloth.shader = _flare_cloth_shader
	chute.material_override = cloth
	Mats.set_inst(chute, &"glow", 0.0)
	chute.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # (its own light is under it)
	hang.add_child(chute)
	# shroud lines from the canopy's rim down to the charge
	var end := Vector3(0, -line_l, 0)
	if _flare_line_mat == null:
		# (a lit grey, a little thicker than real cord: one a pixel thin
		# flickers to dashes as it swings)
		_flare_line_mat = StandardMaterial3D.new()
		_flare_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flare_line_mat.albedo_color = Color(0.42, 0.42, 0.4)
	for i in 8:
		var a := i * TAU / 8.0
		var seam := pow(absf(sin(a * 6.0)), 2.0)
		var radius := 0.9 * (1.0 - 0.035 * seam)
		var rim := Vector3(cos(a) * radius, 0.045 * seam, sin(a) * radius)
		var seg := end - rim
		var line := Res.mi(hang, Res.cyl(0.009, 0.009, seg.length(), 4), _flare_line_mat, rim + seg * 0.5)
		line.quaternion = Quaternion(Vector3.UP, seg.normalized())
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var charge := Res.mi(hang, Res.cyl(0.045, 0.045, 0.22, 8), Res.mat(Color(1.0, 0.98, 0.95), 0.5, 12.0, true), end)
	charge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := OmniLight3D.new()
	l.light_color = FLARE_COLOR
	l.omni_range = FLARE_RANGE
	l.omni_attenuation = FLARE_DECAY
	l.light_energy = 0.0
	l.light_size = 0.15
	l.light_specular = 0.6
	# the nearest two cast shadows if shadows are on at all ("Shadows from fire
	# and flares" may lend more): what makes a flare is its shadows moving
	l.shadow_enabled = _flare_views.size() < 2 and int(Settings.get_v("shadows")) >= 1 and not OS.has_feature("web")
	l.shadow_bias = 0.06
	l.shadow_normal_bias = 1.2
	l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	# lights the air round it in the volumetric fog (AirLayers): a halo, and
	# shafts where the trees and houses stand in its way
	l.light_volumetric_fog_energy = FLARE_FOG
	l.add_to_group(LIGHT_GROUP)
	l.position = end + Vector3(0, -0.3, 0)  # (just under the charge: its own lines and can don't shadow everything)
	hang.add_child(l)
	var glow := MeshInstance3D.new()
	if world.fx and world.fx.vfx:
		glow.mesh = world.fx.vfx.quad
		if _flare_glow_mat == null:
			_flare_glow_mat = world.fx.vfx.flash_mat.duplicate()
			_flare_glow_mat.set_shader_parameter("col", Color(0.9, 0.93, 1.0))
			_flare_glow_mat.set_shader_parameter("intensity", 9.0)
		glow.material_override = _flare_glow_mat
	else:
		glow.mesh = QuadMesh.new()
	Mats.set_inst(glow, &"rays", 0.6)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = end
	hang.add_child(glow)
	var tr: Node3D = null
	var smoke: GeometryInstance3D = null
	if world.fx and world.fx.vfx:
		tr = world.fx.vfx.make_flare_trail()
		tr.position = end
		hang.add_child(tr)
		smoke = tr.get_child(0) as GeometryInstance3D
	return [root, hang, l, glow, tr, charge, chute, smoke]


## The canopy's cloth, lit by the charge hanging under it (glow, set as it
## burns): seen from below, the inside of the dome bright, brightest at the
## crown straight over the charge, the gores' seams drawn as darker lines;
## from above or the side, the light coming through the nylon, dimmer. (It
## takes no light from the scene: four metres from the charge's 3000 it would
## burn to a flat white disc.)
const FLARE_CLOTH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
instance uniform float glow = 0.0;
uniform vec3 cloth : source_color = vec3(0.78, 0.77, 0.72);
void fragment() {
	float rim = UV.y;  // 0 at the crown, 1 at the hem
	// the twelve taped seams between the gores (where the mesh pulls the
	// cloth in), a line a few pixels wide at any distance; the hem's band
	float d = 1.0 - abs(sin(UV.x * 6.2831853 * 6.0));
	float seam = (1.0 - smoothstep(0.0, max(fwidth(d) * 1.5, 0.004), d)) * smoothstep(0.08, 0.25, rim);
	seam = max(seam, smoothstep(0.94, 0.97, rim));
	float inside = (1.0 - 0.5 * rim * rim) * (1.0 - 0.22 * seam);
	float through = 0.32 * (1.0 - 0.35 * rim) * (1.0 - 0.4 * seam);
	float lit = FRONT_FACING ? through : inside;
	ALBEDO = cloth * (glow * lit + 0.03);
}
"""


## A sewn canopy has a rounded crown and scalloped gores, open underneath.
## One shared mesh replaces a flattened sphere, including when seen from below.
static func _flare_canopy() -> ArrayMesh:
	if _flare_canopy_mesh:
		return _flare_canopy_mesh
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 8:
		for segment in 48:
			for corner in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var theta := float(ring + corner.x) / 8.0 * PI * 0.5
				var phi := float(segment + corner.y) / 48.0 * TAU
				var seam := pow(absf(sin(phi * 6.0)), 2.0)
				var radius := 0.9 * sin(theta) * (1.0 - 0.035 * seam)
				var y := 0.48 * cos(theta) + 0.045 * pow(sin(theta), 6.0) * seam
				var tint := 0.92 + 0.08 * seam
				surface.set_color(Color(tint, tint, tint))
				surface.set_uv(Vector2(phi / TAU, theta / (PI * 0.5)))
				surface.add_vertex(Vector3(cos(phi) * radius, y, sin(phi) * radius))
	surface.generate_normals()
	_flare_canopy_mesh = surface.commit()
	return _flare_canopy_mesh


## How much of the lamplight in windows shows in a mood: all of it at
## night, some at dusk and dawn, a little on a dark day, none in sunshine.
## How much of a sun's disc there is to see, by mood. Under a lid of cloud there
## is none, only a broad bright patch of sky round where it is, so the painted
## sky draws no disc there and the sunlight's mirror highlight goes too: a wet
## windscreen or a chrome bumper used to catch the disc as a white-hot spot that
## flared the lens across the frame. (The sunlight itself still lights.)
const SUN_DISC := {"overcast": 0.0, "rain": 0.0, "rain_dusk": 0.0, "rain_night": 0.0, "snow": 0.0, "hazy": 0.5}
## How much of the glow round the sun (or the moon) shows in the sky. Under
## the rain's lid by night none: the moon is lost behind it, and the cloud is
## one even dark grey-blue all round, not bright on the moon's side and black
## on the other (and the wet roads, mirroring the sky, showed the split as a
## bright film beside black puddles). At dusk a little of the sunset's side
## still shows through.
const SUN_GLOW := {"rain_night": 0.0, "rain_dusk": 0.5}
## The sunlight's mirror highlight with no disc to mirror: none. Even a tenth of
## it was still a white-hot spot on wet glass (the engine hardly widens a
## highlight for a broad light, and a near-mirror's peak runs to thousands);
## what a wet windscreen shows under cloud is the cloud, from the sky's reflection.
const DISC_SPECULAR := 0.0
## (Rain after dark lights them as the dry dusk and night do, a little sooner
## at dusk: the cloud has taken the last of the daylight.)
const LAMPLIGHT := {"night": 1.0, "rain_night": 1.0, "dusk": 0.55, "rain_dusk": 0.65, "dawn": 0.35, "rain": 0.18, "overcast": 0.12, "snow": 0.15}
## The painted sky's cloud, the volumetric haze's density, the colour
## grading's saturation and the stars, by mood (what
## isn't listed takes the default given where it's used).
const CLOUDINESS := {"overcast": 1.0, "rain": 1.0, "rain_dusk": 1.0, "rain_night": 1.0, "snow": 1.0, "day": 0.3}
const VOLUME_FOG := {"hazy": 0.003, "snow": 0.0022}
const SATURATION := {"golden": 1.05, "dusk": 1.1, "dawn": 1.05, "rain_dusk": 0.9, "rain_night": 0.92}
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


## A value kept per mood (table: mood -> value, `other` for the rest), as the
## light has it now: the mood's own, or a blend while time passes.
func by_mood(table: Dictionary, other: float) -> float:
	if weights.size() <= 1:
		return float(table.get(mood, other))
	var v := 0.0
	for m in weights:
		v += float(weights[m]) * float(table.get(m, other))
	return v


## Switches the lighting mood live (Settings > Time of day).
func apply_mood(m: String) -> void:
	if not MOODS.has(m):
		return
	mood = m
	_d = MOODS[m]
	weights = {m: 1.0}
	_clock_on = false  # (photo mode's, or the battle's own again: the clock's next step relights)
	_clock = {}
	RenderingServer.global_shader_parameter_set("window_glow", lamplight(mood))
	_surface_baked = false
	sky_mat.set_shader_parameter("zenith", _d.zenith)
	sky_mat.set_shader_parameter("horizon", _d.horizon)
	sky_mat.set_shader_parameter("far_side", by_mood(EARTH_SHADOW, 0.0))
	sky_mat.set_shader_parameter("sun_col", _d.sun)
	sky_mat.set_shader_parameter("cloud_cover", by_mood(CLOUDINESS, 0.55))
	sky_mat.set_shader_parameter("stars", by_mood(STARS, 0.0))
	sky_mat.set_shader_parameter("dark_cloud", by_mood(DARK_CLOUD, 0.0))
	sky_mat.set_shader_parameter("sun_disc", by_mood(SUN_DISC, 1.0))
	sky_mat.set_shader_parameter("sun_glow", by_mood(SUN_GLOW, 1.0))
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
	sun.rotation_degrees = Vector3(-float(_d.elev), float(_d.azim), 0)
	sun.light_color = _d.sun
	sun.light_energy = float(_d.energy)
	sun.light_specular = _sun_specular()
	if _phys_on:
		PhysicalSky.set_sun(_phys_sky, sun)
	rim.rotation_degrees = Vector3(-25.0, float(_d.azim) + 180.0, 0)
	rim.light_energy = 0.12 if mood in ["overcast", "snow"] else 0.28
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
	if cine:
		cine.reset_adaptation = true  # a new light: the eye starts afresh
	if light_probes:
		light_probes.relight()


func apply_settings() -> void:
	var s := Settings
	ground_mat.set_shader_parameter("terrain_detail", int(s.get_v("lod")) >= 1)
	CloudShadow.refresh()
	if light_probes:
		light_probes.apply_settings()
	if forest:
		forest.apply_settings()
	# the battle's own mood stands (the host's choice, or a mission's) until
	# the player changes the setting while it's on
	var want := String(s.get_v("mood"))
	if want != _mood_asked:
		_mood_asked = want
		if MOODS.has(want) and (want != mood or _clock_on):
			# the clock starts afresh from the mood picked, at its own hour
			_clock_start = want
			_clock_t0 = world.time if world else 0.0
			apply_mood(want)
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
	env.sdfgi_enabled = s.get_v("gi")
	env.volumetric_fog_enabled = s.get_v("vol_fog")
	env.glow_enabled = s.get_v("glow")
	var sh := int(s.get_v("shadows"))
	sun.shadow_enabled = sh > 0
	# Blending the cascades filters the shadow in two of them for every pixel in
	# the band where one hands over to the next, about 0.6 ms a frame at 1080p;
	# below Ultra that hand-over is a line instead of a fade.
	sun.directional_shadow_blend_splits = sh >= 3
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
	RenderingServer.directional_soft_shadow_filter_set_quality(
		[RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][sh])
	# the cascades' own splits; the adaptive fit (_fit_shadows) moves them next frame
	sun.directional_shadow_split_1 = 0.1
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.5
	_fit_far = -1.0
	if int(s.get_v("light_shadows")) > 0:
		# soft shadows from the lights' own size (PCSS), as good as the sun's
		RenderingServer.positional_soft_shadow_filter_set_quality(
			[RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][sh])
	_light_shadows_t = 0.0
	if _clock_on:
		_clock_step = -INF  # (Physical sky, say, may have changed: the next step relights all of it)
	elif _use_phys_sky() != _phys_on:
		_apply_sky()
	_apply_cinematic()
	_apply_ssgi()
	_apply_contact()
	RenderingServer.environment_set_volumetric_fog_volume_size(128 if sh >= 3 else 96, 96 if sh >= 3 else 64)
	post_layer.visible = s.get_v("post")
	cam_attr.dof_blur_far_enabled = s.get_v("dof")
	cam_attr.dof_blur_near_enabled = s.get_v("dof")
	cam_attr.dof_blur_amount = 0.06
	if grass:
		grass.apply_settings()
	if wildlife:
		wildlife.apply_settings()


# --- time passing (Settings > Lighting & Look > Time passes; the clock is TimeOfDay) ---

var _clock_on := false  # the light is the clock's: Time passes on, a mood on the clock, photo mode shut
var _clock_start := "golden"  # the mood the clock runs from ...
var _clock_t0 := 0.0  # ... since this battle time (0, or the moment the player picked another mood)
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
		for i in [1, 2, 0]:
			var a := _gpu_ms[i].duplicate()
			a.sort()
			if a.is_empty():
				a.append(0.0)
			out.append_array([a[a.size() >> 1], a[mini(a.size() - 1, int(a.size() * 0.95))], a[a.size() - 1], a.size()])
		print("TIME OF DAY gpu ms (median, p95, worst, frames): after a step %.2f %.2f %.2f (%d); after a re-bake %.2f %.2f %.2f (%d); the rest %.2f %.2f %.2f (%d)" % out)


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
	var phys := bool(Settings.get_v("phys_sky")) and not OS.has_feature("web")
	var mat: ShaderMaterial = sky_mat
	if photo >= 0.999:
		if _photo_sky == null:
			_photo_sky = ShaderMaterial.new()
			var shader := Shader.new()
			shader.code = PHOTO_SKY_SHADER
			_photo_sky.shader = shader
			_photo_sky.set_shader_parameter("panorama", PANORAMA)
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
	mat.set_shader_parameter("panorama", PANORAMA)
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
	m.set_shader_parameter("zenith", _d.zenith)
	m.set_shader_parameter("horizon", _d.horizon)
	m.set_shader_parameter("far_side", by_mood(EARTH_SHADOW, 0.0))
	m.set_shader_parameter("sun_col", (_d.sun as Color) * up if up < 1.0 else _d.sun)
	m.set_shader_parameter("cloud_cover", by_mood(CLOUDINESS, 0.55))
	m.set_shader_parameter("stars", by_mood(STARS, 0.0))
	m.set_shader_parameter("dark_cloud", by_mood(DARK_CLOUD, 0.0))
	m.set_shader_parameter("sun_disc", by_mood(SUN_DISC, 1.0))
	m.set_shader_parameter("sun_glow", by_mood(SUN_GLOW, 1.0))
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
	"night": [Vector3(0.94, 0.99, 1.1), Vector3(0.98, 1.0, 1.03)],
	# (wet dark: cold shade, and the sodium lamps' warmth left to the lamps)
	"rain_dusk": [Vector3(0.96, 0.99, 1.07), Vector3(1.02, 1.0, 0.97)],
	"rain_night": [Vector3(0.94, 0.99, 1.1), Vector3(0.99, 1.0, 1.02)],
}


## The split tone's shade (0) or light (1) for the mood, blended as the
## moods are while the clock runs.
func _tone(i: int) -> Vector3:
	var v := Vector3.ZERO
	for m in weights:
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
const EXPOSURE_LIFT := {"night": 1.0, "rain_night": 1.0, "snow": 1.05, "dusk": 1.2, "rain_dusk": 1.1}
const EXPOSURE_LIFT_ELSE := 1.25  # (the rest)


## The exposure the time of day and the player's brightness give.
func base_exposure() -> float:
	return float(_d.exposure) * by_mood(EXPOSURE_LIFT, EXPOSURE_LIFT_ELSE) * float(Settings.get_v("brightness"))


func _process(_dt: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_view_process(_dt)
	if _vc_on:
		_vclouds_step(_dt)
	if world:
		world.vp("atmosphere", _t0)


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
	if world.flares and (not world.flares.list.is_empty() or not _flare_views.is_empty()):
		_flares_tick()
	if _rain:
		_rain_tick(_dt / maxf(0.0001, Engine.time_scale) if Engine.time_scale > 0.001 else 0.016)
	if _snowfall:
		_snowfall.follow(world.cam.cam)
	_apply_haze(world.cam.dist)
	var real_dt := _dt / maxf(0.0001, Engine.time_scale) if Engine.time_scale > 0.001 else 0.016
	_rain_fx_tick(real_dt)
	_fit_shadows()
	_light_shadows_tick(real_dt)
	if window_lights:
		window_lights.tick(real_dt)
	_cine_tick(real_dt)
	_ssgi_tick()
	_contact_tick()
	if _cine_ab_on:
		_cine_ab(real_dt)
	if not Settings.get_v("dof"):
		return
	# gentle tilt-shift: keep the focus plane at the camera's target
	var d := world.cam.dist
	cam_attr.dof_blur_far_distance = d * 1.35
	cam_attr.dof_blur_far_transition = d * 0.9
	cam_attr.dof_blur_near_distance = d * 0.55
	cam_attr.dof_blur_near_transition = d * 0.3


# --- cinematic lighting -------------------------------------------------------

## The sun's shadow reach for each Shadow quality (as apply_settings sets it).
const SHADOW_REACH := [0.0, 140.0, 800.0, 1200.0]
var _fit_far := -1.0  # the reach the adaptive fit last set (-1: not fitted)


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
	var fit := fit_cascades(world.cam.cam, world.cam.focus_pos.y, peak, SHADOW_REACH[clampi(sh, 0, 3)], 4 if sh >= 2 else 2)
	if absf(fit[0] - _fit_far) < 0.01:
		return
	_fit_far = fit[0]
	sun.directional_shadow_max_distance = fit[0]
	sun.directional_shadow_split_1 = fit[1]
	if fit.size() > 2:
		sun.directional_shadow_split_2 = fit[2]
		sun.directional_shadow_split_3 = fit[3]


## [reach, split 1, (split 2, split 3)] for a camera looking at ground at
## focus_y, on a map whose highest ground stands peak metres up.
static func fit_cascades(c: Camera3D, focus_y: float, peak: float, reach: float, count: int) -> PackedFloat32Array:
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
	var n := clampf(near * 0.6, 1.0, far * 0.3)
	for i in range(1, count):
		var f := float(i) / float(count)
		out.append(lerpf(n + (far - n) * f, n * pow(far / n, f), 0.7) / far)
	return out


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
	for k in _shadow_fades.keys():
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
	for node in lights:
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


## How far the eye has gone over to its rods (night vision), by mood.
const NIGHT_VISION := {"night": 0.8, "rain_night": 0.85, "dusk": 0.18, "rain_dusk": 0.3, "dawn": 0.12, "rain": 0.06}
## How strongly the sun streams through what stands against it, by mood.
const SHAFTS_BY_MOOD := {"day": 0.55, "golden": 1.0, "dawn": 1.15, "dusk": 1.15, "hazy": 1.35, "overcast": 0.12, "rain": 0.0, "rain_dusk": 0.0, "rain_night": 0.0, "snow": 0.05, "night": 0.3}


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
	var blur := int(look_v("motion_blur"))
	var want := bool(look_v("lens")) or bool(look_v("shafts")) or bool(look_v("local_exp")) or bool(look_v("eye_adapt")) or bool(look_v("film")) \
		or bool(look_v("heat_haze")) or blur > 0
	if want and cine == null and world.has_view and CinematicFx.supported():
		cine = CinematicFx.new()
		_add_effect(cine)
	if cine == null:
		return
	if bool(look_v("eye_adapt")) and not cine.eye:
		cine.reset_adaptation = true
	cine.lens = bool(look_v("lens"))
	cine.local_exposure = bool(look_v("local_exp"))
	cine.eye = bool(look_v("eye_adapt"))
	cine.film = bool(look_v("film"))
	cine.heat_haze = bool(look_v("heat_haze"))
	cine.motion_blur = blur > 0
	# the engine draws its velocity buffer only while something asks for it
	cine.needs_motion_vectors = blur > 0
	# a commander pans a lot: the camera's own movement blurs only when asked
	# for, and never with Reduce motion on
	cine.blur_camera = 0.6 if blur >= 2 and not bool(Settings.get_v("reduce_motion")) else 0.0
	cine.enabled = want
	heat.on = cine.heat_haze
	if not heat.on:
		heat.clear()
		cine.heat = PackedFloat32Array()


## A compositor pass joins the view's compositor (made on first use). Bounce
## light goes first: it lights the scene the lens and the eye then see.
func _add_effect(fx: CompositorEffect) -> void:
	if we.compositor == null:
		we.compositor = Compositor.new()
	var effects: Array[CompositorEffect] = we.compositor.compositor_effects
	if fx is SsgiFx:
		effects.push_front(fx)
		effects.push_front((fx as SsgiFx).snap)
	else:
		effects.append(fx)
	we.compositor.compositor_effects = effects


## Bounce light: a compositor pass, so Forward+ only (the browser draws without it).
func _apply_ssgi() -> void:
	if OS.has_environment("FL_DEBUG_GI_CYCLE") and get_node_or_null("GiCompare") == null:
		var cmp: Node = load("res://scripts/test/gi_compare.gd").new()
		cmp.name = "GiCompare"
		cmp.set("world", world)
		add_child(cmp)
	var q := int(Settings.get_v("ssgi"))
	if q > 0 and ssgi == null and world.has_view and SsgiFx.supported():
		ssgi = SsgiFx.new()
		_add_effect(ssgi)
	if ssgi == null:
		return
	ssgi.quality = q
	ssgi.enabled = q > 0
	ssgi.snap.enabled = q > 0 and not OS.has_environment("FL_DEBUG_SSGI_NOSNAP")  # (to time it)


## Contact shadows: a compositor pass, so Forward+ only, and the light model
## that applies them is Cloud shadows on everything's (CloudShadow).
func _apply_contact() -> void:
	var want := bool(Settings.get_v("contact_shadows")) and CloudShadow.wanted()
	if want and contact == null and world.has_view and ContactShadowFx.supported():
		contact = ContactShadowFx.new()
		_add_effect(contact)
	if contact == null:
		return
	contact.enabled = want
	_contact_tick()


## How much of the sun a contact shadow takes. The sun's own shadow takes all
## of it; a contact shadow is a touch lighter, since what throws it is often
## thin (a blade, a wire, a rifle) and lets some round its edges.
const CONTACT_STRENGTH := 0.85


func _contact_tick() -> void:
	if contact == null:
		return
	contact.to_sun = sun.global_transform.basis.z.normalized()
	# under a low sun the shadow map's shadows already run long and soft, and
	# with the sun gone (night) there is nothing to cast
	var k := CONTACT_STRENGTH * clampf((float(_d.energy) - 0.3) / 0.5, 0.0, 1.0) if contact.enabled else 0.0
	contact.strength = k
	RenderingServer.global_shader_parameter_set(&"contact_shadow_on", Vector4(1.0 if contact.live and k > 0.0 else 0.0, 0, 0, 0))


## How far a ray looks for a surface to light it (m), and how strongly what it
## finds lights it. 1 would be physical (a surface sends out its colour's
## share), but the rays only see what is on screen and stop at a few metres,
## so they miss much of the light a real street would gather: twice makes up
## for it (measured: shade beside a sunlit wall comes up by about a fifth of
## the sunlit side, as in a path-traced street).
const SSGI_REACH := 8.0
const SSGI_STRENGTH := 2.0
## Seen from further than SSGI_FAR.x (m) and fully past SSGI_FAR.y, rays
## reach SSGI_FAR_REACH times as far and the light is laid on SSGI_FAR_STRENGTH
## times as strong: from the command height a wall is a few pixels tall and a
## lift of a few levels in its shade goes unseen. (Full by 50 m, so the usual
## command height, about 55 m off, gets all of it: ramped out to 90 m, it got
## less than half, and the light there was too faint to see. It was 2.5
## times: with the rays capped at what they hit, the shade at a wall's foot
## was then filled to nearly the sunlit grass's light, a hard brown band from
## 55 m; 1.5 leaves a faint lift that still reads there.)
const SSGI_FAR := Vector2(15.0, 50.0)
const SSGI_FAR_REACH := 2.0
const SSGI_FAR_STRENGTH := 1.5
## How much more saturated the gathered light is laid on (1 as gathered),
## near and from afar (FL_DEBUG_SSGI_GREYFAR: the old 0.75 from afar, to compare).
const SSGI_BLEED := 1.6
const SSGI_FAR_BLEED := 1.3
## The brightest a surface's estimated colour may be (a white wall's ~0.8).
const SSGI_ALBEDO_CAP := 0.8


## The sky light a surface gets, for telling its colour from its lighting:
## the sky's zenith and horizon in between, at the ambient's strength.
func _ssgi_tick() -> void:
	if ssgi == null or not ssgi.enabled:
		return
	var p := PackedFloat32Array()
	p.resize(SsgiFx.PARAMS)
	var sky := ((_d.zenith as Color).srgb_to_linear().lerp((_d.horizon as Color).srgb_to_linear(), 0.5))
	var amb := sky * env.ambient_light_energy * env.ambient_light_sky_contribution
	p[4] = maxf(amb.r, 0.002)
	p[5] = maxf(amb.g, 0.002)
	p[6] = maxf(amb.b, 0.002)
	p[7] = SSGI_ALBEDO_CAP
	p[8] = SSGI_REACH
	p[9] = SSGI_STRENGTH
	p[14] = float(OS.get_environment("FL_DEBUG_SSGI_VIEW")) if OS.has_environment("FL_DEBUG_SSGI_VIEW") else 0.0
	p[15] = 0.5  # how deep behind a surface a ray still counts as hitting it (share of how far it has gone)
	p[16] = SSGI_FAR.x
	p[17] = SSGI_FAR.y
	p[18] = SSGI_FAR_REACH
	p[19] = SSGI_FAR_STRENGTH
	# FL_DEBUG_SSGI_FAR="from,full,reach,strength": the far view's weights, for tuning
	if OS.has_environment("FL_DEBUG_SSGI_FAR"):
		var f := OS.get_environment("FL_DEBUG_SSGI_FAR").split(",")
		for i in mini(f.size(), 4):
			p[16 + i] = float(f[i])
	var to_sun := sun.global_transform.basis.z
	p[20] = to_sun.x
	p[21] = to_sun.y
	p[22] = to_sun.z
	p[23] = SSGI_BLEED
	# (the engine's lights carry pi in their energy, so a white surface
	# square to the sun shows its colour times its energy)
	var sc := sun.light_color.srgb_to_linear() * sun.light_energy * (1.0 if sun.visible else 0.0)
	p[24] = sc.r
	p[25] = sc.g
	p[26] = sc.b
	# how much of last frame's bounce light goes round again (under all of
	# it, so a closed room settles), and whether the upsample looks further
	# out at thin edges. FL_DEBUG_SSGI_BOUNCES=1 (one bounce only) and
	# FL_DEBUG_SSGI_NOFIX (the plain upsample) compare them. (Medium casting
	# half its rays where a pixel's history already held was tried: it saved
	# nothing measurable and lost a fifth of the light, since what is gathered
	# is capped at what its rays hit, and fewer rays a frame cap it lower.)
	p[28] = 0.0 if OS.get_environment("FL_DEBUG_SSGI_BOUNCES") == "1" else 0.8
	p[29] = 0.0 if OS.has_environment("FL_DEBUG_SSGI_NOFIX") else 1.0
	p[30] = 0.75 if OS.has_environment("FL_DEBUG_SSGI_GREYFAR") else SSGI_FAR_BLEED
	var to_rim := rim.global_transform.basis.z
	var rc := rim.light_color.srgb_to_linear() * rim.light_energy * (1.0 if rim.visible else 0.0)
	p[32] = to_rim.x
	p[33] = to_rim.y
	p[34] = to_rim.z
	p[36] = rc.r
	p[37] = rc.g
	p[38] = rc.b
	if OS.has_environment("FL_DEBUG_SSGI") and Engine.get_process_frames() % 300 == 0:
		print("SSGI sky light %s, to the sun %s, sun %s" % [Vector3(p[4], p[5], p[6]), to_sun, Vector3(p[24], p[25], p[26])])
	ssgi.params = p


## FL_DEBUG_CINE_AB=passes (or =light_shadows): what the lens and eye passes
## (or the shadows from fire and flares) cost the graphics card. They're
## switched off and on every two seconds in the same run, so whatever else
## loads the machine falls on both halves alike, and the frame's GPU time is
## averaged for each (the first frames after a switch left out).
var _cine_ab_on := OS.has_environment("FL_DEBUG_CINE_AB")
var _ab_t := 0.0
var _ab_skip := 0
var _ab_sum := [0.0, 0.0]
var _ab_n := [0, 0]
var _ab_switches := 0


func _cine_ab(dt: float) -> void:
	var lights := OS.get_environment("FL_DEBUG_CINE_AB") == "light_shadows"
	if cine == null and not lights:
		return
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var on := (1 if int(Settings.v.light_shadows) > 0 else 0) if lights else (1 if cine.enabled else 0)
	if _ab_skip > 0:
		_ab_skip -= 1
	else:
		_ab_sum[on] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		_ab_n[on] += 1
	_ab_t += dt
	if _ab_t < 2.0:
		return
	_ab_t = 0.0
	_ab_skip = 6
	if lights:
		Settings.v.light_shadows = 0 if on == 1 else 2
		_light_shadows_t = 0.0
	else:
		cine.enabled = not cine.enabled
	_ab_switches += 1
	if _ab_switches % 6 == 0 and _ab_n[0] > 0 and _ab_n[1] > 0:
		print("CINEMATIC A/B %s gpu: off %.2f ms (%d frames), on %.2f ms (%d frames)" % ["light shadows" if lights else "passes",
			_ab_sum[0] / _ab_n[0], _ab_n[0], _ab_sum[1] / _ab_n[1], _ab_n[1]])


## The view's numbers for the lens and eye passes, every frame.
func _cine_tick(dt: float) -> void:
	if cine == null or not cine.enabled or world.cam == null or world.cam.cam == null:
		return
	var c := world.cam.cam
	var vp := c.get_viewport().get_visible_rect().size
	var p := PackedFloat32Array()
	p.resize(CinematicFx.PARAMS)
	var to_sun := sun.global_transform.basis.z
	var sun_uv := Vector2(0.5, -2.0)
	var seen := 0.0
	var at := c.global_position + to_sun * 2000.0
	if to_sun.y > -0.05 and not c.is_position_behind(at):
		sun_uv = c.unproject_position(at) / vp
		# the rays still stream in from a sun just out of the frame
		var out := maxf(absf(sun_uv.x - 0.5), absf(sun_uv.y - 0.5)) - 0.5
		seen = (1.0 - smoothstep(0.0, 0.5, out)) * smoothstep(-0.03, 0.05, to_sun.y)
	var shafts := by_mood(SHAFTS_BY_MOOD, 0.5)
	cine.shafts = bool(look_v("shafts")) and seen > 0.001 and shafts > 0.0
	p[4] = sun_uv.x
	p[5] = sun_uv.y
	p[6] = seen
	p[7] = vp.x / maxf(vp.y, 1.0)
	var sc := sun.light_color * sun.light_energy * 0.3
	p[8] = sc.r
	p[9] = sc.g
	p[10] = sc.b
	p[11] = shafts
	# lens: ghosts and halo, streaks, dirt; what counts as bright (white is about 1)
	p[12] = 0.9
	p[13] = 0.3
	p[14] = 1.2
	p[15] = 2.2
	# local exposure and eye adaptation strengths; the scene's exposure; the frame time
	p[16] = 1.0
	p[17] = 1.0
	p[18] = env.tonemap_exposure
	p[19] = dt
	# film: halation, night vision (the eye's), sharpening
	p[20] = 1.0
	p[21] = by_mood(NIGHT_VISION, 0.0)
	p[22] = 0.4
	if OS.has_environment("FL_DEBUG_CINE_VIEW"):
		p[23] = float(OS.get_environment("FL_DEBUG_CINE_VIEW"))
	# the eye adapts to a flash in about half a second, back to the dark over
	# a few, and its sense of the scene's usual level over about eight
	p[24] = 2.6
	p[25] = 0.7
	p[26] = 0.12
	# rain on the lens, while it's falling and the camera faces into it: looking
	# down on the field from the command camera, the glass stays dry
	var ahead := -c.global_transform.basis.z
	p[32] = maxf(_fall, 0.0) * smoothstep(-0.45, -0.1, ahead.y)
	p[33] = _rain_clock
	cine.params = p
	if cine.heat_haze:
		_heat_tick(c, dt)


## The heat haze's sources for this frame, and how the air moves. With Reduce
## motion on the air holds still: the haze still bends the view, but nothing
## swims.
func _heat_tick(c: Camera3D, dt: float) -> void:
	var still := bool(Settings.get_v("reduce_motion"))
	if not still:
		_heat_t = fmod(_heat_t + dt, 600.0)
	cine.heat_time = _heat_t
	cine.heat_bend = HEAT_BEND * (0.6 if still else 1.0)
	cine.heat = heat.gather(world, c, dt)
	if OS.has_environment("FL_DEBUG_CINE") and Engine.get_process_frames() % 150 == 0:
		print("CINEMATIC heat haze: %d sources in view" % floori(cine.heat.size() / float(CinematicFx.HEAT_STRIDE)))


## How far the hottest air bends what's seen through it (m, at the hot air).
const HEAT_BEND := 0.22


## How far the distant air's colour leans from the fog toward the horizon sky.
const AIR_SKY := 0.6


## No lower clamp: distant command cameras otherwise look through an ever
## thicker veil. Mood still sets the colour and relative amount of haze.
static func haze_distance_factor(distance: float) -> float:
	return minf(1.0, HAZE_DISTANCE / maxf(1.0, distance))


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
const FOG_SKY := {"rain_dusk": 1.0, "rain_night": 1.0}
## How much the fog brightens looking toward the sun (otherwise FOG_SCATTER_K).
## The engine does it for every directional light, the cool rim light as well,
## so under the rain's lid by night, with neither sun nor moon to see, it
## lit one side of the murk a cold blue and left the other black.
const FOG_SCATTER := {"rain_night": 0.0, "rain_dusk": 0.04}
const FOG_SCATTER_K := 0.12


func _apply_haze(distance: float) -> void:
	var k := haze_distance_factor(distance)
	var volume_k := k
	var terrain_air := 0.0
	env.fog_aerial_perspective = 0.0
	env.fog_height_density = 0.0
	# (round a mountain battlefield or a lowland one alike: both have scenery to fade)
	if bool(Settings.get_v("alpine_haze")) and world != null and world.terrain:
		var downward := absf(sin(world.cam.rotation.x)) if world.cam else 0.0
		k = maxf(k, 0.3 * pow(1.0 - downward, 2.0))
		# Sky tint separates distant ranges; keep the low valley veil out of the overhead view.
		# (light enough that the far crags, snow and woods keep their detail)
		env.fog_aerial_perspective = 0.26 * (1.0 - downward)
		terrain_air = float(_d.fog_d) * 0.3 * pow(1.0 - downward, 2.0) * by_mood(RAIN_VEIL, 1.0)
		env.fog_height = 18.0
		env.fog_height_density = 0.0008 * pow(1.0 - downward, 2.0)
	if ground_mat:
		ground_mat.set_shader_parameter("terrain_air", terrain_air)
		var air_max := by_mood(RAIN_VEIL_MAX, 0.48)
		ground_mat.set_shader_parameter("air_max", air_max)
		var inside := by_mood(RAIN_VEIL_INSIDE, 0.0)
		ground_mat.set_shader_parameter("air_inside", inside)
		ground_mat.set_shader_parameter("air_glow", by_mood(RAIN_VEIL_GLOW, 0.65))
		if forest and forest.material:
			forest.material.set_shader_parameter("air_max", air_max)
			forest.material.set_shader_parameter("air_inside", inside)
		if forest:
			forest.set_air(ground_mat.get_shader_parameter("air_color"), terrain_air)
	env.fog_density = float(_d.fog_d) * HAZE_STRENGTH * k
	# (in the rain after dark the far sky is the same murk as the far hills:
	# with the sky clear of the fog they stood out against it, lit paler)
	env.fog_sky_affect = by_mood(FOG_SKY, 0.35)
	env.fog_sun_scatter = by_mood(FOG_SCATTER, FOG_SCATTER_K)
	env.volumetric_fog_sky_affect = by_mood(FOG_SKY, 0.15)
	env.volumetric_fog_density = by_mood(VOLUME_FOG, 0.0011) * VOLUME_STRENGTH * volume_k
	if air:
		air.apply_env(env)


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
func _grid_mesh(size: float, step: float, size_z := -1.0, step_z := -1.0) -> ArrayMesh:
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
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Scenery beyond the playable boundary; its shader blends into the level map edge.
func _ground_ring(inner: float, outer: float) -> Node3D:
	var ring := Node3D.new()
	var rects := [Rect2(-outer, -outer, outer * 2.0, outer - inner), Rect2(-outer, inner, outer * 2.0, outer - inner),
		Rect2(-outer, -inner, outer - inner, inner * 2.0), Rect2(inner, -inner, outer - inner, inner * 2.0)]
	var spacing := 8.0 if int(Settings.get_v("lod")) >= 1 else 16.0
	# Split on the original grid lines, so neighbouring patches share an edge
	# even when a strip's width isn't a multiple of the vertex spacing.
	const PATCH_CELLS := 32
	for r: Rect2 in rects:
		var nx := ceili(r.size.x / spacing)
		var nz := ceili(r.size.y / spacing)
		for z in range(0, nz, PATCH_CELLS):
			for x in range(0, nx, PATCH_CELLS):
				var patch := MeshInstance3D.new()
				var cells := Rect2i(x, z, mini(PATCH_CELLS, nx - x), mini(PATCH_CELLS, nz - z))
				patch.mesh = _scenery_patch(r, Vector2i(nx, nz), cells)
				patch.material_override = ground_mat
				var bounds := patch.mesh.get_aabb()
				bounds.position.y = -5.0
				bounds.size.y = 1029.0  # allow for shader-displaced mountains and sea floor
				patch.custom_aabb = bounds
				patch.layers = 5 | Res.GROUND_DECAL_LAYER
				patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ring.add_child(patch)
	return ring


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
func build_water(w: WaterMap) -> void:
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
	riprap_view.build(world, w.riprap, deform_tex)
	if air:
		air.survey()
	if grass:
		grass.request_rebuild(0.5)


## Where the snow lies on the mountains, which also tells every shader drawing the
## scenery (ground, woods, light bake) which country it is: out of reach on a map
## with no mountains, where the scenery is lowland hills instead (see backdrop()).
func snow_line() -> float:
	var form: Landform = world.terrain.landform
	return maxf(150.0, form.peak * 0.55) if form.peak > 1.0 else 10000.0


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


## New shell holes go up to the GPU (a few times a second at most).
func _update_deform(dt: float) -> void:
	_deform_t -= dt
	var tm = world.terrain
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
	if not _surface_baked and not tm.landform.heights.is_empty():
		# Joining clients install their geology after the view is constructed.
		for child in get_children():
			if child is MeshInstance3D and child.material_override == ground_mat and child.has_meta(&"ground_size"):
				var size: Vector2 = child.get_meta(&"ground_size")
				child.custom_aabb = _ground_rect_bounds(child.position, size.x, size.y)
		var bake_began := Time.get_ticks_msec()
		_surface_img = tm.landform.bake_surface(sun.basis.z)
		if OS.has_environment("FL_DEBUG_LOAD"):
			print("LOAD view: the ground's light baked in %d ms" % (Time.get_ticks_msec() - bake_began))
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
				_forest_planting = DistantForest.plant_later(int(world.settings.get("seed", 1)), snow_line() >= 9999.0)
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
	return _forest_planting != null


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
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road_hw := 2.9 if team == 2 else 2.4
	# (the town's main streets are wider, by a parking lane down each side:
	# how much, the decor says, TownGen._lane_lines)
	var wides: Array = []
	if team == 2 and world != null:
		for e: Array in world.decor:
			if String(e[0]) == "street_wide":
				wides.append(e)
	var y := Vector3(0, 0.02 if team == 2 else 0.026 + team * 0.004, 0)
	for poly in polys:
		var src: PackedVector3Array = poly
		# drop near-duplicate points
		var pts := PackedVector3Array()
		for p in src:
			if pts.is_empty() or Defs.flat(p - pts[pts.size() - 1]).length() > 0.3:
				# Short panels follow the terrain instead of bridging over its folds.
				var end := Vector3(p.x, 0, p.z)
				if not pts.is_empty():
					var start := pts[pts.size() - 1]
					var steps := ceili(start.distance_to(end) / 2.0)
					for step in range(1, steps):
						pts.append(start.lerp(end, float(step) / steps))
				pts.append(end)
		if pts.size() < 2:
			continue
		# one continuous strip with mitred joints (no gaps or spikes on curves)
		var lefts := PackedVector3Array()
		var rights := PackedVector3Array()
		var vs := PackedFloat32Array()
		var halves := PackedFloat32Array()  # (kerb to middle, at each point)
		var along := 0.0
		for i in pts.size():
			var d_in := (pts[i] - pts[maxi(i - 1, 0)]).normalized() if i > 0 else (pts[1] - pts[0]).normalized()
			var d_out := (pts[mini(i + 1, pts.size() - 1)] - pts[i]).normalized() if i < pts.size() - 1 else d_in
			var tang := (d_in + d_out).normalized()
			if tang.length() < 0.01:
				tang = d_out
			var side := tang.cross(Vector3.UP).normalized()
			var miter := 1.0 / maxf(0.5, side.dot(d_out.cross(Vector3.UP).normalized()))
			if i > 0:
				along += Defs.flat(pts[i] - pts[i - 1]).length()
			var half := _street_half(pts[i], tang, road_hw, wides)
			lefts.append(pts[i] - side * (half + 1.5) * miter + y)
			rights.append(pts[i] + side * (half + 1.5) * miter + y)
			vs.append(along)
			halves.append(half)
		for i in pts.size() - 1:
			# (UV.x runs 0 to 1 kerb to kerb, the shoulders beyond; UV2.y is how
			# wide that is)
			var e0 := 1.5 / (halves[i] * 2.0)
			var e1 := 1.5 / (halves[i + 1] * 2.0)
			# Crosswise panels follow the camber and the ground beneath both shoulders.
			for strip in 8:
				var u0 := float(strip) / 8.0
				var u1 := float(strip + 1) / 8.0
				var q := [lefts[i].lerp(rights[i], u0), lefts[i].lerp(rights[i], u1), lefts[i + 1].lerp(rights[i + 1], u1), lefts[i + 1].lerp(rights[i + 1], u0)]
				var uv := [Vector2(lerpf(-e0, 1.0 + e0, u0), vs[i]), Vector2(lerpf(-e0, 1.0 + e0, u1), vs[i]),
					Vector2(lerpf(-e1, 1.0 + e1, u1), vs[i + 1]), Vector2(lerpf(-e1, 1.0 + e1, u0), vs[i + 1])]
				var wide := [halves[i] * 2.0, halves[i] * 2.0, halves[i + 1] * 2.0, halves[i + 1] * 2.0]
				for idx in [0, 2, 1, 0, 3, 2]:
					st.set_normal(Vector3.UP)
					st.set_uv(uv[idx])
					st.set_uv2(Vector2(_road_deck_distance(q[idx]), wide[idx]))
					st.add_vertex(q[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = road_mat
	mi.layers = 1 | Res.GROUND_DECAL_LAYER
	Mats.set_inst(mi, &"country", 1.0 if team == 2 else 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## How wide a road is at `p` (kerb to middle) running along `tang`: a town's
## main street (one of `wides`, its "street_wide" decor) a parking lane wider
## each side, narrowing back to the country road's `base` over the few metres
## past the edge of town. (Only a road running along the street: a side street
## starts on a main street's middle.)
static func _street_half(p: Vector3, tang: Vector3, base: float, wides: Array) -> float:
	var half := base
	for e: Array in wides:
		var b := Basis(Vector3.UP, float(e[2]))
		var r := Defs.flat(p - (e[1] as Vector3))
		if absf(r.dot(b.z)) > 1.0 or absf(tang.dot(b.x)) < 0.9:
			continue
		var size: Vector3 = e[3]
		half = maxf(half, lerpf(size.z * 0.5, base, smoothstep(0.0, 6.0, absf(r.dot(b.x)) - size.x * 0.5)))
	return half


## A signed deck boundary keeps the gravel ribbon out of the bridge's own paving.
func _road_deck_distance(p: Vector3) -> float:
	var distance := 10000.0
	if world == null or world.water == null:
		return distance
	for bridge: Array in world.water.bridges:
		var a: Vector3 = bridge[0]
		var b: Vector3 = bridge[1]
		var axis := Defs.flat(b - a)
		var length := axis.length()
		if length < 0.001:
			continue
		axis /= length
		var offset := p - (a + b) * 0.5
		var across := absf(offset.dot(axis.cross(Vector3.UP))) - float(bridge[2])
		var along := absf(offset.dot(axis)) - length * 0.5
		distance = minf(distance, maxf(across, along))
	return distance


## The photographed midday sky (Atmosphere._apply_sky turns it to the sun).
const PANORAMA := preload("res://assets/sky/kloofendal_partly_cloudy_2k.hdr")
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
const PAINTED_SKY := """
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 ground_col : source_color;
uniform vec3 sun_col : source_color;
uniform vec3 night_cloud : source_color;
uniform float cloud_cover = 0.5;
uniform float stars = 0.0;
uniform float dark_cloud = 0.0;  // how far the cloud goes to the night's (Atmosphere.DARK_CLOUD)
uniform float sun_disc = 1.0;  // how much of a disc there is to see (none under a lid of cloud: Atmosphere.SUN_DISC)
uniform float sun_glow = 1.0;  // and of its glow in the sky round it (Atmosphere.SUN_GLOW)
uniform vec4 flash = vec4(0.0, 1.0, 0.0, 0.0);  // lightning: towards it (xyz), how bright (w)
uniform vec4 gunflash = vec4(1.0, 0.0, 8.0, 0.0);  // a far-off gun's flash below the horizon: towards it (xy: x, z), how narrow (z), how bright (w)
uniform float far_side = 0.0;  // how much the horizon away from the sun cools (Atmosphere.EARTH_SHADOW)
uniform float flat_clouds = 1.0;  // the flat layer of cloud (0 while the volumetric clouds are drawn instead: VolumetricClouds)

// d: the view direction; L: toward the light (sun or moon); time: for the stars' twinkle
vec3 painted_sky(vec3 d, vec3 L, float time) {
	float h = d.y;
	// with the sun just down or about to go, only its side of the sky keeps the
	// fire: the far side holds the earth's shadow, a cold blue-violet band, and
	// that half of the sky is what lights the shade blue
	vec3 hz = horizon;
	if (far_side > 0.0) {
		float toward = dot(normalize(d.xz + vec2(1e-4)), normalize(L.xz + vec2(1e-4))) * 0.5 + 0.5;
		vec3 away = vec3(0.55, 0.5, 0.95) * dot(horizon, vec3(0.3, 0.5, 0.2)) * 0.8;
		hz = mix(horizon, mix(away, horizon, smoothstep(0.2, 0.85, toward)), far_side);
	}
	vec3 col = mix(hz, zenith, pow(clamp(h, 0.0, 1.0), 0.5));
	if (h < 0.0) {
		col = mix(hz * 0.9, ground_col, clamp(-h * 3.0, 0.0, 1.0));
	}
	float sd = max(dot(d, L), 0.0);
	col += sun_col * (pow(sd, 1200.0) * 40.0 * sun_disc + (pow(sd, 18.0) * 0.45 * mix(0.5, 1.0, sun_disc) + pow(sd, 3.0) * 0.12) * sun_glow);
	// (under a thick lid the cloud is lit evenly, not brighter toward the light)
	sd *= sun_glow;
	if (h > 0.0 && stars > 0.0) {
		vec3 sd3 = normalize(d) * 420.0;
		vec3 cell = floor(sd3);
		float sh = hash(cell.xy + cell.z * 17.13);
		vec3 fp = fract(sd3) - 0.5;
		float star = step(0.985, sh) * smoothstep(0.32, 0.0, length(fp));
		float tw = 0.6 + 0.4 * sin(time * (2.0 + sh * 5.0) + sh * 40.0);
		col += vec3(0.85, 0.9, 1.0) * star * tw * stars * 3.0 * smoothstep(0.0, 0.25, h);
		float band = fbm(vec2(d.x * 3.0 + d.z, d.y * 6.0) * 2.0);
		col += vec3(0.04, 0.05, 0.08) * smoothstep(0.55, 0.9, band) * stars * smoothstep(0.1, 0.5, h);
	}
	float c = 0.0;
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.18) * 1.2;
		c = fbm(uv * 1.6);
		c = smoothstep(1.0 - cloud_cover - 0.15, 1.0 - cloud_cover + 0.35, c) * smoothstep(0.0, 0.2, h) * flat_clouds;
		vec3 cl = mix(hz * 0.95, mix(vec3(1.0), night_cloud, max(stars, dark_cloud)), 0.55) * (0.75 + 0.5 * sd);
		cl = mix(cl, sun_col, 0.18 * sd);
		col = mix(col, cl, c * 0.85);
	}
	if (gunflash.w > 0.0) {
		// a gun firing beyond the hills: no flash to see, only the glow it
		// throws up on the haze along the skyline, and the undersides of the
		// low cloud above it lit for an instant, warm
		vec2 hd = d.xz / max(length(d.xz), 1e-4);
		float az = pow(max(dot(hd, gunflash.xy), 0.0), gunflash.z);
		float low = exp(-max(h, 0.0) * 40.0) * smoothstep(-0.04, 0.0, h);
		float under = c * exp(-max(h, 0.0) * 9.0) * pow(max(dot(hd, gunflash.xy), 0.0), gunflash.z * 0.5);
		col += vec3(1.0, 0.6, 0.3) * gunflash.w * az * (low + under * 1.6);
	}
	return col;
}
"""

const SKY_SHADER := """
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

const BACKDROP_HEIGHT := WaterView.SCENERY_COAST + WaterView.SCENERY_RIVERS + """
const float LOWLAND_SPAN = 200.0;  // (Atmosphere.LOWLAND_SPAN)
// Crags, ribs and gullies too fine for the 9 m backdrop bake: ridged value noise
// (a sine-free hash, steady at these coordinates on every GPU), scenery only.
float crag_hash(vec2 c) {
	vec3 q = fract(vec3(c.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float crag_value(vec2 p) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(crag_hash(c), crag_hash(c + vec2(1.0, 0.0)), u.x),
		mix(crag_hash(c + vec2(0.0, 1.0)), crag_hash(c + vec2(1.0, 1.0)), u.x), u.y);
}
float scenery_crags(vec2 p) {
	float sum = 0.0;
	float weight = 0.5;
	vec2 q = p / 140.0;
	for (int octave = 0; octave < 4; octave++) {
		float ridge = 1.0 - abs(crag_value(q) * 2.0 - 1.0);
		sum += ridge * ridge * weight;
		q = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * q + vec2(17.3, 9.1);
		weight *= 0.5;
	}
	return sum - 0.33;  // (about zero on average: the massif keeps its height)
}

float backdrop(vec2 p) {
	float edge = max(abs(p.x), abs(p.y)) - __MAP_HALF__;
	float shore = scenery_shore(p, sea_x);
	float coast = 1.0 - smoothstep(shore - 90.0, shore, p.x);
	vec2 uv = (p + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0);
	float hills;
	if (snow_line >= 9999.0) {
		// Lowland country round a level field (Atmosphere.lowland_image).
		hills = textureLod(backdrop_tex, uv, 0.0).r * LOWLAND_SPAN;
	} else {
		float mountain = textureLod(backdrop_tex, uv, 0.0).r;
		hills = pow(smoothstep(0.18, 0.88, mountain), 2.2) * 440.0;
		// Tall massifs belong behind the water and foothills, leaving the near valley open.
		hills *= 1.0 + 1.1 * smoothstep(600.0, 1100.0, edge);
		// The survey's broad ridges break into crags in proportion to the massif.
		hills *= 1.0 + scenery_crags(p) * 0.12;
		// Saddles notch the high ridges, so a massif shows several tops rather than one
		// cone (they only cut down: the scenery stays within its height bounds).
		hills *= 1.0 - 0.08 * smoothstep(0.35, 0.75, crag_value(p / 380.0 + 5.1)) * smoothstep(250.0, 700.0, hills);
		hills *= smoothstep(8.0, 900.0, edge);
	}
	float land = hills * coast * (1.0 - smoothstep(1450.0, 1800.0, edge));
	if (p.x > shore - 14.0) { land = min(land, scenery_sea_bed(p.x - shore)); }
	float channel = scenery_buffer_into(p, sea_x);
	land = mix(land, min(land, -4.0), smoothstep(-180.0, 180.0, channel) * smoothstep(0.0, 120.0, edge));
	float into = scenery_river_into(p);
	return mix(land, min(land, scenery_river_bed(into)), smoothstep(-5.0, 0.0, into));
}
// Woods grow from just above the water to the treeline. They climb the gullies,
// where soil and water gather, higher and steeper than the bare spurs between, so
// their upper edge branches with the drainage instead of tracing one contour.
float forest_habitat(vec2 p, float height, float gradient) {
	float treeline = max(150.0, snow_line * 1.5);
	vec2 uv = (p + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0);
	float gully = smoothstep(0.08, 0.55, textureLod(backdrop_tex, uv, 0.0).g);
	float steep = mix(0.45, 1.2, gully);
	float line = treeline - 45.0 + gully * 40.0;
	// (lowland fields lie barely above the water, and their hedges grow right down to it)
	float above_water = snow_line >= 9999.0 ? smoothstep(-0.5, 0.2, height) : smoothstep(0.5, 2.5, height);
	return above_water * (1.0 - smoothstep(line, line + 23.0, height))
		* (1.0 - smoothstep(steep, steep + 0.4, gradient))
		* (1.0 - smoothstep(scenery_shore(p, sea_x) - 60.0, scenery_shore(p, sea_x) - 40.0, p.x));
}

"""

const SCENERY_BAKE_SHADER := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D backdrop_tex : filter_linear, repeat_disable;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
uniform float sea_x = 1e9;
uniform float snow_line = 100.0;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
// TERRAIN_TEXTURE_HELPER
// BACKDROP_HEIGHT
float height_at(vec2 p) {
	if (max(abs(p.x), abs(p.y)) < __MAP_HALF__) {
		return terrain_height(deform_tex, (p + __MAP_HALF__) / __MAP_SIZE__);
	}
	return backdrop(p);
}
void fragment() {
	vec2 p = UV * (__MAP_SIZE__ + 3600.0) - (__MAP_HALF__ + 1800.0);
	float h = height_at(p);
	float occlusion = 0.0;
	float basin = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.78539816;
		vec2 direction = vec2(cos(angle), sin(angle));
		float horizon = 0.0;
		float distance = 16.0;
		for (int j = 0; j < 6; j++) {
			float rise = height_at(p + direction * distance) - h;
			horizon = max(horizon, rise / distance);
			if (j == 0) { basin += rise; }
			distance *= 2.0;
		}
		occlusion += horizon / sqrt(1.0 + horizon * horizon);
	}
	float horizontal = length(sun_direction.xz);
	vec2 toward_sun = sun_direction.xz / max(horizontal, 0.001);
	float sun_slope = sun_direction.y / max(horizontal, 0.001);
	float sun_horizon = 0.0;
	float distance = 12.0;
	for (int i = 0; i < 18; i++) {
		sun_horizon = max(sun_horizon, (height_at(p + toward_sun * distance) - h - 1.5) / distance);
		distance *= 1.38;
	}
	float sunlight = 1.0 - smoothstep(sun_slope - 0.035, sun_slope + 0.035, sun_horizon);
	COLOR = vec4(1.0 - occlusion / 8.0 * 0.75, clamp(0.5 + basin / 128.0, 0.0, 1.0), sunlight, 1.0);
}
"""

const GROUND_SHADER := """
shader_type spatial;
render_mode specular_schlick_ggx;

uniform bool vertex_lit = false;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 air_color : source_color = vec3(0.5, 0.6, 0.7);
uniform float terrain_air = 0.0;
uniform float air_max = 0.48;  // (the most of it there can be: RAIN_VEIL_MAX)
uniform float air_inside = 0.0;  // (1: the map's own far ground too, past 500 m: the rain after dark)
uniform float air_glow = 0.65;  // (how bright the veil is lit: RAIN_VEIL_GLOW)
uniform bool terrain_detail = true;
uniform sampler2D surface_bake : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D scenery_bake : hint_default_white, filter_linear, repeat_disable;
uniform sampler2DArray material_colors : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D biome_tex : filter_linear, repeat_enable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
// Compatibility (the browser) gives a shader 16 textures, the engine's own
// among them (ShaderBudget), and the ground would want 17. There it goes
// without the scans' relief and roughness (a browser lights the ground per
// vertex, so a pixel's normal does little there anyway), the leafy grass
// photograph (the pasture survey stands in) and, beyond the map, the forest
// cover.
uniform sampler2D backdrop_tex : filter_linear_mipmap, repeat_disable;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2DArray material_surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_cover : hint_default_black, filter_linear, repeat_disable;
#endif
uniform bool woodland_ready = false;
uniform vec3 grass_a : source_color = vec3(0.24, 0.29, 0.19);
uniform vec3 grass_b : source_color = vec3(0.32, 0.36, 0.24);
uniform vec3 dry : source_color = vec3(0.36, 0.33, 0.19);
uniform vec3 dirt : source_color = vec3(0.3, 0.26, 0.2);
uniform vec3 mud : source_color = vec3(0.19, 0.16, 0.12);
uniform vec3 sun_tint : source_color = vec3(1.0);
uniform float bump = 0.85;
uniform float snow_line = 10000.0;
uniform float wet = 0.0;
global uniform float snow_cover;  // how deep the snow weather lies, 0..1 (Atmosphere._snow_tick)
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
// TERRAIN_TEXTURE_HELPER
uniform sampler2D water_mask : hint_default_transparent, filter_linear, repeat_disable;
// (the browser's renderer has no texture unit to spare for it: no field tracks or debris there)
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D ground_wear : hint_default_black, filter_linear, repeat_disable;  // (Grass.BlockedJob.wear)
#endif
uniform float sea_x = 1e9;
uniform vec3 surf_coast = vec3(0.0);  // the sea's shore: where it runs, its seed, whether there is one (WaterMap.coast)
global uniform float water_time;
""" + WaterView.SWASH_GLSL + Waterside.WRACK_GLSL + SnowMelt.GLSL + UnitShade.GLSL + """// CLOUD_SHADOW
// RAIN_DROPS
""" + SnowLie.GLSL + """
varying vec3 wpos;
varying float puddle;
varying float terrain_sun;
varying float rock_damp;

// BACKDROP_HEIGHT

float dfm(vec2 p) {
	if (max(abs(p.x), abs(p.y)) >= __MAP_HALF__) { return backdrop(p); }
	return terrain_height(deform_tex, (p + __MAP_HALF__) / __MAP_SIZE__);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The browser lights vertices, so displaced mountains need their slope here too.
	if (vertex_lit) {
		float spacing = max(abs(wpos.x), abs(wpos.z)) >= __MAP_HALF__ ? 16.0 : 1.0;
		float dx = dfm(wpos.xz + vec2(spacing, 0.0)) - dfm(wpos.xz - vec2(spacing, 0.0));
		float dz = dfm(wpos.xz + vec2(0.0, spacing)) - dfm(wpos.xz - vec2(0.0, spacing));
		NORMAL = normalize(vec3(-dx, 2.0 * spacing, -dz));
	}
	if (abs(wpos.x) < __MAP_HALF__ && abs(wpos.z) < __MAP_HALF__) {
		float d = dfm(wpos.xz);
		VERTEX.y += d;
		wpos.y += d;
	} else {
		float d = backdrop(wpos.xz);
		VERTEX.y += d;
		wpos.y += d;
	}
}

float hgt(vec2 p) {
	return texture(detail_tex, p / 9.0).r * 0.6 + texture(detail_tex, p / 2.3 + 0.31).r * 0.4;
}

// On level ground the side projections together contribute less than one
// part in 65536. Retain their original mip footprints where the hillside turns.
bool top_projection(vec3 weights) {
	return weights.x + weights.z < (1.0 / 65536.0);
}

// Packed scans are sRGB colour; every blend below happens in linear light on both renderers.
vec3 scan_linear(vec3 c) {
	if (OUTPUT_IS_SRGB) {
		c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
	}
	return c;
}

vec4 surface_color(float layer, vec3 p, vec3 weights) {
	vec3 dx = dFdx(p), dy = dFdy(p);
	vec4 y = texture(material_colors, vec3(p.xz, layer));
	y.rgb = scan_linear(y.rgb);
	if (top_projection(weights)) { return y; }
	vec4 x = textureGrad(material_colors, vec3(p.zy, layer), dx.zy, dy.zy);
	vec4 z = textureGrad(material_colors, vec3(p.xy, layer), dx.xy, dy.xy);
	x.rgb = scan_linear(x.rgb);
	z.rgb = scan_linear(z.rgb);
	return x * weights.x + y * weights.y + z * weights.z;
}

// The same, given the coordinate's screen derivatives: for reads inside a branch
// that neighbouring pixels may not take, where dFdx would read a pixel that isn't
// running and pick the wrong mip.
vec4 surface_color_grad(float layer, vec3 p, vec3 weights, vec3 dx, vec3 dy) {
	vec4 y = textureGrad(material_colors, vec3(p.xz, layer), dx.xz, dy.xz);
	y.rgb = scan_linear(y.rgb);
	if (top_projection(weights)) { return y; }
	vec4 x = textureGrad(material_colors, vec3(p.zy, layer), dx.zy, dy.zy);
	vec4 z = textureGrad(material_colors, vec3(p.xy, layer), dx.xy, dy.xy);
	x.rgb = scan_linear(x.rgb);
	z.rgb = scan_linear(z.rgb);
	return x * weights.x + y * weights.y + z * weights.z;
}

// A scan's relief: normal XY, baked crevice visibility and roughness, in one
// linear-data texture (on Compatibility a flat, rough stand-in: see above).
vec4 surface_scan(vec3 uv) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return vec4(0.5, 0.5, 0.8, 0.9);
#else
	return texture(material_surfaces, uv);
#endif
}

// Normal XY, baked crevice visibility and roughness share one linear-data texture.
vec2 surface_data(float layer, vec3 p, vec3 weights, vec3 geometric, out vec3 mapped) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// This renderer uses a flat normal and the same crevice and roughness on every face.
	mapped = geometric;
	return vec2(0.8, 0.9);
#else
	vec3 dx = dFdx(p), dy = dFdy(p);
	vec4 y = surface_scan(vec3(p.xz, layer));
	vec2 ny = y.rg * 2.0 - 1.0;
	vec3 ty = vec3(geometric.x + ny.x, geometric.y * sqrt(max(0.0, 1.0 - dot(ny, ny))), geometric.z + ny.y);
	if (top_projection(weights)) {
		mapped = normalize(ty);
		return y.ba;
	}
	vec4 x = textureGrad(material_surfaces, vec3(p.zy, layer), dx.zy, dy.zy);
	vec4 z = textureGrad(material_surfaces, vec3(p.xy, layer), dx.xy, dy.xy);
	vec2 nx = x.rg * 2.0 - 1.0;
	vec2 nz = z.rg * 2.0 - 1.0;
	vec3 tx = vec3(geometric.x * sqrt(max(0.0, 1.0 - dot(nx, nx))), geometric.y + nx.y, geometric.z + nx.x);
	vec3 tz = vec3(geometric.x + nz.x, geometric.y + nz.y, geometric.z * sqrt(max(0.0, 1.0 - dot(nz, nz))));
	mapped = normalize(tx * weights.x + ty * weights.y + tz * weights.z);
	return x.ba * weights.x + y.ba * weights.y + z.ba * weights.z;
#endif
}

// (with the coordinate's screen derivatives: see surface_color_grad)
vec2 surface_data_grad(float layer, vec3 p, vec3 weights, vec3 geometric, vec3 dx, vec3 dy, out vec3 mapped) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	mapped = geometric;
	return vec2(0.8, 0.9);
#else
	vec4 y = textureGrad(material_surfaces, vec3(p.xz, layer), dx.xz, dy.xz);
	vec2 ny = y.rg * 2.0 - 1.0;
	vec3 ty = vec3(geometric.x + ny.x, geometric.y * sqrt(max(0.0, 1.0 - dot(ny, ny))), geometric.z + ny.y);
	if (top_projection(weights)) {
		mapped = normalize(ty);
		return y.ba;
	}
	vec4 x = textureGrad(material_surfaces, vec3(p.zy, layer), dx.zy, dy.zy);
	vec4 z = textureGrad(material_surfaces, vec3(p.xy, layer), dx.xy, dy.xy);
	vec2 nx = x.rg * 2.0 - 1.0;
	vec2 nz = z.rg * 2.0 - 1.0;
	vec3 tx = vec3(geometric.x * sqrt(max(0.0, 1.0 - dot(nx, nx))), geometric.y + nx.y, geometric.z + nx.x);
	vec3 tz = vec3(geometric.x + nz.x, geometric.y + nz.y, geometric.z * sqrt(max(0.0, 1.0 - dot(nz, nz))));
	mapped = normalize(tx * weights.x + ty * weights.y + tz * weights.z);
	return x.ba * weights.x + y.ba * weights.y + z.ba * weights.z;
#endif
}

vec3 surface_relief(vec3 normal, float height, float strength) {
	vec3 dx = dFdx(wpos); vec3 dy = dFdy(wpos);
	vec3 face = normalize(cross(dx, dy));
	face *= sign(dot(face, normal));
	vec3 r1 = cross(dy, face); vec3 r2 = cross(face, dx);
	float det = dot(dx, r1);
	vec3 gradient = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	return normalize(normal - gradient * strength / max(abs(det), 0.000001));
}

// The scree scan, greyed towards the rock it broke from.
vec4 debris_scan(vec3 uv, vec3 weights, vec3 dx, vec3 dy) {
	vec4 debris = surface_color_grad(1.0, uv, weights, dx, dy);
	float luma = dot(debris.rgb, vec3(0.2126, 0.7152, 0.0722));
	debris.rgb = mix(vec3(luma), debris.rgb, 0.18) * vec3(0.90, 0.97, 1.03);
	return debris;
}

float height_blend(float bed, float deposit, float coverage) {
	vec2 relief = vec2(bed * 0.36 + 1.0 - coverage, deposit * 0.36 + coverage);
	vec2 weight = max(relief - max(relief.x, relief.y) + 0.18, vec2(0.0));
	return weight.y / max(0.001, weight.x + weight.y);
}

// What the soil holds decides the turf: hollows, drainage lines and river banks
// stay lush, crests and banks facing the sun dry to thin straw, and broad soil
// differences part one pasture from the next even where the ground lies flat.
// Atmosphere.meadow_moisture() repeats this for the grass clumps; keep them alike.
float meadow_moisture(vec2 p, vec4 surface, vec3 geometric, float slope, vec2 warp, float rise) {
	float hollow = clamp((surface.g - 0.5) * 5.0, -1.0, 1.0);
	float damp = smoothstep(0.04, 0.5, surface.a);
	vec2 sun_ground = sun_direction.xz / max(length(sun_direction.xz), 0.001);
	float sunward = dot(geometric.xz, sun_ground);
	vec2 q = p + (warp - 0.5) * 260.0;
	float soil = texture(detail_tex, q / 1900.0 + 0.27).r * 0.65 + texture(detail_tex, q / 560.0 + 0.61).r * 0.35;
	// (soil thins on the hills above the valley floor)
	float thin = smoothstep(10.0, 55.0, rise) * 0.35;
	return clamp(0.62 + hollow * 0.32 + damp * 0.42 - sunward * 1.5 - slope * 0.2 + (soil - 0.5) * 1.3 - thin, 0.0, 1.0);
}

// Pasture is photographed at three scales: a drone survey of grazed grassland
// over 90 and 230 m for the patterns one field makes, and leafy blades and dry
// turf at 2 m. Each is drawn twice, turned against itself, so no repeat lines up
// into rows. Damp ground takes the survey's green with the leafy scan's light and
// shade; thin dry turf shows through first where its own relief stands highest.
vec3 survey_grass(vec2 uv) {
	// (only its broad colour: read sharp, the stones' dark rims and the paler
	// ones that pass the test below still drew rings like flagstones in the turf;
	// the blades and the turf scan give the fine detail)
	vec3 here = scan_linear(texture(material_colors, vec3(uv, 7.0), 4.0).rgb);
	vec3 around = scan_linear(texture(material_colors, vec3(uv, 7.0), 6.0).rgb);
	vec3 lum = vec3(0.2126, 0.7152, 0.0722);
	float bright = dot(here, lum) / max(dot(around, lum), 0.0001);
	return mix(here, around, smoothstep(1.08, 1.5, bright));
}

vec3 meadow_color(vec2 p, float moisture, float blend) {
	vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// (the survey scaled to the leafy scan's mean light, for its light and shade)
	vec3 blades_a = scan_linear(texture(material_colors, vec3(p * 0.5, 7.0)).rgb) * (0.2445 / 0.0747);
	vec3 blades_b = scan_linear(texture(material_colors, vec3(turned * 0.43 + 0.37, 7.0)).rgb) * (0.2445 / 0.0747);
#else
	vec3 blades_a = scan_linear(texture(meadow_grass, p * 0.5).rgb);
	vec3 blades_b = scan_linear(texture(meadow_grass, turned * 0.43 + 0.37).rgb);
#endif
	float light_a = dot(blades_a, vec3(0.2126, 0.7152, 0.0722));
	float light_b = dot(blades_b, vec3(0.2126, 0.7152, 0.0722));
	float blades = mix(light_a, light_b, height_blend(light_a * 2.5, light_b * 2.5, blend));
	vec4 turf_a = texture(material_colors, vec3(p * 0.5, 6.0));
	vec4 turf_b = texture(material_colors, vec3(turned * 0.47 + 0.61, 6.0));
	float turf_mix = height_blend(turf_a.a, turf_b.a, blend);
	vec3 turf = scan_linear(mix(turf_a.rgb, turf_b.rgb, turf_mix));
	float turf_relief = mix(turf_a.a, turf_b.a, turf_mix);
	// (the survey's stones, a metre across at this scale and pale, are its grass
	// round them instead: blown up from a drone's height they read as blurred
	// white blots strewn on the field, the same blots every 90 m)
	vec3 survey_a = survey_grass(p / 90.0);
	vec3 survey_b = survey_grass(turned / 230.0 + 0.19);
	vec3 survey = survey_a * 0.6 + survey_b * 0.4;
	// (the scans' mean linear luminance: leafy grass 0.2445, the survey 0.0747)
	vec3 lush = survey * vec3(0.85, 1.15, 1.8) * pow(max(blades, 0.0) / 0.2445, 0.75);
	float grazing = dot(survey, vec3(0.2126, 0.7152, 0.0722)) / 0.0747;
	vec3 cured = turf * vec3(0.72, 0.8, 0.74) * mix(1.0, grazing, 0.5);
	// Where the dry turf breaks through is the soil's doing, in drifts a metre
	// or two across over two noises that never repeat in step; the scan's own
	// high spots (which repeat every 2 m, a pale spot in the same place in each
	// tile) only rag their edges.
	float drift = texture(detail_tex, p / 17.0 + 0.47).r * 0.6 + texture(detail_tex, turned / 41.0 + 0.13).r * 0.4;
	float dry_height = mix(turf_relief, smoothstep(0.3, 0.7, drift), 0.7);
	return mix(lush, cured, height_blend(blades * 1.6, dry_height, 1.0 - moisture));
}

// Fine rounded grains share the sand's warm palette; mountain scree reads as giant chips here.
vec3 shore_gravel_color(vec2 p) {
	vec3 scan = texture(material_colors, vec3(p * 0.65, 5.0)).rgb;
	if (OUTPUT_IS_SRGB) {
		scan = mix(scan / 12.92, pow((scan + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), scan));
	}
	float luma = dot(scan, vec3(0.2126, 0.7152, 0.0722));
	return mix(vec3(luma), scan, 0.4) * vec3(1.12, 1.09, 1.02);
}

// A surface normal opposes the height gradient: the far side of a rut
// rises out of the depression, so its normal points back into the rut.
vec3 track_normal(vec3 base, vec2 outward, float slope, float coverage) {
	return normalize(base - vec3(outward.x, 0.0, outward.y) * slope * coverage);
}

void fragment() {
	vec2 p = wpos.xz;
	if (texture(trench_mask, (p + __MAP_HALF__) / __MAP_SIZE__).r > 0.5) {
		discard;
	}
	// The sun's shadow map wants only where the ground is, and the trench cut
	// above is all of that. Its colour work below (which the trench
	// discard keeps from being dropped as unused) cost ~4 ms a frame on High
	// drawn again into each shadow cascade.
	if (!IN_SHADOW_PASS) {
		float b = texture(biome_tex, (p + __BIOME_HALF__) / __BIOME__).r;
		float d1 = texture(detail_tex, p / 41.0).r;
		float d2 = texture(detail_tex, p / 7.0 + 0.37).r;
		float d3 = texture(detail_tex, p / 1.7 + 0.71).r;
		// (the edge of bare ground frays: the turf creeps out over it in tongues
		// and tussocks and gives up in scabs and hoof-sized holes, not a clean line)
		float dirt_m = smoothstep(0.62, 0.74, b + (d1 - 0.5) * 0.18 + (d2 - 0.5) * 0.09 + (d3 - 0.5) * 0.05);
		float dry_m = smoothstep(0.42, 0.66, d1 * 0.55 + b * 0.55);
		vec3 grass = mix(grass_a, grass_b, smoothstep(0.25, 0.75, d2));
		vec3 col = mix(grass, dry, dry_m * 0.7);
		vec3 soil = mix(dirt, mud, smoothstep(0.3, 0.8, d1) * 0.6);
		soil *= 0.9 + 0.2 * d2;
		col = mix(col, soil, dirt_m);
		col *= 0.9 + 0.2 * d3;
		float edge = max(abs(p.x), abs(p.y));
		puddle = wet * smoothstep(0.6, 0.66, d1 * 0.7 + d2 * 0.3 + dirt_m * 0.12);
		col *= 1.0 - wet * 0.3;
		col = mix(col, col * 0.35 + vec3(0.01, 0.012, 0.015), puddle);
		// the shore: sand along the sea, a muddy bank along fresh water, the
		// bed darker and wet under the water
		vec4 wm = texture(water_mask, (p + __MAP_HALF__) / __MAP_SIZE__);
		if (abs(p.x) >= __MAP_HALF__ || abs(p.y) >= __MAP_HALF__) {
			wm = scenery_sea_mask(p, sea_x);
			if (wm.a < 0.5 && wm.g <= 0.0) { wm = scenery_river_mask(p); }
			// The broad coastal slope can stand well above the water mask below it.
			wm *= 1.0 - smoothstep(0.0, 6.0, wpos.y);
		}
		// (linear colours, like the rest: pale sand, dark wet mud)
		vec3 sand = vec3(0.38, 0.31, 0.19) * (0.88 + 0.24 * d2) * (0.92 + 0.16 * d3);
		vec3 bank = mix(vec3(0.04, 0.032, 0.021), vec3(0.068, 0.054, 0.035), d3) * (0.9 + 0.2 * d2);
		// a river's bank is no kerb of mud a set width wide: here the turf comes
		// down to the water, there the bank is bare for metres. And the mud is dark
		// only where it's wet, a hand's breadth above the water: higher up it dries
		// pale, silt with gravel washed out of it lying in drifts
		float fresh = 1.0 - wm.b;
		float over = wpos.y - (-0.450);
		float ragged = wm.g + fresh * smoothstep(0.0, 0.3, wm.g) * (1.0 - wm.a) * ((d1 - 0.5) * 1.1 + (d2 - 0.5) * 0.5);
		float damp = 1.0 - smoothstep(0.02, 0.14, over + (d2 - 0.5) * 0.1 + (d3 - 0.5) * 0.06);
		vec3 silt = vec3(0.09, 0.073, 0.048) * (0.85 + 0.3 * d3);
		float pebbles = smoothstep(0.6, 0.72, texture(detail_tex, p / 0.55 + 0.23).r) * smoothstep(0.4, 0.65, texture(detail_tex, p / 9.0 + 0.61).r);
		silt = mix(silt, vec3(0.15, 0.14, 0.125) * (0.7 + 0.6 * d3), pebbles * 0.7);
		bank = mix(silt, bank, damp * 0.7);
		vec3 shore_col = mix(bank, sand, wm.b);
		// (a beach is sand from the water to where the turf begins, and that edge frays)
		float beach = smoothstep(0.08, 0.3, wm.g + (d1 - 0.5) * 0.14 + (d2 - 0.5) * 0.06);
		col = mix(col, shore_col, mix(beach, smoothstep(0.42, 0.85, ragged), fresh));
		// the sand the surf runs over stays dark and wet
		// (as far up the beach as the last big wave reached: a line that follows the
		// sand's own height, uneven where the sand is, not the map's squares)
		float dry_side = smoothstep(-0.2, -0.02, wpos.y - (-0.450));
		// (soaked to a line, scalloped as the last waves' tongues left it; only damp,
		// and paling, for a few strides above)
		float wet_line = 0.275 + 0.03 * sin(p.y * 0.41 + 1.0) * sin(p.y * 0.13 + 2.0) + (d2 - 0.5) * 0.024 + (d3 - 0.5) * 0.012;
		float soaked = 1.0 - smoothstep(wet_line - 0.012, wet_line + 0.016, over);
		float dampish = 1.0 - smoothstep(0.26, 0.5, over + (d2 - 0.5) * 0.16 + (d3 - 0.5) * 0.08);
		float wet_sand = smoothstep(0.05, 0.75, wm.g + (d2 - 0.5) * 0.3) * wm.b * dry_side * (0.3 * dampish + 0.7 * soaked);
		col *= 1.0 - wet_sand * (0.38 + 0.08 * d3);
		// and where a breaker has just run back off it the sand shines, a film of
		// water on it that sinks away before the next comes
		float film = wm.b * dry_side * swash_film(p, wpos.y, surf_coast, water_time);
		col *= 1.0 - film * 0.22;
		// (and the froth along the wave's edge as it runs up and draws back,
		// broken, never a ruled line)
		// (a hand's breadth wide across the sand whatever its slope: where the
		// beach lies dead flat a rim drawn by height alone floods whole squares
		// of the height grid white. And the sand's grain moves it in and out.)
		vec2 sw_edge = swash_edge(p, wpos.y + (d2 - 0.5) * 0.016 + (d3 - 0.5) * 0.008, surf_coast, water_time);
		float sw_fall = length(vec2(dFdx(sw_edge.x), dFdy(sw_edge.x))) / max(length(fwidth(p)) * 0.7, 0.0001);
		float sw_off = sw_edge.x / max(sw_fall, 0.008);
		float sw_rim = max(1.0 - smoothstep(0.03, 0.13, abs(sw_off)), (1.0 - smoothstep(0.0, 0.6, -sw_off)) * step(sw_off, 0.0) * 0.3);
		float sw_froth = wm.b * dry_side * sw_rim * sw_edge.y * smoothstep(0.25, 0.6, d2 * 0.6 + d3 * 0.4);
		col = mix(col, vec3(0.72, 0.74, 0.74), sw_froth * 0.85);
		// (the water over it darkens the sea's sand as it deepens: see WaterView)
		// (the sea's by how deep the sand lies under it, so the change follows the
		// waterline and not the map's squares)
		// (a river's bed is silt and gravel with weed on it in dark patches: pale
		// enough to show through the shallows along the bank, WaterView)
		vec3 river_bed = mix(silt * 0.75, vec3(0.03, 0.045, 0.018), smoothstep(0.42, 0.85, d2 * 0.45 + d1 * 0.35 + d3 * 0.2) * 0.55);
		col = mix(col, mix(river_bed, shore_col * 0.85, wm.b), wm.a * mix(smoothstep(-0.02, 0.1, -over), smoothstep(0.0, 0.35, -0.450 - wpos.y), wm.b));
		// (and the sea's bed is not one sheet of sand: weed and stones lie on it in
		// dark patches, from a stride's depth down)
		float weedy = wm.b * wm.a * smoothstep(0.35, 0.9, -0.450 - wpos.y) * smoothstep(0.52, 0.72, d1 * 0.55 + d2 * 0.3 + d3 * 0.15);
		col = mix(col, vec3(0.035, 0.05, 0.03) * (0.8 + 0.4 * d3), weedy * 0.75);
		// shell holes: churned dark earth in the bowl, dry thrown soil on the rim
		// The playable height and its undug geology share a texel. The scenery
		// beyond the boundary is never dug, so both heights there are the same.
		bool outside = edge >= __MAP_HALF__;
		vec2 heights;
		if (outside) {
			heights = vec2(backdrop(p));
		} else {
			heights = terrain_heights(deform_tex, (p + __MAP_HALF__) / __MAP_SIZE__);
		}
		float here = heights.x;
		float geology = heights.y;
		float hd = here - geology;
		float bowl = smoothstep(-0.03, -0.35, hd) * (1.0 - wm.g);
		float lip = smoothstep(0.02, 0.12, hd) * (1.0 - wm.g);
		// (linear colours: freshly turned earth is dark, the bottom blackened)
		vec3 churn = mix(vec3(0.042, 0.032, 0.023), vec3(0.075, 0.056, 0.038), d3) * (0.85 + 0.3 * d2);
		col = mix(col, churn, clamp(bowl * 1.1, 0.0, 1.0));
		col = mix(col, vec3(0.018, 0.016, 0.014), smoothstep(-0.3, -0.75, hd) * 0.55 * (1.0 - wm.g));
		col = mix(col, mix(dirt, vec3(0.085, 0.066, 0.047), 0.6) * (0.85 + 0.3 * d3), lip * 0.75);
		// Sample distant slopes across their mesh spacing, not within one height texel.
		float normal_step = edge >= __MAP_HALF__ ? 16.0 : 1.0;
		float rx = (dfm(p + vec2(normal_step, 0.0)) - dfm(p - vec2(normal_step, 0.0))) / (2.0 * normal_step);
		float rz = (dfm(p + vec2(0.0, normal_step)) - dfm(p - vec2(0.0, normal_step))) / (2.0 * normal_step);
		vec2 ground_gradient = vec2(rx, rz);
		if (terrain_detail && outside) {
			// Distant crags finer than the scenery mesh still catch the light, and break
			// the snow and bare rock on steep faces into ribs and gullies.
			float crag_steep = smoothstep(0.25, 0.8, length(vec2(rx, rz)));
			if (crag_steep > 0.0) {
				float c0 = scenery_crags(p * 3.0);
				rx += (scenery_crags((p + vec2(6.0, 0.0)) * 3.0) - c0) * 2.0 * crag_steep;
				rz += (scenery_crags((p + vec2(0.0, 6.0)) * 3.0) - c0) * 2.0 * crag_steep;
			}
		}
		float slope = length(vec2(rx, rz));
		// Standing water cannot flatten the normals of a steep cliff.
		puddle *= 1.0 - smoothstep(0.08, 0.25, slope);
		vec3 geometric = normalize(vec3(-rx, 1.0, -rz));
		vec3 weights = pow(abs(geometric), vec3(4.0));
		weights /= weights.x + weights.y + weights.z;
		// Metre-scale scree and broad bedrock share a palette, rather than fading into grey noise.
		vec2 warp = vec2(texture(detail_tex, p / 5000.0).r, texture(detail_tex, p / 5000.0 + 0.43).r);
		float region = smoothstep(0.25, 0.72, texture(detail_tex, p / 2300.0 + warp * 0.35).r);
		float patch = smoothstep(0.30, 0.68, texture(detail_tex, p / 620.0 + warp * 0.18).r);
		float seams = texture(detail_tex, vec2(p.x * 0.0005 + p.y * 0.00025, wpos.y * 0.0018) + warp * 0.12).r;
		// Warp the projection in three dimensions so the same slab does not repeat up every face.
		vec3 fracture_warp = vec3(
			texture(detail_tex, wpos.zy / 900.0 + 0.17).r,
			texture(detail_tex, wpos.xz / 1100.0 + 0.53).r,
			texture(detail_tex, wpos.xy / 800.0 + 0.81).r) - vec3(0.5);
		vec3 rock_uv = (wpos + fracture_warp * 22.0) / 48.0;
		vec3 scree_uv = wpos / 16.0 + 0.37;
		vec3 moss_uv = wpos / 18.0;
		vec4 moss_sample = surface_color(2.0, moss_uv, weights);
		float macro = texture(detail_tex, p / 190.0 + 0.19).r;
		vec4 surface = texture(surface_bake, (p + __MAP_HALF__) / __MAP_SIZE__);
		vec3 habitat_bake = surface.rgb;
		float flow = surface.a;
		vec3 scenery = texture(scenery_bake, (p + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0)).rgb;
		if (edge >= __MAP_HALF__) {
			habitat_bake = scenery;
			flow = texture(backdrop_tex, (p + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0)).g;
		}
		float shelter = smoothstep(0.48, 0.68, habitat_bake.g);
		// Loose debris persists below rock walls, especially in concave sheltered ground.
		float talus = smoothstep(0.12, 0.45, slope) * (1.0 - smoothstep(0.85, 1.5, slope));
		talus *= smoothstep(4.0, 22.0, geology) * (1.0 - smoothstep(snow_line * 0.65, snow_line, geology));
		talus *= smoothstep(0.25, 0.72, shelter * 0.55 + patch * 0.25 + macro * 0.2);
		float drainage = texture(detail_tex, p / 310.0 + vec2(warp.y, warp.x) * 0.7).r;
		talus *= smoothstep(0.40, 0.66, drainage + (macro - 0.5) * 0.32);
		float alpine_soil = clamp(0.52 + (habitat_bake.g - 0.5) * 1.3 + geometric.z * 0.18 - slope * 0.14, 0.0, 1.0);
		float local_snow_line = max(abs(p.x), abs(p.y)) >= __MAP_HALF__ ? max(150.0, snow_line * 1.5) : snow_line;
		// Most of a lowland battlefield is turf with no rock showing through it: there
		// the rock and scree scans (eight reads of the texture array, and three times
		// that on a slope) would be read only to be mixed away. Where even the
		// highest-standing rock could not reach the cover below (cover under 0.04:
		// no bare rock, no stones on the shoulders), no talus lies, no old snow can
		// lie and no fresh snow has fallen, they are left unread. Those bounds are
		// the formulas below at their extremes, so the ground looks exactly the same;
		// the gate follows the land, so whole tiles of pixels take one side of it.
		bool rocky = snow_cover > 0.0 || talus > 0.04 || geology > local_snow_line - 90.0
			|| slope + smoothstep(0.0, snow_line, geology) * 0.32 + (0.5 - alpine_soil) * 0.32 + (patch - 0.5) * 0.24 > 0.1;
		vec4 rock_sample = vec4(0.5);
		vec4 scree_sample = vec4(0.5);
		vec3 secondary_uv = rock_uv * 2.31 + vec3(0.37, 0.61, 0.23);
		float secondary_mix = smoothstep(0.25, 0.72, patch) * 0.55;
		// Up close a third, finer pass of the same rock brings back the cracks and grain
		// a 48 m scan blurs away; it fades out before it could shimmer at distance.
		float near_rock = terrain_detail ? 1.0 - smoothstep(60.0, 160.0, distance(CAMERA_POSITION_WORLD, wpos)) : 0.0;
		vec3 fine_uv = rock_uv * 6.5 + vec3(0.13, 0.47, 0.71);
		// (the reads' screen derivatives, taken where every pixel runs: the secondary
		// and fine passes are the rock's own coordinate scaled)
		vec3 rock_dx = dFdx(rock_uv), rock_dy = dFdy(rock_uv);
		vec3 scree_dx = dFdx(scree_uv), scree_dy = dFdy(scree_uv);
		if (rocky) {
			rock_sample = surface_color_grad(0.0, rock_uv, weights, rock_dx, rock_dy);
			if (terrain_detail) {
				rock_sample = mix(rock_sample, surface_color_grad(0.0, secondary_uv, weights, rock_dx * 2.31, rock_dy * 2.31), secondary_mix);
			}
			if (near_rock > 0.001) {
				vec4 fine = surface_color_grad(0.0, fine_uv, weights, rock_dx * 6.5, rock_dy * 6.5);
				float coarse_light = max(dot(rock_sample.rgb, vec3(0.2126, 0.7152, 0.0722)), 0.02);
				float fine_light = dot(fine.rgb, vec3(0.2126, 0.7152, 0.0722)) / coarse_light;
				rock_sample.rgb *= mix(1.0, clamp(fine_light, 0.6, 1.5), 0.45 * near_rock);
				rock_sample.a = mix(rock_sample.a, fine.a, 0.3 * near_rock);
			}
			scree_sample = debris_scan(scree_uv, weights, scree_dx, scree_dy);
		}
		// Tilted beds break across the face; sheltered seams weather darker than exposed ribs.
		float bedding = sin(wpos.y * 0.32 + p.x * 0.045 + p.y * 0.025 + (seams - 0.5) * 12.0);
		float mineral = smoothstep(0.2, 0.85, bedding) * smoothstep(0.28, 0.65, patch);
		float weathered = smoothstep(0.32, 0.72, seams * 0.55 + patch * 0.25 + shelter * 0.20);
		float scree = clamp((1.0 - smoothstep(0.3, 1.15, slope)) * mix(0.15, 0.95, patch)
			+ shelter * patch * 0.35, 0.0, 1.0);
		talus *= height_blend(rock_sample.a, scree_sample.a, 0.65);
		scree = max(scree, talus);
		float stone = dot(rock_sample.rgb, vec3(0.2126, 0.7152, 0.0722));
		vec3 rock = mix(vec3(stone), rock_sample.rgb, 0.45) * vec3(1.04, 1.10, 1.18);
		rock = mix(rock, scree_sample.rgb * vec3(1.04, 1.06, 1.07), scree * 0.7);
		// (the same rock near and far: a broad cool-to-warm shift, not beige hills before grey ranges)
		rock *= mix(vec3(0.56, 0.62, 0.7), vec3(0.84, 0.82, 0.8), region);
		rock *= mix(1.12, 0.65, weathered);
		rock = mix(rock, scree_sample.rgb * vec3(1.01, 1.04, 1.07), talus * 0.8);
		rock = mix(rock, rock * vec3(1.45, 1.40, 1.29), mineral * 0.65);
		rock *= mix(0.86, 1.14, smoothstep(0.25, 0.75, macro));
		// Weathering follows the baked downhill catchments rather than arbitrary stripes.
		float runoff = smoothstep(0.1, 0.65, flow);
		runoff *= smoothstep(0.55, 1.2, slope) * mix(0.25, 0.85, patch);
		rock *= mix(vec3(1.0), vec3(0.56, 0.61, 0.63), runoff);
		rock_damp = smoothstep(0.12, 0.7, flow) * 0.7;
		rock_damp *= mix(0.42, 1.0, shelter) * smoothstep(0.35, 1.0, slope);
		rock_damp *= 1.0 - smoothstep(snow_line * 0.75, snow_line * 1.1, geology);
		rock *= mix(vec3(1.0), vec3(0.27, 0.34, 0.38), rock_damp);
		float rock_height = mix(rock_sample.a, scree_sample.a, scree * 0.7);
		float grass_detail = dot(moss_sample.rgb, vec3(0.2126, 0.7152, 0.0722));
		float alpine_dry = smoothstep(0.25, 0.85, 1.0 - alpine_soil + (patch - 0.5) * 0.12);
		vec3 moss = mix(vec3(0.05, 0.078, 0.025), vec3(0.115, 0.12, 0.06), alpine_dry) * (0.60 + grass_detail * 1.6);
		// Broad soil pockets connect the meadow colours; fine noise only supplies texture.
		float meadow = smoothstep(0.25, 0.72, region * 0.15 + patch * 0.2 + alpine_soil * 0.65);
		float turf = (1.0 - smoothstep(0.35, 0.9, slope)) * (1.0 - smoothstep(0.65, 1.0, geology / max(snow_line, 1.0)));
		vec3 dry_turf = vec3(0.135, 0.132, 0.065) * (0.65 + grass_detail * 1.3);
		vec3 rich_turf = moss * vec3(0.88, 1.0, 0.91);
		moss = mix(moss, mix(dry_turf, rich_turf, meadow), turf * 0.72);
		moss *= mix(0.93, 1.07, patch);
		float meadow_turf = turf * (1.0 - dirt_m);
		if (meadow_turf > 0.001) {
			float moisture = meadow_moisture(p, vec4(habitat_bake, flow), geometric, slope, warp, geology);
			float turn = smoothstep(0.3, 0.7, texture(detail_tex, p / 23.0 + 0.11).r);
			moss = mix(moss, meadow_color(p, moisture, turn), meadow_turf * 0.9);
		}
		// Mud lies where the biome map slows the men down (TerrainMap's MUD): rutted, puddled soil.
		float mud_cover = smoothstep(0.35, 1.0, dirt_m) * turf;
		// (close by it reads as a bog; from high above, as a darker patch of grass)
		mud_cover *= 1.0 - 0.55 * smoothstep(120.0, 600.0, distance(CAMERA_POSITION_WORLD, wpos));
		if (mud_cover > 0.001) {
			vec2 rut_uv = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 20.0;
			vec4 rutted = texture(material_colors, vec3(rut_uv, 8.0));
			// The scan's light and shade over dark wet soil: its dried pale tracks would read as brick.
			float rut_light = dot(scan_linear(rutted.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.1329;
			vec3 mud_scan = vec3(0.072, 0.06, 0.042) * pow(clamp(rut_light, 0.3, 1.6), 0.6);
			moss = mix(moss, mud_scan, height_blend(0.5, 1.0 - rutted.a, mud_cover * 0.7));
		}
		// Low ground holds the water: where the land dips a hand or more below the
		// ground a few metres round (the landform's own hollows, not shell holes) the
		// turf is trodden to dark, damp mud, and in rain it fills to a puddle.
		// Grass.ChunkJob.hollow() keeps the grass clumps out of the same places.
		float hollow = 0.0;
		if (edge < __MAP_HALF__ - 8.0) {
			vec2 sink_uv = (p + __MAP_HALF__) / __MAP_SIZE__;
			float sink_r = 6.0 / __MAP_SIZE__;
			float sink = (terrain_geology(deform_tex, sink_uv + vec2(sink_r, 0.0)) + terrain_geology(deform_tex, sink_uv - vec2(sink_r, 0.0))
				+ terrain_geology(deform_tex, sink_uv + vec2(0.0, sink_r)) + terrain_geology(deform_tex, sink_uv - vec2(0.0, sink_r))) * 0.25 - geology;
			hollow = smoothstep(0.05, 0.16, sink + (d1 - 0.5) * 0.06 + (texture(detail_tex, p / 3.1 + 0.83).r - 0.5) * 0.04)
				* (1.0 - smoothstep(0.04, 0.1, slope)) * turf * (1.0 - wm.g);
		}
		if (hollow > 0.001) {
			vec4 sump = texture(material_colors, vec3(mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) * p / 14.0 + 0.71, 8.0));
			float sump_light = dot(scan_linear(sump.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.1329;
			vec3 sump_mud = vec3(0.05, 0.042, 0.03) * pow(clamp(sump_light, 0.3, 1.6), 0.5);
			moss = mix(moss, sump_mud, height_blend(moss_sample.a, 1.0 - sump.a, hollow * 0.85));
			puddle = max(puddle, wet * smoothstep(0.35, 0.8, hollow));
		}
		vec3 moss_n;
		vec2 moss_data = surface_data(2.0, moss_uv, weights, geometric, moss_n);
		vec3 rock_n = geometric;
		vec2 rock_data = vec2(1.0, 0.9);
		if (rocky) {
			vec3 scree_n;
			rock_data = surface_data_grad(0.0, rock_uv, weights, geometric, rock_dx, rock_dy, rock_n);
			if (terrain_detail) {
				vec3 secondary_n;
				vec2 secondary_data = surface_data_grad(0.0, secondary_uv, weights, geometric, rock_dx * 2.31, rock_dy * 2.31, secondary_n);
				rock_data = mix(rock_data, secondary_data, secondary_mix);
				rock_n = normalize(mix(rock_n, secondary_n, secondary_mix));
			}
			if (near_rock > 0.001) {
				vec3 fine_n;
				surface_data_grad(0.0, fine_uv, weights, geometric, rock_dx * 6.5, rock_dy * 6.5, fine_n);
				rock_n = normalize(mix(rock_n, fine_n, 0.4 * near_rock));
			}
			vec2 scree_data = surface_data_grad(1.0, scree_uv, weights, geometric, scree_dx, scree_dy, scree_n);
			rock_data = mix(rock_data, scree_data, scree * 0.7);
			rock_n = normalize(mix(rock_n, scree_n, scree * 0.7));
		}
		// Steep faces carry rain-cut gullies: an offline erosion bake whose channels run
		// down the texture's v axis, which the side projections map to world up, so on
		// any face they run downhill and branch as they gather, near and far.
		float gully_face = terrain_detail ? smoothstep(0.55, 1.15, slope) : 0.0;
		if (gully_face > 0.001) {
			// (channels some 15-30 m apart on the far ranges, a few metres on a near crag)
			float gully_scale = edge >= __MAP_HALF__ ? 450.0 : 90.0;
			vec2 side = vec2(weights.x, weights.z) / max(weights.x + weights.z, 0.0001);
			vec3 gully_p = wpos / gully_scale + vec3(0.31, 0.0, 0.17);
			vec4 across_x = surface_scan(vec3(gully_p.zy, 9.0));
			vec4 across_z = surface_scan(vec3(gully_p.xy, 9.0));
			// (the side projections as surface_data builds them, with the channel walls steepened)
			vec2 nx = (across_x.rg * 2.0 - 1.0) * 2.0;
			vec2 nz = (across_z.rg * 2.0 - 1.0) * 2.0;
			vec3 gully_n = normalize(vec3(geometric.x, geometric.y + nx.y, geometric.z + nx.x) * side.x
				+ vec3(geometric.x + nz.x, geometric.y + nz.y, geometric.z) * side.y);
			rock_n = normalize(mix(rock_n, gully_n, 0.85 * gully_face));
			// (the bake's shade runs 0.55 in the channels to 1.0 on the ribs between)
			float rib = clamp((across_x.b * side.x + across_z.b * side.y - 0.55) / 0.45, 0.0, 1.0);
			rock *= mix(1.0, 0.45 + 0.85 * rib, 0.8 * gully_face);
		}
		float elevation = smoothstep(0.0, snow_line, geology);
		vec3 baked = habitat_bake;
		terrain_sun = min(baked.b, scenery.b);
		float cavity = (baked.g - 0.5) * 2.0;
		float sky = baked.r;
		float cover = smoothstep(0.18, 1.05, slope + elevation * 0.32 + (0.5 - alpine_soil) * 0.32
			+ (patch - 0.5) * 0.24 + (rock_height - 0.5) * 0.35);
		cover = max(cover, talus * 0.95);
		float exposed = height_blend(moss_sample.a, rock_height, cover);
		// Turf thins into rock over a few metres rather than stopping at a line.
		exposed = mix(exposed, smoothstep(0.15, 0.85, cover), 0.35);
		// Shoulders and aprons below the crags: grazed grass broken by stones (the drone
		// survey), so pasture turns to rock through stony ground rather than at a line.
		// The slope over twenty metres: ledges and benches on a crag read as part of it.
		// (the distant ranges' faces are read over forty, their mesh being coarser)
		float wide_step = edge >= __MAP_HALF__ ? 40.0 : 10.0;
		// (kept: the snow reads the lie of the land from them too, SnowLie)
		vec4 around = vec4(dfm(p + vec2(wide_step, 0.0)), dfm(p - vec2(wide_step, 0.0)), dfm(p + vec2(0.0, wide_step)), dfm(p - vec2(0.0, wide_step)));
		float wide = length(vec2(around.x - around.y, around.z - around.w)) / (2.0 * wide_step);
		// Ledges among the crags hold only thin turf between stones, not lush lawn.
		float ledge = smoothstep(0.35, 0.75, wide) * smoothstep(8.0, 20.0, geology);
		float stony = max(smoothstep(0.04, 0.35, cover), ledge) * (1.0 - exposed);
		if (terrain_detail && stony > 0.001) {
			vec4 shoulder = texture(material_colors, vec3(mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) * p / 45.0 + 0.53, 7.0));
			vec3 stones = scan_linear(shoulder.rgb) * vec3(0.92, 1.08, 1.5);
			moss = mix(moss, stones, height_blend(moss_sample.a, shoulder.a, stony * 0.85));
		}
		// Needle litter and sheltered undergrowth connect the same stands as the tree cards.
		float wood_floor = 0.0;
		if (terrain_detail) {
			float woodland;
			if (max(abs(p.x), abs(p.y)) >= __MAP_HALF__) {
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
				woodland = 0.0;
	#else
				woodland = texture(forest_cover, (p + __MAP_HALF__ + 1400.0) / (__MAP_SIZE__ + 2800.0)).r;
				woodland *= forest_habitat(p, geology, slope);
	#endif
			} else {
				vec2 half_texel = 0.5 / vec2(textureSize(biome_tex, 0));
				woodland = woodland_ready ? texture(biome_tex, clamp((p + __MAP_HALF__) / __MAP_SIZE__, half_texel, 1.0 - half_texel)).g : 0.0;
				woodland *= 1.0 - smoothstep(0.35, 0.8, slope);
				woodland *= 0.82 + (d2 - 0.5) * 0.32;
			}
			if (woodland > 0.001) {
				vec3 litter_uv = wpos / 3.0;
				vec4 litter = surface_color(4.0, litter_uv, weights);
				vec3 litter_n;
				vec2 litter_data = surface_data(4.0, litter_uv, weights, geometric, litter_n);
				float litter_blend = height_blend(moss_sample.a, litter.a, woodland * 0.9);
				float litter_luma = dot(litter.rgb, vec3(0.2126, 0.7152, 0.0722));
				vec3 floor_color = mix(vec3(litter_luma), litter.rgb, 0.6) * vec3(0.36, 0.36, 0.28);
				floor_color = mix(floor_color, moss * 0.7, smoothstep(0.48, 0.72, d2) * 0.45);
				moss = mix(moss, floor_color, litter_blend);
				moss_data = mix(moss_data, litter_data, litter_blend);
				moss_n = normalize(mix(moss_n, litter_n, litter_blend));
			}
			exposed *= 1.0 - woodland * 0.85;
			wood_floor = woodland;
		} else if (max(abs(p.x), abs(p.y)) < __MAP_HALF__) {
			// Keep shaded woodland soil when the expensive terrain layers are disabled.
			vec2 half_texel = 0.5 / vec2(textureSize(biome_tex, 0));
			float woodland = woodland_ready ? texture(biome_tex, clamp((p + __MAP_HALF__) / __MAP_SIZE__, half_texel, 1.0 - half_texel)).g : 0.0;
			woodland *= 1.0 - smoothstep(0.35, 0.8, slope);
			moss = mix(moss, mix(vec3(0.055, 0.043, 0.025), moss * 0.55, d2), woodland * 0.85);
			exposed *= 1.0 - woodland * 0.85;
			wood_floor = woodland;
		}
		// Gullies drop their load where they reach gentler ground: pale fans of washed
		// soil and gravel below the crags, as on any eroded hillside.
		float fan = smoothstep(0.08, 0.42, flow) * smoothstep(7.0, 16.0, geology)
			* smoothstep(0.12, 0.3, slope) * (1.0 - smoothstep(0.65, 0.95, slope));
		// Below a crag, where the ground eases off under steeper rock and turns concave,
		// fallen stone piles into pale talus aprons.
		float foot = smoothstep(0.04, 0.25, wide - slope) * smoothstep(0.3, 0.7, wide) * smoothstep(0.0, 0.3, cavity) * smoothstep(5.0, 12.0, geology);
		fan = max(fan, foot) * (1.0 - exposed);
		if (terrain_detail && fan > 0.001) {
			// (a fan can spread out below a crag onto turf the rock never reaches)
			if (!rocky) {
				scree_sample = debris_scan(scree_uv, weights, scree_dx, scree_dy);
			}
			vec3 silt = scan_linear(texture(material_colors, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 20.0 + 0.4, 8.0)).rgb);
			vec3 wash = mix(scree_sample.rgb * vec3(0.95, 0.97, 1.0), silt * vec3(0.82, 0.86, 0.9), 0.3);
			moss = mix(moss, wash, height_blend(moss_sample.a, scree_sample.a, fan * 0.8));
		}
		// Roads are the ground's own, not a strip laid over it: the road map (each
		// texel's nearness to a road in the biome texture's blue, and in its alpha
		// whether that road is gravelled, packed by the grass job) says where wheels
		// have worn the turf away, and the scans' heights decide, stone by stone,
		// where the meadow takes it back. The sides' supply routes are bare earth:
		// two wheel ruts a few centimetres deep with a crown of grass between them.
		// The country roads are gravel over packed fines: two lanes of wheel paths
		// pressed smooth, loose stone banked on the crown and swept to the
		// shoulders, and the shoulders roll off into the turf.
		// (and for the snow: how much of the ground here is road, its wheel ruts,
		// and the grass down a track's crown)
		float road_track = 0.0;
		float road_rut = 0.0;
		float road_crown = 0.0;
		float road_edge = -9.0;  // (metres in from where the wheels' wear gives out)
		if (woodland_ready && edge < __MAP_HALF__ - 1.0) {
			vec2 road_uv = (p + __MAP_HALF__) / __MAP_SIZE__;
			vec2 texel = 1.0 / vec2(textureSize(biome_tex, 0));
			vec4 road_map = texture(biome_tex, road_uv);
			float near_road = road_map.b;
			if (near_road > 0.01) {
				float road_d = (1.0 - near_road) * 4.5;  // metres from the road's middle (Grass.ROAD_REACH)
				float gravelled = smoothstep(0.3, 0.7, road_map.a);
				// (round a helipad, its alpha a little above a track's: the ground
				// the downwash has scoured, Grass.wash_field)
				float scoured = smoothstep(0.08, 0.13, road_map.a) * (1.0 - smoothstep(0.2, 0.26, road_map.a));
				// across the road, outward: down the nearness field
				vec2 down = vec2(texture(biome_tex, road_uv - vec2(texel.x, 0.0)).b - texture(biome_tex, road_uv + vec2(texel.x, 0.0)).b,
					texture(biome_tex, road_uv - vec2(0.0, texel.y)).b - texture(biome_tex, road_uv + vec2(0.0, texel.y)).b);
				vec2 outward = length(down) > 0.00001 ? normalize(down) : vec2(0.0);
				vec3 trail_uv = wpos / 2.0;
				vec4 trail = surface_color(11.0, trail_uv, weights);
				vec3 trail_n;
				vec2 trail_data = surface_data(11.0, trail_uv, weights, geometric, trail_n);
				// how far in from the ragged line where the turf has the ground back:
				// metre-scale bays, then a fringe of tufts (a gravel road is wider,
				// and its graded edge straighter)
				float ragged = (texture(detail_tex, p / 9.0 + 0.13).r - 0.5) * mix(1.1, 0.7, gravelled) + (texture(detail_tex, p / 2.1 + 0.57).r - 0.5) * 0.6
					+ (texture(detail_tex, p / 0.55 + 0.29).r - 0.5) * 0.35;
				float worn = mix(2.55, 3.15, gravelled) - road_d + ragged;
				// down the crown of a track, where no wheel runs, grass holds on in patches
				// (a strip half a metre wide, broken where the bumpers scrape it)
				float crown_grass = smoothstep(0.25, 0.6, (0.5 - road_d) / 0.5 + (d2 - 0.5) * 1.2 + (texture(detail_tex, p / 0.9 + 0.33).r - 0.5) * 0.7) * (1.0 - gravelled);
				// (in tufts with the earth between them, not a lawn)
				float tufts = texture(detail_tex, p / 0.31 + 0.71).r * 0.6 + texture(detail_tex, p / 0.13 + 0.19).r * 0.4;
				// (the scoured ground feathers out into the turf over metres, not at a line)
				float coverage = smoothstep(mix(-0.25, -0.55, gravelled) - scoured * 1.1, 0.9 + scoured * 0.4, worn + (tufts - 0.5) * scoured * 0.8) * (1.0 - crown_grass * smoothstep(0.38, 0.62, tufts));
				float track = height_blend(moss_sample.a, trail.a, coverage);
				// the trail's grain, in the dust of this country (its mean linear colour
				// 0.247, 0.150, 0.086, luminance 0.166): a warm, dull earth
				float grain = dot(trail.rgb, vec3(0.2126, 0.7152, 0.0722)) / 0.166;
				vec3 hue = clamp((trail.rgb / max(grain * 0.166, 0.002)) / vec3(1.488, 0.904, 0.518), vec3(0.6), vec3(1.6));
				vec3 dust = vec3(0.118, 0.092, 0.062) * pow(clamp(grain, 0.2, 3.0), 0.85) * mix(vec3(1.0), hue, 0.3);
				// the wheels' lines, 1.7 m apart on a track; on a gravel road two lanes
				// of them. Each wanders a hand's width, widens and fades as it goes,
				// and breaks up where drivers have pulled aside.
				float rut_wobble = (texture(detail_tex, p / 3.3 + 0.41).r - 0.5) * 0.3;
				float rut_w = mix(0.17, 0.32, texture(detail_tex, p / 5.7 + 0.83).r) * mix(1.0, 1.5, gravelled);
				float rk = (road_d - 0.86 - rut_wobble) / rut_w;
				// (on gravel most traffic keeps to the crown, pulling over only to
				// pass: the outer wheel paths are faint)
				float rk2 = (road_d - 2.0 + rut_wobble * 0.7) / rut_w;
				float outer_lane = mix(0.0, 0.4, gravelled) * smoothstep(0.35, 0.65, d2);
				float rk_near = abs(rk) < abs(rk2) || outer_lane < 0.01 ? rk : rk2;
				// (graded gravel keeps its wheel paths unbroken; a track's come and go)
				float rut = max(exp(-rk * rk), exp(-rk2 * rk2) * outer_lane) * smoothstep(mix(0.25, -0.2, gravelled), 0.65, d1 * 0.7 + texture(detail_tex, p / 1.3 + 0.17).r * 0.3);
				dust *= mix(1.0, 0.7, rut * (1.0 - gravelled));
				// the crown and the shoulders dry and dust paler where nothing wets them
				dust *= 1.0 + (1.0 - rut) * 0.08 * smoothstep(0.3, 0.7, d2);
				vec2 road_data = trail_data;
				vec3 road_n = trail_n;
				float road_height = trail.a;
				if (gravelled > 0.001) {
					// The gravel: a pale limestone aggregate (its scan's mean linear
					// colour 0.425, 0.404, 0.349) dulled with the dust of the road, over
					// fines the wheels have packed into a smooth, lighter crust.
					vec4 stones = surface_color(12.0, trail_uv * 1.15, weights);
					vec3 stones_n;
					vec2 stones_data = surface_data(12.0, trail_uv * 1.15, weights, geometric, stones_n);
					// (quarried locally, the stone takes the colour of the country: a
					// buff limestone, stained by the soil it is spread on)
					float stone_light = dot(stones.rgb, vec3(0.2126, 0.7152, 0.0722));
					vec3 aggregate = mix(stones.rgb * vec3(0.33, 0.31, 0.28), stone_light * vec3(0.4, 0.33, 0.25), 0.55);
					float fines_light = dot(dust, vec3(0.2126, 0.7152, 0.0722));
					vec3 fines = mix(dust, vec3(fines_light), 0.4) * vec3(1.08, 1.0, 0.9) * 1.06;
					// loose stone banks up where no wheel runs: along the crown, between
					// the lanes and out at the shoulders, in drifts; the wheels push it
					// aside and run on the fines beneath
					float drift = texture(detail_tex, p / 2.6 + 0.91).r * 0.6 + d3 * 0.4;
					float loose = clamp((1.0 - rut * 1.3) * 0.8 + (drift - 0.5) * 0.9 + smoothstep(2.2, 3.0, road_d) * 0.3 - 0.1, 0.0, 1.0);
					float stony = height_blend(trail.a * 0.6, stones.a, loose);
					vec3 gravel_col = mix(fines, aggregate, stony);
					// over tens of metres the road was laid and patched from different
					// loads, and the low spots hold the damp
					gravel_col *= mix(0.84, 1.14, smoothstep(0.2, 0.8, d1)) * mix(0.92, 1.06, texture(detail_tex, p / 17.0 + 0.27).r);
					// potholes, where water stood and traffic broke the crust: a dark
					// bowl of wet fines a hand deep
					// (they come in clusters, where the drainage is worst, and in the
					// wheel paths)
					float pothole_cluster = smoothstep(0.6, 0.72, texture(detail_tex, p / 29.0 + 0.11).r);
					float pothole = smoothstep(0.7, 0.75, texture(detail_tex, p / 1.5 + 0.63).r) * pothole_cluster * smoothstep(0.35, 0.75, rut);
					gravel_col = mix(gravel_col, fines * 0.55, pothole);
					stony *= 1.0 - pothole;
					puddle = max(puddle, wet * pothole * gravelled * track);
					dust = mix(dust, gravel_col, gravelled);
					road_data = mix(road_data, mix(vec2(trail_data.x, 0.7), stones_data, stony), gravelled);
					road_n = normalize(mix(road_n, mix(normalize(mix(geometric, trail_n, 0.4)), stones_n, stony), gravelled));
					road_height = mix(road_height, max(trail.a * 0.7, stones.a), gravelled);
					// past the gravel's edge, its spill thins out into the grass
					track = mix(track, height_blend(moss_sample.a, road_height, coverage), gravelled);
				}
				// at the sides the grit gives way to the meadow's own bare soil (as the
				// mud is drawn above, from the same rutted-soil scan)
				vec4 rutted_soil = texture(material_colors, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 20.0, 8.0));
				float soil_light = dot(scan_linear(rutted_soil.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.1329;
				vec3 bare_soil = vec3(0.084, 0.07, 0.049) * pow(clamp(soil_light, 0.3, 1.6), 0.6) * 1.15;
				// (a gravel road's spill thins out over a metre of soil and stones)
				dust = mix(dust, bare_soil, (1.0 - smoothstep(mix(0.15, 0.1, gravelled), mix(0.95, 1.4, gravelled), worn)) * mix(0.85, 0.7, gravelled));
				// Round a helipad the downwash has stripped the meadow to its own bare
				// soil (not a track's pale dust), and past that beaten the grass flat
				// and dried it to straw, the more the nearer the pad.
				dust = mix(dust, bare_soil * (0.9 + 0.2 * tufts), scoured * 0.9);
				float straw_luma = dot(moss, vec3(0.2126, 0.7152, 0.0722));
				moss = mix(moss, straw_luma * vec3(1.45, 1.18, 0.62), scoured * smoothstep(0.02, 0.45, near_road) * (0.55 + 0.35 * tufts));
				dust *= 1.0 - wet * 0.3;
				// what grass there is down the crown is trampled and dusty
				moss = mix(moss, mix(moss * vec3(0.78, 0.76, 0.62), dust, 0.25), crown_grass * 0.8);
				moss = mix(moss, dust, track);
				moss_data = mix(moss_data, road_data, track);
				moss_n = normalize(mix(moss_n, road_n, track * 0.8));
				// the cross-section: ruts 5-8 cm deep on a track, a few millimetres on
				// gravel; shoulders rolling 5 cm down
				float rut_slope = mix(0.09, 0.02, gravelled) * rut * 2.0 * rk_near / rut_w;
				float roll = smoothstep(mix(1.4, 2.0, gravelled), mix(2.6, 3.2, gravelled), road_d);
				float roll_slope = -0.05 * roll * (1.0 - roll) * 4.0 / 1.2;
				moss_n = track_normal(moss_n, outward, rut_slope + roll_slope, track);
				exposed *= 1.0 - track;
				// rain lies in the ruts first
				puddle = max(puddle, wet * track * smoothstep(0.5, 0.7, rut * mix(0.45, 0.3, gravelled) + d1 * 0.55));
				road_track = track;
				road_rut = rut;
				road_crown = crown_grass;
				road_edge = mix(2.55, 3.15, gravelled) - road_d + ragged * 0.3;
			}
		}
	#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		// Round the fields the farm's tractor has driven its headland, a few metres
		// in from the wall or hedge (Grass.field_tracks): two wheel lines 1.8 m
		// apart pressed into the turf, the grass standing between them, broken where
		// the ground was firm and deepest where it was soft. Rain lies in them first.
		if (woodland_ready && edge < __MAP_HALF__ - 1.0) {
			vec2 lane_uv = (p + __MAP_HALF__) / __MAP_SIZE__;
			vec4 ground_marks = texture(ground_wear, lane_uv);
			float lane_near = ground_marks.r;
			if (lane_near > 0.6) {
				float lane_d = (1.0 - lane_near) * 4.5;  // metres from the track's middle (Grass.ROAD_REACH)
				// Along the track its use comes and goes: stretches the grass has
				// nearly taken back, stretches pressed in plain, and soft stretches
				// churned to mud and puddled, the soil thrown up in a lip either
				// side. Each wheel line wanders on its own, wider and narrower,
				// ragged at its edge, with a fainter line beside it where the
				// tractor once ran a little wider.
				float lane_use = texture(detail_tex, p / 23.0 + 0.61).r * 0.7 + texture(detail_tex, p / 9.0 + 0.17).r * 0.3;
				float lane_fine = texture(detail_tex, p / 3.7 + 0.31).r;
				float lane_grain = texture(detail_tex, p / 1.1 + 0.77).r;
				float churn = smoothstep(0.63, 0.8, lane_use + (lane_fine - 0.5) * 0.25);
				float worn = mix(0.3, 1.0, smoothstep(0.26, 0.46, lane_use));
				float lane_wobble = (texture(detail_tex, p / 13.0 + 0.23).r - 0.5) * 0.3 + (lane_fine - 0.5) * 0.16;
				float lane_w = mix(0.22, 0.42, texture(detail_tex, p / 6.3 + 0.57).r) * mix(0.8, 1.25, lane_grain) * (1.0 + churn * 0.6);
				float lk = (lane_d - 0.9 - lane_wobble) / lane_w;
				float lk2 = (lane_d - 1.28 - lane_wobble * 1.7) / (lane_w * 0.8);
				float soft = max(smoothstep(0.22, 0.5, d1 * 0.55 + texture(detail_tex, p / 2.2 + 0.41).r * 0.45), churn);
				float rut = exp(-lk * lk) + 0.4 * exp(-lk2 * lk2) * (1.0 - churn) * smoothstep(0.45, 0.6, lane_fine);
				rut = clamp(rut * (1.0 + (lane_grain - 0.5) * 0.9), 0.0, 1.0);
				// (on across a bare or muddy patch too, where the soil is softest)
				float lane_ground = turf * max(meadow_turf, dirt_m);
				soft = max(soft, dirt_m);
				float wheel = rut * soft * worn * lane_ground * (1.0 - road_track);
				// (the soil a deep wheel squeezed up either side of its rut)
				float lane_lip = exp(-pow(abs(lk) - 1.45, 2.0) * 3.0) * max(churn, dirt_m * 0.6) * lane_ground * (1.0 - road_track);
				moss = mix(moss, moss * vec3(0.7, 0.66, 0.52), lane_lip * 0.4);
				if (wheel > 0.001) {
					vec4 lane_soil = texture(material_colors, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 20.0 + 0.27, 8.0));
					float lane_light = dot(scan_linear(lane_soil.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.1329;
					// (pressed: darker and smoother than the soil of a track worn bare)
					vec3 pressed = vec3(0.07, 0.058, 0.041) * pow(clamp(lane_light, 0.3, 1.6), 0.5);
					// (churned: darker, wetter mud, the tread's marks in it)
					pressed = mix(pressed, vec3(0.045, 0.036, 0.026) * (0.75 + 0.5 * lane_grain), churn * 0.8);
					// the turf at its edges is flattened and bruised, not torn away
					float bare = height_blend(moss_sample.a, 1.0 - lane_soil.a * 0.5, min(1.0, wheel * 1.25));
					moss = mix(moss, moss * vec3(0.8, 0.78, 0.62), smoothstep(0.05, 0.6, wheel) * 0.5);
					moss = mix(moss, pressed, bare);
					moss_data = mix(moss_data, vec2(moss_data.x, 0.75), bare);
					vec2 texel = 1.0 / vec2(textureSize(ground_wear, 0));
					vec2 lane_down = vec2(texture(ground_wear, lane_uv - vec2(texel.x, 0.0)).r - texture(ground_wear, lane_uv + vec2(texel.x, 0.0)).r,
						texture(ground_wear, lane_uv - vec2(0.0, texel.y)).r - texture(ground_wear, lane_uv + vec2(0.0, texel.y)).r);
					vec2 lane_out = length(lane_down) > 0.00001 ? normalize(lane_down) : vec2(0.0);
					// (a rut a few centimetres deep)
					moss_n = track_normal(moss_n, lane_out, mix(0.05, 0.12, max(churn, dirt_m)) * 2.0 * lk / lane_w * exp(-lk * lk), soft * worn * lane_ground);
					exposed *= 1.0 - bare;
					// (rain stands first where it's churned)
					puddle = max(puddle, wet * smoothstep(mix(0.4, 0.2, churn), 0.75, wheel * soft) * mix(0.6, 1.0, churn));
				}
			}
			// Round the buildings and walls the ground is strewn with what they've
			// shed (GroundClutter.paint): grit and plaster dust under the eaves, a
			// fallen house's spill of broken brick, the stones at a field wall's foot,
			// trodden earth round a post. Ragged at its edge; the debris lies in the
			// gravel scan's stones, coloured by what it came from.
			float debris = smoothstep(0.12, 0.6, ground_marks.g + (texture(detail_tex, p / 1.9 + 0.67).r - 0.5) * 0.55 + (d2 - 0.5) * 0.25);
			if (debris > 0.001) {
				vec3 grit_uv = wpos / 0.6 + vec3(0.31, 0.0, 0.53);
				vec4 grit = surface_color(12.0, grit_uv, weights);
				vec3 grit_n;
				vec2 grit_data = surface_data(12.0, grit_uv, weights, geometric, grit_n);
				// (the gravel scan's mean linear luminance is some 0.4)
				float grit_light = dot(scan_linear(grit.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.4;
				float db_what = ground_marks.b;
				vec3 db_brick = vec3(0.11, 0.05, 0.032);
				vec3 db_plaster = vec3(0.15, 0.138, 0.115);
				vec3 db_stone = vec3(0.1, 0.095, 0.085);
				vec3 db_earth = vec3(0.075, 0.06, 0.043);
				vec3 db_tint = mix(mix(db_brick, db_plaster, smoothstep(0.0, 0.33, db_what)), mix(db_stone, db_earth, smoothstep(0.67, 1.0, db_what)), smoothstep(0.33, 0.67, db_what));
				vec3 rubble = db_tint * pow(clamp(grit_light, 0.25, 2.0), 0.7) * (1.0 - wet * 0.3);
				// (grit, not slabs: the grains thin out into the turf at its edge)
				float strewn = clamp(debris * (0.45 + grit.a * 0.75), 0.0, 1.0);
				moss = mix(moss, rubble, strewn);
				moss_data = mix(moss_data, vec2(grit_data.x, 0.92), strewn);
				moss_n = normalize(mix(moss_n, grit_n, strewn * 0.6));
				exposed *= 1.0 - strewn;
			}
		}
	#endif
		vec3 alpine = mix(moss, rock, exposed);
		float clean = (1.0 - mix(wm.g, beach, wm.b)) * (1.0 - wm.a) * (1.0 - clamp(bowl, 0.0, 1.0));
		col = mix(col, alpine, clean);
		// Broad deposits feather into sand before the wash line, rather than tracing a rocky stripe.
		float shore_stone = smoothstep(0.05, 0.6, wm.g) * (1.0 - smoothstep(0.65, 1.0, wm.g));
		shore_stone *= wm.b * (1.0 - wm.a) * (1.0 - step(9999.0, snow_line));
		shore_stone *= mix(0.18, 0.7, smoothstep(0.25, 0.75, patch * 0.6 + d1 * 0.4));
		vec3 shore_normal = geometric;
		float shore_roughness = 0.9;
		if (shore_stone > 0.001) {
			col = mix(col, shore_gravel_color(p) * (1.0 - wet_sand * 0.25), shore_stone);
			vec4 grain = surface_scan(vec3(p * 0.65, 5.0));
			vec3 grain_n = grain.rgb * 2.0 - 1.0;
			shore_normal = normalize(geometric + vec3(grain_n.x, 0.0, grain_n.y) * 0.18);
			shore_roughness = clamp(grain.a, 0.65, 1.0);
		}
		// the wrack: what the last high water left along the top of its reach, a
		// wandering line of weed black as it dries, thick along one stretch and
		// thin the next, and a fainter line from the last storm up under the
		// grass (Waterside lays the weed, shells and driftwood that stand up off it)
		float strand = wm.b * (1.0 - wm.a) * smoothstep(0.02, 0.2, wm.g) * step(0.5, surf_coast.z);
		if (strand > 0.0) {
			float wander = wrack_wander(p.y);
			float lies = smoothstep(0.3, 0.62, texture(detail_tex, p / 23.0 + 0.5).r);
			float fleck = smoothstep(0.42, 0.7, texture(detail_tex, p / 0.8 + 0.13).r);
			float tide = (1.0 - smoothstep(0.004, 0.024, abs(over - WRACK_TIDE - wander))) * mix(0.45, 1.0, lies);
			float storm = (1.0 - smoothstep(0.002, 0.012, abs(over - WRACK_STORM - wander * 0.6))) * 0.55 * lies;
			col = mix(col, vec3(0.04, 0.034, 0.021) * (0.7 + 0.6 * d3), max(tide, storm) * mix(0.3, 0.9, fleck) * strand);
		}
		// Connected snowfields collect in sheltered bowls, leaving dark ribs and cliff faces.
		float snow_field = (geology - local_snow_line) / 35.0 + cavity * 0.8 - geometric.x * 0.25 + (d1 - 0.5) * 0.3;
		snow_field -= min(3.0, max(0.0, slope - 0.75)) * 0.18;
		// Snow catches behind ribs and in surface depressions; exposed faces retain bare rock.
		float lee = clamp(dot(geometric.xz, normalize(vec2(0.8, 0.6))) + cavity, -1.0, 1.0);
		snow_field += smoothstep(0.08, 0.6, flow) * 0.65 + (macro - 0.5) * 0.45 + lee * 0.18 + (0.5 - rock_height) * 0.22;
		float snow = height_blend(rock_height, 0.6, smoothstep(-0.16, 0.20, snow_field));
		snow *= 1.0 - smoothstep(0.85, 2.1, slope);
		float scoured = smoothstep(0.46, 0.72, rock_sample.a * 0.38 + macro * 0.38 + patch * 0.24);
		snow *= 1.0 - scoured * smoothstep(0.22, 0.95, slope) * mix(0.88, 0.25, flow);
		snow = height_blend(rock_sample.a, scree_sample.a, snow);
		snow *= clean;
		// Snow weather: a fresh fall lies white over the gentler ground, deep and
		// smooth in the hollows and the lee of the hills, thin on the rises facing
		// the wind, the ridges and the slopes facing the sun (SnowLie), and thin
		// under the trees, whose crowns caught most of it. Where it's thin what
		// stands in it pokes through, in clumps: the tussocks of a meadow, stones,
		// dead stalks, the litter under the trees; where it's deep the open ground
		// is clean. It slides off the steep, which stand out dark. Whatever has
		// been churned since it fell shows through as dark mud flecked with grey
		// slush: the bowl of a shell hole and the earth it threw out, and the soft
		// ground of a bog that boots and wheels have worked. (The tracks' own
		// prints draw over it: Vfx.tread_print.)
		float fall = 0.0;
		float slush = 0.0;
		float thawed = 0.0;
		float lie = 1.0;
		float road_slush = 0.0;
		float road_bank = 0.0;
		if (snow_cover > 0.0) {
			lie = snow_lie(p, here, around, wide_step, snow_sun());
			lie += smoothstep(0.1, 0.6, flow) * 0.35 + max(0.0, cavity) * 0.3;
			lie -= wood_floor * 0.4;
			// (a fresh fall fills the hollows first)
			float depth = lie * snow_cover;
			float clump = smoothstep(0.4, 0.8, d2 * 0.65 + d1 * 0.35 + meadow_turf * 0.12 + wood_floor * 0.25);
			float tussock = d3 * 0.4 + texture(detail_tex, p / 0.55 + 0.13).r * 0.6;
			float poke = tussock * mix(0.3, 1.5, clump);
			float lies = 1.0 - smoothstep(0.32, 0.95, slope + (patch - 0.5) * 0.3);
			// (a bog shows wet only in spots, where the water stands through)
			float boggy = mud_cover * smoothstep(0.62, 0.8, d2 * 0.5 + d1 * 0.3 + d3 * 0.2) * smoothstep(1.3, 0.6, lie);
			float churned = smoothstep(0.25, 0.6, bowl * 1.3 + lip * 1.2 + boggy * 0.7 + (d3 - 0.5) * 0.3);
			// (dusted at the edges, not cut out; and further off, where a tussock
			// is smaller than a pixel, a gradual thinning rather than a hard line)
			float soft = 0.3 + clamp(length(fwidth(p)) * 0.15, 0.0, 0.6);
			float cover_amt = smoothstep(-0.04, soft, depth - poke * 0.85);
			// (even where it's scoured, snow stays in the hollows between the tussocks)
			cover_amt = max(cover_amt, (1.0 - tussock) * 0.65 * smoothstep(-0.6, 0.3, depth));
			fall = cover_amt * lies * (1.0 - wm.a) * (1.0 - wet_sand);
			slush = fall * churned * smoothstep(0.3, 0.75, d2 * 0.6 + d3 * 0.4);
			fall *= 1.0 - churned;
			// Heat melts it (SnowMelt): round a fire down to bare, wet earth with
			// a rim of grey slush, under an idling engine to a damp, dark patch.
			if (melt_n > 0) {
				float melted = snow_melted(p, (d2 - 0.5) * 0.3 + (d3 - 0.5) * 0.12);
				float bare = smoothstep(0.55, 0.8, melted);
				float thin = smoothstep(0.1, 0.5, melted);
				slush = max(slush * (1.0 - bare), fall * thin * (1.0 - bare) * (0.6 + 0.4 * d2));
				fall *= 1.0 - thin;
				thawed = bare * lies * (1.0 - wm.a) * min(1.0, snow_cover * 4.0);
			}
			// A dirt road is a lane of slush between white verges: the wheels keep
			// the ruts open down to dark, wet mud, and the lane between them holds
			// a thin, trodden cover. (The town's streets are ploughed: ROAD_SHADER.)
			if (road_track > 0.001) {
				road_slush = fall * smoothstep(0.2, 0.6, road_rut) * road_track;
				fall *= (1.0 - road_track * 0.3 * (1.0 - road_crown)) * (1.0 - road_slush * 0.92);
			}
			// (and the plough has heaped what it cleared in a low bank along each
			// side, just past the lane's edge: some 20 cm, shaded as a ridge)
			road_bank = fall * exp(-pow((road_edge + 0.3) / 0.45, 2.0)) * 0.2 * (0.7 + 0.6 * d3);
			snow = max(snow, fall);
			// (under the snow the grass has died back to a dull winter brown: where
			// it shows through, it's straw and dead stalks, not a summer lawn)
			// (and in the open, bleached pale: dead straw stands out of snow light
			// and warm, not as dark holes)
			vec3 winter = vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(1.05, 0.9, 0.7);
			winter = mix(winter, vec3(0.2, 0.18, 0.145) * (0.8 + 0.4 * d3), 0.85 * (1.0 - wood_floor));
			// (under the trees, a floor of dead leaves and needles, not the meadow's rows)
			winter = mix(winter, vec3(0.085, 0.065, 0.045) * (0.7 + 0.6 * d3), 0.8 * wood_floor);
			col = mix(col, winter, snow_cover * mix(0.75, 0.95, wood_floor) * (1.0 - exposed * clean));
		}
		// Wind ripples are resolved only while they cover several pixels.
		float snow_phase = dot(p, vec2(0.8, 0.6)) * 1.3 + (macro - 0.5) * 7.0 + patch * 9.0;
		float snow_resolved = 1.0 - smoothstep(0.5, 2.5, fwidth(snow_phase));
		float snow_ripple = sin(snow_phase) * snow_resolved * smoothstep(0.18, 0.65, macro) * 0.65;
		snow_ripple += sin(snow_phase * 0.47 + macro * 6.0) * (1.0 - smoothstep(0.5, 2.5, fwidth(snow_phase * 0.47))) * 0.35;
		vec3 snow_color = mix(vec3(0.65, 0.75, 0.84), vec3(0.88, 0.90, 0.92), smoothstep(-0.3, 0.6, lee + macro));
		vec3 snow_n = geometric;
		vec2 snow_data = vec2(1.0, mix(0.68, 0.94, macro));
		// Sastrugi: where the wind has packed the snow thin and hard it carves it
		// into low ridges along its line, a metre or two apart (shading, not
		// marks); deep in a hollow it lies smooth.
		vec2 sas_w = vec2(0.924, 0.382);
		vec2 sas_q = vec2(dot(p, sas_w) / 9.0, dot(p, vec2(-sas_w.y, sas_w.x)) / 1.7);
		// (none under the trees, where the wind can't get at it)
		float sas_keep = (1.0 - smoothstep(0.08, 0.3, length(fwidth(sas_q)))) * (1.0 - smoothstep(0.75, 1.35, lie)) * snow * (1.0 - wood_floor);
		// (one read: its slope comes from the pixel's neighbours, surface_relief)
		float sas_h = terrain_detail ? texture(detail_tex, sas_q + 0.29).r : 0.5;
		if (terrain_detail && snow > 0.001) {
			// Metre-scale powder and dirty melt edges stay separate from broad wind drifts.
			// (the scan read a second time at another size and angle and swapped in
			// patches, so its grain doesn't march across a field in rows)
			vec3 snow_uv = wpos / 2.0;
			vec4 powder = surface_color(3.0, snow_uv, weights);
			snow_data = surface_data(3.0, snow_uv, weights, geometric, snow_n);
			vec2 snow_uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 3.1 + 0.37;
			float swap = smoothstep(0.35, 0.65, texture(detail_tex, p / 13.0 + 0.61).r) * weights.y;
			// (its colour only, unbranched: the GI and shadow passes run this shader too,
			// and a branch with a second normal read there cost several milliseconds)
			vec4 other = texture(material_colors, vec3(snow_uv2, 3.0));
			if (OUTPUT_IS_SRGB) {
				other.rgb = mix(other.rgb / 12.92, pow((other.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), other.rgb));
			}
			powder = mix(powder, other, swap);
			// (and its dimples softened: pressed into a whole field they read as a pattern)
			float grain = min(dot(powder.rgb, vec3(0.2126, 0.7152, 0.0722)) * 2.0, 1.0);
			snow_color = vec3(0.9) * mix(1.0, grain, 0.45) * mix(vec3(0.82, 0.90, 1.0), vec3(1.0), smoothstep(-0.3, 0.6, lee + macro));
			// (deep, smooth snow in the hollows is the brightest; wind-packed, a shade greyer)
			snow_color *= mix(0.93, 1.03, smoothstep(0.5, 1.4, lie)) * (1.0 + (sas_h - 0.5) * 0.08 * sas_keep);
			float melt = (1.0 - smoothstep(0.0, 0.7, snow_field)) * smoothstep(0.2, 0.8, rock_height) * (1.0 - fall);
			snow_color *= mix(vec3(1.0), vec3(0.64, 0.62, 0.59), melt * 0.55);
		}
		// (a road's cover trodden grey, whiter on a track's crown where no wheel runs)
		vec3 trodden = mix(vec3(0.3, 0.3, 0.31), vec3(0.62, 0.64, 0.67), smoothstep(0.3, 0.8, d2 * 0.6 + d3 * 0.4));
		snow_color = mix(snow_color, trodden, road_track * (1.0 - road_crown * 0.6) * 0.75 * step(0.0001, snow_cover));
		// (the ruts' mud soaked dark with the meltwater)
		col = mix(col, col * 0.45 * vec3(1.0, 0.92, 0.82), road_slush);
		col = mix(col, snow_color * (0.94 + d3 * 0.06 + snow_ripple * 0.018), snow);
		// (linear: wet grey slush over the dark of the churned earth)
		col = mix(col, vec3(0.16, 0.165, 0.17) * (0.8 + 0.4 * d3), slush * 0.65);
		// (the thawed ground soaked dark, the grass under it flattened and gone to
		// a dull winter brown: not a summer lawn)
		col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(1.05, 0.9, 0.7), thawed * 0.75) * (1.0 - thawed * 0.4);
		vec2 material_data = mix(moss_data, rock_data, exposed);
		// Combine photographic crevices with broad shelter; do not bake a second direct-light shadow.
		float crevice = clamp(rock_data.x * mix(1.0, 0.72, shelter), 0.25, 1.0);
		float material_ao = mix(moss_data.x, crevice, exposed);
		// (the sky shut out round the men and vehicles standing here: UnitShade)
		col *= 1.0 - unit_shade(wpos, length(wpos - CAMERA_POSITION_WORLD));
		AO = sky * mix(1.0, max(0.25, mix(material_ao, snow_data.x, snow)), clean);
		AO_LIGHT_AFFECT = 0.25;
		col *= mix(vec3(0.72, 0.80, 0.90), vec3(1.0), sky);

		// Thin low-altitude air separates ranges without whitening their sunlit faces.
		float optical_depth = max(0.0, distance(CAMERA_POSITION_WORLD, wpos) - 500.0) * terrain_air;
		// (thinning with height, as clear air does; in the rain after dark the
		// cloud sits down on the hills, and the peaks go into it the most of all)
		float aerial = min(air_max, 1.0 - exp(-optical_depth * exp(-max(wpos.y, 0.0) / 520.0 * (1.0 - air_inside))));
		aerial *= max(smoothstep(__MAP_HALF__, __MAP_HALF__ + 200.0, edge), air_inside);
		ALBEDO = col * (1.0 - aerial);
		// (in the rain after dark the murk is lit as the fog over the sky is,
		// so a hill fades into the cloud behind it: RAIN_VEIL_GLOW)
		EMISSION = air_color * aerial * air_glow;
		// Surface blends above are linear; Compatibility expects sRGB material output.
		if (OUTPUT_IS_SRGB) {
			ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
		}
		ROUGHNESS = mix(mix(0.96, 0.82, dirt_m), clamp(material_data.y, 0.55, 1.0), clean);
		ROUGHNESS = mix(ROUGHNESS, clamp(snow_data.y + snow_ripple * 0.06, 0.6, 1.0), snow);
		rock_damp *= exposed * clean * (1.0 - snow);
		ROUGHNESS = mix(ROUGHNESS, 0.28, rock_damp);
		ROUGHNESS = mix(ROUGHNESS, 0.55, wet * 0.5);
		ROUGHNESS = mix(ROUGHNESS, mix(shore_roughness, 0.45, wet_sand), shore_stone);
		ROUGHNESS = mix(ROUGHNESS, 0.45, max(wm.a * 0.8, wet_sand * 0.6));
		ROUGHNESS = mix(ROUGHNESS, 0.07, film);
		ROUGHNESS = mix(ROUGHNESS, 0.16, puddle);
		ROUGHNESS = mix(ROUGHNESS, 0.5, slush);
		ROUGHNESS = mix(ROUGHNESS, 0.45, road_slush);
		ROUGHNESS = mix(ROUGHNESS, 0.42, thawed);
		SPECULAR = mix(mix(0.25, 0.38, wet), 0.5, film);
		float e = 0.12;
		float hc = hgt(p);
		float hx = hgt(p + vec2(e, 0.0));
		float hz = hgt(p + vec2(0.0, e));
		// (a film of water lies level over the sand's grain)
		float bm = bump * mix(0.6, 1.4, dirt_m) * (1.0 + bowl * 1.5) * (1.0 - film * 0.8);
		vec3 n = normalize(vec3((hc - hx) * bm / e * 0.1, 1.0, (hc - hz) * bm / e * 0.1));
		// Small craters need the height field's quarter-metre spacing. Sampling
		// two metres either side can skip their walls and shade a dug bowl flat.
		// On the scenery this is the same 16 m slope already sampled above,
		// before the extra shading on the crags.
		if (!outside) {
			float de = mix(2.0, 0.25, smoothstep(0.002, 0.03, abs(hd)));
			ground_gradient.x = (dfm(p + vec2(de, 0.0)) - dfm(p - vec2(de, 0.0))) / (2.0 * de);
			ground_gradient.y = (dfm(p + vec2(0.0, de)) - dfm(p - vec2(0.0, de))) / (2.0 * de);
		}
		n = normalize(n + vec3(-ground_gradient.x, 0.0, -ground_gradient.y));
		vec3 mapped = normalize(mix(moss_n, rock_n, exposed));
		n = normalize(mix(n, mapped, 0.85 * clean * (1.0 - snow)));
		n = surface_relief(n, mineral * 0.28, exposed * clean * (1.0 - snow) * smoothstep(0.3, 1.0, slope));
		n = normalize(mix(n, normalize(mix(geometric, snow_n, 0.6)), snow * 0.9));
		n = surface_relief(n, snow_ripple * 0.065 + scree_sample.a * 0.025, snow);
		// (the sastrugi, some five centimetres deep)
		n = surface_relief(n, sas_h * 0.05, sas_keep);
		n = surface_relief(n, road_bank, 1.0);
		n = normalize(mix(n, shore_normal, shore_stone));
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), puddle * 0.9));
		// The rain rings the standing water and, faintly, wet bare soil. Further
		// off the rings are too fine to draw, but they still roughen the water.
		float ring_on = max(puddle, wet * dirt_m * 0.3 * (1.0 - smoothstep(0.08, 0.25, slope)));
		if (rain_fx.x > 0.0 && ring_on > 0.001) {
			float footprint = length(fwidth(p));
			vec2 ring = rain_rings(p, footprint, ring_on);
			n = normalize(n - vec3(ring.x, 0.0, ring.y));
			ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS, 0.24), rain_far(footprint) * puddle);
		}
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		// the lamps, headlights and fires smeared toward the eye down the wet
		// ground (WetLights): in the puddles, and fainter in the film of water on
		// the tracks and the bare soil; the grass's blades glint for it (Grass)
		float wet_k = max(puddle, wet * (road_track * 0.5 + dirt_m * 0.2));
		if (wet_k > 0.001) {
			EMISSION += wet_light_streaks(wpos, n, CAMERA_POSITION_WORLD, ROUGHNESS, wet_k);
		}
		// CLOUD_FRAGMENT cloud_sun(wpos)
		// (in snow the crowns are laden and the floor white, so the light under a
		// wood is grey, not the green the probes' leaves give it in summer)
		if (snow_cover > 0.0 && wood_floor > 0.0) {
			float grey_wood = wood_floor * snow_cover * 0.8;
			ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.3, 0.5, 0.2))), grey_wood);
			EMISSION = mix(EMISSION, vec3(dot(EMISSION, vec3(0.3, 0.5, 0.2))), grey_wood);
		}
	}
}

void light() {
	// the clouds and the mountains stand in front of the sun, not the rim light
	float cloud = 1.0;
	if (LIGHT_IS_DIRECTIONAL && cloud_is_sun(LIGHT, VIEW_MATRIX)) {
		cloud = cloud_sun(wpos);
#ifdef PROBE_LIGHT
		cloud *= probe_sun();  // indoors, under a lifted roof (LightProbes)
#endif
#ifdef CLOUD_LIGHT
		// what stands on it, close up (ContactShadowFx); grass and stones cast
		// on the ground too, so it is taken softer here or every tuft sits in a
		// black pool
		cloud *= mix(1.0, contact_k, 0.6);
#endif
	}
#ifdef PROBE_LIGHT
	else if (LIGHT_IS_DIRECTIONAL) {
		cloud = probe_fill;  // the sky's fill light, shut out as the sky is (LightProbes)
	}
#endif
	// (and the ground itself: its bake of where the hills shadow it, for the
	// sun where it was baked; sun_direction is the sun the meadows grew under)
	if (LIGHT_IS_DIRECTIONAL && cloud_is_sun(LIGHT, VIEW_MATRIX)) {
		cloud *= terrain_sun;
	}
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI * cloud;
	// shortcut: Compatibility produces bright facets with this seepage lobe; retain colour and roughness until its lighting path is fixed.
	if (wet > 0.0 || (!OUTPUT_IS_SRGB && rock_damp > 0.0)) {
		vec3 hv = normalize(LIGHT + VIEW);
		float sp = pow(clamp(dot(NORMAL, hv), 0.0, 1.0), mix(16.0, 60.0, puddle));
		SPECULAR_LIGHT += sp * ATTENUATION * LIGHT_COLOR * (wet * (0.03 + puddle * 0.2) + (OUTPUT_IS_SRGB ? 0.0 : rock_damp * 0.045)) * cloud;
	}
}
"""

const ROAD_SHADER := """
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
uniform sampler2D street_noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_surface : filter_linear_mipmap_anisotropic, repeat_enable;
""" + SnowMelt.GLSL + UnitShade.GLSL + """// CLOUD_SHADOW
// STREET_SURFACE
// RAIN_DROPS
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = terrain_geology(deform_tex, (wpos.xz + __MAP_HALF__) / __MAP_SIZE__);
	vec2 town_inside = min(wpos.xz - town.xy, town.zw - wpos.xz);
	float unpaved = 1.0 - smoothstep(-0.5, 0.5, min(town_inside.x, town_inside.y)) * country;
	float camber = 0.045 * (1.0 - smoothstep(0.0, 0.5, abs(UV.x - 0.5))) * unpaved;
	VERTEX.y += h + camber; wpos.y += h + camber;
}
// A height `bank` metres above the road shades it as a low ridge (world normal in and out).
vec3 bank_relief(vec3 normal, float bank) {
	vec3 dx = dFdx(wpos); vec3 dy = dFdy(wpos);
	vec3 face = normalize(cross(dx, dy));
	face *= sign(dot(face, normal));
	vec3 r1 = cross(dy, face); vec3 r2 = cross(face, dx);
	float det = dot(dx, r1);
	vec3 gradient = sign(det) * (dFdx(bank) * r1 + dFdy(bank) * r2);
	return normalize(normal - gradient / max(abs(det), 0.000001));
}
void fragment() {
	if (texture(trench_mask, (wpos.xz + __MAP_HALF__) / __MAP_SIZE__).r > 0.5) {
		discard;
	}
	// a shell hole punches through the road surface
	if (terrain_height(deform_tex, (wpos.xz + __MAP_HALF__) / __MAP_SIZE__) - terrain_geology(deform_tex, (wpos.xz + __MAP_HALF__) / __MAP_SIZE__) < -0.07) {
		discard;
	}
	float x = UV.x;
	vec2 town_inside = min(wpos.xz - town.xy, town.zw - wpos.xz);
	float town_distance = min(town_inside.x, town_inside.y);
	// Town kerbs keep their original width; loose shoulders belong outside them.
	if (UV2.x < 0.0) { discard; }
	if (country > 0.5 && town_distance > 0.0 && (x < 0.0 || x > 1.0)) { discard; }
	float n = texture(detail_tex, wpos.xz / 3.0).r;
	float n2 = texture(detail_tex, wpos.xz / 11.0 + 0.5).r;
	float n3 = texture(detail_tex, wpos.xz / 0.6 + 0.2).r;
	// Outside town the roads are the ground's own (GROUND_SHADER draws them
	// from the road map the grass job packs into the biome texture); the
	// ribbon draws only the town's asphalt, which tyres dust with the road's
	// fines where they come in off the gravel.
	vec3 col = vec3(0.105, 0.092, 0.072) * (0.8 + 0.4 * n3);
	float pud = 0.0;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	mat3 ground_basis = ground_surface_basis(wpos);
	NORMAL = normalize((VIEW_MATRIX * vec4(ground_basis[2], 0.0)).xyz);
	// In snow the town's streets have been ploughed (below): how much has
	// fallen here, less what a fire or an engine has melted (SnowMelt).
	float lying = 0.0;
	float bank = 0.0;
	if (snow_cover > 0.0) {
		lying = smoothstep(0.0, 0.35, snow_cover * 1.3 - 0.3 + (n2 - 0.5) * 0.4);
		float melted = melt_n > 0 ? snow_melted(wpos.xz, (n2 - 0.5) * 0.3 + (n - 0.5) * 0.1) : 0.0;
		lying *= 1.0 - smoothstep(0.1, 0.6, melted);
	}
	// in town: patched asphalt between the curbs, a dashed centre line
	vec2 inside = min(wpos.xz - town.xy, town.zw - wpos.xz);
	float distance = min(inside.x, inside.y);
	// where the town's paving gives out, its edge has broken up: bays a metre
	// or two deep where frost and wheels have taken it, chipped at the rim
	float broken_edge = (texture(street_noise, wpos.xz * 0.06 + 0.4).r - 0.5) * 0.8 + (texture(street_noise, wpos.xz * 0.45).r - 0.5) * 1.6
		+ (texture(street_noise, wpos.xz * 1.9 + 0.2).r - 0.5) * 0.4;
	float edge_in = distance + 0.5 + broken_edge;
	float paved = smoothstep(-0.06, 0.06, edge_in) * country * step(1.0, town.z - town.x) * step(0.0, x) * step(x, 1.0);
	float pud2 = 0.0;
	if (paved <= 0.001) {
		discard;
	}
	{
		float tar = 0.0;
		vec3 asph = street_surface(paving_noise, street_noise, wpos.xz, tar);
		if (OUTPUT_IS_SRGB) { asph = mix(asph / 12.92, pow((asph + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), asph)); }
		// Across a town street, kerb to kerb (5.8 m, UV2.y), traffic keeps to two
		// lanes: tyres polish the wheel paths, engines drip oil down the middle
		// of each lane, and grit and damp gather in the gutters along the kerbs.
		// A main street is wider by a parking lane down each side (TownGen.
		// PARK_LANE), where the oil drips from cars standing.
		float wide = UV2.y > 1.0 ? UV2.y : 5.8;
		float xm = x * wide;
		float park = max(0.0, (wide - 5.8) * 0.5);
		float xt = (xm - park) / 5.8;
		float traffic = step(0.0, xt) * step(xt, 1.0);
		float along = UV.y;
		float aa = max(fwidth(xm), 0.002);
		float ga = max(fwidth(along), 0.002);
		float lane = fract(clamp(xt, 0.0, 1.0) * 2.0) - 0.5;
		float drip = texture(street_noise, vec2(along * 0.09, xt * 2.0) + 0.43).r;
		float oil = (1.0 - smoothstep(0.03, 0.11, abs(lane))) * smoothstep(0.3, 0.7, drip) * traffic;
		float wheel = (1.0 - smoothstep(0.03, 0.12, abs(abs(lane) - 0.27))) * traffic;
		float kerb = min(xm, wide - xm);
		float gutter = 1.0 - smoothstep(0.12, 0.5, kerb);
		float parked = (1.0 - traffic) * step(1.0, park) * (1.0 - smoothstep(0.15, 0.85, abs(kerb - park * 0.5)))
			* smoothstep(0.5, 0.75, texture(street_noise, wpos.xz * 0.35 + 0.21).r);
		asph *= 1.0 - oil * 0.24 - parked * 0.16;
		asph = mix(asph, asph * 1.14 + 0.004, wheel * 0.45);
		asph = mix(asph, vec3(0.115, 0.105, 0.09) * (0.75 + 0.5 * n), gutter * 0.5);
		// Tyres carry loose fines a few metres onto the paving at the town entrance.
		float entry_dust = (1.0 - smoothstep(0.0, 3.5, distance + (n2 - 0.5))) * (0.25 + wheel * 0.55) * (0.6 + n3 * 0.4);
		asph = mix(asph, col, entry_dust * 0.65);
		// the broken rim: crumbling, its cracks packed with the road's grit
		asph = mix(asph, mix(asph * 0.8, col, 0.4), (1.0 - smoothstep(0.0, 0.35, edge_in)) * 0.8);
		asph *= 1.0 - (1.0 - smoothstep(0.02, 0.09, kerb)) * 0.35;
		// Dead leaves and litter drift into the gutter against the kerb, thick
		// in some stretches and swept clean in others. (Each leaf is a few
		// centimetres: they fade to their average once smaller than a pixel.)
		float leaf_px = clamp(0.05 / max(fwidth(wpos.x) + fwidth(wpos.z), 0.0001), 0.0, 1.0);
		float drift_bank = smoothstep(0.42, 0.66, texture(street_noise, vec2(along * 0.05, x * 0.5) + 0.9).r);
		float leaf_bed = (1.0 - smoothstep(0.08, 0.45 + 0.25 * drift_bank, kerb)) * drift_bank;
		float leaf_shape = texture(street_noise, wpos.xz * 1.6 + 0.47).r;
		float leaves = leaf_bed * mix(0.3, smoothstep(0.55, 0.62, leaf_shape + leaf_bed * 0.08), leaf_px);
		vec3 leaf_col = mix(vec3(0.075, 0.05, 0.026), vec3(0.14, 0.095, 0.045), texture(street_noise, wpos.xz * 3.1 + 0.2).r);
		asph = mix(asph, leaf_col, leaves * 0.75);
		// a drain grate in the gutter every 32 m, the sides taking turns
		float stretch = floor(along / 32.0);
		float from_grate = abs(along - stretch * 32.0 - 16.0);
		float side = mod(stretch, 2.0) < 0.5 ? xm : wide - xm;
		float grate = (1.0 - smoothstep(0.3 - ga, 0.3 + ga, from_grate)) * smoothstep(0.06 - aa, 0.06 + aa, side) * (1.0 - smoothstep(0.52 - aa, 0.52 + aa, side));
		float grate_inner = (1.0 - smoothstep(0.25 - ga, 0.25 + ga, from_grate)) * smoothstep(0.1 - aa, 0.1 + aa, side) * (1.0 - smoothstep(0.48 - aa, 0.48 + aa, side));
		float slot = smoothstep(0.32, 0.45, abs(fract(side / 0.055) - 0.5)) * clamp(0.055 / (aa * 4.0), 0.0, 1.0) * grate_inner;
		vec3 iron = vec3(0.045, 0.042, 0.04) * (0.8 + 0.4 * n3);
		vec3 grate_col = mix(mix(iron * 1.3 + vec3(0.012, 0.006, 0.0), iron, grate_inner), vec3(0.006), slot);
		// a manhole cover down the middle of a lane every 46 m
		float run = floor((along + 9.0) / 46.0);
		vec2 to_cover = vec2(xm - park - (mod(run, 2.0) < 0.5 ? 1.45 : 4.35), along - run * 46.0 - 14.0);
		float r = length(to_cover);
		float ra = max(fwidth(r), 0.002);
		float cover = 1.0 - smoothstep(0.34 - ra, 0.34 + ra, r);
		float ring = cover * smoothstep(0.30 - ra, 0.30 + ra, r);
		vec2 g = abs(fract(to_cover / 0.07) - 0.5);
		float studs = smoothstep(0.30, 0.42, max(g.x, g.y)) * clamp(0.07 / (ra * 4.0), 0.0, 1.0);
		vec3 cover_col = mix(iron * (1.2 - studs * 0.5), iron * 1.6, ring);
		// the asphalt laid round a cover settles and darkens in a ring of its own
		asph *= 1.0 - 0.12 * (1.0 - smoothstep(0.34, 0.75, r)) * (1.0 - cover);
		asph = mix(asph, grate_col, grate);
		asph = mix(asph, cover_col, cover);
		float metal_part = max(grate, cover);
		// the centre line, a broken dash, worn thin where wheels cross it
		float dash_x = 1.0 - smoothstep(0.065 - aa, 0.065 + aa, abs(xm - wide * 0.5));
		float dash_y = fract(along / 7.0);
		float dash = dash_x * smoothstep(0.0, ga / 7.0 + 0.002, dash_y) * (1.0 - smoothstep(0.5 - ga / 7.0 - 0.002, 0.5, dash_y));
		float paint_wear = smoothstep(0.55, 0.85, texture(street_noise, wpos.xz * 0.9 + 0.6).r * 0.7 + n3 * 0.45);
		dash *= (1.0 - paint_wear * 0.85) * smoothstep(0.6, 0.95, paved) * (1.0 - metal_part);
		asph = mix(asph, vec3(0.74, 0.73, 0.68) * (0.8 + 0.25 * n3), dash);
		// rain lies in the wheel ruts and the gutters first
		// (the wheel paths and gutters only nudge the shared field, so puddles carry
		// on across junction paving, which has neither)
		vec2 rain = street_wetness(wet, street_puddle(street_noise, wpos.xz) + wheel * 0.06 + gutter * 0.1);
		pud2 = rain.y * (1.0 - metal_part);
		// (soaked asphalt goes near black: the water fills the grain that
		// scattered the light back, so what's left is the mirror on top)
		asph *= 1.0 - rain.x * 0.62;
		// in snow the street has been ploughed: the snow thrown to the kerbs in
		// a low, rough bank, the wheel paths slush, black and wet, and a thin
		// grey film scraped flat between them and down the crown
		float heap = lying * (1.0 - smoothstep(0.2, 0.85 + (n2 - 0.5) * 0.35, kerb)) * (1.0 - metal_part * 0.6);
		float lane_snow = lying * clamp((1.0 - wheel) * 0.45 - oil * 0.2, 0.0, 1.0) * (1.0 - metal_part * 0.6) * (1.0 - heap);
		asph = mix(asph, asph * 0.5, lying * wheel);
		asph = mix(asph, vec3(0.3, 0.31, 0.32) * (0.85 + 0.3 * n3), lane_snow);
		asph = mix(asph, vec3(0.78, 0.8, 0.84) * (0.9 + 0.12 * n3), smoothstep(0.0, 0.25, heap));
		bank = mix(bank, heap * 0.24 * (0.7 + 0.6 * n), paved);
		ALBEDO = mix(asph, asph * 0.4, pud2);
		vec4 surface = texture(paving_surface, wpos.xz / 2.2);
		vec3 normal = surface.rgb * 2.0 - 1.0;
		normal.xy *= 0.18 * (1.0 - metal_part) * (1.0 - dash * 0.5) * (1.0 - pud2) * (1.0 - rain.x * 0.6);
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(ground_basis * normal, 0.0)).xyz, paved));
		float asphalt_rough = clamp(surface.a, 0.65, 1.0) - wheel * 0.1 - tar * 0.3 + gutter * 0.05 + leaves * 0.15;
		asphalt_rough = mix(asphalt_rough, 0.58, dash);
		asphalt_rough = mix(asphalt_rough, mix(0.5, 0.8, slot), metal_part);
		// the film of water is smooth where it lies (a little rougher on the
		// crown, where it runs thin, and broken by the coarse aggregate)
		float street_rough = mix(asphalt_rough, 0.1 + 0.12 * n3 + 0.06 * (1.0 - wheel), rain.x);
		street_rough = mix(street_rough, 0.32, lying * wheel);
		street_rough = mix(street_rough, 0.85, max(lane_snow, heap));
		ROUGHNESS = mix(ROUGHNESS, mix(street_rough, 0.03, pud2), paved);
		SPECULAR = mix(SPECULAR, mix(0.4, 0.5, pud2), paved);
		METALLIC = metal_part * 0.45 * paved;
		ALPHA = paved;
	}
	if (snow_cover > 0.0) {
		// (the plough's banks: shaded as a low ridge, lit on one side)
		vec3 bn = bank_relief(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), bank);
		NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
		ALBEDO = mix(ALBEDO, vec3(0.8, 0.82, 0.86), smoothstep(0.05, 0.12, bank) * (1.0 - paved) * 0.6);
	}
	// the rain rings the puddles (and the wet ground off the asphalt,
	// faintly); on the asphalt's thin film the drops only shiver it, a fine
	// flicker that never holds still
	float ring_on = mix(max(pud, wet * 0.2), pud2, paved);
	if (rain_fx.x > 0.0 && (ring_on > 0.001 || wet * paved > 0.001)) {
		float footprint = length(fwidth(wpos.xz));
		vec2 ring = rain_rings(wpos.xz, footprint, ring_on);
		float shiver = wet * paved * (1.0 - pud2) * rain_fx.x * (1.0 - smoothstep(0.01, 0.05, footprint));
		if (shiver > 0.001) {
			float k = rain_fx.w;
			float a1 = texture(street_noise, wpos.xz * 2.7 + vec2(k * 0.83, -k * 0.61)).r;
			float a2 = texture(street_noise, wpos.xz * 3.3 + vec2(-k * 0.71, k * 0.94) + 0.37).r;
			ring += (vec2(a1, a2) - 0.5) * 0.06 * shiver;
		}
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(ring.x, 0.0, ring.y, 0.0)).xyz);
		ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS, 0.22), rain_far(footprint) * mix(pud, pud2, paved));
	}
	// the lamps, headlights and fires smeared toward the eye down the wet
	// asphalt, sharper in the puddles (WetLights)
	if (wet > 0.0) {
		float film = (wet * 0.55 + pud2 * 0.45) * paved;
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		EMISSION += wet_light_streaks(wpos, wn, CAMERA_POSITION_WORLD, ROUGHNESS, film);
		// and the street round it mirrored in the water (WetLights.MIRROR_GLSL):
		// the lit windows, the shopfronts, the lamps' heads, upside down and
		// broken by the rain; where it finds nothing the sky's reflection stays
		vec4 mir = wet_mirror(VERTEX, NORMAL, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, ROUGHNESS, film);
		if (mir.a > 0.0) {
			float ndv = clamp(dot(NORMAL, -normalize(VERTEX)), 0.0, 1.0);
			float cover = mir.a * min(film * 1.6, 1.0);
			float fr = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
			EMISSION += mir.rgb * fr * cover;
			SPECULAR *= 1.0 - cover * 0.85;
			ALBEDO *= 1.0 - fr * cover;
		}
	}
	// (the shade round the men and vehicles on it, as on the ground: UnitShade)
	ALBEDO *= 1.0 - unit_shade(wpos, length(wpos - CAMERA_POSITION_WORLD));
	if (OUTPUT_IS_SRGB) { ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO)); }
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
"""

const POST_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.32;
uniform float grain = 0.022;
uniform float fringe = 0.0012;
uniform vec3 tint = vec3(1.0);
uniform vec3 tone_lo = vec3(1.0);  // the time of day's split tone: the shade's colour
uniform vec3 tone_hi = vec3(1.0);  // and the light's
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c);
	vec3 col;
	col.r = texture(screen_tex, uv + c * fringe * r * 2.0).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - c * fringe * r * 2.0).b;
	col *= tint;
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col *= mix(tone_lo, tone_hi, smoothstep(0.06, 0.7, lum));
	col *= 1.0 - vignette * smoothstep(0.35, 0.95, r);
	float n = fract(sin(dot(uv * vec2(1931.0, 1087.0) + fract(TIME * 7.13) * 91.7, vec2(12.9898, 78.233))) * 43758.5453);
	col += (n - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}
"""
