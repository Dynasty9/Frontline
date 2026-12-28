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


## The body his shadow is cast by is his own, lighter: as near him as its
## versions say, and hung on the same bones.
func test_his_shadow_is_cast_by_a_lighter_body_on_the_same_bones() -> void:
	if InfantryAssets.gameplay_model != Assets.SWAT:
		return
	var man := SoldierLevels.of(_imported())
	var cast := SoldierLevels.shadow_mesh(man)
	check(SoldierLevels.shadow_mesh(man) == cast, "it is made once")
	eq(cast.get_surface_count(), 1, "one draw for each shadow map")
	var full := PackedInt32Array()
	var v := PackedVector3Array()
	var hung := {}  # a place -> the bones and weights of each corner there
	for s in man.get_surface_count():
		var arrays := man.surface_get_arrays(s)
		var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each := bones.size() / places.size()
		for i in places.size():
			if not hung.has(places[i]):
				hung[places[i]] = []
			(hung[places[i]] as Array).append([bones.slice(i * each, (i + 1) * each), weights.slice(i * each, (i + 1) * each)])
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			full.append(v.size() + index)
		v.append_array(places)
	var own := cast.surface_get_arrays(0)
	var corners: PackedVector3Array = own[Mesh.ARRAY_VERTEX]
	var own_bones: PackedInt32Array = own[Mesh.ARRAY_BONES]
	var own_weights: PackedFloat32Array = own[Mesh.ARRAY_WEIGHTS]
	var own_each := own_bones.size() / corners.size()
	eq(own_each, SoldierLevels.SHADOW_BONES, "each corner follows the bones that pull it most")
	var astray := 0
	for i in corners.size():
		var found := false
		for his: Array in hung.get(corners[i], []):
			var fits := true
			for k in own_each:
				var pulled := own_weights[i * own_each + k]
				fits = fits and (pulled < 0.001 or own_bones[i * own_each + k] == his[0][k]) and absf(pulled - float(his[1][k])) < 0.1
			found = found or fits
		if not found:
			astray += 1
	eq(astray, 0, "every corner is one of his, hung as he is")
	check(corners.size() * 3 < v.size(), "with under a third of his corners to pose (%d of %d)" % [corners.size(), v.size()])
	var last := (own[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	check(last * 3 < full.size(), "its fullest is under a third of him (%d of %d corners)" % [last, full.size()])
	# (the corners of both in one list, his first)
	var both := v.duplicate()
	both.append_array(corners)
	var checked := 0
	for level: Array in MergeLods.engine_lods(cast, 0):
		var tris: PackedInt32Array = level[1]
		check(tris.size() < last, "each version is lighter than the one before")
		last = tris.size()
		if float(level[0]) > 0.02:
			for t in tris.size():
				tris[t] += v.size()
			var worst := _worst(both, full, tris, level[0])
			check(worst <= float(level[0]), "a version said to be %.4f m off is %.4f" % [level[0], worst])
			checked += 1
	check(checked >= 2, "it has coarse versions (%d)" % checked)


func test_only_the_lighter_body_casts() -> void:
	if InfantryAssets.gameplay_model != Assets.SWAT:
		return
	var world := World.new()
	var model := SoldierModel.new()
	model.host_world = world
	add_child(model)
	model.build("rifleman", 0, 7)
	var skeleton := model.skinned.skeleton
	var kit := model.skinned.kit
	var caster := skeleton.get_node("ShadowProxy") as MeshInstance3D
	var parts := skeleton.find_children("*", "MeshInstance3D", false, false)
	eq(parts.size(), 3, "he, the body that casts for him and what he wears")
	parts.erase(kit)
	parts.erase(caster)
	var man: MeshInstance3D = parts[0]
	eq(man.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "he casts nothing himself")
	eq(caster.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "what casts for him is never seen")
	eq(caster.mesh, SoldierLevels.shadow_mesh(man.mesh), "it is his shape")
	eq(caster.skin, man.skin, "hung on his bones")
	eq(caster.get_node(caster.skeleton), man.get_node(man.skeleton), "and posed with him")
	eq(caster.global_transform, man.global_transform, "where he stands")
	check(caster.lod_bias < man.lod_bias, "and steps down its versions sooner")
	model.free()
	world.free()
