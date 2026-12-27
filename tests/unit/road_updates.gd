extends UnitTest
class Ground extends TerrainMap:
	var calls := []
	func paint_roads(polys: Array, half_w := 2.2) -> void:
		calls.append([polys.duplicate(), half_w])
		super.paint_roads(polys, half_w)

class RoadView extends Atmosphere:
	var calls := []
	func make_road_mesh(polys: Array, team: int) -> MeshInstance3D:
		calls.append([polys.duplicate(), team])
		return MeshInstance3D.new()

class ReferenceGround extends TerrainMap:
	func paint_roads(polys: Array, half_w := 2.2) -> void:
		# (a cell that's road already is passed over while the ground is fresh: see _fresh)
		var keep: bool = _fresh and not (world.nav and world.nav.hnav_i and world.nav.hnav_i.built)
		for poly in polys:
			var pts: PackedVector3Array = poly
			for k in range(pts.size() - 1):
				var a := pts[k]
				var b := pts[k + 1]
				var x0 := floori(minf(a.x, b.x) - half_w - 1.0 + H)
				var x1 := floori(maxf(a.x, b.x) + half_w + 1.0 + H)
				var z0 := floori(minf(a.z, b.z) - half_w - 1.0 + H)
				var z1 := floori(maxf(a.z, b.z) + half_w + 1.0 + H)
				# (Defs.dist_point_segment, worked through here for every cell)
				var sa := Vector3(a.x, 0, a.z)
				var ab := Vector3(b.x, 0, b.z) - sa
				var l2 := ab.length_squared()
				var dot := l2 >= 0.0001
				for z in range(maxi(0, z0), mini(N - 1, z1) + 1):
					var row := z * N
					for x in range(maxi(0, x0), mini(N - 1, x1) + 1):
						var was: int = base[row + x]
						if was >= WATER or (keep and was == ROAD):
							continue
						var c := Vector3(x - H + 0.5, 0, z - H + 0.5)
						var d := c.distance_to(sa + ab * clampf((c - sa).dot(ab) / l2, 0.0, 1.0)) if dot else c.distance_to(sa)
						if d <= half_w:
							base[row + x] = ROAD
							_refresh_cell(row + x)
		version += 1

class Told extends Nav:
	var told := PackedInt32Array()
	func terrain_changed(idx: int) -> void:
		told.append(idx)
		super.terrain_changed(idx)


## A lorry's road in a battle runs along the roads already there: Nav is told
## of the cells that become road, once each, and the rest keep the routes they
## had, which are the ones they'd be given again. Cover comes out as before.
func test_a_road_laid_along_another_tells_the_routes_only_of_new_road() -> void:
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
	var nav := Told.new()
	w.nav = nav
	nav.terrain = w.terrain
	nav.recompute_all()
	nav.finalize()
	nav.find_path(Vector3(0, 0, -8), Vector3(0, 0, 8))
	check(nav.hnav_i.built, "The battle is on: the route graphs are built")
	var ground := w.terrain
	ground.paint_roads([PackedVector3Array([Vector3(-25, 0, 0), Vector3(0, 0, 0), Vector3(25, 0, 0)])], 1.8)
	check(nav.told.size() > 150, "The first road is all news")
	# what a battle does to a road: holes, trees come down across it, a fire
	ground.add_crater(Vector3(-12, 0, 0), 1.4)
	ground._tree_woods(Vector3(8, 0, 1), 1)
	for idx in nav.cells_within(Vector3(15, 0, 0), 3.0):
		nav.heat_cell(idx, 1)
	for i in range(0, ground.cov.size(), 3):
		ground.cov[i] = TerrainMap.NONE + 1  # (as a cover recompute leaves open road)
	ground._fresh = false
	var before := ground.base.duplicate()
	var old_way := ReferenceGround.new(World.new())
	old_way._fresh = false
	old_way.base = ground.base.duplicate()
	old_way.cov = ground.cov.duplicate()
	old_way.cdir = ground.cdir.duplicate()
	old_way.crater = ground.crater.duplicate()
	old_way.woods = ground.woods.duplicate()
	nav.told.clear()
	var lorry := [PackedVector3Array([Vector3(-25, 0, 0.5), Vector3(-10, 0, 0), Vector3(5, 0, 0.5), Vector3(12, 0, 14)])]
	ground.paint_roads(lorry, 1.8)
	old_way.paint_roads(lorry, 1.8)
	var news := {}
	for i in ground.base.size():
		if ground.base[i] == TerrainMap.ROAD and before[i] != TerrainMap.ROAD:
			news[i] = true
	check(news.size() > 30, "The road leaves the old one")
	eq(nav.told.size(), news.size(), "cells the routes were told of")
	for i in nav.told:
		check(news.has(i), "Only ground that became road is told")
	check(ground.base == old_way.base, "The same road")
	check(ground.cov == old_way.cov and ground.cdir == old_way.cdir, "The same cover")
	var routes := _routes(nav)
	for i in ground.base.size():
		nav.terrain_changed(i)
	check(_routes(nav) == routes, "Every cell's routes were up to date")
	old_way.world.free()
	w.free()


## A side's whole network laid at once held up the battle, so once it's on, a
## road goes down a few stretches a tick, and comes out as it does laid at once.
func test_a_battles_roads_are_laid_over_several_ticks_and_come_out_the_same() -> void:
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
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var polys := []
	for road in 4:
		var poly := PackedVector3Array()
		for k in 100:
			poly.append(Vector3(rng.randf_range(-28, 28), 0, rng.randf_range(-28, 28)) if k % 25 == 0
				else poly[k - 1] + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)))
		polys.append(poly)
	var grounds: Array[TerrainMap] = []
	for spread: bool in [false, true]:
		var w := World.new()
		w.srv = true
		w.settings = {"seed": 3}
		w.terrain = TerrainMap.new(w)
		w.water = WaterMap.new(w)
		w.nav = Nav.new()
		w.nav.terrain = w.terrain
		w.nav.recompute_all()
		w.nav.finalize()
		w.terrain.add_crater(Vector3(4, 0, 3), 2.0)
		w.terrain.tick(1 << 30)
		w.loaded = spread
		w.time = 60.0 if spread else 0.0
		grounds.append(w.terrain)
	var at_once := grounds[0]
	var battle := grounds[1]
	var bare := battle.base.duplicate()
	at_once.paint_roads(polys, 1.8)
	battle.paint_roads(polys, 1.8)
	check(battle.base == bare, "The tick that asks for the road lays none of it")
	var version := battle.version
	battle.tick()
	check(battle.base != bare and battle.base != at_once.base, "Some of it goes down each tick")
	eq(battle.version, version, "what's drawn from the ground waits for the whole road")
	var ticks := 1
	while not battle._laying.is_empty() and ticks < 100:
		battle.tick()
		ticks += 1
	check(ticks <= TerrainMap.LAY_TICKS, "It's all down in half a second (%d ticks)" % ticks)
	check(battle.version > version, "What's drawn from the ground hears of it")
	check(battle.base == at_once.base, "The same road")
	check(battle.cov == at_once.cov and battle.cdir == at_once.cdir, "The same cover")
	check(_routes(battle.world.nav) == _routes(at_once.world.nav), "The same weights for the routes")
	for g in grounds:
		g.world.free()


func _routes(nav: Nav) -> Array:
	var out := []
	for g: NavRaster in [nav.inf, nav.veh, nav.tracked]:
		out.append([g.solid.duplicate(), g.weight.duplicate()])
	return out


func test_road_updates_paint_only_changed_geometry_and_preserve_road() -> void:
	var w := World.new()
	w.has_view = false
	var ground := Ground.new(w)
	w.terrain = ground
	var first := PackedVector3Array([Vector3(-20, 0, 0), Vector3(20, 0, 0)])
	var town := PackedVector3Array([Vector3(-20, 0, 10), Vector3(20, 0, 10)])
	w.roads = [[first], [], [town]]
	w._rebuild_roads()
	assert(ground.calls.size() == 2 and ground.calls[0][1] == 1.8 and ground.calls[1][1] == 2.4)
	ground.calls.clear()
	w._rebuild_roads()
	assert(ground.calls.is_empty(), "An unchanged network must not repaint roads")
	var added := PackedVector3Array([Vector3(0, 0, 30), Vector3(20, 0, 30)])
	w.roads[0].append(added)
	w._rebuild_roads()
	assert(ground.calls.size() == 1 and ground.calls[0][0] == [added], "A new supply route must not repaint existing town streets")
	assert(ground.base[ground.idx_of(Vector3(10, 0, 30))] == TerrainMap.ROAD)
	ground.calls.clear()
	var moved := PackedVector3Array([Vector3(0, 0, 40), Vector3(20, 0, 40)])
	w.roads[0][1] = moved
	w._rebuild_roads()
	assert(ground.calls.size() == 1 and ground.calls[0][0] == [moved], "Same-length route geometry changes must be painted")
	assert(ground.base[ground.idx_of(Vector3(10, 0, 40))] == TerrainMap.ROAD)
	ground.calls.clear()
	w.roads[0].erase(first)
	w._rebuild_roads()
	assert(ground.calls.is_empty(), "Removing a route retains existing terrain roads without repainting")
	assert(ground.base[ground.idx_of(Vector3.ZERO)] == TerrainMap.ROAD)
	check_raster(w)
	check_verges(w)
	w.has_view = true
	var view := RoadView.new()
	w.atmo = view
	w.add_child(view)
	w._rebuild_roads()
	assert(view.calls.size() == 2, "The view must build even if terrain was painted before it existed")
	var town_mesh: MeshInstance3D = w._road_meshes[2]
	w._rebuild_roads()
	assert(view.calls.size() == 2, "Unchanged roads must retain their mesh")
	# A local host can finish its routes after this client laid the roads.
	w.loaded = false
	w.client_load.ground_part = 2
	w._rpc_roads([[moved, first], [], w.roads[2]])
	assert(view.calls.size() == 3 and w._road_meshes[2] == town_mesh, "Only the changed team's road mesh is rebuilt")
	w.roads[0].clear()
	w._rebuild_roads()
	assert(w._road_meshes[0] == null and w._road_meshes[2] == town_mesh)
	w.free()


func check_verges(w: World) -> void:
	w.water = WaterMap.new(w)
	var view := Atmosphere.new()
	view.world = w
	w.water.bridges = [[Vector3(-10, 0, 0), Vector3(10, 0, 0), 3.9, "bridge"]]
	assert(view._road_deck_distance(Vector3.ZERO) < 0.0, "Gravel must not cover bridge paving")
	assert(is_zero_approx(view._road_deck_distance(Vector3(10, 0, 0))), "The road meets the exact end of the deck")
	assert(view._road_deck_distance(Vector3(11, 0, 0)) > 0.0 and view._road_deck_distance(Vector3(0, 0, 4)) > 0.0, "Roads outside the deck remain visible")
	view.road_mat = ShaderMaterial.new()
	for team in [0, 2]:
		var mesh := view.make_road_mesh([PackedVector3Array([Vector3.ZERO, Vector3(40, 0, 0)])], team)
		var arrays := mesh.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var deck_distances: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		assert(deck_distances.size() == vertices.size(), "Every road vertex carries the bridge clipping boundary")
		assert(deck_distances[18].x < 0.0 and deck_distances[deck_distances.size() - 1].x > 0.0, "The mesh distinguishes the deck from its approach")
		assert(vertices.size() == 960, "Road panels follow terrain along and across the carriageway")
		assert(uvs[0].x < 0.0 and uvs[uvs.size() - 2].x > 1.0, "Shoulders extend beyond the original driving surface")
		assert(is_equal_approx(mesh.mesh.get_aabb().size.z, 8.8 if team == 2 else 7.8))
		mesh.free()
	view.free()
	w.water.bridges.clear()
	w.roads[2] = [PackedVector3Array([Vector3(-100, 0, 0), Vector3(100, 0, 0)]),
		PackedVector3Array([Vector3(0, 0, -100), Vector3(0, 0, 100)])]
	var mg := MapGen.new(w)
	var town := TownGen.new(mg)
	town.rect = Rect2(-10, -10, 20, 20)
	var state := mg.rng.state
	town._road_verges()
	assert(town.decor.size() > 0)
	var first := town.decor.duplicate(true)
	for item in first:
		assert(town._road_dist(item[1]) >= 3.4, "Markers stay off intersecting roads")
		assert(not town.rect.grow(8).has_point(Vector2(item[1].x, item[1].z)), "No country markers on town pavements")
	town.decor.clear()
	town._road_verges()
	assert(town.decor == first and mg.rng.state == state, "Dressing repeats without changing gameplay randomness")
	var blocked: Vector3 = first[0][1]
	mg._place([Vector2(blocked.x, blocked.z), Vector2(3, 3), 0.0])
	town.decor.clear()
	town._road_verges()
	for item in town.decor:
		assert(item[1].distance_to(blocked) > 3.0, "Dressing avoids occupied building lots")
	w.water.rivers = [{"pts": PackedVector3Array([Vector3(-110, 0, 0), Vector3(110, 0, 0)]), "w": 14.0}]
	town.decor.clear()
	town._road_verges()
	for item in town.decor:
		assert(not w.water.wet_at(item[1]), "No roadside furniture in water")
	w.water.rivers.clear()

func check_raster(w: World) -> void:
	var fast := TerrainMap.new(w)
	var reference := ReferenceGround.new(w)
	for i in range(0, fast.base.size(), 13):
		fast.base[i] = TerrainMap.WATER
		reference.base[i] = TerrainMap.WATER
	var rng := RandomNumberGenerator.new()
	rng.seed = 917
	var segments := [
		PackedVector3Array([Vector3(-600, 0, -600), Vector3(600, 0, 600)]),
		PackedVector3Array([Vector3(500, 0, -500), Vector3(-500, 0, 500)]),
		PackedVector3Array([Vector3(-60, 0, 0.5), Vector3(60, 0, 0.5)]),
		PackedVector3Array([Vector3(0.5, 0, -60), Vector3(0.5, 0, 60)]),
		PackedVector3Array([Vector3.ZERO, Vector3.ZERO]),
	]
	for i in 40:
		segments.append(PackedVector3Array([
			Vector3(rng.randf_range(-80, 80), 0, rng.randf_range(-80, 80)),
			Vector3(rng.randf_range(-80, 80), 0, rng.randf_range(-80, 80)),
		]))
	for fresh in [true, false]:
		fast._fresh = fresh
		reference._fresh = fresh
		for segment in segments:
			var width := rng.randf_range(0.1, 4.0)
			fast.paint_roads([segment], width)
			reference.paint_roads([segment], width)
			assert(fast.base == reference.base, "Road strip must match exhaustive cell-distance rasterization")
			assert(fast.cov == reference.cov and fast.cdir == reference.cdir, "Cover semantics must stay identical")


## A joining player's roads are worked out on a worker while the ground is
## shaped (ClientLoad._roads_job), from the roads, the town's wide streets and the
## bridges as they came: the mesh made of that is the mesh made at once.
func test_roads_worked_out_ahead_are_the_roads_made_at_once() -> void:
	var w := World.new()
	w.has_view = false
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.water.bridges = [[Vector3(-10, 0, 0), Vector3(10, 0, 0), 3.9, "bridge"]]
	w.decor = [["street_wide", Vector3(0, 0, 10), 0.0, Vector3(30, 0, 9)], ["lamp", Vector3.ZERO, 0.0, Vector3.ONE]]
	var view := Atmosphere.new()
	view.world = w
	view.road_mat = ShaderMaterial.new()
	w.atmo = view
	w.roads = [[PackedVector3Array([Vector3(-30, 0, 0), Vector3(30, 0, 0)])], [],
		[PackedVector3Array([Vector3(-40, 0, 10), Vector3(40, 0, 10)]), PackedVector3Array([Vector3(0, 0, 10), Vector3(0, 0, 40)])]]
	eq(RoadRibbons.street_wides(w.decor).size(), 1, "wide streets in the decor")
	w.client_load._roads_asked = w.roads.duplicate(true)
	w.client_load._roads_made = [[], [], []]
	w.client_load._roads_wides = RoadRibbons.street_wides(w.decor)
	w.client_load._roads_bridges = w.water.bridges.duplicate(true)
	w.client_load._roads_task = WorkerThreadPool.add_task(w.client_load._roads_job)
	for t in [0, 2]:
		var ahead := w.client_load.roads_ahead(t)
		check(w.client_load._roads_task < 0, "The worker is waited for")
		check(not ahead.is_empty(), "Kind %d's roads were worked out ahead" % t)
		var from_ahead := view.road_mesh(ahead, t)
		var at_once := view.make_road_mesh(w.roads[t], t)
		var a := at_once.mesh.surface_get_arrays(0)
		var b := from_ahead.mesh.surface_get_arrays(0)
		check((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 100, "Kind %d has its panels" % t)
		check(a[Mesh.ARRAY_VERTEX] == b[Mesh.ARRAY_VERTEX], "Kind %d: the same panels" % t)
		check(a[Mesh.ARRAY_TEX_UV] == b[Mesh.ARRAY_TEX_UV] and a[Mesh.ARRAY_TEX_UV2] == b[Mesh.ARRAY_TEX_UV2], "Kind %d: the same kerbs and decks" % t)
		check(w.client_load.roads_ahead(t).is_empty(), "What was worked out ahead is used once")
		from_ahead.free()
		at_once.free()
	check(w.client_load.roads_ahead(1).is_empty(), "No roads of a kind, nothing ahead")
	# roads that changed since they were asked for are made afresh
	w.client_load._roads_asked = [[PackedVector3Array([Vector3(-30, 0, 5), Vector3(30, 0, 5)])], [], []]
	w.client_load._roads_made = [[1], [], []]
	check(w.client_load.roads_ahead(0).is_empty(), "Roads that changed meanwhile aren't the ones worked out")
	view.free()
	w.free()
