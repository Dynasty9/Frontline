extends UnitTest
## When a building goes up or comes down, Nav._recompute weighs each cell
## under it and sets it on the three grids and their route graphs in one go
## (NavRaster.set_cell, HNav.mark_cell) rather than in a dozen calls, each
## graph asking its grid back what it had just been told. These check that the
## one go leaves everything as the dozen calls did.

func _small_world() -> World:
	MapDims.N = 64
	MapDims.HALF = 32.0
	MapDims.SIZE = 64.0
	TerrainMap.N = 64
	TerrainMap.H = 32.0
	TerrainMap.DN = 128
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var w := World.new()
	w.srv = true
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	w.nav.recompute_all()
	w.nav.finalize()
	return w


func test_set_cell_leaves_a_grid_as_setting_solid_and_weight_did() -> void:
	# (regions on, so an opened cell joins its neighbours' region)
	var a := NavRaster.new(8)
	var b := NavRaster.new(8)
	for r: NavRaster in [a, b]:
		r.regions.resize(64)
		r.regions.fill(-1)
	var weights: Array[float] = [1.0, 4.0, 1.45 * 1.3, 9.0 * 2.5, 0.1]
	for step in 200:
		var i := (step * 37 + 11) % 64
		var c := Vector2i(i % 8, i / 8)
		var shut := (step * 7) % 3 == 0
		var wt: float = weights[step % weights.size()]
		a.set_point_solid(c, shut)
		a.set_point_weight_scale(c, wt)
		var kept := b.set_cell(c, i, shut, wt)
		assert(kept == a.get_point_weight_scale(c), "set_cell answers the weight as the grid keeps it")
	assert(a.solid == b.solid and a.weight == b.weight, "The same cells shut, with the same weights")
	assert(a.regions == b.regions and a.region_parent == b.region_parent, "and the same regions joined")


func test_the_route_graphs_follow_a_building_going_up_and_coming_down() -> void:
	var w := _small_world()
	var wall := Structure.new()
	wall.world = w
	wall.eid = 10
	wall.skind = "tall_wall"
	wall.size = Vector3(10, 2.6, 0.5)
	wall.position = Vector3(3, 0, 0.5)
	wall.yaw = 0.4
	wall._define_parts()
	w.entities[wall.eid] = wall
	var c := w.nav.cell_of(wall.position)
	var h: HNav = w.nav.hnav_i
	var ci := h.cluster_of(c)
	var before: int = h.ver[ci]
	w.nav.add_structure(wall)
	assert(w.nav.inf.is_point_solid(c), "The wall's cell is blocked on the grid")
	assert(h.ver[ci] > before and h.dirty.has(ci), "and its cluster is to be linked again")
	_all_told(w.nav)
	w.nav.remove_structure(wall)
	assert(not w.nav.inf.is_point_solid(c), "Taken down, the cell is open again")
	_all_told(w.nav)


## The route graphs have been told of every cell their grids changed.
func _all_told(nav: Nav) -> void:
	for h: HNav in [nav.hnav_i, nav.hnav_v, nav.hnav_t]:
		assert(h.grid.changed.is_empty(), "%d cells changed that the graph wasn't told of" % h.grid.changed.size())


func test_a_cell_holds_whatever_stands_in_it_and_gives_each_up_in_turn() -> void:
	var nav := _small_world().nav
	nav._put_in(70, 5, Nav.LOW, Nav.SOLID)
	eq(Nav._worst(nav.cell_objs[70]), Nav.LOW << 2 | Nav.SOLID, "One thing's own kinds")
	nav._put_in(70, 900000, Nav.SOLID, Nav.FREE)
	nav._put_in(70, 6, Nav.SLOW, Nav.SLOW)
	nav._put_in(70, 900000, Nav.LOW, Nav.LOW)
	eq(nav._standing_in(70).size(), 4, "A third and a fourth are kept too")
	eq(Nav._worst(nav.cell_objs[70]), Nav.SOLID << 2 | Nav.SOLID, "The worst of them all")
	nav._take_out(70, 900000)
	eq(nav._standing_in(70), PackedInt64Array([Nav._packed(5, Nav.LOW, Nav.SOLID), Nav._packed(6, Nav.SLOW, Nav.SLOW)]), "Both parts of one building go together")
	nav._take_out(70, 5)
	eq(Nav._worst(nav.cell_objs[70]), Nav.SLOW << 2 | Nav.SLOW, "The one that's left")
	nav._take_out(70, 6)
	check(not nav.cell_objs.has(70), "And then the cell is empty")
