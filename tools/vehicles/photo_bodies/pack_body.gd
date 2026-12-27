extends SceneTree
## Packs a fitted body (fit_body.py's body.glb) as the mesh the game loads:
## one surface, with the lighter versions of it that came along as its levels
## of detail, and its panes (the cab's, and apart from them the windows a panel
## van has none of):
##
##     godot --headless --path . --script tools/vehicles/photo_bodies/pack_body.gd -- pickup OUT_DIR

## How much sooner than its straying alone allows a level gives way to a fuller
## one, since its shading and its pictures slip before its outline does.
const CARE := 3.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	assert(document.append_from_file(args[1].path_join("body.glb"), state) == OK)
	var all: Array = []  # every version's corners, in one list
	var levels := {}  # how far one strays (m) -> its triangles
	var full := PackedInt32Array()
	for found: GLTFMesh in state.get_meshes():
		var arrays: Array = found.mesh.get_surface_arrays(0)
		var first := 0
		if all.is_empty():
			all = arrays.duplicate(true)
		else:
			first = (all[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for part: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV]:
				all[part] += arrays[part]
		var triangles := PackedInt32Array()
		for corner: int in arrays[Mesh.ARRAY_INDEX]:
			triangles.append(corner + first)
		var words: PackedStringArray = found.original_name.split(" ")
		if words[0] == "level":
			levels[words[1].to_float() * CARE] = triangles
		else:
			full = triangles
	all[Mesh.ARRAY_INDEX] = full
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], levels, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.surface_set_name(0, "body")
	mesh.resource_name = args[0].capitalize() + " body"
	assert(ResourceSaver.save(mesh, "res://assets/vehicles/%s/body.res" % args[0], ResourceSaver.FLAG_COMPRESS) == OK)
	var panes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1].path_join("glass.json")))
	for part: String in ["cab", "windows"]:
		var canopy: Array = panes.get("canopy", []) if part == "cab" else []
		if not (panes[part] as Array).is_empty() or not canopy.is_empty():
			var glass := _glass(panes[part], mesh.get_aabb().get_center(), canopy)
			glass.resource_name = "%s %s glass" % [args[0].capitalize(), part]
			assert(ResourceSaver.save(glass, "res://assets/vehicles/%s/glass_%s.res" % [args[0], part], ResourceSaver.FLAG_COMPRESS) == OK)
	print("%d triangles, lighter from %s, %s" % [full.size() / 3, levels.keys(), mesh.get_aabb()])
	quit()


## Panes in one sheet, each two rows of corners, facing away from `middle`, with
## a glazed cockpit's `canopy`, triangles counter-clockwise from outside.
func _glass(panes: Array, middle: Vector3, canopy: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pane: Array in panes:
		var foot: Array = (pane[0] as Array).map(_point)
		var head: Array = (pane[1] as Array).map(_point)
		var last := foot.size() - 1
		var centre: Vector3 = (foot[0] + foot[last] + head[0] + head[last]) * 0.25
		var face: Vector3 = (foot[last] - foot[0]).cross(head[0] - foot[0]).normalized()
		# (corners clockwise as seen from outside)
		var turned := face.dot(centre - middle) < 0.0
		if turned:
			face = -face
		for i in last:
			var corners: Array[Vector3] = [foot[i], head[i + 1], foot[i + 1], foot[i], head[i], head[i + 1]]
			if turned:
				corners.reverse()
			for at: Vector3 in corners:
				# (leaning out toward the edges, as pressed glass curves)
				st.set_normal((face + (at - centre).normalized() * VehicleGlazing.CROWN).normalized())
				st.add_vertex(at)
	for face: Array in canopy:
		var a := _point(face[0])
		var b := _point(face[1])
		var c := _point(face[2])
		st.set_normal((b - a).cross(c - a).normalized())
		for at: Vector3 in [a, c, b]:
			st.add_vertex(at)
	st.index()
	return st.commit()


func _point(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2])
