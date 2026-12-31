extends RefCounted
## The soldier's own mesh with a lighter version for the middle distance, where
## most men on screen stand (35 to 90 m; past that he is a shared distant
## figure, SoldierViewBatch). Of the versions he was imported with, his webbing
## and kit's third had lost whole pouches and sleeves and so was never near
## enough to the full one to be drawn: from 25 m out to 90 he was 11,600
## triangles, again in every shadow map.

const JoinedLods := preload("res://scripts/game/rendering/joined_lods.gd")
## The most (m) a version may say it is off by: past this they lose whole parts.
const MOST := 0.1
## A version said to be further off than this is a coarse one, and the
## simplifier's figure for those counts how the surface turns as well as where
## it lies: it's about 1.6 times what they measure in metres. They go by this
## much of it, a quarter over what they measure
## (tests/unit/soldier_levels.gd measures them).
const COARSE := 0.05
const COARSE_SHARE := 0.75
## How much sooner his shadow steps down its versions than he does (lod_bias):
## as distant men's shadows, not the far lighter levels hulls and houses cast at
## (ShadowProxies.SHADOW_LOD_BIAS), since a man is thin.
const SHADOW_BIAS := 0.5
## The versions of him nearer than this (m) aren't kept for his shadow: its
## edge is softer than that. The corners only they use would be most of its
## mesh, and every corner is posed on the graphics card each time he moves, so
## a finer body would cost there what it saves in the shadow maps.
const SHADOW_FINEST := 0.02
## The bones each of its corners follows: the four that pull it most. One or
## two in a hundred of his follow more, by a hair.
const SHADOW_BONES := 4

static var _made := {}  # an imported mesh -> his
static var _shadows := {}  # his mesh -> the one he casts his shadow with
static var _shadow_material: StandardMaterial3D


## `mesh`, the imported character, with its levels (made once).
static func of(mesh: ArrayMesh) -> ArrayMesh:
	if not _made.has(mesh):
		_made[mesh] = _make(mesh)
	return _made[mesh]


static func _make(mesh: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _levels(mesh, s, arrays), mesh.surface_get_format(s))
		out.surface_set_material(s, mesh.surface_get_material(s))
	return out


## The versions a surface came with, where they're any use, and where that
## leaves it without a coarse one, one thinned with its split corners joined.
static func _levels(mesh: ArrayMesh, s: int, arrays: Array) -> Dictionary:
	var out := {}
	var lightest := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	var coarse := false
	for level: Array in MergeLods.engine_lods(mesh, s):
		var off: float = level[0]
		if off > MOST:
			break
		out[off * (COARSE_SHARE if off > COARSE else 1.0)] = level[1]
		lightest = (level[1] as PackedInt32Array).size()
		coarse = off > COARSE
	if not coarse:
		var thinned := JoinedLods.levels(arrays, MOST, true)
		for off: float in thinned:
			if off > COARSE and (thinned[off] as PackedInt32Array).size() < lightest:
				out[off * COARSE_SHARE] = thinned[off]
	return out


## Has a man cast his shadow through a lighter body of his own, on the same
## bones, that only the shadow maps see. The sun draws him again into each of
## its maps, and a shadow shows neither his materials nor his finest detail.
static func cast_through_lighter(man: MeshInstance3D) -> MeshInstance3D:
	var caster := MeshInstance3D.new()
	caster.name = &"ShadowProxy"
	caster.mesh = shadow_mesh(man.mesh)
	caster.skin = man.skin
	caster.skeleton = man.skeleton
	caster.transform = man.transform
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.gi_mode = GeometryInstance3D.GI_MODE_DISABLED  # (what it stands in for is there already)
	caster.lod_bias = SHADOW_BIAS
	caster.set_meta(&"shadow_proxy", true)
	ShadowProxies.cast_through_proxy(man, man.cast_shadow)
	man.add_sibling(caster)
	return caster


## All of `man` (a mesh from `of`) in one surface, from his first version
## SHADOW_FINEST or more off him, with only the corners that takes, and those
## split for his texture joined again (made once).
static func shadow_mesh(man: ArrayMesh) -> ArrayMesh:
	if not _shadows.has(man):
		_shadows[man] = _make_shadow(man)
	return _shadows[man]


static func _make_shadow(man: ArrayMesh) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var versions: Array[Array] = []  # each surface's: [how far off, triangles], finest first
	var steps: Array[float] = []  # how far off any version of any surface is
	var ids := {}  # a place and the bone it hangs on -> its joined corner
	for s in man.get_surface_count():
		var arrays := man.surface_get_arrays(s)
		var from: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var facing: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var hung: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var pull: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each := hung.size() / from.size()
		var levels := MergeLods.engine_lods(man, s)
		while levels.size() > 1 and float(levels[0][0]) < SHADOW_FINEST:
			levels.pop_front()
		if levels.is_empty():
			levels = [[0.0, arrays[Mesh.ARRAY_INDEX]]]
		var joined := PackedInt32Array()
		joined.resize(from.size())
		joined.fill(-1)
		var kept: Array = []
		for level: Array in levels:
			var tris: PackedInt32Array = level[1]
			for t in tris.size():
				var index := tris[t]
				if joined[index] < 0:
					var place := Vector3i((from[index] * 100000.0).round())
					var key := Vector4i(place.x, place.y, place.z, hung[index * each])
					var id: int = ids.get(key, -1)
					if id < 0:
						id = vertices.size()
						ids[key] = id
						vertices.append(from[index])
						normals.append(Vector3.ZERO)
						# (the strongest come first)
						var held := 0.0
						for k in SHADOW_BONES:
							held += pull[index * each + k]
						for k in SHADOW_BONES:
							bones.append(hung[index * each + k])
							weights.append(pull[index * each + k] / held if held > 0.0 else 0.0)
					normals[id] += facing[index]
					joined[index] = id
				tris[t] = joined[index]
			kept.append([level[0], tris])
			steps.append(level[0])
		versions.append(kept)
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 1e-6 else Vector3.UP
	# (a version of the whole of him for each step: every surface's lightest
	# that is no further off than that)
	steps.sort()
	var out := {}
	var full := PackedInt32Array()
	for step in steps:
		var tris := PackedInt32Array()
		var whole := true
		for kept: Array in versions:
			var best: Variant = null
			for level: Array in kept:
				if float(level[0]) <= step:
					best = level[1]
			if best == null:
				whole = false
				break
			tris.append_array(best as PackedInt32Array)
		if not whole:
			continue
		if full.is_empty():
			full = tris
		else:
			out[step] = tris
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = vertices
	shape[Mesh.ARRAY_NORMAL] = normals
	shape[Mesh.ARRAY_BONES] = bones
	shape[Mesh.ARRAY_WEIGHTS] = weights
	shape[Mesh.ARRAY_INDEX] = full
	if _shadow_material == null:
		_shadow_material = StandardMaterial3D.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape, [], out)
	mesh.surface_set_material(0, _shadow_material)
	return mesh
