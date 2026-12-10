extends UnitTest
func test_minimap_bakes_yield_retain_the_previous_image_and_catch_up_with() -> void:
	Sfx._ensure()
	var world := World.new()
	var hud := Hud.new()
	hud.world = world
	var map := HudMinimap.new()
	map.hud = hud
	# Keep drawing disabled; exercise the real incremental bake directly.
	map.hide()
	add_child(map)
	map._ground = Image.create(HudMinimap.N, HudMinimap.N, false, Image.FORMAT_RGB8)
	map._ground.fill(Color.BLACK)
	map._static = ImageTexture.create_from_image(map._ground)
	var old := map._static
	for i in 12000:
		var wall := Structure.new()
		wall.skind = "house_wall"
		world.structures.append(wall)
	var floor_v := Structure.new()
	floor_v.skind = "floor"
	floor_v.foot = Vector2(16, 16)
	world.structures.append(floor_v)
	var roof := Structure.new()
	roof.skind = "roof"
	world.structures.append(roof)
	world.srv = false
	world.loaded = false
	map._check_bake()
	assert(not map._baking and map._static == old, "Loading must not repeatedly bake incomplete map data")
	world.loaded = true
	map._bake_static()
	assert(map._baking and map._static == old, "Large bakes must yield while retaining the complete map")
	var removed: Structure = world.structures.pop_front()
	removed.free()
	map.rebake(true)
	map._ground = Image.create(HudMinimap.N, HudMinimap.N, false, Image.FORMAT_RGB8)
	map._ground.fill(Color.BLUE)
	world.structures.erase(roof)
	roof.free()
	while map._baking:
		await get_tree().process_frame
	assert(map._static_dirty, "Changes during a bake must request another pass")
	map._bake_static()
	while map._baking:
		await get_tree().process_frame
	assert(not map._static_dirty)
	var image := map._static.get_image()
	assert(image.get_pixel(0, 0).is_equal_approx(Color.BLUE), "The replacement must use the newly baked ground")
	var ruin := image.get_pixel(256, 256)
	assert(absf(ruin.r - HudMinimap.C_RUIN.r) < 0.01 and absf(ruin.g - HudMinimap.C_RUIN.g) < 0.01 and absf(ruin.b - HudMinimap.C_RUIN.b) < 0.01, "Destroyed roofs must reveal the ruined footprint")
	for structure in world.structures:
		structure.free()
	map.free()
	hud.free()
	world.free()


## The map is baked again when the world says its buildings changed, not
## found out by walking every structure, and not more than every few seconds.
func test_minimap_rebakes_on_the_worlds_building_count() -> void:
	Sfx._ensure()
	var world := World.new()
	var hud := Hud.new()
	hud.world = world
	var map := HudMinimap.new()
	map.hud = hud
	map.hide()
	add_child(map)
	world.srv = false
	world.loaded = true
	map._ground = Image.create(HudMinimap.N, HudMinimap.N, false, Image.FORMAT_RGB8)
	map._static = ImageTexture.create_from_image(map._ground)
	map._road_sig = 0
	map._static_sig = world.minimap_rev
	map._static_dirty = false
	map._check_bake()
	assert(not map._static_dirty and not map._baking, "Nothing changed: nothing baked")
	var roof := Structure.new()
	roof.skind = "roof"
	roof.eid = 7
	world._register(roof)
	assert(world.minimap_rev == map._static_sig + 1, "A building coming counts")
	map._next_sig_ms = 0
	map._check_bake()
	assert(map._baking or map._static_dirty or map._static_sig == world.minimap_rev, "A building coming bakes the map again")
	while map._baking:
		await get_tree().process_frame
	var rev := world.minimap_rev
	world.despawn(roof)
	assert(world.minimap_rev == rev + 1, "A building going counts")
	map._next_sig_ms = 0
	map._check_bake()
	assert(not map._baking and map._static_sig == rev, "Not baked again within a few seconds of the last")
	map._static_next_ms = 0
	map._next_sig_ms = 0
	map._check_bake()
	assert(map._static_sig == world.minimap_rev, "...but after them")
	while map._baking:
		await get_tree().process_frame
	roof.free()
	map.free()
	hud.free()
	world.free()
