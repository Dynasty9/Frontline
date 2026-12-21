extends UnitTest
## The danger maps (Rules._danger_maps) tell the route graphs which clusters
## any threat reaches, so HNav.set_danger compares only those (and the ones
## hot last time) with the old map. That holds only if `hot` names every
## cluster above nought, each once, and the weights come out as a pass over
## every cluster gave them. A cluster's points are then weighed in one native
## call, which must leave the graph as a call for each point did.


## Rules._threat as it was before: every cluster centre a Vector3.
func _threat_before(dm: PackedFloat32Array, p: Vector3, r: float, w: float) -> void:
	var cs := float(HNav.C)
	var hh := MapDims.HALF
	var x0 := clampi(floori((p.x + hh - r) / cs), 0, HNav.NC - 1)
	var x1 := clampi(floori((p.x + hh + r) / cs), 0, HNav.NC - 1)
	var z0 := clampi(floori((p.z + hh - r) / cs), 0, HNav.NC - 1)
	var z1 := clampi(floori((p.z + hh + r) / cs), 0, HNav.NC - 1)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var c := Vector3(cx * cs - hh + cs * 0.5, 0, cz * cs - hh + cs * 0.5)
			var d := Vector3(c.x - p.x, 0.0, c.z - p.z).length()
			if d < r:
				dm[cz * HNav.NC + cx] += w * (1.0 - 0.5 * d / r)


func test_every_hot_cluster_listed_once_and_the_map_bit_for_bit_the_same() -> void:
	var rules := Rules.new(World.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var n := HNav.NC * HNav.NC
	var span := MapDims.HALF
	for trial in 20:
		var dm := PackedFloat32Array()
		dm.resize(n)
		var was := PackedFloat32Array()
		was.resize(n)
		var hot := PackedInt32Array()
		for i in rng.randi_range(0, 60):
			# (some right at the map's edge, where the reach is clipped)
			var p := Vector3(rng.randf_range(-span, span), rng.randf_range(0.0, 20.0), rng.randf_range(-span, span))
			if i % 7 == 0:
				p.x = span - rng.randf_range(0.0, 10.0)
			var r: float = [42.0, 55.0, 60.0, 130.0][rng.randi_range(0, 3)]
			var w := rng.randf_range(0.5, 8.0)
			rules._threat(dm, hot, p, r, w)
			_threat_before(was, p, r, w)
		eq(dm, was, "trial %d: the same map" % trial)
		var listed := {}
		for ci in hot:
			check(not listed.has(ci), "trial %d: cluster %d listed twice" % [trial, ci])
			listed[ci] = true
		var above := 0
		for ci in n:
			if dm[ci] != 0.0:
				above += 1
				check(listed.has(ci), "trial %d: cluster %d is hot but not listed" % [trial, ci])
		eq(listed.size(), above, "trial %d: only hot clusters listed" % trial)


## HNav._danger_cell as it was before: a call for every point.
func _weigh_one_by_one(h: HNav, team: int, old: PackedFloat32Array, values: PackedFloat32Array) -> void:
	for ci in HNav.NCC:
		if absf(old[ci] - values[ci]) < 0.05:
			continue
		var f := 1.0 + values[ci]
		for id: int in h.cl_nodes[ci]:
			h.g_team[team].set_point_weight_scale(id, f)
		for m: int in h.cl_mids[ci]:
			h.g_team[team].set_point_weight_scale(m, float(h.node_base[m]) * f)


func test_a_cluster_weighed_whole_is_weighed_as_point_by_point() -> void:
	assert(ClassDB.class_exists("RouteGraph"))
	MapDims.N = 96
	MapDims.HALF = 48.0
	Nav.N = 96
	Nav.H = 48.0
	HNav.C = 16
	HNav.NC = 6
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var whole := Nav.new()
	var single := Nav.new()
	# rough ground: walls to go round and cells of every weight, so the links
	# of a cluster all differ
	for i in 2600:
		var c := Vector2i(rng.randi_range(0, 95), rng.randi_range(0, 95))
		var solid := rng.randf() < 0.35
		var weight := rng.randf_range(0.3, 4.0)
		for nav: Nav in [whole, single] as Array[Nav]:
			nav.inf.set_point_solid(c, solid)
			nav.inf.set_point_weight_scale(c, weight)
			nav.hnav_i.mark_dirty(c)
	var a: HNav = whole.hnav_i
	var b: HNav = single.hnav_i
	a.build()
	b.build()
	check(a.node_base == b.node_base and a.node_base.size() > 200, "The same links on both (%d)" % a.node_base.size())
	var calm := PackedFloat32Array()
	calm.resize(HNav.NCC)
	var was: Array[PackedFloat32Array] = [calm, calm]
	var routes := 0
	var wary := 0
	for turn in 12:
		for t in 2:
			var dm := PackedFloat32Array()
			dm.resize(HNav.NCC)
			if turn % 5 != 4:  # (and now and then nobody is in sight)
				for i in rng.randi_range(1, 20):
					dm[rng.randi_range(0, HNav.NCC - 1)] = rng.randf_range(0.0, 4.0)
			a.set_danger(t, dm)
			_weigh_one_by_one(b, t, was[t], dm)
			b.danger[t] = dm
			was[t] = dm
		for g in 3:
			for id: int in a.node_cl:
				if a.graphs[g].get_point_weight_scale(id) != b.graphs[g].get_point_weight_scale(id):
					check(false, "turn %d: point %d of graph %d weighs something else" % [turn, id, g])
					return
		for q in 30:
			var from := Vector2i(rng.randi_range(0, 95), rng.randi_range(0, 95))
			var to := Vector2i(rng.randi_range(0, 95), rng.randi_range(0, 95))
			if whole.inf.is_point_solid(from) or whole.inf.is_point_solid(to):
				continue
			var careful := a.route(from, to, q % 2, 1.0)
			eq(careful, b.route(from, to, q % 2, 1.0), "turn %d: the same careful route" % turn)
			routes += 1
			if careful != a.route(from, to, -1, 0.0):
				wary += 1
	check(routes > 100 and wary > 10, "Routes were compared (%d), some led round the danger (%d)" % [routes, wary])
	# A rebuilt cluster picks up even a change smaller than the threshold.
	# Its mids must scale from the plain graph, including on a second refresh.
	for delta: float in [0.02, 0.01]:
		for ci in HNav.NCC:
			for t in 2:
				a.danger[t][ci] += delta
			a._fresh_danger(ci)
			for t in 2:
				var factor := 1.0 + float(a.danger[t][ci])
				for id: int in a.cl_mids[ci]:
					eq(a.g_team[t].get_point_weight_scale(id), float(a.node_base[id]) * factor, "refreshed mid %d on side %d" % [id, t])


func test_batch_threats_keep_float_rounding_and_first_touch_order() -> void:
	var costs: RefCounted = ClassDB.instantiate("ClusterCosts")
	var w := World.new()
	var rules := Rules.new(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 912
	for count: int in [0, 1, 200]:
		var points := PackedVector4Array()
		var hot := PackedInt32Array()
		var dm := PackedFloat32Array()
		dm.resize(HNav.NC * HNav.NC)
		for i in count:
			var span := MapDims.HALF
			var x := span if i % 4 == 0 else rng.randf_range(-span, span)
			var z := rng.randf_range(-span, span)
			var r: float = [42.0, 55.0, 60.0][i % 3]
			var weight := float(1 + i % 3)
			var p := Vector3(x, 0, z)
			points.append(Vector4(p.x, p.z, r, weight))
			rules._threat(dm, hot, p, r, weight)
		var field: Array = costs.threat_map(points, HNav.NC, HNav.C, MapDims.HALF)
		eq(field[0], dm, "same uncapped weights for %d threats" % count)
		eq(field[1], hot, "same order for %d threats" % count)
	w.free()
