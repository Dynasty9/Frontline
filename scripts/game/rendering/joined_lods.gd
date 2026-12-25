extends RefCounted
## Lighter versions (levels of detail) of a mesh whose corners are split nearly
## everywhere: by hard edges and by the seams of its texture. The splits hold a
## simplifier to almost all of it, and what it does take away is whole parts. So
## the mesh is thinned by shape alone, with the split corners joined, and each
## triangle left takes the mesh's own corners that face its way: the levels are
## only other triangles over the same corners, with their skin and texture.


## As add_surface_from_arrays takes them: how far off each is from the full one
## (m; the renderer draws it once that is under a pixel or so, Settings' mesh
## LOD threshold) and its triangles. None is further off than `most`. With
## `hold_parts`, a separate part larger than a level is off by (a buckle) stays
## in it, where the thinning would have dropped it whole. Corners are joined
## where they share a cell of a grid with `per_metre` cells to the metre: a scan
## in loose pieces whose edges nearly meet takes a coarse one, to close its cracks.
static func levels(arrays: Array, most: float, hold_parts := false, per_metre := 100000.0) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ids := {}  # a place -> its joined corner
	var places := PackedVector3Array()
	var splits: Array[PackedInt32Array] = []  # each joined corner's own ones
	var joined := PackedInt32Array()
	var seen := {}
	for index in indices:
		var key := Vector3i((vertices[index] * per_metre).round())
		var id: int = ids.get(key, -1)
		if id < 0:
			id = places.size()
			ids[key] = id
			places.append(vertices[index])
			splits.append(PackedInt32Array())
		joined.append(id)
		if not seen.has(index):
			seen[index] = true
			splits[id].append(index)
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = places
	shape[Mesh.ARRAY_INDEX] = joined
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, shape)
	importer.generate_lods(25.0, 60.0, [])
	var part_of := _parts(joined, places.size()) if hold_parts else PackedInt32Array()
	var out := {}
	var finer := joined
	for i in importer.get_surface_lod_count(0):
		var off := importer.get_surface_lod_size(0, i)
		if off > most:
			break
		var thin := importer.get_surface_lod_indices(0, i)
		if hold_parts:
			thin.append_array(_dropped(finer, thin, part_of, places, off))
			finer = thin
		out[off] = _corners_facing(thin, places, splits, arrays)
	return out


## Which separate part of the mesh each joined corner belongs to.
static func _parts(joined: PackedInt32Array, count: int) -> PackedInt32Array:
	var parents := PackedInt32Array()
	parents.resize(count)
	for i in count:
		parents[i] = i
	for t in range(0, joined.size(), 3):
		var a := joined[t]
		while parents[a] != a:
			parents[a] = parents[parents[a]]
			a = parents[a]
		for corner: int in [1, 2]:
			var b := joined[t + corner]
			while parents[b] != b:
				parents[b] = parents[parents[b]]
				b = parents[b]
			parents[b] = a
	for i in count:
		var root := i
		while parents[root] != root:
			root = parents[root]
		parents[i] = root
	return parents


## The triangles `finer` has of the parts that `thin` has nothing left of,
## where the part is larger than `off`, corner to corner.
static func _dropped(finer: PackedInt32Array, thin: PackedInt32Array, part_of: PackedInt32Array, places: PackedVector3Array, off: float) -> PackedInt32Array:
	var left := {}
	for id in thin:
		left[part_of[id]] = true
	var lost := {}  # part -> [its box, its triangles]
	for t in range(0, finer.size(), 3):
		var part := part_of[finer[t]]
		if left.has(part):
			continue
		if not lost.has(part):
			lost[part] = [AABB(places[finer[t]], Vector3.ZERO), []]
		var entry: Array = lost[part]
		for corner in 3:
			entry[0] = (entry[0] as AABB).expand(places[finer[t + corner]])
			(entry[1] as Array).append(finer[t + corner])
	var out := PackedInt32Array()
	for part: int in lost:
		if (lost[part][0] as AABB).size.length() > off:
			out.append_array(PackedInt32Array(lost[part][1] as Array))
	return out


## The joined corners of `thin` back as the mesh's own: of the corners split at
## a place, the one whose surface faces most as the triangle does, near the
## triangle's first on the texture so it isn't smeared across it.
static func _corners_facing(thin: PackedInt32Array, places: PackedVector3Array, splits: Array[PackedInt32Array], arrays: Array) -> PackedInt32Array:
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var out := PackedInt32Array()
	out.resize(thin.size())
	for t in range(0, thin.size(), 3):
		var a := places[thin[t]]
		var facing := (places[thin[t + 2]] - a).cross(places[thin[t + 1]] - a).normalized()
		for corner in 3:
			var best := -INF
			for index in splits[thin[t + corner]]:
				var fit := normals[index].dot(facing)
				if corner > 0:
					fit -= uvs[index].distance_to(uvs[out[t]])
				if fit > best:
					best = fit
					out[t + corner] = index
	return out
