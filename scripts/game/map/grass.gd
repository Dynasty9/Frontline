class_name Grass
extends Node3D
## Instanced grass clumps, bushes and stones in 32 m chunks. Placement follows
## the ground's biome map and avoids roads and building floors. Chunks are
## worked out on a worker thread (ChunkJob), the camera's view first and nearby
## off-screen chunks after it; the main thread only makes their meshes.

const CHUNK := 32.0
const SCAR_TILES_A_FRAME := 4  # scar map tiles sent to the graphics card a frame (512 m each)
var HALF := MapDims.HALF
## How far out a helipad's downwash scours the ground and the grass (more
## downwind: wash_at), and which way the wind blows (Fires.WIND, flat).
const WASH_REACH := 13.0
## (what wash_field writes for a road's kind there: a little above a track's
## 0, well below a gravel road's 255, so the ground shader knows the scoured
## ground from a road)
const WASH_KIND := 42
const WASH_WIND := Vector2(0.924, 0.382)

var atmo: Atmosphere
var mat: ShaderMaterial
var reed_mat: ShaderMaterial
var bush_mat: ShaderMaterial
var shrubs_grow := true  # (no green bush in a field shelled for months: TrenchMap.scar)
var stone_mat: ShaderMaterial
var clump: ArrayMesh
## The graphics card's own choice of the tufts to draw (GrassField), or null
## where the patches are drawn themselves.
var gpu_field: Node3D
var reed: ArrayMesh
var scar_img: Image
## Wheel tracks a mission lays over its own ground, beside those round the
## fields (field_tracks): lines of points, drawn from the next rebuild on.
var wheel_tracks: Array[PackedVector3Array] = []
## The scar map on the graphics card, in tiles (TerrainTexture): a blast
## re-sends the tile or two it lands in. Sent whole, a 3 km map's scars were
## 19 MB copied and uploaded on every frame a shell landed.
var scar_tiles: TerrainTexture
var scar_tex: Texture2DArray
var bush: ArrayMesh
var stone: ArrayMesh
var woodland: Woodland
var clutter: GroundClutter
var _roads_img: Image  # the biome map with the road field packed in (BlockedJob), for the clutter
var _wear := PackedByteArray()  # the wear map (BlockedJob.wear), RGBA a metre
var _water := PackedByteArray()  # the water's mask (RGBA a metre), for what grows and lies along it (Waterside)
var waterside: Waterside
var turf: Turf  # the short turf round an eye near the ground
var wear_tex: ImageTexture
var canopy_img: Image
var _shrub_noise := FastNoiseLite.new()
var level := -1
var _wildlife_level := -1
var _queue: Array = []
var _rebuild_t := -1.0
var _blocked := PackedByteArray()
var _wash := PackedFloat32Array()  # the helipads, for the grass round them (wash_at)
var _bounds := {}  # local terrain heights for chunks still waiting to be built
var _built := {}  # Vector2i -> Array of nodes
var built_total := 0  # (chunks made and let go since the start: PerfRun's trace)
var freed_total := 0
var _stones: Dictionary[Vector2i, MultiMeshInstance3D] = {}  # each built chunk's stones, if it has any (_shade_stones)
var _stale := {}  # Vector2i -> Array of nodes: a changed chunk's old grass, shown till its new grass is made
var _center := Vector2i(999999, 999999)
const REACH := 7  # beyond the bushes' 170 m fade, including a chunk and pan margin
## How far out the grass grows (the clumps' last blades), and the reeds'.
const GRASS_REACH := 75.0
const GRASS_REACH_HIGH := 105.0  # (Grass at High)
const REED_REACH := 150.0
## Over the last this much of its reach the grass shrinks blade by blade into
## the ground, each tuft at its own distance, so the field thins out into the
## meadow's own colour rather than stopping at a line. A patch was faded out
## whole once (its centre past the reach), and the patches' square edges drew
## a ragged seam across the field where the green changed.
const REACH_BAND := 30.0
## A stone a hand or two across throws a shadow you only see from close by; a
## patch's stones cast one only within this of the camera. Each patch of
## stones cast into every shadow cascade it touched: some 80 shadow draws a
## frame at the usual height for shadows too small to make out.
const STONE_SHADOW_RANGE := 60.0
var _stone_shadow_t := 0.0


func _ready() -> void:
	process_priority = 20  # The camera and director have chosen this frame's view.
	clump = _make_clump()
	reed = _make_reed()
	bush = _make_bush()
	stone = _make_stone()
	woodland = Woodland.new()
	woodland.setup()
	clutter = GroundClutter.new()
	clutter.setup()
	waterside = Waterside.new()
	waterside.setup()
	# (red: blast scars and burnt grass; green: snow melted off it, SnowMelt;
	# blue and alpha: the earth shelling has thrown over it and the soot, BattleScars)
	scar_img = Image.create(MapDims.N, MapDims.N, false, Image.FORMAT_RGBA8)
	scar_tiles = TerrainTexture.new(scar_img)
	scar_tiles.uploaded.connect(_ground_changed)
	scar_tex = scar_tiles.texture
	mat = ShaderMaterial.new()
	# (the clouds' shade, CloudShadow.FOLD: in the albedo with Cloud shadows off)
	var probes := 0 if _cost_parts.has("noprobes") else CloudShadow.PROBES_VERTEX | (CloudShadow.PROBES_MAP if _light_map() else 0)
	# (FL_NO_GRASS_GROUND=1: blades read the scar, trench and height maps
	# themselves, as before GrassLight's ground map, to compare)
	var ground_map := "#define GRASS_GROUND_MAP\n" if probes & CloudShadow.PROBES_MAP and not OS.has_environment("FL_NO_GRASS_GROUND") else ""
	# (the light map read once at the tuft's own place, as the ground map is: its
	# texels are two-thirds of a metre, a tuft half that, and the two reads of
	# the one place come to one. FL_GRASS_PROBE_AT=corner: at each corner, to compare)
	if OS.get_environment("FL_GRASS_PROBE_AT") == "corner":
		ground_map += "#define PROBE_AT_CORNER\n"
	# (FL_GRASS_PACK=0: every number to the pixels a float of its own, to compare)
	if OS.get_environment("FL_GRASS_PACK") != "0":
		ground_map += "#define GRASS_PACKED\n#define PROBE_V_LOCAL\n"
	var code := _cost_defines() + ground_map + GRASS_SHADER
	var light := CloudShadow.BACKLIGHT | CloudShadow.NO_SPECULAR | CloudShadow.FOLD | probes
	mat.shader = CloudShadow.make(MapDims.shader(code), light)
	if _light_map() and atmo != null and atmo.world != null:
		var gl := GrassLight.new()
		gl.name = "GrassLight"
		gl.world = atmo.world
		gl.source = mat
		add_child(gl)
	mat.set_shader_parameter("scar", scar_tex)
	# (the country's own grass: a fen's lush and dark, the steppe's gone to gold)
	var country := Biomes.of(atmo.world.settings) if atmo != null else Biomes.VALLEY
	if country != Biomes.VALLEY:
		var cols: Array = Biomes.GRASS[country]
		for k in 4:
			mat.set_shader_parameter(["base_col", "mid_col", "tip_col", "dry_col"][k], cols[k])
	var field_class := GpuPasses.grass_field()
	if field_class != null:
		mat.shader = CloudShadow.make(MapDims.shader("#define FIELD\n#define KEEP %f\n#define KEEP_FROM %f\n#define KEEP_TO %f\n" % [field_class.KEEP, field_class.THIN_FROM, field_class.THIN_TO] + code), light)
		clump = blades(1.0, 2)  # (for the warm-up, and a patch the store has no room for)
		gpu_field = field_class.new()
		gpu_field.call(&"setup", mat, blades)
		add_child(gpu_field)
	turf = Turf.new()
	turf.setup(self, code, light)
	add_child(turf)
	# (reeds: the grass's shader in a rush's own dark, bluish green, its tips
	# browning rather than curing to straw)
	reed_mat = ShaderMaterial.new()
	reed_mat.shader = mat.shader if gpu_field == null else CloudShadow.make(MapDims.shader(code), light)
	reed_mat.set_shader_parameter("scar", scar_tex)
	reed_mat.set_shader_parameter("base_col", Color(0.075, 0.115, 0.055))
	reed_mat.set_shader_parameter("mid_col", Color(0.15, 0.22, 0.1))
	reed_mat.set_shader_parameter("tip_col", Color(0.26, 0.31, 0.16))
	reed_mat.set_shader_parameter("dry_col", Color(0.4, 0.33, 0.19))
	reed_mat.set_shader_parameter("wind", 0.2)
	reed_mat.set_shader_parameter("grass_reach", REED_REACH)
	reed_mat.set_shader_parameter("thin_from", 8.0)
	reed_mat.set_shader_parameter("thin_to", 50.0)
	if country == Biomes.MARSH:
		# (a fen's common reed stands tawny most of the year, this summer's
		# shoots a dull grey green among last year's bleached stems)
		reed_mat.set_shader_parameter("base_col", Color(0.2, 0.17, 0.09))
		reed_mat.set_shader_parameter("mid_col", Color(0.3, 0.29, 0.15))
		reed_mat.set_shader_parameter("tip_col", Color(0.42, 0.39, 0.22))
		reed_mat.set_shader_parameter("dry_col", Color(0.6, 0.49, 0.31))
		reed_mat.set_shader_parameter("head_col", Color(0.2, 0.15, 0.1))
	bush_mat = ShaderMaterial.new()
	bush_mat.shader = CloudShadow.make(MapDims.shader(BUSH_SHADER), CloudShadow.BACKLIGHT | CloudShadow.NO_SPECULAR | CloudShadow.FOLD | CloudShadow.PROBES_VERTEX)
	bush_mat.set_shader_parameter("leaf_texture", Pictures.of("res://assets/foliage/broadleaf.png"))
	bush_mat.set_shader_parameter("scar", scar_tex)
	# (a shader, not a StandardMaterial3D, so that the stones go into cloud shade too)
	stone_mat = ShaderMaterial.new()
	stone_mat.shader = CloudShadow.make(STONE_SHADER)
	stone_mat.set_shader_parameter("stone_color", Pictures.of("res://assets/foliage/woodland/rock_moss_set_01-color.png"))
	stone_mat.set_shader_parameter("stone_surface", Pictures.of("res://assets/foliage/woodland/rock_moss_set_01-surface.png"))
	request_rebuild(1.2)


func set_deform(t: Texture2DArray) -> void:
	mat.set_shader_parameter("deform_tex", t)
	turf.mat.set_shader_parameter("deform_tex", t)
	reed_mat.set_shader_parameter("deform_tex", t)
	bush_mat.set_shader_parameter("deform_tex", t)
	if woodland:
		for material in woodland.materials:
			material.set_shader_parameter("deform_tex", t)


## Snow drifted against walls and hedges (SnowDrift): the grass in a drift is buried.
func set_drift(t: Texture2D) -> void:
	mat.set_shader_parameter("drift_tex", t)
	turf.mat.set_shader_parameter("drift_tex", t)
	reed_mat.set_shader_parameter("drift_tex", t)


func set_trench_mask(t: Texture2D) -> void:
	mat.set_shader_parameter("trench_mask", t)
	turf.mat.set_shader_parameter("trench_mask", t)
	reed_mat.set_shader_parameter("trench_mask", t)
	bush_mat.set_shader_parameter("trench_mask", t)
	if woodland:
		for material in woodland.materials:
			material.set_shader_parameter("trench_mask", t)


## Marks a blast scar on the grass (craters: full, near misses: lighter).
func scar(p: Vector3, r: float, strength := 1.0) -> void:
	var ri := int(ceil(r)) + 1
	var cx := floori(p.x + HALF)
	var cz := floori(p.z + HALF)
	for z in range(maxi(0, cz - ri), mini(MapDims.N, cz + ri + 1)):
		for x in range(maxi(0, cx - ri), mini(MapDims.N, cx + ri + 1)):
			var d := Vector2(x + 0.5 - HALF - p.x, z + 0.5 - HALF - p.z).length()
			if d > r:
				continue
			var v := strength * clampf(1.2 - d / r, 0.0, 1.0)
			var cur := scar_img.get_pixel(x, z)
			if v > cur.r:
				scar_img.set_pixel(x, z, Color(v, cur.g, cur.b, cur.a))
	scar_tiles.mark_dirty(Rect2i(cx - ri, cz - ri, ri * 2 + 1, ri * 2 + 1))


## The scar map's been painted round `rect` (SnowMelt, in its pixels):
## uploaded over the next frames.
func scar_changed(rect: Rect2i) -> void:
	scar_tiles.mark_dirty(rect)


## The ground's colour cache told (GroundCache): a part of the scar or wear
## map (its pixels, a metre each) changed, so the ground's colour there did.
## Told once it's uploaded (TerrainTexture.uploaded), not when it's painted:
## a tile baked between the two read the old map and kept it (square patches
## of burnt or unburnt ground, edged by the tiles, where grass fires spread).
func _ground_changed(rect: Rect2i) -> void:
	if atmo and atmo.ground_cache:
		atmo.ground_cache.invalidate(Rect2(Vector2(rect.position) - Vector2.ONE * (HALF + 1.0), Vector2(rect.size) + Vector2.ONE * 2.0))


func apply_settings() -> void:
	var lvl := int(Settings.get_v("grass"))
	if lvl != level or int(Settings.get_v("wildlife")) != _wildlife_level:
		request_rebuild(0.1)


## (the world, loading) Grown before the loading screen lifts: the last
## thing the load waits for (ClientLoad._load_done).
var early := false


## While the battle loads: the grass in the camera's view, and the ground's
## wear map, still to come.
func warming() -> bool:
	if early and level < 0:
		return true
	if _task >= 0 or _rebuild_t > 0.0 or _job != null:
		return true
	if level <= 0:
		return false
	if _warm_frames != 0:
		return true
	if _chunk_task >= 0 or not _placed.is_empty() or not _running.is_empty():
		return true
	var camera := get_viewport().get_camera_3d()
	if camera == null or _center == Vector2i(999999, 999999):
		return true
	var planes := camera.get_frustum()
	var pos := camera.global_position
	for cell: Vector2i in _queue:
		var center := Vector3((cell.x + 0.5) * CHUNK, pos.y, (cell.y + 0.5) * CHUNK)
		if Vector2(center.x - pos.x, center.z - pos.z).length() < 182.0 + CHUNK and StructureView.intersects_view(center, Vector3(CHUNK * 0.5, 50.0, CHUNK * 0.5), planes):
			return true
	return false


## Every kind of thing a patch can hold (grass, reeds, bushes, stones, the
## woodland floor, ground clutter, the waterside's logs and lilies), one of
## each drawn a speck's size where the camera looks for a few frames while
## the battle loads, so the renderer has built what it needs to draw them.
## The first lily pads or reeds to come into view mid-battle were otherwise
## a frame of 200-300 ms on the MacBook while that was built.
## (The building takes time, not frames: where each frame is slow, WARM_MS and
## a few frames do as well as all WARM_FRAMES, which were twenty seconds more
## of loading screen at a second a frame.)
const WARM_FRAMES := 20
const WARM_FRAMES_LEAST := 5
const WARM_MS := 1500
var _warm_frames := -1  # (-1: not begun; 0: done)
var _warm_from := 0  # when they were first drawn (ms)
var _warm_nodes: Array[Node] = []


## How many more frames they're drawn for, `left` of WARM_FRAMES to go and
## `ms` since the first.
static func warm_left(left: int, ms: int) -> int:
	return 0 if ms >= WARM_MS and WARM_FRAMES - left >= WARM_FRAMES_LEAST else left


func _warm_kinds(camera: Camera3D) -> void:
	if _warm_frames > 0:
		_warm_frames = warm_left(_warm_frames - 1, Time.get_ticks_msec() - _warm_from)
		if _warm_frames == 0:
			for node: Node in _warm_nodes:
				node.queue_free()
			_warm_nodes.clear()
		return
	_warm_frames = WARM_FRAMES
	_warm_from = Time.get_ticks_msec()
	var eye := camera.global_position
	var ahead := -camera.global_basis.z
	var reach := 20.0
	if ahead.y < -0.05:
		reach = clampf((eye.y - atmo.world.ground_y(eye)) / -ahead.y, 4.0, 150.0)
	var at := eye + ahead * reach
	at.y = atmo.world.ground_y(at)
	var pairs: Array = [[clump, mat, false], [turf.meshes[0], turf.mat, false], [reed, reed_mat, false], [bush, bush_mat, true], [stone, stone_mat, true], [stone, stone_mat, false]]
	if woodland:
		for i in mini(woodland.meshes.size(), woodland.materials.size()):
			pairs.append([woodland.meshes[i], woodland.materials[i], false])
	if clutter:
		for m: ArrayMesh in clutter.meshes:
			pairs.append([m, clutter.material, false])
	if waterside:
		pairs.append([waterside.log_mesh, waterside.material, false])
		pairs.append([waterside.tangle_mesh, waterside.material, false])
		for m: ArrayMesh in waterside.lily_meshes:
			pairs.append([m, waterside.lily_mat, false])
	var speck: Array = [Transform3D(Basis.from_scale(Vector3.ONE * 0.002), at)]
	var plain: Array = [Color(0, 0, 0, 0)]
	for pair: Array in pairs:
		if pair[0] == null or pair[1] == null:
			continue
		var node := _mm(pair[0], pair[1], speck, plain, 400.0)
		if pair[2]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_warm_nodes.append(node)


func request_rebuild(delay := 1.0) -> void:
	_rebuild_t = delay


func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(dt)
	if atmo.world:
		atmo.world.vp("grass", t0)


func _view_process(dt: float) -> void:
	if not scar_tiles.pending.is_empty():
		scar_tiles.flush(SCAR_TILES_A_FRAME)
	if atmo.world.building or not (atmo.world.loaded or early) or not atmo.world.cam:
		return
	if level < 0:
		_rebuild_t = -1.0
		_start_rebuild()
	elif _rebuild_t > 0.0:
		_rebuild_t -= dt
		if _rebuild_t <= 0.0:
			_start_rebuild()
	if _task >= 0 and ViewJobs.is_done(_task):
		ViewJobs.finish(_task)
		_task = -1
		_lay_out()
	if level == 0 or _blocked.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	if _warm_frames != 0:
		_warm_kinds(camera)
	_stream(camera.global_position)
	if level == 2 and atmo.world.loaded:
		turf.follow(camera.global_position, atmo.world.ground_y(camera.global_position))
	_stone_shadow_t -= dt
	if _stone_shadow_t <= 0.0:
		_stone_shadow_t = 0.25
		_shade_all_stones(camera.global_position)
	if _chunk_task >= 0 and ViewJobs.is_done(_chunk_task):
		ViewJobs.finish(_chunk_task)
		_chunk_task = -1
		_placed.append_array(_running)
		_running.clear()
	# The meshes for what's been worked out: a chunk or two a frame.
	var started := Time.get_ticks_usec()
	while not _placed.is_empty() and Time.get_ticks_usec() - started < (FINISH_BUDGET_US if atmo.world.loaded else LOAD_BUDGET_US):
		_finish(_placed.pop_front())
	var now := Time.get_ticks_msec()
	if _chunk_task < 0 and not _queue.is_empty():
		_dispatch(camera, now - _frame_at)
	_frame_at = now


func _exit_tree() -> void:
	if wear_tex != null:
		Mats.set_ground_wear(null)  # (the next battle's paving starts clean)
	if _task >= 0:
		ViewJobs.finish(_task)  # nothing may be left running on a worker
		_task = -1
	if _chunk_task >= 0:
		ViewJobs.finish(_chunk_task)
		_chunk_task = -1


func _start_rebuild() -> void:
	if _task >= 0:
		# (one already on its way: this one starts once it's laid out.
		# Waiting for it here held the frame till it was done, three
		# seconds on a busy computer)
		_rebuild_t = 0.1
		return
	var was_level := level
	var was_wildlife := _wildlife_level
	level = int(Settings.get_v("grass"))
	_wildlife_level = int(Settings.get_v("wildlife"))
	_shrub_noise.seed = int(atmo.world.settings.get("seed", 1)) + 219
	_shrub_noise.frequency = 0.035
	# The forest floor remains visible with grass disabled.
	_job = _blocked_job()
	if level > 0 and level == was_level and _wildlife_level == was_wildlife and not _built.is_empty() and _roads_img != null:
		# (the same grass on ground that changed here and there, a supply
		# route's or a new building's worth: the job finds which of the
		# chunks standing it changed, and only those are made again)
		_job.old_blocked = _blocked
		_job.old_wear = _wear
		_job.old_canopy = canopy_img.get_data() if canopy_img != null else PackedByteArray()
		_job.old_roads = _roads_img.get_data()
		_job.cells.assign(_built.keys())
	# (the first view's too: on the main thread its quarter of a second was
	# the battle's worst stutter, five seconds in; the grass comes up a few
	# frames later instead)
	if OS.has_feature("nothreads"):
		_job.run()
		_lay_out()
	else:
		_task = ViewJobs.add(_job.run, "Grass: bare ground")


## Where grass can't grow is worked out: the old chunks go and the new ones
## queue up, the nearest the camera first. (Worked out again for ground that
## changed, the chunks it didn't touch stay, and the ones it did stand till
## their new grass is made: the whole field thrown away at once was a
## thousand nodes freed in a frame, and bare ground for a second or two.)
func _lay_out() -> void:
	var partial := _job.compared
	var dirty := _job.dirty
	_blocked = _job.blocked
	_water = _job.water
	_wash = _job.pads
	canopy_img = Image.create_from_data(MapDims.N >> 1, MapDims.N >> 1, false, Image.FORMAT_R8, _job.canopy)
	if is_instance_valid(_job.biome):
		# (after the first, the same kind of map: updated in place)
		if _roads_img != null and _roads_img.get_width() == _job.biome.get_width() and _roads_img.get_format() == _job.biome.get_format() and _roads_img.has_mipmaps() == _job.biome.has_mipmaps():
			atmo.biome_tex.update(_job.biome)
		else:
			atmo.biome_tex.set_image(_job.biome)
		_roads_img = _job.biome
	_wear = _job.wear
	var wear_img := Image.create_from_data(MapDims.N, MapDims.N, false, Image.FORMAT_RGBA8, _wear)
	if wear_tex == null:
		wear_tex = ImageTexture.create_from_image(wear_img)
		atmo.ground_mat.set_shader_parameter("ground_wear", wear_tex)
		Mats.set_ground_wear(wear_tex)  # (the yards and pavements show it too)
	elif wear_tex.get_width() == wear_img.get_width() and wear_tex.get_format() == wear_img.get_format():
		wear_tex.update(wear_img)  # (the same texture: everything drawing it has it already)
	else:
		wear_tex.set_image(wear_img)
	atmo.ground_mat.set_shader_parameter("woodland_ready", woodland != null)
	_job = null
	if not partial:
		_clear()
		return
	if turf != null:
		turf.regrow(dirty)
	_generation += 1  # (the chunks being placed from the old maps are placed again)
	_in_flight.clear()
	_placed.clear()
	_running.clear()
	_queue.clear()
	_bounds.clear()
	if atmo and atmo.ground_cache:
		# (the bare ground, worn tracks and roads under the grass: where they changed)
		if partial:
			for c: Vector2i in dirty:
				atmo.ground_cache.invalidate(Rect2(Vector2(c) * CHUNK, Vector2.ONE * CHUNK))
		else:
			atmo.ground_cache.invalidate_all()
	for c: Vector2i in dirty:
		if _built.has(c):
			_stale[c] = _built[c]
			_built.erase(c)
			_stones.erase(c)
	_center = Vector2i(999999, 999999)  # (queued again from where the camera is: the changed ones and any not built)


func _stream(pos: Vector3) -> void:
	var center := Vector2i(floori(pos.x / CHUNK), floori(pos.z / CHUNK))
	if center == _center:
		return
	_center = center
	_queue.clear()
	_bounds.clear()
	for key: Vector2i in _built.keys():
		if absi(key.x - center.x) > REACH + 2 or absi(key.y - center.y) > REACH + 2:
			for node: Variant in _built[key]:
				node.queue_free()
			_built.erase(key)
			_stones.erase(key)
			freed_total += 1
	for key: Vector2i in _stale.keys():
		if absi(key.x - center.x) > REACH + 2 or absi(key.y - center.y) > REACH + 2:
			_free_stale(key)
	var nc := int(HALF / CHUNK)
	for x in range(maxi(-nc, center.x - REACH), mini(nc, center.x + REACH + 1)):
		for z in range(maxi(-nc, center.y - REACH), mini(nc, center.y + REACH + 1)):
			var key := Vector2i(x, z)
			if not _built.has(key) and not _in_flight.has(key):
				_queue.append(key)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - center).length_squared() < (b - center).length_squared())


## The visible ground first, nearest first; the rest of the queue preloads
## around it. A dense chunk is some 12 ms of script, and building them on the
## main thread, a visible one and a preloaded one each frame, took 25 ms of
## every frame the camera moved. Now one worker places a few chunks at a time
## (one worker: the placement isn't all typed, see AGENTS.md on worker
## threads) and the main thread spends FINISH_BUDGET_US a frame making meshes.
const BATCH := 4  # chunks a job places
## Behind the loading screen a job is handed what the worker can place in a
## frame as long as the last one, up to this many: four a frame, with frames of
## a second, kept the loading screen up for twenty-odd of them, and the worker
## idle for most of each.
const LOAD_BATCH_MAX := 32
const CHUNK_MS := 12  # placing a dense chunk, about
const PICK_BUDGET_US := 1500  # finding which queued chunks are in view
const FINISH_BUDGET_US := 2000
const LOAD_BUDGET_US := 25000  # (behind the loading screen)

var _chunk_task := -1
var _running: Array[ChunkJob] = []  # on the worker
var _placed: Array[ChunkJob] = []  # worked out, waiting for their meshes
var _in_flight := {}  # Vector2i: taken off the queue, not built yet
var _frame_at := 0  # when the last frame's went out (ms)
var _generation := 0  # a rebuild leaves the jobs already out to be thrown away


## (loading) How many chunks to hand the worker, the last frame having taken `ms`.
static func load_batch(ms: int) -> int:
	return clampi(ms / CHUNK_MS, BATCH, LOAD_BATCH_MAX)


func _dispatch(camera: Camera3D, frame_ms: int) -> void:
	for cell in _pick(camera, BATCH if atmo.world.loaded else load_batch(frame_ms)):
		_in_flight[cell] = true
		_running.append(_job_for(cell))
	if OS.has_feature("nothreads"):
		_run_jobs(_running)
		_placed.append_array(_running)
		_running.clear()
	else:
		var jobs := _running.duplicate()
		_chunk_task = ViewJobs.add(_run_jobs.bind(jobs), "Grass: chunks")


## The next batch, taken off the queue: what's in view first, nearest first.
func _pick(camera: Camera3D, batch: int) -> Array[Vector2i]:
	var started := Time.get_ticks_usec()
	var budget := PICK_BUDGET_US * batch / BATCH
	var planes := camera.get_frustum()
	var pos := camera.global_position
	var picked: Array[int] = []
	for i in _queue.size():
		if picked.size() >= batch or Time.get_ticks_usec() - started > budget:
			break
		var cell: Vector2i = _queue[i]
		var center := Vector3((cell.x + 0.5) * CHUNK, 0, (cell.y + 0.5) * CHUNK)
		if not _bounds.has(cell):
			var box := atmo._ground_chunk_bounds(center, CHUNK).grow(2.0)
			box.position += center
			_bounds[cell] = box
		var bounds: AABB = _bounds[cell]
		# Bushes have the longest draw distance (170 m plus their 12 m fade).
		if pos.distance_squared_to(pos.clamp(bounds.position, bounds.end)) > 182.0 * 182.0:
			continue
		if StructureView.intersects_view(bounds.get_center(), bounds.size * 0.5, planes):
			picked.append(i)
	# (the rest of the batch: the nearest still to come, in view or not)
	for i in _queue.size():
		if picked.size() >= batch:
			break
		if not picked.has(i):
			picked.append(i)
	picked.sort()
	var cells: Array[Vector2i] = []
	for k in range(picked.size() - 1, -1, -1):
		cells.append(_queue[picked[k]])
		_queue.remove_at(picked[k])
	return cells


static func _run_jobs(jobs: Array[ChunkJob]) -> void:
	for job in jobs:
		job.run()


## A job with its own copies of all it reads (the main thread may change or
## replace the originals while it runs).
func _job_for(cell: Vector2i) -> ChunkJob:
	var j := ChunkJob.new()
	ground_for(j, cell)
	j.clutter = GroundClutter.sources_near(atmo.world, cell)
	if woodland:
		j.trees = Woodland.trees_near(self, cell)
		j.wood_aabbs = woodland.aabbs
	return j


## What the ground is like, for a job that grows something on it.
func ground_for(j: ChunkJob, cell: Vector2i) -> void:
	var w := atmo.world
	j.cell = cell
	j.generation = _generation
	j.level = level
	j.seed = int(w.settings.get("seed", 1))
	j.half = HALF
	j.town = w.town_rect
	j.coast = w.water != null and not w.water.coast.is_empty()
	j.blocked = _blocked
	j.wash = _wash
	j.canopy = canopy_img if woodland else null
	j.landform = w.terrain.landform
	j.slopes = w.terrain.slopes
	j.biome = atmo.biome_img
	j.surface = atmo._surface_img
	j.detail = atmo._detail_img
	j.habitat = atmo._habitat
	j.roads = _roads_img
	j.wear = _wear
	j.water = _water
	if w.water != null:
		for pond: Dictionary in w.water.ponds:
			var pc: Vector3 = pond.c
			j.ponds.append(Vector3(pc.x, float(pond.r), pc.z))
	var country := Biomes.of(w.settings)
	j.damper = float(Biomes.MOISTURE.get(country, 0.0))
	j.grow_tall = float(Biomes.GRASS_TALL.get(country, 1.0))
	j.dry_thick = float(Biomes.GRASS_DRY.get(country, 0.55))
	j.sparse = float(Biomes.GRASS_AMOUNT.get(country, 1.0))
	j.shrubs = float(Biomes.SHRUBS.get(country, 1.0)) if shrubs_grow else 0.0
	j.noise = FastNoiseLite.new()
	j.noise.seed = _shrub_noise.seed
	j.noise.frequency = _shrub_noise.frequency


func _clear() -> void:
	_bounds.clear()
	for k: Variant in _built:
		for node: Variant in _built[k]:
			node.hide()
			node.queue_free()
	_built.clear()
	_stones.clear()
	_free_stale_all()
	_queue.clear()
	_generation += 1
	_in_flight.clear()
	_placed.clear()
	_running.clear()
	if turf != null:
		turf.clear()
	_center = Vector2i(999999, 999999)


## What grass doesn't grow under (or a hand's breadth round).
const CLEARS_GROUND := {"floor": true, "fob": true, "barracks": true, "factory": true, "medic_tent": true, "research": true,
	"depot": true, "helipad": true, "bunker": true, "mortar_pit": true, "hmg_nest": true, "mg_nest": true, "at_post": true,
	"tunnel": true, "house_wall": true, "tall_wall": true, "concrete_wall": true, "hesco": true, "barricade": true,
	"ammo_cache": true, "wreck": true, "car": true, "crates": true, "bridge": true, "stone_ford": true, "town": true}

var _job: BlockedJob = null  # where grass can't grow, being worked out on a worker thread
var _task := -1


## Where grass can't grow, worked out from what's on the map now: the
## buildings, pavements and roads are copied out here (a few thousand), the
## grid is filled in on a worker thread (a million cells, a quarter of a
## second and more of script that held up a frame).
func _blocked_job() -> BlockedJob:
	var j := BlockedJob.new()
	if is_instance_valid(atmo.biome_img):
		j.biome = atmo.biome_img.duplicate()
	var w := atmo.world
	for st in w.structures:
		if st.gone:
			continue
		if st.skind == StructureKind.TREE:
			j.trees.append(Vector3(st.position.x, 4.0 if st.variant == 1 else 7.0, st.position.z))
		if CLEARS_GROUND.has(st.skind) and (st.built or st.skind != StructureKind.STONE_FORD):
			var cleared: Vector2 = st.foot + Vector2(0.4, 0.4)
			if st.skind == StructureKind.BUNKER:
				# The two-metre earth bank buries plants beyond the building walls.
				cleared = cleared.max(Vector2(5.2, 5.2))
			elif st.skind == StructureKind.BRIDGE or st.skind == StructureKind.STONE_FORD:
				# (reeds lean a metre out from where they stand, over the deck)
				cleared += Vector2(0.6, 0.6)
			elif st.skind == StructureKind.HELIPAD:
				# Round a helipad the downwash scours the ground and flattens and
				# dries the grass (see wash_at), and the trucks that come to it
				# wear a track from the base. A regular army's gravel bed and its
				# fuel pit are kept clear; a militia's old slab has the grass up
				# to its edge.
				var track := _pad_track(w, st)
				if track.size() > 1:
					j.roads.append(track)
				# (a base too near for a track still has the paths men have worn
				# to it: track[0] says which way and how far, metres)
				var path: Vector3 = track[0] if track.size() == 1 else Vector3.ZERO
				j.pads.append_array(PackedFloat32Array([st.position.x, st.position.z, float(st.yaw), st.foot.x, st.foot.y, path.x, path.z]))
				if st.team != 1:
					cleared += Vector2(1.2, 1.2)
					var pit: Array = BuildingAirfield.fuel_pit(st.foot.x)
					var at: Vector3 = st.position + Basis(Vector3.UP, float(st.yaw)) * (pit[0] as Vector3)
					j.boxes.append([Vector2(at.x, at.z), pit[1], float(st.yaw)])
			j.boxes.append([Vector2(st.position.x, st.position.z), cleared, float(st.yaw)])
	# sidewalks, squares, gardens and the like
	for e: Variant in w.decor:
		if not String(e[0]) in ["walk", "walk_corner", "walk_crossing", "pave", "junction", "soft", "lot_pave", "drive", "path", "garden", "yard", "street_wide"]:
			continue
		var s3: Vector3 = e[3][0] if e[0] == "walk_crossing" else e[3]
		if e[0] == "walk_corner":
			s3 = Vector3(absf(s3.x), 0.12, absf(s3.z))  # (the signs say which corner)
		var c3: Vector3 = e[1]
		j.boxes.append([Vector2(c3.x, c3.z), Vector2(s3.x * 0.5 + 0.2, s3.z * 0.5 + 0.2), float(e[2])])
	# the water, and the sand and mud along its shores
	if w.water and w.water.mask:
		j.water = w.water.mask.get_data()
	if w.terrain:
		j.riprap = w.terrain.riprap.duplicate()
		if w.water != null and not w.water.bogs.is_empty():
			j.bog = w.terrain.bog.duplicate()
	for t in 3:
		j.roads.append_array(w.roads[t])
	j.gravel.append_array(w.roads[2])  # (the civilian roads are gravelled; the sides' supply routes are bare earth)
	j.field_walls = field_walls(w)
	j.wheel_tracks = wheel_tracks.duplicate()
	j.town = _town_of(w)
	j.aprons = GroundClutter.aprons(w)
	return j


## Where the farmers drive round their fields: a tractor's headland track
## along the inside of each line of field wall or hedge out in the country, a
## few metres in from it and on past its ends. The walls of one line (on the
## same 45 degree heading, within a few metres of one another) make one track,
## on the side picked from where the line is.
static func field_tracks(w: Variant, roads: Array = []) -> Array:
	return lay_field_tracks(field_walls(w), _town_of(w), roads)


static func _town_of(w: World) -> Rect2:
	return w.town_rect.grow(20.0) if w.town_rect.has_area() else Rect2()


## The field walls out in the country, by the line they stand on (read off the
## scenery on the main thread: lay_field_tracks does the rest anywhere).
## Vector2i(heading, offset across in 4 m steps) -> [[lo, hi, across], ...]
static func field_walls(w: World) -> Dictionary:
	var walls := {}
	var town := _town_of(w)
	for st in w.structures:
		if st.gone or st.skind != StructureKind.LOW_WALL or st.foot.x < 1.5:
			continue
		var p: Vector3 = st.position
		if town.has_area() and town.has_point(Vector2(p.x, p.z)):
			continue  # (a garden wall)
		var heading := posmod(roundi(float(st.yaw) * 4.0 / PI), 4)  # (walls run on a 45 degree grid)
		var along := Vector3(cos(heading * PI * 0.25), 0, -sin(heading * PI * 0.25))
		var across := Vector3(-along.z, 0, along.x)
		var key := Vector2i(heading, roundi(p.dot(across) / 4.0))
		var t := p.dot(along)
		var foot: float = st.foot.x
		if not walls.has(key):
			walls[key] = []
		walls[key].append([t - foot, t + foot, p.dot(across)])
	return walls


## The tracks along the lines of `walls` (field_walls), clear of `roads` and
## the town: data only, so it runs on the grass's worker (on the main thread,
## checking each line against every road was a seventh of a second, a stutter
## each time the sides' supply routes changed).
static func lay_field_tracks(walls: Dictionary, town: Rect2, roads: Array) -> Array:
	# A line is the walls along it that follow on with no more than a gateway
	# between them: two fields' walls that happen to share a line a long way
	# apart are two lines (one track across the map between them would cross
	# the town and everything else in its way).
	var lines := []  # [heading, lo, hi, sum across, count]
	for key: Vector2i in walls:
		var pieces: Array = walls[key]
		pieces.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[2] < b[2]))
		var run: Array = []
		for piece: Array in pieces:
			if not run.is_empty() and piece[0] - run[2] < 6.0:
				run[2] = maxf(run[2], piece[1])
				run[3] += piece[2]
				run[4] += 1
				continue
			if not run.is_empty():
				lines.append(run)
			run = [key.x, piece[0], piece[1], piece[2], 1]
		if not run.is_empty():
			lines.append(run)
	# the longest lines first; a line just beside one that has a track already
	# shares it (a farmer drives one headland, not one along every row)
	lines.sort_custom(func(a: Array, b: Array) -> bool:
		var la: float = a[2] - a[1]
		var lb: float = b[2] - b[1]
		if la != lb:
			return la > lb
		if a[0] != b[0]:
			return a[0] < b[0]
		return a[1] < b[1] or (a[1] == b[1] and a[3] / a[4] < b[3] / b[4]))
	var polys := []
	var laid := []  # [heading, across, lo, hi]
	for line: Array in lines:
		var lo: float = line[1]
		var hi: float = line[2]
		if hi - lo < 14.0:
			continue  # (a stretch of wall on its own: no field)
		var heading: int = line[0]
		var mid: float = line[3] / line[4]
		var along := Vector3(cos(heading * PI * 0.25), 0, -sin(heading * PI * 0.25))
		var across := Vector3(-along.z, 0, along.x)
		# (the field's side of the wall, not the road's: a line of wall along a
		# road has its track on the far side or none)
		var side := 1.0 if hash(Vector3i(heading, roundi(mid), roundi(lo))) & 4 else -1.0
		var clear := false
		for flip in 2:
			var o: float = mid + side * 5.0
			if _road_clear(roads, [across * o + along * lo, across * o + along * (lo + hi) * 0.5, across * o + along * hi], 9.0):
				clear = true
				break
			side = -side
		if not clear:
			continue
		var off: float = mid + side * 5.0
		var near := false
		for other: Array in laid:
			if other[0] == heading and absf(other[1] - off) < 9.0 and other[2] < hi and lo < other[3]:
				near = true
		if near:
			continue
		var a := across * off + along * (lo - 3.0)
		var b := across * off + along * (hi + 3.0)
		var c := (a + b) * 0.5
		if town.has_area() and (town.has_point(Vector2(a.x, a.z)) or town.has_point(Vector2(b.x, b.z)) or town.has_point(Vector2(c.x, c.z))):
			continue  # (no farmer drives through the town)
		laid.append([heading, off, lo, hi])
		polys.append(PackedVector3Array([a, b]))
	return polys
## The track the trucks have worn to a helipad from its side's nearest base
## (a FOB or the HQ, if there's one within 90 m): from the pad's edge to a few
## metres short of the base, bowed a little, as the drivers came round. Empty
## where there's no base near; where the base is too near for a track, just
## the way and the length (x, z) of the paths men have worn on foot from the
## pad's edge to it.
static func _pad_track(w: Variant, pad: Variant) -> PackedVector3Array:
	var base: Variant = null
	for st: Variant in w.structures_near(pad.position, 90.0):
		if st.team == pad.team and st.skind in [StructureKind.FOB, StructureKind.DEPOT] and not st.gone:
			if base == null or Defs.flat(st.position - pad.position).length() < Defs.flat(base.position - pad.position).length():
				base = st
	if base == null:
		return PackedVector3Array()
	var way: Vector3 = Defs.flat(base.position - pad.position)
	var apart := way.length()
	var dir := way / maxf(apart, 0.001)
	var from: Vector3 = pad.position + dir * (pad.foot.x + 1.0)
	var to: Vector3 = base.position - dir * (maxf(base.foot.x, base.foot.y) + 4.0)
	if Defs.flat(to - from).dot(dir) < 4.0:
		return PackedVector3Array([dir * clampf(apart - pad.foot.x - maxf(base.foot.x, base.foot.y) + 2.0, 3.0, 12.0)])
	var bow := Vector3(-dir.z, 0, dir.x) * (to - from).length() * (0.08 if fposmod(floorf(pad.position.x), 2.0) < 1.0 else -0.08)
	return PackedVector3Array([Vector3(from.x, 0, from.z), (from + to) * 0.5 + bow, Vector3(to.x, 0, to.z)])


## How hard the downwash of one of the helipads in `pads` (x, z, yaw, half x
## and half z, and the way and length of the path worn to a base nearby, x
## and z: seven floats each, _blocked_job) has scoured the ground at `p`: 1
## at the pad's edge, falling to nothing a dozen metres or so out, further
## downwind, reaching out in fingers where the air spills off the pad, and
## worn along the path. (On the grass's worker threads: typed throughout.)
static func wash_at(pads: PackedFloat32Array, p: Vector3) -> float:
	var most := 0.0
	var i := 0
	while i + 6 < pads.size():
		var d := Vector2(p.x - pads[i], p.z - pads[i + 1])
		var far := WASH_REACH * 1.8 + maxf(pads[i + 3], pads[i + 4])
		if d.length_squared() < far * far:
			var c := cos(pads[i + 2])
			var s := sin(pads[i + 2])
			var q := Vector2(d.x * c - d.y * s, d.x * s + d.y * c)
			var out := Vector2(maxf(absf(q.x) - pads[i + 3], 0.0), maxf(absf(q.y) - pads[i + 4], 0.0)).length()
			var a := atan2(d.y, d.x)
			var phase := pads[i] * 0.37 + pads[i + 1] * 0.61
			var fingers := 0.62 + 0.22 * sin(a * 5.0 + phase) + 0.16 * sin(a * 11.0 + phase * 1.7)
			var lee := maxf(0.0, d.normalized().dot(WASH_WIND))
			most = maxf(most, 1.0 - smoothstep(0.0, WASH_REACH * fingers * (1.0 + 0.7 * lee), out))
			var path := Vector2(pads[i + 5], pads[i + 6])
			if path.length_squared() > 0.01:
				# (two or three men abreast, wandering a little)
				var start := path.normalized() * maxf(pads[i + 3], pads[i + 4])
				var t := clampf((d - start).dot(path) / path.length_squared(), 0.0, 1.0)
				var off := (d - start - path * t).length() + sin(t * 9.0 + phase) * 0.3
				most = maxf(most, (1.0 - smoothstep(0.5, 1.3, off)) * (1.0 - smoothstep(0.7, 1.0, t)) * 0.8)
		i += 7
	return most


## The road field (road_field) with the ground round each helipad worn too: the
## ground shader draws it as the meadow's bare soil, scoured nearly bare at
## the pad's edge and feathered out into straw-dry turf further out (the
## nearness kept below a track's middle, so no wheel ruts run round the pad;
## the kind WASH_KIND, so the shader knows it from a track).
static func wash_field(field: PackedByteArray, pads: PackedFloat32Array, size: int) -> PackedByteArray:
	var half := float(size) * 0.5
	var factor := float(size) / MapDims.SIZE
	var i := 0
	while i + 6 < pads.size():
		var c := Vector2(pads[i], pads[i + 1])
		var far := WASH_REACH * 1.8 + maxf(pads[i + 3], pads[i + 4])
		var lo := (c - Vector2.ONE * far) * factor + Vector2.ONE * half
		var hi := (c + Vector2.ONE * far) * factor + Vector2.ONE * half
		var one := pads.slice(i, i + 7)
		for z in range(maxi(0, floori(lo.y)), mini(size, ceili(hi.y) + 1)):
			for x in range(maxi(0, floori(lo.x)), mini(size, ceili(hi.x) + 1)):
				var q := (Vector2(x, z) + Vector2.ONE * 0.5 - Vector2.ONE * half) / factor
				var near := int(round(wash_at(one, Vector3(q.x, 0.0, q.y)) * 0.72 * 255.0))
				var at := (z * size + x) << 1
				if near > field[at]:
					field[at] = near
					field[at + 1] = WASH_KIND
		i += 7
	return field


## Whether every one of `points` is at least `reach` from all of `roads`
## (PackedVector3Array polylines).
## Whether a square `size` texels across at (x0, z0) differs between two maps
## `width` texels across, `bpp` bytes a texel (clipped to the map).
static func region_differs(a: PackedByteArray, b: PackedByteArray, width: int, bpp: int, x0: int, z0: int, size: int) -> bool:
	var xa := clampi(x0, 0, width)
	var xb := clampi(x0 + size, 0, width)
	if xb <= xa:
		return false
	for z in range(maxi(0, z0), mini(width, z0 + size)):
		var i := (z * width + xa) * bpp
		var j := (z * width + xb) * bpp
		if a.slice(i, j) != b.slice(i, j):
			return true
	return false


static func _road_clear(roads: Array, points: Array, reach: float) -> bool:
	for poly: PackedVector3Array in roads:
		for i in poly.size() - 1:
			var a := Vector2(poly[i].x, poly[i].z)
			var b := Vector2(poly[i + 1].x, poly[i + 1].z)
			for q: Vector3 in points:
				var p := Vector2(q.x, q.z)
				if Geometry2D.get_closest_point_to_segment(p, a, b).distance_squared_to(p) < reach * reach:
					return false
	return true


## 1 m grid of places grass must not grow: building floors, walls, roads.
class BlockedJob:
	var biome: Image
	var trees: Array[Vector3] = []  # x, litter radius, z
	var canopy := PackedByteArray()
	var boxes: Array = []  # [centre, half size, yaw] (x, z)
	var water := PackedByteArray()  # the water mask's pixels (RGBA8)
	var riprap := PackedByteArray()  # the banks' stone (TerrainMap.riprap): no meadow grows up through it
	var bog := PackedByteArray()  # a fen's bogs (TerrainMap.bog): into the wear map's alpha, for the ground and the reeds
	var roads: Array = []  # PackedVector3Array polylines
	var gravel: Array = []  # the ones of them that are gravel roads
	var wheel_tracks: Array[PackedVector3Array] = []  # Grass.wheel_tracks
	var field_walls := {}  # Grass.field_walls, laid out into field_tracks on the worker
	var town := Rect2()
	var field_tracks: Array = []  # PackedVector3Array: Grass.field_tracks
	var aprons: Array = []  # what spreads debris round its foot (GroundClutter.aprons)
	var pads := PackedFloat32Array()  # the helipads (Grass.wash_at)
	var blocked := PackedByteArray()
	## (laid out again) the maps the standing chunks were placed from, and
	## those chunks: `dirty` gets the ones whose ground changed
	var old_blocked := PackedByteArray()
	var old_wear := PackedByteArray()
	var old_canopy := PackedByteArray()
	var old_roads := PackedByteArray()
	var cells: Array[Vector2i] = []
	var compared := false
	var dirty := {}
	## What wear and litter has marked the ground, a texel a metre (the ground
	## shader draws it): red how near a field track's middle (as road_field's),
	## green and blue the debris round the buildings (GroundClutter.paint),
	## alpha how deep into a bog (TerrainMap.bog).
	var wear := PackedByteArray()

	func run() -> void:
		blocked.resize(MapDims.N * MapDims.N)
		for b: Variant in boxes:
			var c: Vector2 = b[0]
			var h: Vector2 = b[1]
			var yaw: float = b[2]
			var r := h.length()
			# (Defs.point_in_obb)
			var a0 := Vector2(cos(yaw), -sin(yaw))
			var a1 := Vector2(sin(yaw), cos(yaw))
			for x in range(floori(c.x - r), floori(c.x + r) + 1):
				for z in range(floori(c.y - r), floori(c.y + r) + 1):
					var d := Vector2(x + 0.5, z + 0.5) - c
					if absf(d.dot(a0)) <= h.x and absf(d.dot(a1)) <= h.y:
						_mark(x, z)
		if water.size() == MapDims.N * MapDims.N * 4:
			var i := -1
			for z in MapDims.N:
				for x in MapDims.N:
					i += 1
					_shore(i, x, z)
		if riprap.size() == blocked.size():
			var i := riprap.find(1)
			while i >= 0:
				blocked[i] = 1
				i = riprap.find(1, i + 1)
		for poly: Variant in roads:
			var pts: PackedVector3Array = poly
			for i in range(pts.size() - 1):
				var a := pts[i]
				var b := pts[i + 1]
				var steps := int(a.distance_to(b) / 0.8) + 1
				for k in steps + 1:
					var p := a.lerp(b, float(k) / steps)
					for dx in range(-4, 5):
						for dz in range(-4, 5):
							# Keep clumps from overhanging the 2.9 m carriageway; past
							# it they grow into a track's soil shoulder.
							if dx * dx + dz * dz <= 10:
								_mark(floori(p.x) + dx, floori(p.z) + dz)
		var n := MapDims.N >> 1
		var half := float(MapDims.N) * 0.5
		canopy.resize(n * n)
		for tree: Vector3 in trees:
			for z in range(maxi(0, floori((tree.z - tree.y + half) * 0.5)), mini(n, ceili((tree.z + tree.y + half) * 0.5))):
				for x in range(maxi(0, floori((tree.x - tree.y + half) * 0.5)), mini(n, ceili((tree.x + tree.y + half) * 0.5))):
					if blocked[((z << 1) + 1) * MapDims.N + (x << 1) + 1] != 0:
						continue
					var distance := Vector2(float(x * 2 + 1) - half - tree.x, float(z * 2 + 1) - half - tree.z).length()
					var weight := 1.0 - smoothstep(tree.y * 0.2, tree.y, distance)
					var index := z * n + x
					canopy[index] = mini(255, canopy[index] + int(weight * 215.0))
		wear.resize(MapDims.N * MapDims.N * 4)
		field_tracks = Grass.lay_field_tracks(field_walls, town, roads)
		field_tracks.append_array(wheel_tracks)
		if not field_tracks.is_empty():
			var field := Grass.road_field(field_tracks, MapDims.N, [], true)
			for i in MapDims.N * MapDims.N:
				wear[i << 2] = field[i << 1]
		if bog.size() == MapDims.N * MapDims.N:
			for i in bog.size():
				wear[(i << 2) + 3] = bog[i]
		var painted := Time.get_ticks_usec()
		GroundClutter.paint(aprons, wear)
		if OS.has_environment("FL_DEBUG_CLUTTER"):
			print("CLUTTER wear map: %d aprons, %.1f ms" % [aprons.size(), (Time.get_ticks_usec() - painted) / 1000.0])
		if is_instance_valid(biome):
			var field := Grass.road_field(roads, biome.get_width(), gravel)
			if not pads.is_empty():
				field = Grass.wash_field(field, pads, biome.get_width())
			biome = Grass.pack_biome(biome, Image.create_from_data(n, n, false, Image.FORMAT_R8, canopy), field)
		if not cells.is_empty() and is_instance_valid(biome):
			_compare()

	## Which of `cells` stand on ground that's changed since they were placed
	## (a chunk and a couple of metres round it, in every map a chunk reads).
	func _compare() -> void:
		var roads_now := biome.get_data()
		if old_blocked.size() != blocked.size() or old_wear.size() != wear.size() or old_canopy.size() != canopy.size() or old_roads.size() != roads_now.size():
			return  # (not the same maps: all of it again)
		var n := MapDims.N
		var rw := biome.get_width()
		var half := n * 0.5
		for c: Vector2i in cells:
			var x0 := c.x * int(Grass.CHUNK) - 2
			var z0 := c.y * int(Grass.CHUNK) - 2
			var size := int(Grass.CHUNK) + 4
			if Grass.region_differs(old_blocked, blocked, n, 1, x0 + n / 2, z0 + n / 2, size) \
					or Grass.region_differs(old_wear, wear, n, 4, x0 + n / 2, z0 + n / 2, size) \
					or Grass.region_differs(old_canopy, canopy, n >> 1, 1, (x0 + n / 2) >> 1, (z0 + n / 2) >> 1, (size >> 1) + 1) \
					or Grass.region_differs(old_roads, roads_now, rw, 4, floori((x0 + half) / n * rw), floori((z0 + half) / n * rw), ceili(float(size) / n * rw) + 1):
				dirty[c] = true
		compared = true

	## A cell's say from the water's mask (R depth, G shore, B sea, A water).
	func _shore(i: int, x: int, z: int) -> void:
		if blocked[i] != 0:
			return  # (a bridge's deck, a building: no reeds come up through it)
		var shore := water[i * 4 + 1]
		if water[i * 4 + 2] > 0:
			# (the sand runs most of the way up the beach, and nothing grows on
			# it: the meadow's grass stops where the turf does)
			if water[i * 4 + 3] > 0 or shore > 34:
				blocked[i] = 1  # the sea and its sand
			return
		if shore <= 110 and water[i * 4 + 3] == 0:
			return
		# A river's or a pond's bank is no bare strip a set width wide: in
		# stretches the meadow comes down to within a stride of the water,
		# and reeds stand along the edge and out into the shallows.
		if water[i * 4 + 3] > 0:
			# (in the shallows under the bank: not out across a ford)
			var by_bank := x >= 2 and z >= 2 and x < MapDims.N - 2 and z < MapDims.N - 2 and (water[i * 4 - 5] == 0 or water[i * 4 + 11] == 0
				or water[(i - 2 * MapDims.N) * 4 + 3] == 0 or water[(i + 2 * MapDims.N) * 4 + 3] == 0)
			blocked[i] = REEDY if by_bank and water[i * 4] < 40 else 1
		elif shore > 205:
			blocked[i] = REEDY
		elif shore > 110 and sin(x * 0.071 + z * 0.023) + sin(z * 0.093 - x * 0.037) + 0.6 * sin((x + z) * 0.31) < -0.35:
			blocked[i] = 1


	func _mark(x: int, z: int) -> void:
		var ix := x + MapDims.N / 2
		var iz := z + MapDims.N / 2
		if ix >= 0 and iz >= 0 and ix < MapDims.N and iz < MapDims.N:
			blocked[iz * MapDims.N + ix] = 1


## Bare ground, where no grass grows (or the grass is off): roads, pavements,
## floors, the water's edge. Before the grass is laid out, nowhere is.
func bare(p: Vector3) -> bool:
	return level == 0 or (not _blocked.is_empty() and _is_blocked(p))


func _near_bare(p: Vector3, r: float) -> bool:
	for d: Vector3 in [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		if _is_blocked(p + d):
			return true
	return false


func _is_blocked(p: Vector3) -> bool:
	return blocked_in(_blocked, p)


## (on both threads: typed, and shifting rather than dividing; see ChunkJob)
static func blocked_in(blocked: PackedByteArray, p: Vector3) -> bool:
	var ix := floori(p.x) + (MapDims.N >> 1)
	var iz := floori(p.z) + (MapDims.N >> 1)
	if ix < 0 or iz < 0 or ix >= MapDims.N or iz >= MapDims.N:
		return false
	return blocked[iz * MapDims.N + ix] != 0


## (blocked's mark) The edge of fresh water: no grass, but reeds may stand there.
const REEDY := 2


## Where a bog opens into a pool of black water, as the ground shader draws it
## (its bog_pool(), on the same detail noise): above 0 there's water.
static func bog_pool(detail: Image, p: Vector3) -> float:
	if detail == null:
		return -1.0
	var pool := GroundCover.detail_of(detail, p.x / 57.0 + 0.31, p.z / 57.0 + 0.31) * 0.7 + GroundCover.detail_of(detail, p.x / 13.0 + 0.77, p.z / 13.0 + 0.77) * 0.3 - BOG_POOL
	var lead := BOG_LEAD - absf(GroundCover.detail_of(detail, p.x / 130.0 + 0.63, p.z / 130.0 + 0.63) * 0.8 + GroundCover.detail_of(detail, p.x / 21.0 + 0.17, p.z / 21.0 + 0.17) * 0.2 - 0.5)
	return maxf(pool, lead)


const BOG_POOL := 0.585  # (the ground shader's too)
const BOG_LEAD := 0.014  # (half the width of the leads winding through it, in the noise's own measure)


static func reedy_in(blocked: PackedByteArray, p: Vector3) -> bool:
	var ix := floori(p.x) + (MapDims.N >> 1)
	var iz := floori(p.z) + (MapDims.N >> 1)
	if ix < 0 or iz < 0 or ix >= MapDims.N or iz >= MapDims.N:
		return false
	return blocked[iz * MapDims.N + ix] == REEDY


## How near each texel of a size-by-size map grid is to the middle of a road,
## 1 on it and falling to 0 at ROAD_REACH metres, and whether the nearest is
## one of the gravel roads: two bytes a texel (the ground shader draws the
## roads from it: see Atmosphere.GROUND_SHADER).
const ROAD_REACH := 4.5
static func road_field(polys: Array, size: int, gravel := [], square := false) -> PackedByteArray:
	var field := PackedByteArray()
	field.resize(size * size * 2)
	var half := float(size) * 0.5
	var factor := float(size) / MapDims.SIZE
	for poly: Variant in polys + gravel:
		var kind := 255 if gravel.has(poly) else 0
		var pts: PackedVector3Array = poly
		for i in pts.size() - 1:
			var a := Vector2(pts[i].x, pts[i].z)
			var b := Vector2(pts[i + 1].x, pts[i + 1].z)
			var lo := (a.min(b) - Vector2.ONE * ROAD_REACH) * factor + Vector2.ONE * half
			var hi := (a.max(b) + Vector2.ONE * ROAD_REACH) * factor + Vector2.ONE * half
			for z in range(maxi(0, floori(lo.y)), mini(size, ceili(hi.y) + 1)):
				for x in range(maxi(0, floori(lo.x)), mini(size, ceili(hi.x) + 1)):
					var q := (Vector2(x, z) + Vector2.ONE * 0.5 - Vector2.ONE * half) / factor
					# (square: cut off square at the ends, as a field track stops, not rounded)
					if square and ((q - a).dot(b - a) < 0.0 or (q - b).dot(a - b) < 0.0):
						continue
					var d := Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q)
					if d < ROAD_REACH:
						var near := int(round((1.0 - d / ROAD_REACH) * 255.0))
						var at := (z * size + x) << 1
						if near > field[at] or (near == field[at] and kind > field[at + 1]):
							field[at] = near
							field[at + 1] = kind
	return field


## Share a sampler with biome noise without changing its red channel or CPU
## image: the canopy in green, the roads (road_field) in blue and alpha.
static func pack_biome(source: Image, canopy: Image, roads := PackedByteArray()) -> Image:
	var noise: Image = source.duplicate()
	noise.convert(Image.FORMAT_R8)
	var mask: Image = canopy.duplicate()
	mask.resize(noise.get_width(), noise.get_height(), Image.INTERPOLATE_BILINEAR)
	var red := noise.get_data()
	var green := mask.get_data()
	var packed := PackedByteArray()
	if roads.size() != red.size() * 2:
		packed.resize(red.size() * 2)
		for i in red.size():
			packed[i << 1] = red[i]
			packed[(i << 1) + 1] = green[i]
		return Image.create_from_data(noise.get_width(), noise.get_height(), false, Image.FORMAT_RG8, packed)
	packed.resize(red.size() * 4)
	for i in red.size():
		var at := i << 2
		packed[at] = red[i]
		packed[at + 1] = green[i]
		packed[at + 2] = roads[i << 1]
		packed[at + 3] = roads[(i << 1) + 1]
	return Image.create_from_data(noise.get_width(), noise.get_height(), false, Image.FORMAT_RGBA8, packed)


static func canopy_in(img: Image, p: Vector3) -> float:
	if img == null:
		return 0.0
	var x := floori((p.x + MapDims.HALF) * 0.5)
	var z := floori((p.z + MapDims.HALF) * 0.5)
	if x < 0 or z < 0 or x >= img.get_width() or z >= img.get_height():
		return 0.0
	return img.get_pixel(x, z).r


## One chunk's grass, bushes and stones and its forest floor (Woodland.place),
## placed on the worker from the job's own copies of what they grow on: the
## blocked grid, canopy and biome images, the landform and the surface bake.
## The same seed places the same plants as building on the main thread did.
class ChunkJob:
	var cell: Vector2i
	var generation: int
	var level: int
	@warning_ignore("shadowed_global_identifier")  # (the job's field, set by whoever queues it)
	var seed: int
	var half: float
	var town: Rect2
	var coast: bool
	var blocked: PackedByteArray
	var canopy: Image
	var wash: PackedFloat32Array
	var landform: Landform
	var slopes: PackedFloat32Array
	var biome: Image
	var surface: Image
	var detail: Image
	var habitat: Vector3
	var noise: FastNoiseLite
	var trees: Array[Vector3] = []
	var wood_aabbs: Array[AABB] = []
	var clutter: Array = []  # what sheds debris (GroundClutter.sources_near)
	var roads: Image  # the packed biome map: its blue the road field
	var wear: PackedByteArray  # the wear map (BlockedJob.wear)
	var water: PackedByteArray  # the water's mask, a texel a metre: R depth, G shore, B sea, A water
	var ponds := PackedVector3Array()  # the ponds: x, radius, z
	var damper := 0.0  # how much wetter (or drier, below 0) the country is than the valley (Biomes.MOISTURE)
	var grow_tall := 1.0  # how tall its grass grows against the valley's (Biomes.GRASS_TALL)
	var dry_thick := 0.55  # how thick its grass stands on the driest ground (Biomes.GRASS_DRY)
	var sparse := 1.0  # how much of it grows at all (Biomes.GRASS_AMOUNT)
	var shrubs := 1.0  # how many shrubs dot it (Biomes.SHRUBS)
	# what it worked out
	var xf: Array = []
	var cd: Array = []
	var bush_xf: Array = []
	var bush_cd: Array = []
	var stone_xf: Array = []  # (standing on y 0: Grass._finish puts them on the ground)
	var stone_cd: Array = []
	var wood_xf: Array = []
	var wood_cd: Array = []
	var clutter_xf: Array = []  # [per GroundClutter mesh] (above the ground: the shader puts them on it)
	var clutter_cd: Array = []
	var reed_xf: Array = []
	var reed_cd: Array = []
	var shore_xf: Array = [[], [], [], []]  # (Waterside) [per Waterside mesh: GroundClutter's two, then its log and its weed], as clutter_xf
	var shore_cd: Array = [[], [], [], []]
	var lily_xf: Array = [[], []]  # (Waterside) [pads, flowers], afloat
	var lily_cd: Array = [[], []]

	## 1 on a road's middle, 0 ROAD_REACH metres from it (road_field).
	func road_near(p: Vector3) -> float:
		if roads == null or roads.get_format() != Image.FORMAT_RGBA8:
			return 0.0
		var size := roads.get_width()
		var x := clampi(floori((p.x + half) / (half * 2.0) * size), 0, size - 1)
		var z := clampi(floori((p.z + half) / (half * 2.0) * size), 0, size - 1)
		return roads.get_pixel(x, z).b

	## On one of a field track's two wheel lines (the ground shader's ruts).
	func on_rut(p: Vector3) -> bool:
		var d := (1.0 - _wear_at(p, 0) / 255.0) * Grass.ROAD_REACH
		return absf(d - 0.9) < 0.3

	## The bottom of a hollow, where the ground shader lays mud and, in rain, a
	## puddle (its `hollow`, without the fine noise).
	func hollow(p: Vector3) -> float:
		var east := landform.height(p + Vector3(6, 0, 0))
		var west := landform.height(p - Vector3(6, 0, 0))
		var south := landform.height(p + Vector3(0, 0, 6))
		var north := landform.height(p - Vector3(0, 0, 6))
		# (on the flat only, as the shader: a ditch or a bank holds no water)
		var slope := Vector2(east - west, south - north).length() / 12.0
		return smoothstep(0.05, 0.16, (east + west + south + north) * 0.25 - landform.height(p)) * (1.0 - smoothstep(0.04, 0.1, slope))

	## How thick the debris lies here, 0..1 (GroundClutter.paint).
	func debris(p: Vector3) -> float:
		return _wear_at(p, 1) / 255.0

	func _wear_at(p: Vector3, channel: int) -> int:
		if wear.size() != MapDims.N * MapDims.N * 4:
			return 0
		var ix := floori(p.x) + (MapDims.N >> 1)
		var iz := floori(p.z) + (MapDims.N >> 1)
		if ix < 0 or iz < 0 or ix >= MapDims.N or iz >= MapDims.N:
			return 0
		return wear[((iz * MapDims.N + ix) << 2) + channel]

	func is_blocked(p: Vector3) -> bool:
		return Grass.blocked_in(blocked, p)

	## The water's mask at p, one channel of it (0 depth, 1 shore, 2 sea, 3
	## water), 0..255, read between the texels round p.
	func mask(p: Vector3, channel: int) -> float:
		var n := MapDims.N
		if water.size() != n * n * 4:
			return 0.0
		var fx := clampf(p.x + float(n >> 1) - 0.5, 0.0, float(n) - 1.001)
		var fz := clampf(p.z + float(n >> 1) - 0.5, 0.0, float(n) - 1.001)
		var x0 := int(fx)
		var z0 := int(fz)
		var i := ((z0 * n + x0) << 2) + channel
		var tx := fx - float(x0)
		return lerpf(lerpf(float(water[i]), float(water[i + 4]), tx), lerpf(float(water[i + n * 4]), float(water[i + n * 4 + 4]), tx), fz - float(z0))

	func amount(p: Vector3) -> float:
		var keep := sparse
		if sparse < 1.0:
			# (in the desert grass grows only round the water of an oasis)
			for pd: Vector3 in ponds:
				var d := Vector2(p.x - pd.x, p.z - pd.z).length()
				keep = maxf(keep, lerpf(sparse, 1.0, smoothstep(pd.y + 30.0, pd.y + 8.0, d)))
		return GroundCover.grass_amount_of(landform, slopes, biome, p) * keep

	func moisture(p: Vector3) -> float:
		return clampf(GroundCover.moisture_of(surface, detail, landform, habitat, p) + damper, 0.0, 1.0)

	## How deep into a bog, 0..1 (the wear map's alpha: TerrainMap.bog).
	func boggy(p: Vector3) -> float:
		return _wear_at(p, 3) / 255.0

	func run() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(cell) + seed
		var origin := Vector3(cell.x * CHUNK, 0, cell.y * CHUNK)
		var density := 0.45 if level == 1 else 1.0
		var count := int(CHUNK * CHUNK * density)
		var grown := town.grow(12.0)
		var bushes: Array[Vector3] = []
		# (in country with few shrubs they grow in thickets, not dotted evenly about)
		var scrub_from := lerpf(0.3, 0.08, minf(shrubs, 1.0))
		var stones: Array[Vector3] = []
		# The ground's moisture on an 8 m lattice over the chunk, read between its
		# corners for each clump (one lookup per clump would cost a frame).
		var wet := PackedFloat32Array()
		wet.resize(WET_CELLS * WET_CELLS)
		for z in WET_CELLS:
			for x in WET_CELLS:
				wet[z * WET_CELLS + x] = moisture(origin + Vector3(x, 0, z) * (CHUNK / (WET_CELLS - 1)))
		# (and the hollows the water stands in, the same way)
		var sunk := PackedFloat32Array()
		sunk.resize(WET_CELLS * WET_CELLS)
		for z in WET_CELLS:
			for x in WET_CELLS:
				sunk[z * WET_CELLS + x] = hollow(origin + Vector3(x, 0, z) * (CHUNK / (WET_CELLS - 1)))
		for i in count:
			var p := origin + Vector3(rng.randf() * CHUNK, 0, rng.randf() * CHUNK)
			if absf(p.x) > half + 14.0 or absf(p.z) > half + 14.0 or is_blocked(p):
				continue
			if p.x > half - 1.0 and coast:
				continue  # the sea, past the edge
			var g := amount(p)
			var m := Grass._wet_at(wet, (p.x - origin.x) / CHUNK, (p.z - origin.z) / CHUNK)
			# Round a helipad the downwash has thinned the grass, dried it to
			# straw and beaten it flat, the more the nearer the pad.
			var scoured := Grass.wash_at(wash, p) if not wash.is_empty() else 0.0
			g *= 1.0 - scoured * 0.85
			m *= 1.0 - scoured * 0.95
			# Damp ground grows thick, tall grass; a dry crest keeps thin short tufts.
			var shade := Grass.canopy_in(canopy, p)
			var lush := g * lerpf(dry_thick, 1.15, m) * lerpf(1.0, 0.16, shade)
			if lush <= 0.001 or rng.randf() > lush * 0.92 + 0.04:
				if rng.randf() < 0.004:
					stones.append(p)
				continue
			var s := rng.randf_range(0.75, 1.3) * (0.65 + 0.5 * g) * lerpf(0.82, 1.15, m) * (1.0 - scoured * 0.55)
			# Shorter urban grass exposes the soil and blade texture between clumps.
			var height := 0.45 if town.has_area() and grown.has_point(Vector2(p.x, p.z)) else 1.0
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.35) * height * grow_tall, s))
			var cdata := Color(g, rng.randf(), m, scoured)
			# (the wheels keep it down, the rubble's buried it, it's drowned: still drawn from
			# the generator, so the plants after it grow where they did)
			if not on_rut(p) and debris(p) < 0.45 and boggy(p) < 0.55 and Grass._wet_at(sunk, (p.x - origin.x) / CHUNK, (p.z - origin.z) / CHUNK) < 0.6:
				xf.append(Transform3D(basis, p))
				cd.append(cdata)
			if rng.randf() < 0.035 * shrubs and g > 0.6 and noise.get_noise_2d(p.x, p.z) > scrub_from:
				# grass grows up to a track's edge; a shrub would be cut back from it
				if not _near_bare(p, 1.5):
					bushes.append(p)
			elif rng.randf() < 0.003:
				stones.append(p)
		# Reeds along fresh water, in beds: a stretch of bank thick with them, the
		# next one open. (Their own draws, so the meadow grows as it did.) Tall in
		# the shallows, where their feet are wet; up the bank only short sedge,
		# so the bed's outline rises from the meadow to the water rather than
		# standing along it like a hedge. And no bed is one green: last year's
		# dead stems stand among this year's, whole patches of them.
		var reed_rng := RandomNumberGenerator.new()
		reed_rng.seed = hash(cell) + seed + 7717
		for i in int(count * 5.0):
			var p := origin + Vector3(reed_rng.randf() * CHUNK, 0, reed_rng.randf() * CHUNK)
			var keep := reed_rng.randf()
			var sr := reed_rng.randf_range(0.75, 1.3)
			var tall := reed_rng.randf_range(0.8, 1.45)
			var yaw := reed_rng.randf() * TAU
			var tone := reed_rng.randf()
			var fresh := reed_rng.randf()
			if not Grass.reedy_in(blocked, p):
				continue
			var bed := noise.get_noise_2d(p.x * 0.6 + 310.0, p.z * 0.6 - 120.0) + 0.35 * noise.get_noise_2d(p.x * 2.9 - 77.0, p.z * 2.9 + 41.0)
			if bed < -0.12 or keep > smoothstep(-0.12, 0.15, bed):
				continue
			var afloat := mask(p, 3) > 127.0
			if not afloat:
				# (sedge and rushes: knee high, thinning out up the bank)
				var up := 1.0 - (mask(p, 1) - 205.0) / 50.0
				if keep > 0.75 - 0.5 * up:
					continue
				sr *= 0.62
				tall *= lerpf(0.62, 0.4, clampf(up, 0.0, 1.0))
			else:
				# (out to where it's knee deep; the tallest at the outer edge of the bed)
				tall *= lerpf(0.9, 1.2, clampf(mask(p, 0) / 40.0, 0.0, 1.0))
			var dead := noise.get_noise_2d(p.x * 1.7 - 400.0, p.z * 1.7 + 90.0)
			var green := clampf(0.55 + dead * 1.6 + (fresh - 0.5) * 0.6, 0.05, 1.0)
			reed_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sr, sr * tall, sr)), p))
			reed_cd.append(Color(1.0, tone, green, 0.0))
		_bog_reeds(origin, count)
		for p in bushes:
			# stretched one way more than the other, and leaning a little
			var s2 := rng.randf_range(0.7, 1.6)
			var tilt := Basis(Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)).normalized(), rng.randf_range(0.0, 0.16))
			bush_xf.append(Transform3D(tilt * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s2 * rng.randf_range(0.75, 1.25), s2 * rng.randf_range(0.65, 1.05), s2 * rng.randf_range(0.75, 1.25))), p))
			bush_cd.append(Color(rng.randf(), rng.randf(), 0, 0))
		for p in stones:
			# each stone of its own size, proportions and set in the ground at
			# its own angle (one scanned stone, turned over and over)
			var s3 := rng.randf_range(0.13, 0.45)
			var lie := Basis(Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)).normalized(), rng.randf_range(0.0, 0.5))
			stone_xf.append(Transform3D(lie * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s3 * rng.randf_range(0.8, 1.25), s3 * rng.randf_range(0.45, 0.8), s3 * rng.randf_range(0.8, 1.25))), Vector3(p.x, s3 * 0.15, p.z)))
			stone_cd.append(Color(rng.randf(), rng.randf(), 0, 0))
		if not wood_aabbs.is_empty():
			Woodland.place(self, wood_aabbs)
		GroundClutter.place(self)
		Waterside.place(self)

	## A fen's bogs grow reed: common reed taller than a man in great beds
	## that sway as one, sedge tussocks round their edges, and here and there a
	## pool of black water open among them. (Their own draws: the rest grows as
	## it did. None outside a fen: the wear map has no bog there.)
	func _bog_reeds(origin: Vector3, count: int) -> void:
		if wear.size() != MapDims.N * MapDims.N * 4:
			return
		var bog_rng := RandomNumberGenerator.new()
		bog_rng.seed = hash(cell) + seed + 9137
		for i in int(count * 1.2):
			var p := origin + Vector3(bog_rng.randf() * CHUNK, 0, bog_rng.randf() * CHUNK)
			var sr := bog_rng.randf_range(0.8, 1.35)
			var tall_v := bog_rng.randf_range(0.85, 1.4)
			var yaw := bog_rng.randf() * TAU
			var tone := bog_rng.randf()
			var fresh := bog_rng.randf()
			var keep := bog_rng.randf()
			var deep := boggy(p)
			if deep < 0.12 or is_blocked(p):
				continue
			# (the pools the ground shader opens in a bog: its bog_pool())
			if deep > 0.5 and Grass.bog_pool(detail, p) > 0.0:
				continue
			var bed := noise.get_noise_2d(p.x * 0.45 - 210.0, p.z * 0.45 + 160.0)
			if deep < 0.45:
				# (the soggy fringe: sedge, knee high, thinning out to the turf)
				if keep > deep * 1.6:
					continue
				sr *= 0.6
				tall_v *= lerpf(0.4, 0.75, deep / 0.45)
			elif keep > 0.55 + 0.45 * smoothstep(-0.3, 0.2, bed):
				continue
			else:
				# (reed: from shoulder high to well over a man's head in the thick of a bed)
				tall_v *= lerpf(1.0, 1.55, smoothstep(0.45, 0.9, deep)) * lerpf(0.85, 1.15, smoothstep(-0.3, 0.4, bed))
			var dead := noise.get_noise_2d(p.x * 1.1 + 300.0, p.z * 1.1 - 60.0)
			var green := clampf(0.45 + dead * 1.4 + (fresh - 0.5) * 0.6, 0.05, 1.0)
			reed_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sr, sr * tall_v, sr)), p))
			reed_cd.append(Color(1.0, tone, green, 0.0))

	func _near_bare(p: Vector3, r: float) -> bool:
		for d: Vector3 in [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
			if is_blocked(p + d):
				return true
		return false


## The meshes for a chunk the worker has placed, if it's still wanted.
func _finish(job: ChunkJob) -> void:
	var c := job.cell
	if job.generation != _generation or _built.has(c):
		return
	_in_flight.erase(c)
	if absi(c.x - _center.x) > REACH + 2 or absi(c.y - _center.y) > REACH + 2:
		return  # (the camera has gone on: queued again if it comes back)
	_built[c] = _nodes_for(job)
	built_total += 1
	_free_stale(c)


func _free_stale(c: Vector2i) -> void:
	if not _stale.has(c):
		return
	for node: Node in _stale[c]:
		node.hide()
		node.queue_free()
	_stale.erase(c)


func _free_stale_all() -> void:
	for c: Vector2i in _stale.keys():
		_free_stale(c)


## A chunk placed and built at once, on the main thread (the tests).
func _build_chunk(c: Vector2i) -> void:
	var job := _job_for(c)
	job.run()
	_built[c] = _nodes_for(job)


func _nodes_for(job: ChunkJob) -> Array:
	var nodes := []
	_stones.erase(job.cell)
	if not job.xf.is_empty():
		var reach := GRASS_REACH_HIGH if level == 2 else GRASS_REACH
		mat.set_shader_parameter("grass_reach", reach)
		nodes.append(_tufts(job, reach))
	if not job.reed_xf.is_empty():
		nodes.append(_shrinking(_mm(reed, reed_mat, job.reed_xf, job.reed_cd, REED_REACH, &"Reeds"), REED_REACH))
	if not job.bush_xf.is_empty():
		var bn := _mm(bush, bush_mat, job.bush_xf, job.bush_cd, 170.0, &"Bushes")
		bn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		nodes.append(bn)
	if not job.stone_xf.is_empty():
		var sx := []
		var sc := []
		for pose: Transform3D in job.stone_xf:
			pose.origin.y += atmo.world.ground_y(Vector3(pose.origin.x, 0, pose.origin.z))
			sx.append(pose)
			sc.append(job.stone_cd[sx.size() - 1])
		var sn := _mm(stone, stone_mat, sx, sc, 140.0, &"Stones")
		nodes.append(sn)
		_stones[job.cell] = sn
	if woodland and not job.wood_xf.is_empty():
		woodland.add_nodes(self, job, nodes)
	if clutter:
		clutter.add_nodes(self, job, nodes)
	if waterside:
		waterside.add_nodes(self, job, nodes)
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera and _stones.has(job.cell):
		_shade_stones(job.cell, _stones[job.cell], camera.global_position)
	return nodes


## A patch's tufts: into the field's store, or drawn as a patch.
func _tufts(job: ChunkJob, reach: float) -> Node3D:
	if gpu_field != null:
		var data := instance_buffer(job.xf, job.cd)
		var bounds := AABB()
		for i in job.xf.size():
			var at: Vector3 = job.xf[i].origin
			at.y = atmo.world.terrain.deform_at(at)
			data[i * 16 + 7] = at.y
			bounds = AABB(at, Vector3.ZERO) if i == 0 else bounds.expand(at)
		var patch: Node3D = gpu_field.call(&"add", data, bounds.grow(3.0), reach)
		if patch != null:
			return patch
	return _shrinking(_mm(clump, mat, job.xf, job.cd, reach, &"Blades"), reach)


## A patch's stones cast a shadow only near the camera (STONE_SHADOW_RANGE).
## Each chunk's stones are kept to hand (`_stones`) and told only when the
## camera has crossed that line. Looking through every node of every chunk
## four times a second, and telling the renderer each time, came to about a
## tenth of a millisecond a frame, in lumps of one to two milliseconds.
func _shade_stones(key: Vector2i, node: GeometryInstance3D, eye: Vector3) -> void:
	var middle := Vector3((key.x + 0.5) * CHUNK, eye.y, (key.y + 0.5) * CHUNK)
	var near := eye.distance_to(middle) - CHUNK * 0.71 < STONE_SHADOW_RANGE  # (its nearest corner)
	var want := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node.cast_shadow != want:
		node.cast_shadow = want


func _shade_all_stones(eye: Vector3) -> void:
	for key: Vector2i in _stones:
		_shade_stones(key, _stones[key], eye)


const WET_CELLS := 5  # moisture lattice points across a chunk (8 m apart)


static func _wet_at(wet: PackedFloat32Array, u: float, v: float) -> float:
	var x := clampf(u, 0.0, 1.0) * (WET_CELLS - 1)
	var z := clampf(v, 0.0, 1.0) * (WET_CELLS - 1)
	var x0 := mini(int(x), WET_CELLS - 2)
	var z0 := mini(int(z), WET_CELLS - 2)
	var i := z0 * WET_CELLS + x0
	return lerpf(lerpf(wet[i], wet[i + 1], x - x0), lerpf(wet[i + WET_CELLS], wet[i + WET_CELLS + 1], x - x0), z - z0)


## A patch's instances (transforms `xf`, custom data `cd`) as a MultiMesh
## buffer (TRANSFORM_3D with custom data: twelve floats of transform by
## rows, then four of custom data, each instance), to hand over at once.
static func instance_buffer(xf: Array, cd: Array) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(xf.size() * 16)
	for i in xf.size():
		var t: Transform3D = xf[i]
		var b := t.basis
		var c: Color = cd[i]
		var k := i * 16
		buf[k] = b.x.x
		buf[k + 1] = b.y.x
		buf[k + 2] = b.z.x
		buf[k + 3] = t.origin.x
		buf[k + 4] = b.x.y
		buf[k + 5] = b.y.y
		buf[k + 6] = b.z.y
		buf[k + 7] = t.origin.y
		buf[k + 8] = b.x.z
		buf[k + 9] = b.y.z
		buf[k + 10] = b.z.z
		buf[k + 11] = t.origin.z
		buf[k + 12] = c.r
		buf[k + 13] = c.g
		buf[k + 14] = c.b
		buf[k + 15] = c.a
	return buf


## (measuring, FL_GRASS_FADE=0: patches come and go at their reach at once,
## with no stretch of fading in between)
static var RANGE_FADE := OS.get_environment("FL_GRASS_FADE") != "0"


## (`label`: the node's name, so a draw census can tell blades from bushes)
func _mm(mesh: Mesh, m: Material, xf: Array, cd: Array, vis: float, label := &"") -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	var deform_bounds := m is ShaderMaterial and is_instance_valid(atmo) and is_instance_valid(atmo.world.terrain)
	var low := INF
	var high := -INF
	# (the bounds worked out here: asking the multimesh for them waits for the
	# renderer, a stall for every patch with the renderer on its own thread)
	var piece := mm.mesh.get_aabb() if mm.mesh else AABB()
	var bounds := AABB()
	# (all the patch's instances handed over in one buffer: an instance at a
	# time was a command each for the render thread, thousands a patch and a
	# dozen patches when the camera moves on, 50-60 ms frames on the MacBook)
	var buf := instance_buffer(xf, cd)
	for i in xf.size():
		if deform_bounds:
			var height: float = atmo.world.terrain.deform_at(xf[i].origin)
			low = minf(low, height)
			high = maxf(high, height)
			bounds = xf[i] * piece if i == 0 else bounds.merge(xf[i] * piece)
	if deform_bounds:
		# Local height bounds preserve distance fading even beside much taller mountains.
		bounds.position.y += low - 5.0
		bounds.size.y += high - low + 10.0
		mm.custom_aabb = bounds
	if not xf.is_empty():
		mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (blades and ferns are far finer than the cubes of the distance-field
	# light, and it drew every one of them again, in full, in the one frame it
	# moved on with the camera: 10-15 ms on the MacBook, with the same light)
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visibility_range_end = vis
	mi.visibility_range_end_margin = 12.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if RANGE_FADE else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if label != &"":
		mi.name = label
	add_child(mi, label != &"")  # (readable names: Blades2, not @MultiMeshInstance3D@123)
	return mi


## A patch of grass or reeds whose blades shrink away by themselves (the
## shader's `grass_reach`): drawn while any of it is still within the reach, so no
## patch is cut off or faded out whole with blades still standing in it.
static func _shrinking(mi: MultiMeshInstance3D, reach: float) -> MultiMeshInstance3D:
	mi.visibility_range_end = reach + CHUNK * 0.75
	mi.visibility_range_end_margin = 4.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	return mi


func _make_clump() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# Blades are drawn a little broader and taller than real grass: seen from a
	# commander's height a true 5 mm blade is thinner than a pixel, and the meadow
	# reads as bare ground (as it did after the woodland scans, PR #232).
	for blade in 30:
		var angle := rng.randf() * TAU
		var radius := sqrt(rng.randf()) * 0.32
		var base := Vector3(cos(angle) * radius, 0, sin(angle) * radius)
		var yaw := rng.randf() * TAU
		var side := Vector3(cos(yaw), 0, sin(yaw)) * rng.randf_range(0.008, 0.016)
		var lean := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.06, 0.22)
		var height := rng.randf_range(0.18, 0.55)
		var middle := base + lean * 0.25 + Vector3(0, height * 0.5, 0)
		var points := [base - side, base + side, middle - side * 0.65, middle + side * 0.65, base + lean + Vector3(0, height, 0)]
		var heights := [0.0, 0.0, 0.5, 0.5, 1.0]
		for index: int in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5, heights[index]))
			# (how far each corner stands out from the blade's middle: under the
			# eye the shader draws it in to a real blade's width)
			var off: Vector3 = [-side, side, side * -0.65, side * 0.65, Vector3.ZERO][index]
			st.set_uv2(Vector2(off.x, off.z))
			st.add_vertex(points[index])
	# (each blade's corners shared by its triangles: 150 vertices for the
	# graphics card to place, not 270, a clump a square metre for 100 m round)
	st.index()
	return st.commit()


## The clump's blades for the field: `keep` of them, each with `sides` steps
## up it, bending over towards its tip, rounded across to take the light.
## UV.x is the blade's place in the order they're drawn in by (GrassField.KEEP),
## a half at most.
func blades(keep: float, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for blade in 30:
		var angle := rng.randf() * TAU
		var radius := sqrt(rng.randf()) * 0.4
		var base := Vector3(cos(angle) * radius, 0, sin(angle) * radius)
		var yaw := rng.randf() * TAU
		var side := Vector3(cos(yaw), 0, sin(yaw)) * rng.randf_range(0.008, 0.016)
		var over := Vector3(-sin(yaw), 0, cos(yaw)) * rng.randf_range(0.05, 0.24) * (1.0 if rng.randf() < 0.5 else -1.0)
		var height := rng.randf_range(0.18, 0.55)
		if blade >= int(30 * keep):
			continue
		# (a curve: straight up out of the ground, over at the tip)
		var knee := base + over * 0.1 + Vector3(0, height * 0.72, 0)
		var tip := base + over + Vector3(0, height, 0)
		var wide := 1.15 if sides == 1 else 1.0
		var facing := over.normalized()
		var at := func(i: int, edge: float) -> void:
			var t := float(i) / sides
			var mid := base.lerp(knee, t).lerp(knee.lerp(tip, t), t)
			var off := side * edge * wide * (1.0 - t * t)
			st.set_normal((Vector3.UP * 0.8 + facing * lerpf(0.25, 0.7, t) + side.normalized() * edge * 0.55).normalized())
			st.set_uv(Vector2(blade / 60.0, mid.y / height))
			st.set_uv2(Vector2(off.x, off.z))
			st.add_vertex(mid + off)
		for i in sides:
			at.call(i, -1.0)
			at.call(i, 1.0)
			if i == sides - 1:
				at.call(sides, 0.0)
				continue
			at.call(i + 1, -1.0)
			at.call(i, 1.0)
			at.call(i + 1, 1.0)
			at.call(i + 1, -1.0)
	st.index()
	return st.commit()


## A stand of reeds: stiff stems as tall as a man's chest, each with a leaf or
## two bent over, drawn with the grass's shader (broader than life, as its
## blades are, to show from a commander's height).
func _make_reed() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9917
	for blade in 34:
		var angle := rng.randf() * TAU
		var radius := sqrt(rng.randf()) * 0.55
		var base := Vector3(cos(angle) * radius, -0.25, sin(angle) * radius)
		var yaw := rng.randf() * TAU
		var side := Vector3(cos(yaw), 0, sin(yaw)) * rng.randf_range(0.011, 0.024)
		var bent := blade % 3 == 0  # a leaf arching over, among the upright stems
		var lean := Vector3(cos(angle), 0, sin(angle)) * (rng.randf_range(0.3, 0.6) if bent else rng.randf_range(0.04, 0.26))
		var height := rng.randf_range(0.5, 0.9) if bent else rng.randf_range(0.75, 1.65)
		var middle := base + lean * 0.2 + Vector3(0, (height + 0.25) * 0.55, 0)
		var top := base + lean + Vector3(0, height + 0.25, 0)
		var headed := not bent and blade % 5 == 1
		# (a stem that bears a head runs on through it, thinning to a spike above)
		var tip := top + (top - middle) * 0.35 if headed else top
		var points := [base - side, base + side, middle - side * 0.8, middle + side * 0.8, tip]
		var heights := [0.0, 0.0, 0.5, 0.5, 1.0]
		# (UV2: how far each corner stands out from the stem's middle, which the
		# shader draws in to a real reed's width under the eye)
		var edges := [-side, side, side * -0.8, side * 0.8, Vector3.ZERO]
		for index: int in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
			var off: Vector3 = edges[index]
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5, heights[index]))
			st.set_uv2(Vector2(off.x, off.z))
			st.add_vertex(points[index])
		if headed:
			# a seed head on the tallest stems: the reed's brown plume, the
			# bulrush's dark club (UV.x 1 tells the shader it's no leaf)
			var wide := side.normalized() * rng.randf_range(0.012, 0.019)
			var long := Vector3(0, rng.randf_range(0.07, 0.12), 0)
			for cross: Vector3 in [wide, Vector3(-wide.z, 0, wide.x)]:
				var quad := [top - cross - long, top + cross - long, top + cross * 0.6, top - cross * 0.6]
				var wide_at := [-cross, cross, cross * 0.6, cross * -0.6]
				for index: int in [0, 1, 2, 0, 2, 3]:
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(1.0, 0.9))  # (as far as its stem bends there)
					var off: Vector3 = wide_at[index]
					st.set_uv2(Vector2(off.x, off.z) * 0.6)
					st.add_vertex(quad[index])
	st.index()  # (as the grass clump)
	return st.commit()


## A meadow shrub: a dense ball of leaf cards. (The scanned woodland shrub is
## an open spray of twigs, lovely underfoot but invisible at battle range, so
## it stays in the woods' understory.)
func _make_bush() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 55127
	# A real shrub is a few clumps of shoots, not a ball: lobes of leaves of
	# their own sizes round an off-centre heart, so the one mesh, turned and
	# stretched bush by bush, never shows the same outline twice.
	var lobes: Array[Vector4] = [Vector4(0, 0.6, 0, 0.55)]
	for i in 4:
		var la := rng.randf() * TAU
		var lr := rng.randf_range(0.3, 0.48)
		lobes.append(Vector4(cos(la) * rng.randf_range(0.3, 0.55), rng.randf_range(0.35, 0.9), sin(la) * rng.randf_range(0.3, 0.55), lr))
	for i in 130:
		var lobe: Vector4 = lobes[0] if i < 46 else lobes[1 + (i % 4)]
		var angle := rng.randf() * TAU
		var dir := Vector3(cos(angle), rng.randf_range(-0.7, 1.0), sin(angle)).normalized()
		var center := Vector3(lobe.x, lobe.y - 0.65, lobe.z) + dir * lobe.w * sqrt(rng.randf())
		center.y = maxf(center.y, -0.6)
		var away := Vector3(center.x, 0, center.z)
		if away.length() < 0.05:
			away = Vector3(cos(angle), 0, sin(angle))
		away = away.normalized()
		var along := Vector3(away.x * 0.6, rng.randf_range(0.4, 0.9), away.z * 0.6).normalized()
		var side := Vector3(-away.z, 0, away.x).rotated(along, rng.randf_range(-0.7, 0.7))
		var width := rng.randf_range(0.08, 0.15)
		var length := rng.randf_range(0.15, 0.25)
		var normal := side.cross(along).normalized()
		var points := [center - side * width - along * length, center + side * width - along * length,
			center + side * width + along * length, center - side * width + along * length]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for j: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(normal)
			st.set_uv(uv[j])
			st.add_vertex(points[j])
	st.index()  # (as the grass clump: four corners a leaf, not six)
	return st.commit()


func _make_stone() -> ArrayMesh:
	# Retain the baked distance LODs; rebuilding surface arrays discards them.
	return preload("res://assets/foliage/woodland/rock_moss_set_01-2.res")


## FL_GRASS_COST=flat,notex,noprobes (and noback, noao, norecv: no light
## through the blades, no AO, no shadows on them; unshaded: no lighting at
## all; novert: none of the vertex work but the fade at the reach; nocloud:
## no cloud or smoke shade read; nowind: no sway; fat: eight more
## numbers handed from each corner to the pixels): parts of the blades' shader left out,
## to price them (flat: one colour, none of the pixel work; notex: no scar,
## trench or ground-height reads per corner; noprobes: no light probes).
static var _cost_parts := PackedStringArray(OS.get_environment("FL_GRASS_COST").split(",", false))


## Whether the blades read the light probes off GrassLight's maps (not in the
## browser, where the probes are off; FL_NO_GRASS_LIGHT: per corner, to compare).
static func _light_map() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility" and not OS.has_environment("FL_NO_GRASS_LIGHT")


static func _cost_defines() -> String:
	var out := ""
	for part in _cost_parts:
		out += "#define COST_%s\n" % part.to_upper()
	return out


const GRASS_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#ifdef COST_NORECV
render_mode shadows_disabled;
#endif
#ifdef COST_UNSHADED
render_mode unshaded;
#endif

uniform vec3 base_col : source_color = vec3(0.14, 0.19, 0.07);
uniform vec3 mid_col : source_color = vec3(0.24, 0.32, 0.14);
uniform vec3 tip_col : source_color = vec3(0.38, 0.45, 0.23);
uniform vec3 dry_col : source_color = vec3(0.55, 0.49, 0.3);
uniform vec3 head_col : source_color = vec3(0.3, 0.2, 0.12);  // (a reed's seed head)
uniform float wind = 0.11;
uniform float thin_from = 1.2;  // a blade is drawn at its real width nearer than this (m)
uniform float thin_to = 4.0;  // and as broad as it's modelled, to show from a height, past this
uniform float grass_reach = 75.0;  // where the last blades stand (Grass.GRASS_REACH)
uniform sampler2DArray scar : filter_linear, repeat_disable;
uniform sampler2D drift_tex : hint_default_black, filter_linear, repeat_disable;  // (SnowDrift)
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;
#include "res://scripts/game/structures/trench_vegetation.gdshaderinc"
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
global uniform float snow_cover;  // how deep the snow weather lies (Atmosphere._snow_tick)
global uniform float rain_wet;  // how soaked everything out in the weather is (Atmosphere)
// TERRAIN_TEXTURE_HELPER
// CLOUD_SHADOW
""" + SnowLie.GLSL + WetLights.GLSL + """
// (the blade's own numbers go to the pixels packed four to a varying: one
// float apiece took 32 of them with the engine's own, and Metal allows 31)
#ifdef GRASS_PACKED
// What's the same for every corner of a tuft goes to the pixels as halves,
// two to a word, and taken once from its first corner (flat): each number a
// corner hands on costs the MacBook about 0.05 ms a frame close to the ground
// (its tile GPU writes them all out), and a tuft has 150 corners. Only the
// height up the blade, and whether it's a seed head, change along it.
varying vec2 blade_hv;  // h, head
varying flat uvec4 grass_a;  // rnd (whole), g wet, beaten burnt, soiled drifted
varying flat uvec4 grass_b;  // thawed edge, cloud k, e.x e.y, e.z t.x
varying flat uint grass_c;  // t.y t.z
#else
varying vec4 blade_v;  // h (up the blade), head (a reed's seed head), g, rnd
varying vec4 ground_v;  // wet, beaten (round a helipad, how hard its downwash has dried and flattened it, Grass.wash_at), burnt, soiled (earth a shell threw over it, BattleScars)
varying vec3 snow_v;  // drifted ((snow) lying deep 1, thin where the wind or the sun has thinned it 0, SnowLie), thawed ((snow) melted off by a fire or an engine, SnowMelt); and edge (how near the grass's reach: 1 at its last blades)
#ifdef CLOUD_PATTERN
varying float cloud_v;  // the sunlight the clouds let through at the blade
#endif
#endif

#ifdef COST_FAT
varying vec4 fat_a;  // (eight more numbers a corner, to price what each costs)
varying vec4 fat_b;
#endif
// over how many metres it shrinks away at its reach, how far apart one tuft
// does it from the next, and how far a tuft is laid over (Turf's is a hand high)
#ifdef TURF
#define BAND 5.0
#define JITTER 3.0
#define NEARER 5.0
#define LAID 0.05
#else
#define BAND 30.0
#define JITTER 12.0
#define LAID 0.35
#endif
#define PROBE_V_SKIP gone
#ifndef PROBE_AT_CORNER
#define PROBE_V_AT o
#endif
void vertex() {
#ifdef GRASS_PACKED
	vec4 blade_v;
	vec4 ground_v;
	vec3 snow_v;
	float cloud_v = 1.0;
	float probe_v_k = 1.0;
	vec3 probe_v_e = vec3(0.0);
	vec3 probe_v_t = vec3(1.0);
#endif
	float h = UV.y;
#ifdef FIELD
	// (each blade its own shade of the tuft's colour)
	float head = fract(UV.x * 97.3 + INSTANCE_CUSTOM.g * 7.0);
	int laid = int(INSTANCE_CUSTOM.a);
#else
	float head = step(0.75, UV.x);
#endif
	float rnd = INSTANCE_CUSTOM.g;
	blade_v = vec4(h, head, INSTANCE_CUSTOM.r, rnd);
	vec3 o = MODEL_MATRIX[3].xyz;
	// towards the edge of its reach the grass shrinks into the ground, each
	// tuft at its own distance (30 m, Grass.REACH_BAND): no line where it stops.
	// A tuft shrunk away altogether is drawn as nothing and skips the rest
	// (its texture reads and its light probes): the tufts between the reach
	// and the end of their patch's range, drawn but no longer standing
	float far = distance(o, CAMERA_POSITION_WORLD) + (fract(rnd * 13.71) - 0.5) * JITTER;
	float reach = grass_reach;
#ifdef TURF
	// (half of the tufts grow only close round him, Turf.NEAR)
	float near_only = step(1.5, INSTANCE_CUSTOM.a);
	reach -= near_only * NEARER;
#endif
	bool gone = far >= reach - JITTER * 0.5;
#ifdef COST_NOVERT
	VERTEX *= gone ? 0.0 : 1.0;
	ground_v = vec4(0.0);
	snow_v = vec3(0.0);
#ifdef CLOUD_PATTERN
	cloud_v = 1.0;
#endif
#else
	if (gone) {
		VERTEX = vec3(0.0);
		ground_v = vec4(0.0);
		snow_v = vec3(0.0);
#ifdef CLOUD_PATTERN
		cloud_v = 1.0;
#endif
	} else {
#ifdef CLOUD_PATTERN
#ifdef COST_NOCLOUD
		cloud_v = 1.0;
#else
		cloud_v = cloud_sun(o);
#endif
#endif
		// (a blade is broader than life to show from a commander's height, and a
		// reed more so: close by it would be a lath, so there it's drawn in)
		// (never much thinner than a pixel, though: it broke into dots)
		float eye_far = distance(o, CAMERA_POSITION_WORLD);
		float pixels = min(1.3 * eye_far / max(abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y, 1.0), 0.01);
#ifdef TURF
		// (turf is as fine as life: further off each blade is turned and its foot
		// broadened to about that on the screen, still to a point: with blunt
		// tips it looked like cut straw)
		pixels *= 0.6;
		vec2 way = normalize(o.xz - CAMERA_POSITION_WORLD.xz + vec2(1e-4));
		vec3 across = vec3(-way.y, 0.0, way.x);
		float shown = dot(mat3(MODEL_MATRIX) * vec3(UV2.x, 0.0, UV2.y), across);
		vec3 broader = across * sign(shown) * max(pixels - abs(shown), 0.0);
		VERTEX.x += dot(MODEL_MATRIX[0].xyz, broader) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
		VERTEX.z += dot(MODEL_MATRIX[2].xyz, broader) / dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz);
#else
		VERTEX.xz -= UV2 * clamp(1.0 - pixels / max(length(UV2), 1e-4), 0.0, 0.5) * (1.0 - smoothstep(thin_from, thin_to, eye_far));
#endif
#ifdef FIELD
		// Further off fewer blades stand, each broader by as much as the others
		// left: one by one they draw in, before the tuft goes over to the mesh
		// that hasn't got them
		float keep = mix(1.0, KEEP, smoothstep(KEEP_FROM, KEEP_TO, eye_far));
		float stand = clamp((keep - UV.x * 2.0) / 0.08 + 1.0, 0.0, 1.0);
		VERTEX.xz += UV2 * (stand / keep - 1.0);
#endif
		// shell holes and blast scars flatten and scorch the grass
		vec2 at = (o.xz + __MAP_HALF__) / __MAP_SIZE__;
		// what the ground under the clump says: its scars, whether a trench has
		// cut it, its height as shells have dug it. The same for every corner of
		// the clump, so read off the map GrassLight draws round the camera (one
		// read, not seven) where it reaches
#ifdef COST_NOTEX
		vec4 marks = vec4(0.0);
		float here = 0.0;
		float trenched = 0.0;
#else
		vec4 marks;
		float here;
		float trenched;
#ifdef GRASS_GROUND_MAP
		vec2 gg = (o.xz - grass_light_rect.xy) / max(grass_light_rect.z, 1.0);
		if (grass_light_rect.w > 0.5 && all(greaterThan(gg, vec2(0.002))) && all(lessThan(gg, vec2(0.998)))) {
			vec4 gc = textureLod(grass_light_c, gg, 0.0);
			marks = vec4(gc.rgb, 0.0);
			here = gc.a;
			trenched = textureLod(grass_light_b, gg, 0.0).b;
		} else
#endif
		{
			marks = terrain_texel(scar, at);
			here = terrain_height(deform_tex, at);
			trenched = trench_disturbed(trench_mask, at, 0.85 / __MAP_SIZE__);
		}
#endif
		float burnt = marks.r;
		float thawed = marks.g;
		// where shelling has turned the ground over the turf is blown away and
		// buried under the earth thrown out; at the edge of it a tussock still
		// stands here and there, its blades caked with soil
		VERTEX *= 1.0 - smoothstep(0.32, 0.72, marks.b + (rnd - 0.5) * 0.55);
		VERTEX *= 1.0 - smoothstep(reach - BAND, reach - JITTER * 0.5, far);
#ifdef TURF
		float edge = 0.55 * smoothstep(1.2, grass_reach - 2.0, eye_far);
#else
		float edge = smoothstep(grass_reach - 60.0, grass_reach - 6.0, far);
#endif
		// nothing grows in a trench
		if (trenched > 0.1) {
			VERTEX *= 0.0;
		}
		VERTEX.y *= 1.0 - burnt * 0.85;
		VERTEX.xz *= 1.0 + burnt * 0.4;
		// snow buries the blades and weighs the rest down: all but buried where
		// it lies deep, standing out of it in clumps where it's thin (by the
		// ground's own rule, SnowLie, so they stand where the ground shows)
		float drifted = 0.0;
		if (snow_cover > 0.0) {
			float sp = 10.0 / __MAP_SIZE__;
			vec4 around = vec4(terrain_height(deform_tex, at + vec2(sp, 0.0)), terrain_height(deform_tex, at - vec2(sp, 0.0)),
				terrain_height(deform_tex, at + vec2(0.0, sp)), terrain_height(deform_tex, at - vec2(0.0, sp)));
			drifted = smoothstep(0.2, 1.0, snow_lie(o.xz, here, around, 10.0, snow_sun()));
			// (and where a fire or an engine has thawed it, the grass stands up again;
			// heaped against a wall or a hedge, SnowDrift, it's buried altogether)
			float banked = smoothstep(0.08, 0.4, texture(drift_tex, at).r) * (1.0 - burnt);
			// (what stands out of it is bowed by the weight it carried: lower still)
			float bury = clamp(drifted + (rnd - 0.5) * 0.25, 0.05, 0.97) * 0.75 + 0.25;
			VERTEX.y *= 1.0 - snow_cover * (1.0 - thawed) * mix(bury, 1.0, banked);
		}
		// stand on the ground as it is now (shell holes, rims)
#ifdef FIELD
		VERTEX.y += (here - o.y) / max(0.05, length(MODEL_MATRIX[1].xyz));
#else
		VERTEX.y += here / max(0.05, length(MODEL_MATRIX[1].xyz));
#endif
		// each tuft laid over its own way and as far as it was (trodden, rained
		// on, grown towards the light), so the one clump never stands twice alike
#ifdef FIELD
		// (with the clump it grows in, GrassField, and the wind going over the
		// field in waves: both the same way across the ground for every tuft)
		float way = float(laid & 63) / 64.0 * TAU;
		vec2 over = vec2(cos(way), sin(way)) * float(laid >> 6) / 15.0 * 0.3;
		over += vec2(cos(rnd * 43.7), sin(rnd * 43.7)) * fract(rnd * 7.31) * 0.14;
		vec2 along = vec2(0.924, 0.382);
		float front = dot(o.xz, along);
		float across = dot(o.xz, vec2(-along.y, along.x));
		float gust = 0.5 + 0.5 * sin(TIME * 1.1 - front * 0.16 + 1.3 * sin(across * 0.07 + TIME * 0.13));
		over += along * wind * ((0.35 + 1.5 * gust * gust) + (0.25 + 0.5 * gust) * sin(TIME * 4.1 - front * 0.9 + rnd * 5.0));
		vec2 bend = vec2(dot(MODEL_MATRIX[0].xz, over), dot(MODEL_MATRIX[2].xz, over)) / max(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), 0.01);
		VERTEX.xz += bend * h * h;
		VERTEX.y *= 1.0 - 0.45 * min(dot(over, over), 0.6) * h;
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.3) + vec3(bend.x, 0.0, bend.y) * h * 0.5);
		ground_v = vec4(INSTANCE_CUSTOM.b, fract(INSTANCE_CUSTOM.a), burnt, marks.b);
#else
		float lay = rnd * 43.7;
		VERTEX.xz += vec2(cos(lay), sin(lay)) * fract(rnd * 7.31) * LAID * h * h;
		float t = TIME * 1.7 + o.x * 0.21 + o.z * 0.13;
		float gust = 0.6 + 0.4 * sin(TIME * 0.35 + o.x * 0.02 + o.z * 0.015);
		float sway = (sin(t) + 0.45 * sin(t * 2.7 + 1.3)) * wind * gust * h * h;
#ifndef COST_NOWIND
		VERTEX.x += sway;
		VERTEX.z += sway * 0.5;
#endif
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
		ground_v = vec4(INSTANCE_CUSTOM.b, INSTANCE_CUSTOM.a, burnt, marks.b);
#endif
#ifdef TURF
		ground_v.y -= near_only * 2.0;
#endif
		snow_v = vec3(drifted, thawed, edge);
	}
#endif
#ifdef COST_FAT
	fat_a = vec4(o.x, o.z, rnd, h) * 1e-7;
	fat_b = vec4(VERTEX, INSTANCE_CUSTOM.r) * 1e-7;
#endif
	// PROBE_V_HERE
#ifdef GRASS_PACKED
	blade_hv = blade_v.xy;
	grass_a = uvec4(floatBitsToUint(rnd), packHalf2x16(vec2(blade_v.z, ground_v.x)), packHalf2x16(ground_v.yz), packHalf2x16(vec2(ground_v.w, snow_v.x)));
	grass_b = uvec4(packHalf2x16(snow_v.yz), packHalf2x16(vec2(cloud_v, probe_v_k)), packHalf2x16(probe_v_e.xy), packHalf2x16(vec2(probe_v_e.z, probe_v_t.x)));
	grass_c = packHalf2x16(probe_v_t.yz);
#endif
}

void fragment() {
#ifdef GRASS_PACKED
	vec2 pk_gw = unpackHalf2x16(grass_a.y);
	vec2 pk_bb = unpackHalf2x16(grass_a.z);
	vec2 pk_sd = unpackHalf2x16(grass_a.w);
	vec2 pk_te = unpackHalf2x16(grass_b.x);
	vec2 pk_ck = unpackHalf2x16(grass_b.y);
	vec2 pk_e = unpackHalf2x16(grass_b.z);
	vec2 pk_et = unpackHalf2x16(grass_b.w);
	vec2 pk_t = unpackHalf2x16(grass_c);
	vec4 blade_v = vec4(blade_hv, pk_gw.x, uintBitsToFloat(grass_a.x));
	vec4 ground_v = vec4(pk_gw.y, pk_bb, pk_sd.x);
	vec3 snow_v = vec3(pk_sd.y, pk_te);
	float cloud_v = pk_ck.x;
	float probe_v_k = pk_ck.y;
	vec3 probe_v_e = vec3(pk_e, pk_et.x);
	vec3 probe_v_t = vec3(pk_et.y, pk_t);
#endif
#ifdef COST_FLAT
	ALBEDO = mid_col;
#else
	float h = blade_v.x;
#ifdef COST_FAT
	h += dot(fat_a + fat_b, vec4(1e-7));
#endif
	float head = blade_v.y;
	float g = blade_v.z;
	float rnd = blade_v.w;
	float wet = ground_v.x;
	float beaten = ground_v.y;
	float burnt = ground_v.z;
	float soiled = ground_v.w;
	float drifted = snow_v.x;
	float thawed = snow_v.y;
	// blades are lit as if they faced the sky from both sides: the engine flips
	// back faces' normals, which turned half of every blade black
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 col = mix(base_col, mid_col, smoothstep(0.0, 0.5, h));
	col = mix(col, tip_col, smoothstep(0.45, 1.0, h));
	// Tips cure to straw where the ground dries out, as the turf beneath them does.
	float cured = clamp((1.0 - wet) * 0.8 + (1.0 - g) * 0.4 + (rnd - 0.7) * 0.6 - 0.08, 0.0, 0.9);
	col = mix(col, dry_col, cured * smoothstep(0.2, 1.0, h));
#ifdef TURF
	// (and further off loses its light tips: blades about a pixel wide, light on
	// dark, sparkled as he walked, and stopped in a line where the turf does)
	col = mix(col, mix(base_col, mid_col, 0.6), min(snow_v.z * 1.5, 1.0) * smoothstep(0.2, 0.7, h));
#endif
#ifdef FIELD
	col *= 0.78 + 0.44 * head;
#else
	col = mix(col, head_col * (0.75 + 0.5 * rnd), head);
#endif
	// Round a helipad the downwash has dried it right down to straw, pale
	// as it's beaten flat, not just its tips.
	col = mix(col, dry_col * (1.0 + 0.2 * rnd), smoothstep(0.02, 0.3, beaten) * 0.85 * smoothstep(0.0, 0.4, h));
	col *= mix(1.0, 0.86, wet) * (0.85 + 0.3 * rnd);
	// scorched brown at the edge of a scar, burnt to black stubble where it burnt through
	vec3 scorched = mix(vec3(0.09, 0.075, 0.05), vec3(0.026, 0.024, 0.021), smoothstep(0.55, 1.0, burnt));
	col = mix(col, scorched, burnt * 0.9);
	// (spattered with the thrown earth, most of all low down)
	col = mix(col, vec3(0.085, 0.068, 0.048) * (0.8 + 0.4 * rnd), smoothstep(0.02, 0.4, soiled) * mix(0.85, 0.35, h));
	// Under snow the grass is winter straw, its foot buried white and only the
	// tips standing out of it, those dusted too.
	if (snow_cover > 0.0) {
		// (dead and bleached: pale straw, not a dark green)
		col = mix(col, dry_col * vec3(1.05, 1.0, 0.9), snow_cover * 0.88 * (1.0 - burnt));
		vec3 snow = vec3(0.8, 0.83, 0.88);
		col = mix(col, snow, snow_cover * mix(mix(0.55, 1.0, drifted), mix(0.2, 0.6, drifted), smoothstep(0.3, 0.85, h)) * (1.0 - burnt) * (1.0 - thawed));
		col *= 1.0 - thawed * snow_cover * 0.3;  // (wet with the melt)
	}
	// soaked blades go darker and deeper green, the water filling the
	// fine hairs and dust that scattered the light back pale
	col *= 1.0 - rain_wet * 0.3 * (1.0 - snow_cover);
	// Far off the meadow under the grass reads darker and duller than close by
	// (its scans' fine light and dark average out, the haze takes the yellow):
	// the last blades take on that tone, so where they end the green goes on.
	float edge = snow_v.z;
	col *= mix(vec3(1.0), vec3(0.62, 0.62, 0.86), edge);
	ALBEDO = col;
	// and the water beaded on them glints: a lamp or a pair of headlights
	// facing the eye throws a dim sheen across the wet verge (WetLights)
	if (rain_wet > 0.0) {
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		// (some blades hold a drop that catches it, most only a film)
		EMISSION += wet_light_sheen(wp, wn, CAMERA_POSITION_WORLD, rain_wet * (1.0 - snow_cover) * (1.0 - burnt)) * (0.3 + 2.4 * rnd * rnd * rnd);
	}
	ROUGHNESS = 0.85;
#ifndef COST_NOBACK
	BACKLIGHT = vec3(0.35, 0.4, 0.15) * h * (1.0 - burnt) * (1.0 - snow_cover * (1.0 - thawed) * 0.7) * (1.0 - 0.6 * edge);
#endif
#ifndef COST_NOAO
	AO = mix(0.78, 1.0, h);
	AO_LIGHT_AFFECT = 0.6;
#endif
	// CLOUD_FRAGMENT cloud_v
#endif
}
"""

static var BUSH_SHADER: String = preload("res://scripts/shaders/grass/bush_shader.gdshaderinc").code

## Scanned stones share the woodland geology and cloud lighting.
static var STONE_SHADER: String = preload("res://scripts/shaders/grass/stone_shader.gdshaderinc").code
