class_name ShadowShapes
extends RefCounted
## What a shadow proxy (ShadowProxies) is drawn as: the shape alone, as light
## as it can be. A merged model's triangles come as a plain list, three corners
## each, with a normal to each corner. A shadow map reads neither the normals
## nor the materials the corners are split for, so corners at one place are
## joined (the graphics card then places each once, not once for every triangle
## that meets there), and the engine's simplifier (meshoptimizer) thins the
## whole shape into levels of detail: walls and roofs too, where the merged
## meshes' own levels (MergeLods) only leave out small parts.
##
## Safe on a worker: typed values, on arrays and engine objects of its own.


## How many times further off than it is a level counts as. Proxies are drawn
## with a small lod_bias (ShadowProxies.SHADOW_LOD_BIAS), chosen for levels that
## only drop small parts; one that moves a wall's corner has to be closer.
## FL_SHADOW_SHAPE_CARE: another, to measure.
static var CARE := float(OS.get_environment("FL_SHADOW_SHAPE_CARE")) if OS.has_environment("FL_SHADOW_SHAPE_CARE") else 4.0


## A mesh too small to be worth the bother, in corners.
const LEAST := 300
## How long a frame may spend putting finished shapes in their meshes.
const PUT_BUDGET_US := 1000

static var _waiting: Array[Waiting] = []


## A mesh whose shape a worker is making.
class Waiting:
	var mesh: WeakRef
	var corners := PackedVector3Array()
	var shape: Shape
	var task := -1

	func run() -> void:
		var pieces: Array[PackedVector3Array] = [corners]
		shape = ShadowShapes.of(pieces)


## A mesh's surface, ready for add_surface_from_arrays.
class Shape:
	var arrays: Array = []
	var lods := {}
	## Each piece's corners in it: where they start and how many.
	var spans: Array[Vector2i] = []


## Puts the shape of `corners`, a plain list, in place of the surface `mesh`
## has, once a worker has made it (a house's is some ten milliseconds, and most
## models are merged on the frame's own thread). In the mesh itself, so every
## copy of the model casts it.
static func put_later(mesh: ArrayMesh, corners: PackedVector3Array) -> void:
	if corners.size() < LEAST or OS.has_feature("web") or OS.has_feature("nothreads"):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	var job := Waiting.new()
	job.mesh = weakref(mesh)
	job.corners = corners
	job.task = ViewJobs.add(job.run, "shadow shape")
	_waiting.append(job)
	if not tree.process_frame.is_connected(_put_ready):
		tree.process_frame.connect(_put_ready)


static func _put_ready() -> void:
	var started := Time.get_ticks_usec()
	var i := 0
	while i < _waiting.size() and Time.get_ticks_usec() - started < PUT_BUDGET_US:
		var job := _waiting[i]
		if not ViewJobs.is_done(job.task):
			i += 1
			continue
		_waiting.remove_at(i)
		ViewJobs.finish(job.task)
		var mesh := job.mesh.get_ref() as ArrayMesh
		if mesh != null:
			mesh.clear_surfaces()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job.shape.arrays, [], job.shape.lods)
	if _waiting.is_empty():
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_put_ready)


## The shape of the pieces, each a plain list of triangle corners. No triangle
## of any level spans two pieces, so one can be blanked out on its own.
static func of(pieces: Array[PackedVector3Array]) -> Shape:
	var out := Shape.new()
	var places := PackedVector3Array()
	var indices := PackedInt32Array()
	var levels: Array[Dictionary] = []  # each piece's: how far off -> its triangles
	var fulls: Array[PackedInt32Array] = []
	for piece: PackedVector3Array in pieces:
		var first := places.size()
		if piece.is_empty():
			out.spans.append(Vector2i(first, 0))
			levels.append({})
			fulls.append(PackedInt32Array())
			continue
		var joined := _joined(piece)
		var corners: PackedVector3Array = joined[Mesh.ARRAY_VERTEX]
		var full: PackedInt32Array = joined[Mesh.ARRAY_INDEX]
		var thinner := _levels(corners, full)
		if first > 0:
			full = _shifted(full, first)
			for off: float in thinner:
				thinner[off] = _shifted(thinner[off], first)
		places.append_array(corners)
		indices.append_array(full)
		out.spans.append(Vector2i(first, corners.size()))
		levels.append(thinner)
		fulls.append(full)
		Mats.breathe()
	out.arrays.resize(Mesh.ARRAY_MAX)
	out.arrays[Mesh.ARRAY_VERTEX] = places
	out.arrays[Mesh.ARRAY_INDEX] = indices
	if levels.size() == 1:
		out.lods = levels[0]
	else:
		out.lods = _together(levels, fulls, indices.size())
	return out


## A plain list's corners joined where they share a place: [places, triangles]
## as a mesh's arrays, in an order the graphics card reuses its corners in.
static func _joined(piece: PackedVector3Array) -> Array:
	var plain := []
	plain.resize(Mesh.ARRAY_MAX)
	plain[Mesh.ARRAY_VERTEX] = piece
	var tool := SurfaceTool.new()
	tool.create_from_arrays(plain)
	tool.index()
	tool.optimize_indices_for_cache()
	return tool.commit_to_arrays()


## The simplifier's levels of a joined shape: how far off -> triangles.
static func _levels(corners: PackedVector3Array, full: PackedInt32Array) -> Dictionary:
	# (every normal the same: the simplifier weighs how a surface turns as well
	# as where it is, and a shadow shows only where)
	var normals := PackedVector3Array()
	normals.resize(corners.size())
	normals.fill(Vector3.UP)
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = corners
	shape[Mesh.ARRAY_NORMAL] = normals
	shape[Mesh.ARRAY_INDEX] = full
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, shape)
	importer.generate_lods(25.0, 60.0, [])
	var out := {}
	for i in importer.get_surface_lod_count(0):
		var thin := importer.get_surface_lod_indices(0, i)
		if not thin.is_empty():
			out[importer.get_surface_lod_size(0, i) * CARE] = thin
	return out


## The pieces' levels as one mesh's: at each step of MergeLods' ladder, every
## piece as light as that lets it be.
static func _together(levels: Array[Dictionary], fulls: Array[PackedInt32Array], count: int) -> Dictionary:
	var out := {}
	var last := count
	for step: float in MergeLods.LOD_LADDER:
		var indices := PackedInt32Array()
		for i in levels.size():
			var best := fulls[i]
			for off: float in levels[i]:
				var thin: PackedInt32Array = levels[i][off]
				if off <= step and thin.size() < best.size():
					best = thin
			indices.append_array(best)
		# (a level only where it saves something worth a switch)
		if indices.size() < last - (last >> 4):
			out[step] = indices
			last = indices.size()
	return out


static func _shifted(indices: PackedInt32Array, by: int) -> PackedInt32Array:
	var out := indices.duplicate()
	for i in out.size():
		out[i] += by
		if i & 4095 == 4095:
			Mats.breathe()
	return out
