extends UnitTest
class TrackedMap extends HudMinimap:
	var draws := {}
	func _draw_content(phase := -1) -> void:
		var frame := Engine.get_process_frames()
		if not draws.has(frame):
			draws[frame] = []
		draws[frame].append(phase)

func test_minimap_staggers_expensive_layers_and_keeps_camera_feedback_live() -> void:
	var world := World.new()
	var hud := Hud.new()
	hud.world = world
	var map := TrackedMap.new()
	map.hud = hud
	map.size = Vector2(240, 240)
	map.prepare_layers()
	add_child(map)
	# (the baked map, then the grid, then the minimap's own marks, then the layers over them)
	assert(map._base_layer.show_behind_parent and map._grid_layer.show_behind_parent, "The map and grid must lie under the marks")
	assert(map._base_layer.get_index() < map._grid_layer.get_index() and map._grid_layer.get_index() < map._layers[0].get_index(), "The grid must lie over the map")
	map.refresh_layers()
	await get_tree().process_frame
	await get_tree().process_frame
	map.draws.clear()
	for i in 12:
		map.refresh_layers()
		await get_tree().process_frame
	await get_tree().process_frame
	var totals := [0, 0, 0, 0, 0, 0, 0]
	for phases: Array in map.draws.values():
		var expensive := 0
		for phase: int in phases:
			totals[phase] += 1
			if phase < 4:
				expensive += 1
		assert(expensive <= 1, "Expensive minimap layers must not refresh together")
	for i in 4:
		assert(totals[i] == 3, "Every layer must get an equal share of frames")
	assert(totals[4] == 12, "Camera and pointer indicators must update every frame")
	assert(totals[HudMinimap.BASE] == totals[0], "The baked map must refresh with the marks over it")
	assert(totals[HudMinimap.GRID] == 0, "The grid must not be drawn again while the map stays put")
	map.hide()
	var phase := map._phase
	map.refresh_layers()
	assert(map._phase == phase, "Hidden minimaps must not consume update slots")
	map.show()
	map.draws.clear()
	map.size = Vector2(320, 320)
	for i in 4:
		map.refresh_layers()
		await get_tree().process_frame
	var resized := 0
	for phases: Array in map.draws.values():
		resized += phases.count(HudMinimap.GRID)
	assert(resized >= 1, "A resized minimap must draw its grid again")
	Settings.no_save = true
	Settings.set_v("minimap_rotate", true)
	world.cam = RtsCamera.new()
	world.cam.yaw = 0.5
	map.draws.clear()
	map.refresh_layers()
	await get_tree().process_frame
	await get_tree().process_frame
	var rotated := []
	for phases: Array in map.draws.values(): rotated.append_array(phases)
	rotated.sort()
	assert(rotated == [0, 1, 2, 3, 4, HudMinimap.BASE, HudMinimap.GRID], "Rotation must update all layers in the same coordinate system")
	world.cam.free()
	world.cam = null
	map.free()
	hud.free()
	world.free()
