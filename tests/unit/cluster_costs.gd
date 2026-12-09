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
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, MapDims.N, MapDims.N)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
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


## Ground changing in play (walls raised and knocked down, craters, mud) has
## each cluster it touches costed again. The native search does that in one
## call per cluster, the scripts a search at a time; the graphs that come out
## must be the same to the bit.
func test_repairs_in_play_cost_the_same_natively_as_by_script() -> void:
	if not ClassDB.class_exists("ClusterCosts"):
		return
	var saved: RefCounted = HNav.native_costs()
	var graphs: Array[HNav] = []
	var repaired := 0
	for native in [false, true]:
		HNav._native_costs = saved if native else null
		HNav._native_tried = true
		var h := _graph(true, false)
		var grid: AStarGrid2D = h.grid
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
	var scripted := graphs[0]
	var native := graphs[1]
	check(repaired > 30, "the changes had clusters repaired: %d" % repaired)
	eq(native.next_id, scripted.next_id, "the graph's points")
	var differing := 0
	for ci in HNav.NCC:
		if native.basis[ci] != scripted.basis[ci] or native.costs[ci] != scripted.costs[ci]:
			differing += 1
	eq(differing, 0, "clusters costed differently after repairs")
	eq(native.node_base, scripted.node_base, "the links' weights")
	eq(native.mids, scripted.mids, "the links")
