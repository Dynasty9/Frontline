extends UnitTest
## Scorch marks in the browser: the Compatibility renderer draws at most 64
## decals in a view and 8 on any one ground chunk, so the browser keeps fewer
## marks and moves the oldest on a chunk before that chunk drops any.


func test_the_oldest_moves_once_the_cap_is_reached() -> void:
	var none: Array[Vector2i] = []
	eq(Vfx.scorch_to_reuse(none, 69, Vector2i(3, 3), Vfx.SCORCHES, 0), -1, "below the cap a new mark is added")
	eq(Vfx.scorch_to_reuse(none, 70, Vector2i(3, 3), Vfx.SCORCHES, 0), 0, "at the cap the oldest moves")


func test_a_crowded_chunk_moves_its_own_oldest_mark() -> void:
	var cells: Array[Vector2i] = [Vector2i(0, 0)]
	for i in Vfx.WEB_SCORCHES_PER_CHUNK:
		cells.append(Vector2i(2, 5))
	cells.append(Vector2i(2, 5))
	eq(Vfx.scorch_to_reuse(cells, cells.size(), Vector2i(2, 5), Vfx.WEB_SCORCHES, Vfx.WEB_SCORCHES_PER_CHUNK), 1, "the oldest mark on that chunk, not the oldest anywhere")
	eq(Vfx.scorch_to_reuse(cells, cells.size(), Vector2i(1, 1), Vfx.WEB_SCORCHES, Vfx.WEB_SCORCHES_PER_CHUNK), -1, "another chunk still takes a new mark")


func test_the_browser_stays_inside_the_renderers_limits() -> void:
	check(Vfx.WEB_SCORCHES < 64, "room is left in the 64 a view draws for craters, wrecks and grass fires")
	check(Vfx.WEB_SCORCHES_PER_CHUNK < 8, "a chunk keeps under the 8 decals it draws")


func test_ground_cells_follow_the_64_m_chunks() -> void:
	var half := MapDims.HALF + 8.0
	eq(Vfx.ground_cell(Vector3(-half + 1.0, 0, -half + 1.0)), Vector2i(0, 0), "the corner chunk")
	eq(Vfx.ground_cell(Vector3(-half + 65.0, 0, -half + 1.0)), Vector2i(1, 0), "the next chunk along x")
