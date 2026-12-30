extends UnitTest
## Men are dressed by side and trade in items of their own (SoldierGear), over
## the character cut down to his uniform.

const Assets := preload("res://scripts/autoload/infantry_assets.gd")
const HEADS: Array[String] = ["head_a", "head_b", "head_c", "balaclava", "shemagh"]
const VESTS: Array[String] = ["carrier", "flak_vest", "chest_rig"]
const PACKS: Array[String] = ["pack", "rucksack"]


## Every outfit there is: [unit, side, what's worn].
func _outfits() -> Array:
	var out := []
	for unit: String in Defs.UNITS:
		for team in 2:
			if int((Defs.UNITS[unit] as Dictionary).team) in [team, -1]:
				for way in SoldierGear.WAYS:
					out.append([unit, team, SoldierGear.outfit(unit, team, way)])
	return out


func _worn_of(worn: Dictionary, kind: Array[String]) -> int:
	return kind.filter(func(called: String) -> bool: return worn.has(called)).size()


func test_everyone_has_one_head_and_one_vest() -> void:
	for each: Array in _outfits():
		eq(_worn_of(each[2], HEADS), 1, "%s of side %d has one head" % [each[0], each[1]])
		eq(_worn_of(each[2], VESTS), 1, "%s of side %d has one vest or rig" % [each[0], each[1]])


func test_nobody_wears_a_pack_where_something_else_is_carried() -> void:
	for each: Array in _outfits():
		var u: Dictionary = Defs.UNITS[each[0]]
		if u.has("rockets") or u.has("manpads") or u.has("mortar") or u.has("engineer") or u.has("medic"):
			eq(_worn_of(each[2], PACKS), 0, "%s has his back free" % each[0])


func test_the_sides_are_told_apart_and_a_man_keeps_his_outfit() -> void:
	for way in SoldierGear.WAYS:
		check(SoldierGear.outfit("rifleman", 0, way).has("carrier"), "the Coalition wears plate carriers")
		check(not SoldierGear.outfit("fighter", 1, way).has("carrier"), "the Rebels don't")
		eq(SoldierGear.outfit("fighter", 1, way), SoldierGear.outfit("fighter", 1, way + SoldierGear.WAYS), "the same outfit comes round again")
	var seen := {}
	for way in SoldierGear.WAYS:
		seen[str(SoldierGear.outfit("fighter", 1, way))] = true
	check(seen.size() >= 5, "fighters are dressed differently (%d ways)" % seen.size())


func _character() -> MeshInstance3D:
	var root := Assets.scene(Assets.SWAT).instantiate()
	var man: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	man.get_parent().remove_child(man)
	man.owner = null
	root.free()
	return man


func test_the_frame_he_came_with_is_gone() -> void:
	if InfantryAssets.gameplay_model != Assets.SWAT:
		return  # (no animated character here)
	var man := _character()
	var imported: ArrayMesh = man.mesh
	var body := SoldierGear.body_of(imported, man.skin)
	check(SoldierGear.body_of(imported, man.skin) == body, "he is cut down once")
	var before := 0
	var after := 0
	for s in imported.get_surface_count():
		before += imported.surface_get_array_index_len(s)
		after += body.surface_get_array_index_len(s)
		# (but for the vertex colours, which say what of him is trousers: PeriodDress)
		eq(body.surface_get_format(s) & ~Mesh.ARRAY_FORMAT_COLOR, imported.surface_get_format(s) & ~Mesh.ARRAY_FORMAT_COLOR, "his skin as it was")
		check(body.surface_get_material(s) == imported.surface_get_material(s), "in his own materials")
	check(after * 5 < before * 2, "under two fifths of him is left (%d of %d corners)" % [after, before])
	man.free()


func test_an_outfit_is_one_mesh_hung_on_his_bones() -> void:
	if InfantryAssets.gameplay_model != Assets.SWAT:
		return
	var man := _character()
	for each: Array in _outfits():
		for called: String in each[2]:
			check(not SoldierGear.item(called, man.skin).is_empty(), "%s is there to wear" % called)
	var worn := SoldierGear.outfit("gpmg_ag", 0, 3)
	var mesh := SoldierGear.mesh_of(worn, man.skin)
	check(SoldierGear.mesh_of(worn, man.skin) == mesh, "it is made once")
	eq(mesh.get_surface_count(), 1, "one draw")
	var arrays := mesh.surface_get_arrays(0)
	var pull: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var hung: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var astray := 0
	for i in range(0, pull.size(), 4):
		if absf(pull[i] + pull[i + 1] + pull[i + 2] + pull[i + 3] - 1.0) > 0.01:
			astray += 1
	eq(astray, 0, "every corner is carried whole")
	for i in range(0, hung.size(), 97):
		check(hung[i] >= 0 and hung[i] < man.skin.get_bind_count(), "by bones he has")
	var last := mesh.surface_get_array_index_len(0)
	check(last / 3 < 16000, "and light enough (%d triangles)" % (last / 3))
	var lods := MergeLods.engine_lods(mesh, 0)
	check(lods.size() >= 3, "with lighter versions (%d)" % lods.size())
	for level: Array in lods:
		check((level[1] as PackedInt32Array).size() < last, "each lighter than the one before")
		last = (level[1] as PackedInt32Array).size()
	man.free()
