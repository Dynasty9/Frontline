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
