class_name DistantMeshes
extends RefCounted
## The coarse stand-ins a model is drawn as from far off: its parts welded into
## one mesh with levels of detail of its own, in one material that carries
## their colours (a vehicle from 100 m out, a soldier's pose, a cab), and the
## cross-fade between it and the detailed model. Each mesh is made once and
## shared by every model of the same parts (_bake_groups); a model built over
## several frames has its mesh made on a worker meanwhile (bake_groups_later).
## Mats gathers the parts (Mats.collect).


static var _distant_material: ShaderMaterial


## Snapshot an articulated model without changing its joints or meshes.
static func bake_mesh(root: Node3D) -> ArrayMesh:
	var groups := {}
	var unused := []
	Mats.collect(root, Transform3D.IDENTITY, groups, unused, [], true, true, true)
	return _bake_groups(groups)


## How far a detailed model and its distant stand-in cross-fade, dithered,
## instead of one popping into the other (Godot's visibility range fade; the
## dissolve LOD transition games use to hide the switch).
const LOD_FADE := 8.0


## Moving vehicle parts keep their pivots, but distant paint needs one surface.
static func add_distance_lod(root: Node3D, distance: float, keep: Array = []) -> void:
	var lod := distance_lod_parts(root, keep)
	if not lod.is_empty():
		attach_distance_lod(root, distance, lod[1], _bake_groups(lod[0]))


## What add_distance_lod makes the distant mesh of: [groups, the meshes it
## stands in for], or [] for nothing. (In two halves for a model made over
## several frames, its distant mesh worked out on a worker meanwhile.)
static func distance_lod_parts(root: Node3D, keep: Array = []) -> Array:
	var groups := {}
	var originals := []
	Mats.collect(root, Transform3D.IDENTITY, groups, originals, keep, false, true, true, true)
	if groups.is_empty():
		return []
	# (how high the holder sits on its model, for the mud: see _distant_dirt)
	var lift := Mats.lift_of(root)
	for group: Dictionary in groups.values():
		group["lift"] = lift
	return [groups, originals]


## The distant mesh under root, from `distance` out, where the originals end.
static func attach_distance_lod(root: Node3D, distance: float, originals: Array, mesh: ArrayMesh) -> void:
	var coarse := MeshInstance3D.new()
	coarse.mesh = mesh
	coarse.visibility_range_begin = distance
	coarse.visibility_range_begin_margin = LOD_FADE
	coarse.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	coarse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var casts := false
	for original: MeshInstance3D in originals:
		original.visibility_range_end = distance
		original.visibility_range_end_margin = LOD_FADE
		original.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if ShadowProxies.shadow_of(original) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casts = true
	root.add_child(coarse)
	if casts:
		# Its shadow from the same mesh, shadows only, stepping down its levels
		# of detail sooner (as a shadow proxy does): cast by the distant mesh
		# itself, a vehicle 100 to 600 m off drew its finest level, some ten
		# thousand triangles, into each cascade, when a few hundred cast the
		# same shadow. Most vehicles in a battle are that far off.
		var shade := ShadowProxies.shadow_proxy_of(mesh)
		shade.name = &"DistantShadow"
		shade.lod_bias = ShadowProxies.DISTANT_SHADOW_LOD_BIAS
		shade.visibility_range_begin = distance
		shade.visibility_range_begin_margin = LOD_FADE
		root.add_child(shade)


## Distant meshes already made, by what went into them (see _bake_groups).
static var _baked := {}
const BAKED_KEEP := 1024


## One coarse mesh of the groups (a vehicle part, a soldier's pose, seen from
## far off), with its own levels of detail. Working those out (welding the
## vertices, simplifying them three times over) took most of the time a
## vehicle's model took to build, 150 ms for a car and more than half a second
## for a tank, and every tank of a kind is built of the same parts: so each
## mesh is made once, and a part with the same triangles, colours and paint
## shares it.
static func _bake_groups(groups: Dictionary, unit_normals := false) -> ArrayMesh:
	var key := _bake_key(groups)
	var known: ArrayMesh = _baked.get(key)
	if known != null:
		return known
	var importer := ImporterMesh.new()
	_make_distant(_distant_arrays(groups), importer, distant_material(), unit_normals)
	return _keep_baked(key, importer)


## The same, started on a worker thread: welding and simplifying a car took
## 25-65 ms in one call, too long for a frame. Poll bake_done(job), then
## bake_result(job), both on the main thread. `unit_normals`: the groups'
## normals were kept as they were merged (keep_flat), still scaled by their
## parts, where read back from the renderer they'd be unit length; the worker
## makes them so, as the simplifier weighs them by angle.
static func bake_groups_later(groups: Dictionary, unit_normals := false) -> Dictionary:
	var key := _bake_key(groups)
	var known: ArrayMesh = _baked.get(key)
	if known != null:
		return {"key": key, "mesh": known}
	var importer := ImporterMesh.new()
	var parts := _distant_parts(groups)
	if OS.has_feature("web"):
		_make_distant(_assemble(parts), importer, distant_material(), unit_normals)  # (no threads in a browser)
		return {"key": key, "mesh": _keep_baked(key, importer)}
	# (the task touches nothing but its own parts and importer: see AGENTS.md on workers)
	# (its mesh made here and only filled on the worker, as MeshJob's)
	return {"key": key, "importer": importer, "task": ViewJobs.add(_make_distant_mesh.bind(parts, importer, distant_material(), unit_normals, ArrayMesh.new()), "distant mesh")}


## The parts put together, _make_distant, and its mesh made there too (the
## importer keeps it, so bake_result only picks it up): made on the main
## thread, a tank's was 4-6 ms.
static func _make_distant_mesh(parts: DistantParts, importer: ImporterMesh, material: ShaderMaterial, unit_normals: bool, into: ArrayMesh) -> void:
	_make_distant(_assemble(parts), importer, material, unit_normals)
	importer.get_mesh(into)


static func bake_done(job: Dictionary) -> bool:
	return job.has("mesh") or ViewJobs.is_done(int(job.task))


static func bake_result(job: Dictionary) -> ArrayMesh:
	if not job.has("mesh"):
		ViewJobs.finish(int(job.task))
		job["mesh"] = _keep_baked(job.key, job.importer)
	return job.mesh


static func _bake_key(groups: Dictionary) -> PackedInt64Array:
	var key := PackedInt64Array()
	for group: Dictionary in groups.values():
		key.append((group.mat as ShaderMaterial).get_instance_id())
		key.append(hash((group.v as PackedVector3Array).to_byte_array()))
		key.append(hash((group.n as PackedVector3Array).to_byte_array()))
		key.append(hash((group.c as PackedColorArray).to_byte_array()))
		key.append((group.v as PackedVector3Array).size())
		Mats.breathe()
	return key


static func _keep_baked(key: PackedInt64Array, importer: ImporterMesh) -> ArrayMesh:
	var made := importer.get_mesh()
	if _baked.size() >= BAKED_KEEP:
		_baked.clear()  # (a long battle's worth of kinds and paints: start again)
	_baked[key] = made
	return made


## The groups as one surface, each in its material's own colour.
static func _distant_arrays(groups: Dictionary) -> Array:
	return _assemble(_distant_parts(groups))


## What each group gives the surface, read on the main thread: its vertices,
## normals and tints, and the paint they're multiplied by and the dirt added
## (read from its material). Putting them together (_assemble) is a pass over
## every vertex in script, 2 to 3 ms for a man's pose, so bake_groups_later
## leaves that to its worker.
static func _distant_parts(groups: Dictionary) -> DistantParts:
	var parts := DistantParts.new()
	for group: Dictionary in groups.values():
		var material: ShaderMaterial = group.mat
		var base: Color = material.get_shader_parameter("col_a")
		if int(material.get_shader_parameter("pattern")) == MaterialPresets.CAMO:
			base = base.lerp(material.get_shader_parameter("col_b"), 0.35)
			# the old two-colour camo never sets a style: unset reads back null
			var style: Variant = material.get_shader_parameter("camo_style")
			if style != null and int(style) > 0:
				base = material.get_shader_parameter("camo_mean")
		if not Mats.per_material:
			base = base.srgb_to_linear()
		var scale := Mats.VC_K
		if Mats.uses_vcolor(material):
			scale = float(material.get_shader_parameter("vcolor_k"))
		# (a vehicle part's mud and dust: the paint shows through by `keep`,
		# under what the dirt adds)
		var dirt := _distant_dirt(group, material)
		parts.vertices.append(group.v)
		parts.normals.append(group.n)
		parts.tints.append(group.c)
		parts.base.append(base)
		parts.keep.append(scale * float(dirt[0]))
		parts.add.append(dirt[1])
		Mats.breathe()
	return parts


## The parts as one surface's arrays. Typed values only, as it runs on workers
## side by side (AGENTS.md, worker threads).
static func _assemble(parts: DistantParts) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for g: int in parts.vertices.size():
		vertices.append_array(parts.vertices[g])
		normals.append_array(parts.normals[g])
		var base: Color = parts.base[g]
		var keep: float = parts.keep[g]
		var add: Color = parts.add[g]
		var at := colors.size()
		var tints: PackedColorArray = parts.tints[g]
		colors.resize(at + tints.size())
		for i: int in tints.size():
			var tint := tints[i]
			colors[at + i] = Color(base.r * tint.r * keep + add.r, base.g * tint.g * keep + add.g, base.b * tint.b * keep + add.b, 1.0)
			if i & 2047 == 2047:
				Mats.breathe()
		Mats.breathe()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	return arrays


## A distant mesh's groups as read on the main thread (_distant_parts), one
## entry per group in each array.
class DistantParts:
	var vertices: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var base := PackedColorArray()
	var keep := PackedFloat64Array()
	var add := PackedColorArray()


## A vehicle part's mud and dust (see the surface shader's surface_mud) in its
## distant mesh's flat colours: how much of the part lies in the mud and the
## dust above it, from a sample of its vertices, spread over the whole part, so
## a muddy wheel or a dusty hull doesn't come clean as it crosses into the
## distance. [how much of the paint still shows, the colour the dirt adds].
static func _distant_dirt(group: Dictionary, material: ShaderMaterial) -> Array:
	if material.get_shader_parameter("vehicle_surface") != true:
		return [1.0, Color(0, 0, 0)]
	var grime := float(material.get_shader_parameter("grime"))
	var line := float(material.get_shader_parameter("surface_mud"))
	if grime <= 0.0 or line <= 0.0:
		return [1.0, Color(0, 0, 0)]
	var splash := float(material.get_shader_parameter("surface_splash"))
	var lift: float = group.get("lift", 0.0)
	var wheel := lift > 0.0 and lift < 1.0
	var v: PackedVector3Array = group.v
	var step := maxi(1, v.size() / 48)
	var dust := 0.0
	var mud := 0.0
	var n := 0
	for i in range(0, v.size(), step):
		var p := v[i]
		var above: float = lift - Vector2(p.y, p.z).length() if wheel else p.y + lift
		var depth := 1.0 - above / line
		dust += smoothstep(-0.8, 0.2, depth)
		mud += smoothstep(0.35 * splash, 0.35 * splash + lerpf(0.06, 0.4, splash), depth)
		n += 1
	# (the shader's amounts, its noise and the faces' tilt taken at their means)
	dust *= grime * 0.45 * 0.82 / n
	mud *= grime * 0.85 * 0.7 / n
	var dust_col: Color = material.get_shader_parameter("surface_dust_col")
	var mud_col: Color = material.get_shader_parameter("surface_mud_col")
	if not Mats.per_material:
		dust_col = dust_col.srgb_to_linear()
		mud_col = mud_col.srgb_to_linear()
	return [(1.0 - dust) * (1.0 - mud), dust_col * (dust * (1.0 - mud)) + mud_col * mud]


## What distant meshes are drawn with. At this distance cloth weave and metal
## wear are subpixel: the uniform, skin, equipment and vehicle paint colours
## keep to one surface.
static var _distant_man := {}  # team -> its men's material


## The distant material for the men's baked poses (SoldierViewBatch), lifted
## and keyed from afar as their own models are (MAN_LIFT_GLSL).
static func distant_man_material(team := -1) -> ShaderMaterial:
	var m: ShaderMaterial = _distant_man.get(team)
	if m == null:
		m = distant_material().duplicate() as ShaderMaterial
		m.set_shader_parameter("man_lift", maxf(Mats.man_lift, 0.001))
		m.set_shader_parameter("man_key", Mats.man_key(team))
		_distant_man[team] = m
	return m


static func distant_material() -> ShaderMaterial:
	if _distant_material == null:
		_distant_material = ShaderMaterial.new()
		_distant_material.shader = CloudShadow.make(Mats.with_man_lift(Mats.DISTANT_SHADER, false))
	return _distant_material


## The surface welded and simplified onto `importer`. Hundreds of instances
## share the mesh, so identical vertex attributes are welded once and the GPU
## reuses transformed vertices without changing the pose. (Welded from the
## arrays themselves: a mesh read back from the graphics card waits on it.)
## Run on a worker by bake_groups_later: method calls only, on its own objects.
static func _make_distant(arrays: Array, importer: ImporterMesh, material: ShaderMaterial, unit_normals := false) -> void:
	if unit_normals:
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in normals.size():
			normals[i] = normals[i].normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.index()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, material)
	importer.generate_lods(25.0, 60.0, [])
