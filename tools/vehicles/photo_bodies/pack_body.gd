extends SceneTree
## Packs a fitted body (fit_body.py's body.glb) as the mesh the game
## loads, with lighter versions of its own for the distance:
##
##     godot --headless --path . --script tools/vehicles/photo_bodies/pack_body.gd -- pickup OUT_DIR/body.glb


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	assert(document.append_from_file(args[1], state) == OK)
	var source: ImporterMesh = (state.get_meshes()[0] as GLTFMesh).mesh
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, source.get_surface_arrays(0), [], {}, null, "body", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.generate_lods(25.0, 60.0, [])
	var out := mesh.get_mesh()
	out.resource_name = args[0].capitalize() + " body"
	assert(ResourceSaver.save(out, "res://assets/vehicles/%s/body.res" % args[0], ResourceSaver.FLAG_COMPRESS) == OK)
	print("%d levels of detail, %s" % [mesh.get_surface_lod_count(0), out.get_aabb()])
	quit()
