extends UnitTest
## One battle after another in one game (a test port's loads, or a player's
## games): the ground keeps the last map's mud for the same seed, which must
## not carry over to a map of another size.


func test_the_same_seed_on_another_size_of_map_gets_grids_of_its_size() -> void:
	var w := World.new()
	var grids := []
	for metres in [512, 1024]:
		MapDims.configure(metres, true)
		TerrainMap.N = MapDims.N
		TerrainMap.H = MapDims.HALF
		TerrainMap.DN = MapDims.N * TerrainMap.DRES
		var t := TerrainMap.new(w)
		grids.append(t)
		for name in ["base", "crater", "rubble", "woods", "cov", "cdir", "solid", "trench", "netted"]:
			eq((t.get(name) as PackedByteArray).size(), metres * metres, "%d m map's %s cells" % [metres, name])
	w.free()


func test_an_arena_is_only_for_a_scenario() -> void:
	MapDims.configure(512)
	eq(MapDims.N, 1024, "a battle asked to be 512 m")
	MapDims.configure(512, true)
	eq(MapDims.N, 512, "a scenario's arena")
	MapDims.configure(700, true)
	eq(MapDims.N, 1024, "a size that's neither")
