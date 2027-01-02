extends SceneTree
## Takes the rounds at the lips of a packed magazine out into a mesh of their own
## (NAME_rounds.res), so that an empty one can be seen to be empty.
## Done by pack_rifle.gd as it packs; by itself, on what's packed already:
##
##   godot --headless --path . --script tools/weapons/loose_rounds.gd


func _initialize() -> void:
	for folder: String in ["m4", "m4_kit", "akm", "akm_kit", "m110", "svd"]:
		var at := "res://assets/arms/first_person/%s/" % folder
		for file in DirAccess.get_files_at(at):
			if file.begins_with("mag") and not file.ends_with("_rounds.res"):
				apart(load(at + file), at + file.get_basename())
	quit()


## Saves the magazine `mesh` at `path` without its rounds, and them beside it.
static func apart(mesh: Mesh, path: String) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var boxes := pieces(arrays)
	# a case or its bullet: as wide as it's high, a round's size, lying along the barrel
	var box := PackedInt32Array()
	var rounds := PackedInt32Array()
	for i in range(0, corners.size(), 3):
		var s := boxes[corners[i]].size
		var is_round := absf(s.x - s.y) < 0.0003 and s.x > 0.005 and s.x < 0.015 and s.z > s.x * 1.5
		(rounds if is_round else box).append_array(corners.slice(i, i + 3))
	print("%s: %d triangles, %d of them rounds" % [path, corners.size() / 3, rounds.size() / 3])
	if rounds.is_empty():
		return
	keep(arrays, box, path + ".res", mesh.resource_name)
	keep(arrays, rounds, path + "_rounds.res", mesh.resource_name + " rounds")


## The box round the piece each corner of a mesh's triangles belongs to: what hangs together.
static func pieces(arrays: Array) -> Dictionary[int, AABB]:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# which points hang together, those in the same place counting as one
	var first := {}
	var of := PackedInt32Array()
	for i in points.size():
		var key := Vector3i((points[i] * 100000.0).round())
		first[key] = first.get(key, i)
		of.append(first[key])
	for i in range(0, corners.size(), 3):
		var a := _root(of, corners[i])
		of[_root(of, corners[i + 1])] = a
		of[_root(of, corners[i + 2])] = a
	var boxes: Dictionary[int, AABB] = {}
	for i in corners:
		var r := _root(of, i)
		boxes[r] = boxes[r].expand(points[i]) if boxes.has(r) else AABB(points[i], Vector3.ZERO)
	var out: Dictionary[int, AABB] = {}
	for i in corners:
		out[i] = boxes[_root(of, i)]
	return out


static func _root(of: PackedInt32Array, i: int) -> int:
	while of[i] != i:
		i = of[i]
	return i


static func keep(arrays: Array, corners: PackedInt32Array, path: String, called: String) -> void:
	# (only the points these corners use)
	var tool := SurfaceTool.new()
	var all := arrays.duplicate()
	all[Mesh.ARRAY_INDEX] = corners
	tool.create_from_arrays(all)
	tool.deindex()
	tool.index()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.resource_name = called
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
