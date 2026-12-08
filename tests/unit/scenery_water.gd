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
