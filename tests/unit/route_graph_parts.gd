extends UnitTest
## RouteGraph skips a search it knows would find no way: once a search has
## found none since the links last changed, it works out which parts of the
## graph have a way between them, and a route whose two ends lie in different
## parts comes back empty unsearched. (Men cut off by a fallen bridge had the
## whole graph searched, ~5 ms each, several a tick.) The answers must be the
## ones a search gives, and the parts forgotten as soon as a link changes.


func _graph() -> RefCounted:
	return ClassDB.instantiate("RouteGraph")


## Two strings of points along x, at z = 0 and z = 20, not joined.
func _two_banks(g: RefCounted) -> void:
	for bank in 2:
		for i in 10:
			var id := bank * 100 + i
			g.call("add_point", id, Vector3(i * 10.0, 0.0, bank * 20.0), 1.0)
			if i > 0:
				g.call("connect_points", id - 1, id)


func _route(g: RefCounted, others: Array, a: int, b: int) -> PackedInt64Array:
	var pa: Vector3 = g.call("get_point_position", a)
	var pb: Vector3 = g.call("get_point_position", b)
	return g.call("path_between", pa + Vector3(0.0, 0.0, 1.0), pb + Vector3(0.0, 0.0, 1.0),
		PackedInt64Array([a]), PackedFloat64Array([1.0]), 1.0,
		PackedInt64Array([b]), PackedFloat64Array([1.0]), 1.0,
		-1.0, others[0], others[1])


func test_a_route_across_unjoined_parts_is_empty_and_the_parts_follow_the_links() -> void:
	if not ClassDB.class_exists("RouteGraph"):
		check(false, "RouteGraph missing from the native library")
		return
	var g := _graph()
	var others := [_graph(), _graph()]
	_two_banks(g)
	check(_route(g, others, 0, 109).is_empty(), "no way across: the first search finds none")
	check(_route(g, others, 0, 109).is_empty(), "nor the second (from the parts)")
	check(_route(g, others, 2, 108).is_empty(), "nor another between the two")
	check(not _route(g, others, 0, 9).is_empty(), "a way along one bank is still found")
	check(not _route(g, others, 101, 107).is_empty(), "and along the other")
	g.call("connect_points", 5, 105)  # (a bridge)
	check(not _route(g, others, 0, 109).is_empty(), "a new link is seen at once: the way across is found")
	g.call("remove_point", 105)
	check(_route(g, others, 0, 109).is_empty(), "the bridge gone, no way again")
	check(_route(g, others, 0, 109).is_empty(), "and still none from the parts")
	check(not _route(g, others, 0, 9).is_empty(), "the near bank's end still reached")


func test_random_graphs_give_the_searchs_answers() -> void:
	if not ClassDB.class_exists("RouteGraph"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mismatches := 0
	for trial in 6:
		# the same random graph twice: one asked a route at a time with a link
		# changed before each (so its parts are never known), one asked them all
		var g := _graph()
		var fresh := _graph()
		var others := [_graph(), _graph()]
		var others2 := [_graph(), _graph()]
		var n := 120
		for i in n:
			var p := Vector3(rng.randf_range(0.0, 400.0), 0.0, rng.randf_range(0.0, 400.0))
			var w := rng.randf_range(0.5, 3.0)
			g.call("add_point", i, p, w)
			fresh.call("add_point", i, p, w)
		for k in 110:
			var a := rng.randi_range(0, n - 1)
			var b := rng.randi_range(0, n - 1)
			g.call("connect_points", a, b)
			fresh.call("connect_points", a, b)
		for q in 60:
			var a := rng.randi_range(0, n - 1)
			var b := rng.randi_range(0, n - 1)
			var got := _route(g, others, a, b)
			# (a point added and taken out again: links changed, parts unknown)
			fresh.call("add_point", 9999, Vector3.ZERO, 1.0)
			fresh.call("remove_point", 9999)
			var want := _route(fresh, others2, a, b)
			if got.is_empty() != want.is_empty():
				mismatches += 1
	check(mismatches == 0, "no way where the search finds none, a way where it finds one (%d differ)" % mismatches)
