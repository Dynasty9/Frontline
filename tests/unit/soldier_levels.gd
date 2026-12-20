extends UnitTest
## The soldier drawn in full has a lighter version for the middle distance
## (SoldierLevels), and each stays as near the full one as it says: the renderer
## draws it as soon as that much is under a pixel or two.

const SoldierLevels := preload("res://scripts/game/soldiers/soldier_levels.gd")
const JoinedLods := preload("res://scripts/game/rendering/joined_lods.gd")
const Assets := preload("res://scripts/autoload/infantry_assets.gd")
const CELL := 0.1


func _imported() -> ArrayMesh:
	var root := Assets.scene(Assets.SWAT).instantiate()
	var mesh: ArrayMesh = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	root.free()
	return mesh


## How far `p` is from the triangle a, b, c.
func _from_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-18:
		n = n.normalized()
		var q := p - n * n.dot(p - a)
		if n.dot((b - a).cross(q - a)) >= 0.0 and n.dot((c - b).cross(q - b)) >= 0.0 and n.dot((a - c).cross(q - c)) >= 0.0:
			return p.distance_to(q)
	var best := p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b))
	best = minf(best, p.distance_to(Geometry3D.get_closest_point_to_segment(p, b, c)))
	return minf(best, p.distance_to(Geometry3D.get_closest_point_to_segment(p, c, a)))


## The furthest any corner of `full` is from the triangles of `tris`, up to
## twice `said`. The triangles are sorted into cells they come within that of.
func _worst(v: PackedVector3Array, full: PackedInt32Array, tris: PackedInt32Array, said: float) -> float:
	var cells := {}
	for t in range(0, tris.size(), 3):
		var box := AABB(v[tris[t]], Vector3.ZERO).expand(v[tris[t + 1]]).expand(v[tris[t + 2]]).grow(said * 2.0)
		var lo := Vector3i((box.position / CELL).floor())
		var hi := Vector3i((box.end / CELL).floor())
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var key := Vector3i(x, y, z)
					if not cells.has(key):
						cells[key] = []
					(cells[key] as Array).append(t)
	var worst := 0.0
	var done := {}
	for index in full:
		var p := v[index]
		if done.has(p):
			continue
		done[p] = true
		var best := said * 2.0
		for t: int in cells.get(Vector3i((p / CELL).floor()), []):
			best = minf(best, _from_triangle(p, v[tris[t]], v[tris[t + 1]], v[tris[t + 2]]))
			if best <= worst:
				break  # (nearer than the furthest found already)
		worst = maxf(worst, best)
	return worst


func test_the_soldier_has_lighter_versions_true_to_him() -> void:
	if InfantryAssets.gameplay_model != Assets.SWAT:
		return  # (no animated character here)
	var imported := _imported()
	var man := SoldierLevels.of(imported)
	check(SoldierLevels.of(imported) == man, "he is made once")
	check(man.get_surface_count() == imported.get_surface_count(), "all of him is there")
	var light := 0
	var whole := 0
	for s in man.get_surface_count():
		check(man.surface_get_material(s) == imported.surface_get_material(s), "in his own materials")
		check(man.surface_get_format(s) == imported.surface_get_format(s), "with his skin")
		var arrays := man.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var last := full.size()
		for level: Array in MergeLods.engine_lods(man, s):
			var said: float = level[0]
			var tris: PackedInt32Array = level[1]
			check(tris.size() < last, "each version is lighter than the one before")
			last = tris.size()
			if said > 0.01:  # (the finest are the importer's own)
				var worst := _worst(v, full, tris, said)
				check(worst <= said, "a version said to be %.4f m off is %.4f" % [said, worst])
		whole += full.size()
		light += last
	check(light * 7 < whole, "his lightest is under a seventh of him (%d of %d corners)" % [light, whole])


## A sheet with a small plate off it: thinned far enough to lose the plate,
## it is kept.
func test_a_part_larger_than_the_error_is_kept() -> void:
	var places := PackedVector3Array([Vector3.ZERO, Vector3(0.2, 0, 0), Vector3(0, 0, 0.2), Vector3(5, 0, 0), Vector3(5.01, 0, 0), Vector3(5, 0, 0.01)])
	var finer := PackedInt32Array([0, 1, 2, 3, 4, 5])
	var part_of := JoinedLods._parts(finer, places.size())
	check(part_of[0] == part_of[2] and part_of[3] == part_of[5] and part_of[0] != part_of[3], "two separate parts")
	check(JoinedLods._dropped(finer, PackedInt32Array(), part_of, places, 0.05) == PackedInt32Array([0, 1, 2]), "the large part comes back, the speck doesn't")
	check(JoinedLods._dropped(finer, PackedInt32Array([0, 1, 2]), part_of, places, 0.005) == PackedInt32Array([3, 4, 5]), "only what was dropped comes back")
