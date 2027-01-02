extends UnitTest
func wall(w: World, id: int, at: Vector3) -> Structure:
	var st := Structure.new()
	st.world = w
	st.eid = id
	st.skind = "house_wall"
	st.built = true
	st.position = at
	w.add_child(st)
	st.model = Node3D.new()
	st.add_child(st.model)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.material_override = Mats.get_mat("concrete")
	st.model.add_child(mesh)
	return st

class Unbuilt extends Structure:
	func set_view_active(value: bool) -> void:
		view_active = value


func proxies(n: Node) -> Array:
	return n.get_children().filter(func(c: Node) -> bool: return c.has_meta(&"shadow_proxy"))


## A merged model (and a merged block) casts one shadow from one mesh, not one
## per material, and merging again doesn't leave the old one behind.
func check_shadow_proxies(w: World, view: StructureView) -> void:
	var house := Node3D.new()
	w.add_child(house)
	for kind: String in ["concrete", "brick", "steel"]:
		var part := MeshInstance3D.new()
		part.mesh = BoxMesh.new()
		part.material_override = Mats.get_mat(kind)
		house.add_child(part)
	Mats.merge_static(house)
	var shadows: Array = proxies(house)
	assert(shadows.size() == 1 and shadows[0].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "A merged house casts one shadow")
	for c: MeshInstance3D in house.get_children():
		if not c.has_meta(&"shadow_proxy"):
			assert(c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and ShadowProxies.shadow_of(c) == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "The meshes the eye sees cast through the proxy")
	var triangles: int = (shadows[0].mesh as ArrayMesh).surface_get_array_len(0)
	assert(triangles == 3 * 36, "The proxy holds every caster's triangles")
	Mats.merge_static(house, [], true, true)
	assert(proxies(house).size() == 1, "Merging again replaces the proxy")
	# a block waits for the last of its pieces, then merges with one shadow
	var walls: Array[Structure] = []
	for id: int in [40, 41]:
		var st := wall(w, id, Vector3(id - 30, 0, 330))
		var extra := MeshInstance3D.new()
		extra.mesh = BoxMesh.new()
		extra.material_override = Mats.get_mat("brick")
		st.model.add_child(extra)
		walls.append(st)
		view._queue_draw_batch(st)
	var late := Unbuilt.new()
	late.world = w
	late.eid = 42
	late.view_active = false
	late.position = Vector3(14, 0, 330)
	w.add_child(late)
	view.request(late)
	var cell := view._draw_cell(late)
	view.merge_ready_blocks()
	assert(not view._draw_batches.has(cell), "A block with pieces still to build waits for them")
	view._take(late.eid)
	# (a few pieces a frame: a frame's time may run out before the last; then
	# its meshes are made on a worker, and hung up in a frame after they're done)
	for frame in 240:
		view.merge_ready_blocks()
		if view._draw_batches.has(cell):
			break
		await get_tree().process_frame
	assert(view._draw_batches.has(cell), "A wholly built block merges within a few frames")
	var block: Node3D = view._draw_batches[cell].node
	assert(proxies(block).size() == 1, "A merged block casts one shadow")
	for c: MeshInstance3D in block.get_children():
		if not c.has_meta(&"shadow_proxy"):
			assert(c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var spans: Array = view._draw_members[40].ranges
	assert(spans.any(func(sp: Array) -> bool: return sp[0] == proxies(block)[0].mesh), "A member's triangles are known in the block's shadow too")
	view.unbatch(walls[0])
	for c: Node3D in walls[0].model.get_children():
		assert(c.visible, "A member leaving the block shows its own meshes and shadow again")


func test_static_structure_batches_preserve_placement_and_restore_originals() -> void:
	var w := World.new()
	var view := StructureView.new()
	view.world = w
	w.structure_view = view
	w.add_child(view)
	var a := wall(w, 1, Vector3(2, 0, 3))
	var b := wall(w, 2, Vector3(5, 0, 3))
	var c := wall(w, 3, Vector3(70, 0, 3))
	for st: Structure in [a, b, c]:
		view._queue_draw_batch(st)
	view.request(a)
	view.request(a)
	assert((view._draw_waiting[Vector2i.ZERO] as Dictionary).size() == 2, "Moving the camera must not enqueue duplicate geometry")
	view._build_draw_batch(Vector2i.ZERO)
	assert(view._draw_batches.size() == 1 and view._draw_members.size() == 2)
	assert(not a.model.get_child(0).visible and not b.model.get_child(0).visible)
	assert(c.model.get_child(0).visible, "Other cells retain their own models")
	var merged: MeshInstance3D = view._draw_batches[Vector2i.ZERO].node.get_child(0)
	var bounds := merged.mesh.get_aabb()
	assert(bounds.has_point(Vector3(2, 0, 3)) and bounds.has_point(Vector3(5, 0, 3)), "Merged geometry retains each structure's placement")
	var spans: Array = view._draw_members[a.eid].ranges.duplicate()
	a.apply_props({"pos": Vector3(3, 0, 3)})
	if DisplayServer.get_name() != "headless":
		for span: Array in spans:
			var vertices: PackedVector3Array = (span[0] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(span[1], span[1] + span[2]):
				assert(vertices[i] == Vector3.ZERO, "Removed triangles must collapse, including their shadows")
			assert(vertices[vertices.size() - 1] != Vector3.ZERO, "Neighbouring geometry must remain intact")
	assert(view._draw_batches.size() == 1 and view._draw_members.size() == 1)
	assert(a.model.get_child(0).visible and not b.model.get_child(0).visible, "Changing one structure restores only its original meshes")
	view._queue_draw_batch(a)
	assert(not view._draw_waiting.has(Vector2i.ZERO), "Changed objects must not rebuild repeatedly during combat")
	view.remove(b)
	assert(a.model.get_child(0).visible and view._draw_members.is_empty(), "Despawn must not leave duplicate or dangling batch members")
	view._draw_broken.clear()
	a.burn = 0.5
	view._queue_draw_batch(a)
	assert(not view._draw_waiting.has(Vector2i.ZERO), "Burning structures keep their individual effects")
	view.remove(c)
	c.free()
	view._build_draw_batch(Vector2i(1, 0))
	assert(view._draw_batches.is_empty(), "A queued structure may despawn before its batch is built")
	var trees: Array[Structure] = []
	for id: int in [10, 11]:
		var tree := wall(w, id, Vector3(id * 2, 12, 20))
		tree.skind = "tree"
		tree.model.get_child(0).free()
		TreeModels.tree_model(tree.model, id, 0)
		trees.append(tree)
		view._queue_draw_batch(tree)
	view._build_draw_batch(Vector2i.ZERO)
	assert(view._draw_members.has(10) and view._draw_members.has(11), "Tree bark and foliage must share spatial batches")
	for tree in trees:
		for part in tree.model.get_children():
			assert(not part.visible, "Batched foliage must not draw twice")
	for part: MeshInstance3D in view._draw_batches[Vector2i.ZERO].node.get_children():
		if part.material_override.get_shader_parameter("leaf_cards") == true:
			var arrays: Array = part.mesh.surface_get_arrays(0)
			assert(arrays[Mesh.ARRAY_TEX_UV].size() == arrays[Mesh.ARRAY_VERTEX].size(), "Leaf atlas coordinates survive spatial batching")
			assert((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).has(Vector2.ONE), "Merged cards retain the complete texture extent")
	view.unbatch(trees[0])
	assert(view._draw_members.has(11) and not view._draw_members.has(10), "Felling or burning one tree preserves its neighbour")
	for part in trees[0].model.get_children():
		assert(part.visible, "Changed trees regain individual foliage and bark")
	w.srv = true
	w.push_props(trees[1], {"variant": 16})
	assert(not view._draw_members.has(11), "Host property changes restore individual geometry before rebuilding or tossing it")
	view.add(trees[1])
	trees[1].position.x = 1400.0
	w.push_props(trees[1], {"pos": trees[1].position})
	assert(view.memberships[11].has(Vector2i(10, 0)), "Host movement updates scenery residency even without connected peers")
	check_shadow_proxies(w, view)
	# Background forests cannot masquerade as cover inside the combat map.
	var atmosphere := Atmosphere.new()
	atmosphere.world = w
	w.terrain = TerrainMap.new(w)
	w.terrain.landform.peak = 100.0
	atmosphere.ground_mat = ShaderMaterial.new()
	atmosphere.ground_mat.shader = Shader.new()
	atmosphere.ground_mat.shader.code = "shader_type spatial; uniform float sea_x = 1000000000.0; uniform sampler2D forest_cover;"
	atmosphere.backdrop_tex = ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RF))
	var forest := DistantForest.new()
	forest.setup(atmosphere)
	var atlas := DistantForest.atlas_texture()
	assert(atlas == DistantForest.atlas_texture() and atlas.get_layers() == 20, "Tree views share one cached array")
	assert(atlas.get_width() == 256 and atlas.get_height() == 256 and atlas.has_mipmaps(), "Every elevation has an isolated mip chain")
	if DisplayServer.get_name() != "headless":
		var side := atlas.get_layer_data(0).get_used_rect()
		var overhead := atlas.get_layer_data(16).get_used_rect()
		assert(side.size.y > overhead.size.y * 2 and overhead.size.x > 30, "Looking down selects a crown rather than an upright silhouette")
	var old_lod: int = Settings.get_v("lod")
	var old_shadows: int = Settings.get_v("shadows")
	Settings.v.lod = 0
	Settings.v.shadows = 1
	forest.apply_settings()
	assert(not forest.visible)
	for chunk: MultiMeshInstance3D in forest.get_children():
		assert(chunk.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Low shadows avoid scenery shadow rendering")
	Settings.v.lod = 1
	Settings.v.shadows = 2
	forest.apply_settings()
	assert(forest.visible)
	for chunk: MultiMeshInstance3D in forest.get_children():
		assert(chunk.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "High shadows ground distant trees")
	Settings.v.lod = old_lod
	Settings.v.shadows = old_shadows
	forest.apply_settings()
	var repeat_cover := DistantForest.coverage_image(7919, MapDims.HALF + 1400.0)
	assert(forest.coverage.get_data() == repeat_cover.get_data(), "Forest floors and placement reproduce the map seed")
	assert(forest.coverage.get_pixel(128, 128).r == 0.0, "Scenery understory must not paint the playable map")
	assert(forest.coverage.get_data() != DistantForest.coverage_image(7919 * 2, MapDims.HALF + 1400.0).get_data(), "Different seeds grow different stands")
	assert(forest.tree_count > 10000 and forest.get_child_count() < 300, "Dense forests share bounded spatial draw batches")
	# A loading battle plants them on a worker: the same woods, tree for tree.
	var planted := DistantForest.plant_later(int(w.settings.get("seed", 1)), false)
	while not planted.done():
		await get_tree().process_frame
	var later := DistantForest.new()
	later.setup(atmosphere, planted)
	assert(later.tree_count == forest.tree_count and later.get_child_count() == forest.get_child_count(), "Woods planted on a worker are the woods planted on the spot")
	for i in forest.get_child_count():
		var here := forest.get_child(i) as MultiMeshInstance3D
		var there := later.get_child(i) as MultiMeshInstance3D
		assert(here.position == there.position and here.multimesh.buffer == there.multimesh.buffer, "Every stand has the same trees in the same places")
	later.free()
	# Round a flat field, the woods stand back from the boundary behind a ragged edge.
	var reach := MapDims.HALF + 1400.0
	var lowland := DistantForest.coverage_image(7919, reach, true)
	assert(lowland.get_data() == DistantForest.coverage_image(7919, reach, true).get_data(), "Lowland woods reproduce the map seed")
	var near_alpine := 0.0
	var near_lowland := 0.0
	for x in 256:
		var row := int((reach - MapDims.HALF - 100.0) / (reach * 2.0) * 256.0)  # (100 m outside the north edge)
		near_alpine += repeat_cover.get_pixel(x, row).r
		near_lowland += lowland.get_pixel(x, row).r
	assert(near_lowland < near_alpine * 0.8, "Lowland woods leave fields before the boundary")
	var fields := DistantForest._field_pattern(7919)
	var hedged := 0
	for i in 2000:
		hedged += 1 if DistantForest._hedge(fields, Vector2(-MapDims.HALF - 200.0, -400.0 + i * 0.4), 200.0) > 0.0 else 0
	assert(hedged > 0 and hedged < 1000, "Hedgerows cross the fields, with fields between them")
	assert(DistantForest._hedge(fields, Vector2(0, -MapDims.HALF - 1000.0), 1000.0) == 0.0, "No hedges in the far haze")
	var original_tree_count := forest.tree_count
	var original_material := forest.material
	for direction: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.LEFT]:
		forest.set_lighting(atmosphere.backdrop_tex, direction)
		assert(forest.material == original_material and forest.tree_count == original_tree_count, "Lighting changes reuse forest geometry")
		assert(forest.material.get_shader_parameter("sun_direction") == direction)
	if DisplayServer.get_name() != "headless":
		for chunk: MultiMeshInstance3D in forest.get_children():
			for i in chunk.multimesh.instance_count:
				var position := chunk.position + chunk.multimesh.get_instance_transform(i).origin
				assert(maxf(absf(position.x), absf(position.z)) >= MapDims.HALF + 48.0)
	forest.free()
	atmosphere.free()
	w.free()
	Sfx._ensure()


## A block's meshes are made on a worker. If a piece changes meanwhile the
## block is given up and merged again from the start: the worker is seen out
## (none may be left running), and what it made is never shown.
func test_a_block_given_up_while_its_meshes_are_made_is_merged_again() -> void:
	var w := World.new()
	var view := StructureView.new()
	view.world = w
	w.structure_view = view
	w.add_child(view)
	var a := wall(w, 1, Vector3(2, 0, 3))
	var b := wall(w, 2, Vector3(5, 0, 3))
	for st: Structure in [a, b]:
		view._queue_draw_batch(st)
	var job := view._begin_batch(Vector2i.ZERO)
	view._step_batch(job, Time.get_ticks_usec())
	# (a worker that had finished before the step looked would have the block's
	# meshes hung already: then there's nothing on a worker to give up)
	if view._batch_jobs.has(Vector2i.ZERO) and job.making != null:
		check(job.making != null and job.making.task >= 0, "the block's meshes are on a worker, not made in the frame")
		check(not view._draw_batches.has(Vector2i.ZERO), "the block isn't drawn before its meshes are made")
		view.unbatch(a)  # (a piece changes: Structure tells the view so)
		view._step_batch(job, Time.get_ticks_usec())
		check(not view._batch_jobs.has(Vector2i.ZERO), "the block is given up")
		check((view._draw_waiting.get(Vector2i.ZERO, {}) as Dictionary).size() == 2, "its pieces wait to be merged again")
		check(a.model.get_child(0).visible and b.model.get_child(0).visible, "and draw themselves meanwhile")
		view._see_out_meshes(true)
		check(view._stale_meshes.is_empty(), "the worker is seen out")
	# (not given up, it's still being merged and its pieces no longer wait: a new
	# merge would find none of them, so this one is finished)
	if view._batch_jobs.has(Vector2i.ZERO):
		view._step_batch(job, -1)
	else:
		view._build_draw_batch(Vector2i.ZERO)
	check(view._draw_batches.has(Vector2i.ZERO) and view._draw_members.size() == 2, "the block merges")
	check(not a.model.get_child(0).visible and not b.model.get_child(0).visible, "and its pieces draw through it")
	# a view going while a block's meshes are being made waits for the worker
	var c := wall(w, 3, Vector3(70, 0, 3))
	var d := wall(w, 4, Vector3(74, 0, 3))
	for st: Structure in [c, d]:
		view._queue_draw_batch(st)
	view._step_batch(view._begin_batch(Vector2i(1, 0)), Time.get_ticks_usec())
	view._exit_tree()
	check(view._batch_jobs.is_empty() and view._stale_meshes.is_empty(), "nothing is left on a worker when the view goes")
	w.free()


## A frame whose time has gone takes a block no further than one step of the
## main thread's: one piece taken, its meshes begun, one of them hung. The
## block is shown in a frame of its own, one that has merged nothing before.
func test_a_block_is_merged_a_step_a_frame_and_shown_in_a_frame_of_its_own() -> void:
	var w := World.new()
	var view := StructureView.new()
	view.world = w
	w.structure_view = view
	w.add_child(view)
	var a := wall(w, 1, Vector3(2, 0, 3))
	var b := wall(w, 2, Vector3(5, 0, 3))
	for st: Structure in [a, b]:
		view._queue_draw_batch(st)
	var job := view._begin_batch(Vector2i.ZERO)
	var spent := Time.get_ticks_usec() - 1000000  # (the frame's time long gone)
	var frames := 0
	while not job.hung and view._batch_jobs.has(Vector2i.ZERO) and frames < 5000:
		var hanging := job.hanging
		var began := job.making != null
		var taken := job.next
		view._step_batch(job, spent)
		frames += 1
		check(job.hanging - hanging <= 1 and job.next - taken <= 1, "a piece or a mesh a frame at most")
		if not began and job.making != null:
			check(job.hanging == 0, "nothing is hung in the frame its meshes are begun")
		if job.making != null and job.making.task >= 0:
			OS.delay_msec(1)
	check(job.hung and not view._draw_batches.has(Vector2i.ZERO), "the block isn't shown in the frame its last mesh is hung")
	view._step_batch(job, spent)
	check(not view._draw_batches.has(Vector2i.ZERO), "nor in a frame that has no time for it")
	view._step_batch(job, Time.get_ticks_usec())
	check(view._draw_batches.has(Vector2i.ZERO) and view._draw_members.size() == 2, "it's shown in a frame of its own")
	check(a.model.get_child(0).visible and b.model.get_child(0).visible, "its pieces' own meshes are hidden in the frames after, not that one")
	view.merge_ready_blocks()
	check(not a.model.get_child(0).visible and not b.model.get_child(0).visible, "and then its pieces draw through it")
	w.free()


## A piece taken out of its block before its own meshes were hidden keeps
## them shown; the rest of the block's are hidden.
func test_a_piece_leaving_before_it_is_hidden_stays_shown() -> void:
	var w := World.new()
	var view := StructureView.new()
	view.world = w
	w.structure_view = view
	w.add_child(view)
	var a := wall(w, 1, Vector3(2, 0, 3))
	var b := wall(w, 2, Vector3(5, 0, 3))
	var c := wall(w, 3, Vector3(8, 0, 3))
	for st: Structure in [a, b, c]:
		view._queue_draw_batch(st)
	var job := view._begin_batch(Vector2i.ZERO)
	for frame in 5000:
		view._step_batch(job, Time.get_ticks_usec())
		if view._draw_batches.has(Vector2i.ZERO):
			break
		OS.delay_msec(1)
	check(view._draw_members.size() == 3 and view._unhidden.size() == 3, "the block is shown, its pieces still to hide")
	view.unbatch(a)
	view.merge_ready_blocks()
	check(a.model.get_child(0).visible, "the piece that left draws itself")
	check(not b.model.get_child(0).visible and not c.model.get_child(0).visible, "the others draw through the block")
	check(view._unhidden.is_empty(), "nothing is left to hide")
	w.free()


## Pieces that come into view after their cell's block was merged gather into
## a further block of that cell, rather than each drawing on its own for good.
func test_late_pieces_merge_into_a_further_block() -> void:
	var w := World.new()
	var view := StructureView.new()
	view.world = w
	w.structure_view = view
	w.add_child(view)
	for id: int in [1, 2]:
		view._queue_draw_batch(wall(w, id, Vector3(id * 4, 0, 3)))
	view._build_draw_batch(Vector2i.ZERO)
	assert(view._draw_members.size() == 2)
	var late: Array[Structure] = []
	for id: int in [3, 4, 5]:
		var st := wall(w, id, Vector3(id * 4, 0, 9))
		late.append(st)
		view._queue_draw_batch(st)
	var key := Vector3i(0, 0, 1)
	assert((view._draw_waiting[key] as Dictionary).size() == 3, "Latecomers wait for a block of their own")
	assert(not view.warming() or view.center == Vector2i(-999, -999), "Latecomers never hold the loading screen")
	for frame in 240:
		view.merge_ready_blocks()
		if view._draw_batches.has(key):
			break
		await get_tree().process_frame
	assert(view._draw_batches.has(key) and view._draw_members.size() == 5, "Latecomers merge into a further block of the cell")
	view.merge_ready_blocks()  # (its pieces are hidden in the frame after)
	for st in late:
		assert(not st.model.get_child(0).visible, "A merged latecomer does not draw twice")
	view.unbatch(late[0])
	assert(late[0].model.get_child(0).visible and not late[1].model.get_child(0).visible, "One latecomer leaving shows only its own meshes")
	assert(view._draw_members.size() == 4 and view._draw_batches.has(Vector2i.ZERO) and view._draw_batches.has(key))
	view._queue_draw_batch(late[0])
	assert(not view._draw_waiting.has(Vector3i(0, 0, 2)), "A changed piece stays out, as in a first block")
	var straggler := wall(w, 9, Vector3(30, 0, 30))
	view._queue_draw_batch(straggler)
	view.merge_ready_blocks()
	assert(not view._draw_batches.has(Vector3i(0, 0, 2)) and straggler.model.get_child(0).visible, "A lone straggler is not worth a block")
	w.free()


func test_changed_pieces_merge_again_once_they_settle() -> void:
	var w := World.new()
	var view := StructureView.new()
	view.world = w
	w.structure_view = view
	w.add_child(view)
	var walls: Array[Structure] = []
	for id: int in [1, 2, 3, 4, 5]:
		var st := wall(w, id, Vector3(id * 4, 0, 3))
		w.entities[id] = st
		walls.append(st)
		view._queue_draw_batch(st)
	view._build_draw_batch(Vector2i.ZERO)
	assert(view._draw_members.size() == 5)
	for st: Structure in walls.slice(0, 3):
		view.unbatch(st)  # (holed by a shell)
	assert(view._draw_broken.size() == 3 and walls[0].model.get_child(0).visible)
	view._requeue_settled()
	assert(view._draw_broken.size() == 3, "A piece just changed stays out: it may change again")
	for id: int in view._draw_broken:
		view._draw_broken[id] = int(view._draw_broken[id]) - StructureView.SETTLE_MS
	view._requeue_settled()
	assert(view._draw_broken.is_empty())
	var key := Vector3i(0, 0, 1)
	for frame in 240:
		view.merge_ready_blocks()
		if view._draw_batches.has(key):
			break
		await get_tree().process_frame
	assert(view._draw_batches.has(key) and view._draw_members.size() == 5, "Settled pieces merge into a further block of their cell")
	view.merge_ready_blocks()  # (its pieces are hidden in the frame after)
	for st in walls:
		assert(not st.model.get_child(0).visible, "A merged piece does not draw twice")
	w.free()


## A block's shadow proxy, joined on the worker, is its casters' corners one
## after another, with each caster's lighter versions moved to where it starts.
func test_a_shadow_proxy_joins_its_casters_in_order() -> void:
	var making := StructureView.BatchMeshes.new()
	var a := PackedVector3Array([Vector3(1, 0, 0), Vector3(2, 0, 0), Vector3(3, 0, 0)])
	var b := PackedVector3Array([Vector3(4, 0, 0), Vector3(5, 0, 0), Vector3(6, 0, 0)])
	var up := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	var chain := [[0.5, PackedInt32Array([0, 1, 2])]]
	making.first_shadow = 1
	making.arrays.append([])
	making.arrays.append([])
	making.lods.append([])
	making.lods.append([])
	making.shared.append(PackedInt32Array())
	making.shared.append(PackedInt32Array())
	making.shadow_parts.append([[a, up, [], PackedInt32Array([0, 1, 2])], [b, up, [[0, 3, chain, 2.0]], PackedInt32Array([0, 1, 1])]])
	making._join_shadows()
	var v: PackedVector3Array = making.arrays[1][Mesh.ARRAY_VERTEX]
	assert(v == a + b, "The casters' corners one after another")
	assert((making.arrays[1][Mesh.ARRAY_NORMAL] as PackedVector3Array).size() == 6, "With their normals")
	var lod: Array = making.lods[1]
	assert(lod.size() == 1 and int(lod[0][0]) == 3 and int(lod[0][1]) == 3 and float(lod[0][3]) == 2.0, "The second caster's lighter versions start where it does")
	assert(making.shared[1] == PackedInt32Array([0, 1, 2, 3, 4, 4]), "And so do its shared corners")
	assert(making.arrays[0].is_empty(), "The meshes it draws with are left alone")


## A block's triangles share the corners they have in common, and are the same
## triangles for it, levels of detail and shadows included; but a piece never
## uses a corner of its neighbour's, which is blanked when that one leaves.
func test_a_blocks_triangles_share_corners_within_each_piece() -> void:
	var box: Array = Mats._flat(BoxMesh.new(), 0)
	var v: PackedVector3Array = box[0]
	var n: PackedVector3Array = box[1]
	var piece := v.size()
	var c := PackedColorArray()
	c.resize(piece)
	c.fill(Color.WHITE)
	c[3] = Color.RED  # (a corner of another colour is another corner)
	var block := {}
	for at: int in [0, piece]:  # (two pieces in the very same place)
		var own := {"v": v.duplicate(), "n": n.duplicate(), "c": c.duplicate(), "uv": PackedVector2Array()}
		StructureView._share_corners(own, at)
		for key: String in own:
			if block.has(key):
				block[key].append_array(own[key])
			else:
				block[key] = own[key]
	var making := StructureView.BatchMeshes.new()
	making.first_shadow = 1
	making.shared.append(block.same)
	making.shared.append(PackedInt32Array())
	making.arrays.append([])
	making.arrays.append([])
	making.lods.append([])
	making.lods.append([])
	making.shadow_parts.append([[block.v, block.n, [], block.same_place], [block.v, block.n, [], block.same_place]])
	making._join_shadows()
	_check_same_triangles(block.v, making.shared[0], piece, 25)
	_check_same_triangles(making.arrays[1][Mesh.ARRAY_VERTEX], making.shared[1], piece, 8)
	for k in making.shared[0].size():
		var to: int = making.shared[0][k]
		check(block.n[to] == block.n[k] and block.c[to] == block.c[k], "corner %d is lit and coloured as it was" % k)
	# a lighter version of the second piece, its second half gone
	var lighter := [[0.3, PackedInt32Array(range(0, 18))]]
	var surface := MeshArrays.surface(block.v, block.n)
	var levels := MergeLods.lod_surface(surface, [[piece, piece, lighter, 1.0]], piece * 2, block.same)
	check(not levels.is_empty(), "the block has a lighter version")
	for e: float in levels:
		var idx: PackedInt32Array = levels[e]
		check(idx.size() == piece + 18, "which draws the first piece whole and half the second")
		for k in idx.size():
			check(block.v[idx[k]] == block.v[k] and (idx[k] < piece) == (k < piece), "its corner %d is where it was" % k)


func _check_same_triangles(v: PackedVector3Array, same: PackedInt32Array, piece: int, each: int) -> void:
	var used := {}
	check(same.size() == v.size(), "every corner is drawn")
	for k in same.size():
		used[same[k]] = true
		check(v[same[k]] == v[k], "corner %d is where it was" % k)
		check(same[k] / piece == k / piece, "corner %d is of its own piece" % k)
	check(used.size() == each * (v.size() / piece), "each piece has %d corners of its own: %d in all" % [each, used.size()])


## A block's trees cast through a shadows-only twin that picks its own level of
## detail: the same leaves, and the tree the eye sees casts none.
func test_leaves_cast_through_a_lighter_twin() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ArrayMesh.new()
	mi.material_override = Mats.foliage()
	ShadowProxies.cast_through_twin(mi)
	var twins: Array = proxies(mi)
	check(twins.size() == 1, "one twin")
	check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the tree itself casts none")
	check(ShadowProxies.shadow_of(mi) == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "but remembers that it did")
	if twins.size() == 1:
		var twin: MeshInstance3D = twins[0]
		check(twin.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "the twin is only a shadow")
		check(twin.mesh == mi.mesh and twin.material_override == mi.material_override, "of the same leaves, which sway together")
		check(twin.lod_bias < 1.0, "and is lighter sooner")
	mi.free()
