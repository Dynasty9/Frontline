extends SceneTree
## Packs what bake_gear.py and lighten_gear.py made (gear.glb, each item where
## the animated character wears it) into the parts SoldierGear dresses the men
## in: each with the bones it hangs on and its lighter versions, and the
## jacket's body, which the character never had under his vest.
##   godot --headless --path . --script tools/generated/pack_gear.gd -- BAKED_DIR

const OUT := "res://assets/gear/gear.res"
## The bones an item can hang on, as the items number them.
const BONES: Array[String] = ["Hips", "Spine", "Spine1", "Spine2", "Head", "LeftShoulder", "RightShoulder"]
## The body's own bend, foot to collar: how much of each corner at that height
## (m) each of the first four BONES carries, as the character's vest was hung.
const BEND: Array[Array] = [
	[0.98, [1.0, 0.0, 0.0, 0.0]],
	[1.07, [0.75, 0.2, 0.05, 0.0]],
	[1.12, [0.15, 0.55, 0.3, 0.0]],
	[1.2, [0.0, 0.25, 0.6, 0.15]],
	[1.3, [0.0, 0.0, 0.35, 0.65]],
	[1.38, [0.0, 0.0, 0.05, 0.95]],
	[1.45, [0.0, 0.0, 0.0, 1.0]],
]
## The jacket's body, foot to collar: its height, half its width, how far it
## comes forward and back (m).
const JACKET: Array[Vector4] = [
	Vector4(1.085, 0.151, 0.152, 0.082), Vector4(1.17, 0.158, 0.154, 0.096), Vector4(1.25, 0.168, 0.152, 0.106),
	Vector4(1.33, 0.188, 0.146, 0.118), Vector4(1.41, 0.197, 0.126, 0.124), Vector4(1.46, 0.178, 0.095, 0.118),
	Vector4(1.5, 0.135, 0.06, 0.11), Vector4(1.525, 0.095, 0.05, 0.096),
	Vector4(1.545, 0.05, 0.02, 0.06),  # (closed in round the neck, or there is a dark gap under it)
]
const JACKET_ROUND := 28
## Where on the character's own picture the jacket is cut from (a clean piece
## of sleeve), and how much of it a metre of cloth takes there.
const CLOTH := Vector2(0.285, 0.275)
const CLOTH_METRE := 0.5


func _initialize() -> void:
	var from := OS.get_cmdline_user_args()[0].path_join("gear.glb")
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	if doc.append_from_file(from, state) != OK:
		push_error("%s: nothing read" % from)
		quit(1)
		return
	var scene := doc.generate_scene(state)
	var hung: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://tools/generated/gear.json")) as Dictionary).items
	var astray: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from.get_base_dir().path_join("gear_levels.json")))
	var shapes := {}
	for piece: Node in scene.find_children("*", "MeshInstance3D", true, false):
		shapes[String(piece.name)] = (piece as MeshInstance3D).mesh.surface_get_arrays(0)
	scene.free()
	var parts := {}
	for item: String in hung:
		var spec: Dictionary = hung[item]
		var part := _part(shapes[item], spec)
		for n in [1, 2]:
			var called := "%s_%d" % [item, n]
			var lighter := _part(shapes[called], spec)
			var first: int = part["v"].size()
			for each: String in ["v", "n", "t", "uv", "b", "w"]:
				part[each].append_array(lighter[each])
			var tris: PackedInt32Array = lighter["i"]
			for t in tris.size():
				tris[t] += first
			part["lods"].append([astray[called], tris])
		parts[item] = part
	parts["jacket"] = _part(_jacket(), {"hang": "torso"})
	var light := ImporterMesh.new()
	light.add_surface(Mesh.PRIMITIVE_TRIANGLES, _jacket())
	light.generate_lods(60.0, 25.0, [])
	for li in light.get_surface_lod_count(0):
		parts["jacket"]["lods"].append([light.get_surface_lod_size(0, li), light.get_surface_lod_indices(0, li)])
	for item: String in parts:
		print(item, " ", parts[item]["i"].size() / 3, " ", parts[item]["lods"].map(func(level: Array) -> int: return level[1].size() / 3))
	var baked := Resource.new()
	baked.set_meta(&"parts", parts)
	baked.set_meta(&"bones", BONES)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	ResourceSaver.save(baked, OUT, ResourceSaver.FLAG_COMPRESS)
	quit()


func _part(arrays: Array, spec: Dictionary) -> Dictionary:
	if spec.get("lies", false):
		_lay(arrays[Mesh.ARRAY_VERTEX])
	var whole := SurfaceTool.new()
	whole.create_from_arrays(arrays)
	whole.generate_tangents()
	arrays = whole.commit_to_arrays()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for at: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var pull := _pull(at, spec.hang)
		var most := range(pull.size())
		most.sort_custom(func(a: int, b: int) -> bool: return pull[a] > pull[b])
		var held := 0.0
		for k in 4:
			held += pull[most[k]]
		for k in 4:
			bones.append(most[k])
			weights.append(pull[most[k]] / held)
	return {"v": arrays[Mesh.ARRAY_VERTEX], "n": arrays[Mesh.ARRAY_NORMAL], "t": arrays[Mesh.ARRAY_TANGENT],
		"uv": arrays[Mesh.ARRAY_TEX_UV], "i": arrays[Mesh.ARRAY_INDEX], "b": bones, "w": weights, "lods": []}


## Lays the straps behind him on his back: none further off the jacket than
## webbing is thick.
func _lay(corners: PackedVector3Array) -> void:
	const THICK := 0.02
	for c in corners.size():
		var at := corners[c]
		if at.z > 0.0:
			continue
		var r := 1
		while r < JACKET.size() - 1 and JACKET[r].x < at.y:
			r += 1
		var ring := JACKET[r - 1].lerp(JACKET[r], clampf(inverse_lerp(JACKET[r - 1].x, JACKET[r].x, at.y), 0.0, 1.0))
		var across := minf(absf(at.x) / ring.y, 1.0)
		var back := ring.w * pow(1.0 - pow(across, 2.0 / 0.77), 0.77 / 2.0)
		corners[c].z = maxf(at.z, -back - THICK)


## How much each of BONES carries of something at `at`.
func _pull(at: Vector3, hang: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(BONES.size())
	match hang:
		"head":
			# (a neck goes down into the collar, which stays with the chest)
			var up := smoothstep(1.47, 1.56, at.y)
			out[BONES.find("Head")] = up
			out[BONES.find("Spine2")] = 1.0 - up
		"hips":
			out[0] = 1.0
		_:
			var above := 0
			while above < BEND.size() and float(BEND[above][0]) < at.y:
				above += 1
			var over: Array = BEND[mini(above, BEND.size() - 1)]
			var under: Array = BEND[maxi(above - 1, 0)]
			var t := 0.0 if over == under else inverse_lerp(under[0], over[0], at.y)
			for k in 4:
				out[k] = lerpf((under[1] as Array)[k], (over[1] as Array)[k], t)
			# (the shoulders lift what lies on them)
			var lifted := smoothstep(0.05, 0.19, absf(at.x)) * smoothstep(1.32, 1.47, at.y) * 0.35
			for k in 4:
				out[k] *= 1.0 - lifted
			out[BONES.find("LeftShoulder" if at.x > 0.0 else "RightShoulder")] = lifted
	return out


func _jacket() -> Array:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in JACKET:
		var round_it := PackedVector3Array()
		var along := PackedFloat32Array([0.0])
		for k in JACKET_ROUND + 1:
			var turn := PI / 2.0 + TAU * k / JACKET_ROUND
			var side := signf(sin(turn)) * pow(absf(sin(turn)), 0.77)
			var front := signf(cos(turn)) * pow(absf(cos(turn)), 0.77)
			round_it.append(Vector3(side * ring.y, ring.x, front * (ring.z if front > 0.0 else ring.w)))
			if k > 0:
				along.append(along[k - 1] + round_it[k].distance_to(round_it[k - 1]))
		for k in JACKET_ROUND + 1:
			# (cut the same before and behind, from the seam under one arm)
			var cut := minf(along[k], along[JACKET_ROUND] - along[k])
			tool.set_uv(CLOTH + Vector2(cut, JACKET[0].x - ring.x) * CLOTH_METRE)
			tool.set_smooth_group(0)
			tool.add_vertex(round_it[k])
	for r in JACKET.size() - 1:
		for k in JACKET_ROUND:
			var a := r * (JACKET_ROUND + 1) + k
			var b := a + JACKET_ROUND + 1
			for corner: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit_to_arrays()
