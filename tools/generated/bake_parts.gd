extends SceneTree
## Bakes generated models (GLB, a painted low-triangle mesh) into the parts
## BakedParts loads: turned to the game's axes and real size, each triangle
## given to what it's made of by its painted colour, normals smoothed up to a
## crease, and lighter versions added. The picture is thrown away: the game
## draws the parts with its own surfaces.
##   godot --headless --path . --script tools/generated/bake_parts.gd -- SOURCES_DIR [model ...]
## SOURCES_DIR holds NAME.glb for each model in the list (models.json).

const LIST := "res://tools/generated/models.json"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	for model: String in list:
		if args.size() > 1 and model not in args.slice(1):
			continue
		_bake(model, list[model], args[0])
	quit()


func _bake(model: String, spec: Dictionary, sources: String) -> void:
	var tris := _read(sources.path_join(str(spec.get("source", model)) + ".glb"))
	if tris.is_empty():
		push_error("%s: nothing read" % model)
		return
	var corners: PackedVector3Array = tris[0]
	if spec.has("painted"):
		_bake_painted(model, spec, corners, tris[2])
		return
	corners = _place(corners, spec)
	var made := _made_of(corners, tris[1], spec)
	var normals := _normals(corners, cos(deg_to_rad(float(spec.get("crease", 38.0)))))
	var parts := {}
	var line := ""
	for name: String in spec["parts"]:
		if name in spec.get("drop", []):
			continue  # (wire too thin to come out whole: built in code)
		var part := _part(corners, normals, made, name)
		if part.is_empty():
			continue
		parts[name] = part
		line += "  %s %d" % [name, (part["i"] as PackedInt32Array).size() / 3]
		for lod: Array in part["lods"]:
			line += "/%d" % ((lod[1] as PackedInt32Array).size() / 3)
	var baked := Resource.new()
	baked.resource_name = model
	baked.set_meta(&"parts", parts)
	var path := "res://%s" % spec["to"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var failed := ResourceSaver.save(baked, path, ResourceSaver.FLAG_COMPRESS)
	var box := AABB(corners[0], Vector3.ZERO)
	for c in corners:
		box = box.expand(c)
	print("%s: %d triangles, %s to %s,%s%s" % [model, corners.size() / 3, box.position.snappedf(0.001), box.end.snappedf(0.001), line, "" if failed == OK else "  NOT SAVED"])


## An animal, which keeps its painted skin (assets/birds/*.jpg, laid out by
## `uv`): facing -z and `length` long, its feet at the origin (`stand`: how far
## back from the front they are, as a share of its length), tipped by `tip`
## degrees; below `hip` its legs, each corner with how far it draws up into the body in flight.
func _bake_painted(model: String, spec: Dictionary, corners: PackedVector3Array, uv: PackedVector2Array) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(float(spec.get("turn", 0.0))))
	var box := AABB(turn * corners[0], Vector3.ZERO)
	for c in corners:
		box = box.expand(turn * c)
	var k := float(spec["length"]) / box.size.z
	var at := Vector3(box.get_center().x, box.position.y, box.position.z + box.size.z * float(spec.get("stand", 0.5)))
	var tip := Basis(Vector3.RIGHT, deg_to_rad(float(spec.get("tip", 0.0))))
	var hip := float(spec.get("hip", -INF))
	var placed := PackedVector3Array()
	for c in corners:
		placed.append(tip * ((turn * c - at) * k) + Vector3(0.0, float(spec.get("lift", 0.0)), 0.0))
	var normals := _normals(placed, cos(deg_to_rad(float(spec.get("crease", 70.0)))))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()
	var up := PackedFloat32Array()
	var index := PackedInt32Array()
	var known := {}
	for i in placed.size():
		var key := [placed[i].snappedf(0.0001), normals[i].snappedf(0.01), uv[i].snappedf(0.0005)]
		if not known.has(key):
			known[key] = v.size()
			v.append(placed[i])
			n.append(normals[i])
			t.append(uv[i])
			up.append(maxf(hip - placed[i].y, 0.0) * 1.5 if placed[i].z < float(spec.get("legs_before", INF)) else 0.0)
		index.append(known[key])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = t
	arrays[Mesh.ARRAY_INDEX] = index
	var light := ImporterMesh.new()
	light.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	light.generate_lods(60.0, 25.0, [])
	var levels := [index]
	for li in light.get_surface_lod_count(0):
		levels.append(light.get_surface_lod_indices(0, li))
	var baked := Resource.new()
	baked.resource_name = model
	baked.set_meta(&"skin", {"v": v, "n": n, "uv": t, "up": up, "levels": levels})
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://%s" % (spec["to"] as String).get_base_dir()))
	ResourceSaver.save(baked, "res://%s" % spec["to"], ResourceSaver.FLAG_COMPRESS)
	var size := AABB(v[0], Vector3.ZERO)
	for c in v:
		size = size.expand(c)
	print("%s: painted, %s to %s, triangles %s" % [model, size.position.snappedf(0.001), size.end.snappedf(0.001), levels.map(func(l: PackedInt32Array) -> int: return l.size() / 3)])


## The file's triangles: [corners, a colour for each triangle, where each
## corner is on the picture].
func _read(path: String) -> Array:
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	if doc.append_from_file(path, state) != OK:
		return []
	var scene := doc.generate_scene(state)
	var corners := PackedVector3Array()
	var colours := PackedColorArray()
	var spots := PackedVector2Array()
	for node: Node in scene.find_children("*", "ImporterMeshInstance3D", true, false) + scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: Variant = node.get("mesh")
		var xf := Transform3D.IDENTITY
		var up: Node = node
		while up is Node3D:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		for si: int in mesh.get_surface_count():
			var arrays: Array = mesh.get_surface_arrays(si) if mesh is ImporterMesh else (mesh as Mesh).surface_get_arrays(si)
			var mat: BaseMaterial3D = mesh.get_surface_material(si) if mesh is ImporterMesh else (mesh as Mesh).surface_get_material(si)
			var image: Image = mat.albedo_texture.get_image() if mat != null and mat.albedo_texture != null else null
			if image != null and image.is_compressed():
				image.decompress()
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for t in range(0, index.size(), 3):
				for k in 3:
					corners.append(xf * v[index[t + k]])
					spots.append(uv[index[t + k]])
				colours.append(_colour(image, uv[index[t]], uv[index[t + 1]], uv[index[t + 2]]))
	scene.free()
	return [corners, colours, spots]


## The middling colour of a triangle of the picture (a dozen points in it).
func _colour(image: Image, a: Vector2, b: Vector2, c: Vector2) -> Color:
	if image == null:
		return Color(0.5, 0.5, 0.5)
	var seen: Array[Color] = []
	for i in 5:
		for j in 5 - i:
			var u := (i + 0.4) / 5.2
			var w := (j + 0.4) / 5.2
			var p := (a * (1.0 - u - w) + b * u + c * w) * Vector2(image.get_size())
			seen.append(image.get_pixel(clampi(int(p.x), 0, image.get_width() - 1), clampi(int(p.y), 0, image.get_height() - 1)))
	seen.sort_custom(func(x: Color, y: Color) -> bool: return x.get_luminance() < y.get_luminance())
	return seen[seen.size() / 2]


## Turned (`turn`, degrees about y), scaled to `length` along its longest
## side, and stood where the game holds or stands it: `grip` puts that share
## of the length at z = 0.05 with the bore on `bore`; without it the model
## stands on the ground, centred.
func _place(corners: PackedVector3Array, spec: Dictionary) -> PackedVector3Array:
	var turn := Basis(Vector3.UP, deg_to_rad(float(spec.get("turn", 0.0))))
	var box := AABB(turn * corners[0], Vector3.ZERO)
	for c in corners:
		box = box.expand(turn * c)
	var axis := str(spec.get("along", "z"))
	var k := float(spec["length"]) / box.size["xyz".find(axis)]
	var move := Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
	if spec.has("grip"):
		# the bore: the middle of what's nearest the muzzle
		var low := INF
		var high := -INF
		var left := INF
		var right := -INF
		for c in corners:
			var p := turn * c
			if p.z < box.position.z + box.size.z * float(spec.get("muzzle", 0.03)):
				low = minf(low, p.y)
				high = maxf(high, p.y)
				left = minf(left, p.x)
				right = maxf(right, p.x)
		move = Vector3(-(left + right) * 0.5, -(low + high) * 0.5 + float(spec.get("bore", 0.0)) / k, -box.position.z - box.size.z * float(spec["grip"]) + 0.05 / k)
	var out := PackedVector3Array()
	var squeeze: Array = spec.get("shorten", [])  # [from z, share]: what's ahead of it drawn in
	var legs: Array = spec.get("legs", [])  # [from y, share]: what's below it made that much taller
	for c in corners:
		var p := (turn * c + move) * k
		if not squeeze.is_empty() and p.z < float(squeeze[0]):
			p.z = float(squeeze[0]) + (p.z - float(squeeze[0])) * float(squeeze[1])
		if not legs.is_empty() and p.y < float(legs[0]):
			p.y = float(legs[0]) + (p.y - float(legs[0])) * float(legs[1])
		out.append(p)
	return out


## What each triangle is made of: the part whose colour (or colours) is
## nearest its own, then what most of its neighbours are, so a scuff in the
## paint doesn't speckle it, then what the boxes in `where` say.
func _made_of(corners: PackedVector3Array, colours: PackedColorArray, spec: Dictionary) -> PackedStringArray:
	var made := PackedStringArray()
	var looks: Dictionary = spec["parts"]
	for c in colours:
		var best := ""
		var near := INF
		for name: String in looks:
			for html: String in looks[name]:
				var d := _apart(c, Color.html(html))
				if d < near:
					near = d
					best = name
		made.append(best)
	var beside := {}
	for t in colours.size():
		for k in 3:
			var a := corners[t * 3 + k].snappedf(0.0002)
			var b := corners[t * 3 + (k + 1) % 3].snappedf(0.0002)
			var key: Array = [a, b] if a < b else [b, a]
			if not beside.has(key):
				beside[key] = []
			(beside[key] as Array).append(t)
	var next: Array[PackedInt32Array] = []
	next.resize(colours.size())
	for key: Array in beside:
		for t: int in beside[key]:
			for o: int in beside[key]:
				if o != t:
					next[t].append(o)
	for turn in int(spec.get("smooth", 3)):
		var after := made.duplicate()
		for t in colours.size():
			var votes := {made[t]: _area(corners, t) * 1.2 + 1e-9}
			for o in next[t]:
				votes[made[o]] = float(votes.get(made[o], 0.0)) + _area(corners, o)
			for name: String in votes:
				if float(votes[name]) > float(votes[after[t]]):
					after[t] = name
		made = after
	for rule: Array in spec.get("where", []):
		# [part, [least x, y, z], [most x, y, z]]
		var box := AABB(Vector3(rule[1][0], rule[1][1], rule[1][2]), Vector3.ZERO).expand(Vector3(rule[2][0], rule[2][1], rule[2][2]))
		for t in colours.size():
			if box.has_point((corners[t * 3] + corners[t * 3 + 1] + corners[t * 3 + 2]) / 3.0):
				made[t] = rule[0]
	return made


func _area(corners: PackedVector3Array, t: int) -> float:
	return (corners[t * 3 + 1] - corners[t * 3]).cross(corners[t * 3 + 2] - corners[t * 3]).length()


## How unlike two colours are, hue counting for more than how light they are.
func _apart(a: Color, b: Color) -> float:
	var la := (a.r + a.g + a.b) / 3.0
	var lb := (b.r + b.g + b.b) / 3.0
	return Vector3(a.r - la - b.r + lb, a.g - la - b.g + lb, a.b - la - b.b + lb).length() * 2.5 + absf(la - lb)


## A normal for each corner: the faces round it that lie within a crease of its own.
func _normals(corners: PackedVector3Array, crease: float) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var round_it := {}
	for t in corners.size() / 3:
		faces.append((corners[t * 3 + 2] - corners[t * 3]).cross(corners[t * 3 + 1] - corners[t * 3]))
		for k in 3:
			var key := corners[t * 3 + k].snappedf(0.0002)
			if not round_it.has(key):
				round_it[key] = []
			(round_it[key] as Array).append(t)
	var out := PackedVector3Array()
	for i in corners.size():
		var own := faces[i / 3].normalized()
		var sum := Vector3.ZERO
		for t: int in round_it[corners[i].snappedf(0.0002)]:
			if faces[t].normalized().dot(own) >= crease:
				sum += faces[t]
		out.append(sum.normalized() if sum.length_squared() > 0.0 else Vector3.UP)
	return out


## The triangles made of `name`: indexed, with lighter versions as MergeLods
## chains keep them ([[how far off, indices], ...]).
func _part(corners: PackedVector3Array, normals: PackedVector3Array, made: PackedStringArray, name: String) -> Dictionary:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var index := PackedInt32Array()
	var known := {}
	for t in made.size():
		if made[t] != name or _area(corners, t) < 1e-9:
			continue
		for k in 3:
			var p := corners[t * 3 + k].snappedf(0.0001)
			var q := normals[t * 3 + k].snappedf(0.01)
			var key := [p, q]
			if not known.has(key):
				known[key] = v.size()
				v.append(p)
				n.append(q.normalized())
			index.append(known[key])
	if index.is_empty():
		return {}
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = index
	var light := ImporterMesh.new()
	light.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	light.generate_lods(60.0, 25.0, [])
	var lods := []
	for li in light.get_surface_lod_count(0):
		lods.append([light.get_surface_lod_size(0, li), light.get_surface_lod_indices(0, li)])
	return {"v": v, "n": n, "i": index, "lods": lods}
