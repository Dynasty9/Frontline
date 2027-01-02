class_name ViewmodelCarbine
## The empty cases a rifle throws out past the eye of the man behind it, drawn
## out of brass to the 5.56's or the 7.62's shape.

const SEGMENTS := 14

## A case's outline from the rim to the mouth and back down inside: how far
## along it (mm), its radius (mm), its colour and how rough it is there.
const HEAD := Color(0.56, 0.4, 0.16)
const BODY := Color(0.62, 0.45, 0.18)
const NECK := Color(0.32, 0.16, 0.07)  # (annealed at the works: the shoulder and neck go brown and blue)
const SOOT := Color(0.06, 0.05, 0.045)
const CASE_556 := [[0.0, 1.2, SOOT], [0.0, 2.2, HEAD], [0.0, 4.5, HEAD], [0.3, 4.8, HEAD], [1.1, 4.8, HEAD], [1.3, 4.2, SOOT], [2.2, 4.2, SOOT],
	[3.0, 4.78, HEAD], [20.0, 4.65, BODY], [36.0, 4.5, BODY], [39.0, 3.2, NECK], [44.6, 3.15, NECK], [44.7, 2.85, NECK], [38.0, 2.8, SOOT], [36.0, 0.0, SOOT]]
const CASE_762 := [[0.0, 1.3, SOOT], [0.0, 2.6, HEAD], [0.0, 5.3, HEAD], [0.3, 5.65, HEAD], [1.4, 5.65, HEAD], [1.6, 4.8, SOOT], [2.6, 4.8, SOOT],
	[3.4, 5.6, HEAD], [18.0, 5.3, BODY], [30.5, 5.05, BODY], [33.2, 4.3, NECK], [38.6, 4.28, NECK], [38.7, 3.95, NECK], [32.0, 3.9, SOOT], [30.5, 0.0, SOOT]]

## The full-sized round's, of the marksmen's rifles: half as long again.
const CASE_LONG := [[0.0, 1.3, SOOT], [0.0, 2.6, HEAD], [0.0, 5.6, HEAD], [0.3, 6.0, HEAD], [1.4, 6.0, HEAD], [1.6, 5.2, SOOT], [2.8, 5.2, SOOT],
	[3.8, 5.96, HEAD], [24.0, 5.8, BODY], [39.6, 5.7, BODY], [43.5, 4.35, NECK], [51.1, 4.3, NECK], [51.2, 3.95, NECK], [42.0, 3.9, SOOT], [39.6, 0.0, SOOT]]
const CASE_9 := [[0.0, 1.1, SOOT], [0.0, 2.2, HEAD], [0.0, 4.6, HEAD], [0.3, 4.98, HEAD], [1.2, 4.98, HEAD], [1.4, 4.3, SOOT], [2.3, 4.3, SOOT],
	[3.0, 4.96, HEAD], [12.0, 4.88, BODY], [19.1, 4.82, BODY], [19.2, 4.5, BODY], [14.0, 4.45, SOOT], [12.0, 0.0, SOOT]]

## A fired 12 gauge shell: its brass head, and the plastic hull with its mouth
## burst open (no metal: nothing in their alpha).
const RED := Color(0.42, 0.018, 0.012, 0.0)
const GREEN := Color(0.02, 0.16, 0.05, 0.0)
const BURNT := Color(0.05, 0.03, 0.025, 0.0)
const BUCK_12 := [[0.0, 2.8, SOOT], [0.0, 3.2, HEAD], [0.0, 10.6, HEAD], [0.4, 11.1, HEAD], [1.5, 11.1, HEAD], [1.9, 10.3, HEAD], [14.0, 10.25, HEAD], [14.3, 10.05, RED],
	[52.0, 10.05, RED], [64.0, 10.4, RED], [69.0, 11.0, RED], [69.2, 10.4, BURNT], [60.0, 9.5, BURNT], [20.0, 0.0, BURNT]]
const SLUG_12 := [[0.0, 2.8, SOOT], [0.0, 3.2, HEAD], [0.0, 10.6, HEAD], [0.4, 11.1, HEAD], [1.5, 11.1, HEAD], [1.9, 10.3, HEAD], [14.0, 10.25, HEAD], [14.3, 10.05, GREEN],
	[52.0, 10.05, GREEN], [64.0, 10.4, GREEN], [69.0, 11.0, GREEN], [69.2, 10.4, BURNT], [60.0, 9.5, BURNT], [20.0, 0.0, BURNT]]


## An empty case, turned from its `outline`, its length along y (the mouth up)
## about its middle, its colours in its vertices (see `brass`).
static func case(outline: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = outline[-3][0] * 0.0005
	# (what's inside it first: seen through a smeared case it would lie over the near wall)
	for i in range(outline.size() - 2, -1, -1):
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
	m.roughness = 0.28
	return m
