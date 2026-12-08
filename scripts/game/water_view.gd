class_name WaterView
extends Node3D
## (view) The water as the player sees it: the sea, the rivers and the ponds
## WaterMap lays out. A swell rolls in off the open sea and breaks on the
## beach, the surf running up the sand and draining back; the sky and the sun
## shine off the surface, the bed shows through the shallows and the deep goes
## dark; foam gathers wherever the water meets something. Boats leave wakes
## (a wash of white water astern, the bow wave spreading in a V), shells and
## bullets throw up foam, and a sunk boat leaves a boil and a slick of oil.
##
## The waves are one set (WAVES) that the shaders draw and height_at samples,
## so a boat rides the same waves the player sees. Everything on the water
## keeps time by the `water_time` global shader uniform (project.godot). How
## much of it is drawn is the Water quality setting (Settings "water").
##
## What disturbs the water - a boat's wake, a shell's splash, a hull going
## down - is drawn each frame into one map laid over the water the camera is
## looking at (the deformation layer: how far it lifts the surface, how much
## foam lies on it, how much air it has churned under), and the surface reads
## that map: so a wake's waves bend the sky and the sun in the water as its
## own waves do, its foam is the surface's own foam, and the churned water
## astern shows pale and smooth.

const SURFACE_PRIORITY := -10

# Shared by scenery ground and water so their distant shoreline cannot separate.
const SCENERY_COAST := """
uniform float scenery_coast_phase = 0.0;
float scenery_shore(vec2 p, float shore_mean) {
	float edge = max(abs(p.x), abs(p.y)) - __MAP_HALF__;
	float bays = 85.0 * sin(p.y * 0.0043 + shore_mean * 0.003) + 32.0 * sin(p.y * 0.0127);
	float s = scenery_coast_phase;
	float shoreline = shore_mean + 22.0 * sin(p.y * 0.0105 + s) + 9.0 * sin(p.y * 0.031 + s * 2.3) + 4.0 * sin(p.y * 0.077 + s * 0.7);
	return shoreline + bays * smoothstep(20.0, 260.0, edge);
}
// Coastal battlefields continue through a broken water channel into distant islands.
float scenery_buffer_into(vec2 p, float shore_mean) {
	float edge = max(abs(p.x), abs(p.y)) - __MAP_HALF__;
	if (shore_mean > 10000.0 || edge <= 0.0) { return -10000.0; }
	float rounded_edge = length(max(abs(p) - vec2(__MAP_HALF__ - 250.0), vec2(0.0))) - 250.0;
	float bank = 300.0 + 80.0 * sin(p.x * 0.006 + p.y * 0.003) + 60.0 * sin(p.y * 0.009 - p.x * 0.002);
	float islands = 780.0 + 90.0 * sin(p.x * 0.003 + 0.7) + 60.0 * sin(p.y * 0.004);
	return max(min(rounded_edge - bank, islands - rounded_edge), edge - 1650.0);
}
// Match the playable coast's beach, wading shelf and seabed at the join.
float scenery_sea_bed(float into) {
	if (into <= 0.0) { return mix(-0.38, 0.0, clamp(-into / 14.0, 0.0, 1.0)); }
	if (into < 9.0) { return mix(-0.5, -1.05, into / 9.0); }
	return mix(-1.05, -3.2, clamp((into - 9.0) / 8.0, 0.0, 1.0));
}
vec4 scenery_sea_mask(vec2 p, float shore_mean) {
	if (shore_mean > 10000.0) { return vec4(0.0); }
	float into = max(p.x - scenery_shore(p, shore_mean), scenery_buffer_into(p, shore_mean));
	if (into < -14.0) { return vec4(0.0); }
	return vec4(clamp((-0.45 - scenery_sea_bed(into)) / 3.0, 0.0, 1.0), clamp(1.0 + into / 14.0, 0.0, 1.0), 1.0, step(0.0, into));
}
"""

const SCENERY_RIVERS := """
uniform vec4 river_tips[8]; // boundary position, half-width, outward heading
float scenery_river_into(vec2 p) {
	float edge = max(abs(p.x), abs(p.y)) - __MAP_HALF__;
	if (edge < 0.0 || edge > 150.0 || river_tips[0].z <= 0.0) { return -10000.0; }
	float into = -10000.0;
	for (int i = 0; i < 8; i++) {
		vec4 tip = river_tips[i];
		if (tip.z <= 0.0) { break; }
		vec2 q = p - tip.xy;
		vec2 d = vec2(cos(tip.w), sin(tip.w));
		float t = clamp(dot(q, d), 0.0, 110.0);
		vec2 bend = vec2(-d.y, d.x) * sin(t * 0.035) * 12.0 * smoothstep(0.0, 20.0, t);
		float width = mix(tip.z, 18.0, smoothstep(25.0, 110.0, t));
		into = max(into, width - length(q - d * t - bend));
	}
	return into + (sin(p.x * 0.19 + p.y * 0.13) * 1.3 + sin(p.x * 0.07 - p.y * 0.17) * 1.5) * smoothstep(4.0, 24.0, edge);
}
// Match WaterMap.Raster's bank, wading shelf and riverbed at the boundary.
float scenery_river_bed(float into) {
	if (into <= 0.0) { return mix(-0.38, 0.0, clamp(-into / 5.0, 0.0, 1.0)); }
	if (into < 3.0) { return mix(-0.5, -1.05, into / 3.0); }
	return mix(-1.05, -2.3, clamp((into - 3.0) / 8.0, 0.0, 1.0));
}
vec4 scenery_river_mask(vec2 p) {
	float into = scenery_river_into(p);
	return vec4(clamp((-0.45 - scenery_river_bed(into)) / 3.0, 0.0, 1.0), clamp(1.0 + into / 5.0, 0.0, 1.0), 0.0, step(0.0, into));
}
"""

## How bright the caustics thrown back up off the water are, against the sun's on the bed.
const THROWN := 2.4
const TILE := 64.0  # the surface is drawn in tiles this big, only where there's water
const TILE_SUB := [15, 31, 31, 47]  # quads a tile side, by quality (4 m, 2 m, 2 m, 1.4 m)

## The sea's waves, each [group, heading off the group's way (degrees),
## wavelength (m), height (m)]. Group 0 is the swell, rolling in off the open
## sea from weather far away: long and regular, its two longest trains close
## enough in length to come in sets. Group 1 is the wind's own sea, short and
## steep, running the way the wind blows (Fires.WIND, the wind that carries
## the smoke): offshore on this coast, so it crosses the swell. The weather
## sets how big each group runs (SEA_STATE). Deep-water waves run at
## sqrt(g L / 2 pi), the long ones fastest. They're Gerstner waves: the water
## moves round in a circle as one passes, so the crests come up sharp and the
## troughs broad. The first MOVING move the surface (and the boats); the rest
## only ruffle the light.
const WAVES := [
	[0, 0.0, 58.0, 0.3],
	[0, 9.0, 47.0, 0.24],
	[0, -17.0, 33.0, 0.14],
	[1, 0.0, 21.0, 0.12],
	[1, 28.0, 14.5, 0.08],
	[1, -33.0, 10.0, 0.05],
	[1, 12.0, 6.5, 0.022],
	[1, -48.0, 4.4, 0.014],
	[0, -30.0, 3.1, 0.009],
]
const MOVING := 6
const MOVING_LOW := 4  # (Low's coarse grid can't carry the shortest of them)
const STEEP := 0.75  # how far the crests bunch up in the roughest sea (at 1 they'd fold over)
## The sea in each weather: how big the (swell, wind sea) run.
const SEA_STATE := {"day": Vector2(0.85, 0.6), "hazy": Vector2(0.7, 0.4), "golden": Vector2(0.55, 0.3), "dawn": Vector2(0.45, 0.2),
	"dusk": Vector2(0.5, 0.25), "night": Vector2(0.75, 0.5), "overcast": Vector2(1.0, 0.85), "rain": Vector2(1.15, 1.1), "rain_dusk": Vector2(1.15, 1.1), "rain_night": Vector2(1.15, 1.1), "snow": Vector2(0.8, 0.55)}
const SEA_MAX := 1.25
## The waves build over the first OFFSHORE metres out from the beach (in
## nearer, the surf takes over), which also keeps a dock's jetty dry.
const OFFSHORE := Vector2(4.0, 35.0)
## The surf: a breaker comes ashore every SURF_L metres at SURF_C m/s, rising
## up to SURF_H as it shoals before it spills, and the water it throws up the
## beach stands up to SURGE above the sea.
const SURF_L := 15.0
const SURF_C := 2.1
const SURF_H := 0.3
const SURGE := 0.32
## The swash as the sand sees it (the ground shader takes this in): the film
## of water a breaker's run-up leaves on the beach, shining till it has
## drained away into the sand and the next one comes. The same breakers the
## surface draws (coast_into, surf_run and surge_at below, with SURF_L, SURF_C,
## SURGE and WaterMap.LEVEL written out: a test holds them together).
## swash_film(p, y, coast, time): 0 to 1 at p (x, z), the sand's height y.
## No wave runs up a beach to one height all along it: each sends tongues up
## the sand, here a stride further than there, and no two waves' the same
## (`wave`: which breaker, counted as they come). The surface and the sand ask
## the same question.
## How far through a breaker's cycle its run-up stands highest on the sand.
const SWASH_PEAK := 0.12
const SWASH_LOBES := """
// how high the run-up stands s of the way through a breaker's cycle (0 as it
// arrives, 1 at its height, draining after). It comes up the sand as a wedge
// two strides deep, not a wall: a wall floods the beach in squares, as far
// along as each tongue reaches and no further, where a wedge runs up it in
// rounded tongues.
float swash_rise(float s) {
	return s / 0.12 * exp(1.0 - s / 0.12);
}
float swash_lobes(float along, float wave) {
	return 0.76 + 0.24 * sin(along * 0.41 + wave * 2.4) * sin(along * 0.13 + wave * 1.3) + 0.1 * sin(along * 1.3 + wave * 4.1);
}
"""
const SWASH_GLSL := SWASH_LOBES + """
float swash_film(vec2 p, float y, vec3 coast, float time) {
	if (coast.z < 0.5) {
		return 0.0;
	}
	float into = p.x - (coast.x + 22.0 * sin(p.y * 0.0105 + coast.y) + 9.0 * sin(p.y * 0.031 + coast.y * 2.3) + 4.0 * sin(p.y * 0.077 + coast.y * 0.7));
	float run = (into + 1.8 * sin(p.y * 0.043 + coast.y * 3.0) + 0.7 * sin(p.y * 0.13 + coast.y) + time * 2.10) / 15.00;
	float s = fract(run);
	// (as high up the sand as the surge stood at its height...)
	float reach = 0.320 * 0.82 * swash_lobes(p.y, floor(run)) * smoothstep(-11.0, -2.0, into) * (1.0 - smoothstep(2.0, 9.0, into));
	// (...wet from the moment it ran back, dull again before the next)
	return (1.0 - smoothstep(reach - 0.06, reach + 0.02, y - (-0.450))) * smoothstep(0.03, 0.12, s) * (1.0 - smoothstep(0.3, 0.95, s));
}

// the swash's edge, for the rim of froth a wave pushes up the sand ahead of
// it and drags back thinner as it drains: x, how far the sand at p stands
// above the water just now (m; under it, below 0), and y, how much froth
// the wave has left to leave (0 to 1). By the water's own height there
// (surge_at, in the surface's shader), so the rim runs as the wave does and
// not along the surface's facets.
vec2 swash_edge(vec2 p, float y, vec3 coast, float time) {
	if (coast.z < 0.5) {
		return vec2(1.0, 0.0);
	}
	float into = p.x - (coast.x + 22.0 * sin(p.y * 0.0105 + coast.y) + 9.0 * sin(p.y * 0.031 + coast.y * 2.3) + 4.0 * sin(p.y * 0.077 + coast.y * 0.7));
	float run = (into + 1.8 * sin(p.y * 0.043 + coast.y * 3.0) + 0.7 * sin(p.y * 0.13 + coast.y) + time * 2.10) / 15.00;
	float s = fract(run);
	float up = 0.320 * swash_rise(s) * swash_lobes(p.y, floor(run)) * smoothstep(-11.0, -2.0, into) * (1.0 - smoothstep(2.0, 9.0, into));
	// (the froth is the run-up's and the first of the backwash's: by the time
	// the water has drained to pools in the sand's hollows it has burst and
	// gone, or every pool would wear a white ring)
	return vec2(y - (-0.450) - up, (1.0 - smoothstep(0.16, 0.3, s)) * smoothstep(0.012, 0.05, up));
}
"""

## Patches of foam on the water (see foam()).
const RING := 0  # a shell's splash: a ring running outward, foam where the column fell back
const BOIL := 1  # water boiling up white (a boat going down, a big splash's heart)
const OIL := 2  # fuel and oil from a wreck, spreading in a dark, rainbowed film
const PATCHES := 16  # oil slicks at once
const SPLASHES := 96  # foam patches at once

## The deformation layer: texels across it, by Water quality, and the ground it
## covers (m), by how far off the water the camera is looking at lies - close
## in a texel is a hand's width of wake, pulled right back a metre.
## The wind sea (assets/water/sea_waves.png, tools/vfx/bake_sea_waves.py): a
## patch of open sea SEA_L metres square, simulated from a wave spectrum, SEA_FRAMES
## moments of it looping every SEA_T seconds. Deep-water waves are all alike
## but for their size, so the same patch drawn S times the size and played
## sqrt(S) times slower is the sea's bigger waves: the surface lays it down at
## each of SEA_CASCADES [size, turned off the wind (radians), how much of its
## slope shows]: the wind's own waves, the short ones riding them, the ripples
## (close to only) and the long uneven heave under it all. By Water quality:
## the first on Low, the first two on Medium, all four from High.
const SEA_SHEET := "res://assets/water/sea_waves.png"
const SEA_L := 40.0
const SEA_T := 16.0
const SEA_FRAMES := 64
const SEA_SLOPE := 0.75  # the slope the sheet stores as 1
const SEA_CASCADES := [[1.0, 0.0, 1.0], [0.3, 0.31, 1.0], [0.09, -0.52, 1.0], [5.0, -0.27, 0.2]]
static var _sea_made: Texture2DArray

const DEFORM_N := [512, 1024, 1024, 2048]
const DEFORM_SPANS := [128.0, 192.0, 256.0, 384.0, 512.0, 768.0, 1024.0]

## The rivers' current as the surface draws it (flow_image): FLOW_N texels
## across the map, and the ripples carried at up to FLOW_SHOWN m/s in
## mid-stream (a touch quicker than WaterMap.RIVER_FLOW, so it reads from
## the air).
const FLOW_N := 512  # (2 m a texel on the usual map)
const FLOW_SHOWN := 0.75

var world
var water: WaterMap
var t := 0.0  # water_time: what the shaders run the waves by
var mat: ShaderMaterial
var wake_mat: ShaderMaterial  # (canvas) a wake, drawn into the deformation layer
var splash_mat: ShaderMaterial  # (canvas) foam patches, drawn into it too
var patch_mat: ShaderMaterial  # oil on the water (drawn over the surface)
var mask_tex: ImageTexture
var chop_tex: NoiseTexture2D
var foam_tex: NoiseTexture2D
var sea_tex: Texture2DArray  # the wind sea (see _sea_waves)
var _tiles: Array = []
var river_tips := PackedVector4Array()
var _mask: Image
var _sea_x := 1e9
var _terrain_reflections := false
var quality := -1  # the Water quality the surface is built for
var sea := Vector2(0.85, 0.6)  # how big the swell and the wind sea run (SEA_STATE)
var _waves: Array = []  # [direction, k, omega, height, phase, group] per wave
var _q := 0.0  # how far a wave's crest bunches for its height (see STEEP)
var _wf := PackedFloat32Array()  # (height_at) per moving wave: kx, kz, heading x, z, omega, phase, height, bunching, for this sea
var _detail: Texture2D
var caustic_tex: NoiseTexture2D
var caustics: Caustics  # the light thrown back off the water onto hulls, piles and banks
var _caustic_k := 1.0  # how strongly the sun makes caustics (apply_mood)
var flow_tex: ImageTexture
var _flow_of: Array = []  # the rivers flow_tex was drawn for
var _wakes := {}  # eid -> Wake
var _patches: Array = []  # [mi, ends at]: the oil slicks
var _patch_i := 0
var deform_vp: SubViewport  # the deformation layer
var deform_map := Vector4.ZERO  # its corner (x, z), 1 / its span, a texel (m); span 0 while nothing disturbs the water
var _deform_span := 0.0
var _splashes: MultiMesh
var _splash_i := 0
var _splash_until := 0.0  # when the last foam patch laid will have gone


func _init(w) -> void:
	world = w
	name = "Water"
	_set_waves(0.0)
	Settings.changed.connect(_settings_changed)


## The waves for this coast: the swell comes in square to the shore give or
## take `rot` (radians: each map's own), the wind sea runs with the wind.
func _set_waves(rot: float) -> void:
	_waves.clear()
	var onshore := Vector2(-1, 0).rotated(rot)
	var wind := Vector2(Fires.WIND.x, Fires.WIND.z).normalized()
	var ka := 0.0
	for i in WAVES.size():
		var wv: Array = WAVES[i]
		var d: Vector2 = (onshore if int(wv[0]) == 0 else wind).rotated(deg_to_rad(float(wv[1])))
		var k := TAU / float(wv[2])
		_waves.append([d, k, sqrt(9.81 * k), float(wv[3]), i * 1.7, int(wv[0])])
		if i < MOVING:
			ka += k * float(wv[3])
	_q = STEEP / (SEA_MAX * ka)
	_pack()


## The moving waves for height_at, flat and scaled for the sea running now.
static func _by(weights: Dictionary, table: Dictionary, other: float) -> float:
	var v := 0.0
	for m in weights:
		v += float(weights[m]) * float(table.get(m, other))
	return v


func _pack() -> void:
	_wf.clear()
	for i in MOVING:
		var w: Array = _waves[i]
		var d: Vector2 = w[0]
		var k: float = w[1]
		var g: float = sea.x if int(w[5]) == 0 else sea.y
		_wf.append_array([k * d.x, k * d.y, d.x, d.y, float(w[2]), float(w[4]), float(w[3]) * g, _q * float(w[3]) * g])


## Lays the surface over the water (and again whenever the water changes).
func build(w: WaterMap, detail: Texture2D) -> void:
	water = w
	river_tips = scenery_river_tips(w.rivers, MapDims.HALF)
	_mask = w.mask
	_detail = detail
	_sea_x = float(w.coast.x) if not w.coast.is_empty() else 1e9
	if not w.coast.is_empty():
		_set_waves((fposmod(float(w.coast.s) * 0.618, 1.0) - 0.5) * 0.7)
	if mask_tex == null:
		mask_tex = ImageTexture.create_from_image(w.mask)
	else:
		mask_tex.set_image(w.mask)
	if mat == null:
		_make_textures()
		mat = _material("", detail)
		mat.render_priority = SURFACE_PRIORITY  # below smoke, splashes and wakes
		patch_mat = _material("", detail)
		patch_mat.render_priority = -5
		_make_deform(detail)
	# (the swell's heading is baked into the shaders: they're compiled for this coast)
	patch_mat.shader.code = _code(PATCH_SHADER, MOVING)
	if _patches.is_empty():
		# (only now: an object given a material whose shader has no code yet
		# draws with the engine's plain white one, and still does once it has)
		_make_patches()
	_set_river_flow(w.rivers)
	for m in [mat, patch_mat]:
		Mats.set_shared(m, "water_mask", mask_tex)
		Mats.set_shared(m, "sea_x", _sea_x)
		Mats.set_shared(m, "scenery_coast_phase", float(w.coast.s) if not w.coast.is_empty() else 0.0)
		Mats.set_shared(m, "river_tips", river_tips)
	var c := Vector3.ZERO
	if not w.coast.is_empty():
		c = Vector3(float(w.coast.x), float(w.coast.s), 1.0)
	for m in [mat, patch_mat]:
		Mats.set_shared(m, "coast", c)
	quality = -1
	_settings_changed()
	if caustics == null:
		caustics = Caustics.new()
		add_child(caustics)
	caustics.build(self)
	caustics.set_strength(_caustic_k * THROWN)


## The Water quality setting: the surface's shader and its grid are built for
## it (Low draws no see-through water and fewer waves; Medium up the light
## dancing on the bed, finer from High, which adds what stands on the screen
## mirrored in the water, the wind's streaks and the light thrown up off the
## water; Ultra a finer grid and longer reflections).
func _settings_changed() -> void:
	if mat == null or _mask == null:
		return
	var reflect_terrain := bool(Settings.get_v("terrain_reflections"))
	mat.set_shader_parameter("terrain_reflections", reflect_terrain)
	var wq := clampi(int(Settings.get_v("water")), 0, 3)
	if wq == quality and reflect_terrain == _terrain_reflections:
		return
	# A new map resets quality to -1. Otherwise only the grid spacing changes the mesh.
	var rebuild_tiles: bool = quality < 0 or TILE_SUB[wq] != TILE_SUB[quality]
	quality = wq
	_terrain_reflections = reflect_terrain
	var surface := WATER_SHADER.replace("__WQ__", str(wq))
	if reflect_terrain:
		surface = surface.replace(", ambient_light_disabled", "")
	mat.shader.code = _code(surface, MOVING_LOW if wq == 0 else MOVING)
	if deform_vp:
		deform_vp.size = Vector2i.ONE * int(DEFORM_N[wq])
		_deform_span = 0.0
	if rebuild_tiles:
		_lay_tiles()
	if caustics:
		caustics.set_strength(_caustic_k * THROWN)


func _code(src: String, moving: int) -> String:
	return Mats.code(MapDims.shader(src.replace("__WAVES__", SCENERY_COAST + SCENERY_RIVERS + waves_glsl(moving)).replace("__LEVEL__", "%.3f" % WaterMap.LEVEL).replace("// CAUSTICS_GLSL", CAUSTICS_GLSL)))


func _material(src: String, detail: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	if src != "":
		m.shader.code = _code(src, MOVING)
	m.set_shader_parameter("detail_tex", detail)
	m.set_shader_parameter("chop_tex", chop_tex)
	m.set_shader_parameter("foam_tex", foam_tex)
	m.set_shader_parameter("caustic_tex", caustic_tex)
	m.set_shader_parameter("sea_waves", sea_tex)
	return m


## The wind sea's frames as layers of one texture (made once: every battle's
## water shares it), each with its own mipmaps, so a frame never bleeds into
## the next along its edges and the far sea averages out instead of glittering.
static func _sea_waves() -> Texture2DArray:
	if _sea_made == null:
		_sea_made = Texture2DArray.new()
		_sea_made.create_from_images(sea_layers())
	return _sea_made


static func sea_layers() -> Array[Image]:
	var sheet: Image = (load(SEA_SHEET) as Texture2D).get_image()
	var side := int(sqrt(float(SEA_FRAMES)))
	var n := sheet.get_width() / side
	var layers: Array[Image] = []
	for i in SEA_FRAMES:
		var layer := sheet.get_region(Rect2i((i % side) * n, (i / side) * n, n, n))
		layer.generate_mipmaps()
		layers.append(layer)
	return layers


## The wind's chop (a tiling normal map) and foam: a web of bubbles, bright
## along the cells' edges, that thins into lace as it breaks up.
func _make_textures() -> void:
	sea_tex = _sea_waves()
	var cn := FastNoiseLite.new()
	cn.seed = 7
	cn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cn.frequency = 0.03
	cn.fractal_type = FastNoiseLite.FRACTAL_FBM
	cn.fractal_octaves = 4
	chop_tex = NoiseTexture2D.new()
	chop_tex.width = 256
	chop_tex.height = 256
	chop_tex.seamless = true
	chop_tex.as_normal_map = true
	chop_tex.bump_strength = 6.0
	chop_tex.noise = cn
	var fn := FastNoiseLite.new()
	fn.seed = 3
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.frequency = 0.07
	fn.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 2
	fn.fractal_gain = 0.4
	foam_tex = NoiseTexture2D.new()
	foam_tex.width = 256
	foam_tex.height = 256
	foam_tex.seamless = true
	foam_tex.noise = fn
	# light focused by the ripples onto the bed: a web of bright lines along
	# the cells' edges
	var kn := FastNoiseLite.new()
	kn.seed = 11
	kn.noise_type = FastNoiseLite.TYPE_CELLULAR
	kn.frequency = 0.035
	kn.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	kn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	caustic_tex = NoiseTexture2D.new()
	caustic_tex.width = 256
	caustic_tex.height = 256
	caustic_tex.seamless = true
	caustic_tex.noise = kn


## Tiles of surface wherever there's water (or the sea's beach, where the
## surf runs up): the map's water mask boxed down to 16 m cells, four to a tile.
func _lay_tiles() -> void:
	for ti in _tiles:
		ti.queue_free()
	_tiles.clear()
	var small := _mask.duplicate() as Image
	while small.get_width() > int(MapDims.SIZE / 16.0):
		small.shrink_x2()  # (box-filtered: a trickle of water still shows)
	var sn := small.get_width()
	var cell := MapDims.SIZE / sn
	var ext := MapDims.HALF + 132.0
	var n := ceili(ext * 2.0 / TILE)
	var x0 := -n * TILE * 0.5
	var pm := PlaneMesh.new()
	pm.size = Vector2(TILE, TILE)
	pm.subdivide_width = int(TILE_SUB[maxi(quality, 0)])
	pm.subdivide_depth = int(TILE_SUB[maxi(quality, 0)])
	# Only salt water moves the vertices. Keep a four-metre grid on flat water
	# for the lights interpolated between vertices on Compatibility.
	var flat := PlaneMesh.new()
	flat.size = pm.size
	flat.subdivide_width = TILE_SUB[0] if Vfx.gl else 0
	flat.subdivide_depth = flat.subdivide_width
	var inland_limit := _sea_x - WaterMap.COAST_REACH - MapDims.SIZE / _mask.get_width()
	var extensions: Array[Rect2] = []
	for tip in river_tips:
		if tip.z <= 0.0:
			break
		var start := Vector2(tip.x, tip.y)
		var end := start + Vector2(cos(tip.w), sin(tip.w)) * 110.0
		extensions.append(Rect2(start, Vector2.ZERO).expand(end).grow(maxf(tip.z, 18.0) + 20.0))
	for tz in n:
		for tx in n:
			var r := Rect2(x0 + tx * TILE, x0 + tz * TILE, TILE, TILE)
			var wet := r.end.x > _sea_x
			if _sea_x < 10000.0 and (r.position.x < -MapDims.HALF or r.position.y < -MapDims.HALF or r.end.x > MapDims.HALF or r.end.y > MapDims.HALF):
				wet = true
			if not wet and (r.position.x < -MapDims.HALF or r.position.y < -MapDims.HALF or r.end.x > MapDims.HALF or r.end.y > MapDims.HALF):
				for extension in extensions:
					if extension.intersects(r):
						wet = true
						break
			if not wet:
				var cx0 := floori((r.position.x + MapDims.HALF) / cell)
				var cz0 := floori((r.position.y + MapDims.HALF) / cell)
				var per := int(TILE / cell)
				for cz in range(maxi(0, cz0 - 1), mini(sn, cz0 + per + 1)):
					for cx in range(maxi(0, cx0 - 1), mini(sn, cx0 + per + 1)):
						var c := small.get_pixel(cx, cz)
						if c.a > 0.0 or c.g > 0.0:
							wet = true
							break
					if wet:
						break
			if not wet:
				continue
			# Outside the map the scenery makes its own islands. Inside, allow a
			# texel for the water mask's linear filtering at the edge of the sea.
			var center := r.get_center().abs()
			var inside := maxf(center.x, center.y) + TILE * 0.5 < MapDims.HALF
			var still := water.coast.is_empty() or (inside and r.end.x < inland_limit)
			_add_surface(r, flat if still else pm)
	# The detailed battlefield water must not expose a square cut through the scenery.
	for ring in [[-x0, MapDims.HALF + 2400.0, 16.0], [MapDims.HALF + 2400.0, MapDims.HALF + 8000.0, 128.0]]:
		for r: Rect2 in sea_surround_rects(ring[0], ring[1], _sea_x):
			_lay_distant_surface(r, float(ring[2]))


## A long strip's bounding box reaches past both sides of the camera. Split
## along existing grid lines so the renderer can cull most of the distant sea.
func _lay_distant_surface(r: Rect2, spacing: float) -> void:
	const BLOCK := 64
	var cells := Vector2i((r.size / spacing).ceil())
	var step := r.size / Vector2(cells)
	var meshes := {}
	for z in range(0, cells.y, BLOCK):
		for x in range(0, cells.x, BLOCK):
			var count := Vector2i(mini(BLOCK, cells.x - x), mini(BLOCK, cells.y - z))
			var plane: PlaneMesh = meshes.get(count)
			if plane == null:
				plane = PlaneMesh.new()
				plane.size = Vector2(count) * step
				plane.subdivide_width = count.x - 1
				plane.subdivide_depth = count.y - 1
				meshes[count] = plane
			_add_surface(Rect2(r.position + Vector2(x, z) * step, plane.size), plane)


func _add_surface(r: Rect2, plane: PlaneMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0  # the waves lift it and carry it about
	mi.position = Vector3(r.get_center().x, WaterMap.LEVEL, r.get_center().y)
	add_child(mi)
	_tiles.append(mi)


static func sea_surround_rects(inner: float, outer: float, shore: float) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if shore >= outer:
		return rects
	for r: Rect2 in [Rect2(-outer, -outer, outer * 2.0, outer - inner),
			Rect2(-outer, inner, outer * 2.0, outer - inner),
			Rect2(-outer, -inner, outer - inner, inner * 2.0),
			Rect2(inner, -inner, outer - inner, inner * 2.0)]:
		if r.has_area():
			rects.append(r)
	return rects


## Continue the generated river into scenery pools instead of cutting it off square.
static func scenery_river_tips(rivers: Array, half: float) -> PackedVector4Array:
	var tips := PackedVector4Array()
	for river: Dictionary in rivers:
		var points: PackedVector3Array = river.pts
		for i in points.size() - 1:
			var a := Vector2(points[i].x, points[i].z)
			var b := Vector2(points[i + 1].x, points[i + 1].z)
			for axis in 2:
				for side in [-1.0, 1.0]:
					if absf(b[axis] - a[axis]) < 0.001:
						continue
					var t: float = (half * side - a[axis]) / (b[axis] - a[axis])
					if t < 0.0 or t > 1.0:
						continue
					var p := a.lerp(b, t)
					if absf(p[1 - axis]) > half:
						continue
					var duplicate := false
					for tip in tips:
						if Vector2(tip.x, tip.y).distance_squared_to(p) < 0.01:
							duplicate = true
					if duplicate:
						continue
					var direction := (b - a).normalized()
					if direction[axis] * side < 0.0:
						direction = -direction
					tips.append(Vector4(p.x, p.y, float(river.w) * 0.5, direction.angle()))
					# shortcut: eight boundary crossings; expand the shader array if generated maps gain more rivers.
					if tips.size() == 8:
						return tips
	tips.resize(8)
	return tips


## A pond or an open coast has no current map to upload or sample.
func _set_river_flow(rivers: Array) -> void:
	if rivers == _flow_of:
		return
	_flow_of = rivers.duplicate(true)
	flow_tex = null if rivers.is_empty() else ImageTexture.create_from_image(flow_image(rivers))
	mat.set_shader_parameter("flow_tex", flow_tex)
	mat.set_shader_parameter("has_river_flow", flow_tex != null)


## The rivers' current for the surface, FLOW_N texels across the map: the
## way the water runs there (R, G: down the river, toward -z overall as
## WaterMap.current_at has it), where across the stream it
## lies (B: 1 under one bank, 2 mid-stream, 3 under the other; 0 off any
## river) and how far down the river (A, metres). From these the shader
## carries the ripples round the bends, slack under the banks, and draws the
## current's lanes running down the stream.
static func flow_image(rivers: Array) -> Image:
	var n := FLOW_N
	var res := MapDims.SIZE / n
	var data := PackedFloat32Array()
	data.resize(n * n * 4)
	var best := PackedFloat32Array()
	best.resize(n * n)
	best.fill(1e9)
	var half := Vector2(MapDims.HALF, MapDims.HALF)
	for r: Dictionary in rivers:
		var pts: PackedVector3Array = r.pts
		if pts.size() < 2:
			continue
		var hw := maxf(float(r.w) * 0.5, 1.0)
		var reach := hw * 1.3 + res
		var pv := PackedVector2Array()
		for q in pts:
			pv.append(Vector2(q.x, q.z))
		if pv[pv.size() - 1].y > pv[0].y:
			pv.reverse()  # (laid out from its source: downstream is toward -z)
		var arc := 0.0
		for k in pv.size() - 1:
			var a := pv[k]
			var ab := pv[k + 1] - a
			var seg := ab.length()
			if seg < 0.001:
				continue
			var dir := ab / seg
			var lo := (a.min(pv[k + 1]) - Vector2(reach, reach) + half) / res
			var hi := (a.max(pv[k + 1]) + Vector2(reach, reach) + half) / res
			for ty in range(maxi(0, floori(lo.y)), mini(n, ceili(hi.y) + 1)):
				var cy := (ty + 0.5) * res - MapDims.HALF
				for tx in range(maxi(0, floori(lo.x)), mini(n, ceili(hi.x) + 1)):
					var off := Vector2((tx + 0.5) * res - MapDims.HALF, cy) - a
					var t := clampf(off.dot(dir), 0.0, seg)
					off -= dir * t
					var d := off.length()
					var i := ty * n + tx
					if d > reach or d >= best[i]:
						continue
					best[i] = d
					data[i * 4] = dir.x
					data[i * 4 + 1] = dir.y
					data[i * 4 + 2] = 2.0 + (d if dir.cross(off) >= 0.0 else -d) / hw
					data[i * 4 + 3] = arc + t
			arc += seg
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBAF, data.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)  # (half the memory; still fine to a metre down a long river)
	return img


## Lighting follows the time of day (Atmosphere's moods).
func apply_mood(d: Dictionary, mood: String) -> void:
	apply_light(d, {mood: 1.0})


## The water under a light that's a blend of moods (mood -> share, as
## Atmosphere.weights: one mood at 1.0 while time stands still).
func apply_light(d: Dictionary, weights: Dictionary) -> void:
	if mat == null:
		return
	var cloudy := _by(weights, {"overcast": 1.0, "rain": 1.0, "rain_dusk": 1.0, "rain_night": 1.0, "snow": 1.0}, 0.55)
	mat.set_shader_parameter("zenith", d.zenith)
	mat.set_shader_parameter("horizon", d.horizon)
	mat.set_shader_parameter("ambient", float(d.ambient))
	mat.set_shader_parameter("clouds", cloudy)
	var night := _by(weights, {"night": 1.0, "rain_night": 1.0}, 0.0)
	mat.set_shader_parameter("cloud_color", Color.WHITE.lerp(Color(0.06, 0.06, 0.06).linear_to_srgb(), night) if night < 1.0 else Color(0.06, 0.06, 0.06).linear_to_srgb())
	# (under cloud there's no glitter, only a sheen)
	mat.set_shader_parameter("sun_k", _by(weights, {"overcast": 0.1, "rain": 0.06, "rain_dusk": 0.04, "rain_night": 0.02, "snow": 0.08, "hazy": 0.55}, 1.0))
	mat.set_shader_parameter("rain", _by(weights, {"rain": 1.0, "rain_dusk": 1.0, "rain_night": 1.0}, 0.0))
	# the caustics need a sun to throw: none under cloud, a faint web by moonlight
	_caustic_k = _by(weights, {"overcast": 0.0, "rain": 0.0, "rain_dusk": 0.0, "rain_night": 0.0, "snow": 0.0, "hazy": 0.5, "night": 0.12, "dawn": 0.7, "dusk": 0.7}, 1.0)
	mat.set_shader_parameter("caustic_k", _caustic_k)
	if caustics:
		caustics.set_strength(_caustic_k * THROWN)
	# rain and a grey sky: a darker, duller sea
	var dull := _by(weights, {"overcast": 1.0, "rain": 1.0, "rain_dusk": 1.0, "rain_night": 1.0, "snow": 1.0, "night": 1.0}, 0.0)
	mat.set_shader_parameter("sea_tint", Color(0.014, 0.072, 0.1).lerp(Color(0.034, 0.068, 0.076), dull))
	# the sea the weather brings: glassy at dawn, a storm sea in the rain (and
	# the breeze getting up through the morning while time passes)
	sea = Vector2.ZERO
	for m in weights:
		sea += (SEA_STATE.get(m, SEA_STATE.day) as Vector2) * float(weights[m])
	if weights.size() <= 1:
		for m in weights:
			sea = SEA_STATE.get(m, SEA_STATE.day)
	_pack()
	for m in [mat, patch_mat]:
		Mats.set_shared(m, "sea", sea)
	mat.set_shader_parameter("shoal_tint", Color(0.05, 0.155, 0.135).lerp(Color(0.07, 0.125, 0.115), dull))


func _process(dt: float) -> void:
	t += dt
	RenderingServer.global_shader_parameter_set("water_time", t)
	if mat and world.atmo and world.atmo.sun:
		# (the caustics fall on the bed along the sun's way down through the
		# water; and the browser lights per vertex, so the water works the sun's
		# glitter out itself)
		var sun: DirectionalLight3D = world.atmo.sun
		mat.set_shader_parameter("sun_dir", sun.global_transform.basis.z.normalized())
		mat.set_shader_parameter("sun_col", sun.light_color * sun.light_energy)
		if caustics:
			caustics.set_sun(sun.light_color * sun.light_energy)
	var disturbed := t < _splash_until
	for k in _wakes.keys():
		var wk: Wake = _wakes[k]
		if t - wk.seen > Wake.LIFE:
			wk.mi.queue_free()
			_wakes.erase(k)
		elif not wk.hidden:
			disturbed = true
	for p in _patches:
		if p[0].visible and t > float(p[1]):
			p[0].visible = false
	_frame_deform(disturbed)


# --- the swell ---------------------------------------------------------------------

## GLSL for the waves (see WAVES). gerst(p, t, n): where the water laid at p
## has gone (x, height, z) under the first `moving` waves, with n the sums its
## normal is made of (n.xz its slope, n.y how far the crests have bunched it);
## ripples(p, t): the slope of the rest; gerst_h(x, t): the height of the
## water at x (one step back to where it was laid). `sea` scales each group.
func waves_glsl(moving: int) -> String:
	var g := "vec3 gerst(vec2 p, float t, out vec3 n) { vec3 d = vec3(0.0); n = vec3(0.0); float a; float c; float s;"
	var f := "vec2 ripples(vec2 p, float t) { vec2 r = vec2(0.0); float a;"
	for i in _waves.size():
		var w: Array = _waves[i]
		var d: Vector2 = w[0]
		var k: float = w[1]
		var amp: float = w[3]
		var grp := "sea.x" if int(w[5]) == 0 else "sea.y"
		var ph := " a = %.6f * p.x + %.6f * p.y - %.6f * t + %.3f;" % [k * d.x, k * d.y, float(w[2]), float(w[4])]
		if i < moving:
			var b := _q * amp
			g += ph + " c = cos(a) * %s; s = sin(a) * %s;" % [grp, grp]
			g += " d += vec3(%.5f * c, %.5f * s, %.5f * c);" % [b * d.x, amp, b * d.y]
			g += " n += vec3(%.6f * c, %.6f * s, %.6f * c);" % [k * amp * d.x, k * b, k * amp * d.y]
		else:
			f += ph + " r += vec2(%.6f, %.6f) * cos(a) * %s;" % [k * amp * d.x, k * amp * d.y, grp]
	var h := "float gerst_h(vec2 x, float t) { vec3 n; vec3 d = gerst(x, t, n); return gerst(x - d.xz, t, n).y; }"
	# (how far the waves have built up at p, out from the beach: see OFFSHORE)
	h += " float offshore(vec2 p) { if (coast.z < 0.5) { return 1.0; } if (scenery_buffer_into(p, coast.x) > 0.0) { return 1.0; } float s = coast.y;"
	h += " float into = p.x - (coast.x + 22.0 * sin(p.y * 0.0105 + s) + 9.0 * sin(p.y * 0.031 + s * 2.3) + 4.0 * sin(p.y * 0.077 + s * 0.7));"
	h += " return smoothstep(OFFSHORE.x, OFFSHORE.y, into); }"
	var wind := Vector2(Fires.WIND.x, Fires.WIND.z).normalized()
	var c := "const float SURF_L = %.2f; const float SURF_C = %.2f; const float SURF_H = %.3f; const float SURGE = %.3f; const vec2 WIND = vec2(%.4f, %.4f); const vec2 OFFSHORE = vec2(%.1f, %.1f); const float FLOW_SHOWN = %.2f; const float SEA_L = %.1f; const float SEA_T = %.1f; const float SEA_FRAMES = %.1f; const float SEA_SLOPE = %.3f;" % [SURF_L, SURF_C, SURF_H, SURGE, wind.x, wind.y, OFFSHORE.x, OFFSHORE.y, FLOW_SHOWN, SEA_L, SEA_T, float(SEA_FRAMES), SEA_SLOPE]
	for i in SEA_CASCADES.size():
		var sc: Array = SEA_CASCADES[i]
		var along := wind.rotated(float(sc[1]))
		c += " const vec2 SEA_DIR_%d = vec2(%.4f, %.4f); const float SEA_SIZE_%d = %.4f; const float SEA_SHOWN_%d = %.3f;" % [i, along.x, along.y, i, float(sc[0]), i, float(sc[2])]
	return c + " " + g + " return d; } " + f + " return r; } " + h


## How far the waves have lifted (or dropped) the water at p just now: 0 off
## the sea, and dying away in the shallows. (A couple of steps back to the
## water that has come to be at p, as gerst_h in the shaders.)
func height_at(p: Vector3) -> float:
	if _mask == null:
		return 0.0
	var k := 0.0
	if absf(p.x) >= MapDims.HALF or absf(p.z) >= MapDims.HALF:
		k = 1.0 if p.x > _sea_x else 0.0
	else:
		var c := _mask.get_pixel(int(p.x + MapDims.HALF), int(p.z + MapDims.HALF))
		k = c.b * smoothstep(0.06, 0.55, c.r)
	if k > 0.0 and water and not water.coast.is_empty():
		k *= smoothstep(OFFSHORE.x, OFFSHORE.y, p.x - water.coast_x(p.z))
	if k <= 0.0:
		return 0.0
	var x0 := p.x
	var z0 := p.z
	for it in 2:
		var ox := 0.0
		var oz := 0.0
		for j in range(0, _wf.size(), 8):
			var c := cos(_wf[j] * x0 + _wf[j + 1] * z0 - _wf[j + 4] * t + _wf[j + 5]) * _wf[j + 7]
			ox += _wf[j + 2] * c
			oz += _wf[j + 3] * c
		x0 = p.x - ox
		z0 = p.z - oz
	var h := 0.0
	for j in range(0, _wf.size(), 8):
		h += _wf[j + 6] * sin(_wf[j] * x0 + _wf[j + 1] * z0 - _wf[j + 4] * t + _wf[j + 5])
	return h * k


## How high above the sea the swash stands at p just now (m): the film of
## water a breaker's run-up sends up the beach and draws back, as the surface
## draws it (surge_at in the shaders; a test holds the two together).
func swash_at(p: Vector3) -> float:
	if water == null or water.coast.is_empty():
		return 0.0
	return swash_height(p.x - water.coast_x(p.z), p.z, float(water.coast.s), t)


## The same, `into` metres out from the shoreline (up the beach: below 0) at
## z along it, on a coast of phase s at water_time `at`.
static func swash_height(into: float, z: float, s: float, at: float) -> float:
	if into < -11.0 or into > 9.0:
		return 0.0
	var run := (into + 1.8 * sin(z * 0.043 + s * 3.0) + 0.7 * sin(z * 0.13 + s) + at * SURF_C) / SURF_L
	var wave := floorf(run)
	var f := run - wave
	var lobes := 0.76 + 0.24 * sin(z * 0.41 + wave * 2.4) * sin(z * 0.13 + wave * 1.3) + 0.1 * sin(z * 1.3 + wave * 4.1)
	return f / SWASH_PEAK * exp(1.0 - f / SWASH_PEAK) * lobes * smoothstep(-11.0, -2.0, into) * (1.0 - smoothstep(2.0, 9.0, into)) * SURGE


# --- the deformation layer -------------------------------------------------------------

## The canvas the layer is drawn on: world metres (x, z) in, texels out. On the
## desktop its values are half floats (a height can be below nought); the
## browser's renderer has no such canvas, so there it holds the foam and the
## churned water only and the surface leaves the heights alone.
func _make_deform(detail: Texture2D) -> void:
	deform_vp = SubViewport.new()
	deform_vp.name = "Deform"
	deform_vp.size = Vector2i.ONE * 1024
	deform_vp.disable_3d = true
	deform_vp.transparent_bg = true
	deform_vp.use_hdr_2d = not Vfx.gl
	deform_vp.gui_disable_input = true
	deform_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	deform_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(deform_vp)
	wake_mat = ShaderMaterial.new()
	wake_mat.shader = Shader.new()
	wake_mat.shader.code = WAKE_SHADER
	wake_mat.set_shader_parameter("foam_tex", foam_tex)
	splash_mat = ShaderMaterial.new()
	splash_mat.shader = Shader.new()
	splash_mat.shader.code = SPLASH_SHADER
	splash_mat.set_shader_parameter("detail_tex", detail)
	_splashes = MultiMesh.new()
	_splashes.transform_format = MultiMesh.TRANSFORM_2D
	_splashes.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_splashes.mesh = q
	_splashes.instance_count = SPLASHES
	# (every one given its values now: the browser's renderer leaves them as it finds them)
	for i in SPLASHES:
		_splashes.set_instance_transform_2d(i, Transform2D(0.0, Vector2.ZERO, 0.0, Vector2.ZERO))
		_splashes.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var mmi := MultiMeshInstance2D.new()
	mmi.multimesh = _splashes
	mmi.material = splash_mat
	deform_vp.add_child(mmi)
	RenderingServer.canvas_item_set_custom_rect(mmi.get_canvas_item(), true, EVERYWHERE)
	mat.set_shader_parameter("deform_tex", deform_vp.get_texture())


## (what's drawn into the layer spreads far from where it was laid: never culled)
const EVERYWHERE := Rect2(-1e5, -1e5, 2e5, 2e5)


## Where the layer lies for this span: centred where the camera looks at the
## water, its corner on a whole texel so what's drawn into it lands on the same
## texels as the camera moves (and doesn't shimmer). [corner, texel (m)]
static func deform_frame(eye: Vector3, look: Vector3, span: float, texels: int) -> Array:
	var reach := deform_reach(eye, look)
	var at := Vector2(eye.x + look.x * reach, eye.z + look.z * reach)
	var texel := span / float(texels)
	return [Vector2(floorf(at.x / texel - texels * 0.5) * texel, floorf(at.y / texel - texels * 0.5) * texel), texel]


## How far along its view the camera meets the water (m): never out toward the
## horizon, where a low camera looks, but a few heights off at most.
static func deform_reach(eye: Vector3, look: Vector3) -> float:
	var up := maxf(eye.y - WaterMap.LEVEL, 2.0)
	return minf(up / maxf(-look.y, 0.12), up * 3.0 + 80.0)


## The span to cover that reach with: the smallest that takes in what the
## camera sees with room to spare, kept until the camera has pulled back past
## it or come in to half of it (so it doesn't flick between two as she hovers).
static func deform_span(reach: float, current: float) -> float:
	var want := reach * 2.4 + 80.0
	if current > 0.0 and want <= current and want >= current * 0.5:
		return current
	for sp: float in DEFORM_SPANS:
		if sp >= want * 1.2:
			return sp
	return DEFORM_SPANS[-1]


## Each frame: the layer laid where the camera looks, or left undrawn (and the
## surface told to skip it) while nothing disturbs the water.
func _frame_deform(disturbed: bool) -> void:
	if deform_vp == null or mat == null:
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if not disturbed or cam == null:
		if deform_map.z != 0.0:
			deform_map = Vector4.ZERO
			deform_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			mat.set_shader_parameter("deform_map", deform_map)
		return
	var eye := cam.global_position
	var look := -cam.global_transform.basis.z
	_deform_span = deform_span(deform_reach(eye, look), _deform_span)
	var f := deform_frame(eye, look, _deform_span, deform_vp.size.x)
	var corner: Vector2 = f[0]
	var texel: float = f[1]
	deform_map = Vector4(corner.x, corner.y, 1.0 / _deform_span, texel)
	deform_vp.canvas_transform = Transform2D(0.0, Vector2.ONE / texel, 0.0, -corner / texel)
	deform_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	splash_mat.set_shader_parameter("texel", texel)
	mat.set_shader_parameter("deform_map", deform_map)


# --- wakes -----------------------------------------------------------------------------

## The wake a boat leaves: samples of where she was, every few metres - her
## stern (the wash spreads from there, and the waves that follow her, their
## crests square across her track) and her bow (the bow wave's two arms run out
## from there in a V) - drawn into the deformation layer as three strips whose
## spreading and fading the shader works out from each sample's age. A ring of
## slots: the newest overwrites the oldest, with a collapsed "break" between.
class Wake:
	const CAP := 72
	const LIFE := 16.0
	const PER := 7  # vertices a slot: the wash (port, middle, starboard), each arm (inner, outer)
	const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var mi: MeshInstance2D
	var mesh := ArrayMesh.new()
	var verts := PackedVector2Array()  # where the sample was laid (x, z)
	var uvs := PackedVector2Array()  # its side of the strip, when it was laid
	var c0 := PackedFloat32Array()  # which way was starboard (x, z), which strip (0 the wash, -1 / 1 the arms), her half-beam
	var c1 := PackedFloat32Array()  # her speed (m/s), how hard she was going
	var idx := PackedInt32Array()
	var head := 0
	var last := Vector3.INF  # where the last sample was laid
	var seen := 0.0
	var hidden := false

	func _init() -> void:
		var n := CAP * PER
		verts.resize(n)
		uvs.resize(n)
		c0.resize(n * 4)
		c1.resize(n * 2)
		# each slot to the next: the wash two quads across, each arm one
		for s in CAP:
			var a := s * PER
			var b := ((s + 1) % CAP) * PER
			for q in [[0, 1], [1, 2], [3, 4], [5, 6]]:
				var i0: int = q[0]
				var i1: int = q[1]
				for j in [a + i0, b + i0, a + i1, a + i1, b + i0, b + i1]:
					idx.append(j)

	## Every slot collapsed onto her first sample, none of it laid yet.
	func start(at: Vector3, bow: Vector3, side: Vector3) -> void:
		for s in CAP:
			put(s, at, bow, side, 1e7, 0.0, 0.0, 0.0)

	## Writes slot s: the samples at the stern and the bow, `side` to starboard.
	func put(s: int, stern: Vector3, bow: Vector3, side: Vector3, born: float, hb: float, v: float, k: float) -> void:
		var a := s * PER
		v = minf(v, 25.0)
		for i in PER:
			var at := stern if i < 3 else bow
			var j := a + i
			verts[j] = Vector2(at.x, at.z)
			c0[j * 4] = side.x
			c0[j * 4 + 1] = side.z
			c0[j * 4 + 2] = 0.0 if i < 3 else (-1.0 if i < 5 else 1.0)
			c0[j * 4 + 3] = hb
			c1[j * 2] = v
			c1[j * 2 + 1] = k
		uvs[a] = Vector2(-1, born)
		uvs[a + 1] = Vector2(0, born)
		uvs[a + 2] = Vector2(1, born)
		uvs[a + 3] = Vector2(-1, born)
		uvs[a + 4] = Vector2(1, born)
		uvs[a + 5] = Vector2(-1, born)
		uvs[a + 6] = Vector2(1, born)

	func commit() -> void:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_CUSTOM0] = c0
		arr[Mesh.ARRAY_CUSTOM1] = c1
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.clear_surfaces()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, FORMAT)


## A boat under way, each frame: `key` her entity, her stern and bow on the
## water, her half-beam, speed (m/s) and how hard she's going (0-1).
## `shown`: false while she's hidden from us (her wake hides with her).
func wake(key: int, stern: Vector3, bow: Vector3, half_beam: float, speed: float, k: float, shown: bool) -> void:
	var wk: Wake = _wakes.get(key)
	if wk == null:
		if speed < 0.8 or not shown or deform_vp == null:
			return
		wk = Wake.new()
		wk.mi = MeshInstance2D.new()
		wk.mi.mesh = wk.mesh
		wk.mi.material = wake_mat
		deform_vp.add_child(wk.mi)
		RenderingServer.canvas_item_set_custom_rect(wk.mi.get_canvas_item(), true, EVERYWHERE)
		_wakes[key] = wk
		wk.start(stern, bow, (bow - stern).cross(Vector3.UP).normalized())
	if not shown:
		# hidden from us: her wake goes with her, and starts afresh where she's
		# seen again (it mustn't give away where she went)
		wk.mi.visible = false
		wk.hidden = true
		return
	if wk.hidden:
		wk.hidden = false
		wk.mi.visible = true
		wk.last = Vector3.INF
		wk.start(stern, bow, (bow - stern).cross(Vector3.UP).normalized())
		wk.commit()
	if speed < 0.8:
		return  # (stopped: what's there fades)
	wk.seen = t
	var side := (bow - stern).cross(Vector3.UP).normalized()
	if side == Vector3.ZERO:
		return
	if wk.last == Vector3.INF or Defs.flat(stern - wk.last).length() > clampf(speed * 0.22, 1.2, 4.0):
		# lay this sample down; the next slot (the oldest) becomes the break
		wk.last = stern
		wk.put(wk.head, stern, bow, side, t, half_beam, speed, k)
		wk.head = (wk.head + 1) % Wake.CAP
	# the head slot follows her every frame, the break collapsed onto it
	wk.put(wk.head, stern, bow, side, t, half_beam, speed, k)
	var nb := (wk.head + 1) % Wake.CAP
	wk.put(nb, stern, bow, side, 1e7, half_beam, speed, k)
	wk.commit()


# --- foam and oil ------------------------------------------------------------------------

func _make_patches() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	pm.subdivide_width = 6
	pm.subdivide_depth = 6
	for i in PATCHES:
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = patch_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_patches.append([mi, 0.0])


## A patch of foam (RING, BOIL) or oil (OIL) on the water at p, `r` metres
## across at its widest, lasting `secs`. Foam goes into the deformation layer
## (a ring's ripples run out over the water with it); oil lies on the surface.
func foam(p: Vector3, r: float, secs: float, kind: int) -> void:
	if kind != OIL:
		if _splashes == null:
			return
		_splashes.set_instance_transform_2d(_splash_i, Transform2D(randf() * TAU, Vector2(r, r), 0.0, Vector2(p.x, p.z)))
		# (laid at, seconds, kind with a seed in its fraction, its size)
		_splashes.set_instance_custom_data(_splash_i, Color(t, secs, float(kind) + randf() * 0.9, r))
		_splash_i = (_splash_i + 1) % SPLASHES
		_splash_until = maxf(_splash_until, t + secs)
		return
	if _patches.is_empty():
		return
	var e: Array = _patches[_patch_i]
	_patch_i = (_patch_i + 1) % _patches.size()
	var mi: MeshInstance3D = e[0]
	mi.position = Vector3(p.x, WaterMap.LEVEL, p.z)
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3(r, 1.0, r)
	Mats.set_inst(mi, &"fp", Vector4(t, secs, float(kind), randf() * 10.0))
	mi.visible = true
	e[1] = t + secs


# --- shaders -----------------------------------------------------------------------------

## The surface. ALBEDO is the light the water scatters back up (lit by the sun,
## so a ship's shadow falls on it) and foam; EMISSION is the bed seen through
## the water - the screen behind it, bent by the ripples and dimmed by how
## much water the eye looks through, red going first - and the sky reflected,
## more the flatter you look across it. The sun's glitter is in light() (in
## fragment() where the lighting is per vertex: the browser build). WQ is the
## The caustic net (High up), shared by the bed (WATER_SHADER) and the light
## thrown up off the water (Caustics), so the two move as one: cells whose
## centres wander, the light gathered in thin lines where two cells meet and
## brightest at the nodes where three do; broader, softer and dimmer the
## farther the light has come from the surface (`soft` 0..1). The chop warps
## it slowly, so it flows and re-forms rather than sliding. Needs `chop_tex`
## and `water_time`.
const CAUSTICS_GLSL := """
vec2 caustic_hash(vec2 c) {
	return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
}

float caustic_net(vec2 x, float t, float soft) {
	float px = length(fwidth(x));
	if (px >= 0.6) { return 0.0; }  // the net has faded below a pixel
	vec2 n = floor(x);
	vec2 f = fract(x);
	float f1 = 8.0;
	float f2 = 8.0;
	float f3 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			// (a centre anywhere in its cell, wandering about it: no rows or columns)
			vec2 h = caustic_hash(n + g);
			vec2 o = 0.5 + 0.5 * sin(t * (0.6 + 0.8 * h.yx) + 6.2831 * h);
			vec2 offset = g + o - f;
			float d = dot(offset, offset);
			if (d < f1) {
				f3 = f2;
				f2 = f1;
				f1 = d;
			} else if (d < f2) {
				f3 = f2;
				f2 = d;
			} else if (d < f3) {
				f3 = d;
			}
		}
	}
	// Only the nearest three cells need their actual distances.
	f1 = sqrt(f1);
	f2 = sqrt(f2);
	f3 = sqrt(f3);
	// Widen subpixel lines and fade the net before it sparkles.
	float w = max(mix(0.05, 0.14, soft), px * 1.2);
	float line = 1.0 - smoothstep(0.0, w, f2 - f1);
	float node = 1.0 - smoothstep(0.0, w * 3.0, f3 - f1);
	return (line * line * 0.85 + node * node * 2.2) * mix(1.0, 0.45, soft) * (1.0 - smoothstep(0.25, 0.6, px));
}

// the light at p (m): two nets of cells about 0.6 and 0.45 m across,
// scrolling different ways, where both are bright the light comes together
// brightest (the min), the rest of each net fainter; `split` shifts it for a
// colour's own fringe
float caustic_light(vec2 p, float soft, float split) {
	// warped by the slow swell of the chop at two scales, so no line runs straight
	vec2 warp = texture(chop_tex, p / 23.0 + vec2(water_time * 0.008, -water_time * 0.006)).xy - 0.5;
	warp += (texture(chop_tex, p / 7.3 - vec2(water_time * 0.011, water_time * 0.007)).xy - 0.5) * 0.5;
	vec2 q = p + warp * 1.1 + split;
	// the two nets turned against each other (37 and -21 degrees) at scales
	// that never line up
	vec2 qa = mat2(vec2(0.7986, 0.6018), vec2(-0.6018, 0.7986)) * q;
	vec2 qb = mat2(vec2(0.9336, -0.3584), vec2(0.3584, 0.9336)) * q;
	float a = caustic_net(qa / 0.6 + vec2(water_time * 0.05, water_time * 0.02), water_time * 0.5, soft);
	float b = caustic_net(qb / 0.437 - vec2(water_time * 0.03, -water_time * 0.045) + 3.1, water_time * 0.6 + 1.0, soft);
	return min(a, b) * 1.6 + (a + b) * 0.3;
}
"""

## Water quality: Low (0) draws no see-through water, which saves copying the
## screen every frame; Medium (1) shows the light the ripples focus on the bed
## as one drifting web; High (2) two, warped by the chop, plus the banks, trees,
## bridges and boats on the screen mirrored in it (mirror()), the wind's streaks
## of foam in a blow, and Caustics throwing the light back up onto the hulls and
## banks; Ultra (3) splits the web's colours.
const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, ambient_light_disabled;

#define WQ __WQ__

global uniform float water_time;
uniform bool terrain_reflections = false;
uniform sampler2D water_mask : hint_default_transparent, filter_linear, repeat_disable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D chop_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;
// the wind sea: slope downwind and across, the breaking crests' foam, height (WaterView.SEA_CASCADES)
// (the browser's renderer has sixteen textures to a shader, its lights' and
// shadows' among them, and the water's are all spoken for: there the sea
// keeps the rippled pattern the rivers use)
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define BAKED_SEA 0
#else
#define BAKED_SEA 1
uniform sampler2DArray sea_waves : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#if WQ >= 1
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// (only ever read at full size: no mipmaps of the screen to make each frame)
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
#endif
#if WQ >= 1
uniform sampler2D caustic_tex : filter_linear_mipmap, repeat_enable;
uniform float caustic_k = 1.0;  // the sun's share in them (none under cloud)
#endif
// the rivers' current (WaterView.flow_image)
uniform bool has_river_flow = false;
uniform sampler2D flow_tex : hint_default_black, filter_linear, repeat_disable;
// what disturbs the water (WaterView's deformation layer): how far it lifts
// the surface (m), the foam on it, the air churned under it
uniform sampler2D deform_tex : hint_default_black, filter_linear, repeat_disable;
uniform vec4 deform_map = vec4(0.0);  // its corner (x, z), 1 / its span, a texel (m)
// a depth read back to clip space: OpenGL's (the browser build's) runs -1..1, Vulkan's 0..1
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform float sea_x = 1e9;
uniform vec3 coast = vec3(0.0);  // the shoreline's mean x, its seed, 1 if there's a sea
uniform vec2 sea = vec2(0.85, 0.6);  // how big the swell and the wind sea run (WaterView.SEA_STATE)
uniform vec3 zenith : source_color = vec3(0.22, 0.42, 0.74);
uniform vec3 horizon : source_color = vec3(0.68, 0.76, 0.84);
uniform float clouds = 0.55;
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform float ambient = 0.55;
uniform float sun_k = 1.0;  // how sharp the sun is on the water (a blur under cloud)
uniform float rain = 0.0;
// the sun, for the glitter where the lighting is per vertex
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col = vec3(1.0);
// (linear colours) what the water scatters back: peaty green-brown fresh
// water, blue-green sea, the breakers clouded with sand
uniform vec3 fresh_tint : source_color = vec3(0.075, 0.09, 0.046);
uniform vec3 sea_tint : source_color = vec3(0.014, 0.072, 0.1);
uniform vec3 shoal_tint : source_color = vec3(0.055, 0.2, 0.18);  // (the sea over sand: greener, paler)
uniform vec3 surf_tint : source_color = vec3(0.34, 0.4, 0.3);
// how fast each colour dies away through a metre of water
uniform vec3 fresh_absorb = vec3(1.25, 1.05, 1.3);
uniform vec3 sea_absorb = vec3(0.72, 0.3, 0.27);
uniform vec3 foam_col : source_color = vec3(0.92, 0.94, 0.94);
const float SHADE_DEPTH = 1.8;  // how far down (m, along the look) the water's shade is taken
const float SHADE_THROW = 2.2;  // ...and how far along the water (m) that may carry it

varying vec3 wpos;
varying vec2 gp;  // where this water lies at rest (the waves are worked out from there)
varying float swell_k;
varying float glint;
varying float crest_k;  // how high a crest stands here, thin enough for the sun to shine through

__WAVES__
""" + SWASH_LOBES + """

vec4 wmask(vec2 p) {
	if (abs(p.x) >= __MAP_HALF__ || abs(p.y) >= __MAP_HALF__) {
		vec4 sea_mask = scenery_sea_mask(p, sea_x);
		return sea_mask.g > 0.0 || sea_mask.a > 0.5 ? sea_mask : scenery_river_mask(p);
	}
	return textureLod(water_mask, (p + __MAP_HALF__) / __MAP_SIZE__, 0.0);
}

// metres out to sea from the shoreline (WaterMap.coast_x); negative up the beach
float coast_into(vec2 p) {
	if (max(abs(p.x), abs(p.y)) > __MAP_HALF__) {
		return max(p.x - scenery_shore(p, coast.x), scenery_buffer_into(p, coast.x));
	}
	float s = coast.y;
	return p.x - (coast.x + 22.0 * sin(p.y * 0.0105 + s) + 9.0 * sin(p.y * 0.031 + s * 2.3) + 4.0 * sin(p.y * 0.077 + s * 0.7));
}

// how far the breakers have come: its fraction is 0 on a breaker's front,
// rising to 1 just ahead of the next (the fronts bend along the shore)
float surf_run(vec2 p, float into) {
	return (into + 1.8 * sin(p.y * 0.043 + coast.y * 3.0) + 0.7 * sin(p.y * 0.13 + coast.y) + water_time * SURF_C) / SURF_L;
}

float surf_phase(vec2 p, float into) {
	return fract(surf_run(p, into));
}

// the run-up behind a breaker: the water surges up the sand and drains away
float surge_at(vec2 p, float into) {
	float run = surf_run(p, into);
	float s = fract(run);
	return swash_rise(s) * swash_lobes(p.y, floor(run)) * smoothstep(-11.0, -2.0, into) * (1.0 - smoothstep(2.0, 9.0, into));
}

// a breaker rising as the water shoals under it, steepest just before it spills
float surf_hump(vec2 p, float into) {
	float s = surf_phase(p, into);
	// A periodic crest has no height jump at the phase wrap, which drew a hard offshore ribbon.
	float crest = pow(0.5 + 0.5 * cos((s - 0.82) * 6.2831853), 4.0);
	float broken = 0.45 + 0.2 * sin(p.y * 0.11 + coast.y);
	return crest * broken * smoothstep(20.0, 7.0, into) * smoothstep(-1.0, 3.0, into);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	gp = wpos.xz;
	vec4 m = wmask(gp);
	// the waves out at sea, building up away from the beach (in nearer the surf
	// takes over; still on rivers and ponds)
	float into = coast.z > 0.5 ? coast_into(gp) : 1e4;
	swell_k = m.b * smoothstep(0.06, 0.55, m.r) * smoothstep(OFFSHORE.x, OFFSHORE.y, into);
	vec3 n;
	vec3 d = vec3(0.0);
	if (swell_k > 0.0) {
		d = gerst(gp, water_time, n) * swell_k;
	}
	if (coast.z > 0.5 && m.b > 0.5 && into > -11.0 && into < 20.0) {
		d.y += surge_at(gp, into) * SURGE + surf_hump(gp, into) * SURF_H * sea.x;
	}
	VERTEX += d;
	wpos += d;
}

// the chop's slopes at p, `size` metres to a tile, carried along at `vel`
// m/s. On a river (`bends`) two layers are carried, each only a few seconds
// before it fades out and starts afresh as the other fades in (a flow map), so
// the ripples follow the stream round its bends without smearing. `lag` puts
// each stretch of the river at its own point in that cycle, so the whole
// river doesn't pulse together.
vec2 chop_at(vec2 p, float size, vec2 off, vec2 vel, bool bends, float lag) {
	vec2 uv = p / size + off;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	if (!bends) {
		return textureGrad(chop_tex, uv - vel * water_time / size, dx, dy).xy * 2.0 - 1.0;
	}
	float ph = fract(water_time * 0.25 + lag);
	float ph2 = fract(water_time * 0.25 + lag + 0.5);
	vec2 a = textureGrad(chop_tex, uv - vel * ph * 4.0 / size, dx, dy).xy * 2.0 - 1.0;
	vec2 b = textureGrad(chop_tex, uv + vec2(0.37, 0.61) - vel * ph2 * 4.0 / size, dx, dy).xy * 2.0 - 1.0;
	// (two layers blended lose some of their relief, most when evenly mixed: given back)
	float w = abs(ph - 0.5) * 2.0;
	return mix(a, b, w) * inversesqrt(w * w + (1.0 - w) * (1.0 - w));
}

#if BAKED_SEA
// the wind sea at p, the patch laid `size` times its own size along `dir`
// (and so played sqrt(size) times slower: a wave four times as long runs
// twice as fast and takes twice as long to pass). Two frames, blended. .xy
// its slope in the world, .z the foam its breaking crests have left, .w its
// height (as stored, about a half).
vec4 sea_patch(vec2 p, vec2 dir, float size, float lag) {
	vec2 uv = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x))) / (SEA_L * size);
	// (a mipmap sharper than the pixel asks: looked along, the waves' facets
	// are what the sea is made of, and averaging them all away leaves it oiled)
	vec2 dx = dFdx(uv) * 0.45;
	vec2 dy = dFdy(uv) * 0.45;
	float f = fract(water_time / (SEA_T * sqrt(size)) + lag) * SEA_FRAMES;
	float i0 = floor(f);
	vec4 a = textureGrad(sea_waves, vec3(uv, i0), dx, dy);
	vec4 b = textureGrad(sea_waves, vec3(uv, mod(i0 + 1.0, SEA_FRAMES)), dx, dy);
	vec4 v = mix(a, b, f - i0);
	vec2 sl = (v.rg * 2.0 - 1.0) * SEA_SLOPE;
	return vec4(sl.x * dir + sl.y * vec2(-dir.y, dir.x), v.b, v.a);
}
#endif

#if WQ >= 2
#if WQ >= 3
#define MIRROR_STEPS 16
#else
#define MIRROR_STEPS 11
#endif
// how far in front of the eye the opaque world lies at uv (metres, along -z)
float scene_z(vec2 uv, mat4 ip) {
	vec2 zw = (ip * vec4(0.0, 0.0, NDC_Z(textureLod(depth_tex, uv, 0.0).r), 1.0)).zw;
	return -zw.x / zw.y;
}

vec2 to_uv(vec3 v, mat4 pr) {
	vec4 c = pr * vec4(v, 1.0);
	return c.xy / c.w * 0.5 + 0.5;
}

// what stands above the water mirrored in it - a bank, the trees, a bridge, a
// ship: a ray marched out along the reflection over the screen in growing
// strides, then narrowed down to where it meets something. .a how sure it is
// (0: nothing there, or off the screen, so the sky shows instead).
vec4 mirror(vec3 o, vec3 dir, float dist, float previous, mat4 pr, mat4 ip) {
	float stride = max(0.35, dist * 0.012);
	vec3 a = o;
	for (int i = 0; i < MIRROR_STEPS; i++) {
		vec3 b = a + dir * stride;
		if (b.z > -0.2) {
			break;  // (back past the eye)
		}
		vec2 uv = to_uv(b, pr);
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		float behind = -b.z - scene_z(uv, ip);
		// Only refine a crossing from in front of the depth surface. A ray
		// already behind a foreground hull must not mirror its silhouette.
		if (previous <= 0.0 && behind > 0.0 && behind < stride * 1.5 + 0.6) {
			vec3 lo = a;
			vec3 hi = b;
			float gap = behind;
			for (int j = 0; j < 4; j++) {
				vec3 m = (lo + hi) * 0.5;
				float mid_gap = -m.z - scene_z(to_uv(m, pr), ip);
				if (mid_gap > 0.0) {
					gap = mid_gap;
					hi = m;
				} else {
					lo = m;
				}
			}
			uv = to_uv(hi, pr);
			// A silhouette is a depth discontinuity, not a surface crossing.
			// Reject its residual after refinement; never grow this thickness
			// with the march stride or distant banks become thick mirrors.
			float confidence = 1.0 - smoothstep(0.15, 0.6, gap);
			if (confidence > 0.0) {
				vec2 e = smoothstep(vec2(0.0), vec2(0.07), uv) * (vec2(1.0) - smoothstep(vec2(0.93), vec2(1.0), uv));
				return vec4(textureLod(screen_tex, uv, 0.0).rgb, confidence * e.x * e.y * (1.0 - smoothstep(0.5, 1.0, float(i) / float(MIRROR_STEPS))));
			}
		}
		// (passing behind something nearer: it may come out beyond it)
		previous = behind;
		a = b;
		stride *= 1.4;
	}
	return vec4(0.0);
}
#endif

float lace(vec2 p) {
	// (fine bubbles in the coarser net)
	vec2 q = p;
	float a = texture(foam_tex, q / 3.3 + vec2(water_time * 0.011, water_time * 0.006)).r;
	float b = texture(foam_tex, q / 1.35 - vec2(water_time * 0.017, -water_time * 0.01)).r;
	float c = texture(foam_tex, q / 0.43 + vec2(water_time * 0.02, 0.013)).r;
	// (and thicker here, thinner there, as the water under it wells up and draws apart)
	float d = texture(detail_tex, p / 6.1 + vec2(0.0, water_time * 0.004)).r;
	// (a net within a net: the big holes of the coarse one laced across by the finer)
	return max(a, b * 0.94) * 0.72 + c * 0.16 + d * 0.2 - 0.06;
}

// the slope of the rings spreading from raindrops, one to a cell
vec2 drops(vec2 p, float seed) {
	vec2 cell = floor(p / 1.3);
	vec2 f = fract(p / 1.3) - 0.5;
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233)) + seed) * 43758.5453);
	float ph = fract(water_time * 1.1 + h);
	vec2 d = f - (vec2(fract(h * 7.1), fract(h * 13.7)) - 0.5) * 0.5;
	float r = length(d);
	float wave = sin((r - ph * 0.42) * 45.0) * smoothstep(0.08, 0.0, abs(r - ph * 0.42)) * (1.0 - ph);
	return d / max(r, 0.001) * wave * 0.5;
}

#if WQ >= 1
// (Medium) a web of light lines where the cells of the caustic noise meet:
// crisp in the shallows, softer and broader deeper down, where the light that
// came together has spread again (`soft` 0..1)
float caustic_web(vec2 uv, float soft) {
	float c = textureLod(caustic_tex, uv, soft).r;
	return pow(1.0 - smoothstep(0.0, mix(0.16, 0.32, soft), c), mix(2.6, 1.6, soft)) * mix(1.0, 0.5, soft);
}

#if WQ >= 2
// CAUSTICS_GLSL
#endif

// the light the ripples focus on the bed at p, as a share of the sunlight: from
// High up the net worked out here (CAUSTICS_GLSL); on Ultra each colour comes
// together a little apart from the others, as the water splits the light
vec3 caustics(vec2 p, float soft) {
#if WQ >= 3
	float s = 0.012 * (0.5 + soft);
	return vec3(caustic_light(p, soft, -s), caustic_light(p, soft, 0.0), caustic_light(p, soft, s));
#elif WQ >= 2
	return vec3(caustic_light(p, soft, 0.0));
#else
	// (Medium, the browser's: one web, from the noise texture)
	return vec3(caustic_web(p / 26.0 + vec2(water_time * 0.009, water_time * 0.004), soft) * 0.8);
#endif
}

#endif

// (the swash's rim only where the surf runs: not round a quay or a far shore's rocks)
float zone_edge(float into) {
	return smoothstep(-12.0, -9.0, into);
}

// `amt` of foam: solid white at 1, opening into a lace of bubbles as it thins
float foam_of(float amt, float l) {
	return smoothstep(1.0 - amt - 0.08, 1.0 - amt + 0.3, l) * smoothstep(0.0, 0.08, amt);
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 m = wmask(p);
	float salt = m.b;
	float into = coast.z > 0.5 ? coast_into(p) : 1e4;
#if WQ >= 1
	// (on the sea's beach the surf may run up over the sand; and along a bank
	// the water ends where the ground rises out of it, not on the mask's
	// squares: it's drawn a stride in under the bank, for the ground to hide)
	if (m.a < 0.5 && !(salt > 0.5 && into > -12.0) && m.g < 0.62) {
		discard;
	}
#else
	if (m.a < 0.5) {
		discard;
	}
#endif
	float dist = length(VERTEX);
	float far = smoothstep(80.0, 360.0, dist);
	// the surface: the waves, the short ones on them, the wind's chop on those
	// (rougher in the gusts that darken patches of the water)
	vec3 gn = vec3(0.0);
	vec2 short_waves = vec2(0.0);
	if (swell_k > 0.0) {
		gerst(gp, water_time, gn);
		gn *= swell_k;
		short_waves = ripples(gp, water_time) * swell_k;
	}
	float bunch = gn.y;  // how far the crests have bunched the water: where it breaks
	// (the slopes drawn steeper than they are, so the waves read from above)
	vec2 g = gn.xz * mix(2.6, 1.5, far) + short_waves * 1.5;
	if (coast.z > 0.5 && salt > 0.5 && into > -1.4 && into < 20.4) {
		// the faces of the breakers coming in
		g.x += (surf_hump(p + vec2(0.4, 0.0), into + 0.4) - surf_hump(p - vec2(0.4, 0.0), into - 0.4)) * 1.25 * SURF_H * sea.x * 3.2;
	}
	// the current: a river runs down its bed (fastest in mid-stream, slack
	// under the banks), the sea's chop runs before the wind, a pond's barely drifts
	vec4 fl = vec4(0.0);
	if (has_river_flow) {
		fl = textureLod(flow_tex, (p + __MAP_HALF__) / __MAP_SIZE__, 0.0);
	}
	float river = (1.0 - salt) * step(0.5, fl.b);
	float across = fl.b - 2.0;
	float spd = clamp(1.0 - across * across, 0.2, 1.0);
	vec2 vel = mix(mix(WIND * 0.05, fl.rg * FLOW_SHOWN * spd, river), WIND * 0.2, salt);
	bool bends = river > 0.5;
	float gust = texture(detail_tex, p / 260.0 + vec2(water_time * 0.0035, water_time * 0.001)).r;
	float lag = bends ? textureLod(detail_tex, p / 37.0, 0.0).r * 3.0 : 0.0;
	// a wake, a splash, a hull going down: the waves they send out, the foam
	// they leave, the water they've churned full of air (faded out toward the
	// layer's edge, so its end is never a line on the water)
	vec3 dfm = vec3(0.0);
	vec2 dslope = vec2(0.0);
	if (deform_map.z > 0.0) {
		vec2 duv = (p - deform_map.xy) * deform_map.z;
		vec2 de = min(duv, 1.0 - duv);
		float dk = smoothstep(0.0, 0.05, min(de.x, de.y));
		if (dk > 0.0) {
			dfm = textureLod(deform_tex, duv, 0.0).rgb * dk;
#if WQ >= 1
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
			// (its slopes, taken no finer than a pixel sees: from far off the
			// waves average out rather than glitter)
			float dm = max(deform_map.w, length(fwidth(p)) * 0.6);
			float du = dm * deform_map.z;
			dslope = vec2(textureLod(deform_tex, duv + vec2(du, 0.0), 0.0).r - textureLod(deform_tex, duv - vec2(du, 0.0), 0.0).r,
				textureLod(deform_tex, duv + vec2(0.0, du), 0.0).r - textureLod(deform_tex, duv - vec2(0.0, du), 0.0).r) * dk / (2.0 * dm);
#endif
#endif
		}
	}
	float aer = clamp(dfm.b, 0.0, 1.0);
	// (where a turning boat's wake lies over itself it must not stand up into a wall)
	g += clamp(dslope, vec2(-0.8), vec2(0.8)) * 1.6;
	// fresh water: the wind's ripples, carried on the current
	vec2 c1 = vec2(0.0);
	vec2 c2 = vec2(0.0);
#if BAKED_SEA
	float rippled = 1.0 - salt;
#else
	float rippled = 1.0;
#endif
	if (rippled > 0.01) {
		c1 = chop_at(p, 12.0, vec2(0.0), vel, bends, lag);
#if WQ >= 1
		c2 = chop_at(p, 4.7, vec2(0.31, 0.17), vel * 1.2 + vec2(-vel.y, vel.x) * 0.25, bends, lag + 0.25);
#endif
	}
	// the sea: the wind's own waves, no two alike, the ripples on them and the
	// long uneven heave under them, and the foam their breaking crests leave
	vec2 wind_sea = vec2(0.0);
	vec2 wind_broad = vec2(0.0);
	float white = 0.0;
#if BAKED_SEA
	if (salt > 0.01) {
		vec4 w0 = sea_patch(p, SEA_DIR_0, SEA_SIZE_0, 0.0);
		wind_broad = w0.xy * SEA_SHOWN_0;
		white = w0.z;
#if WQ >= 2
		wind_broad += sea_patch(p, SEA_DIR_3, SEA_SIZE_3, 0.37).xy * SEA_SHOWN_3;
#endif
		wind_sea = wind_broad;
#if WQ >= 1
		wind_sea += sea_patch(p, SEA_DIR_1, SEA_SIZE_1, 0.71).xy * SEA_SHOWN_1;
#endif
#if WQ >= 2
		float fine = 1.0 - smoothstep(40.0, 220.0, dist);
		if (fine > 0.0) {
			wind_sea += sea_patch(p, SEA_DIR_2, SEA_SIZE_2, 0.19).xy * SEA_SHOWN_2 * fine;
		}
#endif
	}
#endif
	// the current's lanes: smooth slicks and lines of bubbles drawn out down
	// the stream and carried along it (off the map's edge the flow map has no
	// more river to follow)
	float lane = 0.5;
	float lane_k = 0.0;
#if WQ >= 1
	vec2 lq = vec2(across * 0.45, (fl.a - water_time * FLOW_SHOWN * 0.85) * 0.0042);
	vec2 lqx = dFdx(lq);
	vec2 lqy = dFdy(lq);
	if (bends) {
		lane = textureGrad(foam_tex, lq, lqx, lqy).r;
		lane_k = (1.0 - smoothstep(-25.0, 5.0, max(abs(p.x), abs(p.y)) - __MAP_HALF__)) * (1.0 - smoothstep(0.75, 1.1, abs(across)));
	}
#endif
	// (the chop is the wind sea's own: it gets up with it in a blow; the fine
	// ripples fade out with distance, before they shimmer)
	float chop = mix(0.2, 0.34, salt) * mix(0.55, 1.45, smoothstep(0.3, 0.75, gust)) * mix(1.0, 0.45 + 0.75 * sea.y, salt);
	// (the slicks lie glassy among the rippled lanes; the current roughens mid-stream)
	chop *= mix(1.0, mix(0.3, 1.25, smoothstep(0.1, 0.4, lane)) * mix(0.8, 1.15, spd), lane_k);
	// a riffle: where a river runs shallow over a ford's stones it breaks into
	// short steep ripples, with flecks of white carried down the stream
	float riffle = 0.0;
	float rfleck = 0.0;
#if WQ >= 1
	vec2 rq = vec2(across * 0.55, (fl.a - water_time * FLOW_SHOWN * 1.4) * 0.21);
	vec2 rqx = dFdx(rq);
	vec2 rqy = dFdy(rq);
	if (bends) {
		rfleck = textureGrad(foam_tex, rq, rqx, rqy).r;
		riffle = lane_k * (1.0 - smoothstep(0.1, 0.22, m.r)) * smoothstep(0.35, 0.75, spd) * step(0.5, m.a);
	}
#endif
	chop *= 1.0 + 1.3 * riffle;
	// (churned water lies smooth: the wind's ripples can't get up on it)
	chop *= 1.0 - 0.6 * aer;
	// (how hard the wind sea runs: with the weather, more in the gusts, laid flat where the water's churned)
	float seak = salt * mix(0.45, 1.55, smoothstep(0.25, 0.75, gust)) * (0.4 + 0.8 * sea.y) * (1.0 - 0.6 * aer) * swell_k;
	vec2 gs = g;
	g += (c1 * 0.6 * (1.0 - far * 0.7) + c2 * 0.4 * (1.0 - smoothstep(25.0, 150.0, dist))) * chop * 1.5 * rippled + wind_sea * seak * 1.7;
#if BAKED_SEA && WQ >= 1
	// (fresh water close to: the wind's own small ripples on the current's slow swirls)
	float near_fresh = (1.0 - salt) * (1.0 - smoothstep(30.0, 120.0, dist));
	if (near_fresh > 0.01) {
		g *= 1.0 - 0.45 * near_fresh;
		// (not carried on the current: across a stream it runs at every speed, and
		// would shear them out of all shape; they run before the wind as they do)
		g += (sea_patch(p, SEA_DIR_1, SEA_SIZE_2 * 1.7, 0.43).xy + sea_patch(p, SEA_DIR_2, SEA_SIZE_2 * 0.6, 0.11).xy * 0.7) * chop * 2.2 * near_fresh;
	}
#endif
#if WQ >= 1
	if (rain > 0.0 && dist < 90.0) {
		// rain: every drop a ring spreading out and dying away
		g += (drops(p, 0.0) + drops(p * 1.37 + 0.5, 0.5)) * rain * 1.5 * (1.0 - smoothstep(20.0, 90.0, dist));
	}
#endif
	// (bunched up on the crests, spread out in the troughs)
	float up = max(1.0 - bunch, 0.25);
	vec3 n = normalize(vec3(-g.x, up, -g.y));
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// how much sky it reflects, by the broader slopes (by every ripple it sparkles)
	// (the sea's by all its waves: looked along, it's the small ones' faces,
	// here turned to the sky and there to the eye, that give it its grain)
	vec2 broad = c1 * chop * 0.6 * rippled + mix(wind_sea, wind_broad, 0.25) * seak * 1.3;
	vec3 ns = normalize(vec3(-(gs.x + broad.x), up, -(gs.y + broad.y)));
	// (a ruffled surface seen along it never mirrors like a still one: each
	// pixel takes in many small waves, the ones facing the eye most, so less
	// of the sky comes back off it and from higher up - Bruneton's fit for the
	// mean over the waves' slopes, `rough` their spread: the wind sea's, and
	// more of it the farther off, where the waves drawn one by one close in
	// are too small to draw)
	float rough = mix(0.05, mix(0.1, 0.22, clamp(sea.y, 0.0, 1.0)) * mix(0.6, 1.0, far), salt);
	// (close to, each small wave has its own share of sky: that is the sea's grain)
	vec3 nfr = normalize(mix(n, ns, mix(0.45, 1.0, far)));
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(nfr, eye), 0.0, 1.0), 5.0 * exp(-2.69 * rough)) / (1.0 + 22.7 * pow(rough, 1.5));
#if WQ >= 1
	// what lies under the water, bent by the ripples (but never something in front of it)
	float zd = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(zd), 1.0);
	vp.xyz /= vp.w;
	float thick = max(0.0, length(vp.xyz) - dist);
	vec2 roff = (VIEW_MATRIX * vec4(n.x, 0.0, n.z, 0.0)).xy * 1.1 * clamp(thick, 0.0, 2.0) / max(dist, 4.0);
	vec2 ruv = clamp(SCREEN_UV + roff, vec2(0.001), vec2(0.999));
	float zr = texture(depth_tex, ruv).r;
	vec4 rp = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, NDC_Z(zr), 1.0);
	rp.xyz /= rp.w;
	if (length(rp.xyz) < dist + 0.05) {
		ruv = SCREEN_UV;
		rp = vp;
	}
	float rthick = max(0.0, length(rp.xyz) - dist);
	vec3 bed = textureLod(screen_tex, ruv, 0.0).rgb;
	// (where the bent view meets the bed, and how far that lies under the sea at rest)
	vec3 bedw = (INV_VIEW_MATRIX * vec4(rp.xyz, 1.0)).xyz;
	float below = max(__LEVEL__ - bedw.y, 0.0);
#else
	// (Low: the depth from the map, the bed showing through as the water's laid over it)
	float rthick = m.r * 3.0 / max(eye.y, 0.35);
	float thick = rthick;
	float below = m.r * 3.0;
#endif
	// (the sea's colour goes by the water there'd be at rest: a breaker's bore
	// stands a foot higher behind its front than before it, and by the water
	// really there the shallows would change colour along that line)
	float calm = mix(rthick, below / max(eye.y, 0.35), salt);
	// (the open sea runs deeper than the few metres carved into the map:
	// darker the farther out)
	// (and a beach's shelf, a stride deep for metres and then dropping away,
	// would show as two flat bands with a line between: the sea darkens
	// evenly from the waterline out, as over a bed that just keeps sloping)
	// (so the sea's depth, for its colour, is the depth of a bed that falls
	// away evenly from the waterline, taken over from the real one a few
	// strides out; over a hull or a wading man it's what water there is)
	float shelving = 0.055 * pow(clamp(into, 0.0, 120.0), 1.5);
	float depth = mix(rthick, mix(calm, min(shelving, calm * 4.0 + 0.3), smoothstep(1.0, 6.0, into)), salt);
	vec3 tr = exp(-mix(fresh_absorb, sea_absorb, salt) * depth);
	// (and the sunlight lighting the bed came down through the water first: a
	// river's channel goes dark while its shallows stay bright)
	vec3 tdown = exp(-mix(fresh_absorb, sea_absorb, salt) * calm * max(eye.y, 0.25) * 0.8);
#if WQ >= 1
	// the light the ripples focus onto the bed, dancing in the shallows. It
	// lies on the bed itself (where the bent view meets it) and comes down
	// along the sun's way through the water, so it slides across the bed as
	// the sun goes round; it's sharpest a metre or so down (just under the
	// surface the light hasn't come together yet) and fades out by three.
	// Seen from farther off the lines are finer than the eye picks out and
	// average back to the light the bed had anyway, so they fade out by
	// 90 m rather than lay a bright band along every shore at the command view
	vec2 cp = bedw.xz - sun_dir.xz / max(sun_dir.y, 0.25) * below * 0.75;
	float reach = smoothstep(0.03, 0.22, below) * (1.0 - smoothstep(1.2, 3.2, below)) * (1.0 - smoothstep(8.0, 45.0, dist));
	// (never an even net: the light comes together where the ripples above are
	// steep and regular, and is smeared to nothing between, in drifting patches)
	reach *= mix(0.25, 1.0, smoothstep(0.35, 0.7, texture(detail_tex, cp / 13.0 + vec2(water_time * 0.011, -water_time * 0.007)).r));
	if (reach > 0.0 && caustic_k > 0.0) {
		// (sunlight added to the bed's own, in the sun's colour: the sand keeps
		// its colour, warmer and brighter along the lines)
		vec3 tint = sun_col / max(max(sun_col.r, sun_col.g), max(sun_col.b, 0.001));
		bed *= 1.0 + min(caustics(cp, clamp(below / 2.5, 0.0, 1.0)), vec3(3.0)) * tint * mix(0.2, 0.3, salt) * caustic_k * reach;
	}
	// (and sand under water is wet sand: darker than the dry beach beside it)
	bed *= mix(1.0, 0.74, smoothstep(0.0, 0.05, rthick));
#endif
	// the breakers: a white front with foam trailing behind it, sand stirred up
	float surf = 0.0;
	float zone = 0.0;
	if (coast.z > 0.5 && salt > 0.5) {
		float run = surf_run(p, into);
		float s = fract(run);
		zone = smoothstep(17.0, 9.0, into) * smoothstep(-10.0, -1.0, into);
		// each breaker spills unevenly along its length, here white, there hardly at all
		float wob = texture(detail_tex, vec2(p.y / 45.0, floor(run) * 0.31)).r;
		float strength = mix(0.4, 1.0, smoothstep(0.15, 0.85, wob)) * mix(0.7, 1.15, smoothstep(0.4, 1.2, sea.x));
		// (the roller itself solid white a stride deep, a sheet of foam left
		// sliding behind it that opens into lace before the next comes)
		surf = (smoothstep(0.0, 0.02, s) * (exp(-s * 9.0) * 0.6 + exp(-s * 3.2) * 0.4) + exp(-s * 2.2) * 0.12) * strength * zone;
		surf *= mix(0.65, 1.0, smoothstep(-4.0, 1.0, into));  // (thinning as it runs up the sand)
	}
	// the surface is a sheet of flat facets a pace or two across, and up a
	// beach as flat as itself their corners reach past where the wave has
	// really come: tongues with straight sides. So on the sand the water ends
	// where its own height meets the sand's (as swash_edge has its rim drawn, in
	// the ground shader), whatever the facet says.
	float ashore = 1.0;
#if WQ >= 1
	if (coast.z > 0.5 && salt > 0.5 && into < 2.0) {
		float sand_y = (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).y;
		float over_sand = __LEVEL__ + surge_at(p, into) * SURGE - sand_y;
		// (only against the sand itself: a hull or a man stood in the swash is not the beach)
		ashore = over_sand < -0.3 ? 1.0 : smoothstep(-0.008, 0.002, over_sand);
		surf *= ashore;
	}
#endif
	vec3 tint = mix(fresh_tint, mix(shoal_tint, sea_tint, smoothstep(1.0, 7.0, depth)), salt);
	tint = mix(tint, surf_tint, zone * 0.25);
	// water a screw or a shell has churned full of air: pale and milky, the
	// bed lost under it
	tint = mix(tint, mix(tint, shoal_tint, 0.6) * 1.15 + vec3(0.012), aer * 0.55);
	tr *= 1.0 - aer * 0.4;
	// foam: a line wherever the water meets something (the bank, a hull, a
	// pile), the breakers, whitecaps where the crests bunch up enough to break
	float l = lace(p);
#if WQ >= 1
	// (on the beach the surf's film is thin all over: only its very edge froths)
	float cw = mix(0.14, mix(0.05, 0.3, smoothstep(2.0, 8.0, into)), salt);
	// (still water leaves no white line round its banks: a few bubbles caught there, no more)
	float contact = (1.0 - smoothstep(0.0, cw, thick)) * mix(0.3, mix(0.5, 0.85, smoothstep(2.0, 8.0, into)), salt);
#else
	float contact = (1.0 - smoothstep(0.0, 0.05, m.r)) * 0.7;
#endif
	// Beach wash breaks into patches; a continuous contact line outlines the rasterized bank.
	contact *= mix(mix(0.0, 1.0, smoothstep(0.45, 0.8, l)), mix(0.12, 0.5, smoothstep(0.3, 0.75, l)), salt);
#if WQ >= 1
	// (the swash's own rim of froth is the sand's to draw - swash_edge, in the
	// ground shader: the surface is a sheet of flat facets a pace or two
	// across, and where it meets a beach as flat as itself a line drawn by its
	// own depth is those facets' outlines, not a wave's edge)
	if (coast.z > 0.5 && salt > 0.5) {
		contact *= smoothstep(0.5, 4.0, into);
	}
#endif
	// (whitecaps: the wind sea's crests breaking, the foam they leave trailing
	// behind them; none in a light air, more as it gets up and in the gusts,
	// and first where the swell's own crests heap the water up)
	float blow = smoothstep(0.25, 1.15, sea.y) + 0.12 * smoothstep(0.4, 0.8, gust) + 0.35 * smoothstep(0.2, 0.55, bunch);
	float cap_at = mix(1.1, 0.3, clamp(blow, 0.0, 1.0));
	// (never a solid sheet: the wind tears it into ribbons as it's left behind)
	vec2 wf = vec2(dot(p, WIND), dot(p, vec2(-WIND.y, WIND.x)));
	float torn = texture(foam_tex, vec2(wf.x * 0.045 - water_time * 0.02, wf.y * 0.19)).r;
	float caps = smoothstep(cap_at, cap_at + 0.55, white) * swell_k * mix(0.3, 0.78, smoothstep(0.3, 0.7, torn));
	// (the open sea's: in the shallows off a beach the waves break as surf instead)
	caps *= smoothstep(3.0, 16.0, into);
#if !BAKED_SEA
	// (without the baked sea: flecks the wind tears off the tops of the swell, more in the gusts)
	caps = smoothstep(0.3, 0.58, bunch) * mix(0.45, 1.0, smoothstep(0.4, 0.8, gust)) * smoothstep(0.5, 0.75, texture(foam_tex, p / 9.0 + WIND * water_time * 0.08).r);
#endif
	// (bubbles strung out along the lanes of the current)
	caps += smoothstep(0.66, 0.9, lane) * 0.16 * spd * lane_k;
	caps += smoothstep(0.52, 0.9, rfleck) * 0.38 * riffle;
#if WQ >= 2
	// in a blow, streaks of foam laid out down the wind
	float streak = smoothstep(0.6, 0.85, texture(foam_tex, vec2(wf.x * 0.012 - water_time * 0.01, wf.y * 0.35)).r);
	// (out where the wind has room to lay them: not in the lee of the beach's own surf)
	caps += streak * smoothstep(0.75, 1.15, sea.y) * swell_k * 0.55 * smoothstep(10.0, 35.0, into);
#endif
	float amt = clamp(contact + surf + caps, 0.0, 1.0);
	// (seen from afar the lace blurs to grey: thresholding that would break the
	// foam into blocks, so it gives way to a soft wash of white)
	float blur = smoothstep(0.04, 0.2, length(fwidth(p)));
#if BAKED_SEA
	// (but a whitecap far off is a fleck of white, not a grey smear: those keep their edges)
	float rest = clamp(amt - caps, 0.0, 1.0);
	float fleck = min(caps * caps * caps * 1.7, 0.85) * salt;
	float foam = mix(foam_of(amt, l), max(rest * rest * 0.7, fleck), blur);
#else
	float foam = mix(foam_of(amt, l), amt * amt * 0.7, blur);
#endif
	// (what a wake or a splash has left: thinner the less of it, where the
	// rest would open into lace and be gone)
	float left = clamp(dfm.g, 0.0, 1.0);
	// (thick of it - right astern, a splash's heart - it's a sheet of white with
	// only pinholes in it; the net of lace is what's left as it thins)
	float sheet = smoothstep(0.4, 0.85, left);
	float open = mix(0.16 + 1.04 * smoothstep(0.29, 0.71, l), 0.82 + 0.3 * smoothstep(0.15, 0.6, l), sheet);
	foam = 1.0 - (1.0 - foam) * (1.0 - min(left * mix(open, 0.85 * left, blur), 0.96));
	// the sky in it, and its clouds (mostly as the broad slopes of the waves
	// turn it, so a swell shows as long bands of light; the ripples sparkle)
	vec3 rr = reflect(-eye, n);
	vec3 rb = reflect(-eye, normalize(mix(n, ns, mix(0.3, 0.6, far))));
	vec3 r = vec3(rb.x, sqrt(rb.y * rb.y + rough * rough), rb.z);
	vec3 sky = mix(horizon, zenith, pow(r.y, 0.5));
	// (the clouds by the broadest slopes only, and blurred the more the flatter
	// the look: looked along, every ripple throws its own piece of sky, and
	// what the eye gets is their soft sum, never a cloud's edge)
	vec3 rc = reflect(-eye, normalize(mix(vec3(0.0, 1.0, 0.0), ns, 0.3)));
	rc.y = sqrt(rc.y * rc.y + rough * rough);
	float graze = 1.0 - smoothstep(0.08, 0.6, rc.y);
	vec2 cuv = rc.xz / (rc.y + 0.18) * 0.09 + vec2(water_time * 0.0015, water_time * 0.0007);
	float cl = smoothstep(1.0 - clouds - 0.15 - 0.15 * graze, 1.0 - clouds + 0.35 + 0.15 * graze, textureLod(detail_tex, cuv, mix(1.5, 3.5, graze)).r) * smoothstep(0.0, 0.2, rc.y);
	// (a sky that's all cloud has no gaps to mirror)
	cl = max(cl, smoothstep(0.8, 1.0, clouds) * smoothstep(0.0, 0.2, rc.y));
	sky = mix(sky, mix(horizon * 0.95, cloud_color, 0.55), cl * 0.6);
	if (terrain_reflections) { sky = vec3(0.0); }
#if WQ >= 2
	// (by the broad slopes: every ripple would shatter it)
	vec3 nm = normalize(mix(vec3(0.0, 1.0, 0.0), normalize(mix(n, ns, 0.7)), 0.45));
	// (looked down on steeply, calm water mirrors too little to show - a
	// couple of percent - so no ray is marched there: most of the screen from
	// the usual camera)
	float mirror_k = smoothstep(0.021, 0.035, 0.02 + 0.98 * pow(1.0 - clamp(eye.y, 0.0, 1.0), 5.0));
	// (and a wave's face turned to the eye throws the look down into the water:
	// marched, that ray would find the sea bed and mirror its sand)
	vec3 rm = reflect(-eye, nm);
	mirror_k *= smoothstep(0.0, 0.08, rm.y);
	vec4 mirrored = vec4(0.0);
	if (mirror_k > 0.0) {
		mirrored = mirror(VERTEX, (VIEW_MATRIX * vec4(rm, 0.0)).xyz, dist, vp.z - VERTEX.z, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		mirrored.a *= mirror_k;
	}
	sky = mix(sky, mirrored.rgb, mirrored.a);
	SPECULAR = terrain_reflections ? 0.25 * (1.0 - mirrored.a) : 0.0;
#else
	SPECULAR = terrain_reflections ? 0.25 : 0.0;
#endif
	vec3 amb = terrain_reflections ? vec3(0.0) : mix(horizon, zenith, 0.5) * ambient;
#if WQ >= 1
	vec3 scatter = tint * (1.0 - tr);
	// (foam's not a flat white: heaped here, thin there, and the thin of it greyer)
	vec3 froth = foam_col * mix(0.78, 1.0, smoothstep(0.3, 0.75, l) * foam);
	ALBEDO = mix(scatter * (1.0 - fres), froth, foam);
	EMISSION = ((bed * tr * tdown + scatter * amb) * (1.0 - fres) + sky * fres) * (1.0 - foam) + foam_col * amb * foam * 0.6;
	// duckweed: on still fresh water a green scum gathers along the banks and
	// among the reeds, in drifts the wind has pushed into the corners; a
	// carpet of leaves each the size of a lentil, matt, with holes in it
	float scum = 0.0;
	if (salt < 0.5 && river < 0.5 && m.a > 0.5) {
		float sdrift = texture(detail_tex, p / 19.0 + vec2(0.31, 0.77)).r * 0.65 + texture(detail_tex, p / 4.3 + vec2(0.0, water_time * 0.002)).r * 0.35;
		float shoal = 1.0 - smoothstep(0.03, 0.2, m.r);
		scum = smoothstep(0.5, 0.6, sdrift + shoal * 0.2 - 0.08) * shoal * mix(0.5, 1.0, smoothstep(0.3, 0.6, texture(foam_tex, p / 0.9).r)) * (1.0 - foam);
		vec3 weed = vec3(0.055, 0.092, 0.02) * mix(0.75, 1.15, l);
		ALBEDO = mix(ALBEDO, weed, scum);
		EMISSION = EMISSION * (1.0 - scum) + weed * amb * scum * 0.5;
	}
	// (the water is all there from its very edge: it's what the bed's light
	// loses on the way up that grows with the depth, not the surface that
	// fades in. Only a finger's depth of it is thinned, to lap the bank softly)
	ALPHA = clamp(max(smoothstep(0.0, 0.07, thick), scum) + foam, 0.0, 1.0) * ashore;
#else
	// (laid over the bed: the deeper, the less of it shows through)
	// (with no bed to show through, the shallows' own colour stands in for it)
	vec3 body = mix(tint * 1.5, vec3(0.2, 0.19, 0.13), salt * (1.0 - smoothstep(0.0, 2.5, depth)) * 0.7);
	ALBEDO = mix(body * (1.0 - fres), foam_col, foam);
	EMISSION = (body * amb * 0.5 * (1.0 - fres) + sky * fres) * (1.0 - foam) + foam_col * amb * foam * 0.6;
	ALPHA = clamp(mix(0.4, 0.95, smoothstep(0.0, 4.0, depth)) + fres * 0.3 + foam, 0.0, 1.0);
#endif
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// shade lies in the water, not on it: the light a hull, a pier or a bank
	// cuts off is missing from the water under the surface, which is where the
	// sea's colour comes from. So the sun's shadow is looked up down the line
	// of sight (bent as the water bends it), part of the way to the bed, never
	// deeper than the light gets and, under a low sun, no deeper than throws
	// the shade a couple of metres along; a different depth from ripple to
	// ripple and pixel to pixel, so its edge is as soft and as uneven as a
	// shaft of shade in moving water. Foam, which floats, takes it at the surface
	vec3 sight = refract(normalize(VERTEX), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.75);
	float grain = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	float sunk = min(min(rthick * 0.5, SHADE_DEPTH), SHADE_THROW * sun_dir.y / max(length(sun_dir.xz), 0.2));
	LIGHT_VERTEX = VERTEX + sight * sunk * (0.25 + 0.5 * l + 0.25 * grain) * (1.0 - foam);
#endif
#if WQ >= 1
	ROUGHNESS = mix(mix(0.05, 0.6, foam), 0.75, scum);
#else
	ROUGHNESS = mix(0.05, 0.6, foam);
#endif
	// the sun's glitter comes off ripples far smaller than any wave drawn here:
	// a hand's breadth of water each, so it's a scatter of points, never a
	// patch of white as wide as a wave's face (close to; from far off they
	// average out)
#if WQ >= 1
	vec2 fine_r = (texture(chop_tex, p / 1.7 + WIND * water_time * 0.09).xy + texture(chop_tex, p.yx / 0.61 - vec2(water_time * 0.06, water_time * 0.045)).xy - 1.0) * 2.0;
#else
	// (Low draws only the broadest waves: its ripples are coarser, to break the glints on those)
	vec2 fine_r = (texture(chop_tex, p / 6.0 + WIND * water_time * 0.03).xy + texture(chop_tex, p.yx / 2.3 - vec2(water_time * 0.02, water_time * 0.015)).xy - 1.0) * 3.0;
#endif
	vec3 nf = normalize(vec3(n.x - fine_r.x * 0.3 * n.y, n.y, n.z - fine_r.y * 0.3 * n.y));
	NORMAL = normalize(mix((VIEW_MATRIX * vec4(nf, 0.0)).xyz, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, foam * 0.7));
	glint = (1.0 - foam) * mix(0.3, 1.0, fres) * sun_k;
#if WQ >= 1
	glint *= 1.0 - scum;
#endif
	crest_k = clamp((wpos.y - __LEVEL__) / 0.45, 0.0, 1.0) * swell_k * (1.0 - foam) * sun_k;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// (lit per vertex there, which would lose every glint: the sun's glitter
	// is worked out here instead, for each pixel)
	float sd = clamp(dot(reflect(-eye, nf), sun_dir), 0.0, 1.0);
	EMISSION += sun_col * (pow(sd, 1400.0) * 4.0 + pow(sd, 160.0) * 0.16 + pow(sd, 20.0) * 0.012) * glint;
#endif
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// the sun on the water: a hard glitter off every ripple facing it, a broad sheen round it
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	float sp = pow(nh, 1600.0) * 9.0 + pow(nh, 220.0) * 0.25 + pow(nh, 30.0) * 0.025;
	SPECULAR_LIGHT += sp * glint * ATTENUATION * LIGHT_COLOR;
	// the sun through a wave's thin crest, glowing green, the more as it's behind it
	float back = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 3.0);
	SPECULAR_LIGHT += shoal_tint * crest_k * (back * 0.5 + 0.06) * ATTENUATION * LIGHT_COLOR;
#endif
}
"""

## A boat's wake in the deformation layer (see Wake): each vertex is a sample
## of where she was (VERTEX: x, z), with its side of the strip (UV.x), when it
## was laid (UV.y), which way was starboard, which strip and her half-beam
## (CUSTOM0), her speed and how hard she was going (CUSTOM1). Written: how far
## the water's lifted (m), the foam on it, the air churned under it.
const WAKE_SHADER := """
shader_type canvas_item;
render_mode blend_add, unshaded;

global uniform float water_time;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;

varying float age;
varying float kind;
varying float across;
varying float lat;  // metres off her track (the wash) or off the arm's crest
varying float hb;
varying float vel;
varying float spd;
varying vec2 wp;

void vertex() {
	age = water_time - UV.y;
	across = UV.x;
	kind = CUSTOM0.z;
	hb = CUSTOM0.w;
	vel = CUSTOM1.x;
	spd = CUSTOM1.y;
	float a = max(age, 0.0);
	if (abs(kind) < 0.5) {
		// the wash spreads only slowly from the stern's width; the waves that
		// follow her fill the whole V between the arms
		lat = across * (hb * (0.92 + 0.40 * sqrt(a)) + 0.07 * vel * sqrt(a) + a * vel * 0.22);
		VERTEX += CUSTOM0.xy * lat;
	} else {
		// the bow wave runs out at the Kelvin angle (19.5 degrees) and broadens
		lat = across * (0.8 + 0.3 * a + hb * 0.35);
		VERTEX += CUSTOM0.xy * (kind * (hb * 0.32 + a * vel * 0.34) + lat);
	}
	wp = VERTEX;
}

void fragment() {
	if (age < -0.5 || age > 16.0) {
		discard;
	}
	float a = max(age, 0.0);
	// (a big hull moves more water)
	float size = clamp(hb / 1.5, 0.5, 1.7);
	float h;
	float amt;
	float aer = 0.0;
	if (abs(kind) < 0.5) {
		// the wash: white water churned up astern in streaks, breaking up as
		// it spreads, the water under it full of air long after the white has gone
		float wash = max(hb * (0.92 + 0.40 * sqrt(a)) + 0.07 * vel * sqrt(a), 0.01);
		float l = texture(foam_tex, wp / 2.6).r * 0.6 + texture(foam_tex, wp / 1.05).r * 0.4;
		// (never a ruled band: it wanders and frays as the eddies in it carry it about)
		float fray = (texture(foam_tex, wp / 170.0).r - 0.5) * 2.0;
		float x = abs(lat + fray * wash * 0.5 * min(a * 0.5, 1.0)) / (wash * (1.0 + fray * 0.5 * min(a * 0.4, 1.0))) + (l - 0.5) * 0.3 * min(a, 1.0);
		float core = 1.0 - smoothstep(0.38 + (l - 0.5) * 0.45, 1.0, x);
		float streak = texture(foam_tex, vec2(lat / wash * 0.45 + hb * 0.1, age * 0.05)).r;
		// (what's left of it lies in long streaks down her track, clear water between)
		amt = sqrt(spd) * (0.95 * exp(-age / 1.3) + 0.55 * exp(-age / 3.2) * smoothstep(0.42, 0.75, streak)) * core;
		aer = sqrt(spd) * 0.5 * exp(-age / 3.2) * (1.0 - smoothstep(0.1, 1.0, x)) * smoothstep(0.0, 0.4, a) * mix(0.55, 1.0, l);
		// the waves that follow her: their crests square across her track (bent
		// back toward the arms), as far apart as a wave must be to keep her
		// speed - 2 pi v^2 / g - so they stand still beside her as she goes
		float wedge = wash + a * vel * 0.22;
		float xw = abs(lat) / wedge;
		h = (0.07 + 0.22 * spd) * size * cos(9.81 * a / max(vel, 1.5) + 1.3 * xw * xw) * (1.0 - smoothstep(0.45, 1.0, xw)) * exp(-a / 5.5) * smoothstep(0.0, 0.8, a);
		// (the screw's boil right astern, heaped and broken)
		h += (l - 0.5) * 0.22 * size * sqrt(spd) * core * exp(-a / 1.2);
	} else {
		// the bow wave: a crest thrown off each bow with a trough either side of
		// it, white close aboard if she's going hard, smoothing out as it runs
		// (the bow parts the water at a point: the crest grows over her first
		// half-beam of travel)
		float entry = smoothstep(0.0, max(0.5, hb), a * vel);
		float ridge = 1.0 - smoothstep(0.0, 0.3, abs(across));
		// (it breaks only here and there along its length, and not for long: an
		// arm of the wake is a wave, with white on it where it topples)
		float broke = smoothstep(0.3, 0.75, texture(foam_tex, wp / 55.0 + vec2(hb, kind) * 0.37).r);
		amt = (0.18 + 0.68 * sqrt(spd)) * (exp(-age / 0.8) * mix(0.55, 1.0, broke) + 0.4 * exp(-age / 2.2) * broke) * ridge * entry;
		float u2 = 1.0 - across * across;
		// (and no crest is one height all along: it heaps and sags as it runs)
		float heap = texture(foam_tex, wp / 38.0 + vec2(kind, hb) * 0.53).r;
		h = (0.06 + 0.22 * spd) * size * cos(across * 7.854) * u2 * u2 * exp(-a / 6.0) * entry * mix(0.45, 1.25, smoothstep(0.25, 0.75, heap));
	}
	// (the oldest of it dies away rather than ending at a line)
	float end = 1.0 - smoothstep(11.0, 16.0, age);
	COLOR = vec4(vec3(h, amt, aer) * end, 1.0);
}
"""

## Foam on the water in the deformation layer (see foam()): each a square laid
## where it fell, INSTANCE_CUSTOM (laid at, seconds, kind with a seed in its
## fraction, its size in metres).
const SPLASH_SHADER := """
shader_type canvas_item;
render_mode blend_add, unshaded;

global uniform float water_time;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float texel = 0.25;  // a texel of the layer (m)

varying vec4 fp;

void vertex() {
	fp = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float since = water_time - fp.x;
	if (r >= 1.0 || fp.y <= 0.0 || since < 0.0 || since >= fp.y) {
		discard;
	}
	float u = since / fp.y;
	float seed = fract(fp.z) * 11.0;
	float wob = texture(detail_tex, q * 0.3 + seed).r - 0.5;
	float amt;
	float aer;
	float h;
	if (fp.z < 1.0) {
		// a ring running outward and breaking up, foam where the column fell
		// back; and the ripples it sends out, a train of them behind its front
		float rr = 0.25 + 0.68 * (1.0 - pow(1.0 - u, 2.2));
		float band = 1.0 - smoothstep(0.0, 0.1 + 0.22 * u, abs(r + wob * 0.45 - rr));
		float mid = (1.0 - smoothstep(0.0, 0.22 + 0.35 * u, r + wob * 0.3)) * (1.0 - u);
		amt = min(band * 0.8 + mid * 0.8, 0.85) * pow(1.0 - u, 1.3);
		aer = mid * 0.7;
		float d = rr - (r + wob * 0.12);
		// (ripples finer than the layer can draw are left out, not drawn as noise)
		float fine = smoothstep(2.5, 5.0, 0.29 * fp.w / texel);
		h = clamp(0.07 * fp.w, 0.03, 0.34) * sin(d * 21.7) * smoothstep(-0.07, 0.0, d) * exp(-d * 4.5) * pow(1.0 - u, 1.2) * fine;
	} else {
		// boiling up white and spreading, breaking into islands as it goes
		float edge = 1.0 - smoothstep(0.35 + 0.3 * u, 0.95, r + wob * 0.5);
		amt = edge * (1.0 - u) * (1.0 - u * 0.5) * 0.78 * smoothstep(0.0, 0.04, u);
		aer = edge * (1.0 - u) * 0.8;
		float heave = texture(detail_tex, q * 0.8 + seed + water_time * 0.04).r - 0.5;
		h = heave * clamp(0.05 * fp.w, 0.03, 0.3) * edge * (1.0 - u) * smoothstep(2.0, 4.0, 0.5 * fp.w / texel);
	}
	COLOR = vec4(vec3(h, amt, aer) * smoothstep(1.0, 0.75, r), 1.0);
}
"""

## Oil on the water (see foam()): fp = (laid at, seconds, kind, seed).
const PATCH_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;

global uniform float water_time;
uniform sampler2D water_mask : hint_default_transparent, filter_linear, repeat_disable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float sea_x = 1e9;
uniform vec2 sea = vec2(0.85, 0.6);
uniform vec3 coast = vec3(0.0);
instance uniform vec4 fp = vec4(0.0, 1.0, 0.0, 0.0);

varying vec3 wp;

__WAVES__

vec4 wmask(vec2 p) {
	if (abs(p.x) >= __MAP_HALF__ || abs(p.y) >= __MAP_HALF__) {
		return scenery_sea_mask(p, sea_x);
	}
	return textureLod(water_mask, (p + __MAP_HALF__) / __MAP_SIZE__, 0.0);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 m = wmask(wp.xz);
	wp.y = __LEVEL__ + gerst_h(wp.xz, water_time) * m.b * smoothstep(0.06, 0.55, m.r) * offshore(wp.xz) + 0.02;
	vec3 w = wp + normalize(CAMERA_POSITION_WORLD - wp) * 0.2;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	if (wmask(wp.xz).a < 0.5) {
		discard;
	}
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float u = clamp((water_time - fp.x) / fp.y, 0.0, 1.0);
	float wob = texture(detail_tex, q * 0.3 + fp.w).r - 0.5;
	// a dark film spreading over the water, smoothing it, rainbowed where it's thin
	float rs = r / mix(0.3, 1.0, sqrt(u));
	float edge = 1.0 - smoothstep(0.45, 1.0, rs + wob * 0.6);
	float thin = texture(detail_tex, wp.xz / 16.0 + fp.w).r;
	vec3 film = mix(vec3(0.5), 0.5 + 0.5 * cos(6.2832 * (thin * 1.3 + rs * 0.4 + vec3(0.0, 0.33, 0.67))), 0.55);
	ALBEDO = vec3(0.018, 0.014, 0.01);
	EMISSION = film * 0.05 * smoothstep(0.3, 0.85, rs + wob * 0.4) + vec3(0.006, 0.005, 0.004);
	ALPHA = edge * 0.82 * (1.0 - u * u * u) * smoothstep(0.0, 0.02, u);
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
}
"""
