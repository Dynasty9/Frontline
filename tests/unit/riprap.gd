extends UnitTest
## The banks' rip rap (RipRap): where it's laid, that every peer lays it the
## same, and what it does to a man and a vehicle on it.

var world: World
var pts := PackedVector3Array()


func before_each() -> void:
	MapDims.configure(256, true)
	TerrainMap.N = 256
	TerrainMap.H = 128.0
	TerrainMap.DN = 512
	world = World.new()
	world.has_view = false
	world.settings = {"seed": 3}
	world.terrain = TerrainMap.new(world)
	world.water = WaterMap.new(world)
	# a river straight down the west for its first half, then swinging in
	# tight bends; a ford and a bridge (of a kind the map has never had) on the
	# straight; the sea along the east with a harbour quay
	var z := -140.0
	while z <= 140.0:
		pts.append(Vector3(-40.0 + (28.0 * sin(z * 0.03) if z > 0.0 else 0.0), 0, z))
		z += 10.0
	var w := world.water
	w.rivers = [{"pts": pts, "w": 18.0}]
	w.fords = [Vector3(-40, 0, -100)]
	w.coast = {"x": 92.0, "s": 0.0}
	w.bridges = [[Vector3(-54, 0, -60), Vector3(-26, 0, -60), 3.9, "pontoon"],
		[Vector3(w.coast_x(0.0) - 8.0, 0, 0), Vector3(w.coast_x(0.0) + 26.0, 0, 0), 4.5, "quay"]]
	w.paint_kinds()


func after_each() -> void:
	world.free()


func _on(x: float, z: float) -> bool:
	return world.terrain.riprap[world.terrain.idx_of(Vector3(x, 0, z))] == 1


func test_armour_goes_where_the_water_scours() -> void:
	var w := world.water
	check(w.riprap != null and not w.riprap.is_empty(), "The banks get rip rap")
	# the bend at z = 50 bulges east: its outer bank is the east one
	var apex := pts[19]
	eq(apex.z, 50.0)
	check(_on(apex.x + 10.5, 50.0), "The outer bank of a tight bend is armoured")
	check(not _on(apex.x - 10.5, 50.0), "The inner bank, where the river drops its silt, is not")
	check(not _on(-50.5, -30.0) and not _on(-29.5, -30.0), "A straight reach away from everything is left as it is")
	# the bridge's ends, on both banks either side of its deck
	check(_on(-29.5, -54.0) and _on(-29.5, -66.0), "Round the east abutment")
	check(_on(-50.5, -54.0) and _on(-50.5, -66.0), "Round the west abutment")
	check(not _on(-29.5, -60.0) and not _on(-26.5, -60.0), "Never under the bridge itself")
	# the ford's approaches
	check(_on(-29.5, -100.0) and _on(-50.5, -100.0), "Both approaches to a ford")
	# the harbour: the shore either side of the quay, not the open beach
	check(_on(w.coast_x(14.0) - 2.0, 14.0) and _on(w.coast_x(-20.0) - 2.0, -20.0), "The shore by the quay")
	check(not _on(w.coast_x(0.0) - 2.0, 0.0), "Not the quay's own footing")
	check(not _on(w.coast_x(-100.0) - 2.0, -100.0), "The beach away from the harbour stays sand")
	# up the bank, not across the field: a river's within a few metres of the
	# water, the harbour's no further back than the beach goes
	var i := world.terrain.riprap.find(1)
	while i >= 0:
		var c := world.terrain.center(i)
		var up := -w.riprap.into(w.riprap.patch_at(c.x, c.z), c.x, c.z)
		check(up < (5.0 if c.x < 0.0 else 12.0), "Stone at %s lies on a bank" % c)
		i = world.terrain.riprap.find(1, i + 1)


func test_every_peer_lays_the_same_stone() -> void:
	var w := world.water
	var before := world.terrain.riprap.duplicate()
	var again := RipRap.plan(w)
	eq(again.centres, w.riprap.centres, "patches")
	eq(again.radii, w.riprap.radii, "their sizes")
	# a joining player's copy of the shapes (ClientLoad._lay_ground) comes out the same
	var other := WaterMap.new(world)
	other.from_dict(w.to_dict())
	var theirs := RipRap.plan(other)
	eq(theirs.centres, w.riprap.centres, "a peer's patches")
	check(theirs.paint(world.terrain, w.deck).is_empty(), "Painted again it changes nothing")
	check(world.terrain.riprap == before, "The same cells")


func test_rough_going_and_a_little_cover() -> void:
	var tm := world.terrain
	var stone := Vector3(pts[19].x + 10.5, 0, 50.0)
	var grass := Vector3(-50.5, 0, -30.0)
	eq(tm.kind_at(stone), TerrainMap.RIPRAP, "kind")
	eq(TerrainMap.KIND_NAMES[tm.kind_at(stone)], "Rip rap")
	check(tm.speed_mul(stone, false) < 0.75, "Slow going on foot")
	check(tm.speed_mul(stone, true, false) < tm.speed_mul(stone, true, true), "Worse for wheels than tracks")
	check(tm.nav_weight(tm.idx_of(stone), false) > tm.nav_weight(tm.idx_of(grass), false), "Routes go round it where they can")
	check(tm.hit_mul(stone, grass, true) < tm.hit_mul(stone, grass, false), "Lying among the stones hides a man")
	check(tm.hit_mul(stone, grass, false) <= 1.0, "Standing, they hide little")
	eq(tm.cover_at(stone), TerrainMap.LIGHT, "Light cover")
	check(tm.cover_at(grass) < TerrainMap.LIGHT, "(the bank upstream: none)")
	# a road laid over the bank later wins: no stone on the carriageway
	tm.base[tm.idx_of(stone)] = TerrainMap.ROAD
	check(tm.kind_at(stone) == TerrainMap.ROAD, "A road over it is a road")
	world.water.paint_kinds()
	check(tm.riprap[tm.idx_of(stone)] == 0, "And none is laid on it")


## (view) The beds carve cuts are shown in the heights' texture: every pixel's
## first half the ground's height there now, its second the geology as the
## landform left it. A carve on a worker (a joining player's ground) leaves
## the texture to the main thread, which then shows the same.
func test_the_heights_texture_shows_what_was_carved() -> void:
	var tm := world.terrain
	tm.deform_img = Image.create(TerrainMap.DN, TerrainMap.DN, false, Image.FORMAT_RGF)
	tm.deform_img.fill(Color(0.0, 7.0, 0.0))
	world.water.carve()
	check(world.water._carved.is_empty(), "A carve on the main thread shows its work at once")
	var shown := tm.deform_img.get_data().to_float32_array()
	var lowered := 0
	var wrong := 0
	for i in tm.dh.size():
		if tm.dh[i] != 0.0:
			lowered += 1
		if shown[i + i] != tm.dh[i] or shown[i + i + 1] != 7.0:
			wrong += 1
	check(lowered > 1000, "The river and the sea are carved (%d heights)" % lowered)
	eq(wrong, 0, "pixels that differ from the heights, or lost their geology")
	check(not tm.deform_dirty.is_empty(), "The view is told the texture changed")
	# again, on a worker: nothing shown until the main thread takes it over
	tm.dh.fill(0.0)
	tm.deform_img.fill(Color(0.0, 7.0, 0.0))
	var task := WorkerThreadPool.add_task(world.water.carve)
	WorkerThreadPool.wait_for_task_completion(task)
	check(not world.water._carved.is_empty(), "A worker's carve leaves the texture alone")
	check(tm.deform_img.get_data().to_float32_array() != shown, "Nothing is shown before the main thread shows it")
	world.water.show_carved()
	check(tm.deform_img.get_data().to_float32_array() == shown, "Then the texture is the one a main-thread carve makes")


## (view) A battle still loading has its stones laid out on a worker, from the
## ground as it was when the laying began, and raised when that's done: the
## same stones, each where laying them at once puts it.
func test_stones_laid_on_a_worker_are_the_stones_laid_at_once() -> void:
	var tm := world.terrain
	world.water.carve()
	var at_once := RipRapView.new()
	add_child(at_once)
	at_once.build(world, world.water.riprap, null)
	check(at_once.stones > 500, "The banks' stones are laid (%d)" % at_once.stones)
	check(not at_once.warming(), "Laid at once, there's nothing to wait for")
	var later := RipRapView.new()
	add_child(later)
	later.build(world, world.water.riprap, null, true)
	check(later.warming() and later.stones == 0, "Laid on a worker, the view says it's still at it")
	# (a house goes up on the bank meanwhile: the laying keeps the ground it began with)
	tm.solid.fill(1)
	var frames := 0
	while later.warming() and frames < 600:
		await get_tree().process_frame
		frames += 1
	tm.solid.fill(0)
	eq(later.stones, at_once.stones, "stones raised once the worker has laid them out")
	eq(later.get_child_count(), at_once.get_child_count(), "squares of each shape")
	for i in mini(later.get_child_count(), at_once.get_child_count()):
		var a := (at_once.get_child(i) as MultiMeshInstance3D).multimesh
		var b := (later.get_child(i) as MultiMeshInstance3D).multimesh
		check(a.buffer == b.buffer, "Square %d holds the same stones" % i)
	# laid again before the worker is done: the first laying is let go
	later.build(world, world.water.riprap, null, true)
	later.build(world, world.water.riprap, null)
	check(not later.warming(), "A laying at once waits out the one before it")
	eq(later.stones, at_once.stones, "stones, laid again")
	at_once.free()
	later.free()


## (view) The squares of stone are listed with the sun's reach (SunReach) as
## soon as there's a camera to list them with, whichever comes first.
func test_the_stones_are_listed_with_the_suns_reach() -> void:
	world.water.carve()
	var view := RipRapView.new()
	add_child(view)
	view.build(world, world.water.riprap, null)
	await get_tree().process_frame
	world.cam = RtsCamera.new()
	var reach := world.cam.sun_reach
	for i in 3:
		await get_tree().process_frame
	var listed := 0
	for block: SunReach.Block in reach._blocks:
		listed += block.meshes.size()
		for mesh: MultiMeshInstance3D in block.meshes:
			check(block.bounds.grow(0.01).encloses(mesh.multimesh.custom_aabb), "the box listed holds every shape of stone in the square")
	eq(listed, view.get_child_count(), "every square of stones is listed, once")
	# (each stone, its corners knocked out as far as the shader knocks them)
	var laid := RipRapView.lay(world.water.riprap, world.terrain, world.water, world.terrain.base, world.terrain.solid)
	for square: Array in laid.values():
		for stones: Array in square[0]:
			for i in range(0, stones.size(), 25):
				var stone: Transform3D = stones[i]
				var box := (stone * Res.alpine_stone(0).get_aabb().grow(0.1)).grow(-0.01)
				box.position.y += world.terrain.deform_at(stone.origin)
				check(reach._blocks.any(func(b: SunReach.Block) -> bool: return b.bounds.encloses(box)), "a stone at %s is in a listed box" % stone.origin)
	world.cam.free()
	view.free()


## (view) Each square of stones steps down its levels of detail by the size its
## biggest stone is laid at, not the two metres the scanned mesh is (as
## SandbagWalls): the renderer knows nothing of a MultiMesh copy's scale.
func test_the_stones_are_judged_by_the_size_they_are_laid_at() -> void:
	world.water.carve()
	var view := RipRapView.new()
	add_child(view)
	view.build(world, world.water.riprap, null)
	# (the stones as laid, square by square and shape by shape, in the order
	# they're raised: the renderer here keeps no copies' transforms to read)
	var biggest: Array[float] = []
	var laid := RipRapView.lay(world.water.riprap, world.terrain, world.water, world.terrain.base, world.terrain.solid)
	for square: Array in laid.values():
		for stones: Array in square[0]:
			if stones.is_empty():
				continue
			var most := 0.0
			for stone: Transform3D in stones:
				var s := stone.basis.get_scale()
				most = maxf(most, maxf(s.x, maxf(s.y, s.z)))
			biggest.append(most)
	eq(view.get_child_count(), biggest.size(), "a MultiMesh for each shape in each square")
	check(not biggest.is_empty(), "stones were laid")
	for i in mini(biggest.size(), view.get_child_count()):
		var shape := view.get_child(i) as MultiMeshInstance3D
		near(shape.lod_bias, biggest[i], 0.001, "a square is judged by its biggest stone")
		check(shape.lod_bias > 0.1 and shape.lod_bias < 1.0, "which is smaller than the mesh")
	view.free()


## (view) A paved ford's stones: dry on the bed built up out of the river, each
## bedded in the ground with its crown showing, not a corner.
func test_a_fords_stones_lie_level_and_bedded() -> void:
	world.water.carve()
	var at := Vector3(-40, 0, -100)
	check(world.water.depth_at(at) > 0.2, "men wade the ford as nature left it")
	var st := Structure.new()
	st.world = world
	st.skind = StructureKind.STONE_FORD
	st.built = true
	st.position = at
	st.yaw = PI * 0.5
	st.size = Vector3(7.0, 0.6, 30.0)
	StructureBridges.ford_check(st)
	var across := Basis(Vector3.UP, st.yaw)
	for k in range(-12, 13):
		var p := at + across * Vector3(0, 0, k)
		check(world.terrain.deform_at(p) >= StructureBridges.FORD_TOP - 0.01, "the bed is raised at %s" % p)
		check(world.water.depth_at(p) == 0.0, "nobody wades at %s" % p)
	check(world.water.depth_at(at + across * Vector3(6.0, 0, 0)) > 0.2, "the river beside it is as it was")
	var laid_bed := world.terrain.dh.duplicate()
	world.terrain._stamp_crater(at, 2.0)
	StructureBridges.raise_ford(st)
	check(world.terrain.deform_at(at) >= StructureBridges.FORD_TOP - 0.01, "a shell digs none of it out")
	world.terrain.dh = laid_bed
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var laid := SceneryModels.ford_stones(st, rng, true)
	var stones := 0
	for m in RipRapView.SHAPES:
		for xf: Transform3D in laid[0][m]:
			stones += 1
			var half := xf.basis.get_scale().y
			check(xf.origin.y < 0.0 and xf.origin.y > -half * 0.9, "a stone at %s is bedded with its crown showing" % xf.origin)
	check(stones > 400, "the ford is paved from side to side (%d)" % stones)
	st.free()
