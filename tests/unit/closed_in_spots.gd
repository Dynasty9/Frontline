extends UnitTest
## A spot walled in during the battle is known to have no way to it without the
## whole map being searched for one.

const SIDE := 96


## A wall round the cells from lo to hi, but for `gap`.
func _ring(grid: NavRaster, lo: Vector2i, hi: Vector2i, gap := Vector2i(-1, -1)) -> void:
	for y in range(lo.y - 1, hi.y + 2):
		for x in range(lo.x - 1, hi.x + 2):
			var c := Vector2i(x, y)
			if (x < lo.x or x > hi.x or y < lo.y or y > hi.y) and c != gap:
				grid.set_point_solid(c, true)


func test_a_spot_walled_in_after_the_map_is_laid_out_has_no_way_to_it() -> void:
	var grid := NavRaster.new(SIDE)
	grid.build_regions()
	var man := Vector2i(10, 10)
	var spot := Vector2i(50, 50)
	assert(not grid.disconnected(man, spot), "open ground")
	_ring(grid, Vector2i(49, 50), Vector2i(51, 51), Vector2i(48, 51))
	assert(not grid.disconnected(man, spot), "there's a gap to go in by")
	grid.set_point_solid(Vector2i(48, 51), true)
	assert(grid.disconnected(man, spot), "the last gap is closed")
	assert(grid.disconnected(spot, man), "and there's no way out either")
	assert(not grid.disconnected(spot, Vector2i(51, 51)), "but two men inside can reach each other")
	grid.set_point_solid(Vector2i(48, 51), false)
	assert(not grid.disconnected(man, spot), "the wall comes down again")


## Whatever the walls, it only says no where a full search finds no way, and
## the script gives the native answer.
func test_it_agrees_with_a_full_search() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var apart := 0
	var most := NavRaster.POCKET_CELLS
	for round_n in 6:
		var grid := NavRaster.new(SIDE)
		grid.build_regions()
		for i in SIDE * SIDE * (30 + round_n * 3) / 100:
			grid.set_point_solid(Vector2i(rng.randi_range(0, SIDE - 1), rng.randi_range(0, SIDE - 1)), true)
		var full := grid.reference_grid()
		for i in 250:
			var a := Vector2i(rng.randi_range(0, SIDE - 1), rng.randi_range(0, SIDE - 1))
			var b := Vector2i(rng.randi_range(0, SIDE - 1), rng.randi_range(0, SIDE - 1))
			if grid.is_point_solid(a) or grid.is_point_solid(b):
				continue
			var no_way := grid.disconnected(a, b)
			assert(no_way == (a != b and (grid._closed_in(a, b, most) or grid._closed_in(b, a, most))), "script and native agree")
			assert(no_way or not (grid._closed_in(a, b) or grid._closed_in(b, a)), "looking over fewer cells never says no where more say yes")
			if no_way:
				apart += 1
				assert(full.get_id_path(a, b).is_empty(), "%s to %s has a way" % [a, b])
	assert(apart > 50, "the walls closed some spots in (%d)" % apart)
