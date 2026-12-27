class_name Res
extends RefCounted
## Cached primitive meshes and materials so thousands of parts share resources.

## Ground decals must not project onto walls, vehicles or transparent effects.
const GROUND_DECAL_LAYER := 1 << 3
## A holed house wall's own meshes carry this too, so its shell holes mark
## only it, not the man in cover against it or the wall round the corner.
const WALL_MARK_LAYER := 1 << 4

static var _mats := {}
static var _meshes := {}


static func mat(c: Color, rough := 0.9, glow := 0.0, unshaded := false) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s" % [c.to_html(true), rough, glow, unshaded]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if c.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


## Soft round sprite material for smoke / dust / fire particles (uses the
## particle colour as tint, billboarded towards the camera).
static func puff_mat(additive := false, lit := false) -> StandardMaterial3D:
	var key := "puff|%s|%s" % [additive, lit]
	if _mats.has(key):
		return _mats[key]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(1, 1, 1, 0.55))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mats[key] = m
	return m


static func plane(s: float) -> PlaneMesh:
	var key := "pl%.3f" % s
	if _meshes.has(key):
		return _meshes[key]
	var m := PlaneMesh.new()
	m.size = Vector2(s, s)
	_meshes[key] = m
	return m


## A box. Anything thicker than a sheet gets chamfered edges (BevelMesh), so
## every edge catches a highlight; very thin plates stay plain boxes.
static func box(s: Vector3) -> Mesh:
	var key := "b%.3f,%.3f,%.3f" % [s.x, s.y, s.z]
	if _meshes.has(key):
		return _meshes[key]
	var mn := minf(s.x, minf(s.y, s.z))
	var m: Mesh
	if mn < 0.012:
		var bm := BoxMesh.new()
		bm.size = s
		m = bm
	else:
		m = BevelMesh.make(s, clampf(mn * 0.16, 0.0025, 0.035))
	_meshes[key] = m
	Mats.mark("new box")
	return m


## The size of a box made by box() (ZERO for anything else).
static func box_size(m: Mesh) -> Vector3:
	if m is BoxMesh:
		return (m as BoxMesh).size
	if m is BevelMesh:
		return (m as BevelMesh).size
	return Vector3.ZERO


static func sphere(r: float, segs := 10) -> SphereMesh:
	var key := "s%.3f,%d" % [r, segs]
	if _meshes.has(key):
		return _meshes[key]
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = maxi(4, segs / 2)
	_meshes[key] = m
	return m


## A hemisphere standing on its base at the origin (helmets, caps).
static func dome(r: float, segs := 12) -> SphereMesh:
	var key := "d%.3f,%d" % [r, segs]
	if _meshes.has(key):
		return _meshes[key]
	var m := SphereMesh.new()
	m.radius = r
	m.height = r
	m.is_hemisphere = true
	m.radial_segments = segs
	m.rings = maxi(3, segs / 3)
	_meshes[key] = m
	return m


static func capsule(r: float, h: float, segs := 10) -> CapsuleMesh:
	var key := "c%.3f,%.3f,%d" % [r, h, segs]
	if _meshes.has(key):
		return _meshes[key]
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	m.radial_segments = segs
	m.rings = 3
	_meshes[key] = m
	return m


static func cyl(top: float, bottom: float, h: float, segs := 10) -> CylinderMesh:
	var key := "c%.3f,%.3f,%.3f,%d" % [top, bottom, h, segs]
	if _meshes.has(key):
		return _meshes[key]
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	_meshes[key] = m
	Mats.mark("new cyl")
	return m


## Branch photographs keep open silhouettes with a few crossed leaf cards.
static func foliage_cards(conifer: bool) -> ArrayMesh:
	var key := "fir_cards" if conifer else "leaf_cards"
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 18 if conifer else 32
	for i in count:
		var angle := i * 2.399963
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3(-out.z, 0, out.x)
		var center := out * (0.38 if conifer else 0.65)
		center.y = sin(i * 1.7) * (0.12 if conifer else 0.55)
		var along := (out + Vector3(0, -0.5, 0)).normalized() if conifer else Vector3(sin(angle), 0.65, cos(angle)).normalized()
		var width := 0.45 if conifer else 0.20
		var length := 0.65 if conifer else 0.32
		if i % 2 == 0:
			side = side.rotated(along, 0.8)
		var normal := side.cross(along).normalized()
		var quad_v := [center - side * width - along * length, center + side * width - along * length, center + side * width + along * length, center - side * width + along * length]
		var coords := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for j: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(normal)
			st.set_uv(coords[j])
			st.add_vertex(quad_v[j])
	var arrays := st.commit_to_arrays()
	var mesh := MeshArrays.kept_mesh(arrays)
	_meshes[key] = mesh
	return mesh


## Bare twigs (Mats.twigs): four cards turned about the foot they share, growing
## up from the origin, a metre tall.
static func twig_spray() -> ArrayMesh:
	const KEY := "twig_spray"
	if _meshes.has(KEY):
		return _meshes[KEY]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 2:
		var turn := i * 1.45
		var side := Vector3(cos(turn), 0, sin(turn)) * 0.375
		var out := side.cross(Vector3.UP) * (0.35 + 0.25 * (i % 3))
		var tall := 1.0 - 0.12 * (i % 3)
		var foot := out * 0.02
		var quad_v: Array[Vector3] = [foot - side, foot + side, foot + side + out + Vector3.UP * tall, foot - side + out + Vector3.UP * tall]
		var coords: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var normal := (quad_v[2] - quad_v[0]).cross(side).normalized()
		for j: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(normal)
			st.set_uv(coords[j])
			st.add_vertex(quad_v[j])
	var mesh := MeshArrays.kept_mesh(st.commit_to_arrays())
	_meshes[KEY] = mesh
	return mesh


## A handful of fractured blocks share meshes across the decorative scree batches.
static func alpine_stone(variant: int) -> ArrayMesh:
	var key := "alpine_stone_%d" % posmod(variant, 4)
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3187 + posmod(variant, 4)
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var corners := PackedVector3Array([
		Vector3(-1, phi, 0), Vector3(1, phi, 0), Vector3(-1, -phi, 0), Vector3(1, -phi, 0),
		Vector3(0, -1, phi), Vector3(0, 1, phi), Vector3(0, -1, -phi), Vector3(0, 1, -phi),
		Vector3(phi, 0, -1), Vector3(phi, 0, 1), Vector3(-phi, 0, -1), Vector3(-phi, 0, 1)])
	for i in corners.size():
		corners[i] = corners[i].normalized() * rng.randf_range(0.65, 1.1)
	var faces := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# (flat faces: broken stone shows its fracture planes, catching the light
	# facet by facet, where smoothed normals made a pebble of every block)
	st.set_smooth_group(-1)
	for i in range(0, faces.size(), 3):
		for j: int in [0, 2, 1]:
			st.add_vertex(corners[faces[i + j]])
	st.generate_normals()
	var mesh := MeshArrays.commit(st)  # (its arrays kept: merged without a readback)
	_meshes[key] = mesh
	return mesh


## A lump of dug earth about 1 in radius: crumbling all over, neither a
## stone's flat faces nor a pebble's smooth round. `fine` has the corners for one
## seen from a trench beside it.
static func clod(variant: int, fine: bool) -> ArrayMesh:
	var key := "clod_%d/%s" % [posmod(variant, 4), fine]
	if _meshes.has(key):
		return _meshes[key]
	var noise := FastNoiseLite.new()
	noise.seed = 611 + posmod(variant, 4)
	noise.frequency = 0.9
	var rings := 9 if fine else 5
	var around := 13 if fine else 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i: int in rings:
		for j: int in around:
			var corners: Array[Vector3] = []
			for c: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var down := PI * c.x / rings
				var turn := TAU * (c.y % around) / around
				var way := Vector3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn))
				corners.append(way * (1.02 + 0.6 * noise.get_noise_3dv(way * 1.3) - 0.75 * absf(noise.get_noise_3dv(way * 3.4))))
			for t: int in ([0, 1, 2, 0, 2, 3] if i > 0 and i < rings - 1 else ([0, 1, 2] if i == 0 else [0, 1, 3])):
				st.add_vertex(corners[t])
	st.generate_normals()
	var mesh := MeshArrays.commit(st)
	_meshes[key] = mesh
	return mesh


static func prism(s: Vector3) -> PrismMesh:
	var key := "p%.3f,%.3f,%.3f" % [s.x, s.y, s.z]
	if _meshes.has(key):
		return _meshes[key]
	var m := PrismMesh.new()
	m.size = s
	_meshes[key] = m
	return m


static func torus(inner: float, outer: float) -> TorusMesh:
	var key := "t%.3f,%.3f" % [inner, outer]
	if _meshes.has(key):
		return _meshes[key]
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 24
	m.ring_segments = 6
	_meshes[key] = m
	return m


static func quad(s: Vector2) -> QuadMesh:
	var key := "q%.3f,%.3f" % [s.x, s.y]
	if _meshes.has(key):
		return _meshes[key]
	var m := QuadMesh.new()
	m.size = s
	_meshes[key] = m
	return m


## A mesh of loose triangles built in script: every three of `vs` a triangle,
## `ns` the normal at each corner. It keeps its arrays (MeshArrays.keep_arrays) so
## merging it never reads it back from the graphics card. Not cached: callers
## that build the same piece twice keep their own cache. No triangles, no
## surface: an empty mesh rather than an error.
static func triangles(vs: PackedVector3Array, ns: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = ns
	var mesh := ArrayMesh.new()
	if not vs.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		MeshArrays.keep_arrays(mesh, arrays)
	return mesh


## One triangle with a normal at each corner, wound so its front faces the way
## the normals point (Godot draws front faces clockwise from outside).
static func tri(v: PackedVector3Array, n: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		v.append_array([a, c, b])
		n.append_array([na, nc, nb])
	else:
		v.append_array([a, b, c])
		n.append_array([na, nb, nc])


## The plain average of `pts`'s corners: the middle that model builders
## turn faces out from or fill a fan round. Not the area centroid, which a
## lopsided outline pulls elsewhere. Empty `pts`: NAN, as dividing by none.
static func average(pts: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in pts:
		c += q
	return c / pts.size()


## Creates a MeshInstance3D child of `parent`.
static func mi(parent: Node, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	Mats.breathe()  # (a model built in slices hands back here: SlicedBuild)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = pos
	n.rotation = rot
	if not shadow:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


static func vary(c: Color, amt: float, rng: RandomNumberGenerator) -> Color:
	var k := 1.0 + rng.randf_range(-amt, amt)
	return Color(clampf(c.r * k, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k, 0, 1), c.a)
