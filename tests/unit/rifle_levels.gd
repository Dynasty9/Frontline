extends UnitTest
## The rifle a man carries up close has lighter versions for when he is further
## off (RifleMagazine._levels), and each stays as near the full one as it says:
## the renderer draws it as soon as that much is under a pixel or so.

const RifleMagazine := preload("res://scripts/game/soldiers/rifle_magazine.gd")


func _rifle() -> ArrayMesh:
	var root := preload("res://scripts/game/soldiers/rifle_asset.gd").instantiate()
	var mesh: ArrayMesh = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	root.free()
	return mesh


## How far `p` is from the nearest of the triangles in `tris`, up to `cap`.
static func _stray(p: Vector3, v: PackedVector3Array, tris: PackedInt32Array, boxes: Array[AABB], cap: float) -> float:
	var best := cap
	for t in boxes.size():
		if not boxes[t].grow(best).has_point(p):
			continue
		var a := v[tris[t * 3]]
		var b := v[tris[t * 3 + 1]]
		var c := v[tris[t * 3 + 2]]
		var n := (b - a).cross(c - a)
		var inside := false
		if n.length_squared() > 1e-18:
			n = n.normalized()
			var q := p - n * n.dot(p - a)
			inside = n.dot((b - a).cross(q - a)) >= 0.0 and n.dot((c - b).cross(q - b)) >= 0.0 and n.dot((a - c).cross(q - c)) >= 0.0
			if inside:
				best = minf(best, p.distance_to(q))
		if not inside:
			for edge: Array in [[a, b], [b, c], [c, a]]:
				best = minf(best, p.distance_to(Geometry3D.get_closest_point_to_segment(p, edge[0] as Vector3, edge[1] as Vector3)))
	return best


func test_the_rifle_has_lighter_versions_true_to_it() -> void:
	if InfantryAssets.gameplay_model.is_empty():
		return  # (no animated character here, and so no rifle of his)
	RifleMagazine._split(_rifle())
	var rifle := RifleMagazine.body_mesh
	var arrays := rifle.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var levels := MergeLods.engine_lods(rifle, 0)
	check(not levels.is_empty(), "the rifle has lighter versions")
	var last := full.size()
	for level: Array in levels:
		var said: float = level[0]
		var tris: PackedInt32Array = level[1]
		check(tris.size() < last, "each version is lighter than the one before")
		last = tris.size()
		var boxes: Array[AABB] = []
		for t in range(0, tris.size(), 3):
			boxes.append(AABB(v[tris[t]], Vector3.ZERO).expand(v[tris[t + 1]]).expand(v[tris[t + 2]]))
		var worst := 0.0
		var done := {}
		for index in full:
			if not done.has(v[index]):
				done[v[index]] = true
				worst = maxf(worst, _stray(v[index], v, tris, boxes, said * 2.0))
		check(worst <= said, "a version said to be %.4f m off is %.4f" % [said, worst])
	check(last * 10 < full.size(), "the lightest is under a tenth of the full one")
