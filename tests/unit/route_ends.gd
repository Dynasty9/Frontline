extends UnitTest
## A route's two ends are joined to the graph, the way found and the ends taken
## out again in one native call (RouteGraph.path_between), where the scripts do
## it a point and a link at a time (HNav._route_by_calls). Both must find the
## same way, ties and all. A search breaks ties by where in the graph a point is
## kept, and routes hand those places round, so one graph is asked natively all
## through and its twin by calls all through, while the ground and the danger
## change under both: one place handed out differently and they part.

func test_a_route_found_natively_is_the_one_found_call_by_call() -> void:
	if not ClassDB.class_exists("RouteGraph") or not ClassDB.class_exists("ClusterCosts"):
		print("ROUTE_ENDS_TEST skipped: no native extension")
		return
	MapDims.N = 128
	MapDims.HALF = 64.0
	Nav.N = 128
	Nav.H = 64.0
	HNav.C = 16
	HNav.NC = 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var navs: Array[Nav] = [Nav.new(), Nav.new()]
	# mostly even ground, where many ways cost the same, with walls and mud
	for i in 2200:
		var c := Vector2i(rng.randi_range(0, 127), rng.randi_range(0, 127))
		var wall := rng.randf() < 0.8
		for nav: Nav in navs:
			if wall:
				nav.inf.set_point_solid(c, true)
			else:
				nav.inf.set_point_weight_scale(c, 2.4)
			nav.hnav_i.mark_dirty(c)
	var native: HNav = navs[0].hnav_i
	var calls: HNav = navs[1].hnav_i
	native.build()
	calls.build()
	var search := HNav.native_costs()
	check(search != null, "The native search is there to ask")
	var routes := 0
	var none := 0
	var close := 0
	for turn in 60:
		# walls go up and come down, and the graphs are repaired
		for i in rng.randi_range(0, 6):
			var c := Vector2i(rng.randi_range(0, 127), rng.randi_range(0, 127))
			var wall := rng.randf() < 0.6
			for nav: Nav in navs:
				nav.inf.set_point_solid(c, wall)
				nav.hnav_i.mark_dirty(c)
		for h: HNav in [native, calls] as Array[HNav]:
			while h.has_work():
				h.update(1000)
		if turn % 4 == 1:
			var dm := PackedFloat32Array()
			dm.resize(HNav.NCC)
			for i in 12:
				dm[rng.randi_range(0, HNav.NCC - 1)] = rng.randf_range(0.0, 4.0)
			native.set_danger(turn % 2, dm)
			calls.set_danger(turn % 2, dm)
		for q in 40:
			var from := Vector2i(rng.randi_range(0, 127), rng.randi_range(0, 127))
			var to := Vector2i(rng.randi_range(0, 127), rng.randi_range(0, 127))
			if q % 4 == 0:  # (and some within a few metres, often in one square)
				to = (from + Vector2i(rng.randi_range(-6, 6), rng.randi_range(-6, 6))).clampi(0, 127)
				close += 1
			var gi := q % 3
			var mine := native._route_native(search, from, to, gi)
			var theirs := calls._route_by_calls(from, to, gi)
			if mine != theirs:
				check(false, "turn %d, graph %d, %s to %s: %s, not %s" % [turn, gi, from, to, mine, theirs])
				return
			routes += 1
			none += int(mine.is_empty())
	check(routes - none > 1500 and none > 50 and close > 300, "%d routes compared, %d with no way, %d short" % [routes, none, close])
	for g in 3:
		eq(native.graphs[g].get_point_count(), calls.graphs[g].get_point_count(), "No route leaves a point behind in graph %d" % g)


## What an end costs to each entrance of its square is kept (HNav._end_costs) for
## the next route from the same cell. Asked again and again from a few cells
## while walls go up and come down and the entrances are laid out afresh,
## sometimes before the graph is repaired, each answer must be what a search on
## the ground as it stands gives.
func test_an_ends_costs_are_kept_only_while_its_ground_and_entrances_stand() -> void:
	if not ClassDB.class_exists("RouteGraph") or not ClassDB.class_exists("ClusterCosts"):
		return
	MapDims.N = 128
	MapDims.HALF = 64.0
	Nav.N = 128
	Nav.H = 64.0
	HNav.C = 16
	HNav.NC = 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 311
	var nav := Nav.new()
	var h: HNav = nav.hnav_i
	h.build()
	var search := HNav.native_costs()
	var ends: Array[Vector2i] = []
	for i in 12:
		ends.append(Vector2i(rng.randi_range(0, 47), rng.randi_range(0, 47)))
	var kept := 0
	var moved := 0  # (answers that changed since the same end was last asked about)
	var last := {}
	for turn in 400:
		for i in rng.randi_range(0, 2):
			var c := Vector2i(rng.randi_range(0, 47), rng.randi_range(0, 47))
			if rng.randf() < 0.7:
				nav.inf.set_point_solid(c, rng.randf() < 0.6)
			else:
				nav.inf.set_point_weight_scale(c, [0.6, 1.0, 2.4][rng.randi_range(0, 2)])
			h.mark_dirty(c)
		if rng.randf() < 0.6:
			h.update(rng.randi_range(1, 12))
		for at: Vector2i in ends:
			var ci := h.cluster_of(at)
			var cells := PackedInt32Array()
			for id: int in h.cl_nodes[ci]:
				cells.append(h.node_cell[id].x)
				cells.append(h.node_cell[id].y)
			var want: PackedFloat64Array = search.costs_from(h._solid, h._weight, MapDims.N, h._corner[ci], HNav.C, at, cells)
			var before: Array = h._ends.get(at.y * MapDims.N + at.x, [])
			var got := h._end_costs(search, at, ci)
			if got != want:
				eq(got, want, "turn %d, from %s" % [turn, at])
				return
			kept += int(not before.is_empty() and is_same(before, h._ends[at.y * MapDims.N + at.x]))
			moved += int(last.has(at) and last[at] != want)
			last[at] = want
	check(kept > 2000 and moved > 100, "most answers were kept ones (%d), and many had changed (%d)" % [kept, moved])
	# and no more are kept than it says
	for i in HNav.ENDS_KEPT + 50:
		var at := Vector2i(i % 48, 48 + i / 48)
		h._end_costs(search, at, h.cluster_of(at))
	eq(h._ends.size(), HNav.ENDS_KEPT, "the ends kept")


## The places of a graph's points, told by what they decide: of several ways
## that cost the same, a search takes the one through the point kept first.
## After a route, all three graphs must hand out places as they do when its
## points are put in and taken out of each by calls.
func test_a_route_leaves_every_graph_handing_out_places_as_calls_do() -> void:
	if not ClassDB.class_exists("RouteGraph"):
		return
	var native: Array[Object] = []
	var calls: Array[Object] = []
	for i in 3:
		for graphs: Array[Object] in [native, calls] as Array[Array]:
			var g: Object = ClassDB.instantiate("RouteGraph")
			for id in 12:
				g.add_point(id, Vector3(id * 10, 0, 0), 1.0)
			graphs.append(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var from := Vector3(3, 0, 5)
	var to := Vector3(90, 0, 5)
	var firsts := {}
	for turn in 80:
		# a route with a handful of entrances at each end, searched on any graph
		var near_ids := PackedInt64Array(range(rng.randi_range(1, 6)))
		var far_ids := PackedInt64Array(range(6, 6 + rng.randi_range(1, 6)))
		var costs_near := PackedFloat64Array()
		var costs_far := PackedFloat64Array()
		for i in near_ids.size():
			costs_near.append(40.0 if rng.randf() < 0.8 else -1.0)
		for i in far_ids.size():
			costs_far.append(40.0 if rng.randf() < 0.8 else -1.0)
		var at := turn % 3
		native[at].path_between(from, to, near_ids, costs_near, 1.0, far_ids, costs_far, 1.0, -1.0, native[(at + 1) % 3], native[(at + 2) % 3])
		var mids := costs_near.size() - costs_near.count(-1.0) + costs_far.size() - costs_far.count(-1.0)
		for g: Object in calls:
			for id: int in mids + 2:  # (the two ends first, and last out)
				g.add_point(1000 + id, Vector3.ZERO, 1.0)
			for id: int in mids:
				g.remove_point(1002 + id)
			g.remove_point(1000)
			g.remove_point(1001)
		# now some points that stay a while: equal ways from one end to the other
		var ways := rng.randi_range(2, 9)
		var paths: Array[PackedInt64Array] = []
		for g: Object in native + calls:
			for id: int in [100, 101]:
				g.add_point(id, Vector3((id - 100) * 20, 0, 50), 1.0)
			for w: int in ways:
				g.add_point(200 + w, Vector3(10, 0, 50), 1.0)
				for end: int in [100, 101, 5]:  # (a third link: a search stops at it)
					g.connect_points(200 + w, end)
			paths.append(g.get_id_path(100, 101))
			for w: int in ways:
				g.remove_point(200 + w)
			g.remove_point(101)
			g.remove_point(100)
		for i in 3:
			eq(paths[i], paths[3 + i], "turn %d, graph %d: the same one of %d equal ways" % [turn, i, ways])
		firsts[paths[0][1]] = true
	check(firsts.size() > 3, "Which way comes first hangs on the places (%d different ones did)" % firsts.size())


func test_costs_from_turns_down_what_does_not_fit_together() -> void:
	if not ClassDB.class_exists("ClusterCosts"):
		return
	var search: RefCounted = ClassDB.instantiate("ClusterCosts")
	var solid := PackedByteArray()
	solid.resize(32 * 32)
	solid[5 * 32 + 20] = 1
	var weight := PackedFloat32Array()
	weight.resize(32 * 32)
	weight.fill(1.0)
	var corner := Vector2i(16, 0)
	var at := Vector2i(17, 2)
	var got: PackedFloat64Array = search.costs_from(solid, weight, 32, corner, 16, at, PackedInt32Array([17, 2, 18, 3, 20, 5]))
	eq(got, PackedFloat64Array([0.0, 1.4142, -1.0]), "where he stands, a step across, and a wall")
	eq((search.costs_from(solid, weight, 32, corner, 16, Vector2i(3, 2), PackedInt32Array([18, 3])) as PackedFloat64Array).size(), 0, "a start outside the square")
	eq((search.costs_from(solid, weight, 32, corner, 16, at, PackedInt32Array([3, 3])) as PackedFloat64Array).size(), 0, "an entrance outside the square")
	eq((search.costs_from(solid, weight, 64, corner, 16, at, PackedInt32Array([18, 3])) as PackedFloat64Array).size(), 0, "a map of another size")
