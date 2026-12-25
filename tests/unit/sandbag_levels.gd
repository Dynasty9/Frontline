extends UnitTest
## A sandbag wall and its shadow step down their levels of detail by the size
## the bags are laid at, not the metre their mesh is (SandbagWalls.widest), on
## a wall built and on a copy of one.


func test_bags_are_judged_by_the_size_they_are_laid_at() -> void:
	var works := Structure.new()
	works.team = 0
	works.skind = StructureKind.SANDBAGS
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var model := Node3D.new()
	SandbagWalls.lay(works, [{"p": Vector3(0.0, 0.5, 0.0), "s": Vector3(4.0, 1.0, 0.8), "r": 0.0}], rng, model)
	_check_wall(model, "built")
	var copy := Mats.copy_tree(model)
	_check_wall(copy, "copied")
	copy.free()
	model.free()
	works.free()


func _check_wall(model: Node3D, which: String) -> void:
	var wall := model.get_child(0) as MultiMeshInstance3D
	check(wall.lod_bias > 0.3 and wall.lod_bias < 1.0, "%s: the bags are judged by their own size" % which)
	var twin := wall.get_child(0) as MultiMeshInstance3D
	near(twin.lod_bias, wall.lod_bias * ShadowProxies.SHADOW_LOD_BIAS, 0.001, "%s: and so is their shadow" % which)


func test_the_widest_bag_is_the_longest_side_of_any() -> void:
	var bags: Array[Transform3D] = [
		Transform3D(Basis.from_scale(Vector3(0.5, 0.2, 0.4)), Vector3.ZERO),
		Transform3D(Basis(Vector3.UP, 1.0) * Basis.from_scale(Vector3(0.3, 0.2, 0.7)), Vector3(3.0, 0.0, 0.0)),
	]
	near(SandbagWalls.widest(bags), 0.7, 0.001, "the longest side")
