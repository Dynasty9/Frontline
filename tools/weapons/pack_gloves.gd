extends SceneTree
## Makes the gloves and sleeves modelled by tools/weapons (gloves.py, sleeves.py
## and hold_rifle.py) into what the first-person view loads: a right and a left
## of each, their pictures, and the table of how the hands hold things.
##
##   godot --headless --path . --script tools/weapons/pack_gloves.gd -- SOURCE_DIR

const TO := "res://assets/arms/first_person/gloves/"


func _initialize() -> void:
	var source := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO))
	var joints := {}
	for kind: String in ["tactical", "work"]:
		var made: Dictionary = _json(source.path_join(kind + ".json"))
		for finger: String in made["joints"]:
			joints[finger] = (made["joints"][finger] as Array).map(func(p: Array) -> Array: return [-p[2], p[1], -p[0]])
		for left: bool in [false, true]:
			_save(_glove(made, left), "%s_%s" % [kind, "left" if left else "right"])
	var cloth: Dictionary = _json(source.path_join("sleeve.json"))
	for left: bool in [false, true]:
		_save(_sleeve(cloth, left), "sleeve_%s" % ("left" if left else "right"))
	for of: String in ["tactical", "work", "sleeve"]:
		for picture: String in ["colour", "surface", "normal"]:
			var made := Image.load_from_file(source.path_join("%s_%s.png" % [of, picture]))
			made.save_jpg(TO + "%s_%s.jpg" % [of, picture], 0.94 if picture == "normal" else 0.9)
	var holds: Dictionary = _json(source.path_join("holds.json"))
	for what: String in holds:
		(holds[what] as Dictionary).erase("bend")
	var file := FileAccess.open(TO + "holds.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"joints": joints, "holds": holds}, "\t", false) + "\n")
	file.close()
	quit()


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _save(mesh: ArrayMesh, called: String) -> void:
	mesh.resource_name = called
	var error := ResourceSaver.save(mesh, TO + called + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%s: %d corners, %s, saved %d" % [called, mesh.surface_get_array_len(0), mesh.get_aabb(), error])


## A glove from its corners in the maker's frame (along the fingers, out of the
## back of the hand, toward the thumb): fingers to -z, back up, and a right
## hand's thumb to the left.
func _glove(made: Dictionary, left: bool) -> ArrayMesh:
	var at: Array = made["at"]
	var normal: Array = made["normal"]
	var tangent: Array = made["tangent"]
	var uv: Array = made["uv"]
	var bone: Array = made["bone"]
	var weight: Array = made["weight"]
	var thumb := 1.0 if left else -1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in at.size():
		# (the maker's triangles go round the other way, seen from outside; a
		# left hand, its mirror image, comes out right as it is)
		var k := i if left else i - i % 3 + 2 - i % 3
		st.set_normal(Vector3(thumb * float(normal[k][2]), normal[k][1], -float(normal[k][0])).normalized())
		st.set_tangent(Plane(thumb * float(tangent[k][2]), tangent[k][1], -float(tangent[k][0]), float(tangent[k][3]) * -thumb))
		st.set_uv(Vector2(uv[k][0], uv[k][1]))
		st.set_bones(PackedInt32Array(bone[k]))
		st.set_weights(PackedFloat32Array(weight[k]))
		st.add_vertex(Vector3(thumb * float(at[k][2]), at[k][1], -float(at[k][0])))
	st.index()
	st.optimize_indices_for_cache()
	# (whole numbers for the bones to move: a squeezed mesh can't be skinned)
	return st.commit()


func _sleeve(made: Dictionary, left: bool) -> ArrayMesh:
	var side := -1.0 if left else 1.0
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	for i in (made["at"] as Array).size():
		var p: Array = made["at"][i]
		var n: Array = made["normal"][i]
		var t: Array = made["tangent"][i]
		points.append(Vector3(side * float(p[0]), p[1], p[2]))
		normals.append(Vector3(side * float(n[0]), n[1], n[2]).normalized())
		tangents.append_array([side * float(t[0]), t[1], t[2], side * float(t[3])])
		uvs.append(Vector2(made["uv"][i][0], made["uv"][i][1]))
	var index := PackedInt32Array(made["index"])
	if left:
		index.reverse()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return mesh
