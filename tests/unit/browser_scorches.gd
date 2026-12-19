extends UnitTest
## Scorch marks in the browser: the Compatibility renderer draws at most 8
## decals on any one mesh instance (a ground chunk, a road tile), counting
## every decal whose box overlaps the instance's, so a mark goes down only
## where every chunk it reaches has room (WebDecals).


func _cell_middle(c: Vector2i) -> Vector3:
	var r := WebDecals.cell_rect(c)
	return Vector3(r.get_center().x, 0.0, r.get_center().y)


func _mark(p: Vector3, d: float) -> Decal:
	var dc := Decal.new()
	dc.size = Vector3(d, 1.0, d)
	dc.add_to_group(WebDecals.GROUP)
	add_child(dc)
	dc.global_position = p
	return dc


func test_the_browser_stays_inside_the_renderers_limits() -> void:
	check(Vfx.WEB_SCORCHES < 64, "room is left in the 64 a view draws for craters, wrecks and grass fires")
	eq(WebDecals.PER_INSTANCE, 8, "Godot's MAX_DECAL_CULL in drivers/gles3")



func test_chunks_are_the_grounds_own() -> void:
	# (Atmosphere._build_ground cuts the ground into ceil(span / 64) equal
	# chunks: on a 1 km map 17 of 61.18 m, not 64 m ones)
	MapDims.HALF = 512.0
	near(WebDecals.chunk_side(), 1040.0 / 17.0, 0.001, "a 1 km map's chunks")
	var a := Atmosphere.new()
	near(a.GROUND_HALF * 2.0 / a.GROUND_CHUNKS, WebDecals.chunk_side(), 0.001, "the chunks Atmosphere builds")
	a.free()
	eq(WebDecals.cell(Vector2(-520.0 + 61.0, 0.0)).x, 0, "61 m in is still the first chunk")
	eq(WebDecals.cell(Vector2(-520.0 + 61.5, 0.0)).x, 1, "61.5 m in is the second")
	for half: float in [1024.0, 1536.0]:
		MapDims.HALF = half
		var side := WebDecals.chunk_side()
		check(side <= 64.0 and side > 60.0, "a chunk is 64 m at most")
		var n := (half + 8.0) * 2.0 / side
		near(n, roundf(n), 0.001, "the chunks fill the ground exactly")


func test_ground_cells_follow_the_64_m_chunks() -> void:
	var half := MapDims.HALF + 8.0
	eq(WebDecals.cell(Vector2(-half + 1.0, -half + 1.0)), Vector2i(0, 0), "the corner chunk")
	eq(WebDecals.cell(Vector2(-half + 65.0, -half + 1.0)), Vector2i(1, 0), "the next chunk along x")
	check(WebDecals.cell_rect(Vector2i(1, 0)).has_point(Vector2(-half + 65.0, -half + 1.0)), "a chunk's rect holds its points")


func test_a_mark_over_a_chunk_edge_counts_on_both() -> void:
	var r := WebDecals.cell_rect(Vector2i(4, 4))
	var on_edge := WebDecals.footprint(Vector3(r.position.x, 0.0, r.get_center().y), 6.0, 0.0)
	eq(WebDecals.cells_under(on_edge).size(), 2, "it reaches the chunks either side")
	var in_middle := WebDecals.footprint(Vector3(r.get_center().x, 0.0, r.get_center().y), 6.0, 0.0)
	eq(WebDecals.cells_under(in_middle).size(), 1, "one in a chunk's middle reaches that one")


func test_a_turned_mark_fits_its_footprint() -> void:
	var dc := _mark(Vector3(10, 0, 10), 8.0)
	dc.rotation.y = PI / 4.0
	var fp := WebDecals.footprint(Vector3(10, 0, 10), 8.0, PI / 4.0)
	var dr := WebDecals.decal_rect(dc)
	near(fp.position, dr.position, 0.01, "the footprint is the box the turned mark is placed with")
	near(fp.size, dr.size, 0.01, "and as big")
	check(WebDecals.footprint(Vector3(10, 0, 10), 8.0, 0.0).size.x < fp.size.x, "square on, it reaches less far")


func test_a_chunk_is_full_at_eight_marks() -> void:
	var c := Vector2i(3, 3)
	var receivers: Array[Rect2] = [WebDecals.cell_rect(c)]
	var marks: Array[Rect2] = []
	var p := _cell_middle(c)
	for i in 7:
		marks.append(WebDecals.footprint(p + Vector3(i * 3.0 - 9.0, 0, 0), 4.0, 0.0))
	var new := WebDecals.footprint(p, 4.0, 0.0)
	check(WebDecals.full(new, receivers, marks).is_empty(), "seven leave room for an eighth")
	marks.append(WebDecals.footprint(p + Vector3(0, 0, 12), 4.0, 0.0))
	eq(WebDecals.full(new, receivers, marks).size(), 1, "eight fill it")
	var elsewhere := WebDecals.footprint(_cell_middle(Vector2i(5, 3)), 4.0, 0.0)
	check(WebDecals.full(elsewhere, receivers, marks).is_empty(), "a mark that doesn't reach it isn't held back by it")


func test_the_oldest_scorch_over_a_full_chunk_makes_room() -> void:
	var crowded: Array[Rect2] = [WebDecals.cell_rect(Vector2i(2, 2))]
	var kept: Array[Rect2] = [
		WebDecals.footprint(_cell_middle(Vector2i(6, 6)), 4.0, 0.0),
		WebDecals.footprint(_cell_middle(Vector2i(2, 2)), 4.0, 0.0),
		WebDecals.footprint(_cell_middle(Vector2i(2, 2)), 4.0, 0.0),
	]
	eq(WebDecals.oldest_over(crowded, kept), 1, "the oldest on that chunk, not the oldest anywhere")
	kept.remove_at(2)
	kept.remove_at(1)
	eq(WebDecals.oldest_over(crowded, kept), -1, "none there: nothing to move")


func test_make_room_moves_old_scorches_and_never_wrecks_marks() -> void:
	var p := _cell_middle(Vector2i(7, 7))
	var scorches: Array = []
	for i in 4:
		scorches.append([_mark(p + Vector3(i * 2.0, 0, 0), 4.0), 0.0, 150.0, 1.0])
	var lasting: Array[Decal] = []
	for i in 4:
		lasting.append(_mark(p + Vector3(0, 0, i * 2.0 + 10.0), 4.0))
	check(WebDecals.make_room(get_tree(), WebDecals.footprint(p, 4.0, 0.0), scorches), "room made")
	eq(scorches.size(), 3, "the oldest scorch went")
	for i in 3:
		(scorches[i][0] as Decal).queue_free()
	scorches.clear()
	await get_tree().process_frame
	for i in 4:
		lasting.append(_mark(p + Vector3(0, 0, -i * 2.0 - 10.0), 4.0))
	check(not WebDecals.make_room(get_tree(), WebDecals.footprint(p, 4.0, 0.0), scorches), "eight marks that must stay leave no room")


func test_road_tiles_are_cut_by_chunk() -> void:
	var half := MapDims.HALF + 8.0
	var road: Array[PackedVector3Array] = [PackedVector3Array([Vector3(-half + 10.0, 0, -half + 30.0), Vector3(-half + 200.0, 0, -half + 30.0)])]
	var arrays := RoadRibbons.road_arrays(road, 0, [], [])
	var whole: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tiles := RoadRibbons.split_by_chunk(arrays)
	eq(tiles.size(), 4, "a road 190 m along runs over four chunks")
	var n := 0
	for tile: Array in tiles:
		var vs: PackedVector3Array = tile[Mesh.ARRAY_VERTEX]
		eq((tile[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).size(), vs.size(), "every vertex keeps its deck distance")
		eq((tile[Mesh.ARRAY_NORMAL] as PackedVector3Array).size(), vs.size(), "and its normal")
		var c := WebDecals.cell(Vector2((vs[0].x + vs[1].x + vs[2].x) / 3.0, (vs[0].z + vs[1].z + vs[2].z) / 3.0))
		for t in range(0, vs.size(), 3):
			var mid := (vs[t] + vs[t + 1] + vs[t + 2]) / 3.0
			if WebDecals.cell(Vector2(mid.x, mid.z)) != c:
				check(false, "a tile holds one chunk's triangles")
				break
		n += vs.size()
	eq(n, whole.size(), "no triangle lost or doubled")
