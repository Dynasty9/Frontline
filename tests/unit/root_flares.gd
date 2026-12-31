extends UnitTest
## The stumps and root flares on a woodland floor cast their shadows through
## lighter versions of the scan they're drawn with (Woodland.stump_shadow,
## flare_shadow), which must throw the same shadow it would, holes and all.

const CELL := 0.02  # (m) of the ground the shadows are laid out on
const SIDE := 300  # cells


## The ground a mesh placed by `basis` shades with the sun coming from `sun`.
func _shade(mesh: Mesh, basis: Basis, sun: Vector3) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SIDE * SIDE)
	var faces := mesh.get_faces()
	for t in range(0, faces.size(), 3):
		var flat := PackedVector2Array()
		for corner in 3:
			var p: Vector3 = basis * faces[t + corner]
			p -= sun * (p.y / sun.y)
			flat.append(Vector2(p.x, p.z) / CELL + Vector2.ONE * SIDE * 0.5)
		var low := flat[0].min(flat[1]).min(flat[2]).floor()
		var high := flat[0].max(flat[1]).max(flat[2]).ceil()
		for x in range(int(low.x), int(high.x)):
			for z in range(int(low.y), int(high.y)):
				if out[z * SIDE + x] == 0 and Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, z + 0.5), flat[0], flat[1], flat[2]):
					out[z * SIDE + x] = 1
	return out


## The cells of `a` with nothing of `b` in them or right beside them: a hole or
## a piece of one that the other hasn't, not an edge a cell to one side.
func _alone(a: PackedByteArray, b: PackedByteArray) -> int:
	var out := 0
	for i in range(SIDE + 1, a.size() - SIDE - 1):
		if a[i] == 1 and b[i] == 0:
			var beside := false
			for row: int in [i - SIDE, i, i + SIDE]:
				beside = beside or b[row - 1] == 1 or b[row] == 1 or b[row + 1] == 1
			out += int(not beside)
	return out


## How much of the full scan's shadow the lighter one gets wrong, at the worst
## of several suns.
func _worst(full: Mesh, light: Mesh, basis: Basis) -> float:
	var worst := 0.0
	for high: float in [30.0, 55.0]:
		for round_to: float in [20.0, 110.0, 200.0, 290.0]:
			var sun := Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(high)).rotated(Vector3.UP, deg_to_rad(round_to))
			var a := _shade(full, basis, sun)
			var b := _shade(light, basis, sun)
			worst = maxf(worst, float(_alone(a, b) + _alone(b, a)) / a.count(1))
	return worst


func test_a_lighter_flare_and_stump_throw_the_same_shadow() -> void:
	var wood := Woodland.new()
	wood.setup()
	var scan: ArrayMesh = wood.meshes[Woodland.STUMP]
	# (the largest place() makes of each)
	var flare := Basis.from_scale(Vector3(0.8, 0.24, 0.8))
	var stump := Basis.from_scale(Vector3.ONE * 1.4)
	check(ModelLod.triangles(wood.flare_shadow) * 3 < ModelLod.triangles(scan), "a flare's shadow takes under a third of the scan's triangles (%d)" % ModelLod.triangles(wood.flare_shadow))
	check(ModelLod.triangles(wood.stump_shadow) * 2 < ModelLod.triangles(scan), "a stump's takes under half (%d)" % ModelLod.triangles(wood.stump_shadow))
	var off := _worst(scan, wood.flare_shadow, flare)
	check(off < 0.03, "a flare's shadow is the scan's (%.3f of it differs)" % off)
	off = _worst(scan, wood.stump_shadow, stump)
	check(off < 0.03, "a standing stump's shadow is the scan's (%.3f of it differs)" % off)
	# (the scan's own version nearest that size has lost pieces, which is why
	# the flares have one made for them)
	var holed := Woodland._version(scan, scan.surface_get_arrays(0), MergeLods.engine_lods(scan, 0)[1][1])
	check(_worst(scan, holed, flare) > 0.1, "the scan's own second version would leave holes in it")
	for light: ArrayMesh in [wood.flare_shadow, wood.stump_shadow]:
		eq(light.surface_get_format(0), scan.surface_get_format(0), "laid out as the scan is, so it needs no pipeline of its own")


func test_a_patch_casts_each_stump_and_flare_once() -> void:
	var wood := Woodland.new()
	wood.setup()
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.custom_aabb = AABB(Vector3.ZERO, Vector3.ONE * 32.0)
	node.material_override = wood.materials[Woodland.STUMP]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.visibility_range_end = 95.0
	add_child(node)
	var poses := []
	var colors := []
	for i in 5:
		poses.append(Transform3D(Basis.IDENTITY, Vector3(i, 0, 0)))
		colors.append(Color(0.5, 0, 0.5, 0.0 if i == 2 else 1.0))  # (one stump among four flares)
	wood._cast_lighter(node, poses, colors)
	eq(node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "what the eye sees casts nothing itself")
	eq(ShadowProxies.shadow_of(node), GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "and remembers that it casts")
	var copies := {}
	for caster: MultiMeshInstance3D in node.get_children():
		eq(caster.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "its casters are never seen")
		eq(caster.gi_mode, GeometryInstance3D.GI_MODE_DISABLED, "nor drawn into the bounced light")
		eq(caster.material_override, node.material_override, "they follow the ground, the snow and the craters as it does")
		eq(caster.visibility_range_end, node.visibility_range_end, "and go where it goes")
		copies[caster.multimesh.mesh] = caster.multimesh.instance_count
	# (where each lies isn't asked: the headless renderer doesn't read a buffer back)
	check(copies == {wood.stump_shadow: 1, wood.flare_shadow: 4}, "each casts once, with the version made for it")
	node.free()
