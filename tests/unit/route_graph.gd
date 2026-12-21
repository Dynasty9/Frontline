extends UnitTest
func cost(graph: AStar3D, path: PackedInt64Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		assert(graph.are_points_connected(path[i - 1], path[i]))
		total += graph.get_point_position(path[i - 1]).distance_to(graph.get_point_position(path[i])) * graph.get_point_weight_scale(path[i])
	return total

func test_contracted_route_search_preserves_costs_through_edits_and_danger() -> void:
	assert(ClassDB.class_exists("RouteGraph"))
	var native: Object = ClassDB.instantiate("RouteGraph")
	var reference := AStar3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 731
	var width := 24
	for i in width * width:
		var p := Vector3(i % width, 0, i / width) * 16.0
		for graph: Object in [reference, native]:
			graph.add_point(i, p, 1.0)
	var mid := width * width
	for i in width * width:
		for other: int in [i + 1 if i % width + 1 < width else -1, i + width if i + width < width * width else -1]:
			if other < 0:
				continue
			var p := reference.get_point_position(i).lerp(reference.get_point_position(other), 0.5)
			var weight := rng.randf_range(1.0, 6.0)
			for graph: Object in [reference, native]:
				graph.add_point(mid, p, weight)
				graph.connect_points(i, mid)
				graph.connect_points(mid, other)
			mid += 1
	assert(native.get_point_count() == reference.get_point_count())
	var queries := []
	for i in 300:
		queries.append(Vector2i(rng.randi_range(0, mid - 1), rng.randi_range(0, mid - 1)))
	for phase in 3:
		if phase == 1:
			for id in range(width * width, mid, 7):
				for graph: Object in [reference, native]:
					graph.set_point_weight_scale(id, 11.0)
		elif phase == 2:
			for id in range(width * width, mid, 9):
				for graph: Object in [reference, native]:
					graph.remove_point(id)
		for query: Vector2i in queries:
			if not reference.has_point(query.x) or not reference.has_point(query.y):
				continue
			var expected := reference.get_id_path(query.x, query.y)
			var actual: PackedInt64Array = native.get_id_path(query.x, query.y)
			assert(expected.is_empty() == actual.is_empty())
			if not actual.is_empty():
				assert(actual[0] == query.x and actual[-1] == query.y)
				assert(absf(cost(reference, expected) - cost(reference, actual)) < 0.01, "Contraction must retain direction-dependent route costs")
	# Recycled slots, moving existing points, duplicate links and disconnected goals.
	for graph: Object in [reference, native]:
		graph.add_point(mid + 1, Vector3.ZERO, 1.0)
		graph.add_point(mid + 2, Vector3.ONE, 2.0)
		graph.connect_points(mid + 1, mid + 2)
		graph.connect_points(mid + 1, mid + 2)
		graph.add_point(mid + 2, Vector3(4, 0, 0), 3.0)
	assert(native.get_id_path(mid + 1, mid + 2) == reference.get_id_path(mid + 1, mid + 2))
	assert(native.get_id_path(0, mid + 1).is_empty())
	assert(native.get_id_path(-1, 0).is_empty())


func test_a_graph_handed_over_whole_and_its_copy_route_as_one_built_call_by_call() -> void:
	assert(ClassDB.class_exists("RouteGraph"))
	var by_call: Object = ClassDB.instantiate("RouteGraph")
	var whole: Object = ClassDB.instantiate("RouteGraph")
	var copy: Object = ClassDB.instantiate("RouteGraph")
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var width := 20
	var ids := PackedInt64Array()
	var places := PackedVector3Array()
	var weights := PackedFloat64Array()
	var pairs := PackedInt64Array()
	for i in width * width:
		ids.append(i)
		places.append(Vector3(i % width, 0, i / width) * 16.0)
		weights.append(1.0)
	var mid := width * width
	for i in width * width:
		for other: int in [i + 1 if i % width + 1 < width else -1, i + width if i + width < width * width else -1]:
			if other < 0:
				continue
			ids.append(mid)
			places.append(places[i].lerp(places[other], 0.5))
			weights.append(rng.randf_range(0.5, 6.0))
			pairs.append_array(PackedInt64Array([i, mid, mid, other]))
			mid += 1
	pairs.append_array(PackedInt64Array([0, 1, 0, 0, 3, 999999]))  # a link twice over, to itself, to nothing
	for i in ids.size():
		by_call.add_point(ids[i], places[i], weights[i])
	for i in range(0, pairs.size(), 2):
		by_call.connect_points(pairs[i], pairs[i + 1])
	whole.add_points(ids, places, weights)
	whole.connect_pairs(pairs)
	copy.copy_from(whole)
	whole.add_points(ids, places.slice(1), weights)  # (lists that don't match add nothing)
	for phase in 3:
		for graph: Object in [by_call, whole, copy]:
			if phase == 1:
				# (a copy is its own graph: what's changed in one stays out of the others)
				for id in range(width * width, mid, 5):
					graph.set_point_weight_scale(id, 9.0)
			elif phase == 2:
				for id in range(width * width, mid, 11):
					graph.remove_point(id)
				graph.add_point(mid + 7, Vector3(8, 0, 8), 2.0)
				graph.connect_points(mid + 7, 0)
				graph.connect_points(mid + 7, 21)
		assert(whole.get_point_count() == by_call.get_point_count() and copy.get_point_count() == by_call.get_point_count())
		for q in 200:
			var a := rng.randi_range(0, mid + 7)
			var b := rng.randi_range(0, mid + 7)
			var expected: PackedInt64Array = by_call.get_id_path(a, b)
			assert(whole.get_id_path(a, b) == expected, "Handed over whole, the same graph")
			assert(copy.get_id_path(a, b) == expected, "and so is its copy")


class Plain extends AStar3D:
	func _estimate_cost(_from: int, _to: int) -> float:
		return 0.0


func test_cheap_links_still_route_by_the_cheapest_way_round() -> void:
	# Mid points as light as the map's road links (0.05), a few points with
	# three links or one, and edits: the search's distance estimate must never
	# overrate what's left, so every route costs what a plain search finds.
	assert(ClassDB.class_exists("RouteGraph"))
	var native: Object = ClassDB.instantiate("RouteGraph")
	var reference := Plain.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var width := 22
	for i in width * width:
		var p := Vector3(i % width, 0, i / width) * 16.0 + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
		for graph: Object in [reference, native]:
			graph.add_point(i, p, 1.0)
	var mid := width * width
	for i in width * width:
		for other: int in [i + 1 if i % width + 1 < width else -1, i + width if i + width < width * width else -1]:
			if other < 0:
				continue
			var p := reference.get_point_position(i).lerp(reference.get_point_position(other), rng.randf_range(0.3, 0.7))
			var weight := 0.05 if rng.randf() < 0.3 else rng.randf_range(0.05, 4.0)
			var third := rng.randf() < 0.05
			for graph: Object in [reference, native]:
				graph.add_point(mid, p, weight)
				graph.connect_points(i, mid)
				graph.connect_points(mid, other)
				if third:
					graph.connect_points(mid, (i + width + 1) % (width * width))
			mid += 1
	for phase in 5:
		if phase == 4:
			# Rescale adjacent points after edits and slot reuse. A point can
			# occur twice and also be a neighbour of another changed point.
			var plain: Object = ClassDB.instantiate("RouteGraph")
			plain.copy_from(native)
			var ids := PackedInt64Array()
			for id in range(0, mid + 2, 2):
				if reference.has_point(id):
					ids.append(id)
					ids.append(id)
					reference.set_point_weight_scale(id, reference.get_point_weight_scale(id) * 0.25)
			native.scale_from(plain, ids, 0.25)
			native.scale_from(plain, ids, 0.25)
		for graph: Object in [reference, native]:
			if phase == 1:
				for id in range(width * width, mid, 6):
					graph.set_point_weight_scale(id, 0.05)
			elif phase == 2:
				for id in range(0, width * width, 13):
					graph.set_point_weight_scale(id, 0.3)
			elif phase == 3:
				for id in range(width * width, mid, 10):
					graph.remove_point(id)
				graph.add_point(mid + 1, Vector3(40, 0, 40), 0.05)
				graph.connect_points(mid + 1, 5)
		var r2 := RandomNumberGenerator.new()
		r2.seed = 77 + phase
		for q in 250:
			var a := r2.randi_range(0, mid + 1)
			var b := r2.randi_range(0, mid + 1)
			if not reference.has_point(a) or not reference.has_point(b):
				continue
			var expected := reference.get_id_path(a, b)
			var actual: PackedInt64Array = native.get_id_path(a, b)
			assert(expected.is_empty() == actual.is_empty())
			if not actual.is_empty():
				assert(absf(cost(reference, expected) - cost(reference, actual)) < 0.001, "A route must still be the cheapest (phase %d)" % phase)


## A goal that only a few points link to, none of them the start's, has no
## way to it: the answer AStar3D gives, without going over the whole graph.
func test_a_goal_cut_off_from_the_start_has_no_route() -> void:
	var native: Object = ClassDB.instantiate("RouteGraph")
	var reference := AStar3D.new()
	var width := 30
	for graph: Object in [reference, native]:
		for i in width * width:
			graph.add_point(i, Vector3(i % width, 0, i / width) * 16.0, 1.0)
		for i in width * width:
			if i % width + 1 < width:
				graph.connect_points(i, i + 1)
			if i + width < width * width:
				graph.connect_points(i, i + width)
		# an island of `n` points in a chain, for n to either side of what's looked over at once
		var id := 5000
		for n: int in [1, 2, 7, 95, 96, 97, 200]:
			for k in n:
				graph.add_point(id + k, Vector3(1000 + k, 0, id), 1.0)
				if k > 0:
					graph.connect_points(id + k - 1, id + k)
			id += 1000
	for first: int in [5000, 6000, 7000, 8000, 9000, 10000, 11000]:
		for query: Vector2i in [Vector2i(3, first), Vector2i(first, 3), Vector2i(first, first), Vector2i(first, 5000), Vector2i(444, first)]:
			var expected := reference.get_id_path(query.x, query.y)
			var actual: PackedInt64Array = native.get_id_path(query.x, query.y)
			assert(actual == expected, "%d to %d: %s, not %s" % [query.x, query.y, actual, expected])
	for last: int in [7006, 8094, 9095, 10096, 11199]:
		var first := last / 1000 * 1000
		assert(native.get_id_path(first, last).size() == last - first + 1, "along an island")
		assert(native.get_id_path(last, first).size() == last - first + 1, "and back")
	assert(not native.get_id_path(0, width * width - 1).is_empty(), "and across the mainland")
