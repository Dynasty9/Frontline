class_name ViewmodelCarbine
## What the eye rests on when it's behind the M4's sight, modelled at the size
## it's seen there: the charging handle across the back of the receiver, in
## place of the plain bar on the character's own carbine; and the empty cases
## the rifle throws out, drawn out of brass to the 5.56's or the 7.62's shape.
## Along the gun's frame: -z the muzzle, y up.

## Where the character's carbine has its own bar and latch (cut out of it).
const HANDLE := AABB(Vector3(-0.0305, 0.1555, -0.0175), Vector3(0.061, 0.013, 0.033))
const HANDLE_AT := Vector3(0.0, 0.1612, 0.0)
const ANODISED := Color(0.13, 0.133, 0.14)
const WORN := Color(0.3, 0.3, 0.295)  # where his fingers have pulled it bright
const SEGMENTS := 14

## A case's outline from the rim to the mouth and back down inside: how far
## along it (mm), its radius (mm), its colour and how rough it is there.
const HEAD := Color(0.72, 0.55, 0.28)
const BODY := Color(0.76, 0.57, 0.27)
const NECK := Color(0.52, 0.36, 0.24)  # (annealed at the works: the shoulder and neck go brown and blue)
const SOOT := Color(0.06, 0.05, 0.045)
const CASE_556 := [[0.0, 1.2, SOOT], [0.0, 2.2, HEAD], [0.0, 4.5, HEAD], [0.3, 4.8, HEAD], [1.1, 4.8, HEAD], [1.3, 4.2, SOOT], [2.2, 4.2, SOOT],
	[3.0, 4.78, HEAD], [20.0, 4.65, BODY], [36.0, 4.5, BODY], [39.0, 3.2, NECK], [44.6, 3.15, NECK], [44.7, 2.85, NECK], [38.0, 2.8, SOOT], [36.0, 0.0, SOOT]]
const CASE_762 := [[0.0, 1.3, SOOT], [0.0, 2.6, HEAD], [0.0, 5.3, HEAD], [0.3, 5.65, HEAD], [1.4, 5.65, HEAD], [1.6, 4.8, SOOT], [2.6, 4.8, SOOT],
	[3.4, 5.6, HEAD], [18.0, 5.3, BODY], [30.5, 5.05, BODY], [33.2, 4.3, NECK], [38.6, 4.28, NECK], [38.7, 3.95, NECK], [32.0, 3.9, SOOT], [30.5, 0.0, SOOT]]


## The charging handle, hung on `gun`: its middle over the receiver, two swept
## wings to pull by, the left one the latch with its pin, both cut with grooves.
static func charging_handle(gun: Node3D) -> void:
	var root := Node3D.new()
	root.name = "ChargingHandle"
	root.position = HANDLE_AT
	gun.add_child(root)
	var black := SurfaceTool.new()  # (one mesh for each of its two colours)
	var bright := SurfaceTool.new()
	# the shaft, going forward under the rail, and the block on its end
	_add(black, Res.box(Vector3(0.0125, 0.0075, 0.03)), Vector3(0.0, -0.0008, -0.006))
	_add(black, BevelMesh.profile(PackedVector2Array([Vector2(-0.002, -0.0042), Vector2(0.0105, -0.0042), Vector2(0.0128, -0.0018),
		Vector2(0.0128, 0.0014), Vector2(0.009, 0.0042), Vector2(-0.002, 0.0042)]), 0.0165, 0.0012), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		# a wing in plan, (forward, out): laid flat by the turn about z, so its
		# thickness is across the profile and `out` goes to its side
		var plan := PackedVector2Array([Vector2(0.0112, side * 0.0088), Vector2(0.0118, side * 0.017), Vector2(0.0088, side * 0.0268),
			Vector2(0.0052, side * 0.0288), Vector2(0.0008, side * 0.0278), Vector2(-0.0006, side * 0.0235), Vector2(0.0022, side * 0.0165), Vector2(0.0022, side * 0.0088)])
		_add(black, BevelMesh.profile(plan, 0.0072, 0.0014), Vector3(0.0, -0.0004, 0.0), Vector3(0.0, 0.0, -PI * 0.5))
		# the grooves for his fingers, worn bright along their tops
		for i in 5:
			var out := side * (0.0162 + i * 0.0021)
			var back := lerpf(0.0117, 0.0092, i / 4.0)
			_add(bright, Res.box(Vector3(0.0009, 0.0056, 0.0011)), Vector3(out, -0.0004, back), Vector3(0.0, side * 0.28, 0.0))
	# the latch's pin, through the left wing by the block, and its hook ahead
	_add(bright, Res.cyl(0.0014, 0.0014, 0.0082, 10), Vector3(-0.0112, -0.0004, 0.0068))
	_add(black, Res.box(Vector3(0.0032, 0.0052, 0.014)), Vector3(-0.0108, -0.0006, -0.0045), Vector3(0.0, 0.12, 0.0))
	for made: Array in [[black, ANODISED], [bright, WORN]]:
		var st: SurfaceTool = made[0]
		var mi := Res.mi(root, st.commit(), null, Vector3.ZERO, Vector3.ZERO, false)
		Mats.apply(mi, "gunmetal_w", Mats.tint_for("gunmetal_w", made[1]))


static func _add(to: SurfaceTool, mesh: Mesh, at: Vector3, rot := Vector3.ZERO) -> void:
	to.append_from(mesh, 0, Transform3D(Basis.from_euler(rot), at))


## An empty case, turned from its `outline`, its length along y (the mouth up)
## about its middle, its colours in its vertices (see `brass`).
static func case(outline: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = outline[-3][0] * 0.0005
	for i in outline.size() - 1:
		var a: Array = outline[i]
		var b: Array = outline[i + 1]
		var ra: float = a[1] * 0.001
		var rb: float = b[1] * 0.001
		var ya: float = a[0] * 0.001 - half
		var yb: float = b[0] * 0.001 - half
		# (square to the outline here: each step keeps its own edge, as turned metal does)
		var slope := Vector2(yb - ya, ra - rb).normalized()
		for s in SEGMENTS:
			var from := Vector2.from_angle(TAU * s / SEGMENTS)
			var to := Vector2.from_angle(TAU * (s + 1) / SEGMENTS)
			var corners: Array[Array] = [[from, ra, ya, a[2]], [to, rb, yb, b[2]], [from, rb, yb, b[2]], [from, ra, ya, a[2]], [to, ra, ya, a[2]], [to, rb, yb, b[2]]]
			for corner: Array in corners:
				var way: Vector2 = corner[0]
				var r: float = corner[1]
				var y: float = corner[2]
				var tint: Color = corner[3]
				st.set_color(tint)
				st.set_normal(Vector3(way.x * slope.x, slope.y, way.y * slope.x))
				st.add_vertex(Vector3(way.x * r, y, way.y * r))
	st.index()
	return st.commit()


## Drawn brass: metal, so it takes its light from the sky and the ground it's
## turning over, in the colours painted on the case.
static func brass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.9
	m.roughness = 0.34
	return m
