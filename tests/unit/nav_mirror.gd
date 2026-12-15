extends UnitTest
## Laying a map out releases every nav cell at once (Nav.recompute_all), and
## the route graphs keep their own copy of the cells to tell what changed
## later. A packed array held by two objects is one array: the graphs once
## held the grids' own, so every later change was already in their copy when
## they looked, and in battle they never noticed a wall going up, a trench
## dug or ground churned to mud.

func test_the_route_graph_notices_ground_that_changes_after_the_map_is_laid_out() -> void:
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
	var h: HNav = w.nav.hnav_i
	assert(not w.nav.find_path(Vector3(0, 0, -8), Vector3(0, 0, 8)).is_empty(), "A way across open ground")
	assert(h.built)
	var wall := Structure.new()
	wall.world = w
	wall.eid = 10
	wall.skind = "tall_wall"
	wall.size = Vector3(10, 2.6, 0.5)
	wall.position = Vector3(0, 0, 0.5)
	wall._define_parts()
	w.entities[wall.eid] = wall
	var c := w.nav.cell_of(wall.position)
	var ci := h.cluster_of(c)
	var before: int = h.ver[ci]
	w.nav.add_structure(wall)
	assert(w.nav.inf.is_point_solid(c), "The wall's cell is blocked on the grid")
	assert(h._solid[c.y * MapDims.N + c.x] != 0, "and in the graph's copy")
	assert(h.ver[ci] > before and h.dirty.has(ci), "which marks the cluster to be linked again")
