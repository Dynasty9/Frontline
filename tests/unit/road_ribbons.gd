extends UnitTest
## A kind of road's ribbons (RoadRibbons.road_arrays): written into arrays
## sized for them, row by row, they must come out as the panels laid one
## vertex at a time did, so the roads look the same.


## The ribbons as they were laid before: a panel at a time, a vertex at a
## time, every corner measured against every bridge afresh.
func _laid_one_by_one(polys: Array, team: int, wides: Array, bridges: Array) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road_hw := 2.9 if team == 2 else 2.4
	var y := Vector3(0, 0.02 if team == 2 else 0.026 + team * 0.004, 0)
	var any := false
	for poly: Variant in polys:
		var pts := RoadRibbons._points(poly)
		if pts.size() < 2:
			continue
		var k := RoadRibbons._Kerbs.new(pts, road_hw, y, wides)
		for i in pts.size() - 1:
			for strip in 8:
				var u0 := float(strip) / 8.0
				var u1 := float(strip + 1) / 8.0
				var e0 := 1.5 / (k.halves[i] * 2.0)
				var e1 := 1.5 / (k.halves[i + 1] * 2.0)
				var q: Array[Vector3] = [k.lefts[i].lerp(k.rights[i], u0), k.lefts[i].lerp(k.rights[i], u1), k.lefts[i + 1].lerp(k.rights[i + 1], u1), k.lefts[i + 1].lerp(k.rights[i + 1], u0)]
				var uv: Array[Vector2] = [Vector2(lerpf(-e0, 1.0 + e0, u0), k.vs[i]), Vector2(lerpf(-e0, 1.0 + e0, u1), k.vs[i]), Vector2(lerpf(-e1, 1.0 + e1, u1), k.vs[i + 1]), Vector2(lerpf(-e1, 1.0 + e1, u0), k.vs[i + 1])]
				var wide: Array[float] = [k.halves[i] * 2.0, k.halves[i] * 2.0, k.halves[i + 1] * 2.0, k.halves[i + 1] * 2.0]
				for idx: int in RoadRibbons.ROAD_QUAD:
					st.set_normal(Vector3.UP)
					st.set_uv(uv[idx])
					st.set_uv2(Vector2(_deck_distance(q[idx], bridges), wide[idx]))
					st.add_vertex(q[idx])
					any = true
	return st.commit_to_arrays() if any else []


func _deck_distance(p: Vector3, bridges: Array) -> float:
	var distance := 10000.0
	for bridge: Array in bridges:
		var a: Vector3 = bridge[0]
		var b: Vector3 = bridge[1]
		var axis := Defs.flat(b - a)
		var length := axis.length()
		if length < 0.001:
			continue
		axis /= length
		var offset := p - (a + b) * 0.5
		var across := absf(offset.dot(axis.cross(Vector3.UP))) - float(bridge[2])
		var along := absf(offset.dot(axis)) - length * 0.5
		distance = minf(distance, maxf(across, along))
	return distance


func _same(a: Array, b: Array, what: String) -> void:
	eq(a.size(), b.size(), what + ": as many arrays")
	for i in mini(a.size(), b.size()):
		eq(typeof(a[i]), typeof(b[i]), "%s: array %d of the same kind" % [what, i])
		if typeof(a[i]) == typeof(b[i]):
			check(a[i] == b[i], "%s: array %d the same to the last bit" % [what, i])


func test_ribbons_come_out_as_they_were_laid_one_by_one() -> void:
	# two supply routes, one bending through a crossing and over a bridge,
	# a short one, a stub too short to lay, and a main street through town
	var routes: Array = [
		PackedVector3Array([Vector3(-120, 0, -40), Vector3(-60, 0, -35), Vector3(-10, 0, 0), Vector3(0, 0, 0.1), Vector3(30, 0, 50), Vector3(31, 0, 90)]),
		PackedVector3Array([Vector3(200, 0, 10), Vector3(140, 0, 12)]),
		PackedVector3Array([Vector3(5, 0, 5)]),
	]
	var bridges: Array = [[Vector3(-20, 1, -8), Vector3(-2, 1, 4), 3.5], [Vector3(50, 0, 50), Vector3(50, 0, 50), 2.0], [Vector3(150, 2, 0), Vector3(150, 2, 30), 4.0]]
	var wides: Array = [["street_wide", Vector3(-60, 0, -36), 0.08, Vector3(40, 0, 9)]]
	for team in 3:
		_same(RoadRibbons.road_arrays(routes, team, wides if team == 2 else [], bridges), _laid_one_by_one(routes, team, wides if team == 2 else [], bridges), "side %d" % team)
	_same(RoadRibbons.road_arrays(routes, 1, [], []), _laid_one_by_one(routes, 1, [], []), "no bridges")
	eq(RoadRibbons.road_arrays([routes[2]], 0, [], bridges), [], "a road of one point lays nothing")
	eq(RoadRibbons.road_arrays([], 0, [], bridges), [], "nor do no roads")


func test_a_deck_is_measured_as_before() -> void:
	var bridges: Array = [[Vector3(-20, 1, -8), Vector3(-2, 1, 4), 3.5], [Vector3(9, 0, 9), Vector3(9, 0, 9), 1.0]]
	for p: Vector3 in [Vector3(-11, 0, -2), Vector3(40, 0, 3), Vector3(-25, 3, -12)]:
		eq(RoadRibbons.deck_distance(p, bridges), _deck_distance(p, bridges), "at %s" % p)
	eq(RoadRibbons.deck_distance(Vector3.ZERO, []), 10000.0, "far from any deck where there are none")
