extends UnitTest
## BevelMesh.profile: a side outline extruded across X with chamfered edges, the
## shape the crew-served guns' receivers, stocks and grips are cut to. Every face
## must be wound the way Godot draws front faces and lit from outside, however
## the outline was drawn round, or a part shows its inside.

## An L-shaped (concave) outline, as (z, y): a stock's comb and its swept toe.
const L_SHAPE := [Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.3, 0.05), Vector2(0.08, 0.05), Vector2(0.08, 0.15), Vector2(0.0, 0.15)]


## Each triangle of `mesh`: [a, b, c, the normal stored at a].
func _tris(mesh: Mesh) -> Array:
	var a: Array = mesh.get_meta(&"src")
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := []
	for t in range(0, ix.size(), 3):
		out.append([vs[ix[t]], vs[ix[t + 1]], vs[ix[t + 2]], ns[ix[t]]])
	return out


func _check_outward(mesh: Mesh, what: String) -> void:
	var centre := Vector3.ZERO
	var tris := _tris(mesh)
	for tri: Array in tris:
		centre += (tri[0] + tri[1] + tri[2]) / 3.0
	centre /= float(tris.size())
	var inward := 0
	var wound := 0
	for tri: Array in tris:
		var a: Vector3 = tri[0]
		var n: Vector3 = tri[3]
		# (Godot's front faces go clockwise seen from outside: the winding's
		# cross product points in, against the normal)
		if (tri[1] - a).cross(tri[2] - a).dot(n) > 0.0:
			wound += 1
		# a flat side or the band round the outline: lit from outside the part
		if absf(n.x) > 0.99 and n.dot((a + tri[1] + tri[2]) / 3.0 - centre) < 0.0:
			inward += 1
	eq(wound, 0, "%s: faces wound the wrong way" % what)
	eq(inward, 0, "%s: flat sides facing in" % what)


func test_faces_are_wound_and_lit_from_outside_either_way_round() -> void:
	var pts := PackedVector2Array(L_SHAPE)
	_check_outward(BevelMesh.profile(pts, 0.04, 0.004), "counter-clockwise outline")
	pts.reverse()
	_check_outward(BevelMesh.profile(pts, 0.05, 0.004), "clockwise outline")


func test_it_keeps_to_the_outline_and_width() -> void:
	var m := BevelMesh.profile(PackedVector2Array(L_SHAPE), 0.04, 0.004)
	var box := AABB()
	var first := true
	for tri: Array in _tris(m):
		for k in 3:
			if first:
				box = AABB(tri[k], Vector3.ZERO)
				first = false
			else:
				box = box.expand(tri[k])
	check(box.size.is_equal_approx(Vector3(0.04, 0.15, 0.3)), "spans its width, height and length (%s)" % box.size)


func test_the_same_shape_is_made_once() -> void:
	var first := BevelMesh.profile(PackedVector2Array(L_SHAPE), 0.04, 0.004)
	var again := BevelMesh.profile(PackedVector2Array(L_SHAPE), 0.04, 0.004)
	check(first == again, "cached by shape")
