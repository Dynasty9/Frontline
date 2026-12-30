class_name HNav
extends RefCounted
## Hierarchical A* (HPA*) over one of Nav's 1 m grids.
##
## The 1 m grid is cut into 16 m clusters (32 x 32 of them on a 512 m map). Wherever two neighbouring
## clusters share an open stretch of border there is an entrance (a pair of
## abstract nodes). Inside each cluster the true cost between its entrances is
## precomputed on a small local grid (made from the full one when it's wanted,
## and the most recently used kept). Long paths are planned on this abstract
## graph (a few thousand nodes instead of a quarter of a million cells) and then refined
## cell by cell between consecutive waypoints.
##
## When walls go up or come down only the touched clusters are rebuilt, and of
## those only what the change can reach: a border whose cells are as they were
## keeps its entrances, and a link whose two ends and ground are as they were
## keeps its cost. Most clusters queued for a rebuild turn out to have changed
## nowhere that matters (cover worked out again around a fallen wall re-marks
## every cell near it, and a sandbag only infantry notice still queues the
## vehicles' cluster), so most rebuilds now do next to nothing.
##
## Costs stay inside native search (no script callbacks): every intra-cluster
## edge runs through a "mid" node whose weight makes the two halves add up to
## the true cost. There are three copies of the graph: a plain one, and one per
## side whose weights are scaled by that side's danger map (the clusters its
## spotted enemies cover), so careful moves route around known fire. RouteGraph
## skips degree-two search states while retaining both edge costs and waypoints;
## platforms without the extension use the same graph through AStar3D.

static var C := 16
static var NC := 64
static var NCC := 4096
const PLAIN := 0
const UNKNOWN := -2.0  # a cost not worked out yet (-1 is "no way through")
## Each cluster's corner cell. The build's worker threads look a cluster's
## place up here rather than work it out with / and % (see build_all).
static var _corner: Array[Vector2i] = _corners()

var grid: NavRaster
var vehicle := false
var graphs: Array = []  # [plain, team 0 view, team 1 view]
var g_team: Array = []  # (the last two again)
## Small grids covering one cluster each, for the searches inside it. Kept
## for every cluster (4096 on a full map) they came to 77 MB a graph, copies
## of what the full grid holds, so a cluster's is made when it's wanted and
## the last CACHE_CELLS cells used are kept: a battle's paths keep to the ground it's
## fought over.
const CACHE_CELLS := 131072
var _local := {}  # cluster -> grid, least recently used first
## The full grid's cells as plain arrays (solid 1/0; weight): a cluster's grid
## is made from these far quicker than by asking the full grid cell by cell,
## and the build's worker threads can all read them. The grid's own, not a
## copy (63 MB for the three graphs of a two-kilometre map): the grid notes
## which cells really changed, for mark_cell.
var _solid: PackedByteArray:
	get: return grid.solid
var _weight: PackedFloat32Array:
	get: return grid.weight
var cl_nodes: Array = []  # per cluster: Array of entrance node ids
var border_nodes := {}  # _bkey(a, b) (cluster ids, a < b) -> Array of node ids, a's and b's in turn
var border_picks := {}  # _bkey -> PackedInt32Array: where along the border its entrances are
var border_ver := {}  # _bkey -> Vector2i: the edge_ver of each side when it was laid out
var node_cell := {}  # entrance id -> Vector2i
var node_cl := {}  # any node id (entrances and mids) -> cluster index
var node_base := {}  # mid id -> base weight (before danger)
var mids := {}  # pair key -> mid id
var cl_mids: Array = []  # per cluster: Dictionary of its mid ids
var next_id := 1
## A route's own nodes (its two ends and their links into the graph) come and
## go with every route asked for: their ids are handed round again rather
## than new each time, as the graph's index of ids (a hash table) filled up
## with the gaps the old ones left and was rebuilt whole every so often, all
## its few hundred thousand nodes: 30 to 80 ms in one route. (Which ids
## they are changes no route: the search orders nodes by place, not id.)
const TEMP_IDS := 1 << 50
var _temp_free: Array[int] = []
var _temp_next := TEMP_IDS
var dirty := {}
var _relink_q := {}  # cluster -> its entrances as listed when its links were last worked out: links to bring up to date (update)
var _searched := 0  # pairs the last _relink costed afresh (update's work points)
var _unfinished := false  # the last _cost_unknown left pairs for another step
var _linked := 0  # pairs the last _relink linked (update's work points)
var _ahead_at := Vector2i(-1, -1)  # the cluster (and its ver) _look_ahead last had searched
var _link_at := {}  # cluster -> [i, j, ver, entrances]: where its unfinished linking stopped
var terrain_revision := 0
var danger_revision := [0, 0]
var built := false
var danger: Array = [PackedFloat32Array(), PackedFloat32Array()]
## Per side, the clusters its danger may be above nought in (set_danger's
## `hot`), or null where that isn't known and every cluster is looked at.
var _danger_hot: Array = [PackedInt32Array(), PackedInt32Array()]
# What a rebuild needs to tell what changed:
var ver := PackedInt32Array()  # per cluster: goes up whenever one of its cells really changes
var edge_ver := PackedInt32Array()  # per cluster side (left, right, top, bottom): the same, for the cells along that edge
var link_ver := PackedInt32Array()  # per cluster: its ver when its links were last worked out
var cost_ver := PackedInt32Array()  # per cluster: its ver when costs[k] was last made to fit its ground
var basis: Array = []  # per cluster: the entrance ids its costs are listed by
var costs: Array = []  # per cluster: the costs between them, as a square table (see _relink)
var _keys: Array = []  # while building: what each cluster's costs hang on (see _cluster_key)
var mid_f := PackedFloat64Array()  # per side, per cluster: the danger factor its mids carry
var danger_n := PackedInt32Array()  # per side, per cluster: goes up whenever its danger changes at all
var border_dn := {}  # _bkey -> Vector4i: the danger_n of each side when its entrances were last weighted
## While a whole graph is being built (build_all): its points and links, listed
## in the order they'd have been added one by one, and handed to the graphs
## whole at the end (_flush). A full map's three graphs are a few hundred
## thousand points and as many links again, each in three copies: a call for
## every one was a second and a half of a host's loading.
var _bulk := false
var _b_ids := PackedInt64Array()
var _b_pos := PackedVector3Array()
var _b_w := PackedFloat64Array()  # base weights (before danger)
var _b_cl := PackedInt32Array()  # each point's cluster (whose danger weighs it)
var _b_pairs := PackedInt64Array()  # links: two ids each
var _picks: Array = []  # while building: per cluster, where the entrances go on its right and lower borders


func _init(g: NavRaster, is_vehicle: bool) -> void:
	NCC = NC * NC
	_corner = _corners()
	grid = g
	vehicle = is_vehicle
	for i in 3:
		graphs.append(ClassDB.instantiate("RouteGraph") if ClassDB.class_exists("RouteGraph") else AStar3D.new())
	g_team = [graphs[1], graphs[2]]
	for t in 2:
		danger[t].resize(NCC)
	ver.resize(NCC)
	edge_ver.resize(NCC * 4)
	link_ver.resize(NCC)
	cost_ver.resize(NCC)
	mid_f.resize(2 * NCC)
	danger_n.resize(2 * NCC)
	basis.resize(NCC)
	costs.resize(NCC)
	for ci in NCC:
		cl_nodes.append([])
		cl_mids.append({})


## The way from p to q inside cluster ci, by its own grid, as local_grid's
## get_id_path finds it: kept, while none of the cluster's cells changes
## (ver), as many routes run between the same two entrances of a cluster
## (along the same roads, over the same bridges), and a route across the map
## is two hundred of these. The same cells as finding it again.
const LEG_CACHE := 32768
var _legs := {}


func leg_path(ci: int, p: Vector2i, q: Vector2i) -> Array[Vector2i]:
	var key := p.x | (p.y << 12) | (q.x << 24) | (q.y << 36)
	var hit: Variant = _legs.get(key)
	if hit != null and (hit as Array)[0] == ver[ci]:
		return (hit as Array)[1]
	var path: Array[Vector2i]
	var search := native_costs()
	if search != null:
		# (the same cells as the cluster's grid gives, without making one: a
		# route across the map passes a hundred clusters it hasn't been near)
		path = search.leg(_solid, _weight, MapDims.N, _corner[ci], C, p, q)
	else:
		path = local_grid(ci).get_id_path(p, q)
	if _legs.size() >= LEG_CACHE:
		_legs.clear()
	_legs[key] = [ver[ci], path]
	return path


## Cluster ci's own grid, its cells as the full grid has them now.
func local_grid(ci: int) -> AStarGrid2D:
	var cached: AStarGrid2D = _local.get(ci)
	if cached != null:
		# Dictionary insertion order keeps eviction independent of cache size.
		_local.erase(ci)
		_local[ci] = cached
		return cached
	if _local.size() >= CACHE_CELLS / (C * C):
		var old := -1
		for k: int in _local:
			old = k
			break
		_local.erase(old)
	var lg := _local_from(ci, _solid, _weight)
	_local[ci] = lg
	return lg


## A grid for cluster ci with the cells `solid` and `weight` (full-map arrays)
## give it. Only those unlike a fresh grid's (open, weight 1) need setting:
## walls, water and roads.
static func _local_from(ci: int, solid: PackedByteArray, weight: PackedFloat32Array) -> AStarGrid2D:
	var o := _corner[ci]
	var lg := AStarGrid2D.new()
	lg.region = Rect2i(o, Vector2i(C, C))
	lg.cell_size = Vector2(1, 1)
	lg.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	lg.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	lg.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	lg.update()
	var n := MapDims.N
	var x0 := o.x
	var z0 := o.y
	for z in range(z0, z0 + C):
		var row := z * n
		for x in range(x0, x0 + C):
			if solid[row + x] != 0:
				lg.set_point_solid(Vector2i(x, z))
			var w := weight[row + x]
			if w != 1.0:
				lg.set_point_weight_scale(Vector2i(x, z), w)
	return lg


func cluster_of(c: Vector2i) -> int:
	return clampi(c.y / C, 0, NC - 1) * NC + clampi(c.x / C, 0, NC - 1)


static func _corners() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for ci in NCC:
		out.append(Vector2i((ci % NC) * C, (ci / NC) * C))
	return out


static func _key(a: int, b: int) -> int:
	return mini(a, b) * 2147483648 + maxi(a, b)  # (ids stay well under 2^31)


## Nav changed a cell's solidity / weight: queue the cluster.
func mark_dirty(c: Vector2i) -> void:
	mark_cell(c, c.y * MapDims.N + c.x, cluster_of(c), grid.is_point_solid(c), grid.get_point_weight_scale(c))


## mark_dirty with what the grid now holds of the cell already in hand: its
## index, its cluster, and its solidity and weight as the grid stores them
## (NavRaster.set_cell's answer). Nav._recompute sets three grids' cells at
## a time, and asking each grid back what it had just been told, cell by
## cell, was a third of what putting up a building cost the routes.
func mark_cell(c: Vector2i, i: int, ci: int, solid: bool, w: float) -> void:
	if not grid.changed.erase(i):
		return
	if built:
		# (most calls change nothing: a wall raised where the ground was already blocked)
		terrain_revision += 1
		ver[ci] += 1
		var x := c.x % C
		var z := c.y % C
		if x == 0:
			edge_ver[ci * 4] += 1
		elif x == C - 1:
			edge_ver[ci * 4 + 1] += 1
		if z == 0:
			edge_ver[ci * 4 + 2] += 1
		elif z == C - 1:
			edge_ver[ci * 4 + 3] += 1
	var lg: AStarGrid2D = _local.get(ci)
	if lg != null:
		lg.set_point_solid(c, solid)
		lg.set_point_weight_scale(c, w)
	if built:
		dirty[ci] = true


func build() -> void:
	build_all([self])


## Whole graphs, for a new map: the slow part of starting a battle (tens of
## thousands of entrances on each, and a few hundred small searches inside
## every cluster to cost them). The infantry and vehicle graphs share
## nothing; searches on each cluster's own local grid are shared across workers.
## Graph assembly stays on the main thread for the native extension bindings.
## Each graph is still put together in one fixed order, so its ids, and every
## route planned on it, come out exactly as they would with no threads at all.
##
## Most clusters are much like others: open ground with its entrances in the
## same places (on a scenario's map nearly all of them; on a battle's, half).
## A search inside a cluster depends only on its cells and where in it the two
## entrances are, not on where the cluster is, so clusters alike in every cell
## and entrance, in either graph, are costed once and share the result.
##
## What the workers run keeps clear of a race in GDScript itself
## (godotengine/godot#124010). An operator on values whose type the compiler
## can't tell (untyped ones, or objects: `lg == null` was one) works out
## which routine to use the first time it runs and writes that into the
## function's code, and another thread on the same line at that moment can
## read it half-written and crash. In an exported game, whole-number / and %
## do the same. So whatever two workers may run at once keeps to typed values
## and never divides whole numbers: a cluster's corner comes from _corner,
## and each graph's clusters go to the workers as tasks of their own rather
## than numbered across both graphs and divided back out.
static func build_all(navs: Array) -> void:
	# The extension bindings belong to the main thread; the scripts' work on
	# each cluster's own cells is shared out among the workers.
	# (Where each border's entrances go is read off the cells on the workers;
	# the entrances themselves are made here, in order.)
	var tasks := PackedInt64Array()
	for h: HNav in navs:
		h._picks.resize(NCC * 2)
		tasks.append(WorkerThreadPool.add_group_task(h._cluster_picks, NCC, -1, true, "Nav: entrances"))
	for g in tasks:
		World.wait_group(g)
	tasks.clear()
	for h: HNav in navs:
		h._prepare()
		World.pump_now()
	# The native search, where the game has it, costs a whole graph in one
	# call, and remembers the clusters it has costed for the graphs after it.
	var searched := ClassDB.class_exists("ClusterCosts") and not OS.has_environment("FL_GD_COSTS")
	if searched:
		var search: RefCounted = ClassDB.instantiate("ClusterCosts")
		for h: HNav in navs:
			if not h._cost_all(search):
				searched = false
				break
			World.pump_now()
	if not searched:
		_cost_by_script(navs)
	for h: HNav in navs:
		h._keys = []
	for h: HNav in navs:
		h._link_all()
		World.pump_now()


## Every cluster's costs from the native search (ClusterCosts): Godot's own
## search over a cluster's cells, written out there with no grid object to
## make for each cluster nor a call and an array for each pair of entrances,
## shared out among threads of its own, with clusters alike costed once as
## _cost_by_script does. The same costs to the bit as _pair_costs gives
## (tests/unit/cluster_costs.gd holds the two together), so a cluster costed
## again in play (_relink, by the scripts) fits those costed here. Half the
## time the scripts take over a battle's map. False if it couldn't: the
## scripts cost the map themselves.
func _cost_all(search: RefCounted) -> bool:
	var counts := PackedInt32Array()
	counts.resize(NCC)
	var corners := PackedInt32Array()
	corners.resize(NCC * 2)
	var cells := PackedInt32Array()
	var total := 0
	for ci in NCC:
		var nodes: Array = cl_nodes[ci]
		basis[ci] = nodes.duplicate()
		counts[ci] = nodes.size()
		total += nodes.size() * nodes.size()
		corners[ci * 2] = _corner[ci].x
		corners[ci * 2 + 1] = _corner[ci].y
		for id: int in nodes:
			var c: Vector2i = node_cell[id]
			cells.append(c.x)
			cells.append(c.y)
	var all: PackedFloat64Array = search.call("pair_costs", _solid, _weight, MapDims.N, C, corners, counts, cells)
	if all.size() != total:
		return false
	var at := 0
	for ci in NCC:
		var n := counts[ci] * counts[ci]
		costs[ci] = all.slice(at, at + n)
		at += n
	return true


## Every cluster's costs by the scripts' own search, on the worker threads:
## where the game has no native search (a Mac, a browser).
static func _cost_by_script(navs: Array) -> void:
	var tasks := PackedInt64Array()
	for h: HNav in navs:
		tasks.append(WorkerThreadPool.add_group_task(h._cluster_key, NCC, -1, true, "Nav: cluster keys"))
	for g in tasks:
		World.wait_group(g)
	var first := {}  # key -> the cluster (nav * NCC + ci) costed for it
	var todo: Array[PackedInt32Array] = []  # per nav: the clusters to cost
	var alike := PackedInt32Array()  # cluster, and the one it shares with, in turn
	for i in navs.size():
		var keys: Array = (navs[i] as HNav)._keys
		var own := PackedInt32Array()
		for ci in NCC:
			var key: PackedByteArray = keys[ci]
			if key.is_empty():
				continue  # (costed already: nothing to cost)
			var slot := i * NCC + ci
			var was: int = first.get(key, -1)
			if was < 0:
				first[key] = slot
				own.append(ci)
			else:
				alike.append(slot)
				alike.append(was)
		todo.append(own)
	tasks.clear()
	for i in navs.size():
		var h: HNav = navs[i]
		var cls := todo[i]
		if not cls.is_empty():
			tasks.append(WorkerThreadPool.add_group_task(func(j: int) -> void: h._cluster_costs(cls[j]), cls.size(), -1, true, "Nav: entrance costs"))
	for g in tasks:
		World.wait_group(g)
	for q in range(0, alike.size(), 2):
		var d := alike[q]
		var r := alike[q + 1]
		(navs[d / NCC] as HNav).costs[d % NCC] = (navs[r / NCC] as HNav).costs[r % NCC]


## (On a worker thread.) Where the entrances go on cluster ci's right and
## lower borders (none past the map's edge), each into its own slot.
func _cluster_picks(ci: int) -> void:
	var o := _corner[ci]
	if o.x + C < MapDims.N:
		_picks[ci * 2] = _border_picks(ci, ci + 1)
	if o.y + C < MapDims.N:
		_picks[ci * 2 + 1] = _border_picks(ci, ci + NC)


## The entrances along every border, where _cluster_picks put them. From here
## to _flush the graphs' points and links are only listed (_bulk).
func _prepare() -> void:
	_bulk = true
	for cz in NC:
		for cx in NC:
			var ci := cz * NC + cx
			if cx < NC - 1:
				_make_border(ci, ci + 1, _picks[ci * 2])
			if cz < NC - 1:
				_make_border(ci, ci + NC, _picks[ci * 2 + 1])
	_picks = []
	_keys.resize(NCC)


## (On a worker thread.) Everything cluster ci's costs hang on, as bytes:
## its cells (solid, weight) and its entrances' places in it, in the order
## they're listed (which decides which way round each pair is costed). An
## empty key: it has fewer than two entrances, so nothing to cost. The
## workers each fill in only their own cluster's slot: resizing the arrays is
## what isn't safe from several threads at once.
func _cluster_key(ci: int) -> void:
	var nodes: Array = cl_nodes[ci]
	basis[ci] = nodes.duplicate()
	if nodes.size() < 2:
		costs[ci] = _pair_costs(ci, null)  # (nothing to cost, so no grid to make)
		_keys[ci] = PackedByteArray()
		return
	var n := MapDims.N
	var x0 := _corner[ci].x
	var z0 := _corner[ci].y
	var key := PackedByteArray()
	var wts := PackedFloat32Array()
	var solid := _solid
	var weight := _weight
	for z in range(z0, z0 + C):
		key.append_array(solid.slice(z * n + x0, z * n + x0 + C))
		wts.append_array(weight.slice(z * n + x0, z * n + x0 + C))
	key.append_array(wts.to_byte_array())
	for id: int in nodes:
		var c: Vector2i = node_cell[id]
		key.append((c.y - z0) * C + c.x - x0)
	_keys[ci] = key


## (On a worker thread.) A cluster's grid of its own, for its costs alone.
func _cluster_costs(ci: int) -> void:
	costs[ci] = _pair_costs(ci, _local_from(ci, _solid, _weight))


## Every cluster's links, in order, on the main thread.
func _link_all() -> void:
	for ci in NCC:
		_intra(ci)
		link_ver[ci] = ver[ci]
		cost_ver[ci] = ver[ci]
		for t in 2:
			mid_f[t * NCC + ci] = 1.0 + float(danger[t][ci])
	_flush()
	built = true
	dirty.clear()
	_warm_temp()


## The points and links listed since _prepare, into the three graphs: the
## same points, weights and links as one call each would have made, in the
## same order. The native graph takes them whole; and each side's copy of a
## new map's graph, with no danger marked on it yet, is the plain one over
## again, so it's copied rather than built a second and third time.
func _flush() -> void:
	_bulk = false
	var g0: Variant = graphs[PLAIN]
	var whole: bool = g0.has_method("add_points") and g0.has_method("copy_from")
	var fresh: bool = g0.get_point_count() == 0
	_fill(g0, _b_w, whole)
	for t in 2:
		var g: Variant = g_team[t]
		var d: PackedFloat32Array = danger[t]
		if whole and fresh and g.get_point_count() == 0 and d.count(0.0) == d.size():
			g.copy_from(g0)
			continue
		var w := _b_w.duplicate()
		for i in w.size():
			w[i] = _b_w[i] * (1.0 + float(d[_b_cl[i]]))
		_fill(g, w, whole)
	_b_ids = PackedInt64Array()
	_b_pos = PackedVector3Array()
	_b_w = PackedFloat64Array()
	_b_cl = PackedInt32Array()
	_b_pairs = PackedInt64Array()


func _fill(g: Variant, weights: PackedFloat64Array, whole: bool) -> void:
	if whole:
		g.add_points(_b_ids, _b_pos, weights)
		g.connect_pairs(_b_pairs)
		return
	for i in _b_ids.size():
		g.add_point(_b_ids[i], _b_pos[i], weights[i])
	for i in range(0, _b_pairs.size(), 2):
		g.connect_points(_b_pairs[i], _b_pairs[i + 1])


## Rebuild queued clusters (a few per call, so a collapsing house never stalls a tick).
## Repairs what changed, a step at a time: a border pass (_rebuild_cluster)
## or one cluster's links (_relink), each step's cost counted in work points
## (searches and graph edits) until `budget` is spent. Counted, not timed, so
## a battle routes the same on any computer; small steps, so a road laid or a
## village flattened (dozens of clusters at once) is spread over many ticks
## instead of stalling one. Re-entrant: a cluster changed again before its
## repair finishes is simply repaired from where it stands (see _relink_q).
## Until the queue is empty, has_work says so and a search that finds no way
## is tried again a tick later (Nav.process_paths).
const STEP_BORDERS := 4  # a border pass's points (laying out four borders)
const STEP_LINKS := 1  # a cluster's links: this, plus one per SEARCHES_PER_POINT searched and LINKS_PER_POINT linked
const SEARCHES_PER_POINT := 8
const LINKS_PER_POINT := 16
static var LINKS_PER_STEP := 48  # a step's most links made or reweighed
static var SEARCHES_PER_STEP := 16  # a step's most searches (one can take 50 us where fire has made the ground dear to cross)


func update(budget := 3) -> void:
	if not built:
		build()
		return
	_repair(budget)
	if not dirty.is_empty():
		_look_ahead()


## Has the native search start on the cluster to be rebuilt next, and on its
## neighbours, on a thread of its own: the rebuild asks for their costs in the
## same step, a few ticks from now. (Entrances may have moved by then, or the
## ground changed again: what doesn't fit is searched when it's asked for.)
func _look_ahead() -> void:
	var ci := 0
	for k: int in dirty:
		ci = k
		break
	if _ahead_at == Vector2i(ci, ver[ci]):
		return
	_ahead_at = Vector2i(ci, ver[ci])
	var search := _repair_costs()
	if search == null:
		return
	var around := _neighbours(ci)
	around.append(ci)
	for k in around:
		search.call("look_ahead", _solid, _weight, MapDims.N, C, _corner[k], _entrance_cells(cl_nodes[k]), int(_repairs_with != null))


func _repair(budget: int) -> void:
	var left := budget
	while left > 0:
		if not _relink_q.is_empty():
			var k := 0
			for key: int in _relink_q:
				k = key  # (the one queued longest)
				break
			var before: Array = _relink_q[k]
			_relink_q.erase(k)
			_searched = 0
			_linked = 0
			if not _relink(k, before):
				_relink_q[k] = before  # (part done: the rest in a later step)
			left -= STEP_LINKS + _searched / SEARCHES_PER_POINT + _linked / LINKS_PER_POINT
		elif not dirty.is_empty():
			var ci := 0
			for k: int in dirty:
				ci = k  # (the one queued longest)
				break
			dirty.erase(ci)
			_rebuild_cluster(ci)
			left -= STEP_BORDERS
		else:
			return


## The clusters left, right, above and below this one, those there are.
static func _neighbours(ci: int) -> PackedInt32Array:
	var cx := ci % NC
	var cz := ci / NC
	var nbs := PackedInt32Array()
	if cx > 0:
		nbs.append(ci - 1)
	if cx < NC - 1:
		nbs.append(ci + 1)
	if cz > 0:
		nbs.append(ci - NC)
	if cz < NC - 1:
		nbs.append(ci + NC)
	return nbs


## The cluster's borders with its four neighbours are laid out again and the
## five clusters' links brought up to date. The result is exactly the graph
## that clearing the borders and remaking every link would give (that is how
## it used to be done, at several milliseconds a cluster): the same entrances,
## listed in the same order, linked at the same costs.
func _rebuild_cluster(ci: int) -> void:
	var nbs := _neighbours(ci)
	# each cluster's entrances as listed before (its costs are kept in that order)
	var before: Array = [(cl_nodes[ci] as Array).duplicate()]
	for nb in nbs:
		before.append((cl_nodes[nb] as Array).duplicate())
	for nb in nbs:
		var a := mini(ci, nb)
		var b := maxi(ci, nb)
		var bk := _bkey(a, b)
		var ev := _edge_vers(a, b)
		if border_ver[bk] != ev:
			border_ver[bk] = ev
			var picks := _border_picks(a, b)
			if picks != border_picks[bk]:
				_clear_border(a, b)
				_make_border(a, b, picks)
				continue
		# the same entrances, kept: made afresh, they would take today's danger
		var dn := _danger_ns(a, b)
		if border_dn[bk] != dn:
			border_dn[bk] = dn
			for id: int in border_nodes[bk]:
				var k: int = node_cl[id]
				for t in 2:
					g_team[t].set_point_weight_scale(id, 1.0 + float(danger[t][k]))
	# The order the entrances are listed in decides which way round each pair
	# is costed, so it follows the old way: this cluster's border by border,
	# and in each neighbour the ones on this border moved to the end.
	var own: Array = []
	for nb in nbs:
		var bn: Array = border_nodes[_bkey(mini(ci, nb), maxi(ci, nb))]
		var s := 0 if ci < nb else 1
		var theirs: Array = cl_nodes[nb]
		for q in range(s, bn.size(), 2):
			own.append(bn[q])
		for q in range(1 - s, bn.size(), 2):
			theirs.erase(bn[q])
		for q in range(1 - s, bn.size(), 2):
			theirs.append(bn[q])
	cl_nodes[ci] = own
	# The five clusters' links are brought up to date in steps of their own
	# (update). One already waiting keeps the listing it had when its links
	# were last worked out: that's what they hang on.
	_queue_relink(ci, before[0])
	for i in nbs.size():
		_queue_relink(nbs[i], before[i + 1])


func _queue_relink(k: int, before: Array) -> void:
	if not _relink_q.has(k):
		_relink_q[k] = before


## Brings one cluster's links up to date after its entrances moved or its
## ground changed, as if they were all made afresh. `before` is how its
## entrances were listed when its links were last worked out. A pair keeps its
## link when neither end is new, the ground is as it was, and it is still
## costed the same way round (from the entrance listed first: the two ways
## round can differ by a hair). The other pairs are costed again, from what is
## already known where possible: costs[k] keeps every cost worked out on the
## cluster's ground as it stands, both ways round, indexed by basis[k].
func _relink(k: int, before: Array) -> bool:
	_fresh_danger(k)
	var nodes: Array = cl_nodes[k]
	var regrid := link_ver[k] != ver[k]
	if not regrid and nodes == before and not _link_at.has(k):
		return true
	# (costs worked out on today's ground in an earlier step of this repair
	# are kept: only the links wait for them all)
	var stale := cost_ver[k] != ver[k]
	var n := nodes.size()
	var at := PackedInt32Array()  # each entrance's place in `before` (-1: new, or the ground changed)
	at.resize(n)
	at.fill(-1)
	var bp := PackedInt32Array()  # and in the basis
	bp.resize(n)
	var bas: Array = basis[k]
	var cm: PackedFloat64Array = costs[k]
	costs[k] = PackedFloat64Array()  # (so that writing to cm doesn't copy it)
	var fresh := stale
	if not stale:
		for i in n:
			if not regrid:
				at[i] = before.find(nodes[i])
			bp[i] = bas.find(nodes[i])
			fresh = fresh or bp[i] < 0
	if fresh:
		# the ground changed, or there are new entrances: a new basis, today's
		# entrances, keeping what's still known
		var nm := PackedFloat64Array()
		nm.resize(n * n)
		nm.fill(UNKNOWN)
		if not stale:
			var nb := bas.size()
			for i in n:
				if bp[i] < 0:
					continue
				for j in n:
					if bp[j] >= 0:
						nm[i * n + j] = cm[bp[i] * nb + bp[j]]
		for i in n:
			bp[i] = i
		cm = nm
		bas = nodes.duplicate()
		basis[k] = bas
	cost_ver[k] = ver[k]
	var nbas := bas.size()
	var search := _repair_costs()
	if search != null:
		cm = _cost_unknown(search, k, nodes, at, bp, cm, nbas)
		if _unfinished:
			costs[k] = cm
			return false
	var lg: AStarGrid2D = null  # (made only if something needs searching)
	# A big cluster's links are made over several steps too: where the last
	# step stopped, if the cluster's ground and entrances are as they were then
	# (linking a pair again sets it as it already is, so starting over is safe).
	var from_i := 0
	var from_j := -1
	var cursor: Array = _link_at.get(k, [])
	_link_at.erase(k)
	if not cursor.is_empty() and cursor[2] == ver[k] and cursor[3] == nodes:
		from_i = cursor[0]
		from_j = cursor[1]
	var made := 0
	if search != null:
		var links: PackedFloat64Array = search.call("links_to_make", at, bp, cm, nbas, from_i, from_j, LINKS_PER_STEP)
		if not links.is_empty():
			for q in range(2, links.size(), 3):
				var a: int = nodes[int(links[q])]
				var b: int = nodes[int(links[q + 1])]
				_set_link(a, b, node_cell[a], node_cell[b], links[q + 2], k)
			_linked += links.size() / 3
			costs[k] = cm
			if links[0] >= 0.0:
				_link_at[k] = [int(links[0]), int(links[1]), ver[k], nodes.duplicate()]
				return false
			link_ver[k] = ver[k]
			return true
	for i in range(from_i, n):
		var oi := at[i]
		var row := bp[i] * nbas
		var a: int = nodes[i]
		var ca: Vector2i = node_cell[a]
		for j in range(from_j if i == from_i and from_j > i else i + 1, n):
			var oj := at[j]
			if oi >= 0 and oj > oi:
				continue  # (linked at this cost already)
			var b: int = nodes[j]
			var cb: Vector2i = node_cell[b]
			var c := cm[row + bp[j]]
			if c == UNKNOWN:
				if lg == null:
					lg = local_grid(k)
				c = _local_cost(lg, ca, cb)
				_searched += 1
				cm[row + bp[j]] = c
			if oi >= 0 and oj >= 0 and c == cm[bp[j] * nbas + bp[i]]:
				continue  # (turned round, but linked at this cost the other way)
			if made >= LINKS_PER_STEP:
				_link_at[k] = [i, j, ver[k], nodes.duplicate()]
				costs[k] = cm
				_linked += made
				return false
			_set_link(a, b, ca, cb, c, k)
			made += 1
	_linked += made
	costs[k] = cm
	link_ver[k] = ver[k]
	return true


## The native search (ClusterCosts), where the game has it: the same costs to
## the bit as _local_cost (tests/unit/cluster_costs.gd), searched in one call.
## Made on first use, on the main thread: the extension's objects belong to it.
static var _native_costs: RefCounted = null
static var _native_tried := false


static func native_costs() -> RefCounted:
	if not _native_tried and OS.get_thread_caller_id() == OS.get_main_thread_id():
		_native_tried = true
		if ClassDB.class_exists("ClusterCosts") and not OS.has_environment("FL_GD_COSTS"):
			_native_costs = ClassDB.instantiate("ClusterCosts")
	return _native_costs if OS.get_thread_caller_id() == OS.get_main_thread_id() else null


## This graph's native search for repairs (it remembers what it searched on
## the graph's ground, and reuses a cost for as long as none of the ground that
## search looked at has changed), where the game has the native search at all.
## The vehicles' two graphs share one (share_repairs): most of what one
## searches answers the other.
var _repairs: RefCounted = null
var _repairs_with: HNav = null


## Has this graph's repairs use `h`'s native search, and what it remembers:
## for two graphs whose ground is mostly alike (Nav's wheels and tracks).
func share_repairs(h: HNav) -> void:
	_repairs_with = h


func _repair_costs() -> RefCounted:
	if _repairs_with != null:
		return _repairs_with._repair_costs()
	if native_costs() == null:
		return null
	if _repairs == null:
		_repairs = ClassDB.instantiate("ClusterCosts")
	return _repairs


## These entrances' cells, x then z each, as the native search takes them.
func _entrance_cells(nodes: Array) -> PackedInt32Array:
	var cells := PackedInt32Array()
	for id: int in nodes:
		var c: Vector2i = node_cell[id]
		cells.append(c.x)
		cells.append(c.y)
	return cells


## Fills in the costs the loop in _relink is about to search for, all in one
## call to the native search, in the order the loop would search them. (A
## cluster whose ground changed has every pair of its entrances to cost again:
## a few hundred searches, each a trip into Godot from the scripts, was most of
## a repair and the worst ticks' spikes.)
func _cost_unknown(search: RefCounted, k: int, nodes: Array, at: PackedInt32Array, bp: PackedInt32Array, cm: PackedFloat64Array, nbas: int) -> PackedFloat64Array:
	_unfinished = false
	var got: PackedFloat64Array = search.call("fill_costs", _solid, _weight, MapDims.N, C, _corner[k], _entrance_cells(nodes), at, bp, cm, nbas, SEARCHES_PER_STEP, int(_repairs_with != null))
	if got.is_empty():
		return cm  # (the scripts search them themselves)
	_unfinished = got[0] > 0.0
	for q in range(1, got.size(), 2):
		cm[int(got[q])] = got[q + 1]
	_searched += got.size() / 2
	return cm


## Linking a pair of the cluster's entrances (a listed before b) at cost c,
## as _link would make it, changing only what differs.
func _set_link(a: int, b: int, ca: Vector2i, cb: Vector2i, c: float, k: int) -> void:
	var mk := _key(a, b)
	var m: int = mids.get(mk, 0)
	if c < 0.0:
		if m != 0:
			mids.erase(mk)
			(cl_mids[k] as Dictionary).erase(m)
			_g_remove(m)
		return
	var pa := Vector3(ca.x + 0.5, 0, ca.y + 0.5)
	var pb := Vector3(cb.x + 0.5, 0, cb.y + 0.5)
	var l := pa.distance_to(pb)
	if l < 0.5:
		_g_connect(a, b)
		return
	var w := clampf(2.0 * c / l - 1.0, 0.05, 60.0)
	if m == 0:
		_link(a, b, c, k, null)
	elif w != float(node_base[m]):
		node_base[m] = w
		graphs[PLAIN].set_point_weight_scale(m, w)
		for t in 2:
			g_team[t].set_point_weight_scale(m, w * mid_f[t * NCC + k])  # (today's: see _fresh_danger)


## Made afresh, the cluster's mids would take today's danger: set_danger
## only passes on a change of 0.05 or more.
func _fresh_danger(k: int) -> void:
	for t in 2:
		var f := 1.0 + float(danger[t][k])
		if mid_f[t * NCC + k] == f:
			continue
		mid_f[t * NCC + k] = f
		var g: Variant = g_team[t]
		if g is AStar3D:
			for m: int in cl_mids[k]:
				g.set_point_weight_scale(m, float(node_base[m]) * f)
		else:
			# As in _danger_cell, update shared neighbours just once.
			g.scale_from(graphs[PLAIN], PackedInt64Array((cl_mids[k] as Dictionary).keys()), f)


# --- graph plumbing (all three copies move together) --------------------------------------

## (Each team's copy weighs a node by that side's danger where it stands.)
func _g_add(id: int, pos: Vector3, ci: int, base := 1.0) -> void:
	node_cl[id] = ci
	if _bulk:
		_b_ids.append(id)
		_b_pos.append(pos)
		_b_w.append(base)
		_b_cl.append(ci)
		return
	graphs[PLAIN].add_point(id, pos, base)
	g_team[0].add_point(id, pos, base * (1.0 + float(danger[0][ci])))
	g_team[1].add_point(id, pos, base * (1.0 + float(danger[1][ci])))


func _g_connect(a: int, b: int) -> void:
	if _bulk:
		_b_pairs.append(a)
		_b_pairs.append(b)
		return
	graphs[PLAIN].connect_points(a, b)
	g_team[0].connect_points(a, b)
	g_team[1].connect_points(a, b)


func _g_remove(id: int) -> void:
	node_cl.erase(id)
	node_base.erase(id)
	for g: Variant in graphs:
		if g.has_point(id):
			g.remove_point(id)


## Joins a and b through a mid node so that walking a -> mid -> b costs `c`.
func _link(a: int, b: int, c: float, ci: int, temp: Variant) -> void:
	var g0: Variant = graphs[PLAIN]
	var pa: Vector3 = g0.get_point_position(a)
	var pb: Vector3 = g0.get_point_position(b)
	var l := pa.distance_to(pb)
	if l < 0.5:
		_g_connect(a, b)
		return
	# a -> m costs (l/2) * w_m, m -> b costs (l/2) * w_b (entrances weigh 1)
	var w := clampf(2.0 * c / l - 1.0, 0.05, 60.0)
	var m := next_id
	if temp != null:
		m = _temp_id()
	else:
		next_id += 1
	node_base[m] = w
	_g_add(m, (pa + pb) * 0.5, ci, w)
	_g_connect(a, m)
	_g_connect(m, b)
	if temp != null:
		temp.append(m)
	else:
		mids[_key(a, b)] = m
		(cl_mids[ci] as Dictionary)[m] = true


# --- entrances ---------------------------------------------------------------------------

static func _bkey(a: int, b: int) -> int:
	return a * NCC + b


## The edge versions of the two sides of the border between a and b (b the
## right or lower neighbour): while they stand, so does the border.
func _edge_vers(a: int, b: int) -> Vector2i:
	if b == a + 1:
		return Vector2i(edge_ver[a * 4 + 1], edge_ver[b * 4])
	return Vector2i(edge_ver[a * 4 + 3], edge_ver[b * 4 + 2])


## The danger_n of the two clusters either side of a border, both sides' views.
func _danger_ns(a: int, b: int) -> Vector4i:
	return Vector4i(danger_n[a], danger_n[NCC + a], danger_n[b], danger_n[NCC + b])


func _clear_border(a: int, b: int) -> void:
	var k := _bkey(a, b)
	for id: Variant in border_nodes.get(k, []):
		# its intra links go with it
		var ci: int = node_cl.get(id, -1)
		if ci >= 0:
			for other: Variant in cl_nodes[ci]:
				var mk := _key(id, other)
				if mids.has(mk):
					var m: int = mids[mk]
					mids.erase(mk)
					(cl_mids[ci] as Dictionary).erase(m)
					_g_remove(m)
		_g_remove(id)
		node_cell.erase(id)
		for cj: Variant in [a, b]:
			(cl_nodes[cj] as Array).erase(id)
	border_nodes.erase(k)


func _add_node(c: Vector2i, ci: int) -> int:
	var id := next_id
	next_id += 1
	_g_add(id, Vector3(c.x + 0.5, 0, c.y + 0.5), ci)
	node_cell[id] = c
	(cl_nodes[ci] as Array).append(id)
	return id


## Where the entrances go on the border between clusters a and b (b is the
## right or lower neighbour): in each open stretch of it, one in the middle
## of a short one, two in from the ends of a long one.
func _border_picks(a: int, b: int) -> PackedInt32Array:
	var side_by_side := b == a + 1
	var ax := _corner[a].x
	var az := _corner[a].y
	# (the cells along it, a's side and b's, read from the full
	# grid's arrays: as indices, the first pair and the step from one pair to the next)
	var n := MapDims.N
	var ia := az * n + ax + C - 1 if side_by_side else (az + C - 1) * n + ax
	var ib := ia + 1 if side_by_side else ia + n
	var step := n if side_by_side else 1
	var out := PackedInt32Array()
	var solid := _solid
	var run_start := -1
	for i in C + 1:
		var open := i < C and solid[ia + i * step] == 0 and solid[ib + i * step] == 0
		if open:
			if run_start < 0:
				run_start = i
		elif run_start >= 0:
			_pick_run(out, ib, step, run_start, i - 1)
			run_start = -1
	return out


## Adds to `out` the entrances for one open stretch, from..to along the
## border (b's side of the border's cells being ib + i * step): one in the middle of a
## short stretch, two in from the ends of a long one, and one wherever a road
## (a cheap stretch) crosses, so routes can follow it.
func _pick_run(out: PackedInt32Array, ib: int, step: int, from: int, to: int) -> void:
	var first := out.size()
	# (halves by >> 1, not / 2, on the workers: see build_all)
	if to - from < 6:
		out.append((from + to) >> 1)
	else:
		out.append(from + 2)
		out.append(to - 2)
	var weight := _weight
	var cheap_start := -1
	for j in range(from, to + 2):
		var cheap := j <= to and weight[ib + j * step] < 0.95
		if cheap:
			if cheap_start < 0:
				cheap_start = j
		elif cheap_start >= 0:
			var mid := (cheap_start + j - 1) >> 1
			if not _picked_near(out, first, mid):
				out.append(mid)
			cheap_start = -1


## Whether one of out's picks from `first` on is within two cells of `at`.
func _picked_near(out: PackedInt32Array, first: int, at: int) -> bool:
	for k in range(first, out.size()):
		if absi(out[k] - at) < 3:
			return true
	return false


## The entrances at `picks` on the border between a and b, linked across it.
func _make_border(a: int, b: int, picks: PackedInt32Array) -> void:
	var side_by_side := b == a + 1
	var ax := _corner[a].x
	var az := _corner[a].y
	var ids := []
	for p in picks:
		var pa := Vector2i(ax + C - 1, az + p) if side_by_side else Vector2i(ax + p, az + C - 1)
		var pb := Vector2i(ax + C, az + p) if side_by_side else Vector2i(ax + p, az + C)
		var na := _add_node(pa, a)
		var nb := _add_node(pb, b)
		_g_connect(na, nb)
		ids.append(na)
		ids.append(nb)
	var bk := _bkey(a, b)
	border_nodes[bk] = ids
	border_picks[bk] = picks
	border_ver[bk] = _edge_vers(a, b)
	border_dn[bk] = _danger_ns(a, b)


## Links every pair of entrances inside one cluster, at the costs _pair_costs
## found (for a new graph: nothing is linked yet). It's _link, pair by pair,
## with what _link looks up for each (positions) worked out once: the same
## nodes, ids and weights, listed for the graphs in the same order (_flush).
func _intra(ci: int) -> void:
	var cm: PackedFloat64Array = costs[ci]
	var nodes: Array = cl_nodes[ci]
	var n := nodes.size()
	if n < 2:
		return
	var own: Dictionary = cl_mids[ci]
	var pos := PackedVector3Array()
	pos.resize(n)
	for i in n:
		var c: Vector2i = node_cell[nodes[i]]
		pos[i] = Vector3(c.x + 0.5, 0, c.y + 0.5)
	for i in n:
		var a: int = nodes[i]
		var pa := pos[i]
		for j in range(i + 1, n):
			var c := cm[i * n + j]
			if c < 0.0:
				continue
			var b: int = nodes[j]
			var pb := pos[j]
			var l := pa.distance_to(pb)
			if l < 0.5:
				_b_pairs.append(a)
				_b_pairs.append(b)
				continue
			var w := clampf(2.0 * c / l - 1.0, 0.05, 60.0)
			var m := next_id
			next_id += 1
			node_base[m] = w
			node_cl[m] = ci
			_b_ids.append(m)
			_b_pos.append((pa + pb) * 0.5)
			_b_w.append(w)
			_b_cl.append(ci)
			_b_pairs.append(a)
			_b_pairs.append(m)
			_b_pairs.append(m)
			_b_pairs.append(b)
			mids[mini(a, b) * 2147483648 + maxi(a, b)] = m
			own[m] = true


## The cost of walking between each pair of the cluster's entrances (-1: no
## way through), as an n x n table: [i * n + j] is from entrance i to entrance
## j, worked out for i < j (the way round _intra links them). Only reads the
## graph, and searches only lg, this cluster's own grid, so clusters can be
## done side by side. With fewer than two entrances there's nothing to search
## and lg may be null (it isn't checked for null: see build_all).
func _pair_costs(ci: int, lg: AStarGrid2D) -> PackedFloat64Array:
	var nodes: Array = cl_nodes[ci]
	var n := nodes.size()
	var out := PackedFloat64Array()
	out.resize(n * n)
	out.fill(UNKNOWN)
	if n < 2:
		return out
	for i in n:
		for j in range(i + 1, n):
			out[i * n + j] = _local_cost(lg, node_cell[nodes[i]], node_cell[nodes[j]])
	return out


## (A cluster's grid holds what the full grid's arrays hold of its cells,
## mark_dirty keeping it in step: the cells are read from the arrays, an
## element each, not asked of the grid a call at a time. A map's build asks
## for a few hundred thousand of these.)
func _local_cost(lg: AStarGrid2D, a: Vector2i, b: Vector2i) -> float:
	if a == b:
		return 0.0
	var n := MapDims.N
	var solid := _solid
	var weight := _weight
	if solid[a.y * n + a.x] != 0 or solid[b.y * n + b.x] != 0:
		return -1.0
	var p: Array[Vector2i] = lg.get_id_path(a, b)
	if p.is_empty():
		return -1.0
	var c := 0.0
	var prev := p[0]
	for k in range(1, p.size()):
		var q := p[k]
		c += (1.4142 if (q.x != prev.x and q.y != prev.y) else 1.0) * weight[q.y * n + q.x]
		prev = q
	return c


# --- danger ------------------------------------------------------------------------------

## Each side's danger map (0..4 per cluster); reweights only the clusters that changed.
## A side's new danger map. `hot` lists every cluster where it is above
## nought, each once (Rules._danger_maps): then only those, and the ones hot
## last time, are compared with the old map, the rest being nought in both.
## Without it, every cluster is.
func set_danger(team: int, values: PackedFloat32Array, hot: Variant = null) -> void:
	var old: PackedFloat32Array = danger[team]
	danger[team] = values
	var was: Variant = _danger_hot[team]
	_danger_hot[team] = hot
	if not built:
		return
	if was == null or hot == null:
		for ci in NCC:
			_danger_cell(team, ci, old, values)
		return
	# hot now or last time, in the order a pass over every cluster takes
	var look := PackedInt32Array(was as PackedInt32Array)
	look.append_array(hot)
	look.sort()
	var last := -1
	for ci: int in look:
		if ci != last:
			_danger_cell(team, ci, old, values)
			last = ci


func _danger_cell(team: int, ci: int, old: PackedFloat32Array, values: PackedFloat32Array) -> void:
	if old[ci] != values[ci]:
		danger_n[team * NCC + ci] += 1
	if absf(old[ci] - values[ci]) < 0.05:
		return
	danger_revision[team] += 1
	var f := 1.0 + values[ci]
	var g: Variant = graphs[team + 1]
	if g is AStar3D:
		for id: Variant in cl_nodes[ci]:
			g.set_point_weight_scale(id, f)
		for m: Variant in cl_mids[ci]:
			g.set_point_weight_scale(m, float(node_base.get(m, 1.0)) * f)
	else:
		# (a battle moves the danger of a few hundred clusters in one tick, some
		# ten thousand points: a call for each was most of that tick. The plain
		# graph holds what each weighs before danger.)
		var ids := PackedInt64Array(cl_nodes[ci] as Array)
		ids.append_array(PackedInt64Array((cl_mids[ci] as Dictionary).keys()))
		g.scale_from(graphs[PLAIN], ids, f)
	mid_f[team * NCC + ci] = f


# --- queries -----------------------------------------------------------------------------

## Abstract route from a to b (both free cells). Returns the waypoint cells,
## or an empty array if they are not connected. Any care > 0 plans on the
## team's danger-weighted graph.
func route(a: Vector2i, b: Vector2i, team: int, care: float) -> Array[Vector2i]:
	if not built:
		build()
	var gi := team + 1 if care > 0.0 and team >= 0 and team < 2 else PLAIN
	var search := native_costs()
	if search != null and not graphs[gi] is AStar3D:
		return _route_native(search, a, b, gi)
	return _route_by_calls(a, b, gi)


## route on graph `gi`, a call at a time.
func _route_by_calls(a: Vector2i, b: Vector2i, gi: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var g: Variant = graphs[gi]
	var ca := cluster_of(a)
	var cb := cluster_of(b)
	var s_id := _temp_id()
	var g_id := _temp_id()
	var temp := []
	_g_add(s_id, Vector3(a.x + 0.5, 0, a.y + 0.5), ca)
	_g_add(g_id, Vector3(b.x + 0.5, 0, b.y + 0.5), cb)
	var la := local_grid(ca)
	var lb := local_grid(cb)
	for id: Variant in cl_nodes[ca]:
		var c := _local_cost(la, a, node_cell[id])
		if c >= 0.0:
			_link(s_id, id, c, ca, temp)
	for id: Variant in cl_nodes[cb]:
		var c2 := _local_cost(lb, b, node_cell[id])
		if c2 >= 0.0:
			_link(g_id, id, c2, cb, temp)
	if ca == cb:
		var c3 := _local_cost(la, a, b)
		if c3 >= 0.0:
			_link(s_id, g_id, c3, ca, temp)
	var ids: PackedInt64Array = g.get_id_path(s_id, g_id)
	for id in ids:
		if id == s_id:
			out.append(a)
		elif id == g_id:
			out.append(b)
		elif node_cell.has(id):
			out.append(node_cell[id])
	for m: Variant in temp:
		_g_remove(m)
		_temp_free.append(m)
	_g_remove(s_id)
	_g_remove(g_id)
	_temp_free.append(g_id)
	_temp_free.append(s_id)
	return out


## The same route found natively: what it costs from each end to the entrances
## of its square in one call, and the two ends linked in, the way between them
## found and the ends taken out again in another. One by one, the entrances
## were a search each and a dozen calls into the graphs (_route_by_calls).
func _route_native(search: RefCounted, a: Vector2i, b: Vector2i, gi: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var ca := cluster_of(a)
	var cb := cluster_of(b)
	var from_costs := _end_costs(search, a, ca)
	var to_costs := _end_costs(search, b, cb)
	var direct := -1.0
	if ca == cb:
		var straight: PackedFloat64Array = search.costs_from(_solid, _weight, MapDims.N, _corner[ca], C, a, PackedInt32Array([b.x, b.y]))
		direct = straight[0]
	var by_a := 1.0
	var by_b := 1.0
	if gi != PLAIN:
		by_a += float(danger[gi - 1][ca])
		by_b += float(danger[gi - 1][cb])
	var ids: PackedInt64Array = graphs[gi].path_between(
		Vector3(a.x + 0.5, 0, a.y + 0.5), Vector3(b.x + 0.5, 0, b.y + 0.5),
		PackedInt64Array(cl_nodes[ca] as Array), from_costs, by_a,
		PackedInt64Array(cl_nodes[cb] as Array), to_costs, by_b,
		direct, graphs[(gi + 1) % 3], graphs[(gi + 2) % 3])
	if ids.is_empty():
		return out
	out.append(a)
	for id in ids:
		if node_cell.has(id):
			out.append(node_cell[id])
	out.append(b)
	return out


## What walking from `at` to each of cluster ci's entrances costs, inside it.
## Men held up in a fight ask for a way from where they stand again and again,
## and a squad's routes end on the same few cells: in combat nearly half of
## these were asked before, on the same ground. Each is a search an entrance,
## so the last ENDS_KEPT are kept, good for as long as the cluster's ground
## (ver) and its entrances stay as they were.
const ENDS_KEPT := 1024
var _ends := {}  # cell (z * N + x) -> [the cluster's ver, its entrances, their costs], oldest first


func _end_costs(search: RefCounted, at: Vector2i, ci: int) -> PackedFloat64Array:
	var nodes: Array = cl_nodes[ci]
	var key := at.y * MapDims.N + at.x
	var kept: Array = _ends.get(key, [])
	if not kept.is_empty():
		if kept[0] == ver[ci] and kept[1] == nodes:
			return kept[2]
		_ends.erase(key)  # (to go back in as the newest)
	elif _ends.size() >= ENDS_KEPT:
		for oldest: int in _ends:
			_ends.erase(oldest)
			break
	var cells := PackedInt32Array()
	for id: int in nodes:
		var c: Vector2i = node_cell[id]
		cells.append(c.x)
		cells.append(c.y)
	var out: PackedFloat64Array = search.costs_from(_solid, _weight, MapDims.N, _corner[ci], C, at, cells)
	_ends[key] = [ver[ci], nodes.duplicate(), out]
	return out


## A route's own nodes put in and taken out once while the map is built: the
## graph's lists, filled to the brim by a new map's graph, grow then (a copy
## of all of them), not in the battle's first route (10 to 20 ms). Those
## slots are the ones routes use from then on.
const TEMP_WARM := 64


func _warm_temp() -> void:
	var ids: Array[int] = []
	for i in TEMP_WARM:
		ids.append(_temp_id())
	for id in ids:
		_g_add(id, Vector3.ZERO, 0)
	for id in ids:
		_g_remove(id)
	ids.reverse()
	_temp_free.append_array(ids)


func _temp_id() -> int:
	if not _temp_free.is_empty():
		return _temp_free.pop_back()
	_temp_next += 1
	return _temp_next


func stats() -> String:
	return "%d entrances, %d nodes" % [node_cell.size(), graphs[PLAIN].get_point_count()]


func has_work() -> bool:
	return not dirty.is_empty() or not _relink_q.is_empty()
