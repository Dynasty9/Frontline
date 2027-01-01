class_name LightProbes
extends Node
## A grid of light probes over the battlefield: how much sky each point can
## see, from which way, and how much sunlight the walls, roofs and ground
## round it throw back. A street between two rows of houses sees a strip of
## sky, so its walls and cobbles take less of the skylight than a meadow does,
## and the sunlit side throws a warm glow across onto the shaded one. Inside a
## house the roof hides the sky altogether: what light there is comes in
## through the windows and doors, off the sunlit ground outside.
##
## Screen-space occlusion (SSAO) sees only what's on screen and a metre or so
## round each pixel; this sees whole streets and rooms, whether or not they're
## in view, and costs a handful of texture reads a pixel rather than a pass
## over the screen.
##
## The probes are few and the pixels many, so the probes are kept small and
## the pixels rebuild the light from them:
##
##  - The scene, as the probes see it, is a coarse block model: every
##    structure's boxes (walls, roofs, floors, sandbags, wrecks; tree crowns
##    and nets half see-through) laid into 1 m cubes up to 16 m above the
##    ground (`voxels`, a texture array of 64 m tiles). The ground itself is
##    the terrain's own height texture, craters and all.
##  - A probe every 2 m across the map, at eight heights 2 m apart following
##    the lie of the land, traces 32 rays (16 on Low) through that model on
##    the GPU (BAKE_SHADER). It keeps 8 bytes: the share of rays that reach
##    the sky and their mean direction (the first two spherical-harmonic
##    bands of what it can see, which is also its bent normal), and the mean
##    light off whatever stopped the others. The open ground under the open
##    sky counts as seen: the sky's own lower half already stands for it, so
##    an open field comes out exactly as it did without the probes.
##  - A pixel reads the probes round it (hardware-filtered, five reads; two on
##    Low), offset along its normal so it reads the air in front of a wall
##    rather than the wall, and turns the bands into the cosine-weighted share
##    of sky its own normal sees: on Low by the exact formula for the two
##    bands kept, on High through a tiny network with baked weights that
##    learned to read more out of them (PIXEL). That multiplies the skylight
##    (AO), and the rest of its view, lit by the bounce, comes back as a
##    little emission.
##
## The probes change only where the scene does. A structure built, blown down
## or burnt away marks its 64 m tile; the tile's cubes are laid again on the
## CPU (a few milliseconds) and the probes within reach of it traced again,
## two tiles' worth a frame, nearest the camera first. A crater does the same
## a moment later, once its heights are up on the GPU. The bounce follows the
## light's colour every frame on its own, and as the sun swings it's traced
## again a tile a frame (RELIGHT_DEG). Tiles with nothing in reach aren't
## traced at all: they're written as open sky.
##
## It's light and nothing else: no gameplay reads it, it never touches the
## world's random numbers, and the server never builds it. The Light probes
## setting turns it off (and the browser, which draws per vertex, gets the
## two-read Low version).

## Voxels across the map (MapDims.N metres): 1 m cubes on the standard map,
## 2 m and 3 m on the larger ones, so the grid keeps its size and cost.
const NV := 1024
const TILE := 64  # voxels a side in a tile
const TILES := NV / TILE  # tiles across
const VH := 16  # voxel layers above the ground
const P := NV / 2  # probe columns across (one every two voxels)
const LAYERS := 8  # probe heights, two voxels apart
const BRICK := TILE / 2  # probe columns across a tile
## The probe atlas: the eight heights side by side, the visibility above the
## bounce, and below them the height the columns stand on (for the pixels).
const ATLAS := Vector2i(P * LAYERS, P * 3)

## A roof's cubes: as solid as any to the sky (two of them pass under half a
## percent), but marked, so the sun trace lets ROOF_SUN through them. The game
## lifts a roof off to show the men inside and cuts the sun in the room to as
## much (PROBE_ROOM_SUN): the probes see the same sunlit patch on the floor the
## player does, and bounce it into the room's shade.
const ROOF := 14.0 / 15.0
const ROOF_SUN := 0.4

## A tree crown's cubes: three fifths of the light stopped each (a crown's 4 m of
## them pass a fortieth: a wood's floor sees its sky through the gaps between
## crowns), and marked, so the tracer knows them for leaves: light
## that comes through or off them comes out green (LEAF in BAKE_SHADER), and a
## wood's floor sits in a dim green shade. No other box is laid at this.
const FOLIAGE := 9.0 / 15.0

## How far rays reach (in voxels, BAKE_SHADER's 18 steps of 0.9): a tile's
## probes see into the next tile but no further.
const REACH := 16.0

## How much light the bounce gives back, and how far the sky occlusion
## darkens, at full strength: the bounce errs low, since SSIL adds its own
## near the camera on High and above.
const AO_STRENGTH := 1.0
const BOUNCE_STRENGTH := 0.8

## Time budget for laying tiles each frame, and how many tiles of probes are
## traced a frame (each is 32x32 columns at 8 heights, visibility and bounce).
const LAY_BUDGET_US := 3000
const LAY_LOADING_US := 12000  # behind the loading screen (see loading_budget)
const BAKES_PER_FRAME := 2
const LOADING_BAKES := 4
const BAKES_PER_FRAME_WEB := 1
## A crater's heights take a few frames to reach the GPU (Atmosphere._update_deform).
const DEFORM_DELAY := 0.6

## Fires and lamps (lights in the probe_light group) light the probes round
## them: a burning house throws a glow on the walls across the street and the
## ground round the corner, past where its own light reaches. The probes keep
## that light in the atlas's bottom block, beside the heights (one more read a
## pixel), traced from each probe to each light through the cubes, so a wall
## keeps it in. The LOCAL_MAX lights nearest the camera count; they're looked
## at every LOCAL_EVERY seconds, and only a light that came, went, moved or
## changed by a quarter has its tiles traced again, LOCAL_PER_FRAME tiles a
## frame. Its steady brightness counts, not its flicker.
const LOCAL_MAX := 16
const LOCAL_EVERY := 0.25
const LOCAL_PER_FRAME := 4
const LOCAL_REACH := 1.6  # the glow reaches this far past a light's own range...
const LOCAL_FAR := 20.0  # ...but no further than this, metres
const LOCAL_STRENGTH := 0.6

## The light moves on (Time passes, a new mood, the weather): the bounce is kept
## relative to the light it was traced in (sun and sky together), so it follows
## the light's colour and strength every frame on its own. Only the way the sun
## falls needs tracing again: once it has swung RELIGHT_DEG or the sun's share
## of the light has changed by RELIGHT_SHARE, the bounce alone of every tile with
## something in it is traced again, RELIGHT_PER_FRAME a frame, after anything
## the battle changed. A tile's step is then a degree or two of sun: too small
## to see, where a whole fresh trace at sunset would pop.
const RELIGHT_DEG := 2.0
const RELIGHT_SHARE := 0.12
const RELIGHT_PER_FRAME := 1

## Vehicles and men shut out a little of the sky round their feet, as a tank
## parked in shade or a man standing on a floor does (a soft dark pool under
## them, after the capsule and box occlusion of Unreal and Frostbite). The
## probes' cubes don't move with them, so they're drawn each frame, soft boxes
## and discs, into a small map round the camera (OCC_SIZE texels over OCC_SPAN
## metres) that a pixel reads once, as it reads the probes. Faded out over
## OCC_HEIGHT above the ground: a hull's deck and a man's head see the sky.
const OCC_SIZE := 256
const OCC_SPAN := 96.0
const OCC_HEIGHT := 1.8
const OCC_VEHICLE := 0.75  # how much of the sky a hull's footprint shuts out under it
const OCC_MAN := 0.35  # a man standing; less crouched or lying

var atmo: Variant  # Atmosphere
var world: World
var quality := 0  # 0 off, 1 low (AO only, nearest height), 2 high

var _vsz := 1.0  # voxel size, metres
var _ready_size := -1  # the landform's sample count when the grid was laid out (clients get theirs late)
var _voxels: Texture2DArray
var _tile_full := PackedByteArray()  # 1: the tile has something in it
var _tile_dirty := PackedByteArray()  # 1: queued for laying
var _tile_queue: Array[int] = []
## what each laid tile holds (its cubes' bytes, as uploaded), so a structure
## that appears is laid into it alone rather than the tile laid again; and
## the ground's height under each of its columns, which never changes once the
## landform is in (craters are the deformation's, traced from its texture)
var _tile_bytes: Array[PackedByteArray] = []
var _tile_geo: Array[PackedFloat32Array] = []
## the structures standing in reach of each tile (world.structures_near), as
## last gathered: kept until one comes, goes or moves there
var _tile_structs: Array = []
## each structure's boxes (_packed_boxes) as the probes were last told of it
## (structure_changed), and where they reach (metres): told again with the
## same boxes, nothing is laid
var _told: Dictionary = {}
var _told_at: Dictionary = {}
## each structure's boxes as last packed, for laying tiles
var _box_cache: Dictionary = {}
## the cubes laid natively (ProbeVoxels), byte for byte as _rasterize would
var _pv: RefCounted = ClassDB.instantiate("ProbeVoxels") if ClassDB.class_exists("ProbeVoxels") else null
var _brick_dirty := PackedByteArray()
var _brick_queue: Array[int] = []
var _late: Array = []  # [seconds left, tile] waiting for a crater's heights
var _vp: SubViewport
var _bake: Node2D
var _fill: Node2D
var _bake_mat: ShaderMaterial
var _fill_mat: ShaderMaterial
var _base_drawn := false
var traced := 0  # bricks traced so far (tests, diagnostics)
var laid := 0  # tiles laid so far
var _ab := false
var _trench_tex: Texture2D
var _cycle := 0
var _local: Node2D
var _local_mat: ShaderMaterial
var _local_dirty := PackedByteArray()
var _local_queue: Array[int] = []
var _local_t := 0.0
var _lights := {}  # instance id -> [position, steady energy, colour, reach, clear radius]
var _light_ema := {}  # instance id -> energy, averaged over the flicker
var lit_bricks := 0  # tiles whose fire light was traced (tests, diagnostics)
var _freeze := -1  # FL_DEBUG_PROBES_FREEZE: frames into the frozen capture
var _light_dirty := PackedByteArray()
var _light_queue: Array[int] = []  # bricks whose bounce alone is traced again (the light moved)
var _baked_sun := Vector3.ZERO  # where the sun was, and its share of the light, when the bounce was last queued
var _baked_share := -1.0
var _ref := Vector3.ONE  # the light the bounce is kept relative to, now
var _ref_sun_y := 2.0  # (and the sun's height, for the rooms' least skylight)
var relit := 0  # bricks whose bounce was traced again for the light (tests, diagnostics)
var _tile_dug := PackedByteArray()  # 1: cratered or dug: the ground itself shuts out sky there
var _occ_vp: SubViewport
var _occ: Node2D
var occluders := 0  # vehicles and men drawn into the occlusion map last frame (tests, diagnostics)


## Wanted at all here: a view, and the setting on.
static func level() -> int:
	if DisplayServer.get_name() == "headless":
		return 0
	return clampi(int(Settings.get_v("light_probes")), 0, 2)


func setup(a: Variant) -> void:
	atmo = a
	world = a.world
	name = "LightProbes"
	_vsz = MapDims.SIZE / NV
	_ensure_globals()
	apply_settings()


func apply_settings() -> void:
	var q := level()
	if q == quality and _vp != null:
		return
	var was := quality
	quality = q
	_publish()
	if quality == 0:
		return
	if _vp == null:
		_build()
	elif (was == 1) != (quality == 1):
		# Low traces fewer rays and no bounce: trace it all again
		_requeue_all_bricks()
	if _bake_mat:
		_bake_mat.set_shader_parameter("rays", 16.0 if quality == 1 else 32.0)
		_bake_mat.set_shader_parameter("bounce", quality >= 2)


## A new mood or weather: the bounce takes the new light's colour at once
## (_follow_light) and is traced again for where its sun is.
func relight() -> void:
	if _bake_mat == null:
		return
	_set_light()
	_queue_relight()


## Every frame: the light the bounce is relative to, now; and once the sun has
## swung far enough, the bounce queued to be traced again for it.
func _follow_light() -> void:
	var l := _light_now()
	var ref: Vector3 = l[3]
	if not ref.is_equal_approx(_ref) or not is_equal_approx((l[0] as Vector3).y, _ref_sun_y):
		_ref_sun_y = (l[0] as Vector3).y
		_ref = ref
		RenderingServer.global_shader_parameter_set("probe_ref", Vector4(ref.x, ref.y, ref.z, (l[0] as Vector3).y))
	var to_sun: Vector3 = l[0]
	if _baked_share < 0.0 or rad_to_deg(to_sun.angle_to(_baked_sun)) > RELIGHT_DEG or absf(float(l[4]) - _baked_share) > RELIGHT_SHARE:
		if OS.has_environment("FL_DEBUG_PROBES_RELIGHT"):
			print("PROBES relight t=%.1f sun %s share %.2f ref %s sun_c %s sky_c %s energy %s queued %d relit %d" % [world.time, to_sun, float(l[4]), ref, l[1], l[2], atmo._d.energy, _light_queue.size(), relit])
		_set_light()
		_queue_relight()


## Every brick with something in reach, queued for its bounce alone.
func _queue_relight() -> void:
	if _ready_size < 0:
		return
	for b in TILES * TILES:
		if _light_dirty[b] == 0 and _in_reach(b):
			_light_dirty[b] = 1
			_light_queue.append(b)


## While the battle loads: the probes round where the camera will be are
## still to be traced (the light of the streets there would change under the
## player's eyes in the first second after the loading screen lifts: the
## houses built during the load mark their tiles, traced two a frame).
## `near` in metres from the camera's focus.
func warming(near: float) -> bool:
	if quality == 0 or _vp == null or world == null or world.cam == null:
		return false
	if not _base_drawn:
		return true
	var f: Vector3 = world.cam.focus_pos
	var tw := TILE * _vsz
	for queue: Array[int] in [_tile_queue, _brick_queue, _local_queue]:
		for t in queue:
			var c := Vector2((t % TILES + 0.5) * tw - MapDims.HALF, (t / TILES + 0.5) * tw - MapDims.HALF)
			if c.distance_to(Vector2(f.x, f.z)) < near + tw * 0.71:
				return true
	return false


## A structure appeared, went or moved. Told again of one that hasn't
## changed (it came back into view), nothing is done; one that's new is laid
## into the tiles it reaches as they are; one that changed or went has the
## tiles round where it was and where it is laid again, spread over frames.
func structure_changed(st: Structure) -> void:
	if _ready_size < 0 or st == null:
		return
	_size_tiles()
	var r := st.radius + 4.0  # (a tree's crown spreads well past its trunk)
	var area := Rect2(st.position.x - r, st.position.z - r, r * 2.0, r * 2.0)
	var now := _packed_boxes(st) if is_instance_valid(st) else PackedFloat32Array()
	var was: Variant = _told.get(st.eid)
	if was != null and was == now and _told_at.get(st.eid) == area:
		return
	var old: Variant = _told_at.get(st.eid)
	_box_cache[st.eid] = now
	if now.is_empty():
		_told.erase(st.eid)
		_told_at.erase(st.eid)
	else:
		_told[st.eid] = now
		_told_at[st.eid] = area
	# (who stands in reach of these tiles changed, maybe)
	for t in _tiles_in(area.grow(_structs_reach() - 4.0)):
		_tile_structs[t] = null
	if old != null:
		for t in _tiles_in((old as Rect2).grow(_structs_reach() - 4.0)):
			_tile_structs[t] = null
	if was == null and old == null and _pv != null:
		_add_boxes(area, now)
		return
	_mark_area(area)
	if old != null and old != area:
		_mark_area(old)


## A new structure's boxes laid into the tiles round it as they stand; a
## tile not laid yet (or queued to be) gets them when it is.
func _add_boxes(area: Rect2, boxes: PackedFloat32Array) -> void:
	if boxes.is_empty():
		return
	for t in _tiles_in(area):
		if _tile_dirty[t] == 1 or _tile_bytes[t].is_empty():
			_queue_tile(t)
			continue
		var tw := TILE * _vsz
		var ox := (t % TILES) * tw - MapDims.HALF
		var oz := (t / TILES) * tw - MapDims.HALF
		var bytes: PackedByteArray = _pv.call("lay", _tile_bytes[t], boxes, _tile_geo[t], ox, oz, _vsz, TILE, VH)
		if not _pv.call("hit"):
			continue
		laid += 1
		_tile_bytes[t] = bytes
		_tile_full[t] = 1
		_voxels.update_layer(Image.create_from_data(TILE, TILE * VH, false, Image.FORMAT_R8, bytes), t)
		_touch_bricks_round(t, true)


## The tiles' own lists made to the grid's size (once).
func _size_tiles() -> void:
	if _tile_bytes.size() == TILES * TILES:
		return
	_tile_bytes.resize(TILES * TILES)
	_tile_geo.resize(TILES * TILES)
	_tile_structs.resize(TILES * TILES)
	if _tile_dirty.size() != TILES * TILES:
		_tile_dirty.resize(TILES * TILES)
	if _tile_full.size() != TILES * TILES:
		_tile_full.resize(TILES * TILES)


## How far from a tile's middle a structure is gathered for it (_lay).
func _structs_reach() -> float:
	return TILE * _vsz * 0.75 + 6.0


## The trench network changed (TrenchNet.rebuild): its mask goes to the
## tracer, and the probes round what changed (area, in metres; empty for the
## first network or a whole new one) are traced again.
func trench_changed(tex: Texture2D, area: Rect2) -> void:
	_trench_tex = tex
	for m: ShaderMaterial in [_bake_mat, _fill_mat, _local_mat]:
		if m:
			m.set_shader_parameter("trench_mask", tex)
	if _ready_size < 0:
		return
	if area.size == Vector2.ZERO:
		_requeue_all_bricks()
		return
	for t in _tiles_in(area):
		_tile_dug[t] = 1
	for t in _tiles_in(area.grow(REACH * _vsz)):
		_queue_brick(t)


## The ground changed (a crater, in cells of the deformation grid, TerrainMap.DN
## across, half a metre each): the
## probes in reach of it are traced again once the heights are on the GPU.
func terrain_changed(cells: Rect2i) -> void:
	if _ready_size < 0:
		return
	var m := TerrainMap.DN / float(NV)  # deformation cells per voxel
	var t0 := Vector2i(floori(cells.position.x / m / TILE), floori(cells.position.y / m / TILE))
	var t1 := Vector2i(floori(cells.end.x / m / TILE), floori(cells.end.y / m / TILE))
	for tz in range(maxi(t0.y, 0), mini(t1.y, TILES - 1) + 1):
		for tx in range(maxi(t0.x, 0), mini(t1.x, TILES - 1) + 1):
			# (a crater's bowl shuts out a little sky of its own: out in the
			# fields too, its tile is traced from now on)
			_tile_dug[tz * TILES + tx] = 1
			_late.append([DEFORM_DELAY, tz * TILES + tx])


func _process(dt: float) -> void:
	if quality == 0 or world == null or world.terrain == null or atmo.deform_tex == null:
		return
	var lf: Landform = world.terrain.landform
	var size := lf.heights.size() if lf else 0
	if size != _ready_size:
		_start(size)
	for i in range(_late.size() - 1, -1, -1):
		_late[i][0] = float(_late[i][0]) - dt
		if float(_late[i][0]) <= 0.0:
			_touch_bricks_round(int(_late[i][1]), false)
			_late.remove_at(i)
	if OS.has_environment("FL_DEBUG_PROBES_BENCH") and _vp:
		_bench()
	if OS.get_environment("FL_DEBUG_PROBES_AB") == "cycle" and _vp:
		# FL_DEBUG_PROBES_AB=cycle: off, on, the probes' term, the bent normal, three
		# frames each, round and round: four panels of one moment from frames in a row.
		# With FL_DEBUG_PROBES_FREEZE=<dir> (and _AT=<seconds>), time stops there (no
		# sway, no flicker, no smoke drifting) and the four are saved to <dir> as
		# off.png, on.png, term.png, bent.png: the same instant, lit four ways.
		if OS.has_environment("FL_DEBUG_PROBES_FREEZE") and _freeze_step():
			return
		var phase := (_cycle / 3) % 4
		_cycle += 1
		RenderingServer.global_shader_parameter_set("probe_grid", Vector4(MapDims.HALF, _vsz * 2.0, 0.0 if phase == 0 else float(quality), 0.0))
		RenderingServer.global_shader_parameter_set("probe_mix", Vector4(AO_STRENGTH, BOUNCE_STRENGTH, [0.0, 0.0, 1.0, 3.0][phase], _leak_test()))
	elif OS.has_environment("FL_DEBUG_PROBES_AB") and _vp:
		# FL_DEBUG_PROBES_AB=1: the probes on and off on alternate frames, for a
		# before-and-after of one moment from two frames in a row (two runs of a
		# seed don't build the same town, and the clouds move on between shots)
		_ab = not _ab
		if OS.get_environment("FL_DEBUG_PROBES_AB") == "leak":
			# =leak: the pixels' wall test off and on, frame about
			RenderingServer.global_shader_parameter_set("probe_mix", Vector4(AO_STRENGTH, BOUNCE_STRENGTH, float(OS.get_environment("FL_DEBUG_PROBES_VIEW")) if OS.has_environment("FL_DEBUG_PROBES_VIEW") else 0.0, 1.0 if _ab else 0.0))
		elif OS.get_environment("FL_DEBUG_PROBES_AB") != "ssil":
			RenderingServer.global_shader_parameter_set("probe_grid", Vector4(MapDims.HALF, _vsz * 2.0, float(quality) if _ab else 0.0, 0.0))
	_follow_light()
	_draw_occluders()
	_local_t -= dt
	if _local_t <= 0.0:
		_local_t = LOCAL_EVERY
		_gather_lights()
	var t0 := Time.get_ticks_usec()
	var budget := LAY_BUDGET_US
	if not world.loaded:
		budget = loading_budget(world.load_spare_us, world.structure_view == null or world.structure_view.near_built)
	while not _tile_queue.is_empty() and Time.get_ticks_usec() - t0 < budget:
		_lay(_tile_queue.pop_front())
	_bake_some()


## A loading frame's laying: a share of what the entities left of their slice
## (`spare_us`) while the scenery is building in it too, and all of it once the
## scenery the loading screen waits for is up (`scenery_up`). Held to the share
## to the end, a big map's 256 tiles kept the loading screen up for fifty
## frames more, with next to nothing done in each.
static func loading_budget(spare_us: int, scenery_up: bool) -> int:
	return maxi(spare_us, LAY_LOADING_US) if scenery_up else clampi(spare_us, LAY_BUDGET_US, LAY_LOADING_US)


## FL_DEBUG_PROBES_FREEZE: once the world reaches FL_DEBUG_PROBES_FREEZE_AT, time
## stops and each of the four views is drawn for a few frames (everything else
## settles) and the last of them saved. True while it has the frame.
func _freeze_step() -> bool:
	if _freeze < 0:
		if world.time < float(OS.get_environment("FL_DEBUG_PROBES_FREEZE_AT")):
			return false
		_freeze = 0
		Engine.time_scale = 0.0
	var phase := _freeze / 4
	if phase >= 4:
		get_tree().quit()
		return true
	# (FL_DEBUG_PROBES_FREEZE_PART=so: the first panel has the probes on but
	# their specular occlusion off, for a before-and-after of that alone)
	var so_off := phase == 0 and OS.get_environment("FL_DEBUG_PROBES_FREEZE_PART") == "so"
	RenderingServer.global_shader_parameter_set("probe_grid", Vector4(MapDims.HALF, _vsz * 2.0, float(quality) if phase > 0 or so_off else 0.0, 1.0 if so_off else 0.0))
	RenderingServer.global_shader_parameter_set("probe_mix", Vector4(AO_STRENGTH, BOUNCE_STRENGTH, [0.0, 0.0, 1.0, 3.0][phase], _leak_test()))
	if _freeze % 4 == 3:
		var path := OS.get_environment("FL_DEBUG_PROBES_FREEZE").path_join(["off", "on", "term", "bent"][phase] + ".png")
		RenderingServer.frame_post_draw.connect(func() -> void:
			get_viewport().get_texture().get_image().save_png(path)
			print("PROBES frozen %s" % path), CONNECT_ONE_SHOT)
	_freeze += 1
	return true


## FL_DEBUG_PROBES_BENCH=<frames> (with FL_DEBUG_PROBES_AB=1, or =ssil to
## flip screen-space indirect light instead): the GPU time of frames with the
## thing on and off, interleaved so a busy machine weighs on both alike; and
## the atlas pass's own GPU time on frames that traced probes.
func _bench() -> void:
	var main_vp := get_viewport().get_viewport_rid()
	if not has_meta("bench"):
		set_meta("bench", [[], [], []])
		RenderingServer.viewport_set_measure_render_time(main_vp, true)
		RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)
	var b: Array = get_meta("bench")
	if OS.get_environment("FL_DEBUG_PROBES_AB") == "ssil":
		atmo.env.ssil_enabled = not atmo.env.ssil_enabled
	var bake_ms := RenderingServer.viewport_get_measured_render_time_gpu(_vp.get_viewport_rid())
	if _vp.render_target_update_mode == SubViewport.UPDATE_ONCE or bake_ms > 0.0:
		(b[2] as Array).append([bake_ms, traced, lit_bricks, relit])
	if _brick_queue.is_empty() and _tile_queue.is_empty():
		(b[1 if _ab else 0] as Array).append(RenderingServer.viewport_get_measured_render_time_gpu(main_vp))
	var n := int(OS.get_environment("FL_DEBUG_PROBES_BENCH"))
	if (b[0] as Array).size() >= n and (b[1] as Array).size() >= n and not has_meta("benched"):
		set_meta("benched", true)
		for i in 2:
			var a: Array = b[i]
			a.sort()
			print("PROBES BENCH parity %d: median %.3f ms, mean %.3f ms over %d frames" % [i, a[a.size() / 2], a.reduce(func(x: Variant, y: Variant) -> Variant: return x + y, 0.0) / a.size(), a.size()])
		print("PROBES BENCH atlas pass (ms, tiles traced so far, tiles lit by fires so far, tiles relit for the sun so far): ", b[2])
		get_tree().quit()


# --- the grid -------------------------------------------------------------------------

func _build() -> void:
	_voxels = Texture2DArray.new()
	var blank := Image.create(TILE, TILE * VH, false, Image.FORMAT_R8)
	var layers: Array[Image] = []
	for i in TILES * TILES:
		layers.append(blank)
	_voxels.create_from_images(layers)
	_tile_full.resize(TILES * TILES)
	_tile_dirty.resize(TILES * TILES)
	_brick_dirty.resize(TILES * TILES)
	_vp = _atlas_viewport()
	add_child(_vp)
	var sh := Shader.new()
	sh.code = BAKE_SHADER.replace("__TILE__", "%d.0" % TerrainTexture.TILE).replace("__ROOF_SUN__", "%.2f" % ROOF_SUN)
	_fill_mat = _pass_mat(sh, 0.0)
	_bake_mat = _pass_mat(sh, 1.0)
	_local_mat = _pass_mat(sh, 2.0)
	_fill = _pass_rects(_fill_mat)
	_bake = _pass_rects(_bake_mat)
	_local = _pass_rects(_local_mat)
	_local_dirty.resize(TILES * TILES)
	_light_dirty.resize(TILES * TILES)
	_tile_dug.resize(TILES * TILES)
	_build_occ()
	_set_light()
	_publish()


## The atlas the probes are baked into: drawn only when a pass asks, never
## cleared, so tiles not redrawn keep what they hold.
func _atlas_viewport() -> SubViewport:
	var vp := SubViewport.new()
	vp.name = "ProbeAtlas"
	vp.size = ATLAS
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.use_hdr_2d = false
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return vp


## One pass of the bake shader: `mode` 0 lays blank probes, 1 traces the sun
## and sky, 2 adds the fires' and lamps' light.
func _pass_mat(sh: Shader, mode: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("voxels", _voxels)
	m.set_shader_parameter("map_half", MapDims.HALF)
	m.set_shader_parameter("vsz", _vsz)
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("trench_floor", TrenchNet.FLOOR_Y)
	if _trench_tex:
		m.set_shader_parameter("trench_mask", _trench_tex)
	return m


## The rects one pass draws into the atlas, in the order the passes run.
func _pass_rects(mat: ShaderMaterial) -> _Rects:
	var r := _Rects.new()
	r.material = mat
	_vp.add_child(r)
	return r


## Starts over: every tile with something in it laid, every column written.
func _start(size: int) -> void:
	_ready_size = size
	_tile_bytes.clear()
	_size_tiles()
	for t in TILES * TILES:
		_tile_geo[t] = PackedFloat32Array()
		_tile_structs[t] = null
	_told.clear()
	_told_at.clear()
	_box_cache.clear()
	_tile_full.fill(0)
	_tile_dirty.fill(0)
	_tile_queue.clear()
	_brick_dirty.fill(0)
	_brick_queue.clear()
	_base_drawn = false
	# (a network dug before the probes existed never told them)
	if _trench_tex == null and atmo.trench_net:
		_trench_tex = atmo.trench_net.tex
	for m: ShaderMaterial in [_bake_mat, _fill_mat, _local_mat]:
		m.set_shader_parameter("heights", atmo.deform_tex)
		if _trench_tex:
			m.set_shader_parameter("trench_mask", _trench_tex)
	_local_dirty.fill(0)
	_local_queue.clear()
	_lights.clear()
	_light_dirty.fill(0)
	_light_queue.clear()
	_tile_dug.fill(0)
	var seen := PackedByteArray()
	seen.resize(TILES * TILES)
	for st: Structure in world.structures:
		if is_instance_valid(st) and not st.gone:
			var r := st.radius + 4.0
			var area := Rect2(st.position.x - r, st.position.z - r, r * 2.0, r * 2.0)
			for t in _tiles_in(area):
				seen[t] = 1
			# (as good as told of: laid with the rest)
			var boxes := _packed_boxes(st)
			_box_cache[st.eid] = boxes
			if not boxes.is_empty():
				_told[st.eid] = boxes
				_told_at[st.eid] = area
	for t in TILES * TILES:
		if seen[t]:
			_queue_tile(t)
		_queue_brick(t)


func _requeue_all_bricks() -> void:
	if _ready_size < 0:
		return
	for t in TILES * TILES:
		_queue_brick(t)


func _publish() -> void:
	RenderingServer.global_shader_parameter_set("probe_grid", Vector4(MapDims.HALF, _vsz * 2.0, float(quality) if _vp else 0.0, 0.0))
	RenderingServer.global_shader_parameter_set("probe_mix", Vector4(AO_STRENGTH, BOUNCE_STRENGTH, float(OS.get_environment("FL_DEBUG_PROBES_VIEW")) if OS.has_environment("FL_DEBUG_PROBES_VIEW") else 0.0, _leak_test()))
	if _vp:
		RenderingServer.global_shader_parameter_set("probe_atlas", _vp.get_texture())
		RenderingServer.global_shader_parameter_set("probe_voxels", _voxels)
		RenderingServer.global_shader_parameter_set("probe_occ", _occ_vp.get_texture())


## The pixels' wall test on (1) or off (FL_DEBUG_PROBES_LEAK=0, for a before-and-after).
static func _leak_test() -> float:
	return 0.0 if OS.get_environment("FL_DEBUG_PROBES_LEAK") == "0" else 1.0


## The light now: [to the sun, sun colour, sky colour, the reference the bounce
## is kept relative to, the sun's share of it]. The reference is the light on
## open ground (the sun's at its height, never below a quarter, so a wall facing
## a low sun stays in range, plus the sky's), so the bounce follows the evening
## as it dims and reddens, between traces.
func _light_now() -> Array:
	var sun: DirectionalLight3D = atmo.sun
	var to_sun := sun.global_transform.basis.z.normalized() if sun.is_inside_tree() else sun.basis.z.normalized()
	var d: Dictionary = atmo._d
	var sun_c: Color = (d.sun as Color).srgb_to_linear() * float(d.energy)
	var sky_c: Color = ((d.zenith as Color).lerp(d.horizon as Color, 0.6)).srgb_to_linear() * float(d.ambient)
	var sv := Vector3(sun_c.r, sun_c.g, sun_c.b) * maxf(to_sun.y, 0.25)
	var kv := Vector3(sky_c.r, sky_c.g, sky_c.b)
	var ref := (sv + kv).max(Vector3(0.002, 0.002, 0.002))
	var share := (sv.x + sv.y + sv.z) / (ref.x + ref.y + ref.z)
	return [to_sun, sun_c, sky_c, ref, share]


func _set_light() -> void:
	var l := _light_now()
	var sun_c: Color = l[1]
	var sky_c: Color = l[2]
	_bake_mat.set_shader_parameter("sun_dir", l[0])
	_bake_mat.set_shader_parameter("sun_col", Vector3(sun_c.r, sun_c.g, sun_c.b))
	_bake_mat.set_shader_parameter("sky_col", Vector3(sky_c.r, sky_c.g, sky_c.b))
	_bake_mat.set_shader_parameter("light_ref", l[3])
	_baked_sun = l[0]
	_baked_share = float(l[4])


func _tiles_in(r: Rect2) -> Array[int]:
	var out: Array[int] = []
	var tw := TILE * _vsz
	var x0 := clampi(floori((r.position.x + MapDims.HALF) / tw), 0, TILES - 1)
	var x1 := clampi(floori((r.end.x + MapDims.HALF) / tw), 0, TILES - 1)
	var z0 := clampi(floori((r.position.y + MapDims.HALF) / tw), 0, TILES - 1)
	var z1 := clampi(floori((r.end.y + MapDims.HALF) / tw), 0, TILES - 1)
	for tz in range(z0, z1 + 1):
		for tx in range(x0, x1 + 1):
			out.append(tz * TILES + tx)
	return out


func _mark_area(r: Rect2) -> void:
	for t in _tiles_in(r):
		_queue_tile(t)


func _queue_tile(t: int) -> void:
	if _tile_dirty[t] == 0:
		_tile_dirty[t] = 1
		_tile_queue.append(t)


func _queue_brick(b: int) -> void:
	if _brick_dirty[b] == 0:
		_brick_dirty[b] = 1
		_brick_queue.append(b)


## The tile and its neighbours (whose probes reach into it) are traced again.
## Bricks with nothing in reach are only written as open sky, so a crater out
## in the fields costs nothing.
func _touch_bricks_round(t: int, always := true) -> void:
	var tx := t % TILES
	var tz := t / TILES
	for z in range(maxi(tz - 1, 0), mini(tz + 1, TILES - 1) + 1):
		for x in range(maxi(tx - 1, 0), mini(tx + 1, TILES - 1) + 1):
			var b := z * TILES + x
			if always or _in_reach(b):
				_queue_brick(b)


func _in_reach(b: int) -> bool:
	var bx := b % TILES
	var bz := b / TILES
	for z in range(maxi(bz - 1, 0), mini(bz + 1, TILES - 1) + 1):
		for x in range(maxi(bx - 1, 0), mini(bx + 1, TILES - 1) + 1):
			if _tile_full[z * TILES + x] or _tile_dug[z * TILES + x]:
				return true
	return false


# --- laying the cubes -----------------------------------------------------------------

## Lays tile t's cubes from the structures standing in it. Each byte is a
## cube: how much light it stops (high four bits) and how much it throws back
## (low four, its albedo).
func _lay(t: int) -> void:
	_tile_dirty[t] = 0
	laid += 1
	var tx := t % TILES
	var tz := t / TILES
	var tw := TILE * _vsz
	var ox := tx * tw - MapDims.HALF
	var oz := tz * tw - MapDims.HALF
	var bytes := PackedByteArray()
	bytes.resize(TILE * TILE * VH)
	var geo := _tile_geo[t]
	if geo.is_empty():
		var lf: Landform = world.terrain.landform
		geo.resize(TILE * TILE)
		for z in TILE:
			for x in TILE:
				geo[z * TILE + x] = lf.height(Vector3(ox + (x + 0.5) * _vsz, 0, oz + (z + 0.5) * _vsz))
		_tile_geo[t] = geo
	var structs: Variant = _tile_structs[t]
	if structs == null:
		structs = world.structures_near(Vector3(ox + tw * 0.5, 0, oz + tw * 0.5), _structs_reach())
		_tile_structs[t] = structs
	var any := false
	var trace := OS.has_environment("FL_DEBUG_PROBES_TRACE")
	if _pv != null and not trace:
		var all := PackedFloat32Array()
		for st: Variant in structs:
			if is_instance_valid(st) and not st.gone:
				all.append_array(_boxes_of(st))
		bytes = _pv.call("lay", bytes, all, geo, ox, oz, _vsz, TILE, VH)
		any = _pv.call("hit")
	else:
		for st: Variant in structs:
			if not is_instance_valid(st):
				continue
			var s: Structure = st
			for box: Variant in _boxes(s):
				var took := _rasterize(box, ox, oz, geo, bytes)
				if took:
					any = true
				if trace:
					print("LAY t=%d %s %s %s took=%s" % [t, s.skind, s.position, (box[0] as Transform3D).origin, took])
	if any and OS.has_environment("FL_DEBUG_PROBES_TILES"):
		# FL_DEBUG_PROBES_TILES=<dir>: each laid tile's cubes and ground, for offline study
		var dir := OS.get_environment("FL_DEBUG_PROBES_TILES")
		FileAccess.open(dir.path_join("tile_%d.bin" % t), FileAccess.WRITE).store_buffer(bytes)
		FileAccess.open(dir.path_join("geo_%d.bin" % t), FileAccess.WRITE).store_buffer(geo.to_byte_array())
	var was := _tile_full[t] == 1
	_tile_full[t] = 1 if any else 0
	_tile_bytes[t] = bytes
	if any or was:
		_voxels.update_layer(Image.create_from_data(TILE, TILE * VH, false, Image.FORMAT_R8, bytes), t)
	_touch_bricks_round(t, any or was)


## A structure's boxes as last packed (_packed_boxes), packed now if they
## haven't been.
func _boxes_of(st: Structure) -> PackedFloat32Array:
	var b: Variant = _box_cache.get(st.eid)
	if b == null:
		b = _packed_boxes(st)
		_box_cache[st.eid] = b
	return b


## A structure's boxes (_boxes) as ProbeVoxels lays them: for each, its
## centre, its basis' columns, its half extents fattened as _rasterize does
## (to half a cube the thin way), how much light it stops and its byte.
func _packed_boxes(st: Structure) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for box: Variant in _boxes(st):
		pack_box(box, _vsz, out)
	return out


## One box (as _boxes gives it) packed onto `out` for ProbeVoxels, with cubes
## `vsz` metres across.
static func pack_box(box: Array, vsz: float, out: PackedFloat32Array) -> void:
	var bxf: Transform3D = box[0]
	var half: Vector3 = box[1]
	var e := Vector3(maxf(half.x, vsz * 0.51), maxf(half.y, vsz * 0.51), maxf(half.z, vsz * 0.51))
	var b := bxf.basis.orthonormalized()
	var dens := clampi(roundi(float(box[2]) * 15.0), 1, 15)
	var alb := clampi(roundi(float(box[3]) / 0.8 * 15.0), 1, 15)
	out.append_array([bxf.origin.x, bxf.origin.y, bxf.origin.z, b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, e.x, e.y, e.z, dens, dens * 16 + alb])


## The boxes a structure blocks light with: [world transform of its centre,
## half extents, how much it stops 0..1, albedo]. Its parts, as bullets see
## them, plus what only looks solid: roofs, tree crowns, nets.
func _boxes(st: Structure) -> Array:
	var out := []
	if st.gone:
		return out
	var xf := Transform3D(Basis(Vector3.UP, st.yaw), st.position)
	match st.skind:
		StructureKind.ROOF:
			var h := st.size.y
			# (marked ROOF: the sun trace lets some through, as the game does under a lifted roof)
			out.append([xf * Transform3D(Basis(), Vector3(0, h + 0.15, 0)), Vector3(st.size.x * 0.5 + 0.3, 0.2, st.size.z * 0.5 + 0.3), ROOF, 0.18])
			if st.variant % 2 == 0:
				# pitched: the attic's wedge, as a box two thirds as wide and a third as high
				var long_x := st.size.x >= st.size.z
				var w := minf(st.size.x, st.size.z)
				var rise := w * 0.5 * tan(deg_to_rad(28.0))
				var half := Vector3(st.size.x * 0.5, rise / 3.0, w / 3.0) if long_x else Vector3(w / 3.0, rise / 3.0, st.size.z * 0.5)
				out.append([xf * Transform3D(Basis(), Vector3(0, h + 0.35 + rise / 3.0, 0)), half, ROOF, 0.18])
			return out
		StructureKind.TREE:
			if not st.burnt and (st.variant & 16) == 0:  # (a bare snag has no crown to shade by)
				# the crown, as TreeModels.tree_model grows it: a fir's cone in two
				# tiers, a field tree's broad dome, an orchard tree's small one
				var v := st.variant & 15
				if v == 2 or (v != 1 and (st.eid * 2654435761) % 100 < 34):
					out.append([xf * Transform3D(Basis(), Vector3(0, 5.0, 0)), Vector3(2.4, 2.0, 2.4), FOLIAGE, 0.1])
					out.append([xf * Transform3D(Basis(), Vector3(0, 9.0, 0)), Vector3(1.4, 2.0, 1.4), FOLIAGE, 0.1])
				elif v == 1:
					out.append([xf * Transform3D(Basis(), Vector3(0, 3.3, 0)), Vector3(1.8, 1.4, 1.8), FOLIAGE, 0.1])
				else:
					out.append([xf * Transform3D(Basis(), Vector3(0, 5.4, 0)), Vector3(3.0, 2.8, 3.0), FOLIAGE, 0.1])
		StructureKind.CAMO_NET:
			out.append([xf * Transform3D(Basis(), Vector3(0, 2.0, 0)), Vector3(maxf(st.size.x, 4.0) * 0.5, 0.15, maxf(st.size.z, 4.0) * 0.5), 0.55, 0.14])
			return out
		StructureKind.WIRE, StructureKind.MINES:
			return out
	for p: Dictionary in st.parts:
		if not st.door_shut and p.get("door", false):
			continue  # (a client keeps the leaf among the parts: it swung open)
		var s: Vector3 = p.s
		var top: float = (p.p as Vector3).y + s.y * 0.5
		if s.y < 0.05 or top < 0.35:
			# a floor slab, a kerb, a doorstep: the ground, as far as the sky is
			# concerned (laid as cubes, it would shut out the lower half of every
			# room and leave the sky's own ground half counted twice)
			continue
		var col: Color = p.get("color", Color(0.5, 0.5, 0.5))
		out.append([xf * Transform3D(Basis(Vector3.UP, float(p.get("r", 0.0))), p.p), s * 0.5, 1.0, col.srgb_to_linear().get_luminance()])
	return out


## Lays one box into the tile's bytes; true if any cube took it.
func _rasterize(box: Array, ox: float, oz: float, geo: PackedFloat32Array, bytes: PackedByteArray) -> bool:
	var bxf: Transform3D = box[0]
	var half: Vector3 = box[1]
	# a thin wall still fills the cubes it passes through, but a window in it
	# stays open: only the thin way is fattened to a cube
	var e := Vector3(maxf(half.x, _vsz * 0.51), maxf(half.y, _vsz * 0.51), maxf(half.z, _vsz * 0.51))
	var b := bxf.basis.orthonormalized()
	var inv := b.transposed()
	var reach := absf(b.x.x) * e.x + absf(b.y.x) * e.y + absf(b.z.x) * e.z
	var reach_z := absf(b.x.z) * e.x + absf(b.y.z) * e.y + absf(b.z.z) * e.z
	var reach_y := absf(b.x.y) * e.x + absf(b.y.y) * e.y + absf(b.z.y) * e.z
	var c := bxf.origin
	var x0 := maxi(floori((c.x - reach - ox) / _vsz), 0)
	var x1 := mini(floori((c.x + reach - ox) / _vsz), TILE - 1)
	var z0 := maxi(floori((c.z - reach_z - oz) / _vsz), 0)
	var z1 := mini(floori((c.z + reach_z - oz) / _vsz), TILE - 1)
	if x0 > x1 or z0 > z1:
		return false
	var dens := clampi(roundi(float(box[2]) * 15.0), 1, 15)
	var alb := clampi(roundi(float(box[3]) / 0.8 * 15.0), 1, 15)
	var code := dens * 16 + alb
	var hit := false
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var g: float = geo[z * TILE + x]
			var y0 := maxi(floori((c.y - reach_y - g) / _vsz), 0)
			var y1 := mini(floori((c.y + reach_y - g) / _vsz), VH - 1)
			if y0 > y1:
				continue
			var px := ox + (x + 0.5) * _vsz
			var pz := oz + (z + 0.5) * _vsz
			for y in range(y0, y1 + 1):
				var l := inv * (Vector3(px, g + (y + 0.5) * _vsz, pz) - c)
				if absf(l.x) > e.x or absf(l.y) > e.y or absf(l.z) > e.z:
					continue
				var i := (y * TILE + z) * TILE + x
				if (bytes[i] >> 4) < dens:
					bytes[i] = code
				hit = true
	return hit


# --- tracing the probes ---------------------------------------------------------------

## Traces the next few tiles of probes, nearest the camera first, once every
## tile is laid (a probe traced through half-laid cubes would only need doing
## again).
func _bake_some() -> void:
	if not _tile_queue.is_empty() and _base_drawn:
		return
	var fill_rects: Array[Rect2] = []
	var bake_rects: Array[Rect2] = []
	if not _base_drawn:
		# the heights the columns stand on, once, and every column open sky
		_base_drawn = true
		fill_rects.append(Rect2(Vector2.ZERO, Vector2(ATLAS)))
	_queue_bricks(fill_rects, bake_rects)
	_queue_relights(bake_rects)
	var local_rects := _queue_locals()
	if fill_rects.is_empty() and bake_rects.is_empty() and local_rects.is_empty():
		if OS.has_environment("FL_DEBUG_PROBES") and _brick_queue.is_empty() and not has_meta("dumped"):
			# FL_DEBUG_PROBES=<png>: the atlas, once everything is traced
			set_meta("dumped", true)
			_vp.get_texture().get_image().save_png(OS.get_environment("FL_DEBUG_PROBES"))
			print("PROBES traced=%d laid=%d atlas saved" % [traced, laid])
		return
	(_fill as _Rects).rects = fill_rects
	(_bake as _Rects).rects = bake_rects
	(_local as _Rects).rects = local_rects
	_fill.queue_redraw()
	_bake.queue_redraw()
	_local.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## The next bricks to trace near the camera (their sky and bounce, and the
## heights their columns stand on) into `bake_rects`; those out of reach are
## only filled as open sky (`fill_rects`).
func _queue_bricks(fill_rects: Array[Rect2], bake_rects: Array[Rect2]) -> void:
	if not _tile_queue.is_empty() or _brick_queue.is_empty():
		return
	_sort_bricks(_brick_queue)
	var n := BAKES_PER_FRAME_WEB if OS.has_feature("web") else BAKES_PER_FRAME
	if not world.loaded:
		n *= LOADING_BAKES  # (behind the loading screen: the frames are long anyway)
	while not _brick_queue.is_empty():
		var b: int = _brick_queue.pop_front()
		_brick_dirty[b] = 0
		var traced_now := _in_reach(b)
		var bx := (b % TILES) * BRICK
		var bz := (b / TILES) * BRICK
		for block in 2:
			for layer in LAYERS:
				var r := Rect2(layer * P + bx, block * P + bz, BRICK, BRICK)
				if traced_now:
					bake_rects.append(r)
				else:
					fill_rects.append(r)
		# and the heights its columns stand on (a crater or trench may have moved them)
		(bake_rects if traced_now else fill_rects).append(Rect2(bx, 2 * P + bz, BRICK, BRICK))
		if traced_now:
			traced += 1
			n -= 1
			# (the cubes round it changed: so may what its lights reach)
			if _lit_near(b):
				_queue_local(b)
			if n <= 0:
				break


## Bricks whose lights changed, relit (the bounce layer only) into `bake_rects`.
func _queue_relights(bake_rects: Array[Rect2]) -> void:
	if not _tile_queue.is_empty() or not _brick_queue.is_empty() or not _base_drawn:
		return
	var m := BAKES_PER_FRAME_WEB if OS.has_feature("web") else RELIGHT_PER_FRAME
	while not _light_queue.is_empty() and m > 0:
		var b: int = _light_queue.pop_front()
		_light_dirty[b] = 0
		if not _in_reach(b):
			continue
		relit += 1
		m -= 1
		for layer in LAYERS:
			bake_rects.append(Rect2(layer * P + (b % TILES) * BRICK, P + (b / TILES) * BRICK, BRICK, BRICK))


## Bricks to relight by the lamps near them (the local pass): their rects.
func _queue_locals() -> Array[Rect2]:
	var local_rects: Array[Rect2] = []
	# The local pass reads the same occluders, not the sky/bounce atlas.
	# During deployment don't make a lamp at the FOB wait for the far coast.
	if _tile_queue.is_empty() and (_brick_queue.is_empty() or not world.loaded) and _base_drawn:
		if not world.loaded:
			_sort_bricks(_local_queue)
		var m := 0
		while not _local_queue.is_empty() and m < LOCAL_PER_FRAME:
			var b: int = _local_queue.pop_front()
			_local_dirty[b] = 0
			lit_bricks += 1
			m += 1
			for layer in range(1, LAYERS):
				local_rects.append(Rect2(layer * P + (b % TILES) * BRICK, 2 * P + (b / TILES) * BRICK, BRICK, BRICK))
	return local_rects


# --- vehicles and men: the occlusion map round the camera -----------------------------

func _build_occ() -> void:
	_occ_vp = SubViewport.new()
	_occ_vp.name = "ProbeOccluders"
	_occ_vp.size = Vector2i(OCC_SIZE, OCC_SIZE)
	_occ_vp.disable_3d = true
	_occ_vp.transparent_bg = false
	_occ_vp.use_hdr_2d = false
	_occ_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_occ_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_occ_vp)
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.size = Vector2(OCC_SIZE, OCC_SIZE)
	_occ_vp.add_child(bg)
	_occ = _Occ.new()
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = OCC_SHADER
	m.shader = sh
	_occ.material = m
	_occ_vp.add_child(_occ)


## The vehicles and men round the camera, as soft footprints: [centre (texels),
## yaw, half size of the box drawn (texels), how much they shut out, the
## footprint's share of the box (the rest is its soft edge)].
func _draw_occluders() -> void:
	if _occ == null:
		return
	var f: Vector3 = world.cam.focus_pos if world.cam else Vector3.ZERO
	var tx := OCC_SPAN / OCC_SIZE
	# (snapped to whole texels, so a footprint doesn't shimmer as the camera pans)
	var c := Vector2(roundf(f.x / tx) * tx, roundf(f.z / tx) * tx)
	var k := OCC_SIZE / OCC_SPAN
	var half := OCC_SPAN * 0.5
	var mid := Vector2(half, half) * k
	var out: Array = (_occ as _Occ).items
	out.clear()
	for v in world.vehicles:
		if not is_instance_valid(v) or v.gone:
			continue
		var veh: Vehicle = v
		var d := Vector2(veh.position.x - c.x, veh.position.z - c.y)
		if absf(d.x) > half + 6.0 or absf(d.y) > half + 6.0:
			continue
		var fp := vehicle_print(veh._hull_size(), veh.position.y - world.ground_y(veh.position))
		if not fp.is_empty():
			out.append([d * k + mid, veh.rotation.y, (fp[0] as Vector2) * k, fp[1], fp[2]])
	for s in world.soldiers_near(Vector3(c.x, 0.0, c.y), half * 1.42):
		var man: Soldier = s
		if not is_instance_valid(man) or man.gone:
			continue
		var d := Vector2(man.position.x - c.x, man.position.z - c.y)
		if absf(d.x) > half + 1.0 or absf(d.y) > half + 1.0:
			continue
		var fp := man_print(man.posture == Soldier.Post.PRONE or man.life != Soldier.Life.ALIVE, man.posture == Soldier.Post.CROUCH)
		out.append([d * k + mid, man.rotation.y, (fp[0] as Vector2) * k, fp[1], fp[2]])
	occluders = out.size()
	_occ.queue_redraw()
	RenderingServer.global_shader_parameter_set("probe_occ_rect", Vector4(c.x, c.y, 1.0 / OCC_SPAN, 1.0))


## A hull's footprint, its size (x wide, y high, z long) standing `up` metres
## off the ground: [half the box drawn (metres), how much it shuts out, the
## hull's share of the box]. Its pad of soft shade grows with its height, from
## a metre round a car to a metre and a half round a tank; one off the ground shades less, and
## a helicopter in the air none ([]).
static func vehicle_print(size: Vector3, up: float) -> Array:
	if up > 4.0:
		return []
	var pad := clampf(size.y * 0.5, 1.0, 1.5)
	var hb := Vector2(size.x * 0.5 + pad, size.z * 0.5 + pad)
	return [hb, OCC_VEHICLE * (1.0 - maxf(up, 0.0) / 4.0), Vector2(size.x * 0.5, size.z * 0.5) / hb]


## A man's: a faint disc round his feet standing (fainter crouched), a longer,
## fainter patch along him lying down (prone, wounded or dead).
static func man_print(lying: bool, crouched: bool) -> Array:
	if lying:
		return [Vector2(0.75, 1.4), OCC_MAN * 0.7, Vector2(0.33, 0.64)]
	return [Vector2(0.85, 0.85), OCC_MAN * (0.8 if crouched else 1.0), Vector2(0.25, 0.25)]


## Draws the footprints it's given: each a box (UV 0..1 over it) the shader
## softens past its inner part.
class _Occ extends Node2D:
	var items: Array = []
	var white: Texture2D

	func _draw() -> void:
		if white == null:
			var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			img.fill(Color.WHITE)
			white = ImageTexture.create_from_image(img)
		for it: Array in items:
			var h: Vector2 = it[2]
			var f: Vector2 = it[4]
			# (a yaw turns +z toward +x; on the map +z is down, so the turn is the other way)
			draw_set_transform(it[0], -float(it[1]), Vector2.ONE)
			draw_texture_rect(white, Rect2(-h, h * 2.0), false, Color(float(it[3]), f.x, f.y, 1.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Multiplied into the white map: 1 - strength under the footprint, the
## footprint a rounded box (corners of half a metre or so, a man's a disc), its
## shade darkest along the contact line under tracks, wheels and boots and
## falling away smoothly across its pad, so from the camera it reads as a soft
## contact shadow, not a decal. Worked in pads: the pad is the unit across the
## box both ways, whatever its size.
const OCC_SHADER := """
shader_type canvas_item;
render_mode blend_mul;

void fragment() {
	vec2 f = COLOR.gb;  // the footprint's share of the box drawn, each way
	vec2 pad = max(vec2(1.0) - f, vec2(0.001));
	vec2 p = abs(UV * 2.0 - 1.0) / pad;  // from the middle, in pads
	vec2 h = f / pad;  // the footprint's half size, in pads
	float r = min(0.4, min(h.x, h.y));  // its corners' radius
	vec2 q = p - h + r;
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;  // out from its edge, in pads
	float w = d <= 0.0 ? 1.0 : exp(-3.0 * d) * (1.0 - smoothstep(0.6, 1.0, d));
	COLOR = vec4(vec3(1.0 - COLOR.r * w), 1.0);
}
"""


## Looks at the lights in the probe_light group: the nearest LOCAL_MAX to the
## camera, at their steady brightness, go to the tracer, and the tiles round any
## that came, went, moved or changed are queued to have their glow traced again.
func _gather_lights() -> void:
	if _local_mat == null or _ready_size < 0:
		return
	var f: Vector3 = world.cam.focus_pos if world and world.cam else Vector3.ZERO
	var now := _nearest_lights(f)
	_queue_changed(now)
	_lights = now
	_send_lights()


## The nearest LOCAL_MAX lights in the probe_light group to `f`, at their
## steady brightness (the flicker averaged out), by instance id:
## [position, brightness, colour, reach, clear radius].
func _nearest_lights(f: Vector3) -> Dictionary:
	var found: Array = []
	for n: Node in get_tree().get_nodes_in_group(&"probe_light"):
		var l := n as OmniLight3D
		if l == null or not l.is_inside_tree():
			continue
		var id := l.get_instance_id()
		var e := l.light_energy  # (the browser hides fires' lights, but not their glow)
		# (the flicker averaged out: what's left is the fire's steady glow)
		var avg: float = lerpf(float(_light_ema.get(id, e)), e, 0.35)
		_light_ema[id] = avg
		if avg < 0.05:
			continue
		var p := l.global_position
		# what's burning (a fire's flames fill its box: FireViews.make_fire) doesn't stand
		# in its own light's way
		var clear := 1.5
		var host := l.get_parent()
		if host and host.has_meta("ext"):
			var ext: Vector3 = host.get_meta("ext")
			clear = maxf(clear, maxf(ext.x, ext.z) + 1.0)
		found.append([p.distance_squared_to(f), id, p, avg, l.light_color, minf(l.omni_range * LOCAL_REACH, LOCAL_FAR), clear])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	found.resize(mini(found.size(), LOCAL_MAX))
	var now := {}
	for x: Array in found:
		now[x[1]] = [x[2], x[3], x[4], x[5], x[6]]
	for id: int in _light_ema.keys():
		if not is_instance_id_valid(id):
			_light_ema.erase(id)
	return now


## Queues the tiles round every light that came, went, moved or changed since
## the last look; a light near enough the same keeps what the tracer has.
func _queue_changed(now: Dictionary) -> void:
	# what changed: lights gone, come, moved a metre, or a quarter brighter or dimmer
	for id: int in _lights:
		if not now.has(id):
			_queue_lit(_lights[id])
	for id: int in now:
		var a: Array = now[id]
		if _lights.has(id):
			var o: Array = _lights[id]
			if (a[0] as Vector3).distance_to(o[0]) < 1.0 and absf(float(a[1]) - float(o[1])) < 0.25 * maxf(float(o[1]), 0.2):
				now[id] = o  # (near enough the same: the tracer keeps what it has)
				continue
			_queue_lit(o)
		_queue_lit(a)


## The lights as the local pass reads them (positions with reach, colours
## times brightness with the clear radius).
func _send_lights() -> void:
	var pos := PackedVector4Array()
	var col := PackedVector4Array()
	pos.resize(LOCAL_MAX)
	col.resize(LOCAL_MAX)
	var i := 0
	for id: int in _lights:
		var a: Array = _lights[id]
		var p: Vector3 = a[0]
		var c: Color = (a[2] as Color).srgb_to_linear()
		pos[i] = Vector4(p.x, p.y, p.z, float(a[3]))
		col[i] = Vector4(c.r * float(a[1]), c.g * float(a[1]), c.b * float(a[1]), float(a[4]))
		i += 1
	_local_mat.set_shader_parameter("lights", pos)
	_local_mat.set_shader_parameter("light_cols", col)
	_local_mat.set_shader_parameter("light_count", i)
	if OS.has_environment("FL_DEBUG_PROBES_TRACE"):
		print("PROBES lights=%d queued=%d lit=%d %s" % [i, _local_queue.size(), lit_bricks, pos.slice(0, i)])


## The tiles a light's glow reaches.
func _queue_lit(a: Array) -> void:
	var p: Vector3 = a[0]
	var r: float = a[3]
	for t in _tiles_in(Rect2(p.x - r, p.z - r, r * 2.0, r * 2.0)):
		_queue_local(t)


func _queue_local(b: int) -> void:
	if _local_dirty[b] == 0:
		_local_dirty[b] = 1
		_local_queue.append(b)


## Does any light's glow reach tile b?
func _lit_near(b: int) -> bool:
	var tw := TILE * _vsz
	var r := Rect2((b % TILES) * tw - MapDims.HALF, (b / TILES) * tw - MapDims.HALF, tw, tw)
	for id: int in _lights:
		var a: Array = _lights[id]
		var p: Vector3 = a[0]
		if r.grow(float(a[3])).has_point(Vector2(p.x, p.z)):
			return true
	return false


## The camera's own tiles first: what the player is looking at fills in first.
func _sort_bricks(queue: Array[int]) -> void:
	if world.cam == null or queue.size() < 2:
		return
	var f: Vector3 = world.cam.focus_pos
	var tw := TILE * _vsz
	var fc := Vector2((f.x + MapDims.HALF) / tw - 0.5, (f.z + MapDims.HALF) / tw - 0.5)
	queue.sort_custom(func(a: int, b: int) -> bool:
		return Vector2(a % TILES, a / TILES).distance_squared_to(fc) < Vector2(b % TILES, b / TILES).distance_squared_to(fc))


## Draws the rectangles it's given, nothing else: the shader works out which
## probe each pixel is from where it is.
class _Rects extends Node2D:
	var rects: Array[Rect2] = []

	func _draw() -> void:
		for r in rects:
			draw_rect(r, Color.WHITE)


# --- the shaders ------------------------------------------------------------------------

static func _ensure_globals() -> void:
	# (the mark is kept on the engine, as long-lived as the renderer's globals
	# themselves: a static here is put back between unit tests, and adding one
	# twice is an error)
	if Engine.has_meta(&"probe_globals"):
		return
	Engine.set_meta(&"probe_globals", true)
	# (added here rather than in project.godot: they're this file's alone, and
	# the mark keeps a second battle from adding them again)
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color(0.5, 0.5, 0.5, 1.0))
	RenderingServer.global_shader_parameter_add(&"probe_atlas", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, ImageTexture.create_from_image(img))
	RenderingServer.global_shader_parameter_add(&"probe_grid", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(512, 2, 0, 0))
	RenderingServer.global_shader_parameter_add(&"probe_mix", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 1, 0, 1))
	var blank := Image.create(1, 1, false, Image.FORMAT_R8)
	var arr := Texture2DArray.new()
	arr.create_from_images([blank])
	RenderingServer.global_shader_parameter_add(&"probe_voxels", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2DARRAY, arr)
	RenderingServer.global_shader_parameter_add(&"probe_ref", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 1, 1, 1))
	var white := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	RenderingServer.global_shader_parameter_add(&"probe_occ", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, ImageTexture.create_from_image(white))
	RenderingServer.global_shader_parameter_add(&"probe_occ_rect", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 0, 0))
	for n: StringName in ROOM_GLOBALS:
		RenderingServer.global_shader_parameter_add(n, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)


const ROOM_GLOBALS: Array[StringName] = [&"probe_room_a", &"probe_room_a_at", &"probe_room_b", &"probe_room_b_at"]
const ROOMS_NEAR := 12.0  # a house this near a man in person has its rooms lit from inside alone (m)
static var _rooms_set: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]


## The rooms round `at`, for pixel.gdshaderinc's probe_indoors: the two nearest
## houses under a roof (a house and its wing), or none when nobody is there in
## person: from above, the roofs off, the cubes' steps are too small to see.
static func light_rooms(w: World, at: Vector3, person: bool) -> void:
	var near: Array = []
	if person:
		for st: Structure in w.structures_near(at, ROOMS_NEAR):
			if st.skind == StructureKind.ROOF:
				var q := Basis(Vector3.UP, st.yaw).inverse() * (at - st.position)
				near.append([Vector2(maxf(absf(q.x) - st.size.x * 0.5, 0.0), maxf(absf(q.z) - st.size.z * 0.5, 0.0)).length(), st.eid, room_of(st)])
	GlassSheen.show(not near.is_empty() and level() > 0)
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for i in 2:
		var room: Array = near[i][2] if i < near.size() else [Vector4.ZERO, Vector4.ZERO]
		for j in 2:
			var v: Vector4 = room[j]
			if _rooms_set[i * 2 + j] != v:
				_rooms_set[i * 2 + j] = v
				_ensure_globals()
				RenderingServer.global_shader_parameter_set(ROOM_GLOBALS[i * 2 + j], v)


## The room under a house's roof, as the shader has it.
static func room_of(roof: Structure) -> Array:
	return [Vector4(roof.position.x, roof.position.z, roof.size.x * 0.5, roof.size.z * 0.5),
		Vector4(cos(roof.yaw), sin(roof.yaw), roof.position.y, roof.position.y + roof.size.y)]


## The skinned soldiers' imported StandardMaterial3D (SkinnedRifleman), as a
## shader that does what it did and reads the probes too: a man in a room, in a
## wood or under the eaves takes the same shade and bounce as the walls and
## ground round him (and his kit reflects the room, not the sky). Godot's own
## light, as before: only the probes' terms are added.
const SKIN_SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D texture_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D texture_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D texture_emission : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
// CLOUD_SHADOW

void fragment() {
	ALBEDO = albedo.rgb * texture(texture_albedo, UV).rgb;
	NORMAL_MAP = texture(texture_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.25;
	ROUGHNESS = 0.85;
	EMISSION = texture(texture_emission, UV).rgb;
	// CLOUD_FRAGMENT cloud_sun((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)
}
"""
static var _skin_shader: Shader

## The procedural men's flat colours (SoldierModel's Res.mat parts: uniforms,
## faces, kit not on the shared surfaces), the same way: a StandardMaterial3D
## with a colour, a roughness and perhaps a glow, plus the probes' terms.
const FLAT_SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.9;
uniform float metallic = 0.0;
uniform vec3 emission : source_color = vec3(0.0);
// CLOUD_SHADOW

void fragment() {
	ALBEDO = albedo.rgb;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = 0.5;
	EMISSION = emission;
	// CLOUD_FRAGMENT cloud_sun((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)
}
"""
static var _flat_shader: Shader
static var _flat := {}  # StandardMaterial3D -> its probe-reading twin


static func skin_material(m: StandardMaterial3D) -> ShaderMaterial:
	if _skin_shader == null:
		# (through CloudShadow, as the world's surfaces are: the sun cut in a room
		# and the fill light shut out with the sky, as well as the clouds' shade)
		_skin_shader = CloudShadow.make(Mats.man_shader(SKIN_SHADER), CloudShadow.PROBES)
	var s := ShaderMaterial.new()
	s.shader = _skin_shader
	s.set_shader_parameter("albedo", m.albedo_color)
	s.set_shader_parameter("texture_albedo", m.albedo_texture)
	s.set_shader_parameter("texture_normal", m.normal_texture)
	s.set_shader_parameter("texture_emission", m.emission_texture)
	return s


## Every plain StandardMaterial3D under `root` (opaque, lit, untextured) swapped
## for its twin that reads the probes, so a machine gunner or an officer in a
## room or a wood takes its shade as the riflemen do. Shared materials are
## swapped once and their twins shared too.
static func probe_surfaces(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.material_override:
			var o := _flat_twin(mi.material_override)
			if o:
				mi.material_override = o
			continue
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.get_surface_override_material(i)
			if src == null:
				src = mi.mesh.surface_get_material(i)
			var t := _flat_twin(src)
			if t:
				mi.set_surface_override_material(i, t)


static func _flat_twin(m: Material) -> ShaderMaterial:
	var sm := m as StandardMaterial3D
	if sm == null or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL \
			or sm.albedo_texture != null or sm.vertex_color_use_as_albedo or sm.cull_mode != BaseMaterial3D.CULL_BACK:
		return null
	if _flat.has(sm):
		return _flat[sm]
	if _flat_shader == null:
		_flat_shader = CloudShadow.make(Mats.man_shader(FLAT_SHADER), CloudShadow.PROBES)
	var t := ShaderMaterial.new()
	t.shader = _flat_shader
	t.set_shader_parameter("albedo", sm.albedo_color)
	t.set_shader_parameter("roughness", sm.roughness)
	t.set_shader_parameter("metallic", sm.metallic)
	var e := Color(0, 0, 0)
	if sm.emission_enabled:
		e = sm.emission * sm.emission_energy_multiplier
	t.set_shader_parameter("emission", Vector3(e.r, e.g, e.b))
	_flat[sm] = t
	return t


## A surface shader (one CloudShadow makes with its PROBES flag) taking its
## skylight and bounce from the probes: the reads go in among its uniforms,
## the use at the end of its fragment(), with the albedo and normal final.
static func inject(src: String) -> String:
	_ensure_globals()
	var out := src.replace("// CLOUD_SHADOW", _pixel() + "\n// CLOUD_SHADOW")
	return out.replace("// CLOUD_FRAGMENT ", PIXEL_USE + "\t// CLOUD_FRAGMENT ")


## The same for grass, ferns and undergrowth, once a vertex: they cover most of
## a wood's floor and a field, drawn many times over, so a per-pixel read
## would cost far more than it shows. Each blade takes the probes' term at its
## own position, as if it faced up (a meadow's blades see the sky over it):
## under the crowns they're shaded and tinted green like the ground under them.
const VERTEX_USE := """
	probe_v_k = 1.0;
	probe_v_e = vec3(0.0);
	probe_v_t = vec3(1.0);
#ifdef PROBE_V_SKIP
	if (probe_grid.z > 0.5 && !(PROBE_V_SKIP)) {
#else
	if (probe_grid.z > 0.5) {
#endif
		float probe_vm0;
		vec4 probe_vsh;
		vec3 probe_vlb;
		float probe_vleaf;
		vec4 probe_vk = probe_light((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, vec3(0.0, 1.0, 0.0), probe_vm0, probe_vsh, probe_vlb, probe_vleaf);
		probe_v_k = probe_vk.x;
		probe_v_e = probe_vk.yzw;
		probe_v_t = probe_canopy(probe_vk.x, probe_vleaf);
	}
"""
## (CloudShadow.PROBES_MAP) The same term read off GrassLight's maps where
## they reach, the probes themselves beyond (VERTEX_USE's body). A shader
## that defines PROBE_V_AT (a vec3 in vertex()) reads them there instead of
## at each corner: a tuft's own place, the same for all its corners.
const VERTEX_MAP_USE := """
	probe_v_k = 1.0;
	probe_v_e = vec3(0.0);
	probe_v_t = vec3(1.0);
#ifdef PROBE_V_AT
	vec2 probe_guv = (PROBE_V_AT.xz - grass_light_rect.xy) / max(grass_light_rect.z, 1.0);
#else
	vec2 probe_guv = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - grass_light_rect.xy) / max(grass_light_rect.z, 1.0);
#endif
	bool probe_mapped = grass_light_rect.w > 0.5 && all(greaterThan(probe_guv, vec2(0.002))) && all(lessThan(probe_guv, vec2(0.998)));
#ifdef PROBE_V_SKIP
	if (probe_mapped && !(PROBE_V_SKIP)) {
#else
	if (probe_mapped) {
#endif
		vec4 probe_ga = textureLod(grass_light_a, probe_guv, 0.0);
		vec4 probe_gb = textureLod(grass_light_b, probe_guv, 0.0);
		probe_v_k = probe_ga.r;
		probe_v_e = vec3(probe_ga.g, probe_ga.b, probe_gb.g);
		probe_v_t = mix(vec3(1.0), PROBE_CANOPY, probe_gb.r);
	} else
"""
const VERTEX_MAP_GLOBALS := """global uniform sampler2D grass_light_a : filter_linear, repeat_disable;
global uniform sampler2D grass_light_b : filter_linear, repeat_disable;
global uniform sampler2D grass_light_c : filter_linear, repeat_disable;
global uniform vec4 grass_light_rect;
"""
const VERTEX_FRAGMENT := """probe_fill = probe_v_k;
	probe_room = 0.0;
	ALBEDO *= probe_v_t;
	AO *= probe_v_k;
	EMISSION += ALBEDO * probe_v_e;
"""


## (CloudShadow.PROBES_SPLIT) The ground's probes in two halves: probe_parts
## once a vertex of its grid, probe_finish once a pixel with the pixel's own
## facing (see pixel.gdshaderinc). The probes are 2 m apart and the grid's
## nearest level half a metre, so the reads come out the same, for a vertex in
## place of each of the two million pixels the ground covers: 0.64 ms of an M4
## Pro's frame at Cinematic. (All of it once a vertex saved twice that, but
## the share of sky wants the pixel's own facing: crevices and the ground under
## trees went flat.)
const VERTEX_S_USE := """
	probe_v0 = vec4(0.5, 0.5, 0.5, 1.0);
	probe_v1 = vec4(0.0, 0.0, 0.0, 1.0);
	probe_v2 = vec4(0.0);
	probe_v3 = vec4(1.0, 0.0, 0.0, 0.0);
	if (probe_grid.z > 0.5) {
		probe_parts((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz), probe_v0, probe_v1, probe_v2, probe_v3);
	}
"""
const VERTEX_S_GLOBALS := """varying vec4 probe_v0;
varying vec4 probe_v1;
varying vec4 probe_v2;
varying vec4 probe_v3;
"""


static func inject_split(src: String) -> String:
	_ensure_globals()
	var out := src.replace("// CLOUD_SHADOW", _pixel() + VERTEX_S_GLOBALS + "// CLOUD_SHADOW")
	var at := out.find("void vertex() {")
	assert(at >= 0, "a shader reading the probes per vertex has a vertex()")
	var depth := 0
	var i := out.find("{", at)
	while i < out.length():
		var ch := out[i]
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				break
		i += 1
	out = out.substr(0, i) + VERTEX_S_USE + out.substr(i)
	var whole := "vec4 probe_k = probe_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, probe_n, probe_m0, probe_sh, probe_lb, probe_leaf);"
	assert(PIXEL_USE.contains(whole), "PIXEL_USE calls probe_light as inject_split expects")
	var use := PIXEL_USE.replace(whole, "vec4 probe_k = probe_finish((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, probe_n, probe_v0, probe_v1, probe_v2, probe_v3, probe_m0, probe_sh, probe_leaf);")
	return out.replace("// CLOUD_FRAGMENT ", use + "\t// CLOUD_FRAGMENT ")


static func _pixel() -> String:
	return PIXEL.replace("__LOCAL__", "%.2f" % LOCAL_STRENGTH).replace("__OCC_HEIGHT__", "%.2f" % OCC_HEIGHT)


static func inject_vertex(src: String, mapped := false) -> String:
	_ensure_globals()
	if mapped:
		GrassLight._ensure_globals()
	# (a shader defining PROBE_V_LOCAL keeps them as locals of its own, in
	# vertex() and fragment() both, and hands them on itself; it may mark where
	# in vertex() they're worked out with `// PROBE_V_HERE`)
	var local := src.contains("#define PROBE_V_LOCAL")
	var out := src.replace("// CLOUD_SHADOW", _pixel() + (VERTEX_MAP_GLOBALS if mapped else "") + ("" if local else """varying float probe_v_k;
varying vec3 probe_v_e;
varying vec3 probe_v_t;
""") + "// CLOUD_SHADOW")
	# at the end of vertex(), where the blade stands where it's drawn
	var at := out.find("void vertex() {")
	assert(at >= 0, "a shader reading the probes per vertex has a vertex()")
	var depth := 0
	var i := out.find("{", at)
	while i < out.length():
		var ch := out[i]
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				break
		i += 1
	var use := VERTEX_USE
	if mapped:
		# (the map where it reaches, else the probes as before: VERTEX_USE's
		# own resets run again, harmlessly, ahead of its body)
		use = VERTEX_MAP_USE + "\t{" + VERTEX_USE + "\t}\n"
	var here := out.find("// PROBE_V_HERE", at)
	if here >= 0 and here < i:
		i = here
	out = out.substr(0, i) + use + out.substr(i)
	return out.replace("// CLOUD_FRAGMENT ", VERTEX_FRAGMENT + "	// CLOUD_FRAGMENT ")


## What a pixel does with the probes round it. A probe keeps the share of sky
## it sees (m0) and the mean direction it sees it in, weighted by how much it
## sees (m1): the first two spherical-harmonic bands of its view. With only
## those two bands, the share a surface facing n sees, weighted by the cosine
## as light falls, comes out as m0 + 2 m1.n (half the sky over flat ground: 1
## facing up, 1/2 facing sideways, 0 facing down, as it should). That's what
## Low does. High hands the same eight numbers, its normal and where it stands
## between the probes to a tiny network (10 inputs, 16 hidden, 1 out: 176
## multiply-adds and 16 tanh a pixel) trained offline against sky occlusion
## traced from every pixel itself (ground, wall faces and roof tops): on two
## towns it hadn't seen it came within 0.09 of the traced answer where the
## formula came within 0.12 (see the pull request). Its weights are below,
## fitted with numpy on dumps of the cubes (FL_DEBUG_PROBES_TILES). What a pixel doesn't see is lit by the
## bounce, the mean light off whatever is in the way. Reads are offset 0.6 of a
## probe out along the normal (the air in front of a wall, not the wall), and
## fade out above the top probes and at the map's edge.
static var PIXEL: String = preload("res://scripts/shaders/light_probes/pixel.gdshaderinc").code

static var PIXEL_USE: String = preload("res://scripts/shaders/light_probes/pixel_use.gdshaderinc").code

## Traces the probes: one pixel of the atlas is one probe's visibility (top
## block), bounce (middle) or the height its column stands on (bottom), and
## the pixel works out which from where it is. mode 0 writes open sky (and the
## heights) without tracing anything.
##
## A ray steps 0.9 of a cube at a time out to 16 cubes. Through a cube it loses
## the share the cube stops; under the ground it ends, and the ground counts
## as in the way only if the ray was climbing (a bank, a crater's rim, the
## hillside above: ground standing above the probe's horizon) or has something
## over it (a floor under a roof). Ground below the horizon is the sky's own
## lower half, which already lights everything: counted again, every slope
## would glow with a bounce off the ground beside it.
## What stops a ray is lit by the sun, if it can see the sun (a second trace),
## and by half the sky, or a tenth of it under a roof.
static var BAKE_SHADER: String = preload("res://scripts/shaders/light_probes/bake_shader.gdshaderinc").code
