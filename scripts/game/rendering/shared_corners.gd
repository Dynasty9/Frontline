class_name SharedCorners
extends RefCounted
## Merged meshes told which of their triangles' corners are the same. They're
## gathered as plain triangle lists, three corners of its own a triangle, and
## the graphics card works every corner of them out, in the depth pass, the
## picture and each shadow map. With an index to the first corner just like it
## (CornerWeld), each is worked out once; the triangles drawn are the same.

## FL_NO_SHARED_CORNERS=1: every triangle with three corners of its own, to compare.
static var on := not OS.has_environment("FL_NO_SHARED_CORNERS")


## A triangle list's surface (its index none, or every corner in order) and its
## levels of detail, given shared corners. `places`: only where a corner is
## counts, for a mesh that's only ever a shadow. Native code may only be called
## on the main thread: a model being built in slices has it do this, and a
## surface made on any other thread is left as it is.
static func share(arrays: Array, lods: Dictionary, places := false) -> void:
	if not on:
		return
	var here := OS.get_thread_caller_id()
	if here == OS.get_main_thread_id():
		_share(arrays, lods, places)
	elif here == Mats.slicer_tid:
		Mats.slicer.call(&"on_main", _share.bind(arrays, lods, places))


static func _share(arrays: Array, lods: Dictionary, places: bool) -> void:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	if not places:
		if arrays[Mesh.ARRAY_NORMAL] != null:
			n = arrays[Mesh.ARRAY_NORMAL]
		if arrays[Mesh.ARRAY_COLOR] != null:
			c = arrays[Mesh.ARRAY_COLOR]
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			uv = arrays[Mesh.ARRAY_TEX_UV]
	var same := CornerWeld.weld(v, n, c, uv, 0)
	arrays[Mesh.ARRAY_INDEX] = same
	for level: float in lods:
		lods[level] = CornerWeld.through(lods[level], same)
