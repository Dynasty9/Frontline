extends UnitTest
## The short turf round an eye near the ground (Turf).


func _meadow() -> Grass:
	var world := World.new()
	world.settings = {"seed": 3}
	world.terrain = TerrainMap.new(world)
	world.terrain.landform.peak = 100.0
	world.terrain.landform.heights.resize(world.terrain.landform.n * world.terrain.landform.n)
	world.terrain.landform.heights.fill(0.0)
	world.terrain.dh.fill(0.0)
	var atmosphere := Atmosphere.new()
	atmosphere.world = world
	atmosphere.biome_img = Image.create(1, 1, false, Image.FORMAT_RF)
	atmosphere.biome_img.fill(Color(0.7, 0.0, 0.0))
	var grass := Grass.new()
	grass.atmo = atmosphere
	grass.HALF = MapDims.HALF
	grass.level = 2
	grass._blocked.resize(MapDims.N * MapDims.N)
	grass._blocked.fill(0)
	grass.mat = ShaderMaterial.new()
	grass.turf = Turf.new()
	grass.turf.grass = grass
	grass.turf.mat = ShaderMaterial.new()
	grass.turf.meshes = [Turf.blades(), Turf.herbs()]
	grass.add_child(grass.turf)
	add_child(grass)
	return grass


func _bury(grass: Grass) -> void:
	var atmosphere := grass.atmo
	var world := atmosphere.world
	grass.free()
	atmosphere.free()
	world.free()


## Frames till nothing's left to grow round `eye`.
func _settle(turf: Turf, eye: Vector3) -> void:
	for i in 600:
		turf.follow(eye, 0.0)
		if turf._task < 0 and turf._queue.is_empty() and turf._placed.is_empty():
			return
		await get_tree().process_frame


func test_turf_is_short_fine_and_cheap() -> void:
	for mesh: ArrayMesh in [Turf.blades(), Turf.herbs()]:
		var box := mesh.get_aabb()
		check(box.position.y >= 0.0 and box.end.y < 0.2, "Turf is no taller than a hand")
		var corners: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		check(corners.size() <= 150, "A tuft of turf costs no more than one of the meadow's (%d corners)" % corners.size())


func test_turf_grows_only_round_an_eye_near_the_ground() -> void:
	var grass := _meadow()
	var turf := grass.turf
	turf.follow(Vector3(2.0, 40.0, 2.0), 0.0)
	check(turf._queue.is_empty() and turf._running.is_empty(), "A commander's view grows none")
	await _settle(turf, Vector3(2.0, 1.7, 2.0))
	var tufts := 0
	for key: Vector2i in turf._built:
		check(Turf.wanted(key, Vector2i.ZERO, 0), "It stops where single blades can't be told apart")
		for node: MultiMeshInstance3D in turf._built[key]:
			tufts += node.multimesh.instance_count
	for node: MultiMeshInstance3D in turf._built[Vector2i(-3, 0)]:
		check(node.multimesh.visible_instance_count >= 0 and node.multimesh.visible_instance_count < node.multimesh.instance_count, "Fewer tufts are drawn further off")
	check(turf._built.size() > 30 and tufts > 2000, "It covers the ground round him (%d cells, %d tufts)" % [turf._built.size(), tufts])
	await _settle(turf, Vector3(102.0, 1.7, 2.0))
	check(turf._built.has(Vector2i(25, 0)) and not turf._built.has(Vector2i.ZERO), "It goes with him")
	turf.follow(Vector3(102.0, 40.0, 2.0), 0.0)
	check(turf._built.is_empty(), "Back up in the air it's gone")
	_bury(grass)


func test_turf_keeps_off_what_is_built_and_regrows_where_the_ground_changed() -> void:
	var grass := _meadow()
	var turf := grass.turf
	var eye := Vector3(2.0, 1.7, 2.0)
	await _settle(turf, eye)
	var before: Array = turf._built[Vector2i.ZERO].duplicate()
	check(not before.is_empty(), "Turf stands on open ground")
	var far_before: Array = turf._built[Vector2i(-2, 0)].duplicate()
	grass._blocked.fill(1)
	grass._generation += 1
	turf.regrow({Vector2i.ZERO: true})
	check(turf._built[Vector2i.ZERO] == before, "The old turf stands till the new is made")
	await _settle(turf, eye)
	check(turf._built[Vector2i.ZERO].is_empty(), "None grows through a floor")
	check(turf._built[Vector2i(-2, 0)] == far_before, "Turf on ground that didn't change is left alone")
	_bury(grass)
