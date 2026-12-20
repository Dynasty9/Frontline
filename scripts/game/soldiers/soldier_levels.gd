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

static var _made := {}  # an imported mesh -> his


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
