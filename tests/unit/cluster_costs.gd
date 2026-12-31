extends UnitTest
## The native search (ClusterCosts) must cost a map's clusters exactly as the
## scripts' own does (HNav._pair_costs, over Godot's AStarGrid2D): the same
## way through every cluster, ties and all, so the same cost to the bit. A
## cluster costed again in play (HNav._relink) goes through the same native
## search where the game has it, and through the scripts where it has not:
## both have to fit.


## A map with all a battle's has in it: open ground, roads cheaper than the
## search's estimate allows for, mud, shallows and trenches, and walls with
## gaps that leave some entrances cut off from others.
func _graph(native: bool, vehicle: bool) -> HNav:
	MapDims.N = 256
	HNav.C = 16
	HNav.NC = 16
	var grid := NavRaster.new(MapDims.N)
	var h := HNav.new(grid, vehicle)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5120 + int(vehicle)
	var weights: Array[float] = [0.6, 0.85, 1.25, 1.45, 2.4, 2.8, 4.0, 7.0]
	for patch in 140:
		var at := Vector2i(rng.randi_range(0, MapDims.N - 1), rng.randi_range(0, MapDims.N - 1))
		var size := Vector2i(rng.randi_range(1, 40), rng.randi_range(1, 12))
		if rng.randf() < 0.5:
			size = Vector2i(size.y, size.x)
		var wall := rng.randf() < 0.35
		var w := weights[rng.randi_range(0, weights.size() - 1)]
		for z in range(at.y, mini(MapDims.N, at.y + (1 if wall and size.y < size.x else size.y))):
			for x in range(at.x, mini(MapDims.N, at.x + (1 if wall and size.x <= size.y else size.x))):
				var c := Vector2i(x, z)
				if wall:
					grid.set_point_solid(c, rng.randf() < 0.9)  # (a gap here and there)
				else:
					grid.set_point_weight_scale(c, w)
				h.mark_dirty(c)
	if native:
		OS.unset_environment("FL_GD_COSTS")
	else:
		OS.set_environment("FL_GD_COSTS", "1")
	HNav.build_all([h])
	OS.unset_environment("FL_GD_COSTS")
	return h


func test_the_native_search_costs_every_cluster_as_the_scripts_do_to_the_bit() -> void:
	if not ClassDB.class_exists("ClusterCosts"):
		print("CLUSTER_COSTS_TEST skipped: no native extension")
		return
	for vehicle in [false, true]:
		var scripted := _graph(false, vehicle)
		var native := _graph(true, vehicle)
		eq(native.next_id, scripted.next_id, "the graph's points")
		var pairs := 0
		var ways := 0
		var shut := 0
		var differing := 0
		for ci in HNav.NCC:
			var theirs: PackedFloat64Array = scripted.costs[ci]
			var mine: PackedFloat64Array = native.costs[ci]
			check(native.basis[ci] == scripted.basis[ci], "cluster %d's entrances are listed alike" % ci)
			if mine != theirs:
				differing += 1
			for c in theirs:
				if c != HNav.UNKNOWN:
					pairs += 1
					ways += int(c >= 0.0)
					shut += int(c == -1.0)
		eq(differing, 0, "clusters costed differently (vehicle=%s)" % vehicle)
		# (and the map did ask something of the search: thousands of pairs,
		# most with a way through, some with none)
		check(pairs > 3000 and ways > 2000 and shut > 20, "the map tries the search: %d pairs, %d ways, %d shut" % [pairs, ways, shut])


func test_the_native_search_turns_down_what_does_not_fit_together() -> void:
	if not ClassDB.class_exists("ClusterCosts"):
		return
	var search: RefCounted = ClassDB.instantiate("ClusterCosts")
	var solid := PackedByteArray()
	solid.resize(32 * 32)
	var weight := PackedFloat32Array()
	weight.resize(32 * 32)
	weight.fill(1.0)
	var corners := PackedInt32Array([0, 0, 16, 0])
	var counts := PackedInt32Array([2, 1])
	# one cluster's two entrances, a diagonal step apart; the other's lone one
	var out: PackedFloat64Array = search.call("pair_costs", solid, weight, 32, 16, corners, counts, PackedInt32Array([3, 3, 4, 4, 20, 5]))
	eq(out, PackedFloat64Array([HNav.UNKNOWN, 1.4142, HNav.UNKNOWN, HNav.UNKNOWN, HNav.UNKNOWN]), "two clusters' tables, one after the other")
	# an entrance outside its cluster, a short list of cells, a map of the wrong size
	eq((search.call("pair_costs", solid, weight, 32, 16, corners, counts, PackedInt32Array([3, 3, 17, 4, 20, 5])) as PackedFloat64Array).size(), 0, "an entrance outside its cluster")
	eq((search.call("pair_costs", solid, weight, 32, 16, corners, counts, PackedInt32Array([3, 3, 4, 4])) as PackedFloat64Array).size(), 0, "too few cells")
	eq((search.call("pair_costs", solid, weight, 64, 16, corners, counts, PackedInt32Array([3, 3, 4, 4, 20, 5])) as PackedFloat64Array).size(), 0, "a map of another size")


## A cluster's whole table of costs, filled `limit` pairs a step (HNav._relink).
func _filled(search: RefCounted, solid: PackedByteArray, weight: PackedFloat32Array, side: int, c: int, corner: Vector2i, cells: PackedInt32Array, limit: int, graph: int) -> PackedFloat64Array:
	var n := cells.size() / 2
	var fresh := PackedInt32Array()
	fresh.resize(n)
	fresh.fill(-1)
	var cm := PackedFloat64Array()
	cm.resize(n * n)
	cm.fill(HNav.UNKNOWN)
	var more := true
	while more:
		var got: PackedFloat64Array = search.call("fill_costs", solid, weight, side, c, corner, cells, fresh, PackedInt32Array(range(n)), cm, n, limit, graph)
		if got.is_empty():
			return got
		more = got[0] > 0.0
		for q in range(1, got.size(), 2):
			cm[int(got[q])] = got[q + 1]
	return cm


## A repair search remembers each pair it costed and the cells its search
## read, and answers that pair again without searching while none of those
## cells' ground has changed. Over a run of changes, small and large, near a
## pair's way and far from it, and changed back again, every answer must be
## what a search of its own on the ground as it stands gives, to the bit.
## Two graphs (wheels and tracks) share one memory, each answering from the
## other's searches too: here their ground changes together but for some steep
## patches only one of them is stopped by, or slowed on, and what one is told
## must still be what its own ground gives.
func test_repair_costs_reused_only_while_the_ground_searched_is_unchanged() -> void:
	if not ClassDB.class_exists("ClusterCosts"):
		return
	var side := 64
	var c := 32
	var solid := PackedByteArray()
	solid.resize(side * side)
	var weight := PackedFloat32Array()
	weight.resize(side * side)
	weight.fill(1.0)
	var solids: Array[PackedByteArray] = [solid, solid.duplicate()]
	var weights: Array[PackedFloat32Array] = [weight, weight.duplicate()]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	var kept: RefCounted = ClassDB.instantiate("ClusterCosts")
	# each cluster's entrances: cells round its edge
	var corners: Array[Vector2i] = [Vector2i(0, 0), Vector2i(32, 0), Vector2i(0, 32), Vector2i(32, 32)]
	var asked := 0
	var ways := 0
	var apart := 0
	for turn in 800:
		# some ground changes: a cell or a patch, a wall or mud, or put back
		for change in rng.randi_range(0, 3):
			var at := Vector2i(rng.randi_range(0, side - 1), rng.randi_range(0, side - 1))
			var size := rng.randi_range(1, 4)
			var kind := rng.randi_range(0, 3)
			var steep := rng.randf() < 0.2  # (only graph 1 feels it)
			var w: float = [0.6, 1.0, 2.4, 4.0, 9.0][rng.randi_range(0, 4)]
			for z in range(at.y, mini(side, at.y + size)):
				for x in range(at.x, mini(side, at.x + size)):
					var i := z * side + x
					for g in range(int(steep), 2):
						if kind == 0:
							solids[g][i] = 1 - solids[g][i]
						elif kind == 1:
							weights[g][i] = w
						else:
							solids[g][i] = 0
							weights[g][i] = 1.0
		var o := corners[rng.randi_range(0, 3)]
		var cells := PackedInt32Array()
		for e in rng.randi_range(2, 7):
			var edge := rng.randi_range(0, 3)
			var t := rng.randi_range(0, c - 1)
			var q: Vector2i = [Vector2i(t, 0), Vector2i(c - 1, t), Vector2i(t, c - 1), Vector2i(0, t)][edge]
			cells.append(o.x + q.x)
			cells.append(o.y + q.y)
		# (one graph's repair, then the other's, mostly of the same pairs; a
		# few pairs a step, the rest searched ahead: sometimes back in time,
		# sometimes not, and sometimes of ground that has changed since)
		var last := PackedFloat64Array()
		for g: int in ([0, 1] if rng.randf() < 0.5 else [1, 0]):
			var want := _filled(ClassDB.instantiate("ClusterCosts"), solids[g], weights[g], side, c, o, cells, 1000, 0)
			var got := _filled(kept, solids[g], weights[g], side, c, o, cells, rng.randi_range(1, 6), g)
			if got != want:
				eq(got, want, "round %d's costs on graph %d, remembered and searched afresh" % [turn, g])
				return
			if not last.is_empty():
				apart += int(last != want)
			last = want
			for way in want:
				asked += int(way != HNav.UNKNOWN)
				ways += int(way > 0.0)
		if rng.randf() < 0.5:
			var next := corners[rng.randi_range(0, 3)]
			var there := PackedInt32Array()
			for q in range(0, cells.size(), 2):
				there.append(cells[q] - o.x + next.x)
				there.append(cells[q + 1] - o.y + next.y)
			kept.call("look_ahead", solids[0], weights[0], side, c, next, there, 0)
			if turn % 8 == 0:
				OS.delay_msec(1)
	check(asked > 6000 and ways > 2000, "the rounds asked for costs: %d, %d with a way" % [asked, ways])
	check(apart > 50, "and the two graphs' answers differed in some: %d" % apart)


## Ground changing in play (walls raised and knocked down, craters, mud) has
## each cluster it touches costed again. The native search does that in one
## call per cluster, the scripts a search at a time; the graphs that come out
## must be the same to the bit.
func test_repairs_in_play_cost_the_same_natively_as_by_script() -> void:
	if not ClassDB.class_exists("ClusterCosts"):
		return
	var saved: RefCounted = HNav.native_costs()
	var per_step := HNav.SEARCHES_PER_STEP
	var links_per_step := HNav.LINKS_PER_STEP
	HNav.SEARCHES_PER_STEP = 5  # (so that a cluster's costs and links take several steps)
	HNav.LINKS_PER_STEP = 4
	var graphs: Array[HNav] = []
	var repaired := 0
	for native in [false, true]:
		HNav._native_costs = saved if native else null
		HNav._native_tried = true
		var h := _graph(true, false)
		var grid: NavRaster = h.grid
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for change in 60:
			var at := Vector2i(rng.randi_range(0, MapDims.N - 4), rng.randi_range(0, MapDims.N - 4))
			var wall := rng.randf() < 0.5
			for z in range(at.y, at.y + rng.randi_range(1, 3)):
				for x in range(at.x, at.x + rng.randi_range(1, 3)):
					var c := Vector2i(x, z)
					if wall:
						grid.set_point_solid(c, not grid.is_point_solid(c))
					else:
						grid.set_point_weight_scale(c, [1.0, 2.4, 4.0][rng.randi_range(0, 2)])
					h.mark_dirty(c)
			while h.has_work():
				h.update(1)
				repaired += int(native)
		graphs.append(h)
	HNav._native_costs = saved
	HNav.SEARCHES_PER_STEP = per_step
	HNav.LINKS_PER_STEP = links_per_step
	var scripted := graphs[0]
	var native := graphs[1]
	check(repaired > 30, "the changes had clusters repaired: %d" % repaired)
	# (a native repair can take a few steps where the scripts take one, so
	# the points are made in another order: compared by where they are)
	eq(_diff(_shape(native), _shape(scripted)), [], "the graphs repaired natively and by script")
	eq(_misfits(native), [], "links and entrances that don't fit the ground")


## Route repairs go a step at a time (HNav.update's work points), and a
## cluster can change again before its repair is done. However the steps fall,
## once the queue is empty the graph fits the ground as it stands: every
## border's entrances where they'd be laid out now, and every two of a
## cluster's entrances linked at what a search over its cells costs today (the
## way round they're listed in).
func test_repairs_spread_over_ticks_and_interrupted_end_fitting_the_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var per_step := HNav.SEARCHES_PER_STEP
	var links_per_step := HNav.LINKS_PER_STEP
	HNav.SEARCHES_PER_STEP = 5  # (so that a cluster's costs and links take several steps too)
	HNav.LINKS_PER_STEP = 4
	var h := _graph(true, false)
	var grid: NavRaster = h.grid
	var interrupted := 0
	for change in 50:
		var at := Vector2i(rng.randi_range(0, 252), rng.randi_range(0, 252))
		var wall := rng.randf() < 0.5
		var w: float = [1.0, 2.4, 4.0][rng.randi_range(0, 2)]
		for z in range(at.y, at.y + rng.randi_range(1, 3)):
			for x in range(at.x, at.x + rng.randi_range(1, 3)):
				var c := Vector2i(x, z)
				if wall:
					grid.set_point_solid(c, not grid.is_point_solid(c))
				else:
					grid.set_point_weight_scale(c, w)
				h.mark_dirty(c)
		h.update(1)  # (one small step, then the ground changes again)
		interrupted += int(h.has_work())
	var steps := 0
	while h.has_work() and steps < 100000:
		h.update(1)
		steps += 1
	HNav.SEARCHES_PER_STEP = per_step
	HNav.LINKS_PER_STEP = links_per_step
	check(interrupted > 20, "repairs were cut short by new changes: %d" % interrupted)
	check(steps > 50, "and finished a step at a time: %d" % steps)
	eq(_misfits(h), [], "links and entrances that don't fit the ground")


## What of h's graph doesn't fit its ground as it stands (at most a few).
func _misfits(h: HNav) -> Array:
	var out: Array = []
	for bk: int in h.border_nodes:
		var picks := h._border_picks(bk / HNav.NCC, bk % HNav.NCC)
		if picks != h.border_picks[bk]:
			out.append(["border", bk, picks, h.border_picks[bk]])
	for ci in HNav.NCC:
		var nodes: Array = h.cl_nodes[ci]
		var lg := h.local_grid(ci)
		for i in nodes.size():
			for j in range(i + 1, nodes.size()):
				var a: int = nodes[i]
				var b: int = nodes[j]
				var ca: Vector2i = h.node_cell[a]
				var cb: Vector2i = h.node_cell[b]
				var l := Vector3(ca.x + 0.5, 0, ca.y + 0.5).distance_to(Vector3(cb.x + 0.5, 0, cb.y + 0.5))
				if l < 0.5:
					continue
				var c := h._local_cost(lg, ca, cb)
				var m: int = h.mids.get(HNav._key(a, b), 0)
				if c < 0.0:
					if m != 0:
						out.append(["link with no way", ci, ca, cb])
				elif m == 0:
					out.append(["missing link", ci, ca, cb])
				elif float(h.node_base[m]) != clampf(2.0 * c / l - 1.0, 0.05, 60.0):
					out.append(["weight", ci, ca, cb, h.node_base[m], clampf(2.0 * c / l - 1.0, 0.05, 60.0)])
	return out.slice(0, 6)


## A graph as its ground decides it: each cluster's entrance cells, and each
## link's place and weight (node ids hang on the order things were made).
func _shape(h: HNav) -> Dictionary:
	var out := {}
	for ci in HNav.NCC:
		var cells: Array = []
		for id: int in h.cl_nodes[ci]:
			cells.append(h.node_cell[id])
		cells.sort()
		out["c%d" % ci] = cells
	for mk: int in h.mids:
		var m: int = h.mids[mk]
		out["m%s" % str(h.graphs[HNav.PLAIN].get_point_position(m))] = h.node_base[m]
	return out


## Where two shapes differ (the first few).
func _diff(a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	for k in a:
		if not b.has(k) or b[k] != a[k]:
			out.append([k, a[k], b.get(k, "-")])
	for k in b:
		if not a.has(k):
			out.append([k, "-", b[k]])
	return out.slice(0, 6)


## A route's leg through a cluster (HNav.leg_path) is asked of the native
## search where the game has it, without making the cluster's grid: it must
## be the very cells that grid's get_id_path gives, ties and all, and none
## from or to a solid cell, as there.
func test_a_leg_through_a_cluster_is_the_cells_its_grid_would_give() -> void:
	if not ClassDB.class_exists("ClusterCosts"):
		print("CLUSTER_COSTS_TEST skipped: no native extension")
		return
	var search: RefCounted = ClassDB.instantiate("ClusterCosts")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	var side := 64
	var weights: Array[float] = [1.0, 1.0, 1.0, 0.6, 0.85, 1.25, 2.4, 7.0]
	var compared := 0
	var empty := 0
	for trial in 60:
		var c := 16 if trial % 3 else rng.randi_range(4, 24)
		var solid := PackedByteArray()
		solid.resize(side * side)
		var weight := PackedFloat32Array()
		weight.resize(side * side)
		weight.fill(1.0)
		var walls := rng.randf_range(0.0, 0.35)
		for i in side * side:
			if rng.randf() < walls:
				solid[i] = 1
			weight[i] = weights[rng.randi_range(0, weights.size() - 1)]
		var corner := Vector2i(rng.randi_range(0, side - c), rng.randi_range(0, side - c))
		var lg := AStarGrid2D.new()
		lg.region = Rect2i(corner, Vector2i(c, c))
		lg.cell_size = Vector2(1, 1)
		lg.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		lg.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		lg.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		lg.update()
		for z in range(corner.y, corner.y + c):
			for x in range(corner.x, corner.x + c):
				if solid[z * side + x] != 0:
					lg.set_point_solid(Vector2i(x, z))
				if weight[z * side + x] != 1.0:
					lg.set_point_weight_scale(Vector2i(x, z), weight[z * side + x])
		for q in 40:
			var a := corner + Vector2i(rng.randi_range(0, c - 1), rng.randi_range(0, c - 1))
			var b := corner + Vector2i(rng.randi_range(0, c - 1), rng.randi_range(0, c - 1))
			var expected: Array[Vector2i] = lg.get_id_path(a, b)
			var actual: Array[Vector2i] = search.leg(solid, weight, side, corner, c, a, b)
			eq(actual, expected, "leg %s -> %s in the %d-cell square at %s" % [a, b, c, corner])
			compared += 1
			empty += int(expected.is_empty())
	assert(empty > 20 and empty < compared - 1000, "some legs with no way, most with one")
	var none: Array = search.leg(PackedByteArray(), PackedFloat32Array(), side, Vector2i.ZERO, 16, Vector2i.ZERO, Vector2i.ONE)
	assert(none.is_empty(), "inputs that don't fit give nothing")
