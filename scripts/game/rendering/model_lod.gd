class_name ModelLod
## Whether the models the game makes have levels of detail, and the check that
## keeps it that way.
##
## The game makes its models in code, in dozens of places, and each has its own
## level of detail: a vehicle's distant stand-in (DistantMeshes.attach_distance_lod),
## merged scenery's lighter versions (MergeLods.LOD_LADDER), the grass's, the
## riprap's and the ground's distances, the far-off men drawn as one batch.
## Nothing made a new model have one. tests/unit/model_lod.gd now does: every
## vehicle, parked car, wreck and building kind is built and must have nearly
## all its triangles under a level of detail, and the kinds that don't yet are
## listed there with what they have, so that number can only fall.
##
## (A default given to everything at run time was tried first: a watcher that
## gave each mesh without a level of its own a distance it stopped being drawn
## at, about a pixel across. Measured on a 2 km battle at 1440p High, on and off
## in turn in the same view, it drew no less: what has no level of detail there
## is under a million triangles of sixty million, mostly MultiMeshes it can't
## touch, and what it could cut was already too small to cost anything.)
##
## `--lod-audit` prints, at --shot-at, what each script's models draw in a
## rendered battle and how much of it has a level of detail.


## Make distant meshes at once rather than on a worker (the tests, which
## check a model as soon as it's built).
static var bake_now := false

static var _jobs: Array = []  # [node, distance, originals, Mats bake job]
static var _polling := false


## Gives the merged meshes directly under `node` a distant stand-in from
## `distance` out (DistantMeshes.attach_distance_lod), made on a worker: one surface in
## its materials' own colours, simplified, with lighter versions of its own.
## The meshes must have kept their triangles (Mats.keep_flat), which they
## forget here. `keep`: what stays as it is near and far (a flag, a door).
static func distant_later(node: Node3D, distance: float, keep: Array = []) -> void:
	var lod := DistantMeshes.distance_lod_parts(node, keep)
	# (a mesh drawn in a material with no plain colour to stand in for it, a
	# vertex-coloured one, stays as it is near and far)
	var plain := true
	for group: Dictionary in (lod[0] as Dictionary).values() if not lod.is_empty() else []:
		if (group.mat as ShaderMaterial).get_shader_parameter("col_a") == null:
			plain = false
	if not plain:
		var more := keep.duplicate()
		for o: MeshInstance3D in lod[1]:
			for si in o.mesh.get_surface_count():
				var m := (o.material_override if o.material_override else o.get_active_material(si)) as ShaderMaterial
				if m == null or m.get_shader_parameter("col_a") == null:
					more.append(o)
					break
		lod = DistantMeshes.distance_lod_parts(node, more)
	Mats.drop_flat(node)
	if lod.is_empty():
		return
	if bake_now:
		DistantMeshes.attach_distance_lod(node, distance, lod[1], DistantMeshes._bake_groups(lod[0], true))
		return
	_jobs.append([node, distance, lod[1], DistantMeshes.bake_groups_later(lod[0], true)])
	if not _polling:
		_polling = true
		(Engine.get_main_loop() as SceneTree).process_frame.connect(_poll)


## Puts in place the distant meshes that are made (the models they're for may
## have been rebuilt or freed meanwhile: then the mesh is only kept for the
## next of its kind).
static func _poll() -> void:
	var i := 0
	while i < _jobs.size():
		var job: Array = _jobs[i]
		if not DistantMeshes.bake_done(job[3]):
			i += 1
			continue
		_jobs.remove_at(i)
		var mesh := DistantMeshes.bake_result(job[3])
		var node: Node3D = job[0] if is_instance_valid(job[0]) else null
		if node == null or not node.is_inside_tree():
			continue
		var originals: Array = []
		for o: Variant in job[2]:
			if is_instance_valid(o) and (o as Node).get_parent() == node:
				originals.append(o)
		if originals.size() == (job[2] as Array).size():
			DistantMeshes.attach_distance_lod(node, float(job[1]), originals, mesh)
	if _jobs.is_empty() and _polling:
		_polling = false
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_poll)


## The mesh with lighter versions of its own, simplified as an imported
## mesh's are (for a small mesh drawn many times over: a sandbag in a wall).
static func with_levels(mesh: ArrayMesh) -> ArrayMesh:
	var importer := ImporterMesh.new()
	for s in mesh.get_surface_count():
		importer.add_surface(mesh.surface_get_primitive_type(s), mesh.surface_get_arrays(s), [], {}, mesh.surface_get_material(s))
	importer.generate_lods(25.0, 60.0, [])
	return importer.get_mesh()


## How a model is covered: "mesh" (lighter versions of its own, which the
## renderer picks by distance), "range" (a distance it stops being drawn at),
## "range+mesh", "distant" (it is the distant stand-in for something), or
## "none". `lods` caches has_levels by mesh.
static func cover(g: GeometryInstance3D, mesh: Mesh, lods: Dictionary = {}) -> String:
	var rid := mesh.get_rid()
	if not lods.has(rid):
		lods[rid] = has_levels(mesh)
	if g.visibility_range_begin > 0.0:
		return "distant"
	if g.visibility_range_end > 0.0 or not g.visibility_parent.is_empty():
		return "range+mesh" if lods[rid] else "range"
	return "mesh" if lods[rid] else "none"


## Whether a mesh has lighter versions of its own (generated or merged).
static func has_levels(mesh: Mesh) -> bool:
	for s in mesh.get_surface_count():
		if not (RenderingServer.mesh_get_surface(mesh.get_rid(), s).get("lods", []) as Array).is_empty():
			return true
	return false


## [triangles, triangles with no level of detail] shown under root.
static func bare(root: Node) -> Array:
	var all := 0
	var none := 0
	var owners := audit(root)
	for who: String in owners:
		for c: String in owners[who]:
			all += int(owners[who][c][1])
			if c == "none":
				none += int(owners[who][c][1])
	return [all, none]


## [instances, triangles, shadow triangles] by kind of cover, by owner.
static func _lod_tris(mesh: ArrayMesh, scale: float, dist: float, mult: float, thr: float) -> int:
	var tot := 0
	for si in mesh.get_surface_count():
		var d: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), si)
		var full: int = mesh.surface_get_array_index_len(si) / 3
		var pick := full
		for l: Dictionary in d.get("lods", []):
			var ss: float = float(l["edge_length"]) * scale / (dist * mult)
			if ss > thr:
				break
			var data: PackedByteArray = l["index_data"]
			pick = (data.size() / (4 if full * 3 > 65535 else 2)) / 3
		tot += pick
	return tot


static func _twin_probe(root: Node) -> void:
	var cam := root.get_viewport().get_camera_3d()
	var mult := cam.get_camera_projection().get_lod_multiplier()
	var thr := root.get_viewport().mesh_lod_threshold / 2560.0
	var shadow_far := 0.0
	var sums := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(true):
			stack.append(c)
		if not (n is MeshInstance3D and n.name.begins_with("ShadowTwin") and (n as Node3D).is_visible_in_tree()):
			continue
		var mi := n as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		var o := cam.global_position
		var dist := 0.0
		if not box.has_point(o):
			var cl := o.clamp(box.position, box.end)
			dist = o.distance_to(cl)
		dist = maxf(dist, 1.0)
		if dist > 300.0:
			continue
		var sm := mi.material_override as ShaderMaterial
		var kind := "surface" if sm and Mats.is_surface(sm.shader) else "other"
		var row: Array = sums.get(kind, [0, 0, 0])
		row[0] += 1
		row[1] += _lod_tris(mi.mesh as ArrayMesh, 1.0, dist, mult, thr)
		row[2] += _lod_tris(mi.mesh as ArrayMesh, mi.lod_bias, dist, mult, thr)
		sums[kind] = row
	print("TWINPROBE mult=%.3f thr=%.6f %s" % [mult, thr, sums])


static func audit(root: Node) -> Dictionary:
	if OS.has_environment("FL_PROBE"):
		_twin_probe(root)
	var owners := {}
	var lods := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D and not (n as Node3D).visible:
			continue
		if n is CanvasItem and not (n as CanvasItem).visible:
			continue
		for c in n.get_children(true):
			stack.append(c)
		if not n is GeometryInstance3D:
			continue
		var g := n as GeometryInstance3D
		var mesh: Mesh = null
		var copies := 1
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm := (n as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			copies = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if mesh == null or copies <= 0:
			continue
		var tris := triangles(mesh) * copies
		var kind := cover(g, mesh, lods)
		var who := _owner_of(n)
		var row: Dictionary = owners.get(who, {})
		owners[who] = row
		var cell: Array = row.get(kind, [0, 0, 0])
		row[kind] = cell
		cell[0] += copies
		cell[1] += tris
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			cell[2] += tris
	return owners


static func triangles(mesh: Mesh) -> int:
	if not mesh is ArrayMesh:
		return mesh.get_faces().size() / 3
	var am := mesh as ArrayMesh
	var tris := 0
	for s in am.get_surface_count():
		var idx: int = am.surface_get_array_index_len(s)
		tris += (idx if idx > 0 else am.surface_get_array_len(s)) / 3
	return tris


## The script that made a node: the nearest one up its parents with a script
## of its own (a merged block of a building is the building's).
## FL_LOD_AUDIT_DETAIL=structure,decor breaks those owners down by node name.
static func _owner_of(n: Node) -> String:
	var at := n
	while at != null:
		var s: Script = at.get_script()
		if s != null and s.resource_path != "":
			var name := s.resource_path.get_file().get_basename()
			if name in OS.get_environment("FL_LOD_AUDIT_DETAIL").split(","):
				return "%s/%s" % [name, String(n.name).rstrip("0123456789").trim_prefix("@").get_slice("@", 0)]
			return name
		at = at.get_parent()
	return "(none)"


## How many nodes run a script every frame, by script: the CPU side of a model.
static func processing(root: Node) -> Dictionary:
	var out := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(true):
			stack.append(c)
		if n.get_script() == null or not (n.is_processing() or n.is_physics_processing()):
			continue
		var name: String = (n.get_script() as Script).resource_path.get_file().get_basename()
		out[name] = int(out.get(name, 0)) + 1
	return out


static func print_audit(root: Node) -> void:
	var owners := audit(root)
	var rows: Array = []
	var total := [0, 0, 0]
	var none := [0, 0, 0]
	for who: String in owners:
		var row: Dictionary = owners[who]
		var sum := [0, 0, 0]
		for kind: String in row:
			for i in 3:
				sum[i] += int(row[kind][i])
				total[i] += int(row[kind][i])
				if kind == "none":
					none[i] += int(row[kind][i])
		rows.append([sum[1], who, sum, row])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows:
		var parts := PackedStringArray()
		for kind: String in r[3]:
			var c: Array = r[3][kind]
			parts.append("%s %d/%dk/%dk" % [kind, c[0], c[1] / 1000, c[2] / 1000])
		print("LOD %-24s inst=%d tris=%dk shadow=%dk | %s" % [r[1], r[2][0], r[2][1] / 1000, r[2][2] / 1000, "  ".join(parts)])
	print("LOD AUDIT inst=%d tris=%dk shadow=%dk without_lod: inst=%d tris=%dk shadow=%dk" % [total[0], total[1] / 1000, total[2] / 1000, none[0], none[1] / 1000, none[2] / 1000])
	if root.get_viewport() != null:
		var vp := root.get_viewport().get_viewport_rid()
		var info := PackedStringArray()
		for type: Array in [["scene", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadow", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
			info.append("%s objects=%d primitives=%dk draws=%d" % [type[0],
				RenderingServer.viewport_get_render_info(vp, type[1], RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
				RenderingServer.viewport_get_render_info(vp, type[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
				RenderingServer.viewport_get_render_info(vp, type[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		print("LOD FRAME ", " | ".join(info))
	var procs := processing(root)
	var names: Array = procs.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return procs[a] > procs[b])
	var line := PackedStringArray()
	for nm: String in names.slice(0, 25):
		line.append("%s=%d" % [nm, procs[nm]])
	print("LOD PROCESSING ", " ".join(line))
