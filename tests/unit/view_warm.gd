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
	Structure.clear_tree_shapes()
	var plain := Node3D.new()
	Structure.tree_model(plain, 4107, 0)
	var made_for_it := Structure._tree_shapes.size()
	eq(made_for_it, 1, "a tree's shape is made when it's first wanted")
	Structure.clear_tree_shapes()
	check(not Structure.warm_tree_shapes(0), "one shape a call at least, not all at once")
	eq(Structure._tree_shapes.size(), 1, "shapes after a call with no time to spare")
	var calls := 1
	while not Structure.warm_tree_shapes(2000) and calls < 1000:
		calls += 1
	var all := Structure.TREE_KINDS.size() * Structure.TREE_SHAPES
	eq(Structure._tree_shapes.size(), all, "every living shape made")
	for id in [4107, 12, 977, 30001]:
		for kind in 3:
			var tree := Node3D.new()
			Structure.tree_model(tree, id, kind)
			check(tree.get_child_count() > 0, "a tree has its parts (id %d, kind %d)" % [id, kind])
			tree.free()
	eq(Structure._tree_shapes.size(), all, "trees planted after it are copies: no shape made again")
	var warmed := Node3D.new()
	Structure.tree_model(warmed, 4107, 0)
	eq(warmed.get_child_count(), plain.get_child_count(), "the same tree's parts")
	for i in mini(warmed.get_child_count(), plain.get_child_count()):
		var a := warmed.get_child(i) as MeshInstance3D
		var b := plain.get_child(i) as MeshInstance3D
		check(a.transform == b.transform, "part %d stands as it did" % i)
		check(a.mesh.get_aabb() == b.mesh.get_aabb(), "part %d is the shape it was" % i)
	plain.free()
	warmed.free()
	print("VIEW_WARM tree shapes=%d calls=%d" % [all, calls])
	Structure.clear_tree_shapes()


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
