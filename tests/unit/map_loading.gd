extends UnitTest
## Laying a map out: the shortcuts a host's loading takes (the routes weighed
## once at the end, the fords' depths read in one pass, the graphs handed their
## points whole) leave everything as weighing it cell by cell would.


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
	w.has_view = false
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	return w


func _put(w: World, id: int, kind: String, pos: Vector3, yaw: float, size: Vector3) -> Structure:
	var st := Structure.new()
	st.world = w
	st.eid = id
	st.skind = kind
	st.yaw = yaw
	st.size = size
	st.position = pos
	w._register(st)
	w.add_child(st)
	st.on_spawned()
	w._shash_add(st)
	w.terrain.structure_changed(st, true)
	return st


## What the routes hold of every cell.
func _weighed(nav: Nav) -> Array:
	return [nav.ikind.duplicate(), nav.vkind.duplicate(), nav.tkind.duplicate(), nav.inf.solid.duplicate(), nav.inf.weight.duplicate(),
		nav.veh.solid.duplicate(), nav.veh.weight.duplicate(), nav.tracked.solid.duplicate(), nav.tracked.weight.duplicate(),
		nav.hnav_i._solid.duplicate(), nav.hnav_i._weight.duplicate(), nav.hnav_v._solid.duplicate(), nav.hnav_v._weight.duplicate()]


func test_a_map_weighed_once_at_the_end_is_as_each_cell_weighed_afresh() -> void:
	var w := _small_world()
	var tm := w.terrain
	tm.hold_nav()
	# walls, a heap of rubble and a pond with a ford, put down while the routes are held
	_put(w, 1, "tall_wall", Vector3(-8, 0, -6.5), 0.0, Vector3(10, 2.6, 0.5))
	_put(w, 2, "low_wall", Vector3(9, 0, 4.5), 0.6, Vector3(8, 1.0, 0.5))
	_put(w, 3, "rubble", Vector3(4, 0, -12), 0.3, Vector3(4, 1, 3))
	var gone := _put(w, 4, "tall_wall", Vector3(-14, 0, 12.5), 1.1, Vector3(6, 2.6, 0.5))
	w.nav.remove_structure(gone)
	for z in range(40, 52):
		for x in range(8, 30):
			var i := z * 64 + x
			tm.base[i] = TerrainMap.WATER if x > 14 and x < 24 else TerrainMap.SHALLOW
	for i in tm.dh.size():
		tm.dh[i] = -0.2 - 0.9 * absf(sin(i * 0.37))
	check(w.nav.ikind.count(Nav.SOLID) == 0, "Nothing is weighed while the map is being laid out")
	tm._every_cell_changed()
	tm.release_nav()
	check(tm._nav_weighed, "Released with every cell changed, the whole grid is weighed in one pass")
	check(w.nav.ikind.count(Nav.SOLID) > 0, "The walls and the deep water are in it")
	# the cover round the walls, settled: only a cell that came out rubble is weighed again
	tm.tick(1 << 30)
	check(tm.rubble.count(1) > 0, "The rubble heap marked its cells")
	var settled := _weighed(w.nav)
	for i in 64 * 64:
		w.nav._recompute(i)
	var afresh := _weighed(w.nav)
	for k in settled.size():
		check(settled[k] == afresh[k], "Weighing every cell again changes nothing (array %d)" % k)
	w.free()


## Routes that count the cells they're told of.
class CountingNav:
	extends Nav
	var told := 0

	func terrain_changed(idx: int) -> void:
		told += 1
		super(idx)


func test_in_battle_the_routes_are_told_only_of_ground_that_changed() -> void:
	var w := _small_world()
	var tm := w.terrain
	var nav := CountingNav.new()
	nav.terrain = tm
	w.nav = nav
	tm.hold_nav()
	var wall := _put(w, 1, "tall_wall", Vector3(-8, 0, -6.5), 0.4, Vector3(20, 2.6, 0.5))
	_put(w, 2, "low_wall", Vector3(9, 0, 4.5), 0.6, Vector3(8, 1.0, 0.5))
	tm._every_cell_changed()
	tm.release_nav()
	tm.tick(1 << 30)
	nav.finalize()
	check(nav.hnav_i.built, "The battle is on: the routes' graphs are built")
	# the wall comes down, and leaves a heap of rubble over part of where it stood
	nav.told = 0
	nav.remove_structure(wall)
	w._shash_remove(wall)
	wall.gone = true
	tm.structure_changed(wall, false)
	_put(w, 3, "rubble", Vector3(-10, 0, -6.5), 0.4, Vector3(4, 1, 3))
	var queued := tm._queue.size()
	var before := tm.rubble.duplicate()
	tm.tick(1 << 30)
	var changed := 0
	for i in 64 * 64:
		changed += 1 if tm.rubble[i] != before[i] else 0
	check(changed > 0 and changed < queued / 2, "The rubble covers some of the ground looked at again (%d of %d)" % [changed, queued])
	check(nav.told == changed, "Only those cells are told to the routes (%d told, %d changed)" % [nav.told, changed])
	# and nothing was missed: every cell weighed again comes out the same
	var settled := _weighed(nav)
	for i in 64 * 64:
		nav._recompute(i)
	var afresh := _weighed(nav)
	for k in settled.size():
		check(settled[k] == afresh[k], "Weighing every cell again changes nothing (array %d)" % k)
	w.free()


func test_the_fords_read_in_one_pass_are_the_cells_asked_one_by_one() -> void:
	var w := _small_world()
	var tm := w.terrain
	var water := w.water
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	water.deck.resize(64 * 64)
	water.deck.fill(0)
	for i in 64 * 64:
		var roll := rng.randf()
		tm.base[i] = TerrainMap.SHALLOW if roll < 0.5 else (TerrainMap.WATER if roll < 0.7 else TerrainMap.GROUND)
		if rng.randf() < 0.1:
			water.deck[i] = 1
	# beds either side of what a man can wade, changing within a cell
	for i in tm.dh.size():
		tm.dh[i] = WaterMap.WADE + rng.randf_range(-0.4, 0.4)
	var asked := PackedInt32Array()
	for i in 64 * 64:
		if tm.base[i] == TerrainMap.SHALLOW and water.cell_too_deep(tm.center(i)):
			asked.append(i)
	check(asked.size() > 200 and asked.size() < 1800, "Some fords are too deep, some not (%d)" % asked.size())
	check(water.fords_too_deep() == asked, "The same cells, in the map's order")
	w.free()


func test_graphs_handed_their_points_whole_are_those_built_call_by_call() -> void:
	var w := _small_world()
	_put(w, 1, "tall_wall", Vector3(-8, 0, -6.5), 0.0, Vector3(14, 2.6, 0.5))
	_put(w, 2, "tall_wall", Vector3(6, 0, 9.5), 1.2, Vector3(12, 2.6, 0.5))
	var danger := PackedFloat32Array()
	danger.resize(HNav.NC * HNav.NC)
	danger[5] = 2.0
	danger[6] = 1.0
	# the same graph three ways. Marked: one side's danger known before it's
	# built, so that side's copy is weighed as it's filled. Calm: no danger
	# known when it's built (each side's copy the plain graph over again), the
	# danger marked after. By call: Godot's own graphs, filled a call at a time.
	var marked := HNav.new(w.nav.inf, false)
	var calm := HNav.new(w.nav.inf, false)
	var by_call := HNav.new(w.nav.inf, false)
	by_call.graphs = [AStar3D.new(), AStar3D.new(), AStar3D.new()]
	by_call.g_team = [by_call.graphs[1], by_call.graphs[2]]
	for h: HNav in [marked, calm, by_call]:
		h._solid = w.nav.inf.solid
		h._weight = w.nav.inf.weight
		if h != calm:
			h.danger[0] = danger
		h.build()
	calm.set_danger(0, danger)
	for h: HNav in [calm, by_call]:
		eq(h.next_id, marked.next_id, "As many nodes")
		check(h.node_cell == marked.node_cell and h.mids == marked.mids and h.node_base == marked.node_base, "The same entrances and links")
		for g in 3:
			eq(h.graphs[g].get_point_count(), marked.graphs[g].get_point_count(), "As many points in graph %d" % g)
	check(not (by_call.cl_mids[5] as Dictionary).is_empty(), "The cluster in danger has links")
	for m: int in by_call.cl_mids[5]:
		near(by_call.g_team[0].get_point_weight_scale(m), float(by_call.node_base[m]) * 3.0, 0.0001, "A link through danger weighs the more for it")
		near(by_call.g_team[1].get_point_weight_scale(m), float(by_call.node_base[m]), 0.0001, "and not to the side that sees none")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var routed := 0
	var wary := 0
	for q in 80:
		var a := Vector2i(rng.randi_range(4, 59), rng.randi_range(4, 59))
		var b := Vector2i(rng.randi_range(4, 59), rng.randi_range(4, 59))
		if w.nav.inf.is_point_solid(a) or w.nav.inf.is_point_solid(b):
			continue
		var plain := marked.route(a, b, -1, 0.0)
		check(not plain.is_empty(), "There's a way from %s to %s" % [a, b])
		check(calm.route(a, b, -1, 0.0) == plain, "The plain graph is the same however it was filled")
		check(marked.route(a, b, 1, 1.0) == plain and calm.route(a, b, 1, 1.0) == plain, "A side that knows of no danger plans on the plain graph over again")
		var careful := marked.route(a, b, 0, 1.0)
		check(calm.route(a, b, 0, 1.0) == careful, "Danger known before the graph was built weighs as danger marked after")
		routed += 1
		if careful != plain:
			wary += 1
	check(routed > 40, "Routes were compared (%d)" % routed)
	check(wary > 0, "and some went round the danger")
	w.free()
