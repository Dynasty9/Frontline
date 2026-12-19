extends UnitTest
## A sandbag wall's shadow is cast by the same bags in a lighter version, and
## the bags step down their levels of detail by the size they're laid at
## (SandbagWalls), on a wall built and on a copy of one.


func test_a_wall_casts_a_lighter_shadow_from_the_same_bags() -> void:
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
	check(model.get_child_count() == 1, "%s: one wall" % which)
	var wall := model.get_child(0) as MultiMeshInstance3D
	check(wall.multimesh.instance_count > 20, "%s: laid bag by bag" % which)
	check(wall.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: the bags seen cast nothing" % which)
	check(wall.lod_bias > 0.3 and wall.lod_bias < 1.0, "%s: judged by the size a bag is laid at, not the metre its mesh is" % which)
	check(wall.get_child_count() == 1, "%s: one shadow" % which)
	var shade := wall.get_child(0) as MultiMeshInstance3D
	check(shade.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "%s: the shadow is only a shadow" % which)
	check(shade.multimesh == wall.multimesh, "%s: cast by the same bags" % which)
	check(shade.lod_bias < wall.lod_bias, "%s: in a lighter version" % which)
	check(shade.transform == Transform3D.IDENTITY, "%s: where the wall stands" % which)
