class_name TrenchClods
extends RefCounted
## The loose clods lying on a trench's spoil (TrenchNet): lumps the shovel
## threw up, thickest along the lip and down the slope behind it. They are for
## a man on the bank or in the cut: small enough that from any further off the
## bank's own surface does, so each patch of them is drawn from close by only.

const PATCH := 8.0  # a patch of ground whose clods are drawn together (m)
const SEEN := 20.0  # how far off its nearest edge a patch is seen from (m)
const PER_POINT := 22  # clods for each point of the bank's line (a quarter of a metre)
const SMALL := 0.008  # a clod's half width (m), from...
const BIG := 0.05  # ...to: mostly small ones
const TO := 0.74  # how far out over the heap they lie (its foot is grass)

static var _clod: ArrayMesh


## The clods of one length of bank added to `patches` (Vector2i -> Array of
## Transform3D): `rings` are the bank's lines from the lip to the foot and
## `across` how far out each is. Worked out from where they lie alone, so the
## same bank has the same clods each time it's made (and on any thread).
static func strew(patches: Dictionary, rings: Array[Array], across: Array[float]) -> void:
	var count := rings[0].size()
	for i in count - 1:
		var at: Vector3 = rings[0][i]
		var seed_at := hash(Vector2i(roundi(at.x * 100.0), roundi(at.z * 100.0)))
		# (heavier here than there, as the shovelfuls fell)
		var thick := 0.35 + 0.65 * (0.5 + 0.5 * sin(at.x * 2.3 + at.z * 1.1) * sin(at.z * 2.9 - at.x * 0.7))
		for n in roundi(PER_POINT * thick):
			var out := _part(seed_at, n * 5)
			out = out * out * TO if n % 2 == 0 else out * TO  # (half of them by the lip)
			var ring := 0
			while ring < across.size() - 2 and across[ring + 1] < out:
				ring += 1
			var over := (out - across[ring]) / (across[ring + 1] - across[ring])
			var along := _part(seed_at, n * 5 + 1)
			var near_side: Vector3 = (rings[ring][i] as Vector3).lerp(rings[ring][i + 1], along)
			var far_side: Vector3 = (rings[ring + 1][i] as Vector3).lerp(rings[ring + 1][i + 1], along)
			var p := near_side.lerp(far_side, over)
			var size := lerpf(SMALL, BIG, pow(_part(seed_at, n * 5 + 2), 7.0))
			# (the same side up, more or less: its light is worked out for that, below)
			var turn := Basis.from_euler(Vector3((_part(seed_at, n * 5 + 3) - 0.5) * 0.9, _part(seed_at, n * 5 + 4) * TAU, 0.0))
			p.y -= size * 0.1  # (sunk in, as it fell on loose earth)
			var patch := Vector2i(floori(p.x / PATCH), floori(p.z / PATCH))
			if not patches.has(patch):
				patches[patch] = []
			(patches[patch] as Array).append(Transform3D(turn.scaled_local(Vector3(size, size * 0.55, size * 0.86)), p))


## The patches put up as nodes, in the bank's own earth.
static func nodes(patches: Dictionary, earth: Material) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for patch: Vector2i in patches:
		var lying: Array = patches[patch]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = clod()
		mm.instance_count = lying.size()
		for i in lying.size():
			mm.set_instance_transform(i, lying[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = earth
		mmi.visibility_range_end = SEEN
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(mmi)
	return out


## A lump of earth a unit across its half: a ball knocked out of shape.
static func clod() -> ArrayMesh:
	if _clod != null:
		return _clod
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 9
	ball.rings = 4
	var arrays := ball.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in verts.size():
		var v := verts[i]
		verts[i] = v * (1.0 + 0.2 * sin(v.x * 3.1 + v.y * 4.7 + 0.6) + 0.16 * sin(v.z * 5.3 - v.x * 2.2))
		uvs[i] = Vector2(0.3, 0.5)  # (where on the heap the bank's shader takes it to lie: bare earth)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	# (lit mostly as the bank it lies on: crumbling earth passes light round, and
	# with hard sides of its own each one was a black hole in a sunlit bank)
	var lump := st.commit_to_arrays()
	var facing: PackedVector3Array = lump[Mesh.ARRAY_NORMAL]
	for i in facing.size():
		facing[i] = (facing[i] + Vector3.UP * 3.0).normalized()
	lump[Mesh.ARRAY_NORMAL] = facing
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lump)
	_clod = ModelLod.with_levels(made)
	return _clod


## A share (0..1) of its own for the `n`th thing asked of a place.
static func _part(seed_at: int, n: int) -> float:
	return float(hash(Vector2i(seed_at, n)) & 0xffff) / 65535.0
