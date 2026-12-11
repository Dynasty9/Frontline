extends SceneTree
## Two-process ENet check: a client fights in the host's country, bogs and all.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while game.world == null or game.world.building:
		await process_frame
	var world = game.world
	if game.args.has("land-host"):
		print("LAND HOST ready")
		print("LAND HOST ", JSON.stringify(land(world)))
		while world.ready_peers.is_empty():
			await process_frame
		var end: float = world.time + 6.0
		while world.time < end:
			await process_frame
	else:
		while world.client_loading():
			await process_frame
		print("LAND CLIENT ", JSON.stringify(land(world)))
	quit()


## (untyped: the game's classes mustn't compile before the menu)
func land(world) -> Dictionary:
	var soft := 0
	var bog: PackedByteArray = world.terrain.bog
	for v in bog:
		if v >= 96:  # (TerrainMap.BOG_SOFT)
			soft += 1
	return {"biome": String(world.settings.get("biome", "")), "bogs": world.water.bogs.size(), "soft": soft}
