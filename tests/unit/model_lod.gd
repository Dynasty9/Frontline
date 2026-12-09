extends UnitTest
## Every model put into the world has a level of detail (ModelLod): one with
## none of its own stops being drawn once it's under about a pixel across,
## while one with its own distances, a MultiMesh, a marker drawn the same size
## at any distance, or anything marked exempt is left as it was made.


func _mesh(size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	return mi


func _watched() -> Array:
	var root := Node3D.new()
	add_child(root)
	var w := ModelLod.watch(root)
	w._radii = ModelLod.RADII[1]
	w._on = true
	return [root, w]


func test_a_model_without_levels_gets_a_distance_by_its_size() -> void:
	var rw := _watched()
	var root: Node3D = rw[0]
	var w: ModelLod = rw[1]
	var small := _mesh(Vector3(0.4, 0.4, 0.4))
	var house := _mesh(Vector3(10, 8, 12))
	var holder := Node3D.new()
	root.add_child(holder)
	holder.add_child(small)
	root.add_child(house)
	w.flush()
	var r_small := Vector3(0.4, 0.4, 0.4).length() * 0.5
	near(small.visibility_range_end, r_small * ModelLod.RADII[1], 0.01, "a crate's distance is its radius times RADII")
	check(house.visibility_range_end > small.visibility_range_end * 20.0, "a house is drawn much farther than a crate (%.0f m vs %.0f m)" % [house.visibility_range_end, small.visibility_range_end])
	eq(small.visibility_range_fade_mode, GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED, "a pixel-sized model goes without a fade")
	eq(w.given, 2, "two models given a distance")
	root.free()


func test_scale_counts_and_nothing_near_is_cut() -> void:
	var rw := _watched()
	var root: Node3D = rw[0]
	var w: ModelLod = rw[1]
	var grit := _mesh(Vector3(0.001, 0.001, 0.001))
	var big := _mesh(Vector3(1, 1, 1))
	big.scale = Vector3(4, 4, 4)
	root.add_child(grit)
	root.add_child(big)
	w.flush()
	eq(grit.visibility_range_end, ModelLod.NEAREST, "however small, a model is drawn out to NEAREST")
	near(big.visibility_range_end, Vector3(4, 4, 4).length() * 0.5 * ModelLod.RADII[1], 0.01, "a scaled-up model is drawn as far as its size")
	root.free()


func test_own_levels_exempt_and_multimeshes_are_left_alone() -> void:
	var rw := _watched()
	var root: Node3D = rw[0]
	var w: ModelLod = rw[1]
	var own := _mesh(Vector3.ONE)
	own.visibility_range_end = 77.0
	var stand_in := _mesh(Vector3.ONE)
	stand_in.visibility_range_begin = 100.0
	var flare := Node3D.new()
	ModelLod.exempt(flare)
	var in_flare := _mesh(Vector3.ONE)
	var mm := MultiMeshInstance3D.new()
	mm.multimesh = MultiMesh.new()
	mm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	mm.multimesh.mesh = BoxMesh.new()
	mm.multimesh.instance_count = 4
	var label := Label3D.new()
	label.text = "OBJ A"
	label.fixed_size = true
	root.add_child(own)
	root.add_child(stand_in)
	root.add_child(flare)
	flare.add_child(in_flare)
	root.add_child(mm)
	root.add_child(label)
	w.flush()
	eq(own.visibility_range_end, 77.0, "a model's own distance stays")
	eq(stand_in.visibility_range_end, 0.0, "a distant stand-in is left drawn out to the horizon")
	eq(in_flare.visibility_range_end, 0.0, "everything under an exempt node is left")
	eq(mm.visibility_range_end, 0.0, "a MultiMesh keeps its own distances")
	eq(label.visibility_range_end, 0.0, "a marker the same size at any distance is left")
	eq(w.given, 0, "nothing was given a distance")
	root.free()


func test_models_outside_the_watched_root_are_left() -> void:
	var rw := _watched()
	var root: Node3D = rw[0]
	var w: ModelLod = rw[1]
	var elsewhere := Node3D.new()
	add_child(elsewhere)
	var preview := _mesh(Vector3.ONE)
	elsewhere.add_child(preview)
	w.flush()
	eq(preview.visibility_range_end, 0.0, "a model in a menu preview, not the battle, is left")
	root.free()
	elsewhere.free()


func test_the_audit_counts_cover_by_owner() -> void:
	var root := Node3D.new()
	add_child(root)
	var bare := _mesh(Vector3.ONE)
	var ranged := _mesh(Vector3.ONE)
	ranged.visibility_range_end = 50.0
	root.add_child(bare)
	root.add_child(ranged)
	var owners := ModelLod.audit(root)
	var row: Dictionary = owners.get("model_lod", owners.get("(none)", {}))
	check(row.has("none") and row.has("range"), "one model without levels, one with a range (%s)" % [owners])
	eq(int((row.get("none", [0, 0, 0]) as Array)[1]), 12, "a box is 12 triangles")
	root.free()


func test_lights_and_effects_are_left() -> void:
	var rw := _watched()
	var root: Node3D = rw[0]
	var w: ModelLod = rw[1]
	var tracer := _mesh(Vector3(0.05, 0.05, 3.0))
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer.material_override = glow
	var flash := _mesh(Vector3(0.3, 0.3, 0.3))
	var add := ShaderMaterial.new()
	add.shader = Shader.new()
	add.shader.code = "shader_type spatial;\nrender_mode blend_add, unshaded;\nvoid fragment() { ALBEDO = vec3(1.0); }\n"
	flash.material_override = add
	var smoke := CPUParticles3D.new()
	var crate := _mesh(Vector3(0.3, 0.3, 0.3))
	root.add_child(tracer)
	root.add_child(flash)
	root.add_child(smoke)
	root.add_child(crate)
	w.flush()
	eq(tracer.visibility_range_end, 0.0, "a tracer is seen from farther than its size")
	eq(flash.visibility_range_end, 0.0, "so is a muzzle flash")
	eq(smoke.visibility_range_end, 0.0, "particles keep their own")
	check(crate.visibility_range_end > 0.0, "a crate beside them is given its distance")
	root.free()
