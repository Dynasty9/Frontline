extends SceneTree
## Packs the fitted pickup body (fit_body.py's body.glb) as the mesh the game
## loads, with lighter versions of its own for the distance:
##
##     godot --headless --path . --script tools/vehicles/pickup/pack_body.gd -- OUT_DIR/body.glb


func _initialize() -> void:
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	assert(document.append_from_file(OS.get_cmdline_user_args()[0], state) == OK)
	var source: ImporterMesh = (state.get_meshes()[0] as GLTFMesh).mesh
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, source.get_surface_arrays(0), [], {}, null, "body", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.generate_lods(25.0, 60.0, [])
	var out := mesh.get_mesh()
	out.resource_name = "Pickup body"
	assert(ResourceSaver.save(out, "res://assets/vehicles/pickup/body.res", ResourceSaver.FLAG_COMPRESS) == OK)
	print("%d levels of detail, %s" % [mesh.get_surface_lod_count(0), out.get_aabb()])
	quit()
