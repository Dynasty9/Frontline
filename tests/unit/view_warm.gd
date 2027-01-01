extends UnitTest
## What any battle's view needs and none of it hangs on the battle is got
## ready while the menu is up (GameScripts.warm_view): the files the view
## reads the first time, and the opening convoys' truck models.


func test_the_files_a_view_reads_are_all_there() -> void:
	var paths := World.view_assets()
	for path: String in paths:
		check(ResourceLoader.exists(path), "A view's file must exist: %s" % path)
	for suffix: String in Atmosphere.MATERIAL_SETS:
		var layers := Atmosphere.material_paths(suffix)
		eq(layers.size(), 13, "the ground's material layers (%s)" % suffix)
		for path: String in layers:
			check(path in paths, "The ground's material must be read ahead: %s" % path)
	if not InfantryAssets.gameplay_model.is_empty():
		check(InfantryAssets.gameplay_model in paths, "The infantry's character must be read ahead")
		var clips := SoldierModel.clip_files()
		check(clips.size() > 5, "A rifleman's clips are listed (%d)" % clips.size())
		for path: String in clips:
			check(path in paths, "A rifleman's clip must be read ahead: %s" % path)


## A picture a script preloads is held by every process that compiles it, a
## battle's host too, which draws nothing (Pictures).
func test_pictures_are_read_only_for_a_view() -> void:
	var asked := RegEx.create_from_string("(preload|Pictures\\.of)\\(\"(res://assets/[^\"]+\\.(png|jpg|webp|hdr))\"")
	var seen := 0
	var folders: Array[String] = ["res://scripts/game"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			for m in asked.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
				seen += 1
				check(m.get_string(1) != "preload", "%s preloads %s: ask Pictures.of for it" % [file, m.get_string(2)])
				check(m.get_string(2) in Pictures.FILES, "Pictures.FILES must list %s (%s)" % [m.get_string(2), file])
	check(seen > 30, "Only %d pictures asked for: the search is broken" % seen)
	var paths := World.view_assets()
	for path in Pictures.FILES:
		check(path in paths, "A picture must be read ahead: %s" % path)


func test_the_menu_gets_a_battles_view_ready() -> void:
	VehicleModels.clear_spares()
	GameScripts._assets = PackedStringArray()
	GameScripts._asked = 0
	GameScripts._held.clear()
	GameScripts._assets_done = false
	check(GameScripts.compiled(), "The game's classes are compiled in a unit run")
	var frames := 0
	while (not GameScripts._assets_done or not VehicleModels.spares_ready()) and frames < 6000:
		GameScripts.warm_view(20000)
		await get_tree().process_frame
		frames += 1
	check(GameScripts._assets_done, "Every file must be read in the end (%d of %d asked for)" % [GameScripts._asked, GameScripts._assets.size()])
	for path: String in World.view_assets():
		check(GameScripts._held.get(path) != null, "A file read ahead must be held till a battle takes it: %s" % path)
	# three trucks a side, there for the opening convoys to take
	for side in 2:
		eq((VehicleModels._spares.get("truck/%d" % side, []) as Array).size(), 3, "spare trucks, side %d" % side)
		var spare := VehicleModels.take_spare("truck", side)
		check(spare != null and is_instance_valid(spare.root), "A convoy takes a truck built ahead (side %d)" % side)
		if spare != null and is_instance_valid(spare.root):
			spare.root.free()
	print("VIEW_WARM files=%d frames=%d" % [GameScripts._held.size(), frames])
	GameScripts.view_built()
	check(GameScripts._held.is_empty(), "Once a battle's view is built the menu lets go of the files")
	GameScripts.warm_view(20000)
	check(GameScripts._held.is_empty(), "The files are read ahead once, not before every battle")
	VehicleModels.clear_spares()


## The trees' shapes are made while the menu is up, a few a frame, and kept:
## a tree planted afterwards is a copy of one of them, the tree it would have
## been had its shape been made when it was first wanted.
func test_the_menu_makes_the_trees_shapes_and_a_battle_copies_them() -> void:
	TreeModels.clear_tree_shapes()
	var plain := Node3D.new()
	TreeModels.tree_model(plain, 4107, 0)
	var made_for_it := TreeModels._tree_shapes.size()
	eq(made_for_it, 1, "a tree's shape is made when it's first wanted")
	TreeModels.clear_tree_shapes()
	check(not TreeModels.warm_tree_shapes(0), "one shape a call at least, not all at once")
	eq(TreeModels._tree_shapes.size(), 1, "shapes after a call with no time to spare")
	var calls := 1
	while not TreeModels.warm_tree_shapes(2000) and calls < 1000:
		calls += 1
	var all := TreeModels.TREE_KINDS.size() * TreeModels.TREE_SHAPES
	eq(TreeModels._tree_shapes.size(), all, "every living shape made")
	for id in [4107, 12, 977, 30001]:
		for kind in 3:
			var tree := Node3D.new()
			TreeModels.tree_model(tree, id, kind)
			check(tree.get_child_count() > 0, "a tree has its parts (id %d, kind %d)" % [id, kind])
			tree.free()
	eq(TreeModels._tree_shapes.size(), all, "trees planted after it are copies: no shape made again")
	var warmed := Node3D.new()
	TreeModels.tree_model(warmed, 4107, 0)
	eq(warmed.get_child_count(), plain.get_child_count(), "the same tree's parts")
	for i in mini(warmed.get_child_count(), plain.get_child_count()):
		var a := warmed.get_child(i) as MeshInstance3D
		var b := plain.get_child(i) as MeshInstance3D
		check(a.transform == b.transform, "part %d stands as it did" % i)
		check(a.mesh.get_aabb() == b.mesh.get_aabb(), "part %d is the shape it was" % i)
	plain.free()
	warmed.free()
	print("VIEW_WARM tree shapes=%d calls=%d" % [all, calls])
	TreeModels.clear_tree_shapes()


## The Rebels' headquarters is walled with runs of sandbags, each run one
## joined mesh: the menu makes them, and the headquarters finds them made.
func test_the_menu_makes_the_sandbag_runs_a_headquarters_wants() -> void:
	BuildingDepot._bags_warmed = 0
	var calls := 0
	while not BuildingDepot.warm_bags() and calls < 100:
		calls += 1
	check(calls >= 2 and calls < 100, "the runs are made one a call (%d calls)" % calls)
	var made := BuildingKit._shapes.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2 * 7919
	var bake := Mats.Bake.new()
	var before := 0
	for key: String in BuildingKit._shapes:
		if key.begins_with("hq_bags|"):
			before += 1
	BuildingDepot.compound(BuildingKit.baked(bake, rng), Vector3(17, 3, 11), 1, Color(0.6, 0.2, 0.2), rng)
	var after := 0
	for key: String in BuildingKit._shapes:
		if key.begins_with("hq_bags|"):
			after += 1
	check(before > 0 and after == before, "a militia compound's wall is of runs made ahead (%d, then %d; %d shapes before)" % [before, after, made])


## The ground's material layers hang on nothing of the battle: the menu puts
## them together, a photograph a call, from the files it has read, and a
## battle's ground takes the two sets as it finds them.
func test_the_menu_puts_the_grounds_materials_together() -> void:
	var held: Array[Resource] = []
	for suffix: String in Atmosphere.MATERIAL_SETS:
		for path: String in Atmosphere.material_paths(suffix):
			held.append(load(path))
	Atmosphere._material_arrays.clear()
	Atmosphere._material_images.clear()
	var calls := 0
	while not Atmosphere.warm_materials() and calls < 100:
		calls += 1
	check(calls > 20 and calls < 100, "a layer a call, then the set of them (%d calls)" % calls)
	eq(Atmosphere._material_arrays.size(), 2, "sets made")
	var made := Atmosphere._material_arrays[0]
	eq(made.get_layers(), 13, "layers in a set")
	check(Atmosphere.terrain_materials()[0] == made, "A battle's ground takes the sets made ahead")
	# a battle started half way through finishes them itself, from where they'd got to
	Atmosphere._material_arrays.clear()
	for i in 5:
		Atmosphere.warm_materials()
	eq(Atmosphere._material_images.size(), 5, "layers read when the battle came")
	var finished := Atmosphere.terrain_materials()
	eq(finished.size(), 2, "sets, finished by the battle")
	eq(finished[1].get_layers(), 13, "layers in the second set")
	check(Atmosphere._material_images.is_empty(), "Nothing is left half read")
	check(Atmosphere.warm_materials(), "And the menu has nothing more to do")


## The street's materials (the paving's shaders are the surface shader with a
## line changed, compiled again) are made in the menu, a kind a call, and are
## the ones the battle's rain and ground maps are then given.
func test_the_menu_makes_the_streets_materials() -> void:
	Mats._street_warmed = 0
	var calls := 0
	while not Mats.warm_street() and calls < 100:
		calls += 1
	eq(calls, Mats.STREET_WET.size() - 1, "calls that left more to make (a kind a call)")
	var paving := Mats._paving.size()
	var plain := Mats._cache.size()
	var copies := Mats._vc_cache.size()
	for kind: String in Mats.STREET_WET:
		check(Mats._paving.has(kind), "The %s paving is made" % kind)
	Mats.set_street_wet(1.0)
	eq(Mats._paving.size(), paving, "pavings, after a battle's rain: none made anew")
	eq(Mats._cache.size(), plain, "materials, after a battle's rain")
	eq(Mats._vc_cache.size(), copies, "merged meshes' copies, after a battle's rain")
	eq(float(Mats.paving("asphalt").get_shader_parameter("wet")), 1.0, "the rain on paving made ahead")
	Mats.set_street_wet(0.0)


## Every kind of man's distant prototype is built in the menu, one a call,
## out of the tree, and the next battle's view takes them: the same model it
## would have built itself.
func test_the_menu_builds_the_mens_prototypes_and_a_view_takes_them() -> void:
	for spare: SoldierModel in SoldierViewBatch._spares.values():
		spare.free()
	SoldierViewBatch._spares.clear()
	var kinds := SoldierViewBatch._kinds()
	check(kinds.size() > 10, "Both sides' kinds of men (%d)" % kinds.size())
	var calls := 0
	while not SoldierViewBatch.warm_prototypes() and calls < 200:
		calls += 1
	eq(calls, kinds.size(), "calls that built one")
	eq(SoldierViewBatch._spares.size(), kinds.size(), "spares, one of each kind")
	var fresh := SoldierViewBatch.new()
	add_child(fresh)
	var taken := SoldierViewBatch.new()
	add_child(taken)
	var key := "rifleman/0"
	var spare: SoldierModel = SoldierViewBatch._spares[key]
	check(not spare.is_inside_tree(), "A spare waits out of the tree")
	SoldierViewBatch._spares.erase(key)
	fresh._prototype("rifleman", 0)  # (no spare of it: built here)
	SoldierViewBatch._spares[key] = spare
	var got := taken._prototype("rifleman", 0)
	check(got == spare and got.get_parent() == taken, "The view takes the spare as its own")
	check(not SoldierViewBatch._spares.has(key), "A spare is taken once")
	var a := fresh._pose_groups(1, "rifleman", 0, 0, 0)
	var b := taken._pose_groups(1, "rifleman", 0, 0, 0)
	eq(b.size(), a.size(), "materials in a pose taken from the spare")
	# (a man's stance has a sway of its own each time he's built, so the
	# vertices differ between any two; his parts, their materials and their
	# colours don't)
	var ka := DistantMeshes._bake_key(a)
	var kb := DistantMeshes._bake_key(b)
	eq(kb.size(), ka.size(), "figures describing the pose")
	for i in mini(ka.size(), kb.size()):
		if i % 5 in [0, 3, 4]:
			check(ka[i] == kb[i], "Part %d has the same material, colours and triangles" % (i / 5))
	taken.prime_kinds()
	check(SoldierViewBatch._spares.is_empty(), "A battle's view takes every spare")
	eq(taken.prototypes.size(), kinds.size(), "prototypes in the view")
	check(not SoldierViewBatch.warm_prototypes(), "Back in the menu, the next battle's are built again")
	fresh.free()
	taken.free()
	for left: SoldierModel in SoldierViewBatch._spares.values():
		left.free()
	SoldierViewBatch._spares.clear()
