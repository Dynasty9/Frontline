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

# The shaders' long bodies live in scripts/shaders/water/*.gdshaderinc (open them
# in Godot's shader editor); here they're only put together as text, exactly as
# when they were written inline (docs/REFACTORING.md).

# Shared by scenery ground and water so their distant shoreline cannot separate.
static var SCENERY_COAST: String = preload("res://scripts/shaders/water/scenery_coast.gdshaderinc").code

static var SCENERY_RIVERS: String = preload("res://scripts/shaders/water/scenery_rivers.gdshaderinc").code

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
	"dusk": Vector2(0.5, 0.25), "night": Vector2(0.75, 0.5), "overcast": Vector2(1.0, 0.85), "rain": Vector2(1.15, 1.1), "rain_dusk": Vector2(1.15, 1.1), "rain_night": Vector2(1.15, 1.1), "snow": Vector2(0.8, 0.55), "sandstorm": Vector2(1.0, 0.85), "sand_dusk": Vector2(1.0, 0.85)}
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
static var SWASH_GLSL: String = SWASH_LOBES + preload("res://scripts/shaders/water/swash.gdshaderinc").code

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

var world: World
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
var _tiles: Array[MeshInstance3D] = []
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


func _init(w: World) -> void:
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
	for m: Variant in weights:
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
	for m: ShaderMaterial in [mat, patch_mat]:
		Mats.set_shared(m, "water_mask", mask_tex)
		Mats.set_shared(m, "sea_x", _sea_x)
		Mats.set_shared(m, "scenery_coast_phase", float(w.coast.s) if not w.coast.is_empty() else 0.0)
		Mats.set_shared(m, "river_tips", river_tips)
	var c := Vector3.ZERO
	if not w.coast.is_empty():
		c = Vector3(float(w.coast.x), float(w.coast.s), 1.0)
	for m: ShaderMaterial in [mat, patch_mat]:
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
	pm.subdivide_depth = pm.subdivide_width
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
			if not _tile_wet(r, extensions, small, cell):
				continue
			# Outside the map the scenery makes its own islands. Inside, allow a
			# texel for the water mask's linear filtering at the edge of the sea.
			var center := r.get_center().abs()
			var inside := maxf(center.x, center.y) + TILE * 0.5 < MapDims.HALF
			var still := water.coast.is_empty() or (inside and r.end.x < inland_limit)
			_add_surface(r, flat if still else pm)
	# The detailed battlefield water must not expose a square cut through the scenery.
	for ring: Variant in [[-x0, MapDims.HALF + 2400.0, 16.0], [MapDims.HALF + 2400.0, MapDims.HALF + 8000.0, 128.0]]:
		for r: Rect2 in sea_surround_rects(ring[0], ring[1], _sea_x):
			_lay_distant_surface(r, float(ring[2]))


## Whether a tile of the detailed water has any water under it: the open sea
## (and, on a coast, all of the scenery round the map), a river running on
## past the map's edge, or any wet texel of the shrunk mask (or its
## neighbours) inside it.
func _tile_wet(r: Rect2, extensions: Array[Rect2], small: Image, cell: float) -> bool:
	if r.end.x > _sea_x:
		return true
	var outside := r.position.x < -MapDims.HALF or r.position.y < -MapDims.HALF or r.end.x > MapDims.HALF or r.end.y > MapDims.HALF
	if outside:
		if _sea_x < 10000.0:
			return true
		for extension in extensions:
			if extension.intersects(r):
				return true
	var sn := small.get_width()
	var cx0 := floori((r.position.x + MapDims.HALF) / cell)
	var cz0 := floori((r.position.y + MapDims.HALF) / cell)
	var per := int(TILE / cell)
	for cz in range(maxi(0, cz0 - 1), mini(sn, cz0 + per + 1)):
		for cx in range(maxi(0, cx0 - 1), mini(sn, cx0 + per + 1)):
			var c := small.get_pixel(cx, cz)
			if c.a > 0.0 or c.g > 0.0:
				return true
	return false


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
				for side: float in [-1.0, 1.0]:
					if absf(b[axis] - a[axis]) < 0.001:
						continue
					var t_v: float = (half * side - a[axis]) / (b[axis] - a[axis])
					if t_v < 0.0 or t_v > 1.0:
						continue
					var p := a.lerp(b, t_v)
					if absf(p[1 - axis]) > half:
						continue
					if _has_tip(tips, p):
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


## Whether a tip already sits at p (two segments meeting on the map's edge,
## or a crossing at a corner, would otherwise add the same tip twice).
static func _has_tip(tips: PackedVector4Array, p: Vector2) -> bool:
	for tip in tips:
		if Vector2(tip.x, tip.y).distance_squared_to(p) < 0.01:
			return true
	return false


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
					var t_v := clampf(off.dot(dir), 0.0, seg)
					off -= dir * t_v
					var d := off.length()
					var i := ty * n + tx
					if d > reach or d >= best[i]:
						continue
					best[i] = d
					data[i * 4] = dir.x
					data[i * 4 + 1] = dir.y
					data[i * 4 + 2] = 2.0 + (d if dir.cross(off) >= 0.0 else -d) / hw
					data[i * 4 + 3] = arc + t_v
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
	var cloudy := _by(weights, {"overcast": 1.0, "rain": 1.0, "rain_dusk": 1.0, "rain_night": 1.0, "snow": 1.0, "sandstorm": 1.0, "sand_dusk": 1.0}, 0.55)
	mat.set_shader_parameter("zenith", d.zenith)
	mat.set_shader_parameter("horizon", d.horizon)
	mat.set_shader_parameter("ambient", float(d.ambient))
	mat.set_shader_parameter("clouds", cloudy)
	var night := _by(weights, {"night": 1.0, "rain_night": 1.0}, 0.0)
	mat.set_shader_parameter("cloud_color", Color.WHITE.lerp(Color(0.06, 0.06, 0.06).linear_to_srgb(), night) if night < 1.0 else Color(0.06, 0.06, 0.06).linear_to_srgb())
	# (under cloud there's no glitter, only a sheen)
	mat.set_shader_parameter("sun_k", _by(weights, {"overcast": 0.1, "rain": 0.06, "rain_dusk": 0.04, "rain_night": 0.02, "snow": 0.08, "sandstorm": 0.1, "sand_dusk": 0.1, "hazy": 0.55}, 1.0))
	mat.set_shader_parameter("rain", _by(weights, {"rain": 1.0, "rain_dusk": 1.0, "rain_night": 1.0}, 0.0))
	# the caustics need a sun to throw: none under cloud, a faint web by moonlight
	_caustic_k = _by(weights, {"overcast": 0.0, "rain": 0.0, "rain_dusk": 0.0, "rain_night": 0.0, "snow": 0.0, "sandstorm": 0.0, "sand_dusk": 0.0, "hazy": 0.5, "night": 0.12, "dawn": 0.7, "dusk": 0.7}, 1.0)
	mat.set_shader_parameter("caustic_k", _caustic_k)
	if caustics:
		caustics.set_strength(_caustic_k * THROWN)
	# rain and a grey sky: a darker, duller sea
	var dull := _by(weights, {"overcast": 1.0, "rain": 1.0, "rain_dusk": 1.0, "rain_night": 1.0, "snow": 1.0, "sandstorm": 1.0, "sand_dusk": 1.0, "night": 1.0}, 0.0)
	mat.set_shader_parameter("sea_tint", Color(0.014, 0.072, 0.1).lerp(Color(0.034, 0.068, 0.076), dull))
	# the sea the weather brings: glassy at dawn, a storm sea in the rain (and
	# the breeze getting up through the morning while time passes)
	sea = Vector2.ZERO
	for m: Variant in weights:
		sea += (SEA_STATE.get(m, SEA_STATE.day) as Vector2) * float(weights[m])
	if weights.size() <= 1:
		for m: Variant in weights:
			sea = SEA_STATE.get(m, SEA_STATE.day)
	_pack()
	for m: ShaderMaterial in [mat, patch_mat]:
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
	for k: Variant in _wakes.keys():
		var wk: Wake = _wakes[k]
		if t - wk.seen > Wake.LIFE:
			wk.mi.queue_free()
			_wakes.erase(k)
		elif not wk.hidden:
			disturbed = true
	for p: Variant in _patches:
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
	var under := false  # no bow wave (see wake())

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
			for q: Variant in [[0, 1], [1, 2], [3, 4], [5, 6]]:
				var i0: int = q[0]
				var i1: int = q[1]
				for j: Variant in [a + i0, b + i0, a + i1, a + i1, b + i0, b + i1]:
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
		var thrown := 1e7 if under else born
		uvs[a] = Vector2(-1, born)
		uvs[a + 1] = Vector2(0, born)
		uvs[a + 2] = Vector2(1, born)
		uvs[a + 3] = Vector2(-1, thrown)
		uvs[a + 4] = Vector2(1, thrown)
		uvs[a + 5] = Vector2(-1, thrown)
		uvs[a + 6] = Vector2(1, thrown)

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
## `under`: running below the surface, as a torpedo does: only the wash, no
## waves thrown off a bow.
func wake(key: int, stern: Vector3, bow: Vector3, half_beam: float, speed: float, k: float, shown: bool, under := false) -> void:
	var wk: Wake = _wakes.get(key)
	if wk == null:
		if speed < 0.8 or not shown or deform_vp == null:
			return
		wk = Wake.new()
		wk.under = under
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
static var CAUSTICS_GLSL: String = preload("res://scripts/shaders/water/caustics.gdshaderinc").code

## Water quality: Low (0) draws no see-through water, which saves copying the
## screen every frame; Medium (1) shows the light the ripples focus on the bed
## as one drifting web; High (2) two, warped by the chop, plus the banks, trees,
## bridges and boats on the screen mirrored in it (mirror()), the wind's streaks
## of foam in a blow, and Caustics throwing the light back up onto the hulls and
## banks; Ultra (3) splits the web's colours.
static var WATER_SHADER: String = preload("res://scripts/shaders/water/water_head.gdshaderinc").code + SWASH_LOBES + preload("res://scripts/shaders/water/water.gdshaderinc").code

## A boat's wake in the deformation layer (see Wake): each vertex is a sample
## of where she was (VERTEX: x, z), with its side of the strip (UV.x), when it
## was laid (UV.y), which way was starboard, which strip and her half-beam
## (CUSTOM0), her speed and how hard she was going (CUSTOM1). Written: how far
## the water's lifted (m), the foam on it, the air churned under it.
static var WAKE_SHADER: String = preload("res://scripts/shaders/water/wake.gdshaderinc").code

## Foam on the water in the deformation layer (see foam()): each a square laid
## where it fell, INSTANCE_CUSTOM (laid at, seconds, kind with a seed in its
## fraction, its size in metres).
static var SPLASH_SHADER: String = preload("res://scripts/shaders/water/splash.gdshaderinc").code

## Oil on the water (see foam()): fp = (laid at, seconds, kind, seed).
static var PATCH_SHADER: String = preload("res://scripts/shaders/water/patch.gdshaderinc").code
