extends UnitTest
## The loose clods on a trench's spoil (TrenchClods): where they lie, how big
## they are, and that they're the same each time the bank is made.


func _bank() -> Array[Array]:
	var rings: Array[Array] = []
	for r in TrenchNet.SPOIL_ACROSS.size():
		var line: Array = []
		for i in 41:
			line.append(Vector3(i * 0.25, 0.2, TrenchNet.SPOIL_ACROSS[r] * 1.5))
		rings.append(line)
	return rings


func test_clods_lie_on_the_bank_the_same_each_time() -> void:
	var patches := {}
	TrenchClods.strew(patches, _bank(), TrenchNet.SPOIL_ACROSS)
	check(patches.size() >= 2, "kept by patches, so that only those close by are drawn")
	var all := 0
	for patch: Vector2i in patches:
		for at: Transform3D in patches[patch]:
			all += 1
			check(at.origin.z >= 0.0 and at.origin.z <= TrenchClods.TO * 1.5 + 0.01, "on the bare part of the heap")
			check(at.basis.get_scale().x <= TrenchClods.BIG + 0.001, "none bigger than a fist")
	check(all > 200, "a bank ten metres long is strewn with them (%d)" % all)
	var again := {}
	TrenchClods.strew(again, _bank(), TrenchNet.SPOIL_ACROSS)
	check(patches == again, "the same clods in the same places")


func test_clods_are_only_for_close_by() -> void:
	var patches := {}
	TrenchClods.strew(patches, _bank(), TrenchNet.SPOIL_ACROSS)
	for node in TrenchClods.nodes(patches, null):
		near(node.visibility_range_end, TrenchClods.SEEN, 0.001, "gone further off")
		check(ModelLod.has_levels((node as MultiMeshInstance3D).multimesh.mesh), "and lighter before that")
		node.free()
