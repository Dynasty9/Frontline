class_name GroundCache
extends Node3D
## The ground's colour work, baked once rather than worked out for every pixel
## of every frame. On High it was the biggest single cost on the graphics card
## (about 9 ms a frame at 1728x1080 on an M4 Pro, 4 ms at 1440p on an RTX
## 3090), most of it for pixels whose ground hadn't changed since the frame
## before. What it works out (colour, ambient shade, normal, roughness and the
## wetness the lighting needs) is kept in rings round the camera, each twice
## the last one's spacing and reach: a clipmap, laid out by world position and
## wrapping round, so as the camera moves only the tiles it moves onto are
## baked again, a few a frame. The ground's shader reads the rings where they
## have it, and works it out as before where they don't: nearer than NEAR,
## past the last ring, along the water's edge, and wherever
## a tile hasn't been baked yet. What changes from frame to frame (the shade
## of men and vehicles standing there, the haze, the rain's rings, the wet
## lights) is never baked.
##
## A tile is baked by drawing the ground's own shader (GROUND_BAKE) from
## straight above, unlit, into a small viewport, a pass for each texture of
## the cache, and copying it in. Craters, scars, wear and the weather bake
## their tiles again (invalidate, invalidate_all).
##
## Forward+ only: Compatibility (the browser) works the ground out as before.
## FL_NO_GROUND_CACHE=1 turns it off, to compare.

## (measuring the layout: FL_GC_RINGS, FL_GC_SIZE, FL_GC_TILE, FL_GC_SPACING,
## FL_GC_NEAR; FL_GC_ONLY=1 draws nothing but the cache)
static var RINGS := _env_int("FL_GC_RINGS", 8)
## texels across a ring: at Cinematic 3072, a third more each way than the
## rest. A finer ring's square was narrower than a 16:10 view at the
## distances it serves, so the frame's sides were worked out live (8% of the
## ground, 1.7 ms of an M4 Pro's frame), wider screens more; the cache's
## video memory goes from 1 GB to 2.25 (set again in setup, for the preset)
static var SIZE := _env_int("FL_GC_SIZE", 2048)
static var TILE := _env_int("FL_GC_TILE", 256)  # texels across a tile baked at once
static var READY_TILES := SIZE / TILE  # tiles across a ring, as the shader's ready map has them
## (1 cm a texel for the nearest ring, so ground down to 10 m from the eye
## is sharp from the cache: at 2 cm and 20 m, a third of the ground in a close
## view was worked out live, 1.4 ms of an M4 Pro's frame at Cinematic. The
## coarsest ring still reaches past what a commander's height sees)
static var FIRST_SPACING := _env_float("FL_GC_SPACING", 0.01)  # m a texel, the nearest ring
static var NEAR := _env_float("FL_GC_NEAR", 10.0)  # m: nearer than this the ground is worked out every frame
static var ONLY := OS.has_environment("FL_GC_ONLY")
const PASSES := 4
## tiles baked a frame (FL_GC_TILES): each has viewports of its own, a pass
## each, on layers of their own (render layers 10 to 19: two at most)
static var TILES_A_FRAME := clampi(_env_int("FL_GC_TILES", 2), 1, 2)
## How far ahead of the camera each ring's middle is put, in parts of its
## reach (FL_GC_AHEAD). Behind the camera is ground nobody sees, and a ring
## round the camera reached too short ahead: a ring only serves pixels whose
## footprint is about its spacing, and those lie out to some 1.8 x its reach
## (a third of the view read from the cache, on the Mac; ahead, two thirds).
## the finest a ring may be for a pixel, in parts of its footprint's width
## (FL_GROUND_CACHE_FLOOR): the shader skips finer ones, and so does the bakery
static var FLOOR := clampf(_env_float("FL_GROUND_CACHE_FLOOR", 0.5), 0.2, 1.0)
static var AHEAD := clampf(_env_float("FL_GC_AHEAD", 0.9), 0.0, 0.95)
## re-baked as the camera moves (what fades with distance): once it has moved
## this part of the way to a tile, and only one such tile a frame
const STALE_PART := 0.2
## the ground's settings that only its lighting and haze read, which change
## as the day goes by: never a reason to bake again (nor the unit_shade_*
## arrays, which UnitShade fills in place as the men move)
const LIVE := ["ground_skip", "lod_eye", "lod_ranges", "sun_direction", "air_color", "terrain_air", "air_max", "air_inside", "air_glow", "sun_tint", "vertex_lit", "unit_shade_grid"]
const FORMAT := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT

static var enabled := not OS.has_environment("FL_NO_GROUND_CACHE")
## FL_DEBUG_GROUND_CACHE=1: now and then, how many tiles were baked and why
static var debug := OS.has_environment("FL_DEBUG_GROUND_CACHE")
var _stats := {"baked": 0, "all": 0, "rects": 0, "usec": 0}
var _stats_t := 0
var _last_vals := {}

var ground_mat: ShaderMaterial
var _rd: RenderingDevice
var _textures: Array[RID] = []  # one per pass: RINGS layers each
var _made: Array[RID] = []  # (as the render thread made them)
var _texture_res: Array[Texture2DArrayRD] = []
var _ready_img: Array[Image] = []
var _ready_tex: ImageTextureLayered
var _ready_dirty := false
## each ring's middle (in tiles) as baked, and which of its tiles hold what
## belongs there now: ring -> {Vector2i tile (world tile coords): where the
## camera was (x, z) as it was baked}
var _middle: Array[Vector2i] = []
var _baked: Array[Dictionary] = []
var _views: Array[SubViewport] = []
var _cams: Array[Camera3D] = []
var _bake_mats: Array[ShaderMaterial] = []
var _plane: MeshInstance3D
## the tile being baked: [ring, world tile, the camera (x, z)], drawn at the
## end of the frame it's picked, copied in at the start of the next (on the
## render thread, before that frame's drawing)
var _drawing: Array = []
var _full_at := Vector2.INF  # where the camera was when every tile was found baked (step looks again once it moves, or a tile goes)
var _ahead := Vector2.ZERO  # the way the camera looks, over the ground (step)
## what the camera sees (step): tiles outside it aren't baked, and the ground's
## height there, roughly (the tiles are tested as boxes SEEN_SPAN above and below)
var _frustum: Array[Plane] = []
var _ground_y := 0.0
var _full_look := Vector2.INF  # (_ahead when _full_at was set)
## (and the view's sides then: a window widened, or the field of view changed,
## with the camera where it was, sees tiles it didn't. The window opens at
## its full width after the first look round: a battle watched from where it
## loaded never baked the ground towards the frame's sides, 8% of a 16:10
## frame worked out live every frame, 1.8 ms of an M4 Pro's at Cinematic)
var _full_view: Array[Plane] = []
static var SEEN_SPAN := _env_float("FL_GC_SEEN_SPAN", 40.0)
## (measuring, FL_GC_FINEST: the finest ring baked, in parts of the footprint
## level ground has at the camera's height. A slope faced is seen finer than
## that across the map, and asks for finer rings)
static var FINEST := _env_float("FL_GC_FINEST", 1.0)
## a pixel's angle (radians, step): rings finer than half the narrowest
## footprint the camera can get (at NEAR, or its height) aren't baked: the
## shader never reads them
var _pixel_angle := 0.0
var _still := 0
var _last_eye := Vector3.INF
var _last_look := Vector3.ZERO
## frames the camera holds still before the ring for sloped ground is baked
const STILL_FRAMES := 30
var _eye_height := 0.0
var _frame := 0
## stale tiles re-baked on one frame in this many: moving, there's always one
const STALE_EVERY := 4
var _pending := {}  # Vector3i(ring, tile x, tile z): drawn, not copied in yet (the next pick passes them by)
var _param_key := 0
var _param_names: Array[String] = []
var _hash_t := 0
## (Atmosphere's snow_cover: a global the bake reads, never read back from the server)
var snow := 0.0


static func _env_int(nm: String, def: int) -> int:
	return OS.get_environment(nm).to_int() if OS.has_environment(nm) else def


static func _env_float(nm: String, def: float) -> float:
	return OS.get_environment(nm).to_float() if OS.has_environment(nm) else def


## Low and Medium go without: their ground is cheaper, and the rings take
## about 1 GB of video memory (2.25 GB at Cinematic: SIZE).
static func usable() -> bool:
	return enabled and GpuPasses.device() != null \
		and String(Settings.preset) not in ["low", "medium"]


## The shader's defines for the ground drawn with a cache.
static func defines() -> String:
	return "#define GROUND_CACHE\n#define GROUND_CACHE_RINGS %d\n%s%s" % [RINGS, "#define GROUND_CACHE_ONLY\n" if ONLY else "",
		("#define GROUND_CACHE_WHY\n" if OS.has_environment("FL_GROUND_CACHE_WHY") else "") + ("#define GROUND_CACHE_BILINEAR\n" if OS.has_environment("FL_GC_BILINEAR") else "")]


## The ground's source with `defs` put in after its render_mode.
static func with_defines(src: String, defs: String) -> String:
	if OS.get_environment("FL_GC_UNREAL").contains("read"):
		defs += "#define GROUND_UNREAL_READ\n"
	var at := src.find("render_mode ")
	at = src.find("\n", at) + 1 if at >= 0 else src.find("\n", src.find("shader_type")) + 1
	return src.substr(0, at) + defs + src.substr(at)


## The bakery's shader from the ground's: unlit, both faces, nothing cast.
static func bake_source(src: String) -> String:
	var at := src.find("render_mode ")
	var eol := src.find("\n", at)
	var out := src.substr(0, at) + "render_mode unshaded, cull_disabled, shadows_disabled;\n#define GROUND_BAKE\n" + ("#define GROUND_UNREAL_BAKED\n" if OS.get_environment("FL_GC_UNREAL").contains("baked") else "") + src.substr(eol + 1)
	# (measuring, FL_GC_STEEP: the steepest slope, rise over run, the cache keeps)
	if OS.has_environment("FL_GC_STEEP"):
		out = out.replace("const float GROUND_CACHE_STEEP = 9.0;", "const float GROUND_CACHE_STEEP = %s;" % float(OS.get_environment("FL_GC_STEEP")))
	return out


static func spacing(ring: int) -> float:
	return FIRST_SPACING * float(1 << ring)


static func tile_size(ring: int) -> float:
	return spacing(ring) * TILE


func setup(mat: ShaderMaterial, baker: String) -> void:
	SIZE = _env_int("FL_GC_SIZE", 3072 if String(Settings.preset) == "cinematic" else 2048)
	READY_TILES = SIZE / TILE
	ground_mat = mat
	_rd = RenderingServer.get_rendering_device()
	# (the cache's textures made on the render thread, which owns the device;
	# handed to the ground once they're there: step)
	RenderingServer.call_on_render_thread(_create_textures)
	var layers: Array[Image] = []
	for r in RINGS:
		var img := Image.create(READY_TILES, READY_TILES, false, Image.FORMAT_R8)
		_ready_img.append(img)
		layers.append(img)
		_middle.append(Vector2i(1 << 30, 1 << 30))
		_baked.append({})
	_ready_tex = Texture2DArray.new()
	_ready_tex.create_from_images(layers)
	ground_mat.set_shader_parameter("ground_cache_ready", _ready_tex)
	ground_mat.set_shader_parameter("ground_cache_size", float(SIZE))
	ground_mat.set_shader_parameter("ground_cache_near", NEAR)
	if OS.get_environment("FL_GROUND_CACHE_WHY") == "ring":
		ground_mat.set_shader_parameter("ground_cache_why_ring", true)
		print("GROUND CACHE: WHY by ring on")
	if OS.has_environment("FL_GC_WHY_READY"):
		ground_mat.set_shader_parameter("ground_cache_why_ready", OS.get_environment("FL_GC_WHY_READY").to_int())
		ground_mat.set_shader_parameter("ground_cache_why_reads", OS.has_environment("FL_GC_WHY_READS"))
	# (measuring: FL_GROUND_CACHE_SHARP=texels, FL_GROUND_CACHE_TINT=1)
	if OS.has_environment("FL_GROUND_CACHE_SHARP"):
		ground_mat.set_shader_parameter("ground_cache_sharp", OS.get_environment("FL_GROUND_CACHE_SHARP").to_float())
	ground_mat.set_shader_parameter("ground_cache_tint", OS.has_environment("FL_GROUND_CACHE_TINT"))
	ground_mat.set_shader_parameter("ground_cache_floor", FLOOR)
	if OS.has_environment("FL_GC_MAX_TAPS"):
		ground_mat.set_shader_parameter("ground_cache_max_taps", OS.get_environment("FL_GC_MAX_TAPS").to_float())
	if ONLY:
		ground_mat.set_shader_parameter("ground_cache_sharp", 1e9)
	_set_rings()
	# the bakery: a world of its own with a plane of ground in it, drawn from
	# above by a camera a pass, each on a layer of its own
	var bake_world := World3D.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 1)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	bake_world.environment = env
	var shader := Shader.new()
	shader.code = baker
	for n in TILES_A_FRAME * PASSES:
		var i := n % PASSES
		var view := SubViewport.new()
		view.size = Vector2i(TILE, TILE)
		view.world_3d = bake_world
		view.own_world_3d = false
		view.use_hdr_2d = true
		view.msaa_3d = Viewport.MSAA_DISABLED
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		view.use_taa = false
		view.positional_shadow_atlas_size = 0
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(view)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.near = 1.0
		cam.far = 6000.0
		cam.cull_mask = 1 << (n + 10)
		cam.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		view.add_child(cam)
		_views.append(view)
		_cams.append(cam)
		var bake := ShaderMaterial.new()
		bake.shader = shader
		bake.set_shader_parameter("ground_bake_pass", i)
		_bake_mats.append(bake)
		var mi := MeshInstance3D.new()
		mi.layers = 1 << (n + 10)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = bake
		mi.extra_cull_margin = 4000.0
		view.add_child(mi)
		if n == 0:
			_plane = mi
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.subdivide_width = 63
	plane.subdivide_depth = 63
	for v in _views:
		(v.get_child(1) as MeshInstance3D).mesh = plane
	for u: Dictionary in ground_mat.shader.get_shader_uniform_list():
		var nm: String = u.name
		if not nm.begins_with("ground_cache") and not nm.begins_with("ground_bake"):
			_param_names.append(nm)
	_copy_params()


func _create_textures() -> void:
	var made: Array[RID] = []
	for i in PASSES:
		var fmt := RDTextureFormat.new()
		fmt.format = FORMAT
		fmt.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
		fmt.width = SIZE
		fmt.height = SIZE
		fmt.array_layers = RINGS
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
		made.append(_rd.texture_create(fmt, RDTextureView.new()))
	_made = made


## (every frame) The rings follow the camera; the next tiles baked.
func step(eye: Vector3, look := Vector3.ZERO, frustum: Array[Plane] = [], ground_y := 0.0, pixel_angle := 0.0) -> void:
	var t0 := Time.get_ticks_usec()
	_frustum = frustum
	_ground_y = ground_y
	_pixel_angle = pixel_angle
	_eye_height = eye.y - ground_y
	_frame += 1
	# (frames the camera has held still for: see _next_tile)
	_still = _still + 1 if eye.distance_to(_last_eye) < 0.02 and look.dot(_last_look) > 0.99999 else 0
	_last_eye = eye
	_last_look = look
	var flat := Vector2(look.x, look.z)
	# (looking straight down, nowhere is ahead)
	_ahead = flat / maxf(flat.length(), 0.3)
	_step(eye)
	_stats.usec += Time.get_ticks_usec() - t0
	if debug:
		_stats_t += 1
		if _stats_t >= 120:
			_stats_t = 0
			var held := 0
			for r in RINGS:
				held += _baked[r].size()
			print("GROUND CACHE: %d tiles baked, %d held, invalidated all %d, rects %d, step %.3f ms a frame" % [_stats.baked, held, _stats.all, _stats.rects, _stats.usec / 120000.0])
			var finest := FLOOR * FINEST * maxf(NEAR, _eye_height) * _pixel_angle
			print("  eye %s look %s planes %s" % [_last_eye, _last_look, _frustum])
			print("  why_ring param %s, shader has it %s" % [ground_mat.get_shader_parameter("ground_cache_why_ring"), ground_mat.shader.code.contains("ground_cache_why_ring")])
			for r in RINGS:
				var seen := 0
				var seen_baked := 0
				for dx in range(-READY_TILES / 2, READY_TILES / 2):
					for dz in range(-READY_TILES / 2, READY_TILES / 2):
						var t := _middle[r] + Vector2i(dx, dz)
						if _seen(t, tile_size(r)):
							seen += 1
							if _baked[r].has(t):
								seen_baked += 1
				if r == 3:
					var rows: Array[String] = []
					for y in READY_TILES:
						var row := ""
						for x in READY_TILES:
							row += "#" if _ready_img[r].get_pixel(x, y).r > 0.5 else "."
						rows.append(row)
					print("    ring 3 ready image (slot x across, slot z down): " + " / ".join(rows))
					for dx in range(-READY_TILES / 2, READY_TILES / 2):
						for dz in range(-READY_TILES / 2, READY_TILES / 2):
							var t := _middle[r] + Vector2i(dx, dz)
							if not _baked[r].has(t):
								var ts3 := tile_size(r)
								var why := []
								for pl in _frustum:
									var n := pl.normal
									var q := Vector3(t.x * ts3 if n.x > 0.0 else t.x * ts3 + ts3, _ground_y - SEEN_SPAN if n.y > 0.0 else _ground_y + SEEN_SPAN, t.y * ts3 if n.z > 0.0 else t.y * ts3 + ts3)
									why.append("%.1f" % pl.distance_to(q))
								print("    ring 3 unbaked %s = x %.1f..%.1f z %.1f..%.1f, ground_y %.1f, corner past each plane %s, pending %s" % [t, t.x * ts3, t.x * ts3 + ts3, t.y * ts3, t.y * ts3 + ts3, _ground_y, ", ".join(why), _pending.has(Vector3i(r, t.x, t.y))])
				print("  ring %d: spacing %.3f m (finest %.3f, still %d) middle %s, held %d, seen %d of them baked %d" % [r, spacing(r), finest, _still, _middle[r], _baked[r].size(), seen, seen_baked])
			_stats.baked = 0
			_stats.usec = 0


func _step(eye: Vector3) -> void:
	if _texture_res.is_empty():
		if _made.is_empty():
			return
		_textures = _made
		for i in PASSES:
			var res := Texture2DArrayRD.new()
			res.texture_rd_rid = _textures[i]
			_texture_res.append(res)
			ground_mat.set_shader_parameter("ground_cache_%s" % "abcd"[i], res)
	for k in _drawing.size():
		_copy_in(_drawing[k], k)
	_drawing = []
	_hash_t -= 1
	var key := _param_key
	if _hash_t <= 0:
		_hash_t = 10
		key = _params_hash()
	if key != _param_key:
		_stats.all += 1
		_param_key = key
		_copy_params()
		invalidate_all()
	var moved := false
	for r in RINGS:
		var ts := tile_size(r)
		# (the middle is a tile corner, the one nearest that point: the ring
		# holds half its tiles either side of it)
		var at := Vector2(eye.x, eye.z) + _ahead * AHEAD * float(READY_TILES / 2) * ts
		var mid := Vector2i(roundi(at.x / ts), roundi(at.y / ts))
		# (a tile's leeway once placed, so turning on the spot doesn't drag the
		# rings round a tile at a time, each move baking a row again)
		var off := mid - _middle[r]
		if _middle[r].x < (1 << 29) and maxi(absi(off.x), absi(off.y)) <= 1 and _in_ring(r, Vector2i(floori(eye.x / ts), floori(eye.z / ts))):
			continue
		if mid != _middle[r]:
			_middle[r] = mid
			# tiles now outside the ring are dropped: their slots hold another's
			var keep := {}
			for t: Vector2i in _baked[r]:
				if _in_ring(r, t):
					keep[t] = _baked[r][t]
			_baked[r] = keep
			moved = true
	if moved:
		_set_rings()
		_refresh_ready()
	# (every tile baked and the camera where it was then: nothing to look for)
	if _full_at.distance_to(Vector2(eye.x, eye.z)) >= 0.5 or _full_look.dot(_ahead) < 0.995 * _ahead.length_squared() or not _pending.is_empty() or _view_widened():
		_pick(eye)
	if _ready_dirty:
		_ready_dirty = false
		for r in RINGS:
			_ready_tex.update_layer(_ready_img[r], r)


## Whether the view's sides have turned since every tile was found baked.
func _view_widened() -> bool:
	if _full_view.size() != _frustum.size():
		return true
	for i in _frustum.size():
		if _frustum[i].normal.dot(_full_view[i].normal) < 0.9999:
			return true
	return false


func _pick(eye: Vector3) -> void:
	_full_at = Vector2.INF
	for k in TILES_A_FRAME:
		var stale_ok := k == 0 and _frame % STALE_EVERY == 0
		var next := _next_tile(eye, stale_ok)
		if next.is_empty():
			# (nothing left to bake, stale ones counted: rest till the camera moves)
			if stale_ok:
				_full_at = Vector2(eye.x, eye.z)
				_full_look = _ahead
				_full_view = _frustum.duplicate()
			break
		# (one stale tile a frame at most, every few frames: moving, the camera
		# keeps finding them)
		if next[2] and (k > 0 or _frame % STALE_EVERY != 0):
			break
		next.resize(2)
		next.append(Vector2(eye.x, eye.z))
		_draw(next, eye, k)
		_pending[Vector3i(next[0], next[1].x, next[1].y)] = true


## A part of the world's ground changed (in metres): its tiles baked again.
func invalidate(rect: Rect2) -> void:
	_stats.rects += 1
	for r in RINGS:
		var ts := tile_size(r)
		var lo := Vector2i(floori(rect.position.x / ts), floori(rect.position.y / ts))
		var hi := Vector2i(floori(rect.end.x / ts), floori(rect.end.y / ts))
		for x in range(lo.x, hi.x + 1):
			for z in range(lo.y, hi.y + 1):
				_baked[r].erase(Vector2i(x, z))
	_refresh_ready()


func invalidate_all() -> void:
	for r in RINGS:
		_baked[r].clear()
	_refresh_ready()


func _exit_tree() -> void:
	for res in _texture_res:
		res.texture_rd_rid = RID()
	var gone := _made.duplicate()
	var rd := _rd
	if not gone.is_empty():
		RenderingServer.call_on_render_thread(func() -> void:
			for rid: RID in gone:
				if rid.is_valid():
					rd.free_rid(rid))
	_textures.clear()
	_made.clear()


# -- inside ---------------------------------------------------------------------

## The tiles a ring holds: SIZE / TILE across, round its middle.
func _in_ring(r: int, t: Vector2i) -> bool:
	var half := READY_TILES / 2
	var d := t - _middle[r]
	return d.x >= -half and d.x < half and d.y >= -half and d.y < half


func _set_rings() -> void:
	var rings: Array[Vector4] = []
	for r in RINGS:
		var ts := tile_size(r)
		# (the ring holds the tiles _in_ring takes: half of them either side of
		# the middle tile's corner. Given as a tile short of that each way round
		# the middle tile's centre, the shader left a quarter of each ring's
		# width unread, and a third of what the cache missed at the sides and
		# far off was ground a ring held. The shader keeps its own margin from
		# the edge, so filtering never reaches the tiles wrapped round past it)
		var mid := Vector2(_middle[r].x * ts, _middle[r].y * ts)
		rings.append(Vector4(mid.x, mid.y, spacing(r), (READY_TILES / 2) * ts if _middle[r].x < (1 << 29) else 0.0))
	ground_mat.set_shader_parameter("ground_cache_rings", rings)


## The ready maps from what's baked: a ring's tile is at its world tile's
## place, wrapping round.
func _refresh_ready() -> void:
	_full_at = Vector2.INF
	for r in RINGS:
		_ready_img[r].fill(Color(0, 0, 0))
		for t: Vector2i in _baked[r]:
			_ready_img[r].set_pixel(posmod(t.x, READY_TILES), posmod(t.y, READY_TILES), Color(1, 0, 0))
	_ready_dirty = true


## The next tile to bake: first any tile not baked at all (the finest ring's
## nearest first, then the next ring's), and only once every ring is full, one
## baked from a camera since gone too far (what fades with distance is out by
## that much). Stale tiles were once looked for ring by ring with the rest:
## the finest ring's, a few metres across, went stale whenever the camera
## moved, and kept the coarser rings from being baked at all (two thirds of
## the ground left as worked out live, on the Mac).
func _next_tile(eye: Vector3, want_stale := true) -> Array:
	var finest := FLOOR * FINEST * maxf(NEAR, _eye_height) * _pixel_angle
	var next := _next_of(eye, want_stale, finest, INF)
	# (and once every ring the level ground needs is baked and fresh, and the
	# camera has held still a while, the one finer still, which ground sloping
	# towards the camera asks for: a moving camera never spends its baking there)
	if next.is_empty() and _still >= STILL_FRAMES:
		next = _next_of(eye, want_stale, finest * 0.5, finest)
	return next


## The nearest unbaked tile in view of the rings from `finest` up to (not
## including) `coarsest` metres a texel, or failing that the stalest.
func _next_of(eye: Vector3, want_stale: bool, finest: float, coarsest: float) -> Array:
	var at := Vector2(eye.x, eye.z)
	var half := READY_TILES / 2
	var stale := []
	var stale_most := 0.0  # (the stalest: moved furthest for how far off it is)
	for r in RINGS:
		if spacing(r) < finest or spacing(r) >= coarsest:
			continue
		var ts := tile_size(r)
		var best := Vector2i.ZERO
		var best_d := INF
		for dx in range(-half, half):
			for dz in range(-half, half):
				var t := _middle[r] + Vector2i(dx, dz)
				var d := at.distance_to(Vector2((t.x + 0.5) * ts, (t.y + 0.5) * ts))
				# (the view test, the dearest, only for a tile that would win)
				if _baked[r].has(t):
					if not want_stale:
						continue
					# (stale once the camera has moved a fifth of the way to it,
					# or a tile, whichever is more)
					var moved := at.distance_to(_baked[r][t])
					if moved >= maxf(ts, d * STALE_PART) and moved / maxf(d, 1.0) > stale_most \
							and not _pending.has(Vector3i(r, t.x, t.y)) and _seen(t, ts):
						stale_most = moved / maxf(d, 1.0)
						stale = [r, t, true]
					continue
				if d < best_d and not _pending.has(Vector3i(r, t.x, t.y)) and _seen(t, ts):
					best_d = d
					best = t
		if best_d < INF:
			return [r, best, false]
	return stale


## Whether any of a tile is in the camera's view (as a box SEEN_SPAN above and
## below the ground's height, as a sphere round it: a test that can say yes
## for one just outside, never no for one inside). Only what's seen is baked,
## as a virtual texture's pages are: turning, the new view's tiles come first.
func _seen(t: Vector2i, ts: float) -> bool:
	var x0 := t.x * ts
	var z0 := t.y * ts
	for pl in _frustum:
		# (the box's corner furthest inside this side; all of it outside, past that)
		var n := pl.normal
		var q := Vector3(x0 if n.x > 0.0 else x0 + ts, _ground_y - SEEN_SPAN if n.y > 0.0 else _ground_y + SEEN_SPAN, z0 if n.z > 0.0 else z0 + ts)
		if pl.distance_to(q) > 0.0:
			return false
	return true


func _draw(job: Array, eye: Vector3, k: int) -> void:
	for m in _bake_mats:
		m.set_shader_parameter("ground_bake_eye", eye)
	var r: int = job[0]
	var t: Vector2i = job[1]
	var ts := tile_size(r)
	var middle := Vector3((t.x + 0.5) * ts, 0.0, (t.y + 0.5) * ts)
	for i in PASSES:
		var n := k * PASSES + i
		_cams[n].size = ts
		_cams[n].position = middle + Vector3(0.0, 3000.0, 0.0)
		var mi := _views[n].get_child(1) as MeshInstance3D
		mi.scale = Vector3(ts, 1.0, ts)
		mi.position = middle
		_views[n].render_target_update_mode = SubViewport.UPDATE_ONCE
	_drawing.append(job)


## The tile drawn last frame copied into its place in the rings.
func _copy_in(job: Array, k: int) -> void:
	var r: int = job[0]
	var t: Vector2i = job[1]
	_pending.erase(Vector3i(r, t.x, t.y))
	if not _in_ring(r, t):
		return
	var at := Vector3(posmod(t.x, READY_TILES) * TILE, posmod(t.y, READY_TILES) * TILE, 0)
	var froms: Array[RID] = []
	for i in PASSES:
		froms.append(_views[k * PASSES + i].get_texture().get_rid())
	RenderingServer.call_on_render_thread(_copy_now.bind(froms, at, r))
	_baked[r][t] = job[2]
	_stats.baked += 1
	_ready_img[r].set_pixel(posmod(t.x, READY_TILES), posmod(t.y, READY_TILES), Color(1, 0, 0))
	_ready_dirty = true


func _copy_now(froms: Array[RID], at: Vector3, r: int) -> void:
	for i in PASSES:
		var from := RenderingServer.texture_get_rd_texture(froms[i])
		if from.is_valid() and _textures[i].is_valid():
			_rd.texture_copy(from, _textures[i], Vector3.ZERO, at, Vector3(TILE, TILE, 1), 0, 0, 0, r)


## The ground's own settings handed to the bakery (all but the cache's own).
func _copy_params() -> void:
	for nm in _param_names:
		var v: Variant = ground_mat.get_shader_parameter(nm)
		for m in _bake_mats:
			m.set_shader_parameter(nm, v)


## What of the ground's settings a bake depends on, as a number: textures by
## which they are (updated in place, they're told: invalidate), the rest by value.
func _params_hash() -> int:
	var h := hash(snow)
	for nm in _param_names:
		if nm not in LIVE and not nm.begins_with("unit_shade"):
			var v: Variant = ground_mat.get_shader_parameter(nm)
			h = hash([h, v])
			if debug:
				var vh := hash(v)
				if _last_vals.get(nm, 0) != vh:
					print("GROUND CACHE: %s changed" % nm)
					_last_vals[nm] = vh
	return h
