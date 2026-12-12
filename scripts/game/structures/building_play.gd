class_name BuildingPlay
extends RefCounted
## A town playground's equipment, as councils put it up: heavy round steel
## tube powder-coated and gone chalky, moulded panels in a second colour,
## galvanised chains and fittings, stainless chutes, rubber seats, timber
## kerbs, all of it on a floor of poured rubber. Each in a kit standing on the
## ground (y = 0).
##
## Kit like this is built to take years of children and the odd car, so its
## frames are thick (a swing's top beam is 114 mm tube, its legs 89 mm) and
## that is what still reads from a commander's height. Each piece is a few
## cached parts, one per colour and surface, built once a game in script
## (Geo) and tinted where it stands, so the playground costs a dozen parts a
## piece however much tube there is in it.
##
## Nothing here is new: a playground is ten or twenty years old, so every
## colour is the one the sun has left (chalky, paler, greyer), never the
## catalogue's.

const STEEL := Color(0.56, 0.57, 0.56)  # galvanised fittings and chain, dulled
const STAINLESS := Color(0.86, 0.87, 0.88)  # a chute's polished bed
const RUBBER := Color(0.14, 0.14, 0.135)  # black rubber gone grey in the sun
const DECK := Color(0.2, 0.21, 0.21)  # a tower's anti-slip deck
const SAND := Color(0.74, 0.67, 0.53)  # play sand gone grey with dirt and the odd leaf
const DAMP_SAND := Color(0.67, 0.57, 0.42)  # turned out of a bucket: the same sand, damp, a shade darker and browner
## The colours councils paint their frames, as a few summers leave them:
## moss green (most of them), signal red and gentian blue (see frame()).
const FRAME_GREEN := Color(0.2, 0.3, 0.24)
const FRAME_RED := Color(0.52, 0.24, 0.2)
const FRAME_BLUE := Color(0.22, 0.32, 0.43)
const FRAME_ZINC := Color(0.5, 0.52, 0.55)  # bare galvanised tube, a cool dull zinc grey
## The colours their moulded boards come in, faded: yellow, blue, green, red.
const PANELS := [Color(0.76, 0.65, 0.36), Color(0.34, 0.45, 0.56), Color(0.37, 0.5, 0.36), Color(0.6, 0.31, 0.26)]

static var _made := {}
static var _lattice := PackedFloat32Array()  # (see _vn)


## The surface and colour a frame painted `col` has on a council's
## playground: [surface, colour]. Moss green when it was meant green or
## yellow (no council frame is yellow), red or blue as asked, and bare
## galvanised when it was meant orange; all of it chalky with the years.
static func frame(col: Color) -> Array:
	if col.h < 0.04 or col.h > 0.9:
		return ["powder_coat", FRAME_RED]
	if col.h < 0.1:
		return ["galv_kit", FRAME_ZINC]
	if col.h < 0.5:
		return ["powder_coat", FRAME_GREEN]
	return ["powder_coat", FRAME_BLUE]


## The faded moulded colour nearest `col` in hue.
static func panel(col: Color) -> Color:
	var best: Color = PANELS[0]
	var gap := 2.0
	for p: Color in PANELS:
		var dh := absf(p.h - col.h)
		dh = minf(dh, 1.0 - dh)
		if dh < gap:
			gap = dh
			best = p
	return best


## The triangles of one cached part, gathered in script (no read-back from
## the renderer), with smooth normals round tube, and (for a surface whose
## colours are its own, like the rubber floor) a colour at every corner.
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var cols := PackedColorArray()
	## Made of shaded() triangles alone: its colours and its normals (all
	## straight up) are given as the renderer stores them, so merging it
	## needn't convert them corner by corner (MeshArrays.keep_arrays).
	var stored := false
	static var _up := MeshArrays.stored_normal(Vector3.UP)  # (straight up, as the renderer stores it)

	## A triangle facing up whose corners carry their own colours (each
	## from MeshArrays.stored_color).
	func shaded(a: Vector3, b: Vector3, d: Vector3, ca: Color, cb: Color, cd: Color) -> void:
		stored = true
		var flip := (b - a).cross(d - a).y > 0.0
		v.append(a)
		v.append(d if flip else b)
		v.append(b if flip else d)
		cols.append(ca)
		cols.append(cd if flip else cb)
		cols.append(cb if flip else cd)
		n.append(_up)
		n.append(_up)
		n.append(_up)

	## A triangle, wound the way Godot draws front faces whichever way it
	## came, each corner with its own normal.
	func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
		if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
			v.append_array([a, c, b])
			n.append_array([na, nc, nb])
		else:
			v.append_array([a, b, c])
			n.append_array([na, nb, nc])

	## A flat quad a-b-c-d facing `normal`.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
		tri(a, b, c, normal, normal, normal)
		tri(a, c, d, normal, normal, normal)

	## A round tube along `points`, `sides` round, its frame carried along
	## so it doesn't twist; a closed ring when `loop`, its ends capped when
	## `caps`.
	func pipe(points: PackedVector3Array, r: float, sides := 8, loop := false, caps := false) -> void:
		var count := points.size()
		if count < 2:
			return
		var ref := Vector3.UP
		if absf((points[1] - points[0]).normalized().dot(ref)) > 0.9:
			ref = Vector3.RIGHT
		var rings: Array[PackedVector3Array] = []
		var tangents := PackedVector3Array()
		for i in count:
			var prev := points[(i - 1 + count) % count] if loop else points[maxi(i - 1, 0)]
			var next := points[(i + 1) % count] if loop else points[mini(i + 1, count - 1)]
			var t := (next - prev).normalized()
			var x := ref.cross(t)
			if x.length_squared() < 0.000001:
				x = Vector3.BACK.cross(t)
			x = x.normalized()
			var y := t.cross(x)
			ref = y
			var ring := PackedVector3Array()
			for s in sides:
				var a := TAU * s / sides
				ring.append(x * cos(a) + y * sin(a))
			rings.append(ring)
			tangents.append(t)
		for i in (count if loop else count - 1):
			var j := (i + 1) % count
			for s in sides:
				var s2 := (s + 1) % sides
				var a0 := rings[i][s]
				var a1 := rings[i][s2]
				var b0 := rings[j][s]
				var b1 := rings[j][s2]
				tri(points[i] + a0 * r, points[j] + b0 * r, points[j] + b1 * r, a0, b0, b1)
				tri(points[i] + a0 * r, points[j] + b1 * r, points[i] + a1 * r, a0, b1, a1)
		if caps and not loop:
			for end: int in [0, count - 1]:
				var out := -tangents[0] if end == 0 else tangents[count - 1]
				for s in sides:
					var s2 := (s + 1) % sides
					tri(points[end], points[end] + rings[end][s] * r, points[end] + rings[end][s2] * r, out, out, out)

	## A board `thick` deep cut to the closed outline `outline` (x, y,
	## counter-clockwise), its middle `at` along z: its two faces and its edge,
	## shaded round as a routed edge is.
	func board(outline: PackedVector2Array, thick: float, at: float, edge := true, faces := true) -> void:
		var count := outline.size()
		for i in (count if edge else 0):
			var j := (i + 1) % count
			var ni := Vector3(outline[i].y - outline[(i - 1 + count) % count].y, outline[(i - 1 + count) % count].x - outline[i].x, 0.0).normalized()
			var nj := Vector3(outline[j].y - outline[i].y, outline[i].x - outline[j].x, 0.0).normalized()
			var nk := Vector3(outline[(j + 1) % count].y - outline[j].y, outline[j].x - outline[(j + 1) % count].x, 0.0).normalized()
			var ei := (ni + nj).normalized()
			var ej := (nj + nk).normalized()
			var a := Vector3(outline[i].x, outline[i].y, at + thick * 0.5)
			var b := Vector3(outline[j].x, outline[j].y, at + thick * 0.5)
			var d := Vector3(0, 0, thick)
			tri(a, b, b - d, ei, ej, ej)
			tri(a, b - d, a - d, ei, ej, ei)
		var ids := Geometry2D.triangulate_polygon(outline) if faces else PackedInt32Array()
		for side: float in [1.0, -1.0]:
			var z := at + side * thick * 0.5
			var nrm := Vector3(0, 0, side)
			for t in range(0, ids.size(), 3):
				tri(Vector3(outline[ids[t]].x, outline[ids[t]].y, z), Vector3(outline[ids[t + 1]].x, outline[ids[t + 1]].y, z), Vector3(outline[ids[t + 2]].x, outline[ids[t + 2]].y, z), nrm, nrm, nrm)

	## A layer let into a board's face: the outline (x, y) as one face at
	## `z`, facing out along z (its edge too thin to see).
	func inlay(outline: PackedVector2Array, z: float) -> void:
		var ids := Geometry2D.triangulate_polygon(outline)
		var nrm := Vector3(0, 0, signf(z))
		for t in range(0, ids.size(), 3):
			tri(Vector3(outline[ids[t]].x, outline[ids[t]].y, z), Vector3(outline[ids[t + 1]].x, outline[ids[t + 1]].y, z), Vector3(outline[ids[t + 2]].x, outline[ids[t + 2]].y, z), nrm, nrm, nrm)

	## A flat panel `size` across (x, y) and `thick` deep (z), centred on
	## `c`, a round hole `hole` in radius cut through its middle.
	func holed(c: Vector3, size: Vector2, thick: float, hole: float) -> void:
		var half := size * 0.5
		var turns: Array[float] = []
		for i in 16:
			turns.append(TAU * i / 16.0)
		for corner: Vector2 in [half, Vector2(-half.x, half.y), -half, Vector2(half.x, -half.y)]:
			turns.append(fposmod(atan2(corner.y, corner.x), TAU))
		turns.sort()
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		for a in turns:
			var dir := Vector2(cos(a), sin(a))
			inner.append(dir * hole)
			outer.append(dir * minf(half.x / maxf(absf(dir.x), 0.0001), half.y / maxf(absf(dir.y), 0.0001)))
		var count := turns.size()
		var dz := Vector3(0, 0, thick * 0.5)
		for i in count:
			var j := (i + 1) % count
			var hi := c + Vector3(inner[i].x, inner[i].y, 0)
			var hj := c + Vector3(inner[j].x, inner[j].y, 0)
			var oi := c + Vector3(outer[i].x, outer[i].y, 0)
			var oj := c + Vector3(outer[j].x, outer[j].y, 0)
			quad(hi + dz, hj + dz, oj + dz, oi + dz, Vector3.BACK)
			quad(hi - dz, hj - dz, oj - dz, oi - dz, Vector3.FORWARD)
			var ni := -Vector3(inner[i].x, inner[i].y, 0).normalized()
			var nj := -Vector3(inner[j].x, inner[j].y, 0).normalized()
			tri(hi + dz, hj + dz, hj - dz, ni, nj, nj)
			tri(hi + dz, hj - dz, hi - dz, ni, nj, ni)
			var mid := (outer[i] + outer[j]) * 0.5
			var side := Vector3(signf(mid.x), 0, 0) if absf(mid.x) / half.x > absf(mid.y) / half.y else Vector3(0, signf(mid.y), 0)
			quad(oi + dz, oj + dz, oj - dz, oi - dz, side)

	## A straight tube from `a` to `b`.
	func rod(a: Vector3, b: Vector3, r: float, sides := 8, caps := true) -> void:
		pipe(PackedVector3Array([a, b]), r, sides, false, caps)

	## A box `size` centred on `p`, turned by `basis`.
	func box(p: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
		var h := size * 0.5
		for axis in 3:
			for sgn: float in [-1.0, 1.0]:
				var nrm := Vector3.ZERO
				nrm[axis] = sgn
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				var w := Vector3.ZERO
				w[(axis + 2) % 3] = 1.0
				var c := nrm * h
				var du := u * h
				var dw := w * h
				var nn := basis * nrm
				quad(p + basis * (c - du - dw), p + basis * (c + du - dw), p + basis * (c + du + dw), p + basis * (c - du + dw), nn.normalized())

	## A slab `depth` thick over the flat convex `outline` (its corners in
	## order, all in one plane), centred on it.
	func slab(outline: PackedVector3Array, depth: float) -> void:
		var count := outline.size()
		var nrm := (outline[1] - outline[0]).cross(outline[2] - outline[0]).normalized()
		var off := nrm * depth * 0.5
		var mid := Vector3.ZERO
		for p in outline:
			mid += p
		mid /= count
		for i in count:
			var a := outline[i]
			var b := outline[(i + 1) % count]
			tri(mid + off, a + off, b + off, nrm, nrm, nrm)
			tri(mid - off, a - off, b - off, -nrm, -nrm, -nrm)
			var side := (b - a).cross(nrm).normalized()
			if side.dot(a - mid) < 0.0:
				side = -side
			quad(a + off, b + off, b - off, a - off, side)

	## A ball (a hub, an end cap).
	func ball(p: Vector3, r: float, segs := 8) -> void:
		var rows := maxi(3, segs >> 1)
		for i in rows:
			var t0 := PI * i / rows
			var t1 := PI * (i + 1) / rows
			for s in segs:
				var a0 := TAU * s / segs
				var a1 := TAU * (s + 1) / segs
				var d00 := Vector3(sin(t0) * cos(a0), cos(t0), sin(t0) * sin(a0))
				var d01 := Vector3(sin(t0) * cos(a1), cos(t0), sin(t0) * sin(a1))
				var d10 := Vector3(sin(t1) * cos(a0), cos(t1), sin(t1) * sin(a0))
				var d11 := Vector3(sin(t1) * cos(a1), cos(t1), sin(t1) * sin(a1))
				if i > 0:
					tri(p + d00 * r, p + d01 * r, p + d11 * r, d00, d01, d11)
				if i < rows - 1:
					tri(p + d00 * r, p + d11 * r, p + d10 * r, d00, d11, d10)

	## The closed cross-section `section` (z across, h up off the path)
	## swept along `path` in the xy plane: a chute, its sides. Smooth along
	## the path, flat across it, its ends closed.
	func sweep(path: PackedVector2Array, section: PackedVector2Array) -> void:
		var count := path.size()
		var ups: Array[Vector2] = []
		for i in count:
			var t := (path[mini(i + 1, count - 1)] - path[maxi(i - 1, 0)]).normalized()
			ups.append(Vector2(-t.y, t.x))
		var centre := Vector2.ZERO
		for q in section:
			centre += q
		centre /= section.size()
		var at := func(i: int, q: Vector2) -> Vector3:
			var p := path[i] + ups[i] * q.y
			return Vector3(p.x, p.y, q.x)
		for e in section.size():
			var qa := section[e]
			var qb := section[(e + 1) % section.size()]
			var en := Vector2(qb.y - qa.y, qa.x - qb.x).normalized()
			if en.dot((qa + qb) * 0.5 - centre) < 0.0:
				en = -en
			for i in count - 1:
				var n0 := Vector3(ups[i].x * en.y, ups[i].y * en.y, en.x)
				var n1 := Vector3(ups[i + 1].x * en.y, ups[i + 1].y * en.y, en.x)
				var p0: Vector3 = at.call(i, qa)
				var p1: Vector3 = at.call(i + 1, qa)
				var p2: Vector3 = at.call(i + 1, qb)
				var p3: Vector3 = at.call(i, qb)
				tri(p0, p1, p2, n0, n1, n1)
				tri(p0, p2, p3, n0, n1, n0)
		for end: int in [0, count - 1]:
			var dir := (path[mini(end + 1, count - 1)] - path[maxi(end - 1, 0)]).normalized() * (1.0 if end > 0 else -1.0)
			var out := Vector3(dir.x, dir.y, 0.0)
			var c3: Vector3 = at.call(end, centre)
			for e in section.size():
				tri(c3, at.call(end, section[e]), at.call(end, section[(e + 1) % section.size()]), out, out, out)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		if cols.size() == v.size():
			arrays[Mesh.ARRAY_COLOR] = cols
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		MeshArrays.keep_arrays(m, arrays, stored)
		return m


## One cached part: `build` fills a Geo the first time `key` is asked for.
static func _part(key: String, build: Callable) -> ArrayMesh:
	var m: ArrayMesh = _made.get(key)
	if m == null:
		var g := Geo.new()
		build.call(g)
		m = g.mesh()
		_made[key] = m
	return m


## The corners of a run of tube with each inner corner bent round (a bend
## about `bend` long either side of it, in `steps`), as a tube bender
## leaves it.
static func _bent(corners: Array, bend: float, steps := 4) -> PackedVector3Array:
	var out := PackedVector3Array([corners[0]])
	for i in range(1, corners.size() - 1):
		var p: Vector3 = corners[i]
		var a: Vector3 = corners[i - 1]
		var b: Vector3 = corners[i + 1]
		var t := minf(bend, minf(p.distance_to(a), p.distance_to(b)) * 0.5)
		var p0 := p + (a - p).normalized() * t
		var p1 := p + (b - p).normalized() * t
		for s in steps + 1:
			var f := float(s) / steps
			out.append(p0.lerp(p, f).lerp(p.lerp(p1, f), f))
	out.append(corners[corners.size() - 1])
	return out


## A chain hanging from `a` to `b`: links turned by turns, each a flat oval
## of wire seen as a narrow bar (its four long sides: its ends are inside
## the next link).
static func _chain(g: Geo, a: Vector3, b: Vector3) -> void:
	var dir := (b - a).normalized()
	var length := a.distance_to(b)
	var count := maxi(2, roundi(length / 0.055))
	var step := length / count
	var base := BuildingKit.aim(dir)
	for i in count:
		var turn := Basis(dir, PI * 0.5 * (i & 1))
		var lb := turn * base
		var mid := a + dir * (step * (i + 0.5))
		var along := lb.y * (step + 0.016) * 0.5
		for face: Vector3 in [lb.x * 0.012, -lb.x * 0.012, lb.z * 0.004, -lb.z * 0.004]:
			var across := (lb.z * 0.004) if absf(face.dot(lb.x)) > 0.0001 else (lb.x * 0.012)
			g.quad(mid + face - across - along, mid + face + across - along, mid + face + across + along, mid + face - across + along, face.normalized())


# --- swings ---------------------------------------------------------------------------

## A swing frame 3.6 m along x: an A-frame of 89 mm tube at each end under a
## 114 mm top beam 2.4 m up, bearing hangers, and two seats on galvanised
## chains (one a toddler's cradle seat, `cradle`).
static func swings(k: BuildingKit, col: Color, cradle: bool) -> void:
	var top := 2.4
	var fr := frame(col)
	k.part(_part("play_swing_frame", func(g: Geo) -> void:
		g.rod(Vector3(-1.79, top, 0), Vector3(1.79, top, 0), 0.057, 12)
		for sx: float in [-1.68, 1.68]:
			for sz: float in [-0.84, 0.84]:
				g.rod(Vector3(sx, -0.03, sz), Vector3(sx, top - 0.04, sz * 0.04), 0.045, 10, false)
			# the cast bracket the legs and the beam meet in: a sleeve round
			# the beam's end, domed, and a saddle under it the legs go into
			var e := signf(sx)
			g.rod(Vector3(e * 1.6, top, 0), Vector3(e * 1.765, top, 0), 0.07, 12, false)
			g.ball(Vector3(e * 1.765, top, 0), 0.07, 10)
			g.rod(Vector3(sx, top - 0.09, -0.1), Vector3(sx, top - 0.09, 0.1), 0.055, 10)
			g.rod(Vector3(sx, top - 0.09, 0), Vector3(sx, top, 0), 0.05, 10, false)), fr[0], Transform3D.IDENTITY, fr[1])
	var seats: Array[float] = [-0.8, 0.8]
	k.part(_part("play_swing_fittings|%s" % cradle, func(g: Geo) -> void:
		for i in 2:
			var x := seats[i]
			for dx: float in [-0.23, 0.23]:
				# a bearing hanger on a band round the beam
				g.rod(Vector3(x + dx - 0.017, top, 0), Vector3(x + dx + 0.017, top, 0), 0.064, 10)
				g.box(Vector3(x + dx, top - 0.085, 0), Vector3(0.042, 0.06, 0.05))
				if cradle and i == 1:
					_chain(g, Vector3(x + dx, top - 0.115, 0), Vector3(x + dx * 0.75, 0.98, 0))
					g.ball(Vector3(x + dx * 0.75, 0.97, 0), 0.016, 6)
					for dz: float in [-0.12, 0.12]:
						# (the rim's low at the front, high behind: see _cradle)
						var lug := 0.8 if dz > 0.0 else 0.835
						var lx := dx * (0.57 if dz > 0.0 else 0.79)
						_chain(g, Vector3(x + dx * 0.75, 0.96, 0), Vector3(x + lx, lug + 0.01, dz))
						# the shackle through the moulded lug on the cradle's rim
						var ring := PackedVector3Array()
						for a in 10:
							ring.append(Vector3(x + lx + sin(TAU * a / 10.0) * 0.016, lug + cos(TAU * a / 10.0) * 0.024, dz))
						g.pipe(ring, 0.0055, 5, true)
				else:
					_chain(g, Vector3(x + dx, top - 0.115, 0), Vector3(x + dx * 0.93, 0.5, 0))
					# the shackle the chain hangs the seat's clamp from, and the clamp
					var ring := PackedVector3Array()
					for a in 10:
						ring.append(Vector3(x + dx * 0.93 + sin(TAU * a / 10.0) * 0.014, 0.5 + cos(TAU * a / 10.0) * 0.022, 0))
					g.pipe(ring, 0.0055, 5, true)
					g.box(Vector3(x + dx * 0.97, 0.47, 0), Vector3(0.035, 0.05, 0.19))), "galvanised", Transform3D.IDENTITY, STEEL, false)
	k.part(_part("play_swing_seats|%s" % cradle, func(g: Geo) -> void:
		for i in 2:
			var x := seats[i]
			if cradle and i == 1:
				_cradle(g, x)
			else:
				# a flat seat: a strap of moulded rubber over a steel core, sagging
				# in the middle and curling up a little at its ends to the clamps
				var strap := PackedVector2Array()
				for k2 in 9:
					var t := (k2 / 8.0) * 2.0 - 1.0
					strap.append(Vector2(x + t * 0.225, 0.448 + 0.022 * t * t + 0.012 * t * t * t * t))
				g.sweep(strap, PackedVector2Array([Vector2(-0.085, -0.016), Vector2(0.085, -0.016), Vector2(0.092, 0.0), Vector2(0.085, 0.016),
					Vector2(-0.085, 0.016), Vector2(-0.092, 0.0)]))), "rubber", Transform3D.IDENTITY, RUBBER)


## A toddler's cradle seat hanging at `x`, facing +z: one rubber moulding,
## a rounded seat in a shell that wraps the back and the back of the sides,
## its rim rolled over and rising behind, open at the front but for a strap
## up the middle to a rolled bar bowed out across it, so the two leg holes
## are big openings either side of the strap; the chains' shackles go
## through lugs on the rim behind and on the bar in front (see swings).
static func _cradle(g: Geo, x: float) -> void:
	var low := 0.6
	g.slab(_flat3(_rounded(Vector2(x, -0.01), Vector2(0.17, 0.135), 0.07, Vector2(9.0, 9.0)), low), 0.04)
	# the shell: round the back from one front corner to the other, its rim
	# 0.75 m up at the front of the sides and rising to 0.86 behind, so the
	# legs come out over it
	var path := _bent([Vector3(x - 0.18, 0, 0.03), Vector3(x - 0.18, 0, -0.14), Vector3(x + 0.18, 0, -0.14), Vector3(x + 0.18, 0, 0.03)], 0.08, 5)
	var rim := PackedVector3Array()
	for i in path.size():
		var p := path[i]
		rim.append(Vector3(p.x, 0.75 + 0.075 * (1.0 - smoothstep(-0.12, 0.13, p.z)) + 0.035 * (1.0 - smoothstep(-0.12, 0.0, p.z)) * (1.0 - absf(p.x - x) / 0.2), p.z))
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var out := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
		if out.dot(Vector3(a.x - x, 0, a.z + 0.01)) < 0.0:
			out = -out
		for face: float in [0.0, -0.035]:
			var n := out if face == 0.0 else -out
			var lo_a := a + out * face + Vector3(0, low, 0)
			var lo_b := b + out * face + Vector3(0, low, 0)
			g.quad(lo_a, lo_b, Vector3(lo_b.x, rim[i + 1].y, lo_b.z), Vector3(lo_a.x, rim[i].y, lo_a.z), n)
	# (the shell's two front edges)
	for end: int in [0, path.size() - 1]:
		var e := path[end]
		var inward := Vector3(signf(x - e.x) * 0.035, 0, 0)
		g.quad(e + Vector3(0, low, 0), e + inward + Vector3(0, low, 0), e + inward + Vector3(0, rim[end].y, 0), e + Vector3(0, rim[end].y, 0), Vector3.BACK)
	var rolled := PackedVector3Array()
	for p in rim:
		rolled.append(p + (Vector3(x, p.y, -0.01) - p).normalized() * 0.0175)
	g.pipe(rolled, 0.022, 8, false, true)
	# the bar across the front and the strap up to it between the legs
	g.pipe(_bent([Vector3(x - 0.18, 0.77, 0.03), Vector3(x - 0.12, 0.775, 0.15), Vector3(x, 0.78, 0.165), Vector3(x + 0.12, 0.775, 0.15), Vector3(x + 0.18, 0.77, 0.03)], 0.06, 4), 0.026, 8, false, true)
	g.pipe(PackedVector3Array([Vector3(x, low + 0.01, 0.105), Vector3(x, 0.68, 0.14), Vector3(x, 0.765, 0.155)]), 0.033, 8, false, true)


## A flat outline (x, z) at height `y`.
static func _flat3(outline: PackedVector2Array, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in outline:
		out.append(Vector3(p.x, y, p.y))
	return out


# --- slide ----------------------------------------------------------------------------

## A tower slide running down along +x: a tower of four posts with a deck
## 1.2 m up, moulded side panels and a pitched roof, a ladder up its back
## (-x) with hand loops at the top, a bar over the chute to make children sit,
## and a stainless chute in coloured sides falling at 32 degrees to its
## run-out. `col` is the steel (see frame()), `roof` the moulded panels and
## roof (see panel()).
static func slide(k: BuildingKit, col: Color, roof: Color) -> void:
	var deck := 1.2
	var tx := -0.45
	var hp := 0.5
	var path := _chute_path(tx + hp, deck)
	var fr := frame(col)
	k.part(_part("play_slide_frame", func(g: Geo) -> void:
		for sx: float in [-hp, hp]:
			for sz: float in [-hp, hp]:
				g.rod(Vector3(tx + sx, -0.04, sz), Vector3(tx + sx, 2.52, sz), 0.057, 12)
			# rails between the posts under the deck and under the roof
			g.rod(Vector3(tx + sx, 0.35, -hp), Vector3(tx + sx, 0.35, hp), 0.03, 8, false)
			g.rod(Vector3(tx + sx, 2.46, -hp), Vector3(tx + sx, 2.46, hp), 0.03, 8, false)
		for sz: float in [-hp, hp]:
			g.rod(Vector3(tx - hp, deck - 0.06, sz), Vector3(tx + hp, deck - 0.06, sz), 0.03, 8, false)
		# the sit-down bar over the chute
		g.rod(Vector3(tx + hp, deck + 0.74, -hp), Vector3(tx + hp, deck + 0.74, hp), 0.03, 8, false)
		# the back's guard either side of the ladder
		for sz: float in [-1.0, 1.0]:
			for y: float in [deck + 0.35, deck + 0.7]:
				g.rod(Vector3(tx - hp, y, sz * hp), Vector3(tx - hp, y, sz * 0.27), 0.022, 8, false)
		# the ladder's stiles, carried up past the deck into hand loops
		var foot := Vector3(tx - hp - 0.62, 0.0, 0)
		for sz: float in [-0.25, 0.25]:
			g.pipe(_bent([foot + Vector3(-0.01, -0.02, sz), Vector3(tx - hp, deck, sz), Vector3(tx - hp + 0.08, deck + 0.68, sz),
				Vector3(tx - hp + 0.34, deck + 0.68, sz), Vector3(tx - hp + 0.36, deck, sz)], 0.12, 4), 0.026, 8)
		# the chute's legs, halfway down the slope and under the run-out
		var mid_slope := (path[7] + path[8]) * 0.5
		for p: Vector2 in [mid_slope, path[path.size() - 1] - Vector2(0.12, -0.003)]:
			for sz: float in [-0.19, 0.19]:
				g.rod(Vector3(p.x, -0.04, sz), Vector3(p.x, p.y - 0.06, sz), 0.03, 8, false)
			g.rod(Vector3(p.x, p.y - 0.08, -0.19), Vector3(p.x, p.y - 0.08, 0.19), 0.025, 8, false)
		g.rod(Vector3(tx - hp - 0.08, 2.86, 0), Vector3(tx + hp + 0.08, 2.86, 0), 0.04, 8)), fr[0], Transform3D.IDENTITY, fr[1])
	k.part(_part("play_slide_panels", func(g: Geo) -> void:
		for sz: float in [-1.0, 1.0]:
			# the side panel, a porthole cut through it with a moulded lip round
			# it on the outside
			g.holed(Vector3(tx, deck + 0.42, sz * hp), Vector2(2.0 * hp - 0.11, 0.78), 0.03, 0.16)
			# (its rim moulded round, thicker than the board)
			var w := hp - 0.075
			g.pipe(_bent([Vector3(tx - w, deck + 0.03, sz * hp), Vector3(tx - w, deck + 0.81, sz * hp), Vector3(tx + w, deck + 0.81, sz * hp),
				Vector3(tx + w, deck + 0.03, sz * hp), Vector3(tx - w, deck + 0.03, sz * hp)], 0.06, 2), 0.022, 5)
			var lip := PackedVector3Array()
			for i in 16:
				var a := TAU * i / 16.0
				lip.append(Vector3(tx + cos(a) * 0.175, deck + 0.42 + sin(a) * 0.175, sz * (hp + 0.018)))
			g.pipe(lip, 0.018, 6, true)
			# the front's guard either side of the chute
			g.box(Vector3(tx + hp, deck + 0.36, sz * 0.385), Vector3(0.03, 0.66, 0.2))
			# the roof, pitched to its ridge along x: a smooth moulding with its
			# rim turned down at the eaves and the gables and three rounded ribs
			# stiffening each side, so it has an edge to it rather than being a
			# lid
			var eave := Vector3(0, 2.48, sz * 0.68)
			var ridge := Vector3(0, 2.86, 0)
			var mid := (eave + ridge) * 0.5
			var slope := atan2(ridge.y - eave.y, absf(eave.z))
			var b := Basis(Vector3.RIGHT, slope * sz)
			var run := eave.distance_to(ridge) + 0.02
			g.box(Vector3(tx, mid.y, mid.z), Vector3(2.0 * hp + 0.24, 0.035, run), b)
			# (its edges rolled over into a moulded lip all round)
			g.rod(Vector3(tx - hp - 0.13, eave.y - 0.012, eave.z + sz * 0.012), Vector3(tx + hp + 0.13, eave.y - 0.012, eave.z + sz * 0.012), 0.03, 8)
			for ex: float in [-1.0, 1.0]:
				g.rod(Vector3(tx + ex * (hp + 0.12), eave.y - 0.012, eave.z + sz * 0.012), Vector3(tx + ex * (hp + 0.12), ridge.y - 0.01, 0.0), 0.026, 8)
			# three rounded ribs moulded in down each slope
			for rx: float in [-0.3, 0.0, 0.3]:
				var up := b * Vector3.UP * 0.02
				g.rod(Vector3(tx + rx, eave.y, eave.z) + up * 1.4, Vector3(tx + rx, ridge.y, 0.0) + up * 1.4, 0.026, 6)
		# the fascia along the deck's sides (its ends are the ladder's and
		# the chute's)
		for sz: float in [-1.0, 1.0]:
			g.box(Vector3(tx, deck - 0.07, sz * (hp + 0.02)), Vector3(2.0 * hp + 0.06, 0.14, 0.025))
		# the cap along the ridge
		g.rod(Vector3(tx - hp - 0.12, 2.875, 0), Vector3(tx + hp + 0.12, 2.875, 0), 0.05, 8)), "hdpe", Transform3D.IDENTITY, panel(roof))
	k.box(Vector3(2.0 * hp + 0.04, 0.06, 2.0 * hp + 0.04), Vector3(tx, deck - 0.03, 0), "metal_dark", DECK)
	k.part(_part("play_slide_rungs", func(g: Geo) -> void:
		var foot := Vector3(tx - hp - 0.62, 0.0, 0)
		for i in 4:
			var p := foot.lerp(Vector3(tx - hp, deck, 0), (i + 1) / 5.0)
			g.rod(p + Vector3(0, 0, -0.25), p + Vector3(0, 0, 0.25), 0.018, 6, false)
		# the bolts that hold each side panel to its posts, through its corners
		for sz: float in [-1.0, 1.0]:
			for bx: float in [-1.0, 1.0]:
				for by: float in [-1.0, 1.0]:
					var at := Vector3(tx + bx * (hp - 0.075), deck + 0.42 + by * 0.33, sz * (hp + 0.015))
					g.rod(at, at + Vector3(0, 0, sz * 0.016), 0.021, 6)
					g.ball(at + Vector3(0, 0, sz * 0.016), 0.014, 6)), "galvanised", Transform3D.IDENTITY, STEEL, false)
	k.part(_part("play_slide_chute", func(g: Geo) -> void:
		g.sweep(path, PackedVector2Array([Vector2(-0.245, -0.014), Vector2(0.245, -0.014), Vector2(0.245, 0.0), Vector2(-0.245, 0.0)]))), "stainless", Transform3D.IDENTITY, STAINLESS)
	k.part(_part("play_slide_sides", func(g: Geo) -> void:
		for sz: float in [-1.0, 1.0]:
			g.sweep(path, PackedVector2Array([Vector2(sz * 0.245, -0.06), Vector2(sz * 0.28, -0.06), Vector2(sz * 0.28, 0.17), Vector2(sz * 0.245, 0.17)]))
			var lip := PackedVector3Array()
			for i in path.size():
				var t := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
				var p := path[i] + Vector2(-t.y, t.x) * 0.17
				lip.append(Vector3(p.x, p.y, sz * 0.2625))
			g.pipe(lip, 0.024, 8, false, true)), fr[0], Transform3D.IDENTITY, fr[1])


## Where a chute's bed runs (x, y) from the deck's edge at `x0`, `deck` up:
## a short flat to sit on, the drop at 32 degrees, the run-out nearly level
## a hand's height off the ground, the bends between rounded.
static func _chute_path(x0: float, deck: float) -> PackedVector2Array:
	var drop := deck - 0.33
	var run := drop / tan(deg_to_rad(32.0))
	var corners := [Vector3(x0, deck + 0.02, 0), Vector3(x0 + 0.3, deck + 0.02, 0), Vector3(x0 + 0.3 + run, 0.33, 0), Vector3(x0 + 0.3 + run + 0.52, 0.29, 0)]
	var out := PackedVector2Array()
	for p in _bent(corners, 0.3, 6):
		out.append(Vector2(p.x, p.y))
	return out


# --- climbing dome --------------------------------------------------------------------

## A climbing dome: a geodesic of 48 mm tube on a circle 2.3 m across, its
## joints in cast hubs, a few of its triangles filled with moulded panels
## to climb on (in a colour from the kit's generator). `col` is the steel
## (see frame()).
static func climber(k: BuildingKit, col: Color) -> void:
	var r := 1.12
	var tall := 1.22
	var fr := frame(col)
	var net := _geodesic()
	var verts: PackedVector3Array = net[0]
	var edges: Array = net[1]
	var faces: Array = net[2]
	k.part(_part("play_dome_frame", func(g: Geo) -> void:
		for e: Vector2i in edges:
			g.rod(_dome_at(verts[e.x], r, tall), _dome_at(verts[e.y], r, tall), 0.025, 8, false)
		for p in verts:
			g.ball(_dome_at(p, r, tall), 0.042, 8)), fr[0], Transform3D.IDENTITY, fr[1])
	var board: Color = PANELS[k.rng.randi() % PANELS.size()]
	var steel: Color = fr[1]
	if Vector3(board.r - steel.r, board.g - steel.g, board.b - steel.b).length() < 0.2:
		board = PANELS[(PANELS.find(board) + 1) % PANELS.size()]
	k.part(_part("play_dome_panels", func(g: Geo) -> void:
		for i in faces.size():
			if i % 9 != 2:
				continue
			var f: Vector3i = faces[i]
			var a := _dome_at(verts[f.x], r, tall)
			var b := _dome_at(verts[f.y], r, tall)
			var c := _dome_at(verts[f.z], r, tall)
			var mid := (a + b + c) / 3.0
			g.slab(PackedVector3Array([mid.lerp(a, 0.78), mid.lerp(b, 0.78), mid.lerp(c, 0.78)]), 0.025)), "hdpe", Transform3D.IDENTITY, board)


static func _dome_at(u: Vector3, r: float, tall: float) -> Vector3:
	return Vector3(u.x * r, u.y * tall, u.z * r)


## A geodesic hemisphere (a twice-divided icosahedron, a vertex at the top,
## cut at its equator) on the unit sphere: [vertices, edges, faces].
static func _geodesic() -> Array:
	var cached: Variant = _made.get("geodesic")
	if cached != null:
		return cached
	var g := (1.0 + sqrt(5.0)) * 0.5
	var ico := [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g),
		Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var tris := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	# (turned so a vertex is at the top: then the midpoints between the two
	# rings of five lie on the equator, and the cut is clean)
	var up := Basis(Quaternion((ico[0] as Vector3).normalized(), Vector3.UP))
	var pts := PackedVector3Array()
	for p: Vector3 in ico:
		pts.append(up * p.normalized())
	var mids := {}
	var fine: Array[Vector3i] = []
	for t: Array in tris:
		var m := []
		for e in 3:
			var a: int = t[e]
			var b: int = t[(e + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not mids.has(key):
				mids[key] = pts.size()
				pts.append(((pts[a] + pts[b]) * 0.5).normalized())
			m.append(mids[key])
		fine.append(Vector3i(t[0], m[0], m[2]))
		fine.append(Vector3i(t[1], m[1], m[0]))
		fine.append(Vector3i(t[2], m[2], m[1]))
		fine.append(Vector3i(m[0], m[1], m[2]))
	var keep: Array[Vector3i] = []
	for f in fine:
		if pts[f.x].y > -0.01 and pts[f.y].y > -0.01 and pts[f.z].y > -0.01:
			keep.append(f)
	# renumber the kept vertices, and list each edge once
	var index := {}
	var verts := PackedVector3Array()
	var faces: Array[Vector3i] = []
	var seen := {}
	var edges: Array[Vector2i] = []
	for f in keep:
		var ids := Vector3i.ZERO
		for c in 3:
			var old: int = f[c]
			if not index.has(old):
				index[old] = verts.size()
				var p := pts[old]
				verts.append(Vector3(p.x, maxf(p.y, 0.0), p.z))
			ids[c] = index[old]
		faces.append(ids)
		for c in 3:
			var key := Vector2i(mini(ids[c], ids[(c + 1) % 3]), maxi(ids[c], ids[(c + 1) % 3]))
			if not seen.has(key):
				seen[key] = true
				edges.append(key)
	var out := [verts, edges, faces]
	_made["geodesic"] = out
	return out


# --- seesaw ---------------------------------------------------------------------------

## A seesaw along x: a beam of box-section steel on a pivot frame, a moulded
## seat and a hoop handle at each end, and under each seat a tyre half sunk
## in the ground for that end to come down on. It rests with its -x end down.
## `col` is the beam's paint (see frame()).
static func seesaw(k: BuildingKit, col: Color) -> void:
	var fr := frame(col)
	var seat_x := 1.38
	var pivot := 0.6
	var tyre := 0.28
	# (the low end's beam lies on its tyre)
	var tilt := atan2(pivot - (tyre + 0.05), seat_x)
	# (the pivot's footing: a concrete plinth standing a hand above the
	# rubber, its steel base plate bolted down on it)
	k.part(_part("play_seesaw_footing", func(g: Geo) -> void:
		g.box(Vector3(0, 0.03, 0), Vector3(0.58, 0.14, 0.48))), "curbstone", Transform3D.IDENTITY, Color(0.6, 0.59, 0.56))
	k.part(_part("play_seesaw_pivot", func(g: Geo) -> void:
		g.box(Vector3(0, 0.11, 0), Vector3(0.48, 0.02, 0.38))
		for sz: float in [-0.13, 0.13]:
			for sx: float in [-0.22, 0.22]:
				g.rod(Vector3(sx, 0.11, sz), Vector3(0, pivot - 0.04, sz), 0.035, 8, false)
		g.rod(Vector3(0, pivot - 0.04, -0.17), Vector3(0, pivot - 0.04, 0.17), 0.055, 10)), "metal_dark", Transform3D.IDENTITY, Color(0.24, 0.25, 0.26))
	var beam := k.at_point(Vector3(0, pivot, 0), Vector3(0, 0, tilt))
	beam.part(_part("play_seesaw_beam", func(g: Geo) -> void:
		# box-section steel, its ends rounded off
		g.box(Vector3.ZERO, Vector3(3.0, 0.1, 0.2))
		for sx: float in [-1.0, 1.0]:
			g.rod(Vector3(sx * 1.5, 0, -0.1), Vector3(sx * 1.5, 0, 0.1), 0.05, 10)), fr[0], Transform3D.IDENTITY, fr[1])
	beam.part(_part("play_seesaw_handles", func(g: Geo) -> void:
		for sx: float in [-1.0, 1.0]:
			var x := sx * (seat_x - 0.3)
			g.pipe(_bent([Vector3(x, 0.03, -0.12), Vector3(x, 0.34, -0.12), Vector3(x, 0.34, 0.12), Vector3(x, 0.03, 0.12)], 0.07, 4), 0.019, 8)
		# the bearing block the beam turns in
		g.box(Vector3(0, -0.07, 0), Vector3(0.22, 0.06, 0.24))), "galvanised", Transform3D.IDENTITY, STEEL)
	beam.part(_part("play_seesaw_seats", func(g: Geo) -> void:
		# moulded rubber seats: a dished pan curling up at the end into a back
		var section := PackedVector2Array([Vector2(-0.15, -0.016), Vector2(0.15, -0.016), Vector2(0.162, 0.0), Vector2(0.15, 0.016),
			Vector2(-0.15, 0.016), Vector2(-0.162, 0.0)])
		for sx: float in [-1.0, 1.0]:
			var pan := PackedVector2Array()
			for p in _bent([Vector3(seat_x - 0.17, 0.075, 0), Vector3(seat_x + 0.1, 0.066, 0), Vector3(seat_x + 0.17, 0.12, 0), Vector3(seat_x + 0.185, 0.25, 0)], 0.07, 4):
				pan.append(Vector2(p.x * sx, p.y))
			g.sweep(pan, section)), "rubber", Transform3D.IDENTITY, RUBBER)
	k.part(_part("play_seesaw_tyres", func(g: Geo) -> void:
		# (only what shows above the ground, the rest sunk in it: an arch of
		# old car tyre, its sidewalls bulging a little from the bead round
		# the hole to the shoulders, a band of tread blocks round the crown
		# in two staggered rows, and the moulded rib along each sidewall)
		var section := PackedVector2Array([Vector2(0.07, 0.055), Vector2(0.085, 0.03), Vector2(0.096, -0.005), Vector2(0.09, -0.035),
			Vector2(0.072, -0.052), Vector2(-0.072, -0.052), Vector2(-0.09, -0.035), Vector2(-0.096, -0.005), Vector2(-0.085, 0.03), Vector2(-0.07, 0.055)])
		for sx: float in [-1.0, 1.0]:
			var arc := PackedVector2Array()
			for i in 15:
				var a := lerpf(-0.1, PI + 0.1, i / 14.0)
				arc.append(Vector2(sx * seat_x + cos(a) * (tyre - 0.055), sin(a) * (tyre - 0.055)))
			g.sweep(arc, section)
			for i in 16:
				var a := lerpf(0.02, PI - 0.02, (i + 0.5) / 16.0)
				var out := Vector3(cos(a), sin(a), 0)
				var lug := Basis(Vector3(-sin(a), cos(a), 0), out, Vector3.BACK)
				g.box(Vector3(sx * seat_x, 0, 0) + out * (tyre + 0.003) + Vector3(0, 0, 0.038 if i % 2 == 0 else -0.038), Vector3(0.034, 0.014, 0.062), lug)
			for sz: float in [-1.0, 1.0]:
				var rib := PackedVector3Array()
				for i in 11:
					var a := lerpf(-0.05, PI + 0.05, i / 10.0)
					rib.append(Vector3(sx * seat_x + cos(a) * 0.238, sin(a) * 0.238, sz * 0.096))
				g.pipe(rib, 0.0045, 4)), "rubber", Transform3D.IDENTITY, Color(0.13, 0.13, 0.125))


# --- sandpit --------------------------------------------------------------------------

## A sandpit 2.8 m square: kerbs of timber sleepers (gone grey-brown in the
## weather) with a seat board round them and a corner seat across each
## corner, the sand raked about and dug
## (one of a few ways, from the kit's generator), a castle or two turned out
## of the bucket, and the bucket and spade left in it.
static func sandpit(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	k.part(_part("play_sandpit_frame", func(g: Geo) -> void:
		for side in 4:
			var b := Basis(Vector3.UP, side * PI * 0.5)
			g.box(b * Vector3(0, 0.12, 1.34), Vector3(2.8, 0.24, 0.12), b)
			g.box(b * Vector3(-0.07, 0.258, 1.26), Vector3(2.66, 0.036, 0.28), b)
			# a corner seat across the corner
			g.slab(PackedVector3Array([b * Vector3(1.12, 0.262, 1.12), b * Vector3(0.62, 0.262, 1.12), b * Vector3(1.12, 0.262, 0.62)]), 0.034)), "wood", Transform3D.IDENTITY, Color(0.41, 0.35, 0.28))
	var layout := rng.randi() % 4
	k.part(_part("play_sand|%d" % layout, func(g: Geo) -> void:
		_sand(g, layout, false)), "earth", Transform3D.IDENTITY, SAND)
	# (the hole dug down to the damp sand, darker)
	k.part(_part("play_sand_damp|%d" % layout, func(g: Geo) -> void:
		_sand(g, layout, true)), "earth", Transform3D.IDENTITY, DAMP_SAND.darkened(0.12))
	var spots := _sand_spots(layout)
	for i in spots.size() - 1:
		var p: Vector3 = spots[i]
		p.y = _sand_y(layout, p.x, p.z)
		k.cyl(0.075, 0.1, 0.13, p + Vector3(0, 0.055, 0), "earth", DAMP_SAND, Vector3.ZERO, 10, false)
		k.cyl(0.04, 0.055, 0.06, p + Vector3(0, 0.14, 0), "earth", DAMP_SAND, Vector3.ZERO, 8, false)
	var toy: Color = [Color(0.8, 0.24, 0.17), Color(0.24, 0.45, 0.74), Color(0.88, 0.72, 0.22), Color(0.32, 0.6, 0.32)][rng.randi() % 4]
	var bp: Vector3 = spots[spots.size() - 1]
	bp.y = _sand_y(layout, bp.x, bp.z)
	# the bucket, on its side, and its spade stuck in the sand by it
	k.cyl(0.085, 0.065, 0.15, bp + Vector3(0, 0.08, 0), "paint", toy, Vector3(0, rng.randf() * TAU, PI * 0.5), 10, false)
	var sp := bp + Vector3(0.28, 0, 0.12)
	sp.y = _sand_y(layout, sp.x, sp.z)
	# (its blade a third of the way into the sand, its handle on up from it)
	var lean := Vector3(0.35, 0.5, 0)
	var up := Basis.from_euler(lean) * Vector3.UP
	k.box(Vector3(0.11, 0.13, 0.012), sp + up * 0.02, "paint", toy.darkened(0.25), lean, false)
	k.cyl(0.012, 0.012, 0.3, sp + up * 0.235, "paint", toy.darkened(0.25), lean, 6, false)


## Where the castles stand in a layout, and (last) where the bucket lies.
static func _sand_spots(layout: int) -> Array:
	return [[Vector3(0.45, 0, -0.35), Vector3(0.62, 0, -0.1), Vector3(-0.5, 0, 0.55)],
		[Vector3(-0.4, 0, -0.5), Vector3(0.55, 0, 0.45)],
		[Vector3(0.1, 0, 0.6), Vector3(-0.55, 0, -0.3)],
		[Vector3(-0.6, 0, 0.1), Vector3(-0.35, 0, 0.3), Vector3(0.5, 0, -0.55)]][layout]


## The sand's height at (x, z) in a layout: raked level a hand under the
## seat boards, kicked up into the corners, a heap where a hole was dug.
static func _sand_y(layout: int, x: float, z: float) -> float:
	var h := 0.16 + 0.012 * sin(x * 3.1 + layout) * cos(z * 2.7 - layout)
	# scuffed lumpy everywhere, and kicked against the kerbs
	h += 0.012 * (_vn(Vector2(x, z) * 8.5 + Vector2(layout * 7.0, 3.0)) - 0.5)
	h += 0.03 * maxf(0.0, maxf(absf(x), absf(z)) - 0.9)
	# footprints: a heel and a sole pressed in, the sand pushed up round them
	for f: Vector4 in _footprints(layout):
		var q := Vector2(x - f.x, z - f.y).rotated(-f.z)
		var e := (q.x * q.x) / (0.06 * 0.06) + (q.y * q.y) / (0.04 * 0.04)
		if e < 2.5:
			h += -0.014 * exp(-e * 1.6) + 0.004 * exp(-(e - 1.4) * (e - 1.4) * 3.0)
	var hole: Vector2 = _DIGS[layout][0]
	var heap: Vector2 = _DIGS[layout][1]
	h -= 0.1 * exp(-Vector2(x, z).distance_squared_to(hole) / 0.05)
	h += 0.12 * exp(-Vector2(x, z).distance_squared_to(heap) / 0.08)
	return h


## Where each layout's hole was dug, and the heap beside it.
const _DIGS := [[Vector2(-0.3, 0.2), Vector2(0.25, 0.5)], [Vector2(0.4, -0.2), Vector2(-0.1, 0.25)],
	[Vector2(-0.4, 0.35), Vector2(0.45, -0.4)], [Vector2(0.35, 0.4), Vector2(0.4, -0.1)]]


## Where a layout's footprints are: (x, z, which way the foot pointed, -)
## from a generator seeded from the layout, so the sand's the same each time.
static func _footprints(layout: int) -> Array[Vector4]:
	var key := "play_steps|%d" % layout
	if _made.has(key):
		return _made[key]
	var r := RandomNumberGenerator.new()
	r.seed = 0x5a4d + layout
	var out: Array[Vector4] = []
	for walk in 3:
		var at := Vector2(r.randf_range(-0.9, 0.9), r.randf_range(-0.9, 0.9))
		var way := r.randf() * TAU
		for step in 4:
			var side := Vector2(cos(way + PI * 0.5), sin(way + PI * 0.5)) * (0.06 if step % 2 == 0 else -0.06)
			var p := at + Vector2(cos(way), sin(way)) * 0.26 * step + side
			if absf(p.x) < 1.15 and absf(p.y) < 1.15:
				out.append(Vector4(p.x, p.y, way, 0.0))
	_made[key] = out
	return out


## The sand: a grid of corners every 12 cm or so inside the kerbs shaped by
## _sand_y, its normals from the corners round each (steepened a little, so
## its scuffs and prints catch the light as sand's crisp little slopes do);
## the cells in the dug hole (`damp`) or the rest.
static func _sand(g: Geo, layout: int, damp: bool) -> void:
	var cells := 22
	var half := 1.28
	var step := half * 2.0 / cells
	var ys := PackedFloat32Array()
	for j in cells + 1:
		for i in cells + 1:
			ys.append(_sand_y(layout, -half + i * step, -half + j * step))
	var at := func(i: int, j: int) -> Vector3:
		return Vector3(-half + i * step, ys[j * (cells + 1) + i], -half + j * step)
	var normal := func(i: int, j: int) -> Vector3:
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, cells)
		var j0 := maxi(j - 1, 0)
		var j1 := mini(j + 1, cells)
		var dx := (ys[j * (cells + 1) + i1] - ys[j * (cells + 1) + i0]) / ((i1 - i0) * step)
		var dz := (ys[j1 * (cells + 1) + i] - ys[j0 * (cells + 1) + i]) / ((j1 - j0) * step)
		return Vector3(-dx * 2.2, 1.0, -dz * 2.2).normalized()
	var ns: Array[Vector3] = []
	for j in cells + 1:
		for i in cells + 1:
			ns.append(normal.call(i, j))
	var hole: Vector2 = _DIGS[layout][0]
	for i in cells:
		for j in cells:
			if (Vector2(-half + (i + 0.5) * step, -half + (j + 0.5) * step).distance_to(hole) < 0.24) != damp:
				continue
			var a: Vector3 = at.call(i, j)
			var b: Vector3 = at.call(i + 1, j)
			var c: Vector3 = at.call(i + 1, j + 1)
			var d: Vector3 = at.call(i, j + 1)
			var w := cells + 1
			g.tri(a, b, c, ns[j * w + i], ns[j * w + i + 1], ns[(j + 1) * w + i + 1])
			g.tri(a, c, d, ns[j * w + i], ns[(j + 1) * w + i + 1], ns[(j + 1) * w + i])


# --- roundabout -----------------------------------------------------------------------

## A roundabout: a disc 1.9 m across a hand's height off the ground on its
## bearing, its steel deck plates painted the blue that wears best (a shade
## apart, plate by plate, whatever colours the rest of the playground is:
## `_cols` is kept for the callers) and chipped back to the zinc where feet
## go, inside a galvanised rim, a skirt under it so no foot goes beneath,
## and the grab rails: six arms out from the hub, each bent down to the
## deck, tied by a ring.
static func roundabout(k: BuildingKit, _cols: Array) -> void:
	var deck := 0.25
	k.cyl(0.2, 0.24, 0.16, Vector3(0, 0.08, 0), "metal_dark", Color(0.18, 0.18, 0.18), Vector3.ZERO, 10, false)
	k.cyl(0.95, 0.86, 0.15, Vector3(0, deck - 0.1, 0), "galvanised", STEEL.darkened(0.15), Vector3.ZERO, 28)
	for half in 2:
		k.part(_part("play_disc|%d" % half, func(g: Geo) -> void:
			for s in 6:
				if s % 2 != half:
					continue
				var a0 := TAU * s / 6.0
				var a1 := TAU * (s + 1) / 6.0
				var outline := PackedVector3Array([Vector3(0, deck, 0)])
				for i in 7:
					var a := lerpf(a0, a1, i / 6.0)
					outline.append(Vector3(cos(a) * 0.93, deck, sin(a) * 0.93))
				g.slab(outline, 0.03)), "powder_coat", Transform3D.IDENTITY, FRAME_BLUE.darkened(0.1 * half))
	k.part(_part("play_disc_rails", func(g: Geo) -> void:
		# the hub, the arms and the ring
		g.rod(Vector3(0, deck, 0), Vector3(0, deck + 0.7, 0), 0.06, 10, false)
		g.ball(Vector3(0, deck + 0.7, 0), 0.075, 10)
		var ring := PackedVector3Array()
		for i in 30:
			var a := TAU * i / 30.0
			ring.append(Vector3(cos(a) * 0.74, deck + 0.42, sin(a) * 0.74))
		g.pipe(ring, 0.02, 8, true)
		for i in 6:
			var a := TAU * (i + 0.5) / 6.0
			var out := Vector3(cos(a), 0, sin(a))
			g.pipe(_bent([Vector3(0, deck + 0.66, 0), out * 0.62 + Vector3(0, deck + 0.66, 0), out * 0.74 + Vector3(0, deck + 0.5, 0), out * 0.74 + Vector3(0, deck, 0)], 0.1, 5), 0.021, 8)
			# the steel strip along each joint between the segments
			var b := TAU * i / 6.0
			g.box(Vector3(cos(b) * 0.47, deck + 0.017, sin(b) * 0.47), Vector3(0.9, 0.006, 0.05), Basis(Vector3.UP, -b))
		var rim := PackedVector3Array()
		for i in 40:
			var a := TAU * i / 40.0
			rim.append(Vector3(cos(a) * 0.94, deck, sin(a) * 0.94))
		g.pipe(rim, 0.025, 6, true)), "galvanised", Transform3D.IDENTITY, STEEL)


# --- spring riders --------------------------------------------------------------------

## A spring rider facing +x, as most councils' are: an animal (a horse when
## `variant` is even, a duck when odd) cut twice from 19 mm polyethylene
## board, its edges routed round, the two boards a hand apart either side of
## a seat block and the block the spring bolts to, a rubber pad on the seat;
## a steel bar through the head with rubber grips to hold, another through
## the body to rest the feet on; on one heavy coil spring, painted, on a
## plate in the ground. Its colours from `rng`, faded as the rest.
static func spring_rider(k: BuildingKit, variant: int, rng: RandomNumberGenerator) -> void:
	var duck := variant % 2 == 1
	var pick := 0 if duck else rng.randi() % PANELS.size()
	var body: Color = PANELS[pick]
	var block: Color = PANELS[(pick + 1 + rng.randi() % (PANELS.size() - 1)) % PANELS.size()]
	var coil: Color = [FRAME_RED, FRAME_BLUE, FRAME_GREEN][rng.randi() % 3]
	var handle := Vector2(0.24, 0.87) if duck else Vector2(0.4, 0.96)
	var eye := Vector2(0.33, 1.0) if duck else Vector2(0.52, 1.0)
	var seat := 0.74 if duck else 0.775
	# (the inlays let into each face, a hair proud of it)
	var faces: Array[float] = [-0.0735, 0.0735]
	# (two-colour board: its core shows dark round every routed edge)
	k.part(_part("play_rider_duck" if duck else "play_rider_horse", func(g: Geo) -> void:
		var outline := _smooth(_DUCK if duck else _HORSE, 4)
		for sz: float in [-1.0, 1.0]:
			g.board(outline, 0.025, sz * 0.06, false)), "hdpe", Transform3D.IDENTITY, body)
	k.part(_part("play_rider_edges|%s" % duck, func(g: Geo) -> void:
		var outline := _smooth(_DUCK if duck else _HORSE, 4)
		for sz: float in [-1.0, 1.0]:
			g.board(outline, 0.025, sz * 0.06, true, false)), "hdpe", Transform3D.IDENTITY, Color(0.2, 0.2, 0.19))
	k.part(_part("play_rider_blocks|%s" % duck, func(g: Geo) -> void:
		g.box(Vector3(-0.06, seat - 0.035, 0), Vector3(0.3, 0.07, 0.11))
		g.box(Vector3(0.0, 0.49, 0), Vector3(0.3, 0.08, 0.1))
		for z in faces:
			g.inlay(_smooth(_DUCK_WING if duck else _HORSE_SADDLE, 2), z)), "hdpe", Transform3D.IDENTITY, block)
	if duck:
		k.part(_part("play_rider_beak", func(g: Geo) -> void:
			g.board(_smooth(_BEAK, 2), 0.1, 0.0)), "hdpe", Transform3D.IDENTITY, Color(0.82, 0.5, 0.16))
	k.part(_part("play_rider_whites|%s" % duck, func(g: Geo) -> void:
		var disc := PackedVector2Array()
		for i in 10:
			disc.append(eye + Vector2(cos(TAU * i / 10.0), sin(TAU * i / 10.0)) * 0.032)
		for z in faces:
			g.inlay(disc, z)), "hdpe", Transform3D.IDENTITY, Color(0.82, 0.81, 0.76))
	if not duck:
		k.part(_part("play_rider_mane", func(g: Geo) -> void:
			for patch: Array in _HORSE_DARK:
				for z in faces:
					g.inlay(_smooth(patch, 2), z)), "hdpe", Transform3D.IDENTITY, Color(0.24, 0.19, 0.15))
	k.part(_part("play_rider_seat|%s" % duck, func(g: Geo) -> void:
		# the pad on the seat, the eyes, and the grips on the bar
		g.box(Vector3(-0.06, seat + 0.012, 0), Vector3(0.27, 0.03, 0.16))
		g.rod(Vector3(eye.x, eye.y, -0.079), Vector3(eye.x, eye.y, 0.079), 0.015, 8)
		for sz: float in [-1.0, 1.0]:
			g.rod(Vector3(handle.x, handle.y, sz * 0.088), Vector3(handle.x, handle.y, sz * 0.165), 0.022, 8)
			# (and the footrests' rubber pegs)
			g.rod(Vector3(0.1, 0.54, sz * 0.11), Vector3(0.1, 0.54, sz * 0.18), 0.022, 8)), "rubber", Transform3D.IDENTITY, RUBBER, false)
	k.part(_part("play_rider_handles|%s" % duck, func(g: Geo) -> void:
		g.rod(Vector3(handle.x, handle.y, -0.17), Vector3(handle.x, handle.y, 0.17), 0.014, 8)
		g.rod(Vector3(0.1, 0.54, -0.18), Vector3(0.1, 0.54, 0.18), 0.016, 8)
		g.box(Vector3(0, 0.445, 0), Vector3(0.28, 0.02, 0.24))), "galvanised", Transform3D.IDENTITY, STEEL)
	k.part(_part("play_rider_spring", func(g: Geo) -> void:
		# (six and a half turns of 24 mm bar, a hand apart, its ends ground flat)
		var helix := PackedVector3Array()
		for i in 66:
			var t := i / 65.0
			var a := TAU * 6.5 * t
			helix.append(Vector3(cos(a) * 0.105, 0.06 + 0.37 * clampf(t * 1.08 - 0.04, 0.0, 1.0), sin(a) * 0.105))
		g.pipe(helix, 0.012, 5, false, true)), "powder_coat", Transform3D.IDENTITY, coil)
	k.cyl(0.15, 0.17, 0.05, Vector3(0, 0.025, 0), "metal_dark", Color(0.22, 0.22, 0.22), Vector3.ZERO, 12, false)


## A closed outline smoothed through `points` (a Catmull-Rom curve, `steps`
## to a span), counter-clockwise.
static func _smooth(points: Array, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := points.size()
	var area := 0.0
	for i in count:
		var p0: Vector2 = points[(i - 1 + count) % count]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[(i + 1) % count]
		var p3: Vector2 = points[(i + 2) % count]
		area += p1.cross(p2)
		for s in steps:
			var t := float(s) / steps
			out.append(0.5 * (p1 * 2.0 + (p2 - p0) * t + (p0 * 2.0 - p1 * 5.0 + p2 * 4.0 - p3) * t * t + (p1 * 3.0 - p0 - p2 * 3.0 + p3) * t * t * t))
	if area < 0.0:
		out.reverse()
	return out


## A horse's profile, nose to +x: the long face from the muzzle up to the
## forehead, a pricked ear, the mane in tufts down the arched neck to the
## withers, the dip in the back the seat sits
## in, the croup, the tail swept back, the hind leg thrown back to its hoof,
## the belly, the foreleg reaching forward to its hoof, the chest, the throat
## and jaw.
const _HORSE := [Vector2(0.69, 0.84), Vector2(0.73, 0.88), Vector2(0.72, 0.93), Vector2(0.63, 1.0), Vector2(0.52, 1.07),
	Vector2(0.48, 1.1), Vector2(0.47, 1.21), Vector2(0.42, 1.12), Vector2(0.38, 1.12), Vector2(0.35, 1.08), Vector2(0.33, 1.1),
	Vector2(0.29, 1.03), Vector2(0.26, 1.04), Vector2(0.22, 0.95), Vector2(0.19, 0.95), Vector2(0.14, 0.85), Vector2(0.08, 0.8),
	Vector2(-0.1, 0.78), Vector2(-0.25, 0.8), Vector2(-0.37, 0.81), Vector2(-0.43, 0.79), Vector2(-0.51, 0.73), Vector2(-0.55, 0.58),
	Vector2(-0.49, 0.64), Vector2(-0.42, 0.68), Vector2(-0.43, 0.57), Vector2(-0.5, 0.42), Vector2(-0.44, 0.37), Vector2(-0.33, 0.47),
	Vector2(-0.22, 0.48), Vector2(0.12, 0.48), Vector2(0.19, 0.45), Vector2(0.29, 0.37), Vector2(0.37, 0.4), Vector2(0.31, 0.55),
	Vector2(0.37, 0.67), Vector2(0.43, 0.8), Vector2(0.5, 0.83), Vector2(0.58, 0.81), Vector2(0.64, 0.81)]

## The horse's inlays, layers of board in a second colour let into each
## face: its mane, its tail, its hooves and its muzzle (dark), and its saddle
## (in the seat block's colour).
const _HORSE_DARK := [[Vector2(0.4, 1.1), Vector2(0.33, 1.07), Vector2(0.27, 1.0), Vector2(0.2, 0.92), Vector2(0.15, 0.84), Vector2(0.21, 0.85), Vector2(0.28, 0.92), Vector2(0.35, 1.0), Vector2(0.42, 1.05)],
	[Vector2(-0.44, 0.775), Vector2(-0.5, 0.725), Vector2(-0.535, 0.6), Vector2(-0.49, 0.65), Vector2(-0.45, 0.7)],
	[Vector2(-0.49, 0.42), Vector2(-0.445, 0.38), Vector2(-0.4, 0.41), Vector2(-0.44, 0.45)],
	[Vector2(0.29, 0.385), Vector2(0.36, 0.405), Vector2(0.35, 0.44), Vector2(0.3, 0.43)],
	[Vector2(0.64, 0.825), Vector2(0.7, 0.85), Vector2(0.71, 0.91), Vector2(0.66, 0.93)]]
const _HORSE_SADDLE := [Vector2(-0.2, 0.79), Vector2(0.06, 0.795), Vector2(0.1, 0.73), Vector2(0.03, 0.63), Vector2(-0.16, 0.63), Vector2(-0.23, 0.71)]
## The duck's wing, inlaid in the seat block's colour.
const _DUCK_WING := [Vector2(-0.32, 0.7), Vector2(-0.06, 0.71), Vector2(0.08, 0.64), Vector2(-0.04, 0.56), Vector2(-0.26, 0.58)]

## A duck's: the breast, the neck up to the head (the beak goes on at the
## front, _BEAK), the crown, the nape, the seat in its back, the tail cocked
## up, the belly.
const _DUCK := [Vector2(0.24, 0.5), Vector2(0.32, 0.62), Vector2(0.31, 0.76), Vector2(0.33, 0.86), Vector2(0.4, 0.91),
	Vector2(0.43, 0.97), Vector2(0.39, 1.06), Vector2(0.29, 1.09), Vector2(0.19, 1.03), Vector2(0.16, 0.92), Vector2(0.13, 0.8),
	Vector2(0.03, 0.745), Vector2(-0.14, 0.735), Vector2(-0.3, 0.76), Vector2(-0.44, 0.85), Vector2(-0.52, 0.9), Vector2(-0.5, 0.78),
	Vector2(-0.42, 0.62), Vector2(-0.28, 0.5), Vector2(0.0, 0.45)]

const _BEAK := [Vector2(0.37, 0.905), Vector2(0.47, 0.885), Vector2(0.57, 0.9), Vector2(0.585, 0.94), Vector2(0.5, 0.97), Vector2(0.4, 0.98)]


# --- surfacing ------------------------------------------------------------------------

## Wet-pour colours councils lay, as a few summers of sun leave them, each
## with the colour its zones (under the swings, the slide's foot, round the
## roundabout) are picked out in: green and terracotta, terracotta and
## green, green and slate blue. The greens a dusty sage (EPDM green bleaches
## pale and chalky, well clear of the grass round it), the terracotta a
## dusty pink-brown.
const POURS := [[Color(0.29, 0.385, 0.27), Color(0.44, 0.3, 0.245)], [Color(0.44, 0.3, 0.245), Color(0.29, 0.385, 0.27)],
	[Color(0.29, 0.385, 0.27), Color(0.28, 0.33, 0.37)]]
## The colours of the dead leaves blown in: brown, ochre, rust.
const LEAVES := [Color(0.45, 0.31, 0.17), Color(0.66, 0.5, 0.22), Color(0.52, 0.27, 0.14)]
const LITTER := Color(0.17, 0.14, 0.1)  # dead leaves and grit blown against the edging
const MOSS := Color(0.15, 0.18, 0.11)  # along the back, where the railings' shade keeps it damp
const SPILT := Color(0.55, 0.49, 0.37)  # sand kicked out of the sandpit
const TROD := Color(0.3, 0.29, 0.26)  # the dust and dirt shoes carry in, ground into the coat
const POUR_TOP := 0.04  # the rubber's top over the ground: 40 mm, laid on a stone base

## Where children wear the floor round each piece, in its own frame (x, z):
## [from, to, reach, how hard] for a patch along a line, or with the reach
## below zero a ring round `from`, `to.x` its radius. Under a swing seat
## (where feet drag at the bottom of every swing), at a slide's run-out and
## its ladder's foot, round the dome and the roundabout (run round pushing
## it), either side of the seesaw's tyres, round a spring rider.
const _WEAR := {
	"swing": [[Vector2(-0.8, -0.5), Vector2(-0.8, 0.5), 0.45, 1.3], [Vector2(0.8, -0.5), Vector2(0.8, 0.5), 0.45, 1.3],
		[Vector2(-0.8, -1.35), Vector2(-0.8, 1.35), 0.75, 0.62], [Vector2(0.8, -1.35), Vector2(0.8, 1.35), 0.75, 0.62]],
	"slide": [[Vector2(2.25, 0), Vector2(2.8, 0), 0.55, 1.15], [Vector2(-1.85, 0), Vector2(-1.6, 0), 0.5, 0.8], [Vector2(-0.45, 0), Vector2(-0.45, 0), 0.75, 0.35]],
	"climber": [[Vector2.ZERO, Vector2(1.2, 0), -0.5, 0.7], [Vector2.ZERO, Vector2.ZERO, 0.75, 0.35]],
	"seesaw": [[Vector2(-1.65, 0), Vector2(-1.1, 0), 0.5, 1.0], [Vector2(1.1, 0), Vector2(1.65, 0), 0.5, 1.0]],
	"roundabout": [[Vector2.ZERO, Vector2(1.22, 0), -0.5, 1.2]],
	"spring_rider": [[Vector2(-0.12, 0), Vector2(0.12, 0), 0.6, 0.85]],
}
## The zones poured in the second colour, in each piece's own frame:
## [middle, half size, corner radius].
const _ZONES := {"swing": [Vector2.ZERO, Vector2(2.05, 2.3), 0.9], "slide": [Vector2(0.65, 0), Vector2(2.55, 1.1), 0.55],
	"roundabout": [Vector2.ZERO, Vector2(1.75, 1.75), 1.75]}


## A playground's floor on a lot `w` along the street (x) and `depth` into it
## (z): wet-pour rubber laid inside a precast concrete edging half a metre in
## from the railings, its zones picked out in a second colour, and what ten
## years of children did to it (see _pour). The council's notice stands just
## inside the gate. `layout` is where the equipment stands, in the lot's
## frame (TownGen.playground_layout), `side` whether into the lot runs along
## this kit's +z (1) or -z (-1).
static func surfacing(k: BuildingKit, w: float, depth: float, layout: Array, side: float, rng: RandomNumberGenerator) -> void:
	var pick := rng.randi() % POURS.size()
	# (in two playgrounds of three the hole one of the swing seats wore has
	# been patched with a square of new rubber)
	var patch: float = [0.0, -0.8, 0.8][rng.randi() % 3]
	var half := Vector2(w - 1.0, depth - 1.0) * 0.5
	k.part(_part("play_pour|%s|%s|%s|%d|%s|%d" % [w, depth, side, pick, patch, str(layout).hash()], func(g: Geo) -> void:
		_pour(g, w, depth, layout, side, POURS[pick], patch)), "rubber_crumb", Transform3D.IDENTITY, null, false)
	# the edging, 100 mm precast kerb, its top a finger proud of the rubber
	k.part(_part("play_edging|%s|%s" % [w, depth], func(g: Geo) -> void:
		for e: float in [-1.0, 1.0]:
			g.box(Vector3(0, POUR_TOP - 0.045, e * (half.y + 0.05)), Vector3(w - 0.8, 0.14, 0.1))
			g.box(Vector3(e * (half.x + 0.05), POUR_TOP - 0.045, 0), Vector3(0.1, 0.14, depth - 1.0))), "curbstone", Transform3D.IDENTITY, Color(0.6, 0.59, 0.56), false)
	# the dead leaves blown into the corners and along the edging, a part a
	# colour
	for shade in LEAVES.size():
		k.part(_part("play_leaves|%s|%s|%s|%d" % [w, depth, side, shade], func(g: Geo) -> void:
			_leaves(g, half, side, hash(Vector3(w, depth, side)), shade)), "plain", Transform3D.IDENTITY, LEAVES[shade], false)
	# sand kicked out over the sandpit's kerbs onto the rubber, in grains and
	# small scatters, thickest close to the kerb
	var pits := PackedVector2Array()
	for piece: Array in layout:
		if piece[0] == "sandbox":
			pits.append(piece[1])
	if not pits.is_empty():
		k.part(_part("play_spilt|%s|%s|%s|%d" % [w, depth, side, str(layout).hash()], func(g: Geo) -> void:
			_spilt(g, pits, half, side)), "earth", Transform3D.IDENTITY, SAND.darkened(0.15), false)
	# the notice on its post just inside the gate, facing the street
	var at := Vector2(1.75 if rng.randf() < 0.5 else -1.75, -half.y + 0.16)
	_notice(k.at_point(Vector3(at.x, 0, at.y * side), Vector3(0, PI if side > 0.0 else 0.0, 0)))


## The rubber: a base pour over the whole floor, a corner every 60 cm or so,
## and the zones laid in the second colour a few millimetres proud of it,
## each a rounded outline filled ring by ring. Every corner carries its own
## colour (_pour_at): the pour's, faded by the sun in broad patches, sand
## kicked out round the sandpit, leaves and grit blown against the edging,
## and in its alpha how far feet have worn it through to the black base.
## Where `patch` isn't 0 the swing seat that far along the beam has had its
## hole patched with a square of newer rubber, still dark and hardly worn.
static func _pour(g: Geo, w: float, depth: float, layout: Array, side: float, pour: Array, patch: float) -> void:
	var half := Vector2(w - 1.0, depth - 1.0) * 0.5
	var wear := PackedFloat32Array()
	var spill := PackedVector2Array()
	var zones := []
	for piece: Array in layout:
		var at: Vector2 = piece[1]
		var mode: String = piece[2]
		for s: Array in _WEAR.get(piece[0], []):
			var ring := float(s[2]) < 0.0
			_spot(wear, _lot(s[0], at, mode, side), s[1] if ring else _lot(s[1], at, mode, side), s[2], s[3])
		if piece[0] == "sandbox":
			spill.append(at)
		if _ZONES.has(piece[0]):
			var z: Array = _ZONES[piece[0]]
			var size: Vector2 = z[1]
			zones.append([_lot(z[0], at, mode, side), size if mode in ["d", ""] else Vector2(size.y, size.x), z[2], 0.0])
			if piece[0] == "swing" and patch != 0.0:
				var sq := Vector2(0.42, 0.72)
				zones.append([_lot(Vector2(patch, 0.0), at, mode, side), sq if mode in ["d", ""] else Vector2(sq.y, sq.x), 0.04, 1.0])
	# the ways feet take from the gate to each piece, grimed darker
	var paths := PackedFloat32Array()
	for piece: Array in layout:
		if piece[0] in ["swing", "slide", "roundabout", "climber", "seesaw", "sandbox"]:
			_spot(paths, Vector2(0, -half.y), piece[1], 0.85, 1.0)
	# the way in from the gate, and where feet go in front of the benches
	# (thinned, never through: see the rubber_crumb surface)
	_spot(wear, Vector2(0, -half.y), Vector2(0, -half.y + 2.4), 0.9, 0.3)
	for e: float in [-1.0, 1.0]:
		_spot(wear, Vector2(e * w * 0.25 - 0.7, -depth * 0.5 + 1.95), Vector2(e * w * 0.25 + 0.7, -depth * 0.5 + 1.95), 0.45, 0.3)
	var nx := maxi(2, ceili(half.x / 0.3))
	var nz := maxi(2, ceili(half.y / 0.3))
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	for j in nz + 1:
		for i in nx + 1:
			var p := Vector2(lerpf(-half.x, half.x, float(i) / nx), lerpf(-half.y, half.y, float(j) / nz))
			pts.append(Vector3(p.x, POUR_TOP, p.y * side))
			cols.append(_pour_at(p, pour[0], half, wear, spill, paths))
		Mats.breathe()  # (a playground's floor is some thousands of points: a slice may hand back a row at a time)
	var cell := Vector2(half.x * 2.0 / nx, half.y * 2.0 / nz)
	for j in nz:
		Mats.breathe()
		for i in nx:
			var a := j * (nx + 1) + i
			var c := a + nx + 2
			var o := Vector2(-half.x + i * cell.x, -half.y + j * cell.y)
			var fine := minf(minf(cols[a].a, cols[a + 1].a), minf(cols[c].a, cols[c - 1].a)) < 0.97
			if not fine or _in_zone(o + cell * 0.5, zones):
				g.shaded(pts[a], pts[a + 1], pts[c], cols[a], cols[a + 1], cols[c])
				g.shaded(pts[a], pts[c], pts[c - 1], cols[a], cols[c], cols[c - 1])
				continue
			# (where it's worn, a corner every 30 cm, so the wear follows its
			# spots rather than the grid's diagonals)
			var sub := PackedVector3Array()
			var sub_c := PackedColorArray()
			for v in 3:
				for u in 3:
					var q := o + Vector2(u, v) * cell * 0.5
					sub.append(Vector3(q.x, POUR_TOP, q.y * side))
					var corner := -1
					if u != 1 and v != 1:
						corner = a + (u >> 1) + (v >> 1) * (nx + 1)
					sub_c.append(cols[corner] if corner >= 0 else _pour_at(q, pour[0], half, wear, spill, paths))
			for v in 2:
				for u in 2:
					var s0 := v * 3 + u
					g.shaded(sub[s0], sub[s0 + 1], sub[s0 + 4], sub_c[s0], sub_c[s0 + 1], sub_c[s0 + 4])
					g.shaded(sub[s0], sub[s0 + 4], sub[s0 + 3], sub_c[s0], sub_c[s0 + 4], sub_c[s0 + 3])
	var clip := half - Vector2(0.12, 0.12)
	var steps: Array[float] = [1.0, 0.82, 0.62, 0.42, 0.22]
	for zi in zones.size():
		var z: Array = zones[zi]
		var top := POUR_TOP + 0.005 + 0.002 * zi
		var outline := _rounded(z[0], z[1], z[2], clip)
		var count := outline.size()
		if count < 3:
			continue
		if z[3] > 0.5:
			# (a patch is cut by hand: its edge wanders a little)
			var zmid: Vector2 = z[0]
			for i in count:
				var q := outline[i]
				outline[i] = q + (q - zmid).normalized() * ((_vn(q * 5.0 + Vector2(3.0, 1.0)) - 0.5) * 0.16 + (_vn(q * 14.0) - 0.5) * 0.05)
		var centre := Vector2.ZERO
		for p in outline:
			centre += p
		centre /= count
		# the rings from the outline in, and (first) its edge: a clean
		# trowelled step down into the pour round it
		var rings: Array[PackedVector3Array] = []
		var shades: Array[PackedColorArray] = []
		var foot := PackedVector3Array()
		for p in outline:
			foot.append(Vector3(p.x, POUR_TOP - 0.01, p.y * side))
		for f in steps:
			var ring := PackedVector3Array()
			var shade := PackedColorArray()
			for p in outline:
				var q := centre.lerp(p, f)
				ring.append(Vector3(q.x, top, q.y * side))
				shade.append(_pour_at(q, pour[1], half, wear, spill, paths, z[3]))
			rings.append(ring)
			shades.append(shade)
		if z[3] > 0.5:
			# (and its joint with the old rubber round it shows dark)
			for i in count:
				var sc := shades[0][i]
				shades[0][i] = Color(sc.r * 0.75, sc.g * 0.75, sc.b * 0.75, sc.a)
		var mid := Vector3(centre.x, top, centre.y * side)
		var mid_c := _pour_at(centre, pour[1], half, wear, spill, paths, z[3])
		var last := steps.size() - 1
		for i in count:
			var i2 := (i + 1) % count
			g.shaded(foot[i], foot[i2], rings[0][i2], shades[0][i], shades[0][i2], shades[0][i2])
			g.shaded(foot[i], rings[0][i2], rings[0][i], shades[0][i], shades[0][i2], shades[0][i])
			for r in last:
				g.shaded(rings[r][i], rings[r][i2], rings[r + 1][i2], shades[r][i], shades[r][i2], shades[r + 1][i2])
				g.shaded(rings[r][i], rings[r + 1][i2], rings[r + 1][i], shades[r][i], shades[r + 1][i2], shades[r + 1][i])
			g.shaded(rings[last][i], rings[last][i2], mid, shades[last][i], shades[last][i2], mid_c)


## A worn patch along the line `from`-`to` reaching `reach` either side of
## it (or with `reach` below zero a ring round `from`, `to.x` its radius),
## worn `hard` (1: through to the base) at its middle, onto `wear` as nine
## numbers: the circle it all lies in (middle, radius squared), so a corner
## far from it is passed over at once, then from, along, reach and how hard.
static func _spot(wear: PackedFloat32Array, from: Vector2, to: Vector2, reach: float, hard: float) -> void:
	if reach < 0.0:
		var out := to.x - reach
		wear.append_array([from.x, from.y, out * out, from.x, from.y, to.x, 0.0, reach, hard])
	else:
		var mid := (from + to) * 0.5
		var out := from.distance_to(to) * 0.5 + reach
		wear.append_array([mid.x, mid.y, out * out, from.x, from.y, to.x - from.x, to.y - from.y, reach, hard])


## Whether `p` lies well inside one of the zones poured over the base
## (whose corners there are never seen).
static func _in_zone(p: Vector2, zones: Array) -> bool:
	for z: Array in zones:
		var mid: Vector2 = z[0]
		var size: Vector2 = z[1]
		var cr := minf(float(z[2]), minf(size.x, size.y))
		# (the rounded outline's signed distance)
		var q := (p - mid).abs() - size + Vector2(cr, cr)
		if q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - cr < -0.45:
			return true
	return false


## A point `p` (x, z) in the frame of a piece standing at `at` in the lot,
## turned as `mode` says (TownGen._play_yaw), in the lot's frame (along the
## street, into the lot); `side` as surfacing() has it.
static func _lot(p: Vector2, at: Vector2, mode: String, side: float) -> Vector2:
	match mode:
		"n":
			return at + Vector2(-side * p.y, p.x)
		"n_back":
			return at + Vector2(side * p.y, -p.x)
	return at + Vector2(p.x, side * p.y)


## The outline of a rectangle `size` either side of `mid` with its corners
## rounded to `corner` (a circle when that is the whole size), kept inside
## `clip` either side of the floor's middle, a point at least every 36 cm
## (so the wear along a straight side is caught).
static func _rounded(mid: Vector2, size: Vector2, corner: float, clip: Vector2) -> PackedVector2Array:
	var arc := PackedVector2Array()
	var cr := minf(corner, minf(size.x, size.y))
	for q in 4:
		var cx := (size.x - cr) * (1.0 if q == 0 or q == 3 else -1.0)
		var cz := (size.y - cr) * (1.0 if q < 2 else -1.0)
		for s in 13:
			var a := (q + s / 12.0) * PI * 0.5
			var p := mid + Vector2(cx + cos(a) * cr, cz + sin(a) * cr)
			arc.append(Vector2(clampf(p.x, -clip.x, clip.x), clampf(p.y, -clip.y, clip.y)))
	var out := PackedVector2Array()
	for i in arc.size():
		var a := arc[i]
		var b := arc[(i + 1) % arc.size()]
		var gap := a.distance_to(b)
		if gap < 0.02:
			continue
		var steps := ceili(gap / 0.36)
		for t in steps:
			out.append(a.lerp(b, float(t) / steps))
	return out


## The floor's colour at `p` (in the lot's frame) where it was poured in
## `zone`, as the rubber_crumb surface takes it from its vertex colours (its
## pale base darkened to this, in the light the renderer shades in), and in
## the alpha how far from worn through it is. `fresh` (0..1) for a patch of
## newer rubber: less faded, less worn.
static func _pour_at(p: Vector2, zone: Color, half: Vector2, wear: PackedFloat32Array, spill: PackedVector2Array, paths: PackedFloat32Array, fresh := 0.0) -> Color:
	var c := zone.darkened(0.08 * fresh)
	var plain := c.get_luminance() * 0.95
	c = c.lerp(Color(plain, plain, plain), 0.3 * fresh)
	# the sun fades it chalky and paler all over, a little more in some
	# places than others (dirt goes where feet and the wind take it: below)
	var fade := _vn(p * 0.3 + Vector2(3.1, 7.7)) * 0.65 + _vn(p * 1.2 + Vector2(1.9, 0.4)) * 0.35
	var grey := c.get_luminance() * 1.15 + 0.06
	c = c.lerp(Color(grey, grey, grey), (0.2 + 0.18 * smoothstep(0.2, 0.85, fade)) * (1.0 - 0.8 * fresh))
	# sand kicked out over the sandpit's kerbs (2.8 m square), thinning out
	# within a stride of it
	for sp in spill:
		var out := maxf(absf(p.x - sp.x), absf(p.y - sp.y)) - 1.4
		if out < 0.4:
			c = c.lerp(SPILT, (1.0 - smoothstep(0.0, 0.4, out)) * 0.22)
	# grit and leaf mould blown against the edging in drifts, deepest in the
	# corners, moss along the back (the leaves themselves: _leaves)
	var litter := _litter(p, half)
	if litter > 0.0:
		c = c.lerp(LITTER.lerp(MOSS, smoothstep(half.y - 1.2, half.y - 0.3, p.y)), litter * 0.8)
	# green-black algae creeping in from the edging along the shaded back
	var damp := (1.0 - smoothstep(0.0, 0.25 + 0.35 * _vn(p * 0.8 + Vector2(1.0, 6.0)), half.y - p.y)) * smoothstep(0.35, 0.7, _vn(p * 1.3 + Vector2(4.0, 4.0)))
	c = c.lerp(Color(0.14, 0.17, 0.11), damp * 0.4)
	# the ways feet take from the gate greyed with the dirt they bring in,
	# a stride wide down the middle of each and fading out either side
	var trod := 0.0
	var k := 0
	while k < paths.size():
		var px := p.x - paths[k]
		var py := p.y - paths[k + 1]
		if px * px + py * py < paths[k + 2]:
			var q := Vector2(p.x - paths[k + 3], p.y - paths[k + 4])
			var along := Vector2(paths[k + 5], paths[k + 6])
			var dist := (q - along * clampf(q.dot(along) / maxf(along.length_squared(), 0.000001), 0.0, 1.0)).length()
			trod = maxf(trod, 1.0 - smoothstep(0.3, paths[k + 7], dist))
		k += 9
	c = c.lerp(TROD, 0.6 * trod * (0.8 + 0.2 * _vn(p * 2.2 + Vector2(8.0, 2.0))))
	var worn := 0.0
	var i := 0
	while i < wear.size():
		var mx := p.x - wear[i]
		var my := p.y - wear[i + 1]
		if mx * mx + my * my < wear[i + 2]:
			var q := Vector2(p.x - wear[i + 3], p.y - wear[i + 4])
			var along := Vector2(wear[i + 5], wear[i + 6])
			var reach := wear[i + 7]
			var dist: float
			if reach < 0.0:
				dist = absf(q.length() - along.x)
				reach = -reach
			else:
				dist = (q - along * clampf(q.dot(along) / maxf(along.length_squared(), 0.000001), 0.0, 1.0)).length()
			worn = maxf(worn, wear[i + 8] * (1.0 - smoothstep(0.0, reach, dist)))
		i += 9
	if worn > 0.0:
		worn *= (0.75 + 0.5 * _vn(p * 1.7 + Vector2(9.0, 3.0))) * (1.0 - 0.65 * fresh)
	var m := Color(clampf(c.r / 0.7, 0.0, 1.0), clampf(c.g / 0.7, 0.0, 1.0), clampf(c.b / 0.7, 0.0, 1.0), clampf(1.0 - worn, 0.0, 1.0))
	return MeshArrays.stored_color(m if Mats.per_material else m.srgb_to_linear())


## How deep the grit and dead leaves lie at `p` on a floor `half` either
## side of its middle (0..1): in drifts along the edging, deepest in the
## corners, where the wind leaves them against the railings.
static func _litter(p: Vector2, half: Vector2) -> float:
	var ex := half.x - absf(p.x)
	var ez := half.y - absf(p.y)
	if minf(ex, ez) >= 0.95 and ex + ez >= 2.4:
		return 0.0
	var drift := _vn(p * 1.4 + Vector2(5.0, 2.0))
	var litter := (1.0 - smoothstep(0.05, 0.45 + 0.5 * drift, minf(ex, ez))) * (0.4 + 0.6 * drift)
	return minf(maxf(litter, (1.0 - smoothstep(0.0, 2.4, ex + ez)) * (0.75 + 0.25 * drift)), 1.0)


## The dead leaves themselves where they lie deepest (_litter): a hundred
## or so, in drifts along the edging and heaped in the corners, each a
## little diamond cupped along its midrib, lying any which way, a couple of
## centimetres off the rubber so they lie over the zones too. Only those in
## the LEAVES' colour `shade` (a part a colour). Placed from a generator
## seeded from `from`, so the parts agree and are the same however often
## they're asked for.
static func _leaves(g: Geo, half: Vector2, side: float, from: int, shade: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = from
	var y := POUR_TOP + 0.016
	var round_edge := (half.x + half.y) * 2.0
	for i in 300:
		# (every leaf draws all it needs whatever its colour, so each colour's
		# part sees the same leaves)
		var pick := r.randi() % LEAVES.size()
		var run := r.randf() * round_edge
		var corner := r.randf() < 0.3
		var off := Vector2(r.randf(), r.randf())
		var chance := r.randf()
		var length := r.randf_range(0.08, 0.15)
		var turn := r.randf() * TAU
		var wide := r.randf_range(0.45, 0.7)
		var cup := r.randf_range(0.004, 0.01)
		if pick != shade:
			continue
		# somewhere along the edging, a stride in at most, or in a corner
		var p: Vector2
		var inset := off.x * off.x * 0.7 + 0.04
		if corner:
			var c := int(run) % 4
			p = Vector2((half.x - inset) * (1.0 if c % 2 == 0 else -1.0), (half.y - off.y * off.y * 0.7 - 0.04) * (1.0 if c < 2 else -1.0))
		elif run < half.x * 2.0:
			p = Vector2(run - half.x, half.y - inset)
		elif run < half.x * 4.0:
			p = Vector2(run - half.x * 3.0, inset - half.y)
		elif run < half.x * 4.0 + half.y * 2.0:
			p = Vector2(half.x - inset, run - half.x * 4.0 - half.y)
		else:
			p = Vector2(inset - half.x, run - half.x * 4.0 - half.y * 3.0)
		# (the whole leaf on the rubber, against the edging at most)
		p = Vector2(clampf(p.x, length * 0.5 - half.x, half.x - length * 0.5), clampf(p.y, length * 0.5 - half.y, half.y - length * 0.5))
		if chance > _litter(p, half) * 0.95:
			continue
		var along := Vector2(cos(turn), sin(turn)) * length * 0.5
		var across := Vector2(-along.y, along.x) * wide
		var tip := Vector3(p.x + along.x, y, (p.y + along.y) * side)
		var stem := Vector3(p.x - along.x, y, (p.y - along.y) * side)
		for e: float in [-1.0, 1.0]:
			var edge := Vector3(p.x + across.x * e, y + cup, (p.y + across.y * e) * side)
			var nrm := (tip - stem).cross(edge - stem).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			g.tri(stem, tip, edge, nrm, nrm, nrm)


## Grains of sand kicked out round each sandpit at `pits` (2.8 m square, in
## the lot's frame), on the rubber inside `half`: a fine dusting, densest
## against the timber and thinning out within a couple of strides, from a
## generator of their own so the cached part is the same each time.
static func _spilt(g: Geo, pits: PackedVector2Array, half: Vector2, side: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 0x5a2d
	var y := POUR_TOP + 0.004
	for pit in pits:
		for i in 520:
			var face := r.randi() % 4
			var along := r.randf_range(-1.45, 1.45)
			var spread := r.randf()
			var out := 1.415 + spread * spread * spread * 0.6
			var at := pit + Vector2(along, out).rotated(face * PI * 0.5)
			var size := r.randf_range(0.004, 0.011) * (1.0 + 0.8 * r.randf() * r.randf())
			var turn := r.randf() * TAU
			if absf(at.x) > half.x - 0.06 or absf(at.y) > half.y - 0.06:
				continue
			# (a grain or a pinch of them: one small triangle)
			var u := Vector2(cos(turn), sin(turn)) * size
			var v := Vector2(-u.y, u.x)
			var c := [at + u, at - u * 0.5 + v * 0.87, at - u * 0.5 - v * 0.87]
			g.tri(Vector3(c[0].x, y, c[0].y * side), Vector3(c[1].x, y, c[1].y * side), Vector3(c[2].x, y, c[2].y * side), Vector3.UP, Vector3.UP, Vector3.UP)


## Smooth value noise, 0..1, its features a unit apart, repeating every 64:
## the same every game (a lattice of values made once from a fixed seed, so
## a corner costs four look-ups, not four sines).
static func _vn(p: Vector2) -> float:
	if _lattice.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = 0x9a7e
		_lattice.resize(4096)
		for i in 4096:
			_lattice[i] = r.randf()
	var x := floori(p.x)
	var y := floori(p.y)
	var fx := p.x - x
	var fy := p.y - y
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var r0 := (y & 63) << 6
	var r1 := ((y + 1) & 63) << 6
	var x0 := x & 63
	var x1 := (x + 1) & 63
	return lerpf(lerpf(_lattice[r0 + x0], _lattice[r0 + x1], fx), lerpf(_lattice[r1 + x0], _lattice[r1 + x1], fx), fy)


## A council's notice on its post, facing +z: who the playground is for, no
## dogs, no smoking, who to ring when something's broken. An aluminium plate
## clamped to the post, white on its face, the council's green band across
## its top and its rules in lines of black.
static func _notice(k: BuildingKit) -> void:
	k.part(_part("play_notice", func(g: Geo) -> void:
		g.rod(Vector3(0, -0.05, -0.035), Vector3(0, 1.95, -0.035), 0.03, 8)
		g.box(Vector3(0, 1.52, 0), Vector3(0.46, 0.6, 0.01))
		# the clamps round the post
		for y: float in [1.32, 1.72]:
			g.box(Vector3(0, y, -0.035), Vector3(0.08, 0.035, 0.08))), "galvanised", Transform3D.IDENTITY, FRAME_ZINC)
	k.part(_part("play_notice_face", func(g: Geo) -> void:
		g.box(Vector3(0, 1.52, 0.0055), Vector3(0.45, 0.59, 0.002))), "plain", Transform3D.IDENTITY, Color(0.8, 0.81, 0.78), false)
	k.part(_part("play_notice_band", func(g: Geo) -> void:
		g.box(Vector3(0, 1.76, 0.0075), Vector3(0.45, 0.11, 0.002))), "plain", Transform3D.IDENTITY, Color(0.12, 0.3, 0.2), false)
	k.part(_part("play_notice_print", func(g: Geo) -> void:
		for i in 7:
			g.box(Vector3(-0.03 if i % 3 == 2 else 0.0, 1.66 - i * 0.05, 0.0075), Vector3(0.32 if i % 3 == 2 else 0.38, 0.016, 0.002))), "plain", Transform3D.IDENTITY, Color(0.16, 0.16, 0.16), false)
