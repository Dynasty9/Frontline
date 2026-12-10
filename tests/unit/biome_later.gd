extends UnitTest
## The battle's biome noise made on a worker while the loading screen draws
## (TerrainMap.biome_later) is the noise the world would make for itself.


func test_the_biome_made_on_a_worker_is_the_one_made_in_place() -> void:
	var settings := {"seed": 4242, "map_size": 1024}
	var steps := 0
	while TerrainMap.biome_later(settings) and steps < 100000:
		OS.delay_usec(200)
		steps += 1
	check(not TerrainMap.biome_later(settings), "Once made, the same battle's noise isn't made again")
	check(TerrainMap._biome_seed == 4242, "The noise made on the worker is kept for the battle")
	var fresh := TerrainMap._biome_for(4242, 1024, 1024)
	check(TerrainMap._biome_last.get_data() == fresh.image.get_data(), "The worker's noise must be the noise made in place")
	check(TerrainMap._mud_last == fresh.mud, "The worker's mud must be the mud made in place")


func test_a_mission_or_scenario_makes_its_own() -> void:
	check(not TerrainMap.biome_later({"seed": 7, "map_size": 1024, "scenario": "attack"}), "A scenario's ground is made as it's set up")
	check(not TerrainMap.biome_later({"seed": 7, "map_size": 1024, "mission": "first_command"}), "A mission's map may be its own size")
	check(not TerrainMap.biome_later({"seed": 7, "map_size": 300}), "A size no battle has is left to the world")
