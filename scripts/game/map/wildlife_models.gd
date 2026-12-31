class_name WildlifeModels
## The meshes Wildlife draws in code, built once: birds in the air and far off,
## bats, waders and crabs (the rest are modelled: PaintedBirds, PaintedBeasts).
## Their shaders (Wildlife's BIRD and CRAB) move the parts each vertex is
## marked with.

## Parts of a body (the palette's columns): a bird's back, belly, wing, wing
## tip and tail, head, bill and feet; a critter's back, belly, fins and tail,
## dark (eyes, ear tips), pink (nose, ears, a rat's tail), white.
enum {P_BACK, P_BELLY, P_WING, P_TIP, P_HEAD, P_BILL}

## (while the meshes are built: the level of detail being built, 0 the finest;
## Wildlife builds every kind at each of its LEVELS)
static var lod := 0


# --- the models (forward is -z, up +y). UV2 carries x: how much that point
# moves (1 on a wing; how far down the tail), y: the part (/ 8); UV x how far
# out along a wing from the shoulder. (Not the vertex colour: the browser
# build's renderer multiplies that by an instance colour these MultiMeshes
# don't have, and it comes out black.) ---------------------------------------------------

## A body lofted along z through cross-sections [z, half width, half height,
## middle's height], each an ellipse `seg` points round (front to back, a
## section of size 0 closing each end). Above the middle is `top`, below it
## `under`; from z = bend.x back to bend.y the bend weight grows 0 -> 1.
static func _loft(st: SurfaceTool, secs: Array, seg: int, top: int, under: int, bend := Vector2(INF, INF), flag := 0.0, uvx := 0.0) -> void:
	seg = maxi(4, int(seg * [1.0, 0.75, 0.5][lod]))
	var rings: Array = []
	for si in secs.size():
		var s: Array = secs[si]
		var prv: Array = secs[maxi(si - 1, 0)]
		var nxt: Array = secs[mini(si + 1, secs.size() - 1)]
		var dz := float(nxt[0]) - float(prv[0])
		var slope := ((float(nxt[1]) + float(nxt[2])) - (float(prv[1]) + float(prv[2]))) * 0.5 / dz if absf(dz) > 1e-5 else 0.0
		var z := float(s[0])
		var w := 0.0
		if bend.x != INF:
			w = pow(clampf((z - bend.x) / (bend.y - bend.x), 0.0, 1.0), 1.6)
		var ring: Array = []
		for k in seg:
			var a := TAU * k / seg
			var ca := cos(a)
			var sa := sin(a)
			var v := Vector3(ca * float(s[1]), float(s[3]) + sa * float(s[2]), z)
			var nrm := Vector3(ca * maxf(float(s[2]), 1e-4), sa * maxf(float(s[1]), 1e-4), 0.0).normalized()
			nrm.z = -slope
			ring.append([v, nrm.normalized(), Vector2(w if flag == 0.0 else flag, float(top if sa >= -0.15 else under) / 8.0)])
		rings.append(ring)
	for si in rings.size() - 1:
		var r0: Array = rings[si]
		var r1: Array = rings[si + 1]
		for k in seg:
			var k2 := (k + 1) % seg
			for v: Variant in [r0[k], r1[k], r1[k2], r0[k], r1[k2], r0[k2]]:
				st.set_uv(Vector2(uvx, 0.0))
				st.set_uv2(v[2])
				st.set_normal(v[1])
				st.add_vertex(v[0])


## A flat triangle (both sides drawn), each corner [point, part, weight]. A
## wing's (shoulder >= 0) carries how far out from the shoulder each corner
## is, which folding it draws in by.
static func _flat(st: SurfaceTool, pts: Array, nrm: Vector3, shoulder := -1.0) -> void:
	for v: Variant in pts:
		st.set_uv(Vector2(maxf(absf((v[0] as Vector3).x) - shoulder, 0.0) if shoulder >= 0.0 else 0.0, 0.0))
		st.set_uv2(Vector2(float(v[2]), float(v[1]) / 8.0))
		st.set_normal(nrm)
		st.add_vertex(v[0])


## A tapered round stick from a to b (legs, necks, ears), with a UV at each
## end: six-sided but smooth-shaded, so it reads as round, each end closed
## with a shallow dome.
static func _stick(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, pa: int, pb: int, w := 0.0, ua := Vector2.ZERO, ub := Vector2.ZERO) -> void:
	var ax := (b - a).normalized()
	var side := ax.cross(Vector3.FORWARD if absf(ax.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(ax).normalized()
	var sides: int = [6, 4, 3][lod]
	var dirs: Array[Vector3] = []
	for k in sides:
		var ang := TAU * k / sides
		dirs.append(side * cos(ang) + up * sin(ang))
	for k in sides:
		var d0 := dirs[k]
		var d1 := dirs[(k + 1) % sides]
		var quad := [[a + d0 * r0, pa, ua, d0], [b + d0 * r1, pb, ub, d0], [b + d1 * r1, pb, ub, d1], [a + d0 * r0, pa, ua, d0], [b + d1 * r1, pb, ub, d1], [a + d1 * r0, pa, ua, d1]]
		for q: Variant in quad:
			st.set_uv(q[2])
			st.set_uv2(Vector2(w, float(q[1]) / 8.0))
			st.set_normal(q[3])
			st.add_vertex(q[0])
	# the ends
	for e: Variant in [[b, r1, pb, ax, ub], [a, r0, pa, -ax, ua]]:
		var c: Vector3 = e[0]
		var r: float = e[1]
		var out: Vector3 = e[3]
		var tip := c + out * r * 0.45
		for k in sides:
			for v: Variant in [[c + dirs[k] * r, dirs[k]], [c + dirs[(k + 1) % sides] * r, dirs[(k + 1) % sides]], [tip, out]]:
				st.set_uv(e[4])
				st.set_uv2(Vector2(w, float(e[2]) / 8.0))
				st.set_normal(((v[1] as Vector3) + out).normalized())
				st.add_vertex(v[0])


## A bird: its length, body half-width, wingspan and the wing's chord, the
## head's radius, the bill's length, where the head sits (forward of the
## breast, above the middle), the tail's length, and how high the body rides
## (a duck sits in the water), and how long its legs show (it stands on them,
## the body that much off the ground; in the air the shader draws them up).
## `fingers`: a big soaring bird's hand ends in that many long primaries,
## spread apart like fingers (an eagle's), rather than in one point.
static func bird_mesh(ln: float, bw: float, span: float, chord: float, head: float, bill: float, neck: Vector2, tail: float, lift: float, legs := 0.0, fingers := 0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := ln * 0.5
	var y := lift + (bw * 0.9 + legs if legs > 0.0 else 0.0)
	if legs > 0.0:
		# the legs, just behind the middle, and the toes forward along the ground
		# (UV y: how far each point draws up into the body in the air)
		for sx: float in [1.0, -1.0]:
			var top := Vector3(sx * bw * 0.32, y - bw * 0.6, h * 0.08)
			var ft := Vector3(sx * bw * 0.36, 0.0, h * 0.02)
			var up := Vector2(0.0, legs + bw * 0.3)
			_stick(st, top, ft + Vector3(0.0, bw * 0.06, 0.0), bw * 0.1, bw * 0.08, P_BILL, P_BILL, 0.0, Vector2.ZERO, up)
			if lod == 0:
				_stick(st, ft + Vector3(0.0, bw * 0.06, 0.0), ft + Vector3(0.0, bw * 0.05, -bw * 0.75), bw * 0.07, bw * 0.05, P_BILL, P_BILL, 0.0, up, up)
	_loft(st, [[-h * 0.62, 0.0, 0.0, y], [-h * 0.52, bw * 0.7, bw * 0.7, y], [-h * 0.22, bw, bw * 0.95, y - bw * 0.05],
		[h * 0.2, bw * 0.86, bw * 0.8, y], [h * 0.55, bw * 0.42, bw * 0.36, y + bw * 0.1], [h * 0.72, 0.0, 0.0, y + bw * 0.16]], 8, P_BACK, P_BELLY)
	var hz := -h * 0.6 - head * 0.4 - neck.x
	var hy := y + neck.y
	if neck.y > head:
		_stick(st, Vector3(0.0, y + bw * 0.4, -h * 0.4), Vector3(0.0, hy - head * 0.3, hz + head * 0.2), bw * 0.42, head * 0.6, P_HEAD, P_HEAD)
	_loft(st, [[hz - head, 0.0, 0.0, hy - head * 0.1], [hz - head * 0.7, head * 0.7, head * 0.68, hy], [hz, head, head, hy],
		[hz + head * 0.7, head * 0.72, head * 0.72, hy], [hz + head, 0.0, 0.0, hy]], 7, P_HEAD, P_HEAD)
	for sx: Variant in ([1.0, -1.0] if lod == 0 else []):
		var e := Vector3(sx * head * 0.8, hy + head * 0.2, hz - head * 0.38)
		_stick(st, e - Vector3(sx * head * 0.08, 0.0, 0.0), e + Vector3(sx * head * 0.1, 0.0, 0.0), head * 0.2, head * 0.17, P_TIP, P_TIP)
	var bz := hz - head * 0.75
	_loft(st, [[bz - bill, 0.0, 0.0, hy - head * 0.22], [bz, head * 0.36, head * 0.22, hy - head * 0.15], [bz + head * 0.3, 0.0, 0.0, hy - head * 0.15]], 5, P_BILL, P_BILL)
	# the tail
	var ty := y + bw * 0.15
	var tw := bw * (2.4 if fingers > 0 else 0.85)  # (an eagle's broad fan of a tail)
	for sx: float in [1.0, -1.0]:
		_flat(st, [[Vector3(0.0, ty, h * 0.45), P_TIP, 0.0], [Vector3(sx * tw, ty, h * 0.5 + tail), P_TIP, 0.0], [Vector3(0.0, ty, h * 0.55 + tail), P_TIP, 0.0]], Vector3.UP)
	# the wings: inner half and outer, swept back to the tip
	var wy := y + bw * 0.45
	if fingers == 0:
		plain_wings(st, span, chord, wy, bw * 0.6, 1.0)
		return st.commit()
	for sx: float in [1.0, -1.0]:
		var rf := Vector3(sx * bw * 0.6, wy, -chord * 0.5)
		var rb := Vector3(sx * bw * 0.6, wy, chord * 0.5)
		var ef := Vector3(sx * span * 0.27, wy, -chord * 0.45)
		var eb := Vector3(sx * span * 0.27, wy, chord * 0.62)
		_fingered_wing(st, sx, span, chord, wy, rf, rb, ef, eb, bw * 0.6, fingers)
	return st.commit()


## A pair of wings `span` across at the height `wy`, joined `root` out from the
## middle: each an inner half and an outer, swept back to the tip. `moves`:
## what the shader knows them by (UV2 x).
static func plain_wings(st: SurfaceTool, span: float, chord: float, wy: float, root: float, moves: float) -> void:
	for sx: float in [1.0, -1.0]:
		var rf := Vector3(sx * root, wy, -chord * 0.5)
		var rb := Vector3(sx * root, wy, chord * 0.5)
		var ef := Vector3(sx * span * 0.27, wy, -chord * 0.45)
		var eb := Vector3(sx * span * 0.27, wy, chord * 0.62)
		var tip := Vector3(sx * span * 0.5, wy, chord * 0.2)
		var tb := Vector3(sx * span * 0.45, wy, chord * 0.7)
		for tri: Array in [[[rf, P_WING], [ef, P_WING], [rb, P_WING]], [[ef, P_WING], [eb, P_WING], [rb, P_WING]],
				[[ef, P_WING], [tip, P_TIP], [eb, P_WING]], [[tip, P_TIP], [tb, P_TIP], [eb, P_WING]]]:
			_flat(st, [[tri[0][0], tri[0][1], moves], [tri[1][0], tri[1][1], moves], [tri[2][0], tri[2][1], moves]], Vector3.UP, root)


## A wader's neck: one smooth tube through the points (in the bird's middle
## plane, so the same sideways axis serves every ring and it never twists),
## UV x how far along it each ring is, for the shader's folding.
static func _neck_tube(st: SurfaceTool, pts: Array[Vector3], rad: PackedFloat32Array) -> void:
	var sides: int = [8, 6, 4][lod]
	var n := pts.size()
	var rings: Array = []
	for i in n:
		var ax := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var up := Vector3.RIGHT.cross(ax).normalized()
		var r: Array[Vector3] = []
		for k in sides:
			var ang := TAU * k / sides
			r.append(Vector3.RIGHT * cos(ang) + up * sin(ang))
		rings.append(r)
	for i in n - 1:
		var ua := Vector2(float(i) / (n - 1), 0.0)
		var ub := Vector2(float(i + 1) / (n - 1), 0.0)
		var ra: Array[Vector3] = rings[i]
		var rb: Array[Vector3] = rings[i + 1]
		for k in sides:
			var k1 := (k + 1) % sides
			for v: Array in [[pts[i], ra[k], rad[i], ua], [pts[i + 1], rb[k], rad[i + 1], ub], [pts[i + 1], rb[k1], rad[i + 1], ub],
					[pts[i], ra[k], rad[i], ua], [pts[i + 1], rb[k1], rad[i + 1], ub], [pts[i], ra[k1], rad[i], ua]]:
				st.set_uv(v[3])
				st.set_uv2(Vector2(0.0, float(P_HEAD) / 8.0))
				st.set_normal(v[1])
				st.add_vertex((v[0] as Vector3) + (v[1] as Vector3) * float(v[2]))


## An eagle's wing: a broad, square arm and hand of even depth, the hand
## ending in long primaries spread apart like fingers, the outer ones shortest,
## each slanting a little back from the one before (in plain colours, far off, a
## blunt square end).
static func _fingered_wing(st: SurfaceTool, sx: float, span: float, chord: float, wy: float, rf: Vector3, rb: Vector3, ef: Vector3, eb: Vector3, shoulder: float, fingers: int) -> void:
	var hand := span * 0.4
	var hf := Vector3(sx * hand, wy, -chord * 0.42)
	var hb := Vector3(sx * hand, wy, chord * 0.52)
	for tri: Array in [[rf, ef, rb], [ef, eb, rb], [ef, hf, eb], [hf, hb, eb]]:
		_flat(st, [[tri[0], P_WING, 1.0], [tri[1], P_WING, 1.0], [tri[2], P_WING, 1.0]], Vector3.UP, shoulder)
	if lod == 2:
		var tf := Vector3(sx * span * 0.5, wy, -chord * 0.3)
		var tb := Vector3(sx * span * 0.48, wy, chord * 0.4)
		for tri: Array in [[hf, tf, hb], [tf, tb, hb]]:
			_flat(st, [[tri[0], P_TIP, 1.0], [tri[1], P_TIP, 1.0], [tri[2], P_TIP, 1.0]], Vector3.UP, shoulder)
		return
	# (the hand's trailing half ends square, the fingers are the leading half
	# of it, fanned)
	var cut := Vector3(sx * hand, wy, chord * 0.1)
	var cut_out := Vector3(sx * (hand + span * 0.035), wy, chord * 0.42)
	for tri: Array in [[cut, cut_out, hb]]:
		_flat(st, [[tri[0], P_WING, 1.0], [tri[1], P_TIP, 1.0], [tri[2], P_WING, 1.0]], Vector3.UP, shoulder)
	var gap := 0.52 / fingers
	for k in fingers:
		var f := (k + 0.5) / fingers
		var z0 := lerpf(-chord * 0.42, chord * 0.1, f)
		var half := chord * gap * 0.42
		# (the middle ones longest, the first and the last a little shorter)
		var reach := span * 0.1 * (1.0 - 0.6 * pow(absf(f - 0.4) * 1.6, 2.0))
		var back := chord * lerpf(-0.05, 0.3, f)
		var a := Vector3(sx * hand, wy, z0 - half)
		var b := Vector3(sx * hand, wy, z0 + half)
		var mid := Vector3(sx * (hand + reach * 0.6), wy, z0 + back * 0.6)
		var tip := Vector3(sx * (hand + reach), wy, z0 + back + half * 0.2)
		for tri: Array in [[a, mid, b], [mid, tip, b]]:
			_flat(st, [[tri[0], P_TIP, 1.0], [tri[1], P_TIP, 1.0], [tri[2], P_TIP, 1.0]], Vector3.UP, shoulder)


## Where a wader's neck leaves its body (y, z: the bird shader folds the neck
## about it in flight, its NECK_HERON / NECK_CRANE).
const NECK_HERON := Vector2(0.73, -0.13)
const NECK_CRANE := Vector2(0.9, -0.17)


## A wading bird, a grey heron or a common crane, standing: long legs (UV y:
## the hip's height, and UV2 x 0.25, which the bird shader swings them back by
## to trail behind in flight), a long neck (UV x: how far along it, which the
## shader folds a heron's back onto its shoulders by, or stretches a crane's
## out ahead, in flight), a dagger bill, broad wings folded along the back and,
## on a crane, the drooping black plumes over its tail.
static func wader_mesh(crane: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var neck0 := NECK_CRANE if crane else NECK_HERON
	var ln := 0.72 if crane else 0.62
	var bw := 0.125 if crane else 0.1
	var span := 2.1 if crane else 1.8
	var chord := 0.44 if crane else 0.38
	var h := ln * 0.5
	var y := neck0.x - bw * 0.55  # (the body's middle)
	var hip := y - bw * 0.6
	# the legs: thighs hidden in the feathers, the long bare shank, toes splayed
	for sx: float in [1.0, -1.0]:
		var top := Vector3(sx * bw * 0.3, hip, h * 0.1)
		var ankle := Vector3(sx * bw * 0.34, hip * 0.48, h * 0.14)
		var ft := Vector3(sx * bw * 0.36, 0.02, h * 0.08)
		var up := Vector2(0.0, hip)
		var lr := 0.018 if crane else 0.012
		_stick(st, top, ankle, lr, lr * 0.7, P_BILL, P_BILL, 0.25, up, up)
		_stick(st, ankle, ft, lr * 0.7, lr * 0.62, P_BILL, P_BILL, 0.25, up, up)
		if lod == 0:
			for toe: Vector3 in [Vector3(0.0, 0.0, -0.1), Vector3(sx * 0.06, 0.0, -0.07), Vector3(-sx * 0.02, 0.0, 0.05)]:
				_stick(st, ft, ft + toe, 0.007, 0.005, P_BILL, P_BILL, 0.25, up, up)
	# the body, a little higher at the breast
	_loft(st, [[-h * 0.62, 0.0, 0.0, y + 0.03], [-h * 0.5, bw * 0.72, bw * 0.75, y + 0.03], [-h * 0.2, bw, bw * 0.98, y + 0.01],
		[h * 0.22, bw * 0.88, bw * 0.82, y - 0.01], [h * 0.58, bw * 0.45, bw * 0.38, y], [h * 0.8, 0.0, 0.0, y + 0.01]], 8, P_BACK, P_BELLY)
	# the neck: a heron's in its S, a crane's straight up and a little forward
	var b := Vector3(0.0, neck0.x, neck0.y)
	var pts: Array[Vector3] = []
	if crane:
		pts = [b, b + Vector3(0.0, 0.17, -0.06), b + Vector3(0.0, 0.33, -0.11), b + Vector3(0.0, 0.44, -0.15)]
	else:
		pts = [b, b + Vector3(0.0, 0.1, -0.07), b + Vector3(0.0, 0.21, -0.03), b + Vector3(0.0, 0.33, -0.09), b + Vector3(0.0, 0.39, -0.16)]
	# (drawn through those points in a smooth curve, thick at the shoulders and
	# slender up to the head, so it bends rather than kinks)
	var steps: int = [10, 7, 4][lod]
	var curve := Curve3D.new()
	for q in pts:
		curve.add_point(q)
	for i in pts.size():
		var prv: Vector3 = pts[maxi(i - 1, 0)]
		var nxt: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		curve.set_point_in(i, (prv - nxt) / 6.0)
		curve.set_point_out(i, (nxt - prv) / 6.0)
	var neck_r := 0.032 if crane else 0.028
	var ring: Array[Vector3] = []
	var rad := PackedFloat32Array()
	for i in steps + 1:
		var f := float(i) / steps
		ring.append(curve.sample_baked(curve.get_baked_length() * f, true))
		rad.append(lerpf(bw * 0.55, neck_r, sqrt(f)))
	_neck_tube(st, ring, rad)
	var hd := pts.back() as Vector3
	var head := 0.04 if crane else 0.036
	var hz := hd.z - head * 0.3
	var hy := hd.y + head * 0.2
	_loft(st, [[hz - head, 0.0, 0.0, hy - head * 0.1], [hz - head * 0.7, head * 0.7, head * 0.7, hy], [hz, head, head, hy],
		[hz + head * 0.8, head * 0.75, head * 0.8, hy - head * 0.1], [hz + head * 1.1, 0.0, 0.0, hy - head * 0.2]], 7, P_HEAD, P_HEAD, Vector2(INF, INF), 0.0, 1.0)
	if lod == 0:
		for sx: float in [1.0, -1.0]:
			var e := Vector3(sx * head * 0.78, hy + head * 0.18, hz - head * 0.35)
			_stick(st, e - Vector3(sx * head * 0.08, 0.0, 0.0), e + Vector3(sx * head * 0.1, 0.0, 0.0), head * 0.18, head * 0.15, P_TIP, P_TIP, 0.0, Vector2(1.0, 0.0), Vector2(1.0, 0.0))
	# the bill: a heron's a long yellow dagger, a crane's shorter and grey
	var bill := 0.11 if crane else 0.13
	var bz := hz - head * 0.8
	_loft(st, [[bz - bill, 0.0, 0.0, hy - head * 0.3], [bz - bill * 0.5, head * 0.2, head * 0.18, hy - head * 0.22], [bz, head * 0.36, head * 0.3, hy - head * 0.12], [bz + head * 0.3, 0.0, 0.0, hy - head * 0.1]],
		5, P_BILL, P_BILL, Vector2(INF, INF), 0.0, 1.0)
	# the tail, and a crane's bustle of black plumes drooping over it
	var ty := y + bw * 0.1
	for sx: float in [1.0, -1.0]:
		_flat(st, [[Vector3(0.0, ty, h * 0.45), P_WING, 0.0], [Vector3(sx * bw * 0.7, ty - 0.01, h * 0.72), P_WING, 0.0], [Vector3(0.0, ty - 0.02, h * 0.88), P_WING, 0.0]], Vector3.UP)
		if crane:
			# (the bustle: the long curled inner feathers, falling over the tail
			# like a shawl)
			for k: float in [0.0, 0.5]:
				_flat(st, [[Vector3(sx * bw * (0.25 + k * 0.4), y + bw * 0.7, h * (0.1 + k * 0.2)), P_TIP, 0.0],
					[Vector3(sx * bw * (1.05 - k * 0.2), y - bw * 0.1, h * 0.85), P_TIP, 0.0],
					[Vector3(sx * bw * (0.15 + k * 0.3), y - bw * (0.9 + k * 0.2), h * (1.4 - k * 0.15)), P_TIP, 0.0]], Vector3(sx, 0.6, 0.0).normalized())
	# the wings, broad and long-fingered, folded along the back on the ground
	var wy := y + bw * 0.5
	for sx: float in [1.0, -1.0]:
		var rf := Vector3(sx * bw * 0.6, wy, -chord * 0.5)
		var rb := Vector3(sx * bw * 0.6, wy, chord * 0.5)
		var ef := Vector3(sx * span * 0.27, wy, -chord * 0.48)
		var eb := Vector3(sx * span * 0.27, wy, chord * 0.55)
		var tip := Vector3(sx * span * 0.5, wy, chord * 0.05)
		var tb := Vector3(sx * span * 0.47, wy, chord * 0.5)
		for tri: Array in [[[rf, P_WING], [ef, P_WING], [rb, P_WING]], [[ef, P_WING], [eb, P_WING], [rb, P_WING]],
				[[ef, P_WING], [tip, P_TIP], [eb, P_WING]], [[tip, P_TIP], [tb, P_TIP], [eb, P_WING]]]:
			_flat(st, [[tri[0][0], tri[0][1], 1.0], [tri[1][0], tri[1][1], 1.0], [tri[2][0], tri[2][1], 1.0]], Vector3.UP, bw * 0.6)
	return st.commit()


## A shore crab, a hand's width across: a flat shell widest at the front,
## four walking legs a side out and down, the two claws held in front, eyes on
## short stalks. It faces -z and walks along x; the shader lifts its feet.
static func crab_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft(st, [[-0.026, 0.0, 0.0, 0.024], [-0.023, 0.03, 0.007, 0.024], [-0.012, 0.04, 0.011, 0.025], [0.004, 0.036, 0.012, 0.025],
		[0.018, 0.026, 0.009, 0.024], [0.025, 0.0, 0.0, 0.023]], 8, P_BACK, P_BELLY)
	for sx: float in [1.0, -1.0]:
		for k in (4 if lod < 2 else 2):
			var z := -0.006 + 0.0085 * k * (1.0 if lod < 2 else 2.0)
			var splay := (k - 1.5) * 0.012
			var knee := Vector3(sx * 0.058, 0.034, z + splay)
			_stick(st, Vector3(sx * 0.03, 0.024, z), knee, 0.0045, 0.0035, P_WING, P_WING, 0.4)
			_stick(st, knee, Vector3(sx * 0.082, 0.0, z + splay * 1.9), 0.0035, 0.0012, P_WING, P_HEAD, 1.0)
		# the claw: an arm out and forward, the pincer turned in across the front
		var elbow := Vector3(sx * 0.046, 0.02, -0.03)
		_stick(st, Vector3(sx * 0.027, 0.022, -0.018), elbow, 0.006, 0.0065, P_WING, P_WING)
		_stick(st, elbow, Vector3(sx * 0.024, 0.017, -0.05), 0.0085, 0.003, P_WING, P_HEAD)
		if lod == 0:
			_stick(st, Vector3(sx * 0.014, 0.032, -0.022), Vector3(sx * 0.016, 0.041, -0.025), 0.0022, 0.003, P_BACK, P_TIP)
	return st.commit()


# --- a big bird of prey sitting up (WildlifeNests' bald eagle) ------------------------------------

## A bald eagle sitting up on its nest, modelled in that pose (not the flying
## bird folded): feet at the origin, facing -z. Its body stands steeply up
## from the tail to a deep breast; the folded wings lie along its sides from
## the shoulder, the wrist standing out a little at the front, down to the
## long primaries crossing over the tail; the white tail fans out below them,
## a wedge; the white head on a thick neck, a heavy yellow hooked bill; the
## legs feathered to the toes ("trousers"), yellow feet gripping with dark
## talons. About 0.8 m from the feet to the crown. Nothing moves in the shader
## (UV2.x 0): it turns as a whole.
static func perched_raptor_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: int = [10, 8, 6][lod]
	# the body: up its axis from the vent to the base of the neck [centre, half
	# width, half depth (front to back)]
	_tube(st, [[Vector3(0.0, 0.1, 0.1), 0.0, 0.0], [Vector3(0.0, 0.115, 0.08), 0.07, 0.065], [Vector3(0.0, 0.16, 0.06), 0.1, 0.09], [Vector3(0.0, 0.24, 0.04), 0.12, 0.105],
		[Vector3(0.0, 0.34, 0.01), 0.13, 0.12], [Vector3(0.0, 0.44, -0.015), 0.12, 0.115], [Vector3(0.0, 0.52, -0.025), 0.09, 0.09],
		[Vector3(0.0, 0.57, -0.03), 0.065, 0.07]], ring, P_BACK, P_BELLY)
	# the neck and the head, white: a thick neck into a flat-crowned head
	# with the brow jutting over the eye
	_tube(st, [[Vector3(0.0, 0.53, -0.025), 0.075, 0.075], [Vector3(0.0, 0.6, -0.04), 0.06, 0.062], [Vector3(0.0, 0.655, -0.06), 0.058, 0.07],
		[Vector3(0.0, 0.69, -0.08), 0.052, 0.07], [Vector3(0.0, 0.715, -0.09), 0.032, 0.05], [Vector3(0.0, 0.725, -0.095), 0.0, 0.0]], ring, P_HEAD, P_HEAD)
	# the bill: deep at the base, hooked down at the tip
	_tube(st, [[Vector3(0.0, 0.675, -0.135), 0.022, 0.026], [Vector3(0.0, 0.67, -0.17), 0.017, 0.022], [Vector3(0.0, 0.66, -0.195), 0.011, 0.016],
		[Vector3(0.0, 0.638, -0.205), 0.006, 0.008], [Vector3(0.0, 0.625, -0.198), 0.0, 0.0]], maxi(4, ring - 4), P_BILL, P_BILL)
	if lod < 2:
		# the eyes, under the brow
		for sx: float in [1.0, -1.0]:
			var e := Vector3(sx * 0.047, 0.685, -0.115)
			_stick(st, e - Vector3(sx * 0.006, 0.0, 0.0), e + Vector3(sx * 0.006, 0.0, 0.0), 0.011, 0.009, P_TIP, P_TIP)
	# the folded wings, wrapped round its sides and back: each row an arc of
	# an ellipse a little wider than the body [height, centre z, half width,
	# half depth, front angle, back angle] (0 the side, PI/2 straight behind),
	# from the shoulder down to the crossed primaries over the tail
	var wing := [[0.56, -0.025, 0.095, 0.085, -0.15, 1.2], [0.47, -0.012, 0.137, 0.13, -0.4, 1.38], [0.37, 0.012, 0.148, 0.138, -0.42, 1.42],
		[0.27, 0.048, 0.134, 0.13, -0.3, 1.46], [0.17, 0.1, 0.1, 0.108, -0.08, 1.5], [0.07, 0.19, 0.048, 0.06, 0.35, 1.55]]
	for sx: float in [1.0, -1.0]:
		_folded_wing(st, wing, sx)
	# the tail: a white wedge below the wingtips, angled down and back
	var tb := Vector3(0.0, 0.15, 0.12)
	var tt := Vector3(0.0, 0.0, 0.3)
	for side: float in [1.0, -1.0]:
		var n := (tt - tb).cross(Vector3(1, 0, 0)).normalized() * side
		var off := n * 0.008
		_flat(st, [[tb + Vector3(0.04, 0, 0) + off, P_HEAD, 0.0], [tt + Vector3(0.075, 0.0, -0.005) + off, P_HEAD, 0.0], [tt + Vector3(-0.075, 0.0, -0.005) + off, P_HEAD, 0.0]], n)
		_flat(st, [[tb + Vector3(0.04, 0, 0) + off, P_HEAD, 0.0], [tt + Vector3(-0.075, 0.0, -0.005) + off, P_HEAD, 0.0], [tb + Vector3(-0.04, 0, 0) + off, P_HEAD, 0.0]], n)
		_flat(st, [[tt + Vector3(0.075, 0.0, -0.005) + off, P_HEAD, 0.0], [tt + Vector3(0.0, -0.01, 0.025) + off, P_HEAD, 0.0], [tt + Vector3(-0.075, 0.0, -0.005) + off, P_HEAD, 0.0]], n)
	# the legs, feathered dark down to the feet, and the feet
	for sx: float in [1.0, -1.0]:
		var hip := Vector3(sx * 0.05, 0.17, 0.0)
		var ankle := Vector3(sx * 0.055, 0.045, -0.01)
		_stick(st, hip, ankle, 0.036, 0.024, P_BELLY, P_BELLY)
		_stick(st, ankle, ankle + Vector3(0.0, -0.03, -0.005), 0.016, 0.014, P_BILL, P_BILL)
		var foot := ankle + Vector3(0.0, -0.035, -0.005)
		# three toes forward, spread, and one back; each ends in a dark talon
		for t: Vector3 in [Vector3(-0.035, 0.0, -0.07), Vector3(0.0, 0.0, -0.08), Vector3(0.035, 0.0, -0.07), Vector3(0.0, 0.0, 0.055)]:
			var to := foot + Vector3(t.x * sx, -0.005, t.z)
			_stick(st, foot, to, 0.011, 0.008, P_BILL, P_BILL)
			if lod == 0:
				_stick(st, to, to + (to - foot).normalized() * 0.02 + Vector3(0.0, -0.012, 0.0), 0.006, 0.002, P_TIP, P_TIP)
	return st.commit()


## A smooth tube through rings [centre, half width (x), half depth (z)]: a
## body standing up its own axis. Above/front of each ring's middle is
## `front` (its breast), behind it `back`.
static func _tube(st: SurfaceTool, secs: Array, seg: int, back: int, front: int) -> void:
	var rings: Array = []
	var n := secs.size()
	for i in n:
		var s: Array = secs[i]
		var c: Vector3 = s[0]
		var ax := ((secs[mini(i + 1, n - 1)][0] as Vector3) - (secs[maxi(i - 1, 0)][0] as Vector3)).normalized()
		var side := Vector3.RIGHT
		var fwd := ax.cross(side).normalized()  # (toward -z for an axis going up)
		var ring: Array = []
		for k in seg:
			var a := TAU * k / seg
			var dir := side * cos(a) * float(s[1]) + fwd * sin(a) * float(s[2])
			var nrm := (side * cos(a) * maxf(float(s[2]), 1e-4) + fwd * sin(a) * maxf(float(s[1]), 1e-4)).normalized()
			var part := front if fwd.dot(Vector3.FORWARD) * sin(a) > 0.15 else back
			ring.append([c + dir, nrm, part])
		rings.append(ring)
	for i in n - 1:
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in seg:
			var k2 := (k + 1) % seg
			for v: Variant in [r0[k], r1[k], r1[k2], r0[k], r1[k2], r0[k2]]:
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2(0.0, float(v[2]) / 8.0))
				st.set_normal(v[1])
				st.add_vertex(v[0])


## One folded wing on the side `sx`: a shell wrapped round the body from the
## wrist at the front to its back, where the two wings almost meet, from the
## shoulder down to the crossed primaries (rows of `wing`, see above); the
## hand's long feathers part into three at the end.
static func _folded_wing(st: SurfaceTool, wing: Array, sx: float) -> void:
	var across: int = [5, 4, 3][lod]
	var rows: Array = []
	for w: Array in wing:
		var row: Array = []
		for j in across:
			var ang := lerpf(float(w[4]), float(w[5]), float(j) / (across - 1))
			var p := Vector3(sx * float(w[2]) * cos(ang), float(w[0]), float(w[1]) + float(w[3]) * sin(ang))
			var nrm := Vector3(sx * cos(ang) / float(w[2]), 0.0, sin(ang) / float(w[3])).normalized()
			row.append([p, nrm])
		rows.append(row)
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for j in across - 1:
			for v: Variant in [a[j], b[j], b[j + 1], a[j], b[j + 1], a[j + 1]]:
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2(0.0, float(P_WING) / 8.0))
				st.set_normal(v[1])
				st.add_vertex(v[0])
	if lod < 2:
		# the primaries' tips, splayed a little past the wing's end
		var end: Array = rows[rows.size() - 1]
		var base: Vector3 = end[across / 2][0]
		for k in 3:
			var f := float(k - 1)
			var tip := base + Vector3(-sx * 0.012 * (k + 1), -0.03 - 0.012 * (2 - k), 0.06 + 0.012 * f)
			var w0 := base + Vector3(0.0, 0.012, -0.012 + 0.012 * f)
			var w1 := base + Vector3(0.0, -0.012, 0.012 * f + 0.004)
			_flat(st, [[w0, P_WING, 0.0], [tip, P_WING, 0.0], [w1, P_WING, 0.0]], Vector3(sx, 0.0, 0.0))
