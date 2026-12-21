extends UnitTest

func test_bounded_cover_changes_agree_with_recomputing_it_all() -> void:
	var world := World.new()
	world.has_view = false
	world.terrain = TerrainMap.new(world)
	var terrain := world.terrain
	for kind in ["tall_wall", "low_wall", "house_wall", "sandbags", "trench", "bunker", "rubble", "floor", "wire", "helipad"]:
		for yaw in [0.0, 0.37, PI * 0.5]:
			var st := Structure.new()
			st.world = world
			st.eid = 1
			st.skind = kind
			st.yaw = yaw
			st.size = Vector3(64, 2, 1) if kind.ends_with("wall") else Vector3.ONE
			world._register(st)
			world.add_child(st)
			st.on_spawned()
			world._shash_add(st)
			terrain.structure_changed(st, true)
			if kind == "tall_wall" and yaw == 0.0:
				check(terrain._queue.size() < 600, "A long wall must queue a strip, not its circumscribed square")
			terrain.tick(1 << 30)
			verify_reference(terrain, st)
			world._shash_remove(st)
			terrain.structure_changed(st, false)
			terrain.tick(1 << 30)
			verify_reference(terrain, st)
			world.structures.clear()
			world.sim_structures.clear()
			world.fob_structures.clear()
			world.entities.clear()
			st.free()
	world.free()

## Cover is worked out from the structures near a batch's own cells, so the
## ground round one wall comes out the same by itself as in a batch that
## reaches from one corner of the map to the other.
func test_a_small_batch_agrees_with_one_across_the_map() -> void:
	var world := World.new()
	world.has_view = false
	world.terrain = TerrainMap.new(world)
	var terrain := world.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var kinds := ["tall_wall", "low_wall", "house_wall", "sandbags", "trench", "bunker", "rubble", "floor", "wire", "helipad", "tree"]
	var edge := TerrainMap.H - 3.0
	# four crowded spots: the middle of the map, a corner of World's buckets
	# off it, and two corners of the map
	var spots: Array[Vector3] = [Vector3(3, 0, -2), Vector3(160, 0, -96), Vector3(-edge, 0, -edge), Vector3(edge, 0, edge)]
	var made: Array[Structure] = []
	for n in 120:
		var st := Structure.new()
		st.world = world
		st.eid = n + 1
		st.skind = kinds[rng.randi() % kinds.size()]
		st.yaw = rng.randf_range(-PI, PI)
		st.size = Vector3(rng.randf_range(1.0, 9.0), rng.randf_range(0.5, 3.0), rng.randf_range(0.3, 4.0))
		st.built = rng.randf() < 0.8
		var at := spots[n % spots.size()] + Vector3(rng.randf_range(-14.0, 14.0), 0, rng.randf_range(-14.0, 14.0))
		st.position = Vector3(clampf(at.x, -edge, edge), 0, clampf(at.z, -edge, edge))
		world._register(st)
		world.add_child(st)
		st.on_spawned()
		world._shash_add(st)
		made.append(st)
	var all := PackedInt32Array()
	for spot in spots:
		all.append_array(_square(terrain, spot, 20))
	terrain._queue = all.duplicate()
	terrain._qhead = 0
	terrain.tick(1 << 30)
	var want := _cover_of(terrain, all)
	var covered := 0
	for i in all:
		if terrain.cov[i] > TerrainMap.LIGHT + 1:
			covered += 1
	check(covered > 200, "The spots should have heavy cover about them: %d cells" % covered)
	# wiped, and worked out again a patch at a time
	for i in all:
		terrain.cov[i] = 0
		terrain.cdir[i] = 0
		terrain.solid[i] = 0
		terrain.rubble[i] = 0
		terrain.trench[i] = 0
	var left := {}
	for i in all:
		left[i] = true
	while not left.is_empty():
		var first: int = left.keys()[rng.randi() % left.size()]
		var batch := PackedInt32Array()
		for i in _square(terrain, terrain.center(first), rng.randi_range(0, 5)):
			if left.erase(i):
				batch.append(i)
		terrain._queue = batch
		terrain._qhead = 0
		terrain.tick(1 << 30)
	check(_cover_of(terrain, all) == want, "Cover worked out a patch at a time differs from one batch across the map")
	for st in made:
		st.free()
	world.free()


func _square(terrain: TerrainMap, at: Vector3, r: int) -> PackedInt32Array:
	var cells := PackedInt32Array()
	var c := terrain.idx_of(at)
	var cx := c % TerrainMap.N
	var cz := c / TerrainMap.N
	for z in range(maxi(0, cz - r), mini(TerrainMap.N, cz + r + 1)):
		for x in range(maxi(0, cx - r), mini(TerrainMap.N, cx + r + 1)):
			cells.append(z * TerrainMap.N + x)
	return cells


func _cover_of(terrain: TerrainMap, cells: PackedInt32Array) -> PackedByteArray:
	var out := PackedByteArray()
	for i in cells:
		out.append(terrain.cov[i])
		out.append(terrain.cdir[i])
		out.append(terrain.solid[i])
		out.append(terrain.rubble[i])
		out.append(terrain.trench[i])
	return out


func verify_reference(terrain: TerrainMap, st: Structure) -> void:
	var r := ceili(st.radius + 2.0)
	var cells := PackedInt32Array()
	var before := []
	for z in range(-r, r + 1):
		for x in range(-r, r + 1):
			var i := terrain.idx_of(Vector3(x, 0, z))
			cells.append(i)
			before.append([terrain.cov[i], terrain.cdir[i], terrain.solid[i], terrain.rubble[i], terrain.trench[i]])
	# Independently queue the whole surrounding square, including every cell
	# the optimized structure bounds chose not to visit.
	terrain._queue = cells
	terrain._qhead = 0
	terrain.tick(1 << 30)
	var mismatches := 0
	for n in cells.size():
		var i := cells[n]
		if before[n] != [terrain.cov[i], terrain.cdir[i], terrain.solid[i], terrain.rubble[i], terrain.trench[i]]:
			mismatches += 1
	check(mismatches == 0, "Bounded cover update differs from exhaustive region for %s at %.2f: %d cells" % [st.skind, st.yaw, mismatches])
