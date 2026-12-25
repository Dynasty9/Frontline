class_name MeshArrays
extends RefCounted
## A mesh's triangles as arrays, for merging (Mats.merge_static) and joining:
## kept beside a mesh made in script (keep_arrays, commit), made from a unit
## shape for primitive meshes (stored_arrays), or as a last resort read back
## from the renderer (of), which waits for the render thread and is counted
## (FL_DEBUG_READBACK). Normals and colours kept as the renderer stores them
## (stored_normal, stored_color) come back without quantising.


## Has `mesh` (made in script from `arrays`, its one surface) remember them,
## so merging it never has to read it back from the renderer (see of()).
## `stored`: its normals and colours were made as the renderer stores them
## (stored_normal, stored_color), so they're given back as they are.
static func keep_arrays(mesh: ArrayMesh, arrays: Array, stored := false) -> void:
	mesh.set_meta(&"src", arrays)
	if stored:
		mesh.set_meta(&"stored", true)


## A one-surface triangle mesh made from `arrays`, keeping them (keep_arrays:
## `stored` as there), the way every model builder makes its own meshes.
static func kept_mesh(arrays: Array, stored := false) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	keep_arrays(mesh, arrays, stored)
	return mesh


## A surface's arrays (Mesh.ARRAY_MAX slots) holding `vs` and `ns` as its
## vertices and normals, every other channel left empty for the caller to
## fill: how each builder starts a mesh's arrays.
static func surface(vs: PackedVector3Array, ns: PackedVector3Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = ns
	return arrays


## The meshes of `pieces` ([mesh, Transform3D] each: one-surface triangle
## lists, unindexed, made in script) joined into one, as SurfaceTool's
## append_from and commit() join them, but from the arrays they keep
## (keep_arrays) rather than read back from the renderer. A read-back waits
## for the render thread: on a graphics card already behind (the MacBook) a
## few of them were a 75-120 ms frame each time a tractor came into view.
## A piece that kept none is read back as before.
static func joined(pieces: Array) -> ArrayMesh:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var with_uv := false
	for piece: Array in pieces:
		var mesh: Mesh = piece[0]
		if mesh.get_surface_count() == 0:
			continue
		var src: Array = mesh.get_meta(&"src") if mesh.has_meta(&"src") else _read_back(mesh)
		var xf: Transform3D = piece[1]
		var pv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var pn: Variant = src[Mesh.ARRAY_NORMAL]
		var pu: Variant = src[Mesh.ARRAY_TEX_UV]
		if src[Mesh.ARRAY_INDEX] != null:
			var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
			var flat := PackedVector3Array()
			var flat_n := PackedVector3Array()
			var flat_u := PackedVector2Array()
			for i in idx:
				flat.append(pv[i])
				if pn != null:
					flat_n.append((pn as PackedVector3Array)[i])
				if pu != null:
					flat_u.append((pu as PackedVector2Array)[i])
			pv = flat
			if pn != null:
				pn = flat_n
			if pu != null:
				pu = flat_u
		var from := vs.size()
		vs.append_array(xf * pv)
		if pn != null:
			for n in (pn as PackedVector3Array):
				ns.append(xf.basis * n)
		else:
			ns.resize(vs.size())
		if pu != null:
			if not with_uv:
				uvs.resize(from)
				with_uv = true
			uvs.append_array(pu as PackedVector2Array)
		elif with_uv:
			uvs.resize(vs.size())
	if vs.is_empty():
		return ArrayMesh.new()
	var arrays := surface(vs, ns)
	if with_uv:
		uvs.resize(vs.size())
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	return kept_mesh(arrays)


static func _read_back(mesh: Mesh) -> Array:
	readbacks += 1
	if _readback_debug:
		_note_readback(mesh, 0)
	return mesh.surface_get_arrays(0)


## What `st`.commit() makes, keeping its arrays (keep_arrays), so merging it
## into a model never reads it back from the renderer. (With no corners, what
## commit() gives.)
static func commit(st: SurfaceTool) -> ArrayMesh:
	var arrays := st.commit_to_arrays()
	if arrays.size() != Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX] == null or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return st.commit()
	return kept_mesh(arrays)


## A primitive mesh's arrays as the renderer gives them back, worked out
## here: PrimitiveMesh makes them on the CPU (get_mesh_arrays), and the
## renderer keeps normals and tangents octahedron-packed in 16 bits a channel,
## so they're packed and unpacked here the same way. Reading them back waited
## on the render thread: on the MacBook, a frame behind, up to a frame each
## time a new shape first went into a model.
static func stored_arrays(pm: PrimitiveMesh) -> Array:
	# (get_mesh_arrays is the renderer's copy, read back: it waits for the
	# render thread, up to a frame on the MacBook. A slice lets the main
	# thread go on meanwhile, as packing does: see apart)
	var made: Array = []
	if pm is CylinderMesh:
		made = cylinder_made(pm as CylinderMesh)
	elif pm is SphereMesh:
		made = sphere_made(pm as SphereMesh)
	elif pm is TorusMesh:
		made = torus_made(pm as TorusMesh)
	if not made.is_empty():
		return made
	var t0 := Time.get_ticks_usec()
	var arrays: Array = Mats.apart(pm.get_mesh_arrays)
	primitive_reads += 1
	if _readback_debug or SlicedBuild._debug_gaps:
		print("PRIMITIVE READ %.1f ms %s %s" % [(Time.get_ticks_usec() - t0) / 1000.0, pm.get_class(), _shape_of(pm)])
	if arrays.size() != Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX] == null:
		readbacks += 1
		return pm.surface_get_arrays(0)
	return as_stored(arrays)


## A primitive's arrays with their normals and tangents packed and unpacked
## as the renderer stores them (what reading them back gives).
static func as_stored(arrays: Array) -> Array:
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in ns.size():
			# (a primitive's normals come back rounded to the 16-bit step, not
			# truncated as an ArrayMesh's do: stored_normal)
			var e := ns[i].octahedron_encode() * 65535.0
			ns[i] = Vector3.octahedron_decode(Vector2(roundi(clampf(e.x, 0.0, 65535.0)) / 65535.0, roundi(clampf(e.y, 0.0, 65535.0)) / 65535.0))
		arrays[Mesh.ARRAY_NORMAL] = ns
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var ts: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in range(0, ts.size(), 4):
			var t := stored_tangent(Vector3(ts[i], ts[i + 1], ts[i + 2]), ts[i + 3])
			ts[i] = t.x
			ts[i + 1] = t.y
			ts[i + 2] = t.z
			ts[i + 3] = t.w
		arrays[Mesh.ARRAY_TANGENT] = ts
	return arrays


## A cylinder's (or cone's) arrays worked out here as the engine's
## CylinderMesh makes them, so they needn't be asked of the renderer: that
## waits for the graphics card, and on a Mac (which draws on the game's own
## thread) it was most of a 20-28 ms frame for each new shape a piece of
## street furniture used. Empty for what's not worked out here (a second
## UV set): that is still read back. Checked against
## the engine's own in tests/unit/primitive_arrays.gd.
static func cylinder_made(cm: CylinderMesh) -> Array:
	if cm == null or cm.add_uv2:
		return []
	var top := cm.top_radius
	var bottom := cm.bottom_radius
	var height := cm.height
	var segs := cm.radial_segments
	var rings := cm.rings
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var ts := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	var f := PackedFloat32Array([0.0])  # (sums rounded to single precision, as the engine's)
	var point := 0
	var thisrow := 0
	var prevrow := 0
	f[0] = (bottom - top) / height
	var side_y := f[0]
	for j in rings + 2:
		f[0] = float(j) / float(rings + 1)
		var v := f[0]
		f[0] = top + (bottom - top) * v
		var radius := f[0]
		f[0] = height * 0.5 - height * v
		var y := f[0]
		for i in segs + 1:
			f[0] = float(i) / float(segs)
			var u := f[0]
			var x := 0.0
			var z := 1.0
			if i != segs:
				f[0] = sin(u * TAU)
				x = f[0]
				f[0] = cos(u * TAU)
				z = f[0]
			vs.append(Vector3(x * radius, y, z * radius))
			ns.append(Vector3(x, side_y, z).normalized())
			ts.append_array([z, 0.0, -x, 1.0])
			uvs.append(Vector2(u, v * 0.5))
			point += 1
			if i > 0 and j > 0:
				ids.append_array([prevrow + i - 1, prevrow + i, thisrow + i - 1, prevrow + i, thisrow + i, thisrow + i - 1])
		prevrow = thisrow
		thisrow = point
	for cap: int in [1, -1]:
		var r := top if cap > 0 else bottom
		if not (cm.cap_top if cap > 0 else cm.cap_bottom) or r <= 0.0:
			continue
		var y := height * 0.5 * cap
		thisrow = point
		vs.append(Vector3(0.0, y, 0.0))
		ns.append(Vector3(0.0, cap, 0.0))
		ts.append_array([1.0, 0.0, 0.0, 1.0])
		uvs.append(Vector2(0.25, 0.75) if cap > 0 else Vector2(0.75, 0.75))
		point += 1
		for i in segs + 1:
			f[0] = float(i) / float(segs)
			var rr := f[0]
			var x := 0.0
			var z := 1.0
			if i != segs:
				f[0] = sin(rr * TAU)
				x = f[0]
				f[0] = cos(rr * TAU)
				z = f[0]
			vs.append(Vector3(x * r, y, z * r))
			ns.append(Vector3(0.0, cap, 0.0))
			ts.append_array([1.0, 0.0, 0.0, 1.0])
			if cap > 0:
				uvs.append(Vector2((x + 1.0) * 0.25, 0.5 + (z + 1.0) * 0.25))
			else:
				uvs.append(Vector2(0.5 + (x + 1.0) * 0.25, 1.0 - (z + 1.0) * 0.25))
			point += 1
			if i > 0:
				if cap > 0:
					ids.append_array([thisrow, point - 1, point - 2])
				else:
					ids.append_array([thisrow, point - 2, point - 1])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	return _packed(vs, ns, ts, uvs, ids, cm.flip_faces)


## A primitive's arrays as the engine stores them: turned inside out as
## PrimitiveMesh does it with `flip` (normals reversed, each triangle's
## first two corners swapped), its normals and tangents packed and unpacked
## as the renderer packs a mesh's (both truncated).
static func _packed(vs: PackedVector3Array, ns: PackedVector3Array, ts: PackedFloat32Array, uvs: PackedVector2Array, ids: PackedInt32Array, flip: bool) -> Array:
	if flip:
		for k in ns.size():
			ns[k] = -ns[k]
		for k in range(0, ids.size(), 3):
			var first := ids[k]
			ids[k] = ids[k + 1]
			ids[k + 1] = first
	for k in ns.size():
		ns[k] = stored_normal(ns[k])
	for k in range(0, ts.size(), 4):
		var e := Vector3(ts[k], ts[k + 1], ts[k + 2]).octahedron_encode()
		e.y = maxf(e.y, 1.0 / 32767.0) * 0.5 + 0.5
		if ts[k + 3] < 0.0:
			e.y = 1.0 - e.y
		e *= 65535.0
		var ex := int(clampf(e.x, 0.0, 65535.0))
		var ey := int(clampf(e.y, 0.0, 65535.0))
		var oy := ey / 65535.0 * 2.0 - 1.0
		var d := Vector3.octahedron_decode(Vector2(ex / 65535.0, absf(oy)))
		ts[k] = d.x
		ts[k + 1] = d.y
		ts[k + 2] = d.z
		ts[k + 3] = 1.0 if oy >= 0.0 else -1.0
	var out := surface(vs, ns)
	out[Mesh.ARRAY_TANGENT] = ts
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_INDEX] = ids
	return out


## A sphere's (or hemisphere's) arrays worked out here as the engine's
## SphereMesh makes them (see cylinder_made). Empty with a second UV set.
static func sphere_made(sm: SphereMesh) -> Array:
	if sm == null or sm.add_uv2:
		return []
	var radius := sm.radius
	var hemi := sm.is_hemisphere
	var f := PackedFloat32Array([0.0])
	f[0] = sm.height / radius
	f[0] = f[0] * (1.0 if hemi else 0.5)
	var scale := f[0]
	var segs := sm.radial_segments
	var rings := sm.rings
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var ts := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	var point := 0
	var thisrow := 0
	var prevrow := 0
	for j in rings + 2:
		f[0] = float(j) / float(rings + 1)
		var v := f[0]
		var w := 0.0
		var y := -1.0
		if j != rings + 1:
			f[0] = sin(PI * v)
			w = f[0]
			f[0] = cos(PI * v)
			y = f[0]
		for i in segs + 1:
			f[0] = float(i) / float(segs)
			var u := f[0]
			var x := 0.0
			var z := 1.0
			if i != segs:
				f[0] = sin(u * TAU)
				x = f[0]
				f[0] = cos(u * TAU)
				z = f[0]
			# (each product rounded to single precision, as the engine's)
			f[0] = x * w
			var xw := f[0]
			f[0] = z * w
			var zw := f[0]
			if hemi and y < 0.0:
				f[0] = x * radius
				f[0] = f[0] * w
				var px := f[0]
				f[0] = z * radius
				f[0] = f[0] * w
				vs.append(Vector3(px, 0.0, f[0]))
				ns.append(Vector3(0.0, -1.0, 0.0))
			else:
				f[0] = y * scale
				vs.append(Vector3(xw, f[0], zw) * radius)
				f[0] = xw * scale
				var nx := f[0]
				f[0] = zw * scale
				ns.append(Vector3(nx, y, f[0]).normalized())
			ts.append_array([z, 0.0, -x, 1.0])
			uvs.append(Vector2(u, v))
			point += 1
			if i > 0 and j > 0:
				ids.append_array([prevrow + i - 1, prevrow + i, thisrow + i - 1, prevrow + i, thisrow + i, thisrow + i - 1])
		prevrow = thisrow
		thisrow = point
	return _packed(vs, ns, ts, uvs, ids, sm.flip_faces)


## A ring's arrays worked out here as the engine's TorusMesh makes them (see
## cylinder_made). Empty with a second UV set, or equal radii (which the
## engine refuses).
static func torus_made(tm: TorusMesh) -> Array:
	if tm == null or tm.add_uv2 or tm.inner_radius == tm.outer_radius:
		return []
	var f := PackedFloat32Array([0.0])  # (each sum rounded to single precision, as the engine's)
	var min_r := minf(tm.inner_radius, tm.outer_radius)
	var max_r := maxf(tm.inner_radius, tm.outer_radius)
	f[0] = max_r - min_r
	f[0] = f[0] * 0.5
	var radius := f[0]
	f[0] = min_r + radius
	var mid := f[0]
	var rings := tm.rings
	var segs := tm.ring_segments
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var ts := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	for i in rings + 1:
		var prevrow := (i - 1) * (segs + 1)
		var thisrow := i * (segs + 1)
		f[0] = float(i) / float(rings)
		var inci := f[0]
		f[0] = inci * TAU
		var angi := f[0]
		var nix := 0.0
		var niy := -1.0
		if i != rings:
			f[0] = -sin(angi)
			nix = f[0]
			f[0] = -cos(angi)
			niy = f[0]
		for j in segs + 1:
			f[0] = float(j) / float(segs)
			var incj := f[0]
			f[0] = incj * TAU
			var angj := f[0]
			var njx := -1.0
			var njy := 0.0
			if j != segs:
				f[0] = -cos(angj)
				njx = f[0]
				f[0] = sin(angj)
				njy = f[0]
			f[0] = njx * radius
			f[0] = f[0] + mid
			var nkx := f[0]
			f[0] = njy * radius
			var nky := f[0]
			f[0] = nix * nkx
			var px := f[0]
			f[0] = niy * nkx
			vs.append(Vector3(px, nky, f[0]))
			f[0] = nix * njx
			var qx := f[0]
			f[0] = niy * njx
			ns.append(Vector3(qx, njy, f[0]))
			ts.append_array([niy, 0.0, -nix, 1.0])
			uvs.append(Vector2(inci, incj))
			if i > 0 and j > 0:
				ids.append_array([thisrow + j - 1, prevrow + j, prevrow + j - 1, thisrow + j - 1, thisrow + j, prevrow + j])
	return _packed(vs, ns, ts, uvs, ids, tm.flip_faces)


## A primitive's tangent (and its sign) as the renderer stores it and gives
## it back: as Vector3.octahedron_tangent_encode packs it, 16 bits a
## channel (the first rounded, the second, which carries the sign, truncated:
## that's what reads back, checked against every primitive's in
## tests/unit/primitive_arrays.gd).
static func stored_tangent(t: Vector3, sign_w: float) -> Vector4:
	var e := t.octahedron_encode()
	e.y = maxf(e.y, 1.0 / 32767.0) * 0.5 + 0.5
	if sign_w < 0.0:
		e.y = 1.0 - e.y
	e *= 65535.0
	var ex := 0 if is_nan(e.x) else roundi(clampf(e.x, 0.0, 65535.0))
	var ey := 0 if is_nan(e.y) else int(clampf(e.y, 0.0, 65535.0))
	var oy := ey / 65535.0 * 2.0 - 1.0
	var d := Vector3.octahedron_decode(Vector2(ex / 65535.0, absf(oy)))
	return Vector4(d.x, d.y, d.z, 1.0 if oy >= 0.0 else -1.0)


## A plain box's arrays as the renderer gives them back: the unit box's,
## read back once, its corners scaled. Plain boxes come in thousands of sizes
## (BuildingKit.plain), each read back from the graphics card when merged,
## half a millisecond apiece with the frame waiting on it: five seconds of
## laying out a battlefield.
static var _unit_box: Array = []


static func _box_arrays(size: Vector3) -> Array:
	if _unit_box.is_empty():
		var unit := BoxMesh.new()
		_unit_box = stored_arrays(unit)
	var out := _unit_box.duplicate()
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(size), Vector3.ZERO) * (_unit_box[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


## A straight cylinder's arrays as the renderer gives them back: the unit
## cylinder's with as many sides, rings and caps, read back once, its corners
## scaled. A cylinder's corners are its sides' sines and cosines times its
## radius, at plus and minus half its height (and nought, with a ring), and
## its normals point straight out whatever its size, so they come out the
## same to the bit; a battlefield's posts, pipes, barrels and wheels were a
## thousand readbacks, half a millisecond each.
static var _unit_cylinders := {}


static func _cylinder_arrays(cm: CylinderMesh) -> Array:
	var key := "%d|%d|%d%d%d%d|%s" % [cm.radial_segments, cm.rings, int(cm.cap_top), int(cm.cap_bottom), int(cm.flip_faces), int(cm.add_uv2), str(cm.uv2_padding)]
	var unit: Array = _unit_cylinders.get(key, [])
	if unit.is_empty():
		var u := CylinderMesh.new()
		u.top_radius = 1.0
		u.bottom_radius = 1.0
		u.height = 1.0
		u.radial_segments = cm.radial_segments
		u.rings = cm.rings
		u.cap_top = cm.cap_top
		u.cap_bottom = cm.cap_bottom
		u.flip_faces = cm.flip_faces
		u.add_uv2 = cm.add_uv2
		u.uv2_padding = cm.uv2_padding
		unit = stored_arrays(u)
		_unit_cylinders[key] = unit
	var out := unit.duplicate()
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(Vector3(cm.top_radius, cm.height, cm.top_radius)), Vector3.ZERO) * (unit[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


## A prism's arrays as the renderer gives them back: the unit prism's with
## the same slope and subdivisions, read back once, its corners scaled, and
## its two sloping sides' normals (which lean with its proportions) worked out
## as the renderer stores them. Gables, roof ends and picket tips come in
## hundreds of sizes; each was a readback, a wait on the renderer, while a
## town's decor was built during a battle.
static var _unit_prisms := {}


static func _prism_arrays(pm: PrismMesh) -> Array:
	var key := "%s|%d|%d|%d" % [str(pm.left_to_right), pm.subdivide_width, pm.subdivide_height, pm.subdivide_depth]
	var unit: Array = _unit_prisms.get(key, [])
	if unit.is_empty():
		var u := PrismMesh.new()
		u.size = Vector3.ONE
		u.left_to_right = pm.left_to_right
		u.subdivide_width = pm.subdivide_width
		u.subdivide_height = pm.subdivide_height
		u.subdivide_depth = pm.subdivide_depth
		unit = stored_arrays(u)
		_unit_prisms[key] = unit
	var size := pm.size
	var out := unit.duplicate()
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(size), Vector3.ZERO) * (unit[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	# the sloping sides come after the front and back, a right and a left
	# corner in turn (PrimitiveMesh's PrismMesh::_create_mesh_array)
	var normals: PackedVector3Array = (unit[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var rows := pm.subdivide_height + 2
	var first := rows * (pm.subdivide_width + 2) * 2
	var right := stored_normal(Vector3(size.y, size.x * (1.0 - pm.left_to_right), 0.0).normalized())
	var left := stored_normal(Vector3(-size.y, size.x * pm.left_to_right, 0.0).normalized())
	for k: int in rows * (pm.subdivide_depth + 2):
		normals[first + k * 2] = right
		normals[first + k * 2 + 1] = left
	out[Mesh.ARRAY_NORMAL] = normals
	return out


## A round sphere's arrays as the renderer gives them back: the unit
## sphere's with as many segments and rings, read back once, its corners
## scaled (its normals point straight out whatever its size). Bolts, lamps and
## knobs on vehicles came in dozens of sizes, each a readback, a wait on the
## render thread, as a model was built.
static var _unit_spheres := {}


static func _sphere_arrays(sm: SphereMesh) -> Array:
	var key := "%d|%d|%d%d|%s" % [sm.radial_segments, sm.rings, int(sm.flip_faces), int(sm.add_uv2), str(sm.uv2_padding)]
	var unit: Array = _unit_spheres.get(key, [])
	if unit.is_empty():
		var u := SphereMesh.new()
		u.radius = 1.0
		u.height = 2.0
		u.radial_segments = sm.radial_segments
		u.rings = sm.rings
		u.flip_faces = sm.flip_faces
		u.add_uv2 = sm.add_uv2
		u.uv2_padding = sm.uv2_padding
		unit = stored_arrays(u)
		_unit_spheres[key] = unit
	var out := unit.duplicate()
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(Vector3.ONE * sm.radius), Vector3.ZERO) * (unit[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


## A torus's arrays as the renderer gives them back: its normals, UVs,
## tangents and triangles are the unit torus's with as many rings and
## segments (they don't hang on its radii), read back once; its corners are
## worked out as TorusMesh does it, each its normal times the tube's radius
## plus the ring's direction times the tube's distance from the centre.
static var _unit_tori := {}


static func _torus_arrays(tm: TorusMesh) -> Array:
	var key := "%d|%d|%d%d|%s" % [tm.rings, tm.ring_segments, int(tm.flip_faces), int(tm.add_uv2), str(tm.uv2_padding)]
	var unit: Array = _unit_tori.get(key, [])
	if unit.is_empty():
		var u := TorusMesh.new()
		u.inner_radius = 1.0
		u.outer_radius = 2.0
		u.rings = tm.rings
		u.ring_segments = tm.ring_segments
		u.flip_faces = tm.flip_faces
		u.add_uv2 = tm.add_uv2
		u.uv2_padding = tm.uv2_padding
		unit = stored_arrays(u)
		_unit_tori[key] = unit
	var lo := minf(tm.inner_radius, tm.outer_radius)
	var tube := (maxf(tm.inner_radius, tm.outer_radius) - lo) * 0.5
	var verts := PackedVector3Array()
	for i in tm.rings + 1:
		var ang := float(i) / tm.rings * TAU
		var ni := Vector2(0.0, -1.0) if i == tm.rings else Vector2(-sin(ang), -cos(ang))
		for j in tm.ring_segments + 1:
			var angj := float(j) / tm.ring_segments * TAU
			var nj := Vector2(-1.0, 0.0) if j == tm.ring_segments else Vector2(-cos(angj), sin(angj))
			var k := nj * tube + Vector2(lo + tube, 0.0)
			verts.append(Vector3(ni.x * k.x, k.y, ni.y * k.x))
	var out := unit.duplicate()
	out[Mesh.ARRAY_VERTEX] = verts
	return out


## A tapered cylinder's arrays as the renderer gives them back. Its tangents,
## UVs and triangles are the unit cylinder's with as many sides, rings and
## caps (they don't hang on its size); its corners and normals are worked out
## as CylinderMesh does it, in single precision, the normals packed as the
## renderer packs them (stored_normal): legs, trunks, funnels and lamp posts
## were each read back from the graphics card.
static func _tapered_arrays(cm: CylinderMesh) -> Array:
	var out := _cylinder_arrays(cm).duplicate()
	var top := cm.top_radius
	var bottom := cm.bottom_radius
	var h := cm.height
	var segs := cm.radial_segments
	var rings := cm.rings
	var flip := -1.0 if cm.flip_faces else 1.0
	var f := PackedFloat32Array([0.0])  # (each sum rounded to single precision, as the engine's)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	f[0] = bottom - top
	var spread := f[0]
	f[0] = spread / h
	var side_y := f[0]
	var xs := PackedFloat32Array()
	var zs := PackedFloat32Array()
	for i in segs + 1:
		if i == segs:
			xs.append(0.0)  # (the seam closes exactly)
			zs.append(1.0)
			continue
		f[0] = float(i) / float(segs)
		var u := f[0]
		f[0] = sin(u * TAU)
		xs.append(f[0])
		f[0] = cos(u * TAU)
		zs.append(f[0])
	for j in rings + 2:
		f[0] = float(j) / float(rings + 1)
		var v := f[0]
		f[0] = spread * v
		f[0] = top + f[0]
		var radius := f[0]
		f[0] = h * v
		var y := f[0]
		f[0] = h * 0.5 - y
		y = f[0]
		for i in segs + 1:
			verts.append(Vector3(xs[i] * radius, y, zs[i] * radius))
			norms.append(stored_normal(Vector3(xs[i], side_y, zs[i]).normalized() * flip))
	for cap: Array in [[cm.cap_top, top, 0.5, 1.0], [cm.cap_bottom, bottom, -0.5, -1.0]]:
		if not cap[0]:
			continue
		f[0] = h * float(cap[2])
		var y := f[0]
		var n := stored_normal(Vector3(0.0, float(cap[3]), 0.0) * flip)
		var r: float = cap[1]
		verts.append(Vector3(0.0, y, 0.0))
		norms.append(n)
		for i in segs + 1:
			verts.append(Vector3(xs[i] * r, y, zs[i] * r))
			norms.append(n)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	return out


## FL_DEBUG_READBACK: every mesh merging still reads back from the renderer,
## counted by what it is and printed every few seconds (the slowest part of
## building a piece during a battle, in Tracy).
static var _readback_debug := OS.has_environment("FL_DEBUG_READBACK")
static var _readbacks := {}
static var readbacks := 0  # every read-back so far (PerfProbe's --hitch-log summary)
## A primitive's arrays asked of the renderer (stored_arrays): a wait for it
## too, once per shape (each shape's are kept after), not in readbacks.
static var primitive_reads := 0
static var _readback_t := 0


static func _note_readback(mesh: Mesh, si: int) -> void:
	var what := mesh.get_class()
	if mesh is PrimitiveMesh:
		what += " " + str(mesh.get_property_list().filter(func(p: Dictionary) -> bool:
			return p.usage & PROPERTY_USAGE_STORAGE and p.name in ["size", "subdivide_width", "subdivide_depth", "subdivide_height", "is_hemisphere", "rings", "radial_segments", "add_uv2", "left_to_right"]).map(func(p: Dictionary) -> String:
			return "%s=%s" % [p.name, mesh.get(p.name)]))
	elif mesh.resource_path != "":
		what += " " + mesh.resource_path
	else:
		# (a mesh made in script without its arrays kept: who merged it)
		var shown := 0
		for f: Dictionary in get_stack().slice(2, 9):
			if not String(f.source).ends_with("mats.gd") and shown < 3:
				what += " from %s:%d %s" % [String(f.source).get_file(), f.line, f.function]
				shown += 1
		what += " (%d corners, metas %s)" % [mesh.surface_get_array_len(si), str(mesh.get_meta_list())]
	what += " surface %d" % si
	_readbacks[what] = int(_readbacks.get(what, 0)) + 1
	var now := Time.get_ticks_msec()
	if now - _readback_t > 5000:
		_readback_t = now
		var top := _readbacks.keys()
		top.sort_custom(func(a: String, b: String) -> bool: return _readbacks[a] > _readbacks[b])
		print("READBACKS %d kinds: %s" % [top.size(), ", ".join(top.slice(0, 12).map(func(k: String) -> String: return "%s x%d" % [k, _readbacks[k]]))])


## A surface's arrays as the renderer gives them back. Reading a mesh back
## from the graphics card waits on it, a millisecond or two each time, and a
## battlefield's models merged thousands (every box of a new size, every
## vehicle hull): with a window that was most of what building them cost. A
## mesh made in script keeps the arrays it was made from (keep_arrays); the
## renderer holds normals and colours packed (normals as two 16-bit octahedral
## coordinates, colours a byte a channel), so they're packed and unpacked here
## the way it does it, to come out exactly as it would give them back.
static func of(mesh: Mesh, si: int) -> Array:
	if si == 0:
		var made := _made_here(mesh)
		if not made.is_empty():
			return made
	if si == 0 and mesh is PrimitiveMesh and not mesh.has_meta(&"src"):
		return stored_arrays(mesh as PrimitiveMesh)
	if si != 0 or not mesh.has_meta(&"src"):
		readbacks += 1
		if _readback_debug:
			_note_readback(mesh, si)
		return mesh.surface_get_arrays(si)
	var src: Array = mesh.get_meta(&"src")
	var out := src.duplicate()
	if mesh.has_meta(&"stored"):
		mesh.remove_meta(&"src")  # (flattened once, and kept: see _flat)
		mesh.remove_meta(&"stored")
		return out  # (its normals and colours made as the renderer keeps them: see keep_arrays)
	if src[Mesh.ARRAY_NORMAL] != null:
		out[Mesh.ARRAY_NORMAL] = _stored_normals(src[Mesh.ARRAY_NORMAL])
	if src[Mesh.ARRAY_COLOR] != null:
		out[Mesh.ARRAY_COLOR] = _stored_colors(src[Mesh.ARRAY_COLOR])
	# (flattened once, and kept: see _flat; let go of only now, as the main
	# thread may merge the same part while a slice hands back above)
	mesh.remove_meta(&"src")
	return out


## A primitive's arrays worked out here, without asking the renderer: the
## shapes this knows how to make, as the engine makes them. Empty for any
## other.
static func _made_here(mesh: Mesh) -> Array:
	if mesh is BoxMesh:
		var bm := mesh as BoxMesh
		if bm.subdivide_width == 0 and bm.subdivide_height == 0 and bm.subdivide_depth == 0:
			return _box_arrays(bm.size)
	if mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		if cm.top_radius == cm.bottom_radius and cm.top_radius > 0.0 and cm.height > 0.0 and cm.rings <= 1 and not cm.add_uv2:
			return _cylinder_arrays(cm)
		if cm.top_radius > 0.0 and cm.bottom_radius > 0.0 and cm.height > 0.0 and not cm.add_uv2:
			return _tapered_arrays(cm)
	if mesh is SphereMesh:
		var sm := mesh as SphereMesh
		if not sm.is_hemisphere and sm.radius > 0.0 and is_equal_approx(sm.height, sm.radius * 2.0):
			return _sphere_arrays(sm)
	if mesh is PrismMesh:
		var prism := mesh as PrismMesh
		if prism.size.x > 0.0 and prism.size.y > 0.0 and prism.size.z > 0.0 and not prism.add_uv2:
			return _prism_arrays(prism)
	if mesh is TorusMesh:
		var tm := mesh as TorusMesh
		if tm.inner_radius != tm.outer_radius:
			return _torus_arrays(tm)
	return []


## Normals packed and unpacked as the renderer keeps them (stored_normal).
static func _stored_normals(sn: PackedVector3Array) -> PackedVector3Array:
	var pn := PackedVector3Array()
	pn.resize(sn.size())
	# (a face's corners share its normal and a part's its colour: each is
	# worked out again only when it changes)
	var last_n := Vector3.INF
	var stored_n := Vector3.ZERO
	for i in sn.size():
		var sv := sn[i]
		if sv != last_n:
			last_n = sv
			stored_n = stored_normal(sv)
		pn[i] = stored_n
		if i & 2047 == 2047:
			Mats.breathe()  # (a big part first merged in a slice: SlicedBuild)
	return pn


## Vertex colours as the renderer keeps them (stored_color).
static func _stored_colors(sc: PackedColorArray) -> PackedColorArray:
	var pc := PackedColorArray()
	pc.resize(sc.size())
	var last_c := Color(INF, INF, INF, INF)
	var stored_c := Color()
	for i in sc.size():
		var c := sc[i]
		if c != last_c:
			last_c = c
			stored_c = stored_color(c)
		pc[i] = stored_c
		if i & 2047 == 2047:
			Mats.breathe()
	return pc


## A normal as the renderer stores it and gives it back: scaled in single
## precision, as the renderer does, and truncated to 16 bits, which makes
## nothing of the not-a-number a zero normal gives.
static func stored_normal(n: Vector3) -> Vector3:
	var e := n.octahedron_encode() * 65535.0
	var ex := 0 if is_nan(e.x) else int(clampf(e.x, 0.0, 65535.0))
	var ey := 0 if is_nan(e.y) else int(clampf(e.y, 0.0, 65535.0))
	return Vector3.octahedron_decode(Vector2(ex / 65535.0, ey / 65535.0))


## A vertex colour as the renderer stores it and gives it back (see _byte).
static func stored_color(c: Color) -> Color:
	return Color(_byte(c.r) / 255.0, _byte(c.g) / 255.0, _byte(c.b) / 255.0, _byte(c.a) / 255.0)


## A colour channel as the renderer stores it: a byte, truncated.
static func _byte(v: float) -> int:
	return 0 if is_nan(v) else int(clampf(v * 255.0, 0.0, 255.0))


## (FL_DEBUG_READBACK) A primitive's shape, as its stored properties say it.
static func _shape_of(pm: PrimitiveMesh) -> String:
	var out: Array[String] = []
	for p: Dictionary in pm.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and p.name in ["size", "top_radius", "bottom_radius", "height", "radius", "inner_radius", "outer_radius", "radial_segments", "rings", "ring_segments", "cap_top", "cap_bottom", "is_hemisphere", "left_to_right", "add_uv2"]:
			out.append("%s=%s" % [p.name, pm.get(p.name)])
	return " ".join(out)
