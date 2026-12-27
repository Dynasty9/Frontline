class_name Nav
extends RefCounted
## Infantry, wheeled and tracked 1 m grids share obstacles but have different terrain limits.

static var N := 1024
static var H := 512.0
const FREE := 0
const LOW := 1
const SLOW := 2
const SOLID := 3
const PAD_INF := 0.25
const PAD_VEH := 1.7
const INF_SLOPE := 0.85  # about 40 degrees
const WHEEL_SLOPE := 0.48  # about 26 degrees
const TRACK_SLOPE := 0.65  # about 33 degrees

var inf := NavRaster.new(N)
var veh := NavRaster.new(N)
var tracked := NavRaster.new(N)
var ikind := PackedByteArray()
var vkind := PackedByteArray()
var tkind := PackedByteArray()
## What stands in each cell: a number (see _packed) where it's one thing, a
## PackedInt64Array of them where it's several. (A list of lists a cell came to
## 89 MB on a two-kilometre map.)
var cell_objs := {}
var heat := PackedByteArray()  # per cell: how many fires burn close enough to hurt (see Fires); routes go round
## What can_step looks up of each cell (blocked for men, wheels or tracks; wet
## or dry), kept natively beside ikind, vkind and tkind: set wherever they
## are (_recompute, recompute_all), so that the native check decides the
## plain steps (see NavCells).
var step_cells := NavCells.new()
## (FL_CHECK_STEPS set: every step the native check decides is decided by the
## script's check too, and any that differ are counted and reported)
static var check_steps := OS.has_environment("FL_CHECK_STEPS")
static var steps_differing := 0
static var lines_differing := 0
var terrain: TerrainMap:
	set(value):
		terrain = value
		_reset_cells()  # (its ground decides which cells are wet)
var hnav_i: Variant = null  # hierarchical graphs over the three grids (see hnav.gd)
var hnav_v: Variant = null
var hnav_t: Variant = null
var _hier_next := 0
var _path_jobs := {}
var _path_order: Array[int] = []
var _path_head := 0
var _path_ticks := 0  # process_paths calls so far (a job's retry waits count in them)
var path_queue_peak := 0
var path_wait_max_ms := 0.0
var path_wait_max_ticks := 0
var path_cache_hits := 0
var _route_cache := {}
const ROUTE_CACHE_LIMIT := 128


func request_path(unit: Entity, destination: Vector3, vehicle: bool, team: int, care: float, done: Callable) -> void:
	var id := unit.eid
	var tracks: bool = vehicle and unit is Vehicle and unit.is_tracked()
	# A short clear step needs no graph search, especially a dash into cover.
	var grid := tracked if tracks else (veh if vehicle else inf)
	var hierarchy: HNav = hnav_t if tracks else (hnav_v if vehicle else hnav_i)
	var from := cell_of(unit.position)
	var to := cell_of(destination)
	# (A careful move weighs the danger of whole 16 m clusters, so a short
	# clear step needs none of it - a follower keeping his place, a dash into
	# cover - unless it's a retreat, which keeps well clear of known fire.
	# Sending every such step to the queue for want of being in one cluster
	# had men standing waiting for a route a few metres long whenever a lot
	# of them were moving at once.)
	var local_policy := care < 1.0 or hierarchy.cluster_of(from) == hierarchy.cluster_of(to)
	if local_policy and unit.position.distance_squared_to(destination) <= 16.0 * 16.0 and not grid.is_point_solid(from) and not grid.is_point_solid(to) and _line_free(unit.position, destination, vehicle, tracks):
		cancel_path(id)
		done.call(PackedVector3Array([Vector3(destination.x, 0, destination.z)]))
		return
	if not _path_jobs.has(id):
		_path_order.append(id)
	_sent.erase(id)
	_path_jobs[id] = [weakref(unit), destination, vehicle, team, care, done, Time.get_ticks_msec(), tracks, 0, 0, _path_ticks, 0, false]
	path_queue_peak = maxi(path_queue_peak, _path_jobs.size())


func cancel_path(id: int) -> void:
	_path_jobs.erase(id)
	_sent.erase(id)


## Routes planned a tick: a few as a rule, more while men stand waiting for
## theirs (a whole army ordered off at once queues a couple of hundred), up to
## a ceiling. Counted, not timed, so a battle plays out the same on any
## computer. (A route is ~0.07 ms in a big battle: the ceiling costs ~1 ms.)
const PATHS_PER_TICK := 4
const PATHS_PER_TICK_MAX := 16
const PATHS_BACKLOG_STEP := 8  # one more a tick for every this many waiting
## A route found afresh counts one more for every this many metres it runs:
## one across the map (two kilometres, 15 to 35 ms) counts as fifteen, so a
## tick plans one of those, not three or four together, while the short
## ones and those reused from the cache count one each.
const PATH_COST_METRES := 128.0
## A route that found no way while the graph still had repairs waiting is
## tried again after 1, 2, 4 ... ticks, at most this many apart, and once more
## as soon as the repairs are all done. (Tried every tick, a spot closed off by
## a new wall, too big for the quick look round its ends (NavRaster.
## disconnected), had the whole map searched for it, 15 to 40 ms, tick after
## tick until the graph caught up.)
const NO_WAY_RETRY_MAX_TICKS := 16


func process_paths(max_jobs := -1) -> void:
	# Fixed quotas keep command completion independent of machine speed.
	# Each query uses bounded local grids and the abstract graph.
	_path_ticks += 1
	if max_jobs < 0:
		max_jobs = mini(PATHS_PER_TICK_MAX, PATHS_PER_TICK + _path_jobs.size() / PATHS_BACKLOG_STEP)
	var count := 0
	var end := _path_order.size()
	while _path_head < end and count < max_jobs:
		var id := _path_order[_path_head]
		_path_head += 1
		var job: Array = _path_jobs.get(id, [])
		_path_jobs.erase(id)
		if job.is_empty():
			continue
		var unit: Entity = job[0].get_ref()
		if unit == null or unit.gone:
			continue
		var hierarchy: HNav = hnav_t if job[7] else (hnav_v if job[2] else hnav_i)
		if _path_ticks < int(job[8]) and hierarchy.has_work():
			# (no way last time, and its wait isn't up: back in the queue untried)
			_path_jobs[id] = job
			_path_order.append(id)
			continue
		_note_wait(job)
		var hits := path_cache_hits
		var result := find_path(unit.position, job[1], job[2], job[3], job[4], job[7])
		count += 1
		if path_cache_hits == hits:
			count += int(Defs.flat(unit.position - (job[1] as Vector3)).length() / PATH_COST_METRES)
		if result.is_empty() and hierarchy.has_work():
			# Missing edges during rebuilding do not mean unreachable. Retry
			# later, while unaffected orders can still make progress.
			_try_again(id, job)
			continue
		(job[5] as Callable).call(result)
	_trim_order()


func _note_wait(job: Array) -> void:
	path_wait_max_ms = maxf(path_wait_max_ms, Time.get_ticks_msec() - int(job[6]))
	path_wait_max_ticks = maxi(path_wait_max_ticks, _path_ticks - int(job[10]))


## No way yet, but the graph has repairs waiting: back in the queue, for later.
func _try_again(id: int, job: Array) -> void:
	job[8] = _path_ticks + mini(1 << int(job[9]), NO_WAY_RETRY_MAX_TICKS)
	job[9] = int(job[9]) + 1
	job[12] = false
	_path_jobs[id] = job
	_path_order.append(id)


## Drops the part of the queue already gone through.
func _trim_order() -> void:
	if _path_head == _path_order.size():
		_path_order.clear()
		_path_head = 0
	elif _path_head >= 1024:
		_path_order = _path_order.slice(_path_head)
		_path_head = 0


# --- routes searched for between ticks ----------------------------------------------
#
# A tick's last act hands the routes asked for to the native planner
# (send_paths), whose threads search while the host waits for its next tick,
# and the next tick begins by taking them back (take_paths), finishing any not
# done. A route is never handed over early or late, so a battle plays out the
# same on any computer. Without the extension the routes are searched here
# instead, a few a tick (process_paths).

## The most a tick sends: a route counts one, and one more for every
## PATH_COST_METRES it runs. (A whole army ordered off at once is on its way
## in a few ticks. Where there's no idle thread to search on, the browser, a
## tick has to do them all itself, so it sends fewer.)
static var SENT_PER_TICK := 24 if OS.has_feature("nothreads") else 40
## And the most searched for on the spot at the start of a tick, of those asked
## for since the last one ended: a squad ordered off by its player sets off at
## once, as ever.
static var SENT_AT_ONCE := 4 if OS.has_feature("nothreads") else 16
## (in a few rounds, as men who can't go by the first one's route may by the next's)
const ROUNDS_AT_ONCE := 4
const LIKE_TRIES := 2  # how many others' routes a man tries before he's searched for whatever the rest do
const ROUTE_LIKE := -1  # (in place of a number: he can go by the route of one sent before him, if it does for him)
const ROUTE_NO_WAY := 0  # (the planner's answers: see route_planner.rs)
const ROUTE_ROUGH := 2
const ROUTE_ASK := 3
var _planner: RefCounted = null
var _sent := {}  # unit's id -> the job sent for it, till take_paths (gone if he's been given another order)
var _sent_order: Array[Array] = []  # [id, job, its number with the planner (or ROUTE_LIKE) or its answer, the free cell a blocked start sets off by, its cache key]
var _told := PackedInt32Array()  # cells changed since the planner was last told
var _tell_all := true


## Hands the routes waiting to the planner, those asked for first going first:
## how many it sent, counted as SENT_PER_TICK says.
func send_paths(most := SENT_PER_TICK) -> int:
	if _planner == null or _path_jobs.is_empty():
		return 0
	_tell_planner()
	var points := 0
	var number := 0
	var keys := {}
	var end := _path_order.size()
	while _path_head < end and points < most:
		var id := _path_order[_path_head]
		_path_head += 1
		var job: Array = _path_jobs.get(id, [])
		_path_jobs.erase(id)
		if job.is_empty():
			continue
		var unit: Entity = job[0].get_ref()
		if unit == null or unit.gone:
			continue
		var h: HNav = hnav_t if job[7] else (hnav_v if job[2] else hnav_i)
		if _path_ticks < int(job[8]) and h.has_work():
			_path_jobs[id] = job
			_path_order.append(id)
			continue
		var sent: Array = [id, job, number, null, ""]
		_send(unit.position, h, sent, keys)
		points += 1
		if sent[2] is int and sent[2] != ROUTE_LIKE:
			number += 1
			points += int(Defs.flat(unit.position - (job[1] as Vector3)).length() / PATH_COST_METRES)
		_sent[id] = job
		_sent_order.append(sent)
	_trim_order()
	_planner.call("start")
	return points


## Works out a route's two ends and hands it to the planner, or puts its
## answer in sent[2] where that takes no search.
func _send(from: Vector3, h: HNav, sent: Array, keys: Dictionary) -> void:
	var job: Array = sent[1]
	var to: Vector3 = job[1]
	var vehicle: bool = job[2]
	var tracks: bool = job[7]
	var g: NavRaster = h.grid
	var a := cell_of(from)
	var from_exact := not g.is_point_solid(a)
	if not from_exact:
		# (by the nearest free cell first, and if that's round the far side of
		# a wall, by one he can step to: see _find_path)
		if job[12]:
			sent[3] = _free_start(g, a, from, vehicle, tracks)
			a = sent[3]
		else:
			a = _nearest_free(g, a)
	var b := cell_of(to)
	var end_exact := not g.is_point_solid(b)
	if not end_exact:
		b = _nearest_free(g, b)
	if g.is_point_solid(a) or g.is_point_solid(b) or g.disconnected(a, b):
		sent[2] = PackedVector3Array()
		return
	var last_step := end_exact or can_step(center(b), to, vehicle, tracks)
	if a == b:
		sent[2] = PackedVector3Array([to if last_step else center(b)])
		return
	var team: int = job[3]
	var policy := team if float(job[4]) > 0.0 and team >= 0 and team < 2 else -1
	if end_exact:
		var key := _cache_key(h, policy, a, b)
		var shared := _shared_route(key, from, to, vehicle, tracks)
		if not shared.is_empty():
			sent[2] = shared
			return
		sent[4] = key
		# (a squad goes by one route, not each man by his own: that's what keeps
		# it together. While the graph is under repair, no route is shared.)
		if keys.has(key) and int(job[11]) < LIKE_TRIES and not h.has_work():
			sent[2] = ROUTE_LIKE
			return
		keys[key] = true
	var ca := h.cluster_of(a)
	var cb := h.cluster_of(b)
	var by_a := 1.0
	var by_b := 1.0
	if policy >= 0:
		by_a += float(h.danger[policy][ca])
		by_b += float(h.danger[policy][cb])
	var ending := 0
	if not end_exact:
		ending = 2 if last_step and Defs.flat(center(b) - to).length() < 1.7 else 1
	_planner.call("add", 2 if tracks else (1 if vehicle else 0), h.graphs[policy + 1], from, to, a, b, from_exact, ending,
		PackedInt64Array(h.cl_nodes[ca] as Array), PackedInt64Array(h.cl_nodes[cb] as Array), by_a, by_b)


## Takes back the routes sent last tick, and those asked for since, and gives
## them to those who asked, in the order they were sent.
func take_paths() -> void:
	if _planner == null:
		process_paths()
		return
	_path_ticks += 1
	var back := _sent_order.size()
	_hand_out()
	var left := SENT_AT_ONCE
	if back > SENT_AT_ONCE or _path_jobs.size() > 2 * SENT_AT_ONCE:
		return  # (an army's worth: they all go to the threads, at this tick's end)
	for i in ROUNDS_AT_ONCE:
		if left <= 0 or _path_jobs.is_empty():
			break
		left -= maxi(1, send_paths(left))
		_hand_out()


func _hand_out() -> void:
	if _sent_order.is_empty():
		return
	var answers: PackedByteArray = _planner.call("finish")
	var taken := _sent_order
	_sent_order = []
	for sent: Array in taken:
		var id: int = sent[0]
		var job: Array = sent[1]
		if not is_same(_sent.get(id), job):
			continue  # (he's been told otherwise since)
		_sent.erase(id)
		var unit: Entity = job[0].get_ref()
		if unit == null or unit.gone:
			continue
		var h: HNav = hnav_t if job[7] else (hnav_v if job[2] else hnav_i)
		var route: PackedVector3Array
		if sent[2] is PackedVector3Array:
			route = sent[2]
		elif sent[2] == ROUTE_LIKE:
			route = _shared_route(sent[4], unit.position, job[1], job[2], job[7])
			if route.is_empty():
				job[11] = int(job[11]) + 1  # (it won't do for him)
				_path_jobs[id] = job
				_path_order.append(id)
				continue
		else:
			route = _planned(sent, answers[sent[2]], unit, h)
		if not job[12] and _starts_out_of_reach(unit.position, route, job[2], job[7]):
			job[12] = true  # (he sets off by the free cell beside him instead)
			_path_jobs[id] = job
			_path_order.append(id)
			continue
		_note_wait(job)
		if route.is_empty() and h.has_work():
			_try_again(id, job)
			continue
		(job[5] as Callable).call(route)


## Whether a unit in a blocked cell can't step to the start of the route from
## the nearest free one, and has another free cell beside it to set off from.
func _starts_out_of_reach(from: Vector3, route: PackedVector3Array, vehicle: bool, tracks: bool) -> bool:
	var g := tracked if tracks else (veh if vehicle else inf)
	var c := cell_of(from)
	if not g.is_point_solid(c) or (not route.is_empty() and can_step(from, route[0], vehicle, tracks)):
		return false
	return _free_start(g, c, from, vehicle, tracks) != c


## The planner's answer to a route sent, finished off where only the scripts can.
func _planned(sent: Array, answer: int, unit: Entity, h: HNav) -> PackedVector3Array:
	var job: Array = sent[1]
	var vehicle: bool = job[2]
	var tracks: bool = job[7]
	if answer == ROUTE_ASK:
		return find_path(unit.position, job[1], vehicle, job[3], job[4], tracks)
	if answer == ROUTE_NO_WAY:
		return PackedVector3Array()
	var route: PackedVector3Array = _planner.call("points", sent[2])
	if answer == ROUTE_ROUGH:
		route = _smooth(route, vehicle, tracks)
	if sent[3] != null and not can_step(unit.position, route[0], vehicle, tracks):
		route.insert(0, center(sent[3]))
	if sent[4] != "" and not route.is_empty() and not h.has_work():
		_keep_route(sent[4], route)
	return route


func _tell_planner() -> void:
	if not _tell_all and _told.is_empty():
		return
	var ground := terrain.base if terrain else PackedByteArray()
	var trenches := terrain.trench if terrain else PackedByteArray()
	var cells := [inf.solid, inf.weight, veh.solid, veh.weight, tracked.solid, tracked.weight, ikind, vkind, tkind, ground, trenches, heat]
	if _tell_all:
		_planner.call("reset", N, H, HNav.C, cells)
	else:
		_planner.call("tell", _told, cells)
	_tell_all = false
	_told.clear()


func _init() -> void:
	ikind.resize(N * N)
	vkind.resize(N * N)
	tkind.resize(N * N)
	heat.resize(N * N)
	_reset_cells()
	hnav_i = HNav.new(inf, false)
	hnav_v = HNav.new(veh, true)
	hnav_t = HNav.new(tracked, true)
	hnav_t.share_repairs(hnav_v)
	# keep vehicles off the outer rim (every cell set is passed on to the
	# hierarchical graphs, which keep their own copy: see HNav._solid)
	for i in N:
		for j: Variant in [0, 1, 2, N - 3, N - 2, N - 1]:
			for c: Vector2i in [Vector2i(i, j), Vector2i(j, i)]:
				veh.set_point_solid(c, true)
				tracked.set_point_solid(c, true)
				hnav_v.mark_dirty(c)
				hnav_t.mark_dirty(c)


# --- boats --------------------------------------------------------------------------

const BR := 2  # metres per boat cell
var boat := AStarGrid2D.new()
var boat_n := 0
var has_boats := false
var _boat_open := PackedByteArray()  # per boat cell: 1 where it's water all through (as the grid has it: not solid)
## How many open boat cells each block of BOAT_BLOCK x BOAT_BLOCK holds, so a
## search for the nearest water can tell at once that there's none near (a
## squad far inland) instead of looking at every cell round it.
const BOAT_BLOCK := 16
var _boat_blocks := PackedInt32Array()
var _boat_blocks_n := 0
## The bodies of water (the sea, the river, each pond), as the stretches of
## open cells along each row: the cell each starts at, in the map's order, and
## the body it belongs to.
var _boat_runs := PackedInt32Array()
var _boat_run_body := PackedInt32Array()
## Each body of water's bounds in boat cells, four to a body (lowest x and z,
## highest x and z), so a search for water of one body can tell at once that
## it's out of reach, or how many rings out it can first be.
var _boat_body_box := PackedInt32Array()


## Open water for boats, 2 m cells (built once the water's laid): deep water
## is open; shallows are open but dear (a boat only noses in to put men
## ashore); land and bridges (too low to pass under) are not.
func build_boat_grid(w: Variant) -> void:
	if w == null or w.is_empty():
		return
	boat_n = N / BR
	boat.region = Rect2i(0, 0, boat_n, boat_n)
	boat.cell_size = Vector2(BR, BR)
	boat.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	boat.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	boat.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	boat.update()
	boat.fill_solid_region(boat.region, true)
	var tb: PackedByteArray = terrain.base
	_boat_open.resize(boat_n * boat_n)
	_boat_open.fill(0)
	_boat_blocks_n = (boat_n + BOAT_BLOCK - 1) / BOAT_BLOCK
	_boat_blocks.resize(_boat_blocks_n * _boat_blocks_n)
	_boat_blocks.fill(0)
	for bz in boat_n:
		var row := bz * BR * N
		for bx in boat_n:
			if tb[row + bx * BR] >= TerrainMap.WATER:
				_open_boat_cell(bx, bz, w)
	has_boats = true
	_label_boats()


## Opens a boat cell to boats if it's water all through, dear where it shoals.
func _open_boat_cell(bx: int, bz: int, w: WaterMap) -> void:
	var tb: PackedByteArray = terrain.base
	var i0 := bz * BR * N + bx * BR
	var deep := 0
	for dz in BR:
		for dx in BR:
			var i := i0 + dz * N + dx
			var k: int = tb[i]
			if k == TerrainMap.WATER and not w.on_deck_i(i):
				deep += 1
			elif k != TerrainMap.SHALLOW:
				return
	_boat_open[bz * boat_n + bx] = 1
	_boat_blocks[(bz / BOAT_BLOCK) * _boat_blocks_n + bx / BOAT_BLOCK] += 1
	boat.set_point_solid(Vector2i(bx, bz), false)
	if deep < BR * BR:
		boat.set_point_weight_scale(Vector2i(bx, bz), 5.0)


## A deck laid over the water or dropped into it: the boat cells under the
## map cells that changed are looked at again, and no others. (The whole grid
## again was 40 ms of one tick for a bridge on a two-kilometre map, and 150 ms
## where there's a coast.)
func boats_under(cells: PackedInt32Array, w: WaterMap) -> void:
	var seen := {}
	var differs := false
	for i in cells:
		var c := Vector2i((i % N) / BR, (i / N) / BR)
		if seen.has(c):
			continue
		seen[c] = true
		var j := c.y * boat_n + c.x
		var was := _boat_open[j]
		if was == 1:
			_boat_blocks[(c.y / BOAT_BLOCK) * _boat_blocks_n + c.x / BOAT_BLOCK] -= 1
		_boat_open[j] = 0
		boat.set_point_solid(c, true)
		_open_boat_cell(c.x, c.y, w)
		differs = differs or _boat_open[j] != was
	if differs:
		_label_boats()


## Labels the separate bodies of water (a boat can't get from one to another),
## each taking the next number as its first cell is come to, row by row. The
## open stretches of each row are found by the array's own search, and one
## that touches a stretch of the row before is of the same water.
func _label_boats() -> void:
	_boat_runs.clear()
	var ends := PackedInt32Array()
	var first := PackedInt32Array()  # per stretch: an earlier one of the same water (itself: the water's first)
	var above := 0  # the first stretch that could still touch this one from the row before
	var i := _boat_open.find(1)
	while i >= 0:
		var row_end := (i / boat_n + 1) * boat_n
		var end := _boat_open.find(0, i)
		if end < 0 or end > row_end:
			end = row_end
		var run := ends.size()
		_boat_runs.append(i)
		ends.append(end)
		first.append(run)
		var from := i - boat_n
		var to := end - boat_n
		while ends[above] <= from:
			above += 1
		var k := above
		while k < run and _boat_runs[k] < to:
			var a := k
			while first[a] != a:
				a = first[a]
			var b := run
			while first[b] != b:
				b = first[b]
			first[maxi(a, b)] = mini(a, b)
			k += 1
		i = _boat_open.find(1, end) if end < _boat_open.size() else -1
	_boat_run_body.resize(ends.size())
	_boat_body_box.clear()
	var label := 0
	for run in ends.size():
		var body := label
		if first[run] == run:
			_boat_run_body[run] = label
			_boat_body_box.append_array([boat_n, boat_n, -1, -1])
			label += 1
		else:
			body = _boat_run_body[first[run]]  # (an earlier one, so it's numbered)
			_boat_run_body[run] = body
		var z := _boat_runs[run] / boat_n
		var b := body * 4
		_boat_body_box[b] = mini(_boat_body_box[b], _boat_runs[run] - z * boat_n)
		_boat_body_box[b + 1] = mini(_boat_body_box[b + 1], z)
		_boat_body_box[b + 2] = maxi(_boat_body_box[b + 2], ends[run] - 1 - z * boat_n)
		_boat_body_box[b + 3] = maxi(_boat_body_box[b + 3], z)


## Which body of water a boat cell is in (-1: land).
func _body_of(c: Vector2i) -> int:
	var i := c.y * boat_n + c.x
	return _boat_run_body[_boat_runs.bsearch(i, false) - 1] if _boat_open[i] == 1 else -1


## Which body of water p is in (-1: none).
func water_body(p: Vector3) -> int:
	if not has_boats:
		return -1
	return _body_of(boat_cell(p))


func boat_cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(floori((p.x + H) / BR), 0, boat_n - 1), clampi(floori((p.z + H) / BR), 0, boat_n - 1))


func boat_center(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * BR - H, WaterMap.LEVEL, (c.y + 0.5) * BR - H)


## Can a boat be here?
func boat_ok(p: Vector3) -> bool:
	return has_boats and not boat.is_point_solid(boat_cell(p))


## Open water all the way from a to b, for a hull `half_w` metres either side
## of her keel (checked a cell apart down the middle and both sides).
func boat_line(a: Vector3, b: Vector3, half_w := 0.0) -> bool:
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var dist := d.length()
	if dist < 0.01:
		return boat_ok(a)
	var side := Vector3(-d.z, 0.0, d.x) / dist * half_w
	for k in int(dist / BR) + 1:
		var p := a + d * minf(k * BR / dist, 1.0)
		if not boat_ok(p) or (half_w > 0.0 and (not boat_ok(p + side) or not boat_ok(p - side))):
			return false
	return boat_ok(b)


## The nearest water a boat can reach to p (within r metres) - in that body
## of water, if one is given - or INF.
func nearest_boat(p: Vector3, r := 60.0, body := -1) -> Vector3:
	if not has_boats:
		return Vector3.INF
	var c := boat_cell(p)
	if not boat.is_point_solid(c) and (body < 0 or _body_of(c) == body):
		return boat_center(c)
	var reach := int(r / BR)
	var k0 := _first_wet_ring(c, reach)
	if k0 < 0:
		return Vector3.INF
	if body >= 0:
		# (no ring nearer than the body's bounds has a cell of it: water of
		# another body near p, a lake by a squad far from the sea, would
		# otherwise have every ring out to `reach` searched cell by cell)
		if body * 4 + 3 >= _boat_body_box.size():
			return Vector3.INF
		var b := body * 4
		var off := maxi(maxi(_boat_body_box[b] - c.x, c.x - _boat_body_box[b + 2]), maxi(_boat_body_box[b + 1] - c.y, c.y - _boat_body_box[b + 3]))
		if off > reach:
			return Vector3.INF
		k0 = maxi(k0, off)
	for k in range(k0, reach + 1):
		var best := Vector2i(-1, -1)
		var bd := 1e9
		for dz in range(-k, k + 1):
			for dx: Variant in [-k, k] if absi(dz) != k else range(-k, k + 1):
				var q := c + Vector2i(dx, dz)
				if q.x < 0 or q.y < 0 or q.x >= boat_n or q.y >= boat_n or boat.is_point_solid(q):
					continue
				if body >= 0 and _body_of(q) != body:
					continue
				var d := float(dx * dx + dz * dz)
				if d < bd:
					bd = d
					best = q
		if best.x >= 0:
			return boat_center(best)
	return Vector3.INF


## The nearest ring round boat cell c (counted out from 1, as nearest_boat
## goes) that could have open water on it, from the blocks' counts: no ring
## nearer has a single open cell, so nearest_boat starts there and finds what
## it would have found ring by ring. -1 if there's none within `reach`.
func _first_wet_ring(c: Vector2i, reach: int) -> int:
	var bn := _boat_blocks_n
	var x0 := maxi(0, (c.x - reach) / BOAT_BLOCK)
	var x1 := mini(bn - 1, (c.x + reach) / BOAT_BLOCK)
	var z0 := maxi(0, (c.y - reach) / BOAT_BLOCK)
	var z1 := mini(bn - 1, (c.y + reach) / BOAT_BLOCK)
	var best := reach + 1
	for bz in range(z0, z1 + 1):
		var dz := maxi(0, maxi(bz * BOAT_BLOCK - c.y, c.y - (bz * BOAT_BLOCK + BOAT_BLOCK - 1)))
		if dz >= best:
			continue
		for bx in range(x0, x1 + 1):
			if _boat_blocks[bz * bn + bx] == 0:
				continue
			var d := maxi(dz, maxi(0, maxi(bx * BOAT_BLOCK - c.x, c.x - (bx * BOAT_BLOCK + BOAT_BLOCK - 1))))
			if d < best:
				best = d
	return maxi(1, best) if best <= reach else -1


## A boat's way across the water to (the water nearest) `to`; empty if
## there's none (another river, a lake, a bridge in the way).
func find_boat_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := nearest_boat(from, 30.0)
	if a == Vector3.INF:
		return out
	var b := nearest_boat(to, 160.0, water_body(a))  # (on the water it's on)
	if a == Vector3.INF or b == Vector3.INF:
		return out
	var pts := boat.get_point_path(boat_cell(a), boat_cell(b))
	for i in pts.size():
		if i % 3 != 0 and i != pts.size() - 1:
			continue  # (every 6 m is plenty to steer by)
		out.append(Vector3(pts[i].x + BR * 0.5 - H, WaterMap.LEVEL, pts[i].y + BR * 0.5 - H))
	return out


## Builds the abstract graphs once the map is laid out.
func finalize() -> void:
	# (the three grids' regions at once, each on a worker of its own, while the
	# graphs are built: a region is read off its grid's cells alone, which
	# nothing writes meanwhile, and nothing asks for one until both are done)
	var grids: Array[NavRaster] = [inf, veh, tracked]
	if OS.has_feature("nothreads"):
		HNav.build_all([hnav_i, hnav_v, hnav_t])
		for grid in grids:
			grid.build_regions()
	else:
		var task := WorkerThreadPool.add_group_task(func(g: int) -> void: grids[g].build_regions(), grids.size(), -1, true, "Nav: regions")
		HNav.build_all([hnav_i, hnav_v, hnav_t])
		World.wait_group(task)
	if ClassDB.class_exists("RoutePlanner") and not OS.has_environment("FL_GD_PATHS"):
		_planner = ClassDB.instantiate("RoutePlanner")
		_tell_planner()  # (the whole map, 40 ms: while it's loading, not in the first tick)


## A tick's share of route repairs, in HNav.update's work points: a few
## steps, at most ~4.5 ms where fire has made the ground dear to search
## (a whole repair at once was up to 20). Less leaves a battle's repairs
## always behind, and a route isn't reused while any are (find_path).
const REPAIR_POINTS := 20


## Re-links clusters whose walls changed, sharing the quota between movement classes (a road
## being laid or a village flattened dirties dozens at once). Counted, not
## timed: if how much gets re-linked each tick hung on how fast this computer
## is, one seed would route men differently from one run to the next. (It was
## a 1.2 ms budget, when one cluster took several ms in GDScript, so in effect
## it was one a tick, now and then two. A repair now redoes only what changed,
## well under a millisecond as a rule.)
func update_hier(clusters := 1) -> void:
	for i in clusters:
		var found := false
		for attempt in 3:
			var h: HNav = hnav_i if _hier_next == 0 else (hnav_v if _hier_next == 1 else hnav_t)
			_hier_next = (_hier_next + 1) % 3
			if h.has_work():
				h.update(REPAIR_POINTS)
				found = true
				break
		if not found:
			return


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(floori(p.x + H), 0, N - 1), clampi(floori(p.z + H), 0, N - 1))


func center(c: Vector2i) -> Vector3:
	return Vector3(c.x - H + 0.5, 0.0, c.y - H + 0.5)


func kind_at(p: Vector3) -> int:
	var c := cell_of(p)
	return ikind[c.y * N + c.x]


func vkind_at(p: Vector3, tracks := false) -> int:
	var c := cell_of(p)
	return tkind[c.y * N + c.x] if tracks else vkind[c.y * N + c.x]


func walkable(p: Vector3) -> bool:
	return kind_at(p) != SOLID and (not terrain or not terrain.world.water or not terrain.world.water.too_deep(p))


func add_structure(st: Structure) -> void:
	for part: Variant in st.nav_parts():
		_raster(st, part)


func remove_structure(st: Structure) -> void:
	var touched := {}
	for idx: Variant in st.nav_cells:
		touched[idx] = true
	st.nav_cells.clear()
	for idx: Variant in touched:
		_take_out(idx, st.eid)
		if terrain != null and terrain._nav_hold:
			terrain._nav_refresh(idx)  # (see _raster)
		else:
			_recompute(idx)


## One thing standing in a cell, as cell_objs keeps it.
static func _packed(eid: int, ik: int, vk: int) -> int:
	return (eid << 4) | (ik << 2) | vk


func _put_in(idx: int, eid: int, ik: int, vk: int) -> void:
	var one := _packed(eid, ik, vk)
	var had: Variant = cell_objs.get(idx)
	if had == null:
		cell_objs[idx] = one
	elif had is int:
		cell_objs[idx] = PackedInt64Array([had, one])
	else:
		var several: PackedInt64Array = had
		several.append(one)
		cell_objs[idx] = several


func _take_out(idx: int, eid: int) -> void:
	var left := PackedInt64Array()
	for one in _standing_in(idx):
		if one >> 4 != eid:
			left.append(one)
	if left.is_empty():
		cell_objs.erase(idx)
	elif left.size() == 1:
		cell_objs[idx] = left[0]
	else:
		cell_objs[idx] = left


## Everything standing in a cell, each as _packed has it.
func _standing_in(idx: int) -> PackedInt64Array:
	var had: Variant = cell_objs.get(idx)
	if had == null:
		return PackedInt64Array()
	return PackedInt64Array([had]) if had is int else had


## The highest kind for men, and for vehicles, of what stands in a cell
## holding `had` (cell_objs' value), as _packed has them: men's << 2, vehicles'.
static func _worst(had: Variant) -> int:
	if had is int:
		return (had as int) & 15
	var ik := 0
	var vk := 0
	for one in had as PackedInt64Array:
		ik = maxi(ik, one & 12)
		vk = maxi(vk, one & 3)
	return ik | vk


func _raster(st: Structure, part: Dictionary) -> void:
	var c: Vector2 = part.c
	var h: Vector2 = part.h
	var yaw: float = part.yaw
	var ik: int = part.i
	var vk: int = part.v
	if ik == FREE and vk == FREE:
		return
	var pad := PAD_VEH if vk != FREE else PAD_INF
	var ex := absf(cos(yaw)) * (h.x + pad) + absf(sin(yaw)) * (h.y + pad)
	var ez := absf(sin(yaw)) * (h.x + pad) + absf(cos(yaw)) * (h.y + pad)
	var x0 := clampi(floori(c.x - ex + H), 0, N - 1)
	var x1 := clampi(floori(c.x + ex + H), 0, N - 1)
	var z0 := clampi(floori(c.y - ez + H), 0, N - 1)
	var z1 := clampi(floori(c.y + ez + H), 0, N - 1)
	var hi := h + Vector2(PAD_INF, PAD_INF)
	var hv := h + Vector2(PAD_VEH, PAD_VEH)
	# While a map is laid out its cells are weighed once, when it's done
	# (TerrainMap.hold_nav): what stands in a cell is only noted till then,
	# like the ground under it. A battle's map puts walls in sixty thousand
	# cells, many of them several times over, and weighing each as it came was
	# a second of a host's loading, all of it done again at the end.
	var held: bool = terrain != null and terrain._nav_hold
	# (Defs.point_in_obb for the two boxes, its sums written out with the
	# part's axes worked out once: two calls a cell, and the axes made again
	# in each, were most of what putting up a wall cost)
	var axes: Array = Defs._axes(yaw)
	var along: Vector2 = axes[0]
	var across: Vector2 = axes[1]
	var blocks_i := ik != FREE
	var blocks_v := vk != FREE
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			var d := Vector2(x - H + 0.5, z - H + 0.5) - c
			var da := absf(d.dot(along))
			var dc := absf(d.dot(across))
			var in_i := blocks_i and da <= hi.x and dc <= hi.y
			var in_v := blocks_v and da <= hv.x and dc <= hv.y
			if not in_i and not in_v:
				continue
			var idx := z * N + x
			_put_in(idx, st.eid, ik if in_i else FREE, vk if in_v else FREE)
			st.nav_cells.append(idx)
			if held:
				terrain._nav_refresh(idx)
			else:
				_recompute(idx)


func _recompute(idx: int) -> void:
	var ik := 0
	var vk := 0
	var tk := 0
	if terrain and not terrain.slopes.is_empty():
		var slope: float = terrain.slopes[idx]
		ik = SOLID if slope > INF_SLOPE else FREE
		var footprint: float = terrain.vehicle_slopes[idx] if not terrain.vehicle_slopes.is_empty() else slope
		vk = SOLID if footprint > WHEEL_SLOPE else FREE
		tk = SOLID if footprint > TRACK_SLOPE else FREE
	var had: Variant = cell_objs.get(idx)
	if had != null:
		var worst := _worst(had)
		ik = maxi(ik, worst >> 2)
		vk = maxi(vk, worst & 3)
		tk = maxi(tk, worst & 3)
	var b := -1
	if terrain and not terrain.base.is_empty():
		b = terrain.base[idx]
	# (a dry cell is never too deep: WaterMap.cell_too_deep would only find it dry)
	var wet := b < 0 or b == TerrainMap.WATER or b == TerrainMap.SHALLOW
	if wet and terrain and terrain.world.water and terrain.world.water.cell_too_deep(terrain.center(idx)):
		ik = SOLID  # deep water: nobody walks or drives through it (boats have their own grid)
		vk = SOLID
		tk = SOLID
	ikind[idx] = ik
	vkind[idx] = vk
	tkind[idx] = tk
	step_cells.set_cell(idx, ik, vk, tk, b, heat[idx] > 0)  # (sync_cell, the ground read once)
	if not _tell_all:
		_told.append(idx)
	var c := Vector2i(idx % N, idx / N)
	var ti := terrain.nav_weight(idx, false) if terrain else 1.0
	var tv := terrain.nav_weight(idx, true) if terrain else 1.0
	if heat[idx] > 0:
		# a fire: men go well round it if there's any way round at all, and
		# drivers would rather not
		ti *= 8.0
		tv *= 2.5
	var rim := c.x < 3 or c.y < 3 or c.x >= N - 3 or c.y >= N - 3
	var i_solid := ik == SOLID
	var v_solid := vk == SOLID or rim
	var t_solid := tk == SOLID or rim
	# (each grid answers with the weight as it keeps it, and the hierarchical
	# graphs are handed that, rather than each asking its grid back)
	var iw := inf.set_cell(c, idx, i_solid, _INF_COST[ik] * ti)
	var vw := veh.set_cell(c, idx, v_solid, (1.0 if vk == FREE else 9.0) * tv)
	var tw := tracked.set_cell(c, idx, t_solid, (1.0 if tk == FREE else 9.0) * tv)
	if hnav_i == null:
		return
	var ci: int = hnav_i.cluster_of(c)
	hnav_i.mark_cell(c, idx, ci, i_solid, iw)
	if hnav_v:
		hnav_v.mark_cell(c, idx, ci, v_solid, vw)
	if hnav_t:
		hnav_t.mark_cell(c, idx, ci, t_solid, tw)


func terrain_changed(idx: int) -> void:
	_recompute(idx)


const _INF_COST: Array[float] = [1.0, 4.0, 7.0, 1.0]


## Every cell worked out again, as _recompute does one: laying a map out holds
## the navigation back and then releases every cell of it at once
## (TerrainMap.release_nav). A million calls of _recompute, and of the five
## helpers each one calls, were fifteen seconds of a host's loading; here the
## same sums run once over the grid, written straight into the rasters (whose
## regions and hierarchy aren't worked out yet; if they are, cell by
## cell as before).
func recompute_all() -> void:
	var n := N * N
	var settled := [hnav_i, hnav_v, hnav_t].any(func(h: HNav) -> bool: return h != null and (h.built or not h._local.is_empty()))
	if not inf.regions.is_empty() or not veh.regions.is_empty() or not tracked.regions.is_empty() or settled:
		for idx in n:
			_recompute(idx)
		return
	# What the per-cell pass can't do on a worker (calls and untyped values, see
	# AGENTS.md on worker threads): the objects standing in cells, and which wet
	# cells are too deep, worked out here first.
	var job := NavRows.new(self)
	for idx: Variant in cell_objs:
		var worst := _worst(cell_objs[idx])
		job.obj_i[idx] = worst >> 2
		job.obj_v[idx] = worst & 3
		job.has_obj[idx] = 1
	# (only the wet cells are looked at, found by the array's own search: a
	# million cells asked one by one was most of a second of a host's loading.
	# Deep water off a deck is too deep whatever its bed, WaterMap.cell_too_deep's
	# first answers; a ford's cell hangs on its bed: WaterMap.fords_too_deep.)
	var water: Variant = terrain.world.water if terrain != null else null
	if water != null and not job.base.is_empty():
		var decked: bool = not water.deck.is_empty()
		var idx := job.base.find(TerrainMap.WATER)
		while idx >= 0:
			if not (decked and water.deck[idx] == 1):
				job.deep[idx] = 1
			idx = job.base.find(TerrainMap.WATER, idx + 1)
		for i: int in water.fords_too_deep():
			job.deep[i] = 1
	var bands := (N + NavRows.BAND - 1) >> 4
	if OS.has_feature("nothreads"):
		for b in bands:
			job.band(b)
	else:
		var task := WorkerThreadPool.add_group_task(job.band, bands, -1, true, "Nav: cells")
		World.wait_group(task)
	ikind = job.iks
	vkind = job.vks
	tkind = job.tks
	_reset_cells()
	inf.solid = job.i_solid
	inf.weight = job.i_weight
	veh.solid = job.v_solid
	veh.weight = job.v_weight
	tracked.solid = job.t_solid
	tracked.weight = job.t_weight
	for g: NavRaster in [inf, veh, tracked]:
		g.changed.clear()  # (the graphs are built from the grids as they are now)


## The cells within r of p.
func cells_within(p: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var c := cell_of(p)
	var ri := int(ceil(r))
	for z in range(maxi(0, c.y - ri), mini(N, c.y + ri + 1)):
		for x in range(maxi(0, c.x - ri), mini(N, c.x + ri + 1)):
			if Vector2(x + 0.5 - H - p.x, z + 0.5 - H - p.z).length() <= r:
				out.append(z * N + x)
	return out


## One more fire (d = 1) or one fewer (d = -1) burns too close to stand in a
## cell: men's routes go well round it if there's any way round at all, and
## drivers would rather not (Fires._heat_up).
func heat_cell(idx: int, d: int) -> void:
	var was := heat[idx] > 0
	heat[idx] = clampi(heat[idx] + d, 0, 255)
	if (heat[idx] > 0) != was:
		_recompute(idx)


func _nearest_free(g: NavRaster, c: Vector2i, radius := 9) -> Vector2i:
	for r in range(1, radius + 1):
		for dx in range(-r, r + 1):
			for dz: Variant in [-r, r]:
				var a := Vector2i(c.x + dx, c.y + dz)
				if g.is_in_boundsv(a) and not g.is_point_solid(a) and (not terrain or not terrain.world.water or not terrain.world.water.too_deep(center(a))):
					return a
				var b := Vector2i(c.x + dz, c.y + dx)
				if g.is_in_boundsv(b) and not g.is_point_solid(b) and (not terrain or not terrain.world.water or not terrain.world.water.too_deep(center(b))):
					return b
	return c


## A man standing in a blocked cell: a wall's cell is solid, but the wall
## is thinner than the cell, so a man at a window or in a doorway (or pressed
## into a corner by a blast) can stand in it. The free cell nearest him that
## he can step straight to, on his own side of the wall (c if there's none).
func _free_start(g: NavRaster, c: Vector2i, from: Vector3, vehicle: bool, tracks: bool) -> Vector2i:
	var best := c
	var bd := INF
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var n := Vector2i(c.x + dx, c.y + dz)
			if not g.is_in_boundsv(n) or g.is_point_solid(n):
				continue
			var p := center(n)
			var d := Vector2(p.x - from.x, p.z - from.z).length_squared()
			if d >= bd or (terrain and terrain.world.water and terrain.world.water.too_deep(p)):
				continue
			if can_step(from, p, vehicle, tracks):
				bd = d
				best = n
	return best


func nearest_walkable(p: Vector3, vehicle := false, tracks := false) -> Vector3:
	var g := tracked if tracks else (veh if vehicle else inf)
	var c := cell_of(p)
	if not g.is_point_solid(c) and (not terrain or not terrain.world.water or not terrain.world.water.too_deep(p)):
		return p
	return center(_nearest_free(g, c, N if terrain and terrain.world.water and terrain.world.water.too_deep(p) else 9))


## Optional diagnostics for the --perf-at measurement window.
var profile_paths := false
var path_calls := 0
var path_usec := 0
var path_max_usec := 0
var path_fallbacks := 0
var path_window_fallbacks := 0  # legs the hierarchy couldn't refine, found on a wider patch (_window_path)


## `team` and `care` (0 = shortest, 1+ = keep well clear of known enemy fire)
## feed the tactical cost of the hierarchical planner used for longer trips.
func find_path(from: Vector3, to: Vector3, vehicle := false, team := -1, care := 0.0, tracks := false) -> PackedVector3Array:
	if not profile_paths:
		return _find_path(from, to, vehicle, team, care, tracks)
	var start := Time.get_ticks_usec()
	var result := _find_path(from, to, vehicle, team, care, tracks)
	var elapsed := Time.get_ticks_usec() - start
	path_calls += 1
	path_usec += elapsed
	path_max_usec = maxi(path_max_usec, elapsed)
	return result


func _find_path(from: Vector3, to: Vector3, vehicle: bool, team: int, care: float, tracks: bool) -> PackedVector3Array:
	var g := tracked if tracks else (veh if vehicle else inf)
	var c := cell_of(from)
	if not g.is_point_solid(c):
		return _route(from, to, vehicle, team, care, tracks, c)
	# Standing in a blocked cell, the route sets off from the nearest free one.
	# The nearest by the grid alone can be on the far side of the wall he's up
	# against, and a route from there starts with a step through it he can
	# never take: he'd ask for the same route again, every tick, and stand
	# there for the rest of the battle. Then it sets off from the free cell he
	# can step to, with that step first if the route doesn't start in reach.
	var out := _route(from, to, vehicle, team, care, tracks, _nearest_free(g, c))
	if not out.is_empty() and can_step(from, out[0], vehicle, tracks):
		return out
	var a := _free_start(g, c, from, vehicle, tracks)
	if a == c:
		return out
	out = _route(from, to, vehicle, team, care, tracks, a)
	if not out.is_empty() and not can_step(from, out[0], vehicle, tracks):
		out.insert(0, center(a))
	return out


## How far a vehicle (or a man) would go from `from` to `to`, by the
## hierarchy's way between them without working out every cell of it: its
## turning points joined up, a little short of the route find_path would
## give (which keeps to the same points), and where it ends (its free cell
## nearest `to`). [-1.0, Vector3.INF] where there's no way. A fifth or less
## of what the whole route costs across the map: for a question such as
## "is there a way at all, and about how long".
func way_length(from: Vector3, to: Vector3, vehicle := false, team := -1) -> Array:
	var g := veh if vehicle else inf
	var h: HNav = hnav_v if vehicle else hnav_i
	var a := cell_of(from)
	var b := cell_of(to)
	if g.is_point_solid(a):
		a = _nearest_free(g, a)
	if g.is_point_solid(b):
		b = _nearest_free(g, b)
	if g.is_point_solid(a) or g.is_point_solid(b) or g.disconnected(a, b) or h == null or not h.built:
		return [-1.0, Vector3.INF]
	if a == b:
		return [0.0, center(b)]
	var wps: Array[Vector2i] = h.route(a, b, team, 0.0)
	if wps.size() < 2:
		return [-1.0, Vector3.INF]
	var length := 0.0
	for i in wps.size() - 1:
		length += Defs.flat(center(wps[i + 1]) - center(wps[i])).length()
	return [length, center(b)]


## The route from `from`, setting off from its free cell `a`.
func _route(from: Vector3, to: Vector3, vehicle: bool, team: int, care: float, tracks: bool, a: Vector2i) -> PackedVector3Array:
	var g := tracked if tracks else (veh if vehicle else inf)
	var b := cell_of(to)
	var end_exact := true
	if g.is_point_solid(b):
		b = _nearest_free(g, b)
		end_exact = false
	var out := PackedVector3Array()
	if g.is_point_solid(a) or g.is_point_solid(b) or g.disconnected(a, b):
		return out
	if a == b:
		out.append(to if end_exact or can_step(center(b), to, vehicle, tracks) else center(b))
		return out
	var ids: Array[Vector2i] = []
	var h: HNav = hnav_t if tracks else (hnav_v if vehicle else hnav_i)
	var policy := team if care > 0.0 and team >= 0 and team < 2 else -1
	var cache_key := _cache_key(h, policy, a, b)
	if end_exact:
		var shared := _shared_route(cache_key, from, to, vehicle, tracks)
		if not shared.is_empty():
			return shared
	if h and h.built:
		ids = _hier_path(h, g, a, b, team, care)
	else:
		if profile_paths:
			path_fallbacks += 1
		# Only loading tools may query before finalization. Keep that search
		# inside one small cluster; never search the entire map on failure.
		if h.cluster_of(a) == h.cluster_of(b):
			ids = h.local_grid(h.cluster_of(a)).get_id_path(a, b)
	if ids.is_empty():
		return out
	var pts := PackedVector3Array()
	for c in ids:
		pts.append(center(c))
	if ids[0] == a and cell_of(from) == a and pts.size() > 1:
		# He sets off from where he stands, not from the middle of his cell:
		# smooth from there, or the first leg is checked along a line he
		# never walks, and can clip a corner the one he does walk can't
		pts[0] = Vector3(from.x, 0.0, from.z)
	if end_exact and ids[ids.size() - 1] == b:
		pts[pts.size() - 1] = Vector3(to.x, 0.0, to.z)
	elif not end_exact and ids[ids.size() - 1] == b and Defs.flat(center(b) - to).length() < 1.7 and can_step(center(b), to, vehicle, tracks):
		# goal sits in a padded cell next to a wall (e.g. a cover spot): finish with a short direct step
		pts.append(Vector3(to.x, 0.0, to.z))
	out = _smooth(pts, vehicle, tracks)
	# Nearby members can follow the same corridor. Check their own first and
	# last legs, and discard every cached route when terrain or danger changes.
	if end_exact and not out.is_empty() and not h.has_work():
		_keep_route(cache_key, out)
	return out


## String-pulls a route from cell to cell through free ground.
func _smooth(pts: PackedVector3Array, vehicle: bool, tracks: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	var i := 0
	var last := pts.size() - 1
	while i < last:
		var j := mini(last, i + 14)
		while j > i + 1 and not _line_free(pts[i], pts[j], vehicle, tracks):
			j -= 1
		out.append(pts[j])
		i = j
	return out


## What a route kept for others to follow is kept by. One side's changing
## threat picture does not invalidate the other side's routes, or a short move
## that never considered danger in the first place (policy -1).
func _cache_key(h: HNav, policy: int, a: Vector2i, b: Vector2i) -> String:
	var graph := 2 if h == hnav_t else (1 if h == hnav_v else 0)
	var danger_version: int = h.danger_revision[policy] if policy >= 0 else 0
	return "%d:%d:%d:%d:%d:%d:%d:%d" % [graph, policy, h.terrain_revision, danger_version, a.x / 32, a.y / 32, b.x / 32, b.y / 32]


func _keep_route(key: String, route: PackedVector3Array) -> void:
	if _route_cache.size() >= ROUTE_CACHE_LIMIT:
		_route_cache.erase(_route_cache.keys()[0])
	_route_cache[key] = route


## A route kept under `key`, if he can join it and leave it for his own place (else empty).
func _shared_route(key: String, from: Vector3, to: Vector3, vehicle: bool, tracks: bool) -> PackedVector3Array:
	if not _route_cache.has(key):
		return PackedVector3Array()
	var kept: PackedVector3Array = _route_cache[key]
	var last_from: Vector3 = from if kept.size() == 1 else kept[kept.size() - 2]
	var first_to: Vector3 = to if kept.size() == 1 else kept[0]
	if not _line_free(from, first_to, vehicle, tracks) or not _line_free(last_from, to, vehicle, tracks):
		return PackedVector3Array()
	var reused := kept.duplicate()
	reused[reused.size() - 1] = Vector3(to.x, 0, to.z)
	path_cache_hits += 1
	return reused


## Abstract route, then each leg refined on the cluster's own small grid.
func _hier_path(h: HNav, g: NavRaster, a: Vector2i, b: Vector2i, team: int, care: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	# A man shifting a few metres within one cluster can use that small grid.
	# If a wall divides it, the abstract graph can still find a way around.
	if h.cluster_of(a) == h.cluster_of(b):
		var near := h.leg_path(h.cluster_of(a), a, b)
		if not near.is_empty():
			return near
	var wps: Array[Vector2i] = h.route(a, b, team, care)
	if wps.size() < 2:
		return out
	out.append(wps[0])
	var k := 1
	while k < wps.size():
		var p := out[out.size() - 1]
		var q := wps[k]
		k += 1
		if p == q:
			continue
		var seg: Array[Vector2i] = []
		var leg_ok := true
		if absi(p.x - q.x) <= 1 and absi(p.y - q.y) <= 1:
			if g.is_point_solid(p) or g.is_point_solid(q):
				leg_ok = false
			elif p.x != q.x and p.y != q.y:
				# A diagonal step runs through the corner between the two cells
				# beside it, so both must be clear to take it (as on the cluster
				# grids, and as can_step walks it); with one clear, go by it.
				var sx := Vector2i(q.x, p.y)
				var sz := Vector2i(p.x, q.y)
				var ox := not g.is_point_solid(sx)
				var oz := not g.is_point_solid(sz)
				if not ox and not oz:
					leg_ok = false
				elif not (ox and oz):
					out.append(sx if ox else sz)
			if leg_ok:
				out.append(q)
				continue
		else:
			var cp := h.cluster_of(p)
			if cp == h.cluster_of(q):
				seg = h.leg_path(cp, p, q)
				# (a cluster's grid not yet told of a building just put up
				# would lead the route through it)
				for c in seg:
					if g.is_point_solid(c):
						seg = []
						break
		if seg.is_empty():
			# The graph's way and the grid's disagree here: the graph's costs
			# across a cluster are worked out by a search that can slip
			# between two blocked cells meeting at a corner, which the
			# cluster's grid won't, and a crossing between clusters can be
			# built over before the graph is told. Either way the route was
			# thrown away whole (a car built at a factory in a walled corner,
			# or sent across the map, was given none, asked again every two
			# seconds, and never moved). The way on to the next open point
			# of the route is looked for on a wider patch of the grid, and
			# the clusters are marked to be linked afresh.
			h.mark_dirty(p)
			h.mark_dirty(q)
			# set off again from the last open point of the route so far
			while out.size() > 1 and g.is_point_solid(out[out.size() - 1]):
				out.pop_back()
			p = out[out.size() - 1]
			while g.is_point_solid(q) and k < wps.size():
				q = wps[k]
				k += 1
			if not g.is_point_solid(q):
				seg = _window_path(g, p, q, 24)
		if seg.is_empty():
			out.clear()
			return out
		for j in range(1, seg.size()):
			out.append(seg[j])
	return out


## A route from p to q on a patch of grid g reaching `margin` cells past
## both (no wider than WINDOW_MAX a side): for a leg the hierarchy can't
## refine. p is let be open (a route may start in a blocked cell, to get out
## of it). Empty if there's none on the patch.
const WINDOW_MAX := 160

func _window_path(g: NavRaster, p: Vector2i, q: Vector2i, margin: int) -> Array[Vector2i]:
	var lo := Vector2i(maxi(0, mini(p.x, q.x) - margin), maxi(0, mini(p.y, q.y) - margin))
	var hi := Vector2i(mini(N - 1, maxi(p.x, q.x) + margin), mini(N - 1, maxi(p.y, q.y) + margin))
	if hi.x - lo.x >= WINDOW_MAX or hi.y - lo.y >= WINDOW_MAX:
		var none: Array[Vector2i] = []
		return none
	var lg := AStarGrid2D.new()
	lg.region = Rect2i(lo, hi - lo + Vector2i.ONE)
	lg.cell_size = Vector2(1, 1)
	lg.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	lg.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	lg.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	lg.update()
	for z in range(lo.y, hi.y + 1):
		var row := z * N
		for x in range(lo.x, hi.x + 1):
			if g.solid[row + x] != 0 and Vector2i(x, z) != p:
				lg.set_point_solid(Vector2i(x, z))
			var w := g.weight[row + x]
			if w != 1.0:
				lg.set_point_weight_scale(Vector2i(x, z), w)
	path_window_fallbacks += 1
	return lg.get_id_path(p, q)


func _line_free(a: Vector3, b: Vector3, vehicle: bool, tracks := false) -> bool:
	# (smoothing mustn't cut back through a fire the route went round - unless
	# it starts in one, when the way out is the way out)
	var ca := cell_of(a)
	var mind_fire := not vehicle and heat[ca.y * N + ca.x] == 0
	# (nor climb out over the parapet where the route keeps to a trench: a
	# man going along the line goes round the traverses, under cover)
	var mind_trench: bool = not vehicle and terrain != null and terrain.trench[terrain.idx_of(a)] > 0 and terrain.trench[terrain.idx_of(b)] > 0
	# (the walk below, natively, unless it meets water or keeps to a trench:
	# a route's smoothing asks this a few hundred times, NavCells.line)
	if not mind_trench:
		var plain := step_cells.line(a, b, vehicle, tracks, mind_fire)
		if plain != 2:
			if check_steps and (plain == 1) != _line_walk(a, b, vehicle, tracks, mind_fire, false):
				lines_differing += 1
				push_error("Nav._line_free: the native check says %s for %s -> %s (vehicle %s, tracks %s)" % [plain == 1, a, b, vehicle, tracks])
			return plain == 1
	return _line_walk(a, b, vehicle, tracks, mind_fire, mind_trench)


## The cells round c a man of a squad put down there could be placed on, all in
## one call: walkable, and _line_free from c, for the middle of each cell within
## `radius` (see NavCells.places_round: 0 no, 1 yes, 2 ask them of that cell).
func places_round(c: Vector3, radius: float) -> PackedByteArray:
	return step_cells.places_round(c, radius)


## _line_free, worked out by walking the line half a metre at a time.
func _line_walk(a: Vector3, b: Vector3, vehicle: bool, tracks: bool, mind_fire: bool, mind_trench: bool) -> bool:
	var d := b - a
	var steps := int(d.length() / 0.5) + 1
	var arr := tkind if tracks else (vkind if vehicle else ikind)
	var ca := cell_of(a)
	var previous := ca
	var previous_point := a
	# (the far end is checked only for the corner it's reached across: the
	# end itself may be a cover spot inside a wall's padding)
	for s in range(1, steps + 1):
		var p := b if s == steps else a + d * (float(s) / steps)
		var c := cell_of(p)
		if c.x != previous.x and c.y != previous.y:
			# across a cell corner: the side cell the line passes through must
			# be clear too, by the same rule can_step walks it by
			var side := _corner_side(previous_point, p, previous, c)
			if side != 1 and arr[previous.y * N + c.x] != FREE:
				return false
			if side != 0 and arr[c.y * N + previous.x] != FREE:
				return false
		if s == steps:
			break
		previous = c
		previous_point = p
		if arr[c.y * N + c.x] != FREE:
			return false
		if terrain and terrain.world.water and terrain.world.water.too_deep(p):
			return false
		if mind_fire and heat[c.y * N + c.x] > 0:
			return false
		if mind_trench and terrain.trench[terrain.idx_of(p)] == 0:
			return false
	return true


## Debug: compare hierarchical and flat routes on random trips.
func benchmark(rng: RandomNumberGenerator) -> void:
	for vehicle: Variant in [false, true]:
		var g := veh if vehicle else inf
		var flat := g.reference_grid()
		var h: HNav = hnav_v if vehicle else hnav_i
		var n := 0
		var ratio := 0.0
		var worst := 0.0
		var t_flat := 0
		var t_hier := 0
		var fails := 0
		var on_road := 0
		var cells := 0
		var road_total := 0
		if terrain:
			for i in N * N:
				road_total += 1 if terrain.base[i] == TerrainMap.ROAD else 0
		for k in 150:
			var a := Vector2i(rng.randi_range(4, N - 5), rng.randi_range(4, N - 5))
			var b := Vector2i(rng.randi_range(4, N - 5), rng.randi_range(4, N - 5))
			if g.is_point_solid(a) or g.is_point_solid(b):
				continue
			var t0 := Time.get_ticks_usec()
			var f: Array[Vector2i] = flat.get_id_path(a, b)
			var t1 := Time.get_ticks_usec()
			var hp := _hier_path(h, g, a, b, -1, 0.0)
			var t2 := Time.get_ticks_usec()
			t_flat += t1 - t0
			t_hier += t2 - t1
			if f.is_empty():
				continue
			if hp.is_empty():
				fails += 1
				continue
			var lf := _plen(f)
			var lh := _plen(hp)
			if terrain:
				for c in hp:
					on_road += 1 if terrain.base[c.y * N + c.x] == TerrainMap.ROAD else 0
					cells += 1
			n += 1
			ratio += lh / maxf(lf, 1.0)
			worst = maxf(worst, lh / maxf(lf, 1.0))
		print("HPA %s: %d trips, length x%.3f avg (worst x%.2f), %d fails, flat %.2f ms/trip, hier %.2f ms/trip, %.0f%% of path on roads (roads are %.0f%% of the map)" % ["veh" if vehicle else "inf", n, ratio / maxf(n, 1), worst, fails, t_flat / 1000.0 / maxf(n, 1), t_hier / 1000.0 / maxf(n, 1), 100.0 * on_road / maxf(1, cells), 100.0 * road_total / float(N * N)])
	# Every leg of a finished route must be one the unit can really take:
	# a leg the planner allows and the walker or driver refuses strands him.
	for mode in 3:
		var vehicle := mode > 0
		var tracks := mode == 2
		var g := tracked if tracks else (veh if vehicle else inf)
		var routes := 0
		var bad := 0
		for k in 300:
			var a := Vector2i(rng.randi_range(4, N - 5), rng.randi_range(4, N - 5))
			var b := Vector2i(rng.randi_range(4, N - 5), rng.randi_range(4, N - 5))
			if g.is_point_solid(a) or g.is_point_solid(b):
				continue
			var from := center(a)
			var p := find_path(from, center(b), vehicle, -1, 0.0, tracks)
			if p.is_empty():
				continue
			routes += 1
			var prev := from
			for q in p:
				if not can_step(prev, q, vehicle, tracks):
					bad += 1
					if bad <= 3:
						print("  unwalkable leg %s -> %s" % [prev, q])
					break
				prev = q
		print("ROUTES %s: %d routes, %d with a leg the unit can't take" % [["inf", "wheels", "tracks"][mode], routes, bad])


func _plen(p: Array[Vector2i]) -> float:
	var l := 0.0
	for i in range(1, p.size()):
		l += Vector2(p[i] - p[i - 1]).length()
	return l


## Copies cell idx (its ikind, vkind and tkind, and whether its ground is
## wet) to `step_cells`. _recompute does; anything that writes those arrays
## directly calls it after.
func sync_cell(idx: int) -> void:
	step_cells.set_cell(idx, ikind[idx], vkind[idx], tkind[idx], terrain.base[idx] if terrain and not terrain.base.is_empty() else -1, heat[idx] > 0)
	if not _tell_all:
		_told.append(idx)


func _reset_cells() -> void:
	_tell_all = true
	step_cells.reset(N, H, ikind, vkind, tkind, terrain.base if terrain else PackedByteArray(), heat)


## Swept checks prevent fast steps, sliding and old routes from crossing a blocked strip.
## (Every man asks this several times a tick, and every vehicle of the way
## ahead: it is answered natively, from `step_cells`, but where water or a
## man's nearness to a wall has to be weighed, which is for _sweep.)
func can_step(a: Vector3, b: Vector3, vehicle := false, tracks := false) -> bool:
	var plain := step_cells.step(a, b, vehicle, tracks)
	if plain == 2:
		return _sweep(a, b, vehicle, tracks)
	if check_steps and (plain == 1) != _sweep(a, b, vehicle, tracks):
		steps_differing += 1
		push_error("Nav.can_step: the native check says %s for %s -> %s (vehicle %s, tracks %s)" % [plain == 1, a, b, vehicle, tracks])
	return plain == 1


## can_step, worked out by walking the step half a metre at a time.
func _sweep(a: Vector3, b: Vector3, vehicle := false, tracks := false) -> bool:
	if absf(b.x) >= H or absf(b.z) >= H:
		return false
	var distance := Vector2(b.x - a.x, b.z - a.z).length()
	var steps := maxi(1, ceili(distance * 2.0))
	var previous := cell_of(a)
	var previous_point := a
	# (asked many times a tick for every vehicle's way ahead: the water and
	# the grid are looked up once, not at every half metre)
	# Only ground the map calls water can be too deep (the same 1 m cells).
	var water: WaterMap = terrain.world.water if terrain else null
	var ground := terrain.base if water else PackedByteArray()
	var grid := (tkind if tracks else vkind) if vehicle else PackedByteArray()
	for j in range(1, steps + 1):
		var p := a.lerp(b, float(j) / steps)
		var c := Vector2i(clampi(floori(p.x + H), 0, N - 1), clampi(floori(p.z + H), 0, N - 1))
		if water:
			var kind := ground[c.y * N + c.x]
			if (kind == TerrainMap.WATER or kind == TerrainMap.SHALLOW) and water.too_deep(p):
				return false
		if (grid[c.y * N + c.x] == SOLID) if vehicle else not _foot_clear(p):
			return false
		if c.x != previous.x and c.y != previous.y:
			# Into a diagonal neighbour: the line passes through one of the two
			# cells beside the corner on the way, and that one must be clear.
			# (Testing both refused a step that only passed near a blocked
			# cell: the planner's smoothing had already found that line clear,
			# so a man asked for the same route again and stood there, and a
			# vehicle ground against nothing. Two blocked cells meeting at a
			# corner still can't be slipped between: the line enters one.)
			var side := _corner_side(previous_point, p, previous, c)
			if vehicle:
				if side != 1 and vkind_at(center(Vector2i(c.x, previous.y)), tracks) == SOLID:
					return false
				if side != 0 and vkind_at(center(Vector2i(previous.x, c.y)), tracks) == SOLID:
					return false
			elif side == 2:
				if not _foot_clear(Vector3(p.x, 0, previous_point.z)) or not _foot_clear(Vector3(previous_point.x, 0, p.z)):
					return false
			elif not _foot_clear(_corner_point(previous_point, p, previous, c)):
				return false
		previous = c
		previous_point = p
	return true


## Where a line from p0 (in cell a) to p1 (in its diagonal neighbour b)
## crosses the corner between them: 0 through the cell beside it in x first
## (b.x, a.y), 1 through the one in z first (a.x, b.y), 2 exactly through the
## corner point (both count).
func _corner_side(p0: Vector3, p1: Vector3, a: Vector2i, b: Vector2i) -> int:
	var tx := (float(maxi(a.x, b.x)) - H - p0.x) / (p1.x - p0.x)
	var tz := (float(maxi(a.y, b.y)) - H - p0.z) / (p1.z - p0.z)
	if absf(tx - tz) < 0.0001:
		return 2
	return 0 if tx < tz else 1


## A point of the line p0-p1 inside the side cell it crosses the corner
## through (halfway between the two cell edges it crosses).
func _corner_point(p0: Vector3, p1: Vector3, a: Vector2i, b: Vector2i) -> Vector3:
	var tx := (float(maxi(a.x, b.x)) - H - p0.x) / (p1.x - p0.x)
	var tz := (float(maxi(a.y, b.y)) - H - p0.z) / (p1.z - p0.z)
	return p0.lerp(p1, (tx + tz) * 0.5)


## Cover anchors may enter a wall's planning padding, but never the wall itself.
func _foot_clear(p: Vector3) -> bool:
	if walkable(p):
		return true
	if not terrain or (not terrain.slopes.is_empty() and terrain.slope_at(p) > INF_SLOPE):
		return false
	if terrain.world.water and terrain.world.water.too_deep(p):
		return false
	var c := cell_of(p)
	var objects := _standing_in(c.y * N + c.x)
	if objects.is_empty():
		return false
	for object in objects:
		if (object >> 2) & 3 != SOLID:
			continue
		var st: Structure = terrain.world.entities.get(object >> 4)
		if not is_instance_valid(st):
			return false
		for part: Dictionary in st.nav_parts():
			if part.i == SOLID and Defs.point_in_obb(Vector2(p.x, p.z), part.c, part.h, part.yaw):
				return false
	return true


## recompute_all's cells, a band of rows a task: _recompute's sums (and
## TerrainMap.nav_weight's) over the grid, typed throughout and without
## whole-number division, into arrays of its own (see AGENTS.md on workers).
class NavRows:
	const BAND := 16
	var side: int
	var has_slopes: bool
	var slopes: PackedFloat32Array
	var vslopes: PackedFloat32Array
	var trench: PackedByteArray
	var crater: PackedByteArray
	var rubble: PackedByteArray
	var riprap: PackedByteArray
	var ford: PackedByteArray
	var bog: PackedByteArray
	var base: PackedByteArray
	var woods: PackedByteArray
	var hot: PackedByteArray
	var obj_i := PackedByteArray()
	var obj_v := PackedByteArray()
	var has_obj := PackedByteArray()
	var deep := PackedByteArray()
	var iks := PackedByteArray()
	var vks := PackedByteArray()
	var tks := PackedByteArray()
	var i_solid := PackedByteArray()
	var i_weight := PackedFloat32Array()
	var v_solid := PackedByteArray()
	var v_weight := PackedFloat32Array()
	var t_solid := PackedByteArray()
	var t_weight := PackedFloat32Array()

	func _init(nav: Nav) -> void:
		side = Nav.N
		var t := nav.terrain
		has_slopes = t != null and not t.slopes.is_empty()
		slopes = t.slopes if t != null else PackedFloat32Array()
		vslopes = t.vehicle_slopes if t != null and not t.vehicle_slopes.is_empty() else slopes
		if t != null:
			trench = t.trench
			crater = t.crater
			rubble = t.rubble
			riprap = t.riprap
			ford = t.ford
			bog = t.bog
			base = t.base
			woods = t.woods
		hot = nav.heat
		var n := side * side
		for a: PackedByteArray in [obj_i, obj_v, has_obj, deep, iks, vks, tks, i_solid, v_solid, t_solid]:
			a.resize(n)
			a.fill(0)
		for a: PackedFloat32Array in [i_weight, v_weight, t_weight]:
			a.resize(n)
			a[0] = 0.0  # (its own buffer before the workers write to it)

	func band(b: int) -> void:
		var terrain_known := not base.is_empty()
		for y in range(b * BAND, mini(side, (b + 1) * BAND)):
			for x in side:
				var idx := y * side + x
				var ik := 0
				var vk := 0
				var tk := 0
				if has_slopes:
					var slope: float = slopes[idx]
					ik = Nav.SOLID if slope > Nav.INF_SLOPE else Nav.FREE
					var footprint: float = vslopes[idx]
					vk = Nav.SOLID if footprint > Nav.WHEEL_SLOPE else Nav.FREE
					tk = Nav.SOLID if footprint > Nav.TRACK_SLOPE else Nav.FREE
				if has_obj[idx] != 0:
					ik = maxi(ik, obj_i[idx])
					vk = maxi(vk, obj_v[idx])
					tk = maxi(tk, obj_v[idx])
				if deep[idx] != 0:
					ik = Nav.SOLID
					vk = Nav.SOLID
					tk = Nav.SOLID
				iks[idx] = ik
				vks[idx] = vk
				tks[idx] = tk
				var ti := 1.0
				var tv := 1.0
				if terrain_known:
					# (TerrainMap.nav_weight and _surface_weight, written out)
					var si := 1.0
					var sv := 1.45
					if trench[idx] > 0:
						sv = 7.0
						si = 0.7
					elif crater[idx] > 0:
						sv = 2.8
						si = 1.2
					elif rubble[idx] > 0:
						sv = 2.2
						si = 1.2
					elif ford[idx] > 0:
						sv = 1.15
						si = 1.6
					elif riprap[idx] > 0 and base[idx] != TerrainMap.ROAD:
						sv = 3.2
						si = 1.45
					elif bog[idx] >= TerrainMap.BOG_SOFT and base[idx] != TerrainMap.ROAD:
						sv = 6.0
						si = 1.6
					else:
						var kind: int = base[idx]
						if kind == TerrainMap.ROAD:
							sv = 0.6
							si = 0.85
						elif kind == TerrainMap.MUD:
							sv = 2.8
							si = 1.25
						elif kind == TerrainMap.SHALLOW:
							sv = 4.0
							si = 2.4
						elif woods[idx] > 0:
							sv = 2.6
							si = 1.05
					var ts: float = slopes[idx] if has_slopes else 0.0
					ti = si * (1.0 + ts * 1.5)
					tv = sv * (1.0 + ts * 3.0)
				if hot[idx] > 0:
					ti *= 8.0
					tv *= 2.5
				var rim := x < 3 or y < 3 or x >= side - 3 or y >= side - 3
				i_solid[idx] = 1 if ik == Nav.SOLID else 0
				i_weight[idx] = Nav._INF_COST[ik] * ti
				v_solid[idx] = 1 if vk == Nav.SOLID or rim else 0
				v_weight[idx] = (1.0 if vk == Nav.FREE else 9.0) * tv
				t_solid[idx] = 1 if tk == Nav.SOLID or rim else 0
				t_weight[idx] = (1.0 if tk == Nav.FREE else 9.0) * tv
