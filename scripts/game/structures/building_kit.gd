class_name BuildingKit
extends RefCounted
## Where a building's construction goes, and in whose coordinates. The shared
## components (BuildingWalls, BuildingRoofs, BuildingOpenings, BuildingFittings,
## BuildingWire) take a kit and place their parts in its frame: metres, +y up,
## and for anything mounted on a face, +x along the face and +z out of it.
##
## A kit writes either nodes (a MeshInstance3D per part under its root, which
## Mats.merge_static merges with the rest of the model, or which stay apart
## when they have to move: a door leaf on its hinges) or straight into a
## Mats.Bake (the scenery a town has thousands of: house walls, street
## furniture), so one component builds both. Parts always carry one of our
## procedural surfaces (a Mats preset) and a colour tint, never a flat colour,
## so Structure._skin leaves them as they are.
##
## Parts a building has by the hundred (a window frame, a louvre, a gutter run)
## are cached as one mesh per shape (see shape()), so a town bakes one part per
## frame, not a dozen boxes, and trims too thin to show a chamfer use plain
## boxes (plate()), a quarter of the vertices of a bevelled one.

class Sink:
	var root: Node3D
	var bake: Mats.Bake
	var at := Transform3D.IDENTITY
	var parts := 0  # how many parts have gone in (tests and the inventory count them)
	## Every part casts a shadow, whatever it asks: a model merged on its own
	## (a roof) makes one mesh per surface and shadow setting, so a few tiny
	## shadowless parts would cost it a draw call each for nothing.
	var cast_all := false
	## The lamp-lit openings among the parts, each [middle, outward, size,
	## mullions, transom] in the sink's space: WindowLights throws their light
	## out into the street by night. (A builder that wants them hands in its
	## own array.)
	var lamps: Array = []


var sink: Sink
var frame := Transform3D.IDENTITY
var rng: RandomNumberGenerator
## A side's disruptive paint over what this kit builds (Camo.painted), or -1:
## a field work (the bunker) is painted over, the base's buildings and the town's are not.
var paint := -1
## How far a fire scorched and its smoke blackened what this kit builds, 0
## to 1: all of it, and the more the higher it stands (smoke fills a burning
## room from its ceiling down), brown-black (a burned house's fittings,
## frames and doors, Structure).
var soot := 0.0

static var _shapes := {}
static var _plates := {}


## A kit making MeshInstance3D nodes under `parent`.
static func nodes(parent: Node3D, random: RandomNumberGenerator = null) -> BuildingKit:
	var k := BuildingKit.new()
	k.sink = Sink.new()
	k.sink.root = parent
	k.rng = random if random != null else _still()
	return k


## A kit writing into `bake`, its parts placed in a holder at `at` (Decor
## builds each piece of a chunk in its own holder).
static func baked(bake: Mats.Bake, random: RandomNumberGenerator = null, at := Transform3D.IDENTITY) -> BuildingKit:
	var k := BuildingKit.new()
	k.sink = Sink.new()
	k.sink.bake = bake
	k.sink.at = at
	k.rng = random if random != null else _still()
	return k


## A generator for callers that give none: the same look every time.
static func _still() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 0x6b17
	return r


## The same kit (same output, same generator) working in a frame placed by
## `xf` in this one's.
func moved(xf: Transform3D) -> BuildingKit:
	var k := BuildingKit.new()
	k.sink = sink
	k.rng = rng
	k.frame = frame * xf
	k.paint = paint
	k.soot = soot
	return k


func at_point(p: Vector3, rot := Vector3.ZERO) -> BuildingKit:
	return moved(Mats.place(p, rot))


## A frame on a face: origin `p`, +z out along `out` (levelled), +x along
## the face, +y up.
func on_face(p: Vector3, out: Vector3) -> BuildingKit:
	var z := Vector3(out.x, 0.0, out.z).normalized()
	if z.is_zero_approx():
		z = Vector3.BACK
	return moved(Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), p))


## Where a point in this kit's frame lies in the sink's (the model's) space.
func to_model(p: Vector3) -> Vector3:
	return frame * p


## A lamp-lit opening of `size` (width, height) whose glass is centred on `c`
## in this kit's frame, facing +z: recorded for WindowLights, which lights the
## street outside it by night. `mullions` and `transom` (0..1, <0 none) are its
## glazing bars, which the light throws as shadows.
func lamp(c: Vector3, size: Vector2, mullions := 1, transom := 0.7) -> void:
	var xf := sink.at * frame
	sink.lamps.append([xf * c, xf.basis.z.normalized(), size, mullions, transom])


# --- parts ------------------------------------------------------------------------------

## A mesh under the surface `kind`, placed by `xf` in the kit's frame, tinted
## to `col` (or the surface's own colour), casting a shadow or not.
func part(mesh: Mesh, kind: String, xf: Transform3D, col: Variant = null, shadow := true) -> void:
	Mats.mark("kit part")
	sink.parts += 1
	if paint >= 0:
		kind = Camo.painted(kind, paint)
	shadow = shadow or sink.cast_all
	var tint := Mats.tint_for(kind, col) if col is Color else Color(1, 1, 1)
	var placed := frame * xf
	if soot > 0.0:
		# (scorched and grimed all over, low or high, and the higher the
		# blacker)
		var m := 1.0 - soot * lerpf(0.72, 1.0, clampf((placed.origin.y - 0.2) / 1.8, 0.0, 1.0))
		tint = Color(tint.r * m, tint.g * m * 0.93, tint.b * m * 0.84, tint.a)
	if sink.bake != null:
		var mat := Mats.get_mat(kind)
		Mats.mark("kit mat")
		sink.bake.part(mesh, mat, placed, tint if tint != Color(1, 1, 1) else (null as Variant), shadow, sink.at)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = placed
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sink.root.add_child(mi)
	Mats.apply(mi, kind, tint)


## A model baked to triangles (BakedParts), each thing it's made of dressed
## by `looks`: {what: [surface, colour]}.
func model(path: String, looks: Dictionary, xf := Transform3D.IDENTITY, shadow := true) -> void:
	var parts := BakedParts.of(path)
	for made_of: String in parts:
		var look: Array = looks[made_of]
		part(parts[made_of], look[0], xf, look[1], shadow)


## One of the scanned things in assets/scans/field.res (a drum, a tyre, a
## crate, broken brickwork...), its foot at `xf`: in its own colours, or in
## `col` where it was scanned for painting (MaterialPresets' "scan").
func scan(thing: String, xf := Transform3D.IDENTITY, col: Variant = null, shadow := true) -> void:
	part(BakedParts.of("res://assets/scans/field.res")[thing], "scan", xf, col, shadow)


## A filled sandbag `size` with its middle at `p`, turned `turn`, in `col`'s
## cloth (the cloth's own where it's null).
func sack(size: Vector3, p: Vector3, col: Variant = null, turn := Vector3.ZERO, shadow := true) -> void:
	part(SandbagWalls.pillow(), "scan_sack", Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), p), col, shadow)


## A mesh under a material of its own rather than a surface preset (leaf
## cards: flowers in a window box), tinted to `col`.
func part_with(mesh: Mesh, mat: ShaderMaterial, xf: Transform3D, col: Color, shadow := true) -> void:
	sink.parts += 1
	shadow = shadow or sink.cast_all
	var placed := frame * xf
	if sink.bake != null:
		sink.bake.part(mesh, mat, placed, col, shadow, sink.at)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = placed
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sink.root.add_child(mi)
	Mats.set_material(mi, mat)
	Mats.set_inst(mi, &"tint", col)


## Triangles `v`, `n`, `c` (unindexed, their normals and colours made as the
## renderer stores them: MeshArrays.stored_normal, stored_color) as one piece
## under surface `kind`, shaded by those vertex colours (Mats.vc_variant)
## instead of a tint and casting no shadow: the stains, scorch and broken
## edges laid over a building's walls.
func shaded_part(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, kind: String, xf := Transform3D.IDENTITY) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	part_with(MeshArrays.kept_mesh(arrays, true), Mats.vc_variant(Mats.get_mat(kind)), xf, Color(1, 1, 1), false)


## Tint `t` (sRGB) as a shaded_part's vertex colour holds it: linear light
## outside the browser, scaled down by Mats.VC_K for the material to restore,
## and made as the renderer stores it, `alpha` riding along.
static func shade_color(t: Color, alpha := 1.0) -> Color:
	if not Mats.per_material:
		t = t.srgb_to_linear()
	return MeshArrays.stored_color(Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K, alpha))


## A box with chamfered edges (Res.box), centred on `p`.
func box(size: Vector3, p: Vector3, kind: String, col: Variant = null, rot := Vector3.ZERO, shadow := true) -> void:
	part(Res.box(size), kind, Mats.place(p, rot), col, shadow)


## A trim, sheet or bar too thin for a chamfer to show: a plain box.
func plate(size: Vector3, p: Vector3, kind: String, col: Variant = null, rot := Vector3.ZERO, shadow := false) -> void:
	part(plain(size), kind, Mats.place(p, rot), col, shadow)


## A plain box of any size: one unit box stretched to it, for the many small
## things of sizes picked at random (goods on a shelf, books, bales). Every
## size box() or plate() is asked for makes and keeps a mesh of its own, and
## box()'s are chamfered: thousands of vertices a shelf, and a cache that
## only grows.
func block(size: Vector3, p: Vector3, kind: String, col: Variant = null, rot := Vector3.ZERO, shadow := true) -> void:
	part(plain(Vector3.ONE), kind, Mats.place(p, rot, size), col, shadow)


func cyl(r_top: float, r_bottom: float, h: float, p: Vector3, kind: String, col: Variant = null, rot := Vector3.ZERO, segs := 8, shadow := true) -> void:
	part(Res.cyl(r_top, r_bottom, h, segs), kind, Mats.place(p, rot), col, shadow)


func prism(size: Vector3, p: Vector3, kind: String, col: Variant = null, rot := Vector3.ZERO, shadow := true) -> void:
	part(Res.prism(size), kind, Mats.place(p, rot), col, shadow)


## A round bar from `a` to `b` (a pole, a pipe, a guy, a rail).
func rod(a: Vector3, b: Vector3, r: float, kind: String, col: Variant = null, segs := 6, shadow := true) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.0005:
		return
	part(Res.cyl(r, r, ln, segs), kind, Transform3D(aim(d), (a + b) * 0.5), col, shadow)


## A square member from `a` to `b`, `w` across and `d` deep, its width kept
## level (a rafter, a brace, a barge board), plain when it's thin.
func beam(a: Vector3, b: Vector3, w: float, d: float, kind: String, col: Variant = null, shadow := true) -> void:
	var dv := b - a
	var ln := dv.length()
	if ln < 0.0005:
		return
	var y := dv / ln
	var side := Vector3.UP.cross(y) if absf(y.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	side = side.normalized()
	var z := side.cross(y).normalized()
	var s := Vector3(w, ln, d)
	part(Res.box(s) if minf(w, d) >= 0.04 else plain(s), kind, Transform3D(Basis(side, y, z), (a + b) * 0.5), col, shadow)


## A plain square bar from `a` to `b` (a square downpipe, a strap, a stay).
func bar(a: Vector3, b: Vector3, w: float, d: float, kind: String, col: Variant = null, shadow := true) -> void:
	var dv := b - a
	var ln := dv.length()
	if ln < 0.0005:
		return
	part(plain(Vector3(w, ln, d)), kind, Transform3D(aim(dv), (a + b) * 0.5), col, shadow)


## A ring (a handle, a fan guard, a dish's rim) in the xz plane: a torus a
## twelfth of the triangles of Res.torus's, for parts this small. One as wide
## as a man is tall (a tower clock's rim, a trampoline) is seen whole from the
## street, where twelve sides are a nut, not a circle: it gets more.
static func ring(inner: float, outer: float) -> TorusMesh:
	var key := "ring|%.3f|%.3f" % [inner, outer]
	var m: TorusMesh = _plates.get(key)
	if m == null:
		m = TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = 12 if outer < 0.6 else (24 if outer < 1.0 else 32)
		m.ring_segments = 4
		_plates[key] = m
	return m


## The time a public clock stopped at or shows: how far round its hour hand
## and its minute hand stand (x, y; radians from twelve, clockwise). The hour
## hand moves on between the hours as the minutes pass.
static func clock_hands(dice: RandomNumberGenerator) -> Vector2:
	var hour := floorf(dice.randf() * 12.0)
	var past := dice.randf()
	return Vector2((hour + past) / 12.0, past) * TAU


## Turns +y onto `direction`.
static func aim(direction: Vector3) -> Basis:
	var y := direction.normalized()
	if y.is_zero_approx():
		return Basis.IDENTITY
	if y.dot(Vector3.UP) < -0.9999:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, y))


## A plain (unchamfered) box, cached by size.
static func plain(size: Vector3) -> BoxMesh:
	var key := "%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	var m: BoxMesh = _plates.get(key)
	if m == null:
		m = BoxMesh.new()
		m.size = size
		_plates[key] = m
	return m


## One cached mesh made of several pieces: `build` returns them as
## [mesh, transform] pairs and is called only the first time `key` is asked
## for. The pieces are joined in script (no read-back from the renderer) and
## the result remembers its arrays for the bake (MeshArrays.keep_arrays).
static func shape(key: String, build: Callable) -> ArrayMesh:
	var m: ArrayMesh = _shapes.get(key)
	if m != null:
		return m
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for piece_v: Array in build.call():
		# (a model built in slices hands back between pieces: the memorial's
		# bronze soldier, made the first time a town has one, was 7 ms in one go)
		Mats.breathe()
		var mesh: Mesh = piece_v[0]
		var xf: Transform3D = piece_v[1]
		var fa := Mats._flat(mesh, 0)
		v.append_array(xf * (fa[0] as PackedVector3Array))
		n.append_array(Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (fa[1] as PackedVector3Array))
	m = _commit(v, n)
	_shapes[key] = m
	return m


## (for shape(): a piece of box at `p`, turned by `rot`)
static func piece(size: Vector3, p: Vector3, rot := Vector3.ZERO, bevel := false) -> Array:
	return [Res.box(size) if bevel else plain(size), Mats.place(p, rot)]


## A flat-sided solid: the convex `outline` (x, y; either winding) extruded
## `depth` along z, centred on z = 0 (a gable, a gusset, a shard of glass).
## Cached by `key`.
static func extrusion(key: String, outline: PackedVector2Array, depth: float) -> ArrayMesh:
	var m: ArrayMesh = _shapes.get("x|" + key)
	if m != null:
		return m
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := Res.average(outline)
	var hz := depth * 0.5
	var count := outline.size()
	for i in count:
		var a := outline[i]
		var b := outline[(i + 1) % count]
		_tri(v, n, Vector3(c.x, c.y, hz), Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3.BACK)
		_tri(v, n, Vector3(c.x, c.y, -hz), Vector3(a.x, a.y, -hz), Vector3(b.x, b.y, -hz), Vector3.FORWARD)
		var e := b - a
		var side := Vector3(e.y, -e.x, 0.0).normalized()
		if side.dot(Vector3(a.x - c.x, a.y - c.y, 0.0)) < 0.0:
			side = -side
		_tri(v, n, Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(b.x, b.y, -hz), side)
		_tri(v, n, Vector3(a.x, a.y, hz), Vector3(b.x, b.y, -hz), Vector3(a.x, a.y, -hz), side)
	m = _commit(v, n)
	_shapes["x|" + key] = m
	return m


## A solid turned about +y, cached by `key`: `profile` the (radius, height)
## points of its outline from one end to the other, with its outside on the
## left as the outline runs (out along a dish's face, round its rolled rim and
## back under it), `segs` round. It is shaded smooth round and along, as a
## spun or pressed thing is, except where a point is given twice: a crease.
static func lathe(key: String, profile: PackedVector2Array, segs := 16) -> ArrayMesh:
	var m: ArrayMesh = _shapes.get("l|" + key)
	if m != null:
		return m
	var count := profile.size()
	# each run's outward normal in the outline's plane (zero where a point repeats)
	var side := PackedVector2Array()
	for i in count - 1:
		var t := profile[i + 1] - profile[i]
		side.append(Vector2(-t.y, t.x).normalized() if t.length() > 1e-5 else Vector2.ZERO)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in count - 1:
		if side[i] == Vector2.ZERO:
			continue
		var n0 := side[i]
		if i > 0 and side[i - 1] != Vector2.ZERO:
			n0 = (side[i - 1] + side[i]).normalized()
		var n1 := side[i]
		if i < count - 2 and side[i + 1] != Vector2.ZERO:
			n1 = (side[i] + side[i + 1]).normalized()
		var p0 := profile[i]
		var p1 := profile[i + 1]
		for s in segs:
			var a0 := TAU * s / segs
			var a1 := TAU * (s + 1) / segs
			var c0 := Vector2(cos(a0), sin(a0))
			var c1 := Vector2(cos(a1), sin(a1))
			var q00 := Vector3(p0.x * c0.x, p0.y, p0.x * c0.y)
			var q01 := Vector3(p0.x * c1.x, p0.y, p0.x * c1.y)
			var q10 := Vector3(p1.x * c0.x, p1.y, p1.x * c0.y)
			var q11 := Vector3(p1.x * c1.x, p1.y, p1.x * c1.y)
			var m00 := Vector3(n0.x * c0.x, n0.y, n0.x * c0.y)
			var m01 := Vector3(n0.x * c1.x, n0.y, n0.x * c1.y)
			var m10 := Vector3(n1.x * c0.x, n1.y, n1.x * c0.y)
			var m11 := Vector3(n1.x * c1.x, n1.y, n1.x * c1.y)
			# (a ring on the axis has no width: one triangle there, not two)
			if p1.x > 1e-5:
				_smooth_tri(v, n, [q00, q10, q11], [m00, m10, m11])
			if p0.x > 1e-5:
				_smooth_tri(v, n, [q00, q11, q01], [m00, m11, m01])
	m = _commit(v, n)
	_shapes["l|" + key] = m
	return m


## A sheet `w` wide and `h` tall facing +z, pressed into `flutes` rounded ribs
## `deep` high running down it (a radiator's face): its crowns at z = 0 + deep.
static func fluted(w: float, h: float, flutes: int, deep: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var steps := flutes * 4
	for i in steps:
		var x := [-w * 0.5 + w * i / steps, -w * 0.5 + w * (i + 1) / steps]
		var z := []
		var out := []
		for e in 2:
			var a := TAU * flutes * float(i + e) / steps
			z.append((0.5 - 0.5 * cos(a)) * deep)
			out.append(Vector3(-deep * 0.5 * sin(a) * TAU * flutes / w, 0, 1).normalized())
		var a0 := Vector3(x[0], -h * 0.5, z[0])
		var a1 := Vector3(x[0], h * 0.5, z[0])
		var b0 := Vector3(x[1], -h * 0.5, z[1])
		var b1 := Vector3(x[1], h * 0.5, z[1])
		_smooth_tri(v, n, [a0, a1, b1], [out[0], out[0], out[1]])
		_smooth_tri(v, n, [a0, b1, b0], [out[0], out[1], out[1]])
	return _commit(v, n)


## A triangle with a normal at each corner, wound the way Godot draws front
## faces (see _tri) by the way its corners' normals point.
static func _smooth_tri(v: PackedVector3Array, n: PackedVector3Array, q: Array, qn: Array) -> void:
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var c: Vector3 = q[2]
	var face: Vector3 = qn[0] + qn[1] + qn[2]
	if (b - a).cross(c - a).dot(face) > 0.0:
		v.append_array([a, c, b])
		n.append_array([qn[0], qn[2], qn[1]])
	else:
		v.append_array([a, b, c])
		n.append_array([qn[0], qn[1], qn[2]])


## A round wire, pipe or rope along `points` (not cached: every run is its
## own), `sides` round, its frame carried along so it doesn't twist.
static func tube_mesh(points: PackedVector3Array, r: float, sides := 4) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ref := Vector3.UP
	var rings: Array = []
	for i in points.size():
		var t := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if absf(t.dot(ref)) > 0.95:
			ref = Vector3.RIGHT
		var x := ref.cross(t).normalized()
		var y := t.cross(x)
		ref = y
		var ring_v := []
		for s in sides:
			var a := TAU * s / sides
			ring_v.append(x * cos(a) + y * sin(a))
		rings.append(ring_v)
	for i in points.size() - 1:
		for s in sides:
			var s2 := (s + 1) % sides
			var a0: Vector3 = rings[i][s]
			var a1: Vector3 = rings[i][s2]
			var b0: Vector3 = rings[i + 1][s]
			var b1: Vector3 = rings[i + 1][s2]
			_tri(v, n, points[i] + a0 * r, points[i + 1] + b0 * r, points[i + 1] + b1 * r, (a0 + b0 + b1).normalized())
			_tri(v, n, points[i] + a0 * r, points[i + 1] + b1 * r, points[i] + a1 * r, (a0 + b1 + a1).normalized())
	return _commit(v, n)


## A triangle wound the way Godot draws front faces, whichever way it came.
static func _tri(v: PackedVector3Array, n: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	if (b - a).cross(c - a).dot(normal) > 0.0:
		v.append_array([a, c, b])
	else:
		v.append_array([a, b, c])
	n.append_array([normal, normal, normal])


static func _commit(v: PackedVector3Array, n: PackedVector3Array) -> ArrayMesh:
	return Res.triangles(v, n)
