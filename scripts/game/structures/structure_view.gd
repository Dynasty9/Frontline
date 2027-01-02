class_name StructureView
extends Node
## Each view builds nearby scenery first. Authority, cover and fog keep the
## complete world; distant cosmetic bodies and models need not exist yet.

const CELL := 128.0
const REACH := 4
var world: World
var cells := {}
var memberships := {}
var resident := {}
var active := {}
var pending := {}
var order: Array[int] = []
var head := 0
var center := Vector2i(-999, -999)
var _camera_transform := Transform3D()
var _camera_projection := Projection()
var _camera_id := 0
var _terrain_rise := -1.0
## How wide a merged block of scenery is. The engine picks a block's level of
## detail by its nearest corner, so a wide one near the eye was drawn in full
## to its far end (64 m ones: a seventh fewer draws, but 0.25 to 0.5 ms more
## GPU a frame in a town, M4 Pro at Cinematic). FL_DRAW_CELL: another, to measure.
static var DRAW_CELL := float(OS.get_environment("FL_DRAW_CELL")) if OS.has_environment("FL_DRAW_CELL") else 32.0
## The scenery merged into blocks (whose models, built for a view, keep their
## triangles for it: Mats.keep_flat). Rubble too: some 150 to 450 draw calls
## in view on a 2 km map, one a heap and again in each shadow cascade. (Roofs
## can't be: their tiles are laid out in each roof's own frame, local_space,
## which a block's merged mesh no longer has.)
const BATCHED_KINDS: Array[String] = ["house_wall", "floor", "crates", "low_wall", "tree", "rubble"]
var _draw_waiting := {}
var _draw_batches := {}
var _draw_members := {}
## Pieces taken out of their block when they changed (a wall holed, a tree
## burnt), eid -> when, in msec of the view's clock. They used to stay out
## for good: after a town fight some eighty walls drew on their own, fifteen
## to twenty parts each, the largest share of the scenery's draw calls. Once
## one has been left alone for SETTLE_MS it goes back to be merged into a
## later block of its cell (with LATE_MIN others).
var _draw_broken := {}
const SETTLE_MS := 15000
var _settle_next_ms := 0
## Blocks being merged a few pieces a frame: draw cell -> BatchJob. Merging
## a block reads every piece's triangles back, a millisecond or two apiece
## (the graphics card is waited on for a piece it holds), and a block of
## trees or houses at a town's edge is fifty pieces and more: done at once,
## that was a frame of a fifth of a second every time a block came into view.
var _batch_jobs := {}
## Pieces that come into view after their cell's block was merged (the
## camera's reach takes in part of a draw cell, the rest follows as it pans):
## they went unmerged for good, a draw call each and more in each shadow
## cascade, a few hundred walls at a time on a 2 km map. They gather under
## Vector3i(cell, n) and are merged into a further block of that cell once a
## few have come and nothing more of it waits to be built.
var _late_blocks := {}  # draw cell -> how many later blocks it has had
const LATE_MIN := 3
## Pieces of blocks shown whose own meshes are still to be hidden, [eid,
## member] each, from _unhidden_at on (see _finish_batch).
var _unhidden: Array = []
var _unhidden_at := 0


class BatchJob:
	var cell: Variant  # its key: the draw cell, or for a later block there Vector3i(cell, which)
	var home: Vector2i  # the draw cell it covers
	var origin: Vector3
	var candidates: Array = []  # in the order they're taken (latecomers at the end)
	var queued := {}  # eid: already a candidate
	var next := 0
	var groups := {}
	var meshes := []
	var members := {}
	var structs := {}  # eid -> the piece
	var models := {}  # eid -> the model its triangles were taken from
	var dirty := false  # a member changed after its triangles were taken
	# then its meshes, made on a worker, under a holder kept hidden till they're in
	var holder: Node3D
	var keys: Array = []
	var surfaces := {}
	var casters: Array = []
	var proxied := false
	var spill := {}  # a material's key -> how many meshes it has spilled into
	var shadows: Array = []  # the shadow proxies to make, each a list of caster keys
	var shadow_starts: Array = []  # for each of those: caster key -> where its triangles start in it
	var shadow_at := {}  # caster key -> [its proxy's mesh, where its triangles start]
	var making: BatchMeshes
	var hanging := 0  # how many of its finished meshes are hung under the holder
	var hung := false  # all of them: it's shown once the frame has time


## A block's meshes being made: the ones it draws with, then its shadow
## proxies. Packing a mesh of MESH_CAP corners for the graphics card is some
## ten milliseconds, and a block has several: a town coming into view is a
## second of it, which on the frame's own thread was a second of the loading
## screen (or, in play, a run of long frames). A worker does it instead, from
## arrays nothing else writes to, each mesh into a slot of its own (see
## AGENTS.md on workers); the frame only hangs the finished meshes up.
class BatchMeshes:
	var arrays: Array[Array] = []  # a mesh's surface each
	var lods: Array[Array] = []  # each one's lod list (MergeLods.LOD_LADDER), [] for none
	var shared: Array[PackedInt32Array] = []  # each one's corners, the first like each (CornerWeld), or none
	var iota := PackedInt32Array()  # (MergeLods.iota_table as it was: the main thread may grow it meanwhile)
	var made: Array[ArrayMesh] = []
	var task := -1
	## Each shadow proxy's casters, [vertices, normals, lod list, shared corners] each, joined
	## into its surface (the slots from `first_shadow` on) here on the worker:
	## copying a town block's few hundred thousand corners was 3 to 7 ms of the
	## frame that began the block's meshes.
	var shadow_parts: Array[Array] = []
	var first_shadow := 0

	func run() -> void:
		_join_shadows()
		for i in arrays.size():
			var surface := arrays[i]
			var count := (surface[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var same := shared[i]
			if same.size() != count:
				same = iota
			var levels := MergeLods.lod_surface(surface, lods[i], count, same)
			if shared[i].size() == count:
				surface[Mesh.ARRAY_INDEX] = same
			made[i].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface, [], levels, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)

	## Each shadow proxy's casters' triangles one after another, with their
	## normals and their lighter versions moved along to where each starts (as
	## MergeLods.add_lod would). Runs on a worker: typed values only (AGENTS.md).
	func _join_shadows() -> void:
		for k: int in shadow_parts.size():
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			var lod: Array = []
			var same := PackedInt32Array()
			for part: Array in shadow_parts[k]:
				var at: int = v.size()
				var own: PackedInt32Array = part[3]
				for corner: int in own:
					same.append(at + corner)
				var parts: Array = part[2]
				for p: Array in parts:
					var start: int = p[0]
					var bias: float = p[3]
					lod.append([start + at, p[1], p[2], bias])
				var pv: PackedVector3Array = part[0]
				var pn: PackedVector3Array = part[1]
				v.append_array(pv)
				n.append_array(pn)
			arrays[first_shadow + k] = MeshArrays.surface(v, n)
			lods[first_shadow + k] = lod
			shared[first_shadow + k] = same


## Meshes begun for blocks since given up: their workers are still seen out.
var _stale_meshes: Array[BatchMeshes] = []
## Draw cell -> how many of its structures still wait for their models: a
## block is merged once none do (one merged late would stay out of it).
var _pending_cells := {}
## The view the pending scenery was last checked against, and whether it
## must be checked again (new scenery waiting, or last frame ran out of time)
var _vis_xf := Transform3D()
var _vis_proj := Projection()
var _vis_dirty := true
## How long a frame may spend on new models for scenery in view, and on
## merging blocks. A parked car's model alone took a fifth of a second, and a
## street of houses scrolling into view at once froze the frame for most of a
## second: now the nearest go first and the rest follow over the next frames.
const VISIBLE_BUDGET_US := 6000
## (the unit tests raise it: they check what a frame shows, not how fast a
## busy test runner gets there)
var visible_budget_us := VISIBLE_BUDGET_US
const BATCH_BUDGET_US := 2000
## A block is shown only in a frame that's spent no more than this on merging
## before it (see _step_batch).
const SHOW_FRESH_US := 500
## Behind the loading screen there's no frame to keep smooth: the pieces in
## view are built and merged several to a frame, where the battle's budgets
## took one a frame (most take more than 2 ms) and held the screen up seconds.
## As long a slice as the rest of the load takes (World.LOAD_SLICE_US): every
## frame of it ran to this limit, so at 12 ms the wait was as much the frames
## drawn in between (164 of them for a town in view) as the building itself.
const LOADING_BUDGET_US := 40000
## (and whatever the frame's load step left of its own slice, World.load_spare_us:
## with the entities all in, that step has little to do, and the frames were
## half empty while a few hundred pieces still waited here)
## The most corners in one of a block's merged meshes or shadow proxies (so
## making one is a few milliseconds, not a frame's worth).
const MESH_CAP := 65536
## Vehicle models (parked cars, hulks) being built a piece at a time, oldest
## first: [look, VehicleModels.Build, [[structure, its model holder]...]], so
## the scenery that waits on one look gets the one model (see
## Structure._vehicle_model). Each frame gives the first of them this long.
var _vehicle_jobs: Array = []
const VEHICLE_BUDGET_US := 4000
## The big one-off buildings (each side's headquarters, the church, the
## bases' buildings) are built while the battle loads, one a frame, wherever
## they stand, and hidden till they come into view: a headquarters is a fifth
## of a second to build, a whole frame's hitch the first time the camera
## passed it. (A model, once built, stays when it goes out of view.)
const PRIME_KINDS: Array[String] = ["depot", "church", "fob", "barracks", "factory", "research"]
var _prime: Array[Structure] = []
const SPARE_BUDGET_US := 2000
var _images_due := true  # the vehicles' images (VehicleMaterials.read_ahead) not all in yet

func _ready() -> void:
	process_priority = 20
	if world != null and not world.loaded:
		VehicleMaterials.read_ahead()


func _exit_tree() -> void:
	# (nothing may be left running on a worker: a block's meshes being made
	# are waited for)
	for job: BatchJob in _batch_jobs.values():
		if job.making != null and job.making.task >= 0:
			_stale_meshes.append(job.making)
	_batch_jobs.clear()
	_see_out_meshes(true)
	# (a distant mesh still being worked out on a worker is waited for)
	for job: Array in _vehicle_jobs:
		(job[1] as VehicleModels.Build).abandon()
	_vehicle_jobs.clear()
	VehicleModels.clear_spares()


## Builds a vehicle model with that look for `st` over the next frames.
func build_vehicle(st: Structure, kind: String, vteam: int, vseed: int, is_burnt: bool, look: String, is_wreck := false) -> void:
	for job: Array in _vehicle_jobs:
		if job[0] == look:
			(job[2] as Array).append([st, st.model])
			return
	_vehicle_jobs.append([look, VehicleModels.start(kind, vteam, vseed, is_burnt, is_wreck), [[st, st.model]]])


## The next pieces of the oldest vehicle model being built; done, it goes to
## the scenery that waits for it (copies after the first) and into the stock.
func _build_vehicles() -> void:
	if _vehicle_jobs.is_empty():
		# (nothing for the scenery: the spare vehicle models get on instead)
		var spare_started := Time.get_ticks_usec()
		VehicleModels.step_spares(SPARE_BUDGET_US)
		world.vp("vehicle models", spare_started)
		return
	var started := Time.get_ticks_usec()
	var job: Array = _vehicle_jobs[0]
	var build: VehicleModels.Build = job[1]
	var finished := build.step(VEHICLE_BUDGET_US)
	if OS.has_environment("FL_DEBUG_MODELS"):
		print("MODELSTEP %s %.1f ms%s" % [job[0], (Time.get_ticks_usec() - started) / 1000.0, " done" if finished else ""])
	# (a turret to be laid beside its hull is measured first, a mesh a frame)
	if not finished or (_loses_turret(job) and build.k.measure_turret()):
		world.vp("vehicle models", started)
		return
	_vehicle_jobs.pop_front()
	var handing := Time.get_ticks_usec()
	VehicleModels.stock(job[0], build.k)
	var k: VehicleModels = build.k
	for waiting: Array in job[2]:
		var st: Structure = waiting[0]
		# (gone, or rebuilt meanwhile as something else: not for it any more)
		if not is_instance_valid(st) or st.gone or st.model != waiting[1]:
			continue
		if k == null:
			k = VehicleModels.stocked(job[0])
		st._vehicle_ready(k)
		k = null
	if k != null:
		k.root.free()
	if OS.has_environment("FL_DEBUG_MODELS"):
		print("MODELDONE %s handed to %d in %.1f ms" % [job[0], (job[2] as Array).size(), (Time.get_ticks_usec() - handing) / 1000.0])
	world.vp("vehicle models", started)


## Whether a model being built (_vehicle_jobs) is for a hulk with its turret
## blown off, or may be copied for one (a look the stock keeps).
static func _loses_turret(job: Array) -> bool:
	if not (job[0] as String).begins_with("#"):
		return true
	for waiting: Array in job[2]:
		var st: Variant = waiting[0]
		if is_instance_valid(st) and (st as Structure).turret_off:
			return true
	return false


func add(st: Structure) -> void:
	_probes_changed(st)
	if st.model == null and not world.loaded and st.skind in PRIME_KINDS:
		_prime.append(st)
	# Hosts already built these models while generating the authoritative map.
	if st.view_active:
		resident[st.eid] = st
	var keys := []
	var wanted := false
	var r := st.radius
	for z in range(floori((st.position.z - r) / CELL), floori((st.position.z + r) / CELL) + 1):
		for x in range(floori((st.position.x - r) / CELL), floori((st.position.x + r) / CELL) + 1):
			var key := Vector2i(x, z)
			keys.append(key)
			if not cells.has(key):
				cells[key] = {}
			(cells[key] as Dictionary)[st.eid] = st
			if active.has(key):
				wanted = true
				request(st)
	memberships[st.eid] = keys
	if not wanted and center != Vector2i(-999, -999):
		st.set_view_active(false)
		resident.erase(st.eid)

func remove(st: Structure) -> void:
	_hiding.erase(st.eid)
	_probes_changed(st)
	unbatch(st, true)
	_take(st.eid)
	resident.erase(st.eid)
	for key: Vector2i in memberships.get(st.eid, []):
		if cells.has(key):
			(cells[key] as Dictionary).erase(st.eid)
			if (cells[key] as Dictionary).is_empty():
				cells.erase(key)
	memberships.erase(st.eid)

## The light probes round it see it come or go (LightProbes).
func _probes_changed(st: Structure) -> void:
	if world and world.atmo and world.atmo.light_probes:
		world.atmo.light_probes.structure_changed(st)


func request(st: Structure) -> void:
	resident[st.eid] = st
	_hiding.erase(st.eid)  # (back in view before it was put away)
	if st.view_active:
		_queue_draw_batch(st)
		return
	if not pending.has(st.eid):
		order.append(st.eid)
		var cell := _draw_cell(st)
		_pending_cells[cell] = int(_pending_cells.get(cell, 0)) + 1
		_vis_dirty = true
	pending[st.eid] = st


## Takes a structure off the waiting list (null if it wasn't on it).
func _take(id: int) -> Structure:
	var st: Structure = pending.get(id)
	if st == null:
		return null
	pending.erase(id)
	var cell := _draw_cell(st)
	var left := int(_pending_cells.get(cell, 0)) - 1
	if left > 0:
		_pending_cells[cell] = left
	else:
		_pending_cells.erase(cell)
	return st


## The loading screen waits for the scenery within this much of the camera's
## focus that stands in view (or close round it, all ways), built; what
## stands farther off is built over the battle's first seconds, nearest first, as
## scenery that comes into view always is. Some two pieces in five of a town in
## view stood farther than this, and building them all held the loading screen
## up for seconds over buildings a few pixels high.
const LOAD_NEAR := 200.0
## ...and all round it within this, in view or not (the camera may turn).
const LOAD_RING := 60.0


## (FL_DEBUG_LOAD) what warming last waited on
var why := ""
## (loading) Everything the loading screen waits for here is built (warming).
var near_built := false


func warming() -> bool:
	var waits := _warming()
	near_built = not waits
	return waits


func _warming() -> bool:
	if center == Vector2i(-999, -999) or not _prime.is_empty():
		why = "the big buildings"
		return true
	var focus := _load_focus()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var planes: Array[Plane] = []
	if camera != null:
		planes = camera.get_frustum()
	for st: Structure in pending.values():
		if not is_instance_valid(st):
			continue
		var d := Vector2(st.position.x - focus.x, st.position.z - focus.y).length()
		if d < LOAD_RING:
			why = "pieces close round"
			return true
		if d < LOAD_NEAR:
			var half_height := maxf(32.0, st.size.y) * 0.5
			if planes.is_empty() or intersects_view(st.position + Vector3.UP * half_height, Vector3(st.radius + 4.0, half_height + 4.0, st.radius + 4.0), planes):
				why = "pieces in view"
				return true
	# (not the blocks still to be merged: till a block is, its pieces stand
	# drawn on their own, and its merged meshes look just as they did. Waiting
	# for them was seven seconds of a nine-second tail, for draw calls.)
	return false


## Scenery built once the battle is under way (what stood beyond LOAD_NEAR,
## or comes into view as the camera moves) fades in over FADE_MS rather than
## appearing between one frame and the next. Its block waits to be merged
## till it has (it counts as still to be built: _pending_cells), so the
## merged block never stands in for a piece half faded in.
const FADE_MS := 600.0
## FL_NO_FADE=1: pieces appear at once, as they used to (to compare).
static var _fade_on := not OS.has_environment("FL_NO_FADE")
var _fading := {}  # eid -> [structure, when it began (msec), its draw cell, [part, its own transparency]..., how far in it's shown]


func _fade_in(st: Structure) -> void:
	if not world.loaded or not _fade_on or st.model == null or _fading.has(st.eid):
		return
	var parts: Array = []  # [part, the transparency it has of its own]
	var stack: Array[Node] = [st.model]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		var gi := node as GeometryInstance3D
		if gi != null and gi.transparency < 1.0:
			parts.append([gi, gi.transparency])
			gi.transparency = 1.0
	var cell := _draw_cell(st)
	_pending_cells[cell] = int(_pending_cells.get(cell, 0)) + 1
	_fading[st.eid] = [st, Time.get_ticks_msec(), cell, parts, 0.0]


func _fade_step() -> void:
	var now := Time.get_ticks_msec()
	var started := Time.get_ticks_usec()
	var ids: Array = _fading.keys()
	var count := ids.size()
	# (a few pieces a frame at most, taking turns: a building is hundreds of
	# parts, and setting each one's transparency every frame was 7-9 ms of a
	# frame on the Mac whenever a few faded in at once. A piece a frame or two
	# behind in its fade still reads as a fade.)
	for i in count:
		var id: int = ids[(_fade_turn + i) % count]
		var entry: Array = _fading[id]
		var f := clampf((now - int(entry[1])) / FADE_MS, 0.0, 1.0)
		var done := f >= 1.0 or not is_instance_valid(entry[0]) or (entry[0] as Structure).gone or (entry[0] as Structure).model == null
		var shown := 1.0 if done else f * f * (3.0 - 2.0 * f)
		# (in steps of a twentieth: finer than that can't be seen, and each
		# step is every part's transparency set again)
		if not done and shown - float(entry[4]) < FADE_STEP:
			continue
		entry[4] = shown
		for part: Array in entry[3]:
			# (a part the piece has since dropped is gone: test it before typing it)
			if is_instance_valid(part[0]):
				(part[0] as GeometryInstance3D).transparency = lerpf(1.0, float(part[1]), shown)
		if done:
			_fading.erase(id)
			var cell: Vector2i = entry[2]
			var waiting := int(_pending_cells.get(cell, 0)) - 1
			if waiting > 0:
				_pending_cells[cell] = waiting
			else:
				_pending_cells.erase(cell)
		if Time.get_ticks_usec() - started > FADE_BUDGET_US and i + 1 < count:
			_fade_turn = (_fade_turn + i + 1) % count
			return
	_fade_turn = 0


## The time fading pieces in may take of a frame (_fade_step), in µs.
const FADE_BUDGET_US := 1500
const FADE_STEP := 0.05
var _fade_turn := 0  # where the next frame's fading starts, round the pieces


## Where the camera looks as the battle loads (on the ground, x and z).
func _load_focus() -> Vector2:
	var at: Vector3 = world.cam.focus_pos if world.cam else Vector3.ZERO
	return Vector2(at.x, at.z)


## (loading) The pieces still waiting, nearest the camera first: since the
## camera goes to the base as soon as it's there (ClientLoad.tick), they're
## asked for as the host's entities come in, in no order, and a block is
## merged only once all of it is built.
func _sort_waiting() -> void:
	var focus: Vector3 = world.cam.focus_pos if world.cam else Vector3.ZERO
	var keyed: Array = []
	for i in range(head, order.size()):
		var st: Structure = pending.get(order[i])
		if st != null:
			keyed.append([Vector2(st.position.x - focus.x, st.position.z - focus.z).length_squared(), order[i]])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	order.resize(head)
	for k: Array in keyed:
		order.append(k[1])
	_sorted_n = order.size()
	_sort_frame = Engine.get_process_frames()


var _sorted_n := 0
var _sort_frame := -100


## How long merging may take this frame (see LOADING_BUDGET_US).
func _batch_budget() -> int:
	return LOADING_BUDGET_US if not world.loaded else BATCH_BUDGET_US


## The next of the big buildings built while loading (see PRIME_KINDS).
func _prime_next(until: int) -> void:
	while not _prime.is_empty():
		var st: Structure = _prime.back()
		if not is_instance_valid(st) or st.gone or st.model != null or st.view_active:
			_prime.pop_back()
			continue
		# (a slice a frame, as in battle: a depot's sandbag wall and yard were
		# most of a second of the one frame it was built in)
		if st.can_slice_model() and not st.build_model_step(maxi(until - Time.get_ticks_usec(), 500)):
			return
		_prime.pop_back()
		st.set_view_active(true)
		if not resident.has(st.eid):
			st.set_view_active(false)  # (built, and hidden till it comes into view)
		return

func focus_at(pos: Vector3, camera: Camera3D = null) -> void:
	var next := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	var camera_id := camera.get_instance_id() if camera else 0
	var terrain_rise: float = maxf(0.0, world.terrain.landform.peak) if world.terrain else 0.0
	if next == center and terrain_rise == _terrain_rise and camera_id == _camera_id and (camera == null or (camera.global_transform == _camera_transform and camera.get_camera_projection() == _camera_projection)):
		return
	_camera_id = camera_id
	_terrain_rise = terrain_rise
	center = next
	var visible_cells := {}
	var low := next - Vector2i(REACH, REACH)
	var high := next + Vector2i(REACH, REACH)
	var planes: Array[Plane] = []
	if camera:
		_camera_transform = camera.global_transform
		_camera_projection = camera.get_camera_projection()
		planes = camera.get_frustum()
		var p := camera.global_position
		var bounds := Rect2(Vector2(p.x, p.z), Vector2.ZERO)
		var screen := camera.get_viewport().get_visible_rect().size
		for corner: Variant in [Vector2.ZERO, Vector2(screen.x, 0), screen, Vector2(0, screen.y)]:
			var point := camera.project_position(corner, camera.far)
			bounds = bounds.expand(Vector2(point.x, point.z))
		bounds = bounds.grow(CELL)
		low = Vector2i(floori(bounds.position.x / CELL), floori(bounds.position.y / CELL))
		high = Vector2i(floori(bounds.end.x / CELL), floori(bounds.end.y / CELL))
	# Preload roofs and shadows from valley floors through the highest hillside.
	var extent := Vector3(CELL, 80.0 + terrain_rise * 0.5, CELL)
	var mid_y := 48.0 + terrain_rise * 0.5
	for z in range(low.y, high.y + 1):
		# Each plane's test is linear along a row, so it bounds the cells that
		# can pass; those (and one more each way, for the rounding) are tested
		# as before. The far plane's reach made the box around the view two
		# thousand cells and more, a millisecond of every frame the camera
		# moved, where a score or so can be seen.
		var x0 := low.x
		var x1 := high.x
		var mid_z := (z + 0.5) * CELL
		for plane in planes:
			var a := plane.normal.x * CELL
			if absf(a) < 0.000001:
				continue
			var b := plane.normal.x * 0.5 * CELL + plane.normal.y * mid_y + plane.normal.z * mid_z - plane.d
			var bound := (plane.normal.abs().dot(extent) - b) / a
			if a > 0.0:
				x1 = mini(x1, floori(bound) + 1)
			else:
				x0 = maxi(x0, ceili(bound) - 1)
		for x in range(x0, x1 + 1):
			var midpoint := Vector3((x + 0.5) * CELL, mid_y, mid_z)
			if intersects_view(midpoint, extent, planes):
				visible_cells[Vector2i(x, z)] = true
	if visible_cells == active and not resident.is_empty():
		return
	# (until the first view a host's pieces are resident wherever they stand,
	# as add() found them: only a whole pass puts the distant ones away)
	if active.is_empty() or resident.is_empty():
		_refocus_all(visible_cells, pos)
	else:
		_refocus_changed(visible_cells, pos)


## Every piece in the cells in view resident, the rest put away; those still
## to be built wait their turn, nearest first (the first view: see
## _refocus_changed for those after it).
func _refocus_all(visible_cells: Dictionary, pos: Vector3) -> void:
	active = visible_cells
	var wanted := {}
	for key: Vector2i in active:
		for st: Structure in (cells.get(key, {}) as Dictionary).values():
			wanted[st.eid] = st
	for st: Structure in resident.values():
		if not wanted.has(st.eid) and is_instance_valid(st) and not st.gone:
			st.set_view_active(false)
	resident = wanted
	pending.clear()
	_pending_cells.clear()
	order.clear()
	head = 0
	# Only the pieces still to be built wait their turn, nearest first: the rest
	# are shown already. Sorting all of a town's pieces each time the camera
	# crossed a cell cost that frame some twenty milliseconds.
	var waiting: Array[Structure] = []
	for st: Structure in wanted.values():
		if st.view_active:
			request(st)
		else:
			waiting.append(st)
	_request_nearest(waiting, pos)


## The same, for only the cells that came into view or left it: a camera
## following a man across a town crosses a cell every second or so, and
## doing every resident piece again each time (some hundreds of them, each
## asked for again, and the waiting sorted) was a millisecond a frame. Those
## already resident stay as they were; those that left are put away over the
## next frames (_hide_some); the waiting, and the newly wanted, go nearest
## first.
func _refocus_changed(visible_cells: Dictionary, pos: Vector3) -> void:
	var was := active
	active = visible_cells
	for key: Vector2i in was:
		if active.has(key):
			continue
		for st: Structure in (cells.get(key, {}) as Dictionary).values():
			if not resident.has(st.eid) or _in_view(st):
				continue
			resident.erase(st.eid)
			_take(st.eid)
			if is_instance_valid(st) and not st.gone and st.view_active:
				_hiding[st.eid] = st
	var arrived := 0
	for key: Vector2i in active:
		if was.has(key):
			continue
		for st: Structure in (cells.get(key, {}) as Dictionary).values():
			if not resident.has(st.eid):
				request(st)
				arrived += 1
	if arrived > 0:
		_sort_order(pos)


## The waiting pieces nearest `pos` first, in place: each one's distance and
## place packed into one whole number and sorted natively (a thousand and
## more wait while a camera pans across a town; a sort calling back into the
## script for each comparison took most of twenty milliseconds).
func _sort_order(pos: Vector3) -> void:
	var ids := PackedInt32Array()
	var keys := PackedInt64Array()
	for i in range(head, order.size()):
		var st: Structure = pending.get(order[i])
		if st != null:
			keys.append((mini(int(st.position.distance_squared_to(pos) * 10.0), 0x7fffffff) << 24) | ids.size())
			ids.append(order[i])
	keys.sort()
	order.resize(0)
	head = 0
	for key in keys:
		order.append(ids[key & 0xffffff])


## Pieces that have left the view still to be put away (models hidden, out
## of their block's merged mesh): a camera crossing into new ground leaves a
## couple of hundred behind at once, a tenth of a millisecond each. Off the
## screen they cost nothing drawn meanwhile.
var _hiding := {}
const HIDE_BUDGET_US := 1000


func _hide_some() -> void:
	var started := Time.get_ticks_usec()
	for eid: int in _hiding.keys():
		var st: Structure = _hiding[eid]
		_hiding.erase(eid)
		if is_instance_valid(st) and not st.gone and not resident.has(eid):
			st.set_view_active(false)
		if Time.get_ticks_usec() - started > HIDE_BUDGET_US:
			return


## Asks for the pieces, nearest `pos` first. Each one's distance and place go
## into one whole number, sorted natively: a camera panning across a town has
## a thousand and more waiting, and a sort calling back into the script for
## each comparison took most of twenty milliseconds every time it crossed a
## cell. (A tenth of a metre squared is as close as two need telling apart.)
func _request_nearest(waiting: Array[Structure], pos: Vector3) -> void:
	var keys := PackedInt64Array()
	keys.resize(waiting.size())
	for i in waiting.size():
		keys[i] = (mini(int(waiting[i].position.distance_squared_to(pos) * 10.0), 0x7fffffff) << 24) | i
	keys.sort()
	for key in keys:
		request(waiting[key & 0xffffff])


## Whether any of the cells a piece stands in is in view.
func _in_view(st: Structure) -> bool:
	for key: Vector2i in memberships.get(st.eid, []):
		if active.has(key):
			return true
	return false

static func intersects_view(midpoint: Vector3, extent: Vector3, planes: Array[Plane]) -> bool:
	for plane in planes:
		if plane.distance_to(midpoint) > plane.normal.abs().dot(extent):
			return false
	return true


## A piece whose model is being built a slice at a time (Structure.build_model_step):
## one at a time, each frame's building going on with it before any other is begun.
var _slicing: Structure = null
## A frame's building of it at least (a piece's slice runs to its budget, or
## to the next point it can hand back at).
const SLICE_BUDGET_US := 3000


## Once the battle is on, a piece's model is built a slice at a time, `until`
## (usec) this frame: false if it isn't whole yet (it goes on next frame, and
## shows once it is). While loading, or a piece that can't, at once (true).
## (Sliced while loading, the thousands of small pieces took a frame or more
## each: the big ones are, in _prime_next.)
func _built_in_time(st: Structure, until: int) -> bool:
	if not world.loaded or not is_instance_valid(st) or not st.can_slice_model():
		return true
	if st.build_model_step(maxi(until - Time.get_ticks_usec(), 500)):
		return true
	_slicing = st
	return false


## The piece being built in slices, on till `until`; shown once it's whole, if
## it's still wanted then.
func _go_on_slicing(until: int) -> void:
	var st := _slicing
	if not is_instance_valid(st) or st.gone:
		_slicing = null
		return
	if not st.build_model_step(maxi(until - Time.get_ticks_usec(), 500)):
		return
	_slicing = null
	if resident.has(st.eid) and not pending.has(st.eid):
		st.set_view_active(true)
		_fade_in(st)
		_queue_draw_batch(st)
	else:
		st.set_view_active(st.view_active)  # (built now, but not wanted: kept out of sight)


## (FL_DEBUG_SLOW_BUILD) the parts of this frame's work over a millisecond,
## for the SLOW SCENERY line.
var _parts := ""


func _part(what: String, since: int) -> void:
	if Structure._debug_slow and Time.get_ticks_usec() - since > 1000:
		_parts += "; %s %.1f" % [what, (Time.get_ticks_usec() - since) / 1000.0]


## Walls and roofs whose house has lost its lights, still drawn with their lamps
## lit: each is built again without them, in the order they went out, as many a
## frame as fit in DARK_BUDGET_US (one at least). A strike on a village puts out
## every house in it at once: done in the frame they went out, that held it up
## for 50 to 70 ms, and a single house for 20 to 50. Under a heavy strike
## most have fallen before their turn comes, and are never built again at all.
var _going_dark: Array[Structure] = []
const DARK_BUDGET_US := 3000


func lamps_out(st: Structure) -> void:
	_going_dark.append(st)


func _put_lamps_out() -> void:
	var until := Time.get_ticks_usec() + DARK_BUDGET_US
	while not _going_dark.is_empty() and Time.get_ticks_usec() < until:
		var st: Structure = _going_dark.pop_front()
		# (fallen since, put away, or built again already for something else)
		if not st.gone and st.model != null and st._lit_glass:
			st._rebuild_model()


func _process(_dt: float) -> void:
	var started := Time.get_ticks_usec()
	if not _going_dark.is_empty():
		_put_lamps_out()
		_part("lamps out", started)
	if _images_due:
		_images_due = not VehicleMaterials.take_read()
	if world.cam:
		var camera := world.cam.get_viewport().get_camera_3d()
		focus_at(world.cam.focus_pos, camera)
		if camera and world.loaded and not pending.is_empty() and (_vis_dirty or camera.global_transform != _vis_xf or camera.get_camera_projection() != _vis_proj):
			# (checked again only when the view or the waiting list changes:
			# a town's thousand-odd waiting pieces tested every frame cost
			# a few milliseconds of every frame)
			_vis_xf = camera.global_transform
			_vis_proj = camera.get_camera_projection()
			_vis_dirty = false
			var planes := camera.get_frustum()
			for st: Structure in pending.values():
				var half_height := maxf(32.0, st.size.y) * 0.5
				var extent := Vector3(st.radius + 4.0, half_height + 4.0, st.radius + 4.0)
				if intersects_view(st.position + Vector3.UP * half_height, extent, planes):
					if Time.get_ticks_usec() - started > visible_budget_us or _slicing != null:
						_vis_dirty = true  # the rest next frame (pending is nearest first)
						break
					_take(st.eid)
					if not _built_in_time(st, started + visible_budget_us):
						_vis_dirty = true
						break
					# (fresh, or built and put away: either way it appears)
					var appears := st.model == null or not st.view_active
					st.set_view_active(true)
					if appears:
						_fade_in(st)
					_queue_draw_batch(st)
	if not world.loaded and not _prime.is_empty():
		_prime_next(started + LOADING_BUDGET_US)
	if not world.loaded and order.size() != _sorted_n and Engine.get_process_frames() >= _sort_frame + 10:
		_sort_waiting()
	var count := 0
	var loading := not world.loaded
	# (once what the loading screen waits for is built, the rest goes at the
	# battle's pace: the frame is the street furniture's, the grass's and the
	# light's, which the screen is waiting on then)
	var budget := LOADING_BUDGET_US + world.load_spare_us if loading and not near_built else 2000
	var slicing_at := Time.get_ticks_usec()
	_parts = ""
	_part("in view", started)
	if _slicing != null:
		_go_on_slicing(started + maxi(budget, SLICE_BUDGET_US))
		_part("slicing", slicing_at)
	var order_at := Time.get_ticks_usec()
	while head < order.size() and (count < 4 or loading) and Time.get_ticks_usec() - started < budget and _slicing == null:
		var id := order[head]
		head += 1
		var st: Structure = _take(id)
		if is_instance_valid(st) and not st.gone and resident.has(id):
			var needs_model := st.model == null
			if not _built_in_time(st, started + maxi(budget, SLICE_BUDGET_US)):
				break
			var appears := needs_model or not st.view_active
			st.set_view_active(true)
			if appears:
				_fade_in(st)
			_queue_draw_batch(st)
			if needs_model:
				count += 1
	if head == order.size():
		order.clear()
		head = 0
	# Each block is merged as soon as all of it is built, not once the whole
	# neighbourhood is: in a town that never happened (a thousand pieces wait
	# their turn, and every pan starts the list again), so every wall drew on
	# its own, several draws a wall in each of the four shadow cascades.
	var part_at := Time.get_ticks_usec()
	_part("in turn", order_at)
	if not _hiding.is_empty():
		_hide_some()
		_part("hiding", part_at)
	if not _stale_meshes.is_empty():
		part_at = Time.get_ticks_usec()
		_see_out_meshes()
		_part("old meshes", part_at)
	if not _draw_broken.is_empty() and Time.get_ticks_msec() >= _settle_next_ms:
		_settle_next_ms = Time.get_ticks_msec() + 1000
		part_at = Time.get_ticks_usec()
		_requeue_settled()
		_part("requeue", part_at)
	if not _fading.is_empty():
		part_at = Time.get_ticks_usec()
		_fade_step()
		_part("fading", part_at)
	var merging := Time.get_ticks_usec()
	if World.load_prof:
		World.lacc("scenery view: requesting+building", started)
	merge_ready_blocks()
	if World.load_prof:
		World.lacc("scenery view: merging blocks", merging)
	if Structure._debug_slow and Time.get_ticks_usec() - started > 15000:
		print("SLOW SCENERY %.1f ms (merging %.1f ms, %d blocks merging%s) at t=%.2f" % [(Time.get_ticks_usec() - started) / 1000.0, (Time.get_ticks_usec() - merging) / 1000.0, _batch_jobs.size(), _parts, world.time])
	world.vp("scenery construction", started)
	var vstart := Time.get_ticks_usec()
	_build_vehicles()
	if World.load_prof:
		World.lacc("scenery view: vehicle models (cars/wrecks)", vstart)


## The changed pieces left alone long enough, back in line to be merged.
func _requeue_settled() -> void:
	var now := Time.get_ticks_msec()
	for id: int in _draw_broken.keys():
		if now - int(_draw_broken[id]) < SETTLE_MS:
			continue
		var st: Variant = world.entities.get(id)
		if not is_instance_valid(st) or st.gone:
			_draw_broken.erase(id)
		elif _batchable(st):
			_draw_broken.erase(id)
			_queue_draw_batch(st)


## Merges the waiting blocks that are wholly built, a few pieces at a time,
## for up to BATCH_BUDGET_US a frame (at least one piece, so a block always
## gets on): the blocks begun first, then new ones.
func merge_ready_blocks() -> void:
	var started := Time.get_ticks_usec()
	if _unhidden_at < _unhidden.size():
		_hide_merged(started)
	for cell: Variant in _batch_jobs.keys():
		if Time.get_ticks_usec() - started > _batch_budget():
			return
		_step_batch(_batch_jobs[cell], started)
	for cell: Variant in _draw_waiting.keys():
		if Time.get_ticks_usec() - started > _batch_budget():
			break
		if _pending_cells.has(_home(cell)) or _batch_jobs.has(cell):
			continue
		if cell is Vector3i:
			# a later block: once a few are in, and none of the cell's is still
			# to be built (a lone straggler is left to draw itself)
			if (_draw_waiting[cell] as Dictionary).size() < LATE_MIN:
				continue
			_late_blocks[_home(cell)] = (cell as Vector3i).z
		_step_batch(_begin_batch(cell), started)


## The draw cell a block's key covers.
static func _home(key: Variant) -> Vector2i:
	if key is Vector3i:
		return Vector2i((key as Vector3i).x, (key as Vector3i).y)
	return key


func _draw_cell(st: Structure) -> Vector2i:
	return Vector2i(floori(st.position.x / DRAW_CELL), floori(st.position.z / DRAW_CELL))


func _batchable(st: Structure) -> bool:
	return st.view_active and st.model != null and st.team < 0 and st.built and not st.burnt and st.burn <= 0.0 and st._char <= 0.0 and st.toss == null and st.skind in BATCHED_KINDS


func _queue_draw_batch(st: Structure) -> void:
	if not _batchable(st):
		return
	var cell: Variant = _draw_cell(st)
	if _draw_broken.has(st.eid) or _draw_members.has(st.eid):
		return
	if _draw_batches.has(cell):
		cell = Vector3i(cell.x, cell.y, int(_late_blocks.get(cell, 0)) + 1)
	var job: BatchJob = _batch_jobs.get(cell)
	if job != null:
		# (a block being merged takes it too, after the pieces it has; one
		# whose meshes are being made is as good as made)
		if job.holder == null and not job.queued.has(st.eid):
			job.queued[st.eid] = true
			job.candidates.append(st)
		return
	if not _draw_waiting.has(cell):
		_draw_waiting[cell] = {}
	(_draw_waiting[cell] as Dictionary)[st.eid] = st


## Merges a block now, all of it (the tests; play merges a little a frame).
func _build_draw_batch(cell: Vector2i) -> void:
	_step_batch(_begin_batch(cell), -1)


## A block's merge begun: its waiting pieces taken off the waiting list.
func _begin_batch(cell: Variant) -> BatchJob:
	var job := BatchJob.new()
	job.cell = cell
	job.home = _home(cell)
	job.origin = Vector3(job.home.x * DRAW_CELL, 0, job.home.y * DRAW_CELL)
	var waiting: Dictionary = _draw_waiting.get(cell, {})
	for id: Variant in waiting:
		job.queued[id] = true
		job.candidates.append(waiting[id])  # (it may have gone meanwhile: _take_triangles checks)
	_draw_waiting.erase(cell)
	_batch_jobs[cell] = job
	return job


## The block's next pieces, while the frame's time lasts (`started` < 0: all
## of it at once); with all of them in, its meshes are made on a worker
## (BatchMeshes), and when they're done it is drawn.
func _step_batch(job: BatchJob, started: int) -> void:
	var first := job.next
	while job.holder == null and job.next < job.candidates.size():
		var st: Variant = job.candidates[job.next]
		job.next += 1
		_take_triangles(job, st)
		if started >= 0 and Time.get_ticks_usec() - started > _batch_budget():
			return
	if not _batch_current(job):
		_drop_batch(job, true)
		return
	if job.holder == null:
		if job.members.size() < 2:
			_drop_batch(job, false)
			return
		job.holder = Node3D.new()
		job.holder.set_meta(&"scenery_block", true)
		job.holder.visible = false
		world.add_child(job.holder)
		job.holder.position = job.origin
		# the block's opaque surfaces cast one shadow together (ShadowProxies.add_proxy)
		job.casters = ShadowProxies.casters_of(job.groups)
		job.proxied = job.casters.size() >= 2
		job.keys = job.groups.keys()
		if job.proxied:
			_plan_shadows(job)
	# Each of the main thread's steps (listing the arrays, hanging the meshes,
	# showing the block) is a few milliseconds for a town block, and all of
	# them in the frame the last piece was taken in, or the worker finished in,
	# made one frame of ten to fifteen: each now starts only while the frame's
	# time lasts, and the rest wait for the next. The block stays hidden till
	# the last, its pieces drawing themselves meanwhile, so nothing looks
	# different for the frame or two it takes. (A step always goes ahead if
	# it's the first this block has had this frame.)
	var busy := job.next > first
	if not job.hung:
		if job.making == null:
			if busy and _out_of_time(started):
				return
			job.making = _begin_meshes(job, started < 0)
			busy = true
		var making := job.making
		if making.task >= 0:
			if started >= 0 and not ViewJobs.is_done(making.task):
				return
			ViewJobs.finish(making.task)
			making.task = -1
		if busy and _out_of_time(started):
			return
		var hanging := job.hanging
		if not _hang_meshes(job, started):
			return
		busy = busy or job.hanging > hanging
	# (showing it hides every piece's own meshes, 6 to 9 ms for a town block
	# of a hundred pieces: a frame that's merged anything else first waits)
	if started >= 0 and (busy or Time.get_ticks_usec() - started > SHOW_FRESH_US):
		return
	_batch_jobs.erase(job.cell)
	_finish_batch(job, started < 0)


## Whether this frame's time for merging, begun at `started`, is spent (never,
## for a block merged all at once: `started` < 0).
func _out_of_time(started: int) -> bool:
	return started >= 0 and Time.get_ticks_usec() - started > _batch_budget()


## Whether every piece whose triangles were taken is still as it was.
func _batch_current(job: BatchJob) -> bool:
	if job.dirty:
		return false
	for id: Variant in job.members:
		var st: Variant = job.structs[id]
		if not is_instance_valid(st) or st.gone or not _batchable(st) or st.model != job.models[id] or _draw_cell(st) != job.home:
			job.dirty = true
			return false
	return true


## A block given up: what it made thrown away, and (if a piece changed while
## it was being made) its pieces back on the waiting list to try again.
func _drop_batch(job: BatchJob, retry: bool) -> void:
	_batch_jobs.erase(job.cell)
	if job.making != null and job.making.task >= 0:
		_stale_meshes.append(job.making)
	if is_instance_valid(job.holder):
		job.holder.queue_free()
	if retry:
		for st: Variant in job.candidates:
			if is_instance_valid(st) and not st.gone:
				_queue_draw_batch(st)


## The block's meshes begun: each one's surface listed (the meshes it draws
## with in the order of its keys, then its shadow proxies) and handed to a
## worker, or made here and now (`now`, and where there are no threads).
func _begin_meshes(job: BatchJob, now: bool) -> BatchMeshes:
	var making := BatchMeshes.new()
	var lod_of := {}
	for key: Variant in job.keys:
		var group: Dictionary = job.groups[key]
		var arrays := MeshArrays.surface(group.v, group.n)
		arrays[Mesh.ARRAY_COLOR] = group.c
		if not group.uv.is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = group.uv
		making.arrays.append(arrays)
		# (a copy of the list: a piece joining the block adds to the group's own)
		var lod: Array = (group.get("lod", []) as Array).duplicate()
		making.lods.append(lod)
		making.shared.append(group.same)
		lod_of[key] = lod
		MergeLods.grow_iota((group.v as PackedVector3Array).size())
	# (a shadow proxy: its casters' triangles one after another, with their
	# normals, joined on the worker (BatchMeshes._join_shadows); where each
	# caster's start noted here, so a member leaving the block can be blanked
	# out of it as out of the meshes it draws with)
	making.first_shadow = making.arrays.size()
	for keys: Array in job.shadows:
		var starts := {}
		var parts: Array = []
		var corners := 0
		for key: Variant in keys:
			starts[key] = corners
			# (the arrays as they are now: a later write to the group's own
			# copies them first, so the worker's stay as they were)
			parts.append([job.groups[key].v, job.groups[key].n, lod_of.get(key, []), job.groups[key].same_place])
			corners += (job.groups[key].v as PackedVector3Array).size()
		making.shadow_parts.append(parts)
		MergeLods.grow_iota(corners)
		job.shadow_starts.append(starts)
		making.arrays.append([])
		making.lods.append([])
		making.shared.append(PackedInt32Array())
	making.made.resize(making.arrays.size())
	# (the meshes made here and only filled on the worker: a new mesh takes a
	# slot in the renderer's list of meshes, which on the dummy renderer the
	# tests use isn't safe from two threads at once)
	for i in making.made.size():
		making.made[i] = ArrayMesh.new()
	making.iota = MergeLods.iota_table
	if now or OS.has_feature("nothreads"):
		making.run()
	else:
		making.task = ViewJobs.add(making.run, "Scenery: a block's meshes")
	return making


## The block's finished meshes hung under its (hidden) holder, while the
## frame's time lasts (`started` < 0: all of them): whether all are.
func _hang_meshes(job: BatchJob, started := -1) -> bool:
	var made := job.making.made
	var first := job.hanging
	while job.hanging < made.size():
		if job.hanging > first and _out_of_time(started):
			return false
		var i := job.hanging
		job.hanging += 1
		if i < job.keys.size():
			var key: Variant = job.keys[i]
			var group: Dictionary = job.groups[key]
			var instance := MeshInstance3D.new()
			instance.mesh = made[i]
			instance.material_override = group.mat if group.mat.get_shader_parameter("use_vcolor") == true else Mats.vc_variant(group.mat)
			instance.cast_shadow = group.shadow
			if job.proxied and key in job.casters:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			job.holder.add_child(instance)
			if instance.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				ShadowProxies.cast_through_twin(instance)
			job.surfaces[key] = made[i]
		else:
			var k := i - job.keys.size()
			var mesh := made[i]
			job.holder.add_child(ShadowProxies.shadow_proxy_of(mesh))
			var starts: Dictionary = job.shadow_starts[k]
			for key: Variant in starts:
				job.shadow_at[key] = [mesh, starts[key]]
	job.making = null
	job.hung = true
	return true


## The workers of blocks given up, seen out once they're done (`wait`: now).
func _see_out_meshes(wait := false) -> void:
	for i in range(_stale_meshes.size() - 1, -1, -1):
		var task := _stale_meshes[i].task
		if wait or ViewJobs.is_done(task):
			ViewJobs.finish(task)
			_stale_meshes.remove_at(i)


## One piece's triangles onto the block's merged meshes, if it's still one
## for this block.
func _take_triangles(job: BatchJob, st: Variant) -> void:
	var cell := job.home
	var groups := job.groups
	var origin := job.origin
	if not is_instance_valid(st) or st.gone or not _batchable(st) or _draw_cell(st) != cell or job.members.has(st.eid):
		return
	var own := {}
	var parts := []
	Mats.collect(st.model, Transform3D(Basis.IDENTITY, -origin) * st.transform * st.model.transform, own, parts, [], true, true, false)
	var suitable := not own.is_empty()
	for group: Dictionary in own.values():
		if group.mat.get_shader_parameter("local_space") == true or not (Mats.is_surface(group.mat.shader) or group.mat.shader == Mats.foliage().shader):
			suitable = false
	if not suitable:
		return
	var ranges := []
	for material_key: Variant in own:
		var count := (own[material_key].v as PackedVector3Array).size()
		var key: Variant = _mesh_key(job, material_key, count)
		ranges.append([key, (groups[key].v as PackedVector3Array).size() if groups.has(key) else 0, count])
		_share_corners(own[material_key], ranges[-1][1])
		if not groups.has(key):
			groups[key] = own[material_key]
		else:
			# (its lighter versions, where its corners now start)
			MergeLods.add_lod(groups[key], own[material_key].get("lod", []), (groups[key].v as PackedVector3Array).size(), 1.0)
			for attribute: String in TAKEN:
				groups[key][attribute].append_array(own[material_key][attribute])
	job.meshes.append_array(parts)
	job.members[st.eid] = {"cell": job.cell, "meshes": parts, "ranges": ranges}
	job.structs[st.eid] = st
	job.models[st.eid] = st.model


## What a block's mesh gathers from each of its pieces.
const TAKEN: Array[String] = ["v", "n", "c", "uv", "same", "same_place"]


## A piece's triangles told which corners they share (CornerWeld), for its
## mesh's index, where `at` is its first in the block's: "same" for the
## picture, "same_place" for its shadow, which is only its places. Done a piece
## at a time as it's taken, so no piece uses a corner of its neighbour's, which
## is blanked when that one leaves the block (unbatch).
static func _share_corners(group: Dictionary, at: int) -> void:
	if not SharedCorners.on:
		group["same"] = PackedInt32Array()
		group["same_place"] = PackedInt32Array()
		return
	var none := PackedVector2Array()
	group["same"] = CornerWeld.weld(group.v, group.n, group.c, group.uv, at)
	group["same_place"] = CornerWeld.weld(group.v, PackedVector3Array(), PackedColorArray(), none, at)


## Which of a material's meshes a piece's `count` triangles' corners go into:
## a new one once the last would pass MESH_CAP. A block of trees was one leaf
## mesh of 300,000 corners, a 20 ms step to make on its own (and its shadow
## another); a piece always goes whole into one, so it can still be blanked out.
func _mesh_key(job: BatchJob, material_key: Variant, count: int) -> Variant:
	var n: int = job.spill.get(material_key, 0)
	var key: Variant = material_key if n == 0 else "%s#%d" % [material_key, n]
	if job.groups.has(key) and (job.groups[key].v as PackedVector3Array).size() + count > MESH_CAP:
		n += 1
		job.spill[material_key] = n
		key = "%s#%d" % [material_key, n]
	return key


## The block's casters in shadow proxies of up to MESH_CAP corners each.
func _plan_shadows(job: BatchJob) -> void:
	var chunk := []
	var corners := 0
	for key: Variant in job.casters:
		var count := (job.groups[key].v as PackedVector3Array).size()
		if not chunk.is_empty() and corners + count > MESH_CAP:
			job.shadows.append(chunk)
			chunk = []
			corners = 0
		chunk.append(key)
		corners += count
	if not chunk.is_empty():
		job.shadows.append(chunk)


## The block finished: its meshes shown, and its pieces' own hidden (`now`),
## or put in line to be (_hide_merged).
##
## Hiding a town block's pieces is a thousand and more meshes, each told it's
## hidden: 3 to 8 ms in the one frame, the largest single step of a merge. The
## block shown first and its pieces hidden over the next frames draws them
## twice meanwhile, the same triangles in the same place, so nothing looks
## different; the other way round would leave a hole.
func _finish_batch(job: BatchJob, now := true) -> void:
	var cell: Variant = job.cell
	var members := job.members
	var holder := job.holder
	if job.proxied:
		for id: Variant in members:
			var extra := []
			for span: Array in members[id].ranges:
				if job.shadow_at.has(span[0]):
					var at: Array = job.shadow_at[span[0]]
					extra.append([at[0], int(at[1]) + int(span[1]), span[2]])
			members[id]["proxy_ranges"] = extra
	if now:
		for mesh: MeshInstance3D in job.meshes:
			mesh.visible = false
	holder.visible = true
	# (no list of the block's meshes kept with it: each member keeps its own,
	# and taking one member's out of a town block's list of thousands, a
	# search for each, was most of the time a piece took to leave its block)
	_draw_batches[cell] = {"node": holder, "members": members}
	for id: Variant in members:
		var member: Dictionary = members[id]
		for span: Array in member.ranges:
			span[0] = job.surfaces[span[0]]
		member.ranges.append_array(member.get("proxy_ranges", []))
		member.erase("proxy_ranges")
		_draw_members[id] = member
		if not now:
			_unhidden.append([id, member])


## The pieces of shown blocks hidden, one after another while this frame's
## merging time (from `started`) lasts, one piece at least. A piece taken out
## of its block meanwhile (unbatch) is skipped: it's shown again on its own.
func _hide_merged(started: int) -> void:
	while _unhidden_at < _unhidden.size():
		var entry: Array = _unhidden[_unhidden_at]
		_unhidden_at += 1
		if is_same(_draw_members.get(entry[0]), entry[1]):
			for mesh: Variant in (entry[1] as Dictionary).meshes:
				if is_instance_valid(mesh):
					(mesh as MeshInstance3D).visible = false
		if _out_of_time(started):
			break
	if _unhidden_at >= _unhidden.size():
		_unhidden.clear()
		_unhidden_at = 0


## Remove only the changed object's triangles; the rest of the block stays batched.
func unbatch(st: Structure, leaving := false) -> void:
	if leaving:
		_draw_broken.erase(st.eid)
	for job: BatchJob in _batch_jobs.values():
		if job.members.has(st.eid):
			job.dirty = true
	if not _draw_members.has(st.eid):
		return
	var member: Dictionary = _draw_members[st.eid]
	var cell: Variant = member.cell
	var batch: Dictionary = _draw_batches[cell]
	for span: Array in member.ranges:
		var mesh: ArrayMesh = span[0]
		var stride := RenderingServer.mesh_surface_get_format_vertex_stride(mesh.surface_get_format(0), mesh.surface_get_array_len(0))
		var empty := PackedByteArray()
		empty.resize(int(span[2]) * stride)
		mesh.surface_update_vertex_region(0, int(span[1]) * stride, empty)
	for mesh: Variant in member.meshes:
		if is_instance_valid(mesh):
			mesh.visible = true
	(batch.members as Dictionary).erase(st.eid)
	_draw_members.erase(st.eid)
	if not leaving:
		_draw_broken[st.eid] = Time.get_ticks_msec()
	if batch.members.is_empty():
		(batch.node as Node3D).visible = false
		(batch.node as Node3D).queue_free()
		_draw_batches.erase(cell)


## Why the scenery of the merged kinds that's drawn on its own isn't in a
## block, kind -> reason -> how many (the benchmark's --draw-census).
func unmerged_reasons() -> Dictionary:
	var out := {}
	for st in world.structures:
		if not is_instance_valid(st) or st.gone or st.model == null or not st.view_active or not (st.skind in BATCHED_KINDS) or _draw_members.has(st.eid):
			continue
		var reason := _unmerged_reason(st)
		var row: Dictionary = out.get(st.skind, {})
		row[reason] = int(row.get(reason, 0)) + 1
		out[st.skind] = row
	return out


## The first thing that keeps `st` out of its block, checked in the order
## unmerged_reasons reports them.
func _unmerged_reason(st: Structure) -> String:
	if _draw_broken.has(st.eid):
		return "changed"
	if st.team >= 0:
		return "owned"
	if not st.built:
		return "unbuilt"
	if st.burnt or st.burn > 0.0:
		return "burning"
	if st._char > 0.0:
		return "scorched"
	if st.toss != null:
		return "tossed"
	var cell := _draw_cell(st)
	if _draw_waiting.has(cell) or _draw_waiting.has(Vector3i(cell.x, cell.y, int(_late_blocks.get(cell, 0)) + 1)):
		return "waiting"
	for m in st.model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		for i in (mesh.get_surface_count() if mesh else 0):
			var mat := (m as MeshInstance3D).get_active_material(i) as ShaderMaterial
			if mat and mat.get_shader_parameter("local_space") == true:
				return "local_space"
	return "other"
