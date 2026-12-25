extends SceneTree
## Bakes a generated cockpit piece (GLB) into what VehicleInterior loads: turned
## to the game's axes and real size, with its pictures beside it.
##
##   godot --headless --path . --script tools/vehicles/cockpits/bake_cockpit.gd -- SOURCES_DIR [piece ...]
##
## SOURCES_DIR holds NAME.glb for each piece in the list (cockpits.json), which
## says for each:
##   turn     quarter turns about up that bring the side the crew see round to +z
##   tilt     degrees it is tipped about x afterwards, to stand a wheel upright
##   width    how wide it is (m), which sets its size
##   at       where the middle of its box goes, in the frame VehicleInterior
##            poses it in (m): the crewman's eye for a cab, its own pivot for a
##            control he holds
##   stretch  what its three sides are scaled by after that
##   picture  the width of its colour picture (its other two are half that)

const LIST := "res://tools/vehicles/cockpits/cockpits.json"
const TO := "res://assets/vehicles/cockpits/%s/%s"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	for piece: String in list:
		if args.size() == 1 or piece in args.slice(1):
			_bake(piece, list[piece], args[0])
	quit()


func _bake(piece: String, spec: Dictionary, sources: String) -> void:
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_buffer(_plain(FileAccess.get_file_as_bytes(sources.path_join(piece + ".glb"))), "", state) != OK:
		push_error("%s: nothing read" % piece)
		return
	var found: GLTFMesh = state.get_meshes()[0]
	var arrays := found.mesh.get_surface_arrays(0)
	var material := found.mesh.get_surface_material(0) as BaseMaterial3D
	var turned := Basis(Vector3.RIGHT, deg_to_rad(float(spec.get("tilt", 0.0)))) * Basis(Vector3.UP, float(spec.get("turn", 0)) * PI * 0.5)
	var corners: PackedVector3Array = Transform3D(turned) * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var box := _box(corners)
	var stretch := _vector(spec.get("stretch", [1, 1, 1])) * (float(spec["width"]) / box.size.x)
	var fit := Transform3D(Basis.from_scale(stretch), _vector(spec["at"]) - box.get_center() * stretch)
	arrays[Mesh.ARRAY_VERTEX] = fit * corners
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in normals.size():
		normals[i] = (turned * normals[i] / stretch).normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_tangents()
	var mesh := st.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.resource_name = "%s cockpit piece" % piece.capitalize()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path((TO % [piece, ""])))
	assert(ResourceSaver.save(mesh, TO % [piece, "body.res"], ResourceSaver.FLAG_COMPRESS) == OK)
	var wide := int(spec.get("picture", 2048))
	_picture(material.albedo_texture, wide).save_jpg(TO % [piece, "color.jpg"], 0.9)
	_picture(material.normal_texture, wide / 2).save_jpg(TO % [piece, "normal.jpg"], 0.93)
	_picture(material.roughness_texture, wide / 2).save_jpg(TO % [piece, "surface.jpg"], 0.88)
	box = mesh.get_aabb()
	print("%s: %d triangles, %s to %s" % [piece, (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, box.position.snappedf(0.001), box.end.snappedf(0.001)])


## The file without its tangents, which come packed in a way Godot doesn't
## read (they are worked out again once the piece has its size).
func _plain(file: PackedByteArray) -> PackedByteArray:
	var long := file.decode_u32(12)
	var head: Dictionary = JSON.parse_string(file.slice(20, 20 + long).get_string_from_utf8())
	head.erase("extensionsRequired")
	head.erase("extensionsUsed")
	for mesh: Dictionary in head["meshes"]:
		for part: Dictionary in mesh["primitives"]:
			(part["attributes"] as Dictionary).erase("TANGENT")
	var text := JSON.stringify(head).to_utf8_buffer()
	while text.size() % 4:
		text.append(32)
	var out := file.slice(0, 20) + text + file.slice(20 + long)
	out.encode_u32(8, out.size())
	out.encode_u32(12, text.size())
	return out


func _box(corners: PackedVector3Array) -> AABB:
	var box := AABB(corners[0], Vector3.ZERO)
	for c in corners:
		box = box.expand(c)
	return box


func _vector(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


func _picture(texture: Texture2D, wide: int) -> Image:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGB8)
	image.resize(wide, wide, Image.INTERPOLATE_LANCZOS)
	return image
