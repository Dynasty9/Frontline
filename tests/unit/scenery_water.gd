extends UnitTest
func test_distant_ocean_covers_scenery_without_overlapping_playable_water() -> void:
	for metres in [1024, 2048, 3072]:
		MapDims.configure(metres)
		var inner := ceili((MapDims.HALF + 132.0) * 2.0 / WaterView.TILE) * WaterView.TILE * 0.5
		var outer := MapDims.HALF + 2400.0
		var shore := MapDims.HALF - 100.0
		var rects := WaterView.sea_surround_rects(inner, outer, shore)
		assert(rects.size() == 4)
		var detailed := Rect2(-inner, -inner, inner * 2.0, inner * 2.0)
		for i in rects.size():
			assert(not rects[i].intersects(detailed), "Distant sea must not double-draw detailed waves")
			for j in range(i + 1, rects.size()):
				assert(not rects[i].intersects(rects[j]), "Distant patches meet without overlapping")
		for z in range(-int(outer) + 1, int(outer), 47):
			for x in range(-int(outer) + 1, int(outer), 47):
				var p := Vector2(x, z)
				var covered := detailed.has_point(p)
				for r in rects:
					covered = covered or r.has_point(p)
				assert(covered, "The sea must cover the backdrop without gaps")
		assert(WaterView.sea_surround_rects(inner, outer, 1e9).is_empty(), "Inland maps have no distant ocean")
	MapDims.configure(1024)
	Sfx._ensure()
	while Music._task >= 0:
		await get_tree().process_frame


func test_current_map_tracks_rivers_across_rebuilds() -> void:
	var view := WaterView.new(null)
	view.mat = ShaderMaterial.new()
	var rivers := [{"w": 8.0, "pts": PackedVector3Array([Vector3.ZERO, Vector3.FORWARD * 16.0])}]
	view._set_river_flow([])
	check(view.flow_tex == null, "Riverless maps need no current texture")
	view._set_river_flow(rivers)
	var texture := view.flow_tex
	check(texture != null and texture.get_width() == WaterView.FLOW_N, "A river gets a full current map")
	check(view.mat.get_shader_parameter("has_river_flow") == true, "Water reads the current map")
	view._set_river_flow(rivers)
	check(view.flow_tex == texture, "Rebuilding the same rivers reuses their map")
	view._set_river_flow([])
	check(view.flow_tex == null and view.mat.get_shader_parameter("flow_tex") == null, "Removing the rivers releases their map")
	check(view.mat.get_shader_parameter("has_river_flow") == false, "Water stops reading the current map")
	view._set_river_flow(rivers)
	check(view.flow_tex != null and view.flow_tex != texture, "Returning to a river map restores its current")
	view.free()


func test_caustic_boxes_cover_each_lit_cell_once() -> void:
	var n := 8
	var lit := PackedByteArray()
	lit.resize(n * n)
	for z in n:
		for x in n:
			# A bank with a dry notch and a separate island of lit cells.
			lit[z * n + x] = int((x < 4 and (z < 3 or x < 2)) or (x == 6 and z >= 2))
	var covered := PackedByteArray()
	covered.resize(lit.size())
	var boxes := Caustics._light_rects(lit, n)
	eq(boxes.size(), 3, "Straight stretches of shore share one box")
	for r in boxes:
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				covered[z * n + x] += 1
	eq(covered, lit, "Every lit cell covered once and every dry cell left out")


func test_distant_water_patches_keep_the_original_grid() -> void:
	var view := WaterView.new(null)
	var strip := Rect2(-2901, 681, 5802, 2220)
	var grid := Vector2i((strip.size / 16.0).ceil())
	var step := strip.size / Vector2(grid)
	view._lay_distant_surface(strip, 16.0)
	var covered := PackedByteArray()
	covered.resize(grid.x * grid.y)
	for tile: MeshInstance3D in view._tiles:
		var plane := tile.mesh as PlaneMesh
		var count := Vector2i(plane.subdivide_width + 1, plane.subdivide_depth + 1)
		var corner := Vector2(tile.position.x, tile.position.z) - plane.size * 0.5
		var start := Vector2i(((corner - strip.position) / step).round())
		check(corner.is_equal_approx(strip.position + Vector2(start) * step), "Patch starts on the strip grid")
		check(plane.size.is_equal_approx(Vector2(count) * step), "Distant wave spacing is preserved")
		for z in range(start.y, start.y + count.y):
			for x in range(start.x, start.x + count.x):
				covered[z * grid.x + x] += 1
	eq(covered.count(1), covered.size(), "No gaps or double-drawn cells")
	view.free()


func test_inland_water_uses_a_flat_mesh_and_coastal_tiles_keep_the_swell() -> void:
	var world := World.new()
	var view := WaterView.new(world)
	view.water = WaterMap.new(world)
	view.water.coast = {"x": 120.0, "s": 0.0}
	view._sea_x = 120.0
	view.quality = 3
	view._mask = Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	view._mask.fill(Color(1, 1, 0, 1))
	view._lay_tiles()
	var inland := 0
	var coast := 0
	for tile: MeshInstance3D in view._tiles:
		var plane := tile.mesh as PlaneMesh
		if plane.size != Vector2.ONE * WaterView.TILE:
			continue
		if absf(tile.position.z) < 100 and absf(tile.position.x) < 32:
			eq(plane.subdivide_width, WaterView.TILE_SUB[0] if Vfx.gl else 0, "Fresh water is flat")
			inland += 1
		if absf(tile.position.z) < 100 and tile.position.x > view._sea_x:
			eq(plane.subdivide_width, WaterView.TILE_SUB[3], "Ocean waves keep the chosen resolution")
			coast += 1
	check(inland > 0 and coast > 0, "Both water meshes were checked")
	view.free()
	world.free()
