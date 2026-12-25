class_name BakedParts
extends RefCounted
## Models kept as triangles on disk rather than put together in code: rifles
## and street clutter, each a list of parts by what it's made of ("metal",
## "wood"...). They hold no picture and no colour: whoever draws one gives
## each part one of the game's surfaces and its own tint, so it merges with
## what it's carried by or stands among, and costs no draw call of its own.
## Baked by tools/generated/bake_parts.gd.

static var _held := {}


## The parts of the model at `path`: what each is made of -> its mesh. The
## meshes are shared, and keep their triangles and lighter versions for merging.
static func of(path: String) -> Dictionary:
	if _held.has(path):
		return _held[path]
	var parts := {}
	var baked := load(path) as Resource
	if baked == null:
		push_error("No baked model at %s" % path)
		return parts
	var stored: Dictionary = baked.get_meta(&"parts")
	for made_of: String in stored:
		var part: Dictionary = stored[made_of]
		var arrays := MeshArrays.surface(part["v"], part["n"])
		if part.has("uv"):
			arrays[Mesh.ARRAY_TEX_UV] = part["uv"]
		arrays[Mesh.ARRAY_INDEX] = part["i"]
		var mesh := MeshArrays.kept_mesh(arrays)
		MergeLods.carry_lods(mesh, {0: part["lods"]})
		parts[made_of] = mesh
	_held[path] = parts
	return parts


## The model's parts as nodes under `parent`, each in the plain colour `tints`
## gives what it's made of.
static func add(parent: Node3D, path: String, tints: Dictionary, at := Vector3.ZERO) -> void:
	var parts := of(path)
	for made_of: String in parts:
		Res.mi(parent, parts[made_of], Res.mat(tints[made_of]), at, Vector3.ZERO, false)
