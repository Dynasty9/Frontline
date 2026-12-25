extends UnitTest
class ProbeGrass extends Grass:
	func _build_chunk(c: Vector2i) -> void:
		_built[c] = []

class CaptureGrass extends Grass:
	var captured := []
	var captured_materials := []
	func _mm(mesh: Mesh, material: Material, transforms: Array, colors: Array, distance: float, label := &"") -> MultiMeshInstance3D:
		captured.append_array(transforms)
		captured_materials.append(material)
		return super._mm(mesh, material, transforms, colors, distance, label)


func test_grass_keeps_its_triangle_budget_its_roots_on_the_ground_and_its() -> void:
	var grass := CaptureGrass.new()
	var blades := grass._make_clump().surface_get_arrays(0)
	var shared: PackedVector3Array = blades[Mesh.ARRAY_VERTEX]
	var shared_uv: PackedVector2Array = blades[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = blades[Mesh.ARRAY_INDEX]
	# Each blade's corners are shared by its triangles: five a blade, not nine.
	check(shared.size() == 150, "Grass clumps share each blade's corners between its triangles")
	# (the triangles as drawn, nine corners a blade: base, base, middle, ... tip)
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in index:
		vertices.append(shared[i])
		uv.append(shared_uv[i])
	check(vertices.size() == 270, "Fine grass retains the 90-triangle clump budget")
	for i in range(0, vertices.size(), 9):
		check(vertices[i].y == 0.0 and vertices[i + 1].y == 0.0 and uv[i].y == 0.0, "Grass roots stay on the terrain with zero wind weight")
		check(vertices[i + 8].y > 0.17 and vertices[i + 8].y < 0.56 and uv[i + 8].y == 1.0, "Pointed tips retain full wind weight and varied heights")
		# Thinner blades vanish below a pixel from the battle camera, and the meadow reads as bare ground.
		check(vertices[i].distance_to(vertices[i + 1]) >= 0.016, "Grass blades stay broad enough to read from the battle camera")
	var shrub := grass._make_bush()
	var faces := shrub.get_faces()
	check(faces.size() <= 5400, "Meadow shrubs stay within an 1800-triangle budget")
	check(absf(shrub.get_aabb().position.y + 0.65) < 0.1, "Shrub roots sit at the shader's 65 cm ground offset")
	# A shrub must be a mass of leaves, not an open spray of twigs, to be seen at range:
	# its leaf cards together cover the crown's footprint at least twice over.
	var leaf_area := 0.0
	for i in range(0, faces.size(), 3):
		leaf_area += (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length() * 0.5
	var crown := shrub.get_aabb().size
	check(leaf_area >= 2.0 * crown.x * crown.z, "Meadow shrubs are dense enough to read from the battle camera")
	grass.HALF = 1536.0
	grass._stream(Vector3.ZERO)
	check(grass._queue.size() == 225, "Large maps must queue only nearby cosmetic chunks")
	check(grass._queue.front() == Vector2i.ZERO, "Nearest grass must build first")
	for key in grass._queue:
		grass._built[key] = []
	grass._queue.clear()
	grass._stream(Vector3(32, 0, 0))
	check(grass._queue.size() == 15, "Panning one chunk must reuse resident grass")
	grass._stream(Vector3(1400, 0, 1400))
	check(grass._built.is_empty() and grass._queue.size() <= 225, "Distant chunks must be evicted and new work bounded")
	for key: Vector2i in grass._queue:
		check(key.x < 48 and key.y < 48, "Streaming must stay inside map bounds")
	grass._clear()
	grass._stream(Vector3.ZERO)
	check(grass._queue.size() == 225, "Settings rebuilds must repopulate the current camera area")
	var world := World.new()
	world.decor = [["yard", Vector3.ZERO, 0.0, Vector3(10, 0.015, 8)]]
	var atmosphere := Atmosphere.new()
	atmosphere.world = world
	grass.atmo = atmosphere
	var blocked := grass._blocked_job()
	check(blocked.boxes.size() == 1 and blocked.boxes[0][1] == Vector2(5.2, 4.2), "Maintained yards exclude wild grass and shrubs")
	var bunker := Structure.new()
	bunker.skind = "bunker"
	bunker.position = Vector3(20, 40, 20)
	bunker.foot = Vector2(3, 3)
	bunker.yaw = 0.7
	world.structures.append(bunker)
	var earthworks := grass._blocked_job()
	earthworks.run()
	var bank_edge := bunker.position + Basis(Vector3.UP, bunker.yaw) * Vector3(4.6, 0, 0)
	var bank_x := floori(bank_edge.x) + (MapDims.N >> 1)
	var bank_z := floori(bank_edge.z) + (MapDims.N >> 1)
	check(earthworks.blocked[bank_z * MapDims.N + bank_x] == 1, "Bunker spoil excludes plants outside the walls at rotated headings")
	var meadow := bunker.position + Vector3(9, 0, 0)
	check(earthworks.blocked[(floori(meadow.z) + (MapDims.N >> 1)) * MapDims.N + floori(meadow.x) + (MapDims.N >> 1)] == 0, "The earthwork clearing preserves nearby meadow")
	world.structures.erase(bunker)
	bunker.free()
	world.atmo = atmosphere
	atmosphere.grass = grass
	world.building = false
	for authoritative in [false, true]:
		world.srv = authoritative
		var placed := Structure.new()
		placed.world = world
		placed.eid = 81 if authoritative else 80
		placed.skind = "bunker"
		placed.foot = Vector2(3,3)
		world.add_child(placed)
		grass._rebuild_t = -1.0
		world._register(placed)
		world._shash_add(placed)
		check(grass._rebuild_t > 0.0, "Placing a bunker refreshes resident plants on hosts and clients")
		grass._rebuild_t = -1.0
		world.despawn(placed)
		check(grass._rebuild_t > 0.0, "Removing a bunker refreshes its old vegetation footprint")
		await get_tree().process_frame
		world._graveyard.clear()
		placed.free()
	var street := Grass.BlockedJob.new()
	street.roads = [PackedVector3Array([Vector3(-8, 0, 0), Vector3(8, 0, 0)])]
	street.run()
	var centre := MapDims.N >> 1
	check(street.blocked[(centre + 3) * MapDims.N + centre] == 1, "Road shoulders exclude overhanging grass clumps")
	check(street.blocked[(centre + 6) * MapDims.N + centre] == 0, "Road exclusion preserves the surrounding meadow")
	var woods := Grass.BlockedJob.new()
	woods.trees = [Vector3(0, 7, 0), Vector3(3, 7, 0)]
	woods.run()
	var canopy_n := MapDims.N >> 1
	var canopy_c := MapDims.N >> 2
	check(woods.canopy[canopy_c * canopy_n + canopy_c] == 255, "Overlapping crowns form continuous forest-floor habitat")
	check(woods.canopy[(canopy_c + 5) * canopy_n + canopy_c] == 0, "Canopy litter stops beyond tree stands")
	var road_woods := Grass.BlockedJob.new()
	road_woods.trees = woods.trees.duplicate()
	road_woods.roads = street.roads.duplicate()
	road_woods.run()
	check(road_woods.canopy[canopy_c * canopy_n + canopy_c] == 0, "Canopy litter does not bury roads")
	var biome := Image.create(4, 4, false, Image.FORMAT_R8)
	for y in 4:
		for x in 4:
			biome.set_pixel(x, y, Color(float(x + y * 4) / 15.0, 0, 0))
	var biome_before := biome.get_data()
	var canopy := Image.create(2, 2, false, Image.FORMAT_R8)
	canopy.fill(Color(1, 0, 0))
	var packed_biome := Grass.pack_biome(biome, canopy)
	for y in 4:
		for x in 4:
			check(packed_biome.get_pixel(x, y).r == biome.get_pixel(x, y).r, "Packing woodland preserves every biome noise texel")
			check(packed_biome.get_pixel(x, y).g == 1.0, "Woodland coverage occupies the existing texture's green channel")
	check(biome.get_data() == biome_before, "Woodland packing does not mutate shared terrain noise")
	# The road map the ground draws the tracks from: 1 on a road's line, fading
	# to 0 at Grass.ROAD_REACH, in the packed biome's blue.
	var road := [PackedVector3Array([Vector3(-12, 0, 0.5), Vector3(12, 0, 0.5)])]
	var nearby := Grass.road_field(road, 4)
	check(nearby.size() == 32, "The road map covers the grid it is packed into, two bytes a texel")
	var field := Grass.road_field(road, MapDims.N)
	var mid := MapDims.N >> 1
	var at := (mid * MapDims.N + mid) << 1
	var across_2 := ((mid + 2) * MapDims.N + mid) << 1
	check(field[at] > 250, "A road's own line is fully worn")
	check(field[across_2] > 0 and field[across_2] < field[at], "Wear fades across the road")
	check(field[((mid + 6) * MapDims.N + mid) << 1] == 0, "The meadow is untouched past the road's reach")
	check(field[at + 1] == 0, "A supply route is bare earth")
	var gravelled := Grass.road_field([], MapDims.N, road)
	check(gravelled[at] > 250 and gravelled[at + 1] == 255, "A gravel road says so")
	var lane := PackedByteArray()
	lane.resize(32)
	for x in 4:
		lane[(2 * 4 + x) << 1] = 255
	lane[((2 * 4 + 3) << 1) + 1] = 255
	var with_roads := Grass.pack_biome(biome, canopy, lane)
	check(with_roads.get_format() == Image.FORMAT_RGBA8 and with_roads.get_pixel(1, 2).b == 1.0 and with_roads.get_pixel(1, 0).b == 0.0, "Roads ride in the packed biome's blue")
	check(with_roads.get_pixel(3, 2).a == 1.0 and with_roads.get_pixel(1, 2).a == 0.0, "Gravel rides in its alpha")
	check(with_roads.get_pixel(3, 1).r == biome.get_pixel(3, 1).r and with_roads.get_pixel(3, 1).g == 1.0, "Packing roads keeps the noise and the woodland")
	var generated_biome := FastNoiseLite.new().get_seamless_image(16, 16, false, false, 0.1, true)
	var packed_generated := Grass.pack_biome(generated_biome, canopy)
	for y in 16:
		for x in 16:
			check(packed_generated.get_pixel(x, y).r == generated_biome.get_pixel(x, y).r, "Generated biome noise retains its exact values after packing")
	world.terrain = TerrainMap.new(world)
	check_visible_stream(atmosphere)
	world.terrain.landform.peak = 40.0
	atmosphere.biome_img = Image.create(1, 1, false, Image.FORMAT_RF)
	world.terrain.landform.peak = 100.0
	world.terrain.landform.heights.resize(world.terrain.landform.n * world.terrain.landform.n)
	world.terrain.landform.heights.fill(40.0)
	world.terrain.dh.fill(40.0)
	check(atmosphere.grass_amount(Vector3.ZERO) > 0.5, "Sheltered lower slopes retain meadow cover")
	world.terrain.landform.heights.fill(54.0)
	check(atmosphere.grass_amount(Vector3.ZERO) == 0.0, "Meadow grass stops below the snow line")
	world.terrain.landform.heights.fill(40.0)
	world.terrain.landform.peak = 500.0
	var box := BoxMesh.new()
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = "shader_type spatial; render_mode unshaded; void vertex() { VERTEX.y += 40.0; } void fragment() { ALBEDO = vec3(1.0, 0.0, 0.0); }"
	var elevated := grass._mm(box, material, [Transform3D.IDENTITY], [Color.WHITE], 105.0)
	check(elevated.multimesh.custom_aabb.end.y >= 40.5, "Grass culling bounds include the shader's terrain displacement")
	check(absf(elevated.multimesh.custom_aabb.get_center().y - 40.0) < 1.0, "A distant mountain must not shift this meadow's visibility distance")
	if DisplayServer.get_name() != "headless":
		var view := SubViewport.new()
		view.size = Vector2i(64, 64)
		view.own_world_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(view)
		grass.remove_child(elevated)
		view.add_child(elevated)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 3.0
		view.add_child(camera)
		camera.position = Vector3(0, 40, 4)
		camera.look_at(Vector3(0, 40, 0))
		for frame in 4:
			await RenderingServer.frame_post_draw
		var pixel := view.get_texture().get_image().get_pixel(32, 32)
		check(pixel.r > 0.9 and pixel.g < 0.1, "Elevated grass survives native frustum culling")
		view.queue_free()
	if DisplayServer.get_name() != "headless":
		world.terrain.dh.fill(40.0)
		world.terrain.landform.peak = 100.0
		world.terrain.landform.heights.fill(54.0)
		world.settings = {"seed": 3}
		atmosphere.biome_img = Image.create(1, 1, false, Image.FORMAT_RF)
		grass.level = 2
		grass._blocked.resize(MapDims.N * MapDims.N)
		grass._blocked.fill(0)
		grass.clump = grass._make_clump()
		grass.bush = grass.clump
		grass.stone = grass._make_stone()
		grass.mat = material
		grass.bush_mat = material
		grass.stone_mat = ShaderMaterial.new()
		var stones := 0
		for cell in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]:
			grass._build_chunk(cell)
			for node: MultiMeshInstance3D in grass._built[cell]:
				check(node.material_override != grass.mat, "A zero habitat must not leak a four-percent grass population into snow")
				if node.material_override == grass.stone_mat:
					for i in node.multimesh.instance_count:
						var point := node.multimesh.get_instance_transform(i).origin
						check(point.y > 40.0 and point.y < 40.2, "Cosmetic stones rest on elevated ground instead of sea level")
						stones += 1
		check(stones > 0, "The seeded fixture includes cosmetic stones")
	world.settings = {"seed": 3}
	world.terrain.landform.heights.fill(0.0)
	world.terrain.dh.fill(0.0)
	grass._clear()
	grass.level = 2
	grass.HALF = MapDims.HALF
	grass._blocked.resize(MapDims.N * MapDims.N)
	grass._blocked.fill(0)
	grass.clump = grass._make_clump()
	grass.bush = grass._make_bush()
	grass.stone = grass._make_stone()
	grass.mat = material
	grass.bush_mat = ShaderMaterial.new()
	grass.bush_mat.shader = material.shader
	grass.stone_mat = ShaderMaterial.new()
	grass._shrub_noise.seed = 222
	grass._shrub_noise.frequency = 0.035
	var rng_before := world.rng.state
	var snapshots: Array[PackedByteArray] = []
	var sparse := 1024
	var dense := 0
	for repeat in 2:
		var placements := []
		for x in 4:
			for z in 4:
				var key := Vector2i(x, z)
				grass._build_chunk(key)
				var count := 0
				for node: MultiMeshInstance3D in grass._built[key]:
					if node.material_override == grass.bush_mat:
						count += node.multimesh.instance_count
						for i in node.multimesh.instance_count:
							placements.append(node.multimesh.get_instance_transform(i))
				sparse = mini(sparse, count)
				dense = maxi(dense, count)
		snapshots.append(var_to_bytes(placements))
		grass._clear()
	check(dense > 12 and sparse < dense / 3, "Shrub habitat produces connected patches and open ground instead of even scatter")
	check(snapshots[0] == snapshots[1] and world.rng.state == rng_before, "Cosmetic habitat rebuilds reproduce the same shrubs without advancing gameplay RNG")
	grass.woodland = Woodland.new()
	grass.woodland.setup()
	check(grass.woodland.meshes[0].get_faces().size() <= 4800, "Scanned fern retains its silhouette within a 1600-triangle budget")
	var tree := Structure.new()
	tree.skind = "tree"
	tree.position = Vector3(16, 0, 16)
	world._shash_add(tree)
	var woodland_samples := []
	var plant_sample := PackedByteArray()
	var wildlife_setting: int = Settings.get_v("wildlife")
	Settings.v.wildlife = 2
	atmosphere.mood = "day"
	for repeat in 2:
		var nodes := []
		grass.captured.clear()
		woodland_build(grass, nodes)
		var placements: Array = grass.captured.duplicate()
		for transform: Transform3D in placements:
			check(Vector2(transform.origin.x - tree.position.x, transform.origin.z - tree.position.z).length() <= 6.0, "Woodland details stay under real tree canopies")
		plant_sample = woodland_plants(nodes, grass.woodland)
		for node: MultiMeshInstance3D in nodes:
			check(node.extra_cull_margin >= 1.5, "Woodland wind and butterfly flight retain a culling margin beyond static bounds")
			node.free()
		check(not placements.is_empty(), "A seeded tree stand receives woodland details")
		woodland_samples.append(var_to_bytes(placements))
	check(woodland_samples[0] == woodland_samples[1] and world.rng.state == rng_before, "Woodland rebuilds reproduce placements without consuming gameplay randomness")
	check(grass.captured_materials.has(grass.woodland.materials[4]), "The seeded daylight stand includes a butterfly for settings comparisons")
	Settings.v.wildlife = 0
	grass.captured_materials.clear()
	var quiet_woods := []
	woodland_build(grass, quiet_woods)
	check(not grass.captured_materials.has(grass.woodland.materials[4]), "Wildlife off excludes woodland butterflies")
	check(woodland_plants(quiet_woods, grass.woodland) == plant_sample, "Wildlife settings do not rearrange plants and deadwood")
	for node: MultiMeshInstance3D in quiet_woods:
		node.free()
	quiet_woods.clear()
	grass.captured_materials.clear()
	Settings.v.wildlife = 2
	atmosphere.mood = "rain"
	woodland_build(grass, quiet_woods)
	check(not grass.captured_materials.has(grass.woodland.materials[4]), "Rain hides butterflies")
	check(woodland_plants(quiet_woods, grass.woodland) == plant_sample, "Weather changes preserve plants and deadwood")
	for node: MultiMeshInstance3D in quiet_woods:
		node.free()
	atmosphere.mood = "day"
	Settings.v.wildlife = wildlife_setting
	grass._blocked.fill(1)
	var excluded := []
	woodland_build(grass, excluded)
	check(excluded.is_empty(), "Woodland details respect blocked ground")
	grass._blocked.fill(0)
	world.terrain.landform.heights.fill(54.0)
	world.terrain.landform.peak = 100.0
	woodland_build(grass, excluded)
	check(excluded.is_empty(), "Barren alpine ground excludes woodland details even beside a tree")
	world.terrain.landform.heights.fill(0.0)
	world._shash_remove(tree)
	woodland_build(grass, excluded)
	check(excluded.is_empty(), "Open meadows do not receive woodland debris")
	tree.free()
	grass.free()
	atmosphere.free()
	world.free()
	Sfx._ensure()
	while Music._task >= 0:
		await get_tree().process_frame


func woodland_plants(nodes: Array, woodland: Woodland) -> PackedByteArray:
	var placements := []
	for node: MultiMeshInstance3D in nodes:
		var kind := woodland.materials.find(node.material_override)
		if kind == 4:
			continue
		for i in node.multimesh.instance_count:
			placements.append([kind, node.multimesh.get_instance_transform(i)])
	return var_to_bytes(placements)


func check_visible_stream(atmo: Atmosphere) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1024, 768)
	add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.position = Vector3(16, 3, 16)
	var grass := ProbeGrass.new()
	grass.atmo = atmo
	grass._stream(camera.position)
	check(visible_ready(grass, camera, Vector2i(0, -3)) and not grass._built.has(Vector2i(0, 3)), "Visible streaming gives the current meadow priority over off-screen cells")
	camera.rotation.y = PI
	check(visible_ready(grass, camera, Vector2i(0, 3)), "Turning in the same chunk fills the new view")
	camera.position.x += 352.0
	grass._stream(camera.position)
	check(not grass._built.has(Vector2i(0, 3)), "A camera cut immediately evicts the previous meadow")
	check(visible_ready(grass, camera, Vector2i(11, 3)), "A camera cut fills the visible destination within bounded streaming passes")
	grass.free()
	view.free()


func visible_ready(grass: Grass, camera: Camera3D, cell: Vector2i) -> bool:
	# Each pass takes a batch off the queue, as one worker job would; picking
	# yields after a budget, so a loaded machine gets eight passes.
	for frame in 8:
		for picked in grass._pick(camera, Grass.BATCH):
			grass._build_chunk(picked)
		if grass._built.has(cell):
			return true
	return false


# A chunk's forest floor as the worker places it and the main thread builds it.
func woodland_build(grass: Grass, nodes: Array) -> void:
	var job := grass._job_for(Vector2i.ZERO)
	Woodland.place(job, grass.woodland.aabbs)
	grass.woodland.add_nodes(grass, job, nodes)


func test_a_changed_road_rebuilds_only_the_grass_chunks_it_touched() -> void:
	# Two maps 64 texels across that differ in one texel: only a square over it differs.
	var a := PackedByteArray()
	a.resize(64 * 64)
	var b := a.duplicate()
	b[40 * 64 + 10] = 1
	check(Grass.region_differs(a, b, 64, 1, 0, 32, 32), "A square over the changed texel differs")
	check(not Grass.region_differs(a, b, 64, 1, 32, 32, 32), "A square beside it doesn't")
	check(not Grass.region_differs(a, b, 64, 1, -40, 0, 32), "A square off the map has nothing to differ")
	# The job compares the standing chunks' ground and names those that changed.
	var job := Grass.BlockedJob.new()
	var n := MapDims.N
	job.blocked.resize(n * n)
	job.wear.resize(n * n * 4)
	job.canopy.resize((n >> 1) * (n >> 1))
	job.biome = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	job.old_blocked = job.blocked.duplicate()
	job.old_wear = job.wear.duplicate()
	job.old_canopy = job.canopy.duplicate()
	job.old_roads = job.biome.get_data()
	job.blocked[(n >> 1) * n + (n >> 1) + 5] = 1  # (5 m east of the middle: chunk (0, 0))
	job.cells.assign([Vector2i(0, 0), Vector2i(3, 3), Vector2i(-2, 1)])
	job._compare()
	check(job.compared and job.dirty.keys() == [Vector2i(0, 0)], "Only the chunk on the changed ground is made again")
	# Field tracks laid out from the walls read on the main thread come out as before.
	var walls := {Vector2i(0, 5): [[-30.0, -10.0, 20.0], [-9.0, 12.0, 20.0]]}
	var tracks := Grass.lay_field_tracks(walls, Rect2(), [])
	check(tracks.size() == 1, "A line of field walls gets its headland track")
