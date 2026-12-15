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
		# (kept up until the test has the client's answer and stops it: a host
		# that left a few seconds after the client connected took the battle
		# away from a client still loading on a busy machine)
		var until := Time.get_ticks_msec() + 200000
		while Time.get_ticks_msec() < until:
			await process_frame
	else:
		while game.world != null and game.world.client_loading():
			await process_frame
		if game.world == null:
			print("CLIENT lost the battle while loading")
			quit(1)
			return
		print("LAND CLIENT ", JSON.stringify(land(game.world)))
	quit()


## (untyped: the game's classes mustn't compile before the menu)
func land(world) -> Dictionary:
	var soft := 0
	var bog: PackedByteArray = world.terrain.bog
	for v in bog:
		if v >= 96:  # (TerrainMap.BOG_SOFT)
			soft += 1
	return {"biome": String(world.settings.get("biome", "")), "bogs": world.water.bogs.size(), "soft": soft}
