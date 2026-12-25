class_name ClientLoad
extends RefCounted
## A client's world starts empty; the host sends it the battle as it stands once
## it says it's ready (World._client_ready): the ground's shapes and kinds, then
## every entity it may know of, in a few compressed messages, then word that
## that's all (World._rpc_join_map, _rpc_join_ents, _rpc_join_end, which hand
## them here). The client lays the ground out on a worker thread while the rest
## comes in, then builds what stands on it a slice at a time, then works out
## the cover map; the loading screen stays up meanwhile (main.gd), so the
## battle isn't built in a few huge frames after it's shown, and the connection
## is answered every frame, so the stream doesn't stall behind the building.
## Whatever the host sends meanwhile (new entities, changes, removals) queues
## up behind it (queued). One per World (world.client_load); a host's does
## nothing.

const LOAD_SLICE_US := 45000  # building per frame under the loading screen (it still moves, at 15 fps or so)
## Where the rest of a frame is slow (the graphics card drawing the battle
## behind the loading screen, shaders compiling), the building takes half as
## long as that, up to this. Held to LOAD_SLICE_US, a load waits on how many
## frames it's cut into: a hundred frames of a second each to do five
## seconds' work.
const LOAD_SLICE_MAX_US := 200000
## (client, waiting for the map or the ground) How long a frame stays on the
## line answering the host (us), and, building its entities, how often the
## host is answered meanwhile.
const STREAM_WAIT_US := 30000
const STREAM_ANSWER_US := 5000

var w: World
var _join_n := 0  # how many entities the host is sending
var _join_got := 0  # and how many have come (-1: the host has been told)
var _join_ground := false  # the ground has come
var _join_end := false  # and everything else
var _join_landform := PackedFloat32Array()
var _join_kinds := PackedByteArray()  # the host's ground kinds, until laid
var _load_q: Array = []  # [eid, kind ("" once gone), props], to build in the order they came
var _load_i := 0
## eid -> its record in _load_q, while it waits (World._rpc_despawn and
## _rpc_props change it there).
var queued := {}
var _load_step := 0
var slice_us := LOAD_SLICE_US  # this frame's building (see LOAD_SLICE_MAX_US)
var _ticked_us := 0  # when the last frame's building ended
var _load_built := 0
var _load_cells := 0  # cover cells to work out after the building
var _cover_batch := 512  # and how many at a time (as many as take about a third of a slice)
var _ground_task := -1
var _ground_water: WaterMap  # the water laid out off the main thread, then handed over
var _landform_laid := false  # the landform went in on the main thread (native), not on the ground's worker
var ground_part := 0  # (loading) which part of _ground_done is next
var _load_held := {}  # (FL_DEBUG_LOAD) what the load waited on, and when last
var _held_from := {}  # (FL_DEBUG_LOAD) and when it began to
## (loading) How long the load has waited on the view (_load_done's holds), and
## whether it has given up on it: the holds keep things from popping in after
## the curtain lifts, but none may keep the loading screen up for ever. Past
## HOLD_MAX_MS the battle is shown as it stands and the rest follows. A frame
## counts for HOLD_FRAME_MS at most: a hidden window may draw none for minutes,
## and nothing was being built then.
var _hold_ms := 0
var _hold_last := 0
var gave_up := false
const HOLD_MAX_MS := 12000
const HOLD_FRAME_MS := 1000
var _lf_last := 0  # (FL_DEBUG_LOAD profiling) when the last warming frame began

# (client, loading) The roads' ribbons worked out ahead of the ground, on a
# worker: the roads they were asked for, kind by kind, and what came of them
# (RoadRibbons.road_arrays).
var _roads_task := -1
var _roads_asked: Array = []
var _roads_made: Array = []
var _roads_wides: Array = []
var _roads_bridges: Array = []

## (FL_DEBUG_LOAD, a client) What each step of ClientLoad.tick has cost: the time
## spent in it, and the frames it was the step for (a step that waits, on the
## host or on the buildings in view, takes many frames and little time).
const LOAD_STEPS := ["Waiting for the map", "Street furniture", "Shaping the ground", "Moving in", "Taking cover"]
var _step_us := PackedInt64Array([0, 0, 0, 0, 0])
var _step_frames := PackedInt32Array([0, 0, 0, 0, 0])


func _init(world: World) -> void:
	w = world


## (World._rpc_join_map) The ground's shapes and kinds, the water, roads and
## town, and how many entities are coming.
func take_map(pk: Array) -> void:
	var d: Variant = World._unpack(pk)
	if not d is Dictionary:
		push_error("The host's map didn't unpack.")
		return
	var relief: Variant = d.get("landform", PackedFloat32Array())
	if not Landform.valid(relief, MapDims.N):
		push_error("The host terrain is invalid.")
		return
	_join_landform = relief
	_join_n = int(d.get("n", 0))
	_join_got = 0
	tell_had()
	w.water.from_dict(d.get("water", {}))
	w.roads = d.get("roads", [[], [], []])
	w.decor = d.get("decor", [])
	w.town_rect = d.get("town", Rect2())
	_join_kinds = d.get("kinds", PackedByteArray())
	_join_ground = true
	w._load_mark("map")


## (World._rpc_join_ents) A lot of the entities, queued to be built.
func take_ents(pk: Array) -> void:
	var arr: Variant = World._unpack(pk)
	if not arr is Array:
		push_error("The host's entities didn't unpack.")
		return
	for it: Variant in arr:
		var k: Variant = it[1]
		queue_ent(int(it[0]), World.ENT_KINDS[int(k)] if k is int else String(k), it[2], it[3])
	_join_got += arr.size()
	tell_had()


## (World._rpc_join_end) That's everything the host had.
func stream_ended() -> void:
	_join_end = true
	w._load_mark("stream")
	if w.has_view:
		w._view_warm_up.call_deferred()


## (World._process, while loading) This frame's loading, its cost noted by
## step under FL_DEBUG_LOAD.
func frame() -> void:
	if not w._debug_load:
		tick()
		return
	var step := _load_step
	var began := Time.get_ticks_usec()
	tick()
	_step_us[step] += Time.get_ticks_usec() - began
	_step_frames[step] += 1
	if w.load_prof and step == 4:
		# (the wait for the view to warm up: whole frames, drawing included)
		var now := Time.get_ticks_usec()
		if _lf_last > 0:
			w.load_us["frame wall while warming"] = int(w.load_us.get("frame wall while warming", 0)) + now - _lf_last
		_lf_last = now


## (World._exit_tree) The world is going: the workers laying out its ground
## and roads are waited for (they work on its maps), and the water laid out
## for it lets go of its rip rap (which holds the water that holds it).
func stop_workers() -> void:
	if _ground_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_ground_task)
		_ground_task = -1
	if _roads_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_roads_task)
		_roads_task = -1
	if _ground_water != null and _ground_water.riprap != null:
		_ground_water.riprap.water = null


## (client) Tells the host once it has every entity it said it was sending,
## by saying it's ready again (a host sending them mid-build waits for the
## word: see build; any other has answered already, and lets it go).
func tell_had() -> void:
	if _join_got == _join_n and w.multiplayer.has_multiplayer_peer():
		_join_got = -1  # (said)
		w._client_ready.rpc_id(1)


## (client) An entity the host has told us of: built at once in a running
## battle; while we're loading, it waits its turn behind the rest.
func queue_ent(id: int, kind: String, props: Dictionary, state := PackedByteArray()) -> void:
	if w.entities.has(id) or queued.has(id):
		return
	w._spawn_states[id] = state
	if w.loaded:
		_build_ent(id, kind, props)
		return
	var rec := [id, kind, props]
	_load_q.append(rec)
	queued[id] = rec


func _build_ent(id: int, kind: String, props: Dictionary) -> void:
	var e := w._make(kind)
	e.world = w
	e.eid = id
	e.srv = false
	e.apply_props(props)
	e.name = "E%d" % id
	w._register(e)
	w.add_child(e)
	if e is Structure and w.structure_view != null:
		(e as Structure).defer_view = true
	e.on_spawned()
	if w._spawn_states.has(id):
		var data: PackedByteArray = w._spawn_states[id]
		w._spawn_states.erase(id)
		if not data.is_empty():
			var buffer := StreamPeerBuffer.new()
			buffer.data_array = data
			e.read_state(buffer)
		elif w.local_team >= 0:
			e.vis_mask &= ~(1 << w.local_team)
	if e is Structure:
		w._shash_add(e)
		w.terrain.structure_changed(e, true)
		if w.structure_view:
			w.structure_view.add(e)


## (client) A frame's worth of loading: the ground (and, meanwhile, the set
## dressing), then the entities and the cover map a slice at a time.
func tick() -> void:
	var t0 := Time.get_ticks_usec()
	slice_us = slice_for(t0 - _ticked_us if _ticked_us > 0 else 0)
	_steps()
	_ticked_us = Time.get_ticks_usec()
	w.load_spare_us = maxi(0, slice_us - (_ticked_us - t0))


## How long a frame's building may take, the last frame having spent `rest_us`
## on everything else.
static func slice_for(rest_us: int) -> int:
	return clampi(rest_us >> 1, LOAD_SLICE_US, LOAD_SLICE_MAX_US)


func _steps() -> void:
	var t0 := Time.get_ticks_usec()
	if w._load_t0 == 0:
		w._load_t0 = t0
	if not _join_end:
		_take_stream(_load_step == 0 and not _join_ground or _load_step == 2)
	match _load_step:
		0:
			if not _join_ground:
				_show_host_wait()
				return
			_lay_ground()
			_load_step = 1
			_load_stage("Laying out the town", 0.03)
		1:
			# (the street furniture stands on nothing the ground's work touches)
			w.set_decor(w.decor, w.town_rect)
			w._load_mark("decor")
			_load_step = 2
			_load_stage("Shaping the ground", 0.1)
		2:
			if _ground_task >= 0 and not WorkerThreadPool.is_task_completed(_ground_task):
				_load_stage("Shaping the ground", 0.1 + 0.08 * w.terrain.landform_progress)
				return
			# (a part a frame: the carved banks, the roads, the water's meshes)
			_ground_done(ground_part)
			ground_part += 1
			if ground_part < 4:
				return
			_load_step = 3
			_load_stage("Moving in", 0.2)
		3:
			_build_arrivals(t0)
		4:
			if _load_i < _load_q.size():
				_load_step = 3  # (more came in meanwhile)
				return
			_work_cover(t0)


## (step 0) What the loading screen says while the map hasn't come: how far a
## local server has got building it, or that the host is awaited.
func _show_host_wait() -> void:
	if LocalServer.pid > 0 and not LocalServer.build_progress.is_empty():
		var progress: Dictionary = LocalServer.build_progress
		w.build_stage.emit(String(progress.get("text", "Preparing the battlefield")), 0.14 + 0.26 * clampf(float(progress.get("frac", 0.0)) / 0.7, 0.0, 1.0))
	else:
		_load_stage("Waiting for the host", 0.0)


## (step 3) Builds the entities that have come, for a slice of the frame begun
## at `t0`; once the host has said that was all and the last is built, moves
## on to the cover.
func _build_arrivals(t0: int) -> void:
	# The host is answered as the building goes, every few milliseconds,
	# not once a frame: it sends the next lot of entities only on word
	# that the last came, and a frame here is a long one. With the
	# ground laid sooner than the entities come, building them waited
	# on that word going out.
	var answered := t0
	while Time.get_ticks_usec() - t0 < slice_us:
		if _load_i >= _load_q.size():
			if _join_end:
				break
			_take_stream(false)
			answered = Time.get_ticks_usec()
			if _load_i >= _load_q.size():
				break  # (nothing more has come yet)
		elif not _join_end and Time.get_ticks_usec() - answered > STREAM_ANSWER_US:
			_take_stream(false)
			answered = Time.get_ticks_usec()
		var rec: Array = _load_q[_load_i]
		_load_i += 1
		if String(rec[1]) == "":
			continue
		queued.erase(rec[0])
		_build_ent(int(rec[0]), String(rec[1]), rec[2])
		_load_built += 1
	# The camera goes to the base as soon as it has come, so the scenery
	# in view is built while the rest comes in, not after it. (A
	# mission's opening view is sent after its entities.)
	if not w.focused and String(w.settings.get("mission", "")) == "":
		w._try_focus()
	# With the curtain up, draw the opening view as its models arrive.
	# Waiting for the last entity compiles every first draw in one frame.
	if w.focused and LocalServer.pid > 0:
		w.visible = true
	if _load_i >= _load_q.size():
		_load_q.clear()
		_load_i = 0
		if _join_end:
			if _load_cells == 0:
				w._load_mark("entities")
			_load_cells = maxi(1, w.terrain._queue.size() - w.terrain._qhead)
			_load_step = 4
			# Drawn from here on, behind the loading screen: the battle's
			# shaders compile a few at a time as the last of the scenery
			# goes up, not all in the one frame the world first shows
			# (a hundred and more, half a second and more of one frame)
			w.visible = true
	_load_stage("Moving in", 0.2 + 0.7 * minf(1.0, float(_load_built) / maxf(1.0, _join_n)))


## (step 4) Works out the cover map for a slice of the frame begun at `t0`,
## then finishes the load.
func _work_cover(t0: int) -> void:
	# the cover every wall and hedge gives, worked out as the host did
	# when it laid the map out: in batches as big as fit the frame, and
	# at least as big as TerrainMap shares out over its worker threads
	while w.terrain._qhead < w.terrain._queue.size() and Time.get_ticks_usec() - t0 < slice_us:
		var c0 := Time.get_ticks_usec()
		w.terrain.tick(maxi(_cover_batch, TerrainMap.THREAD_CELLS))
		var took := maxi(1, Time.get_ticks_usec() - c0)
		_cover_batch = clampi(int(_cover_batch * (slice_us / 3.0) / took), 128, 1 << 16)
	var left: int = w.terrain._queue.size() - w.terrain._qhead
	if left > 0:
		_load_stage("Taking cover", 0.9 + 0.1 * (1.0 - float(left) / _load_cells))
	if w.terrain._queue.is_empty():
		_load_done()


## (client) What has come of the battlefield is taken in now, not at the next
## frame's poll. It comes as a few hundred pieces, and the host sends the next
## lot only on word that the last arrived: answering once a frame, a copy
## waited eight or ten frames for a map its host had sent in a tenth of a
## second. `waiting`: this frame has nothing to do but wait (for the map, or
## for the ground being laid on a worker), so it stays on the line for a
## while, answering as each lot comes.
func _take_stream(waiting: bool) -> void:
	# (a world put together by hand, as a test's, is in no tree and on no line)
	if not w.is_inside_tree() or not w.multiplayer.has_multiplayer_peer() or not w.multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		return
	w.multiplayer.poll()
	if not waiting:
		return
	var until := Time.get_ticks_usec() + STREAM_WAIT_US
	while Time.get_ticks_usec() < until and not _join_end:
		if _load_step == 0 and _join_ground:
			break  # (the map is here: on with the ground)
		if _load_step == 2 and (_ground_task < 0 or WorkerThreadPool.is_task_completed(_ground_task)):
			break
		OS.delay_msec(1)
		w.multiplayer.poll()


func _load_stage(text: String, frac: float) -> void:
	w.load_frac = frac
	# (the loading screen runs from where the client's empty world left it to
	# where main.gd's warm-up takes over)
	var start := 0.4 if LocalServer.pid > 0 and _join_ground else 0.14
	w.build_stage.emit(text, start + (0.72 - start) * frac)


## (client) The ground as the host has it: the water's shapes rasterized into
## the ground kinds and carved into the ground heights, and over that the kinds
## the host ended up with (a bridge deck or a paved square is road there
## because of the order its map was laid out in, which the shapes alone don't
## tell). Seconds of work, done on a worker thread while the rest comes in and
## the street furniture goes up; nothing else touches the ground meanwhile
## (entities wait to be built, effects aren't played, the cover map and the
## roads wait). The water is laid out by a WaterMap of its own, handed over
## when it's done, since the view reads the real one's decks every frame. (The
## carving says when it's done itself: Atmosphere takes the new heights to the
## view and the physics ground.)
func _lay_ground() -> void:
	_ground_water = WaterMap.new(w)
	_ground_water.from_dict(w.water.to_dict())
	# (the landform's own passes go here, in the native extension, which only
	# the main thread may call: a fraction of a second, where the worker's
	# script did them in seconds)
	_landform_laid = TerrainMap.native_landform()
	if _landform_laid:
		w.terrain.install_landform(_join_landform)
	_ground_task = WorkerThreadPool.add_task(_ground_job, false, "Laying out the ground")
	if w.has_view and w.atmo != null:
		# (the roads' ribbons hang on nothing the ground's work changes: on a
		# worker of their own meanwhile, see _rebuild_roads)
		_roads_asked = w.roads.duplicate(true)
		_roads_made = [[], [], []]
		_roads_wides = RoadRibbons.street_wides(w.decor)
		_roads_bridges = w.water.bridges.duplicate(true)
		_roads_task = WorkerThreadPool.add_task(_roads_job, false, "Laying the roads")


func _roads_job() -> void:
	for t in 3:
		var polys: Array = _roads_asked[t]
		if not polys.is_empty():
			_roads_made[t] = RoadRibbons.road_arrays(polys, t, _roads_wides, _roads_bridges)


## (client, loading) The ribbons of kind `t`'s roads if they were worked out
## ahead and the roads are still the ones asked for; else empty.
func roads_ahead(t: int) -> Array:
	if _roads_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_roads_task)
		_roads_task = -1
	if _roads_asked.size() <= t or _roads_asked[t] != w.roads[t]:
		return []
	var made: Array = _roads_made[t]
	_roads_made[t] = []
	_roads_asked[t] = []
	return made


func _ground_job() -> void:
	if not _landform_laid:
		w.terrain.install_landform(_join_landform)
	var wm := _ground_water
	if not wm.is_empty():
		wm.paint_kinds()
	var tm := w.terrain
	var k := _join_kinds
	if k.size() == tm.base.size():
		for i in k.size():
			if tm.base[i] != k[i]:
				tm.base[i] = k[i]
				tm._refresh_cell(i)
	if not wm.is_empty():
		wm.carve()


## The ground laid (the worker done), a part a frame while loading: `part` 0
## the water's carved banks and the bridges' decks, 1 the roads, 2 the water's
## meshes, 3 the air's survey of them.
func _ground_done(part: int) -> void:
	var t0 := Time.get_ticks_usec()
	match part:
		0:
			if _ground_task >= 0:
				WorkerThreadPool.wait_for_task_completion(_ground_task)
				_ground_task = -1
			var wm := _ground_water
			_ground_water = null
			_join_kinds = PackedByteArray()
			_join_landform = PackedFloat32Array()
			if wm and not wm.is_empty():
				w.water.deck = wm.deck
				w.water.mask = wm.mask
				w.water.riprap = wm.riprap
				if w.water.riprap:
					w.water.riprap.water = w.water
				w.water.version += wm.version
				wm.show_carved()
				# (the water was laid out with all the map's own bridges
				# standing: the ones down since, and those thrown across, as they are)
				for st: Structure in w.structures:
					if st.skind == StructureKind.BRIDGE and not st.gone:
						StructureBridges.sync_deck(st, true)
			w.terrain.version += 1
			w._load_mark("ground")
			_ground_part_ms("water, bridges", t0)
		1:
			w._rebuild_roads()
			_ground_part_ms("roads", t0)
		2:
			w._water_view(true)
			_ground_part_ms("water view", t0)
		3:
			# (the air's wind and rain over the water and ground)
			if w.has_view and not w.water.is_empty() and w.atmo != null and w.atmo.air:
				w.atmo.air.survey()
				_ground_part_ms("air survey", t0)


func _ground_part_ms(what: String, t0: int) -> void:
	if OS.has_environment("FL_DEBUG_LOAD"):
		print("LOAD ground: %s %.1f ms" % [what, (Time.get_ticks_usec() - t0) / 1000.0])


## (loading) Whether the load waits on this, noted.
func _held(what: String, waits: bool) -> bool:
	if waits and not gave_up and _hold_ms > HOLD_MAX_MS:
		gave_up = true
		push_warning("The loading screen waited %.0f s for the view (%s): showing the battle without it." % [HOLD_MAX_MS / 1000.0, what])
	if gave_up:
		return false
	if waits:
		var now := Time.get_ticks_msec()
		_load_held[what] = now
		if not _held_from.has(what):
			_held_from[what] = now
		var label := "Preparing " + what.get_slice(":", 0)
		if what == "light probes":
			label = "Lighting terrain · %d tiles prepared" % w.atmo.light_probes.laid
		_load_stage(label, 1.0)
	return waits


func _load_done() -> void:
	var now := Time.get_ticks_msec()
	if _hold_last > 0:
		_hold_ms += mini(now - _hold_last, HOLD_FRAME_MS)
	_hold_last = now
	w._try_focus()
	# the grass (its worker works out where nothing grows, the longest single
	# job) set going with the rest, from the first frame the load waits: on
	# the ground as it will be, every structure on it by now
	if w.atmo != null and w.atmo.grass != null and not w.atmo.grass.early and w.focused:
		w.atmo.grass.early = true
		w.atmo.grass.set_process(true)
	if _held("first soldier", w.view_warming):
		return
	if _held("soldiers", w.soldier_view != null and w.soldier_view.warming()):
		return
	if w.structure_view != null and w.structure_view.warming() and _held("scenery: " + w.structure_view.why, true):
		return
	if _held("street furniture", w._decor_node != null and w._decor_node.warming()):
		return
	if _held("light probes", w.atmo != null and w.atmo.light_probes != null and w.atmo.light_probes.warming(StructureView.LOAD_NEAR)):
		return
	if _held("sky and forest", w.atmo != null and w.atmo.warming()):
		return
	# the grass, while the loading screen is up still: grown after it lifted,
	# the field in front of the camera filled in and the paths and yards it
	# lays into the ground (its wear map) appeared a second or two into the
	# battle
	if w.atmo != null and w.atmo.grass != null and not w.atmo.grass.early and not gave_up:
		w.atmo.grass.early = true
		w.atmo.grass.set_process(true)
		return
	if _held("grass", w.atmo != null and w.atmo.grass != null and w.atmo.grass.warming()):
		return
	if OS.has_environment("FL_DEBUG_LOAD"):
		var last := []
		for k: String in _load_held:
			last.append("%s %.1f s (for %.1f s)" % [k, (int(_load_held[k]) - w._load_started) / 1000.0, (int(_load_held[k]) - int(_held_from[k])) / 1000.0])
		print("LOAD view: last waited on: " + ", ".join(last))
	w.loaded = true
	w._load_mark("client ready")
	if w.is_inside_tree() and w.multiplayer.get_unique_id() != 1:
		w._client_loaded.rpc_id(1)
		Net._long_timeout(1, false)
	w.set_process(false)
	w.visible = true  # (main.gd's warm-up draws its first frames behind the loading screen)
	queued.clear()
	w._load_mark("cover")
	if w.atmo and w.atmo.grass:
		w.atmo.grass.set_process(true)
	if w.hud:
		w.hud.refresh_minimap()
	w._try_focus()
	_load_stage("Ready", 1.0)
	if w._debug_load:
		for i in LOAD_STEPS.size():
			print("LOAD view: %-26s %6d ms in %4d frames" % [LOAD_STEPS[i], _step_us[i] / 1000, _step_frames[i]])
		var keys := w.load_us.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return int(w.load_us[a]) > int(w.load_us[b]))
		for k: String in keys.slice(0, 40):
			print("LOAD view cost: %-40s %7.1f ms  x%d" % [k, int(w.load_us[k]) / 1000.0, int(w.load_n.get(k, 0))])
		w.load_prof = false
		var bands := {}
		var focus: Vector3 = w.cam.focus_pos if w.cam else Vector3.ZERO
		for st: Structure in w.structures:
			if st.model != null:
				var band := mini(int(Defs.flat(st.position - focus).length() / 100.0), 10)
				bands[band] = int(bands.get(band, 0)) + 1
		print("LOAD view: built pieces by 100 m from the camera's focus: %s (focus %s, camera height %.0f)" % [bands, focus, w.cam.global_position.y if w.cam else 0.0])
		ModelBench.run(w)
		print("LOAD view: %d entities built %d ms and %d frames after the battle began to load (%s)" % [w.entities.size(), Time.get_ticks_msec() - w._load_started, Engine.get_frames_drawn() - w._load_frame0, ", ".join(w._load_marks)])
	if OS.has_environment("FL_DEBUG_NET"):
		print("JOIN loaded %d entities: %s" % [w.entities.size(), ", ".join(w._load_marks)])

