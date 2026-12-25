class_name WildlifeModels
## The meshes Wildlife draws its animals with, built once in code: small and
## soaring birds, bats, ducks, rats, hares, crabs, fish, dolphins, deer,
## coyotes and bears. Their shaders (Wildlife's BIRD, CRITTER and BEAST)
## move the parts each vertex is marked with.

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


## A brown rat: a long low body, a pointed snout, round ears and a long bare
## tail that swings as it runs.
static func rat_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# (up off the ground on its legs: the pointed head, a neck, the body widest
	# over the haunches)
	_loft(st, [[-0.15, 0.0, 0.0, 0.04], [-0.14, 0.01, 0.01, 0.04], [-0.115, 0.02, 0.021, 0.046], [-0.085, 0.027, 0.029, 0.053],
		[-0.06, 0.03, 0.032, 0.056], [-0.03, 0.04, 0.04, 0.06], [0.03, 0.05, 0.048, 0.064], [0.08, 0.048, 0.044, 0.06],
		[0.11, 0.028, 0.028, 0.05], [0.125, 0.0, 0.0, 0.046]], 8, P_BACK, P_BELLY)
	_loft(st, [[-0.158, 0.0, 0.0, 0.04], [-0.15, 0.007, 0.007, 0.04], [-0.143, 0.0, 0.0, 0.04]], 4, P_HEAD, P_HEAD)
	for sx: float in [1.0, -1.0]:
		_flat(st, [[Vector3(sx * 0.013, 0.07, -0.09), P_HEAD, 0.0], [Vector3(sx * 0.03, 0.092, -0.085), P_HEAD, 0.0], [Vector3(sx * 0.026, 0.068, -0.075), P_HEAD, 0.0]], Vector3(sx, 0.4, 0.0).normalized())
		if lod == 0:
			_stick(st, Vector3(sx * 0.017, 0.058, -0.112), Vector3(sx * 0.02, 0.058, -0.115), 0.005, 0.0045, P_TIP, P_TIP)
		# the little legs, pink feet forward
		for z: Variant in ([-0.06, 0.06] if lod < 2 else []):
			_stick(st, Vector3(sx * 0.026, 0.04, z), Vector3(sx * 0.03, 0.006, z - 0.012), 0.009, 0.006, P_BACK, P_HEAD)
			_stick(st, Vector3(sx * 0.03, 0.006, z - 0.012), Vector3(sx * 0.031, 0.004, z - 0.03), 0.006, 0.004, P_HEAD, P_HEAD)
	# the tail, as a thin strip
	var n := 7
	for k in n:
		var z0 := 0.11 + 0.2 * k / n
		var z1 := 0.11 + 0.2 * (k + 1) / n
		var w0 := lerpf(0.007, 0.002, float(k) / n)
		var w1 := lerpf(0.007, 0.002, float(k + 1) / n)
		var y0 := lerpf(0.046, 0.008, float(k) / n)
		var y1 := lerpf(0.046, 0.008, float(k + 1) / n)
		var a := float(k) / n
		var b := float(k + 1) / n
		_flat(st, [[Vector3(-w0, y0, z0), P_HEAD, a], [Vector3(w0, y0, z0), P_HEAD, a], [Vector3(w1, y1, z1), P_HEAD, b]], Vector3.UP)
		_flat(st, [[Vector3(-w0, y0, z0), P_HEAD, a], [Vector3(w1, y1, z1), P_HEAD, b], [Vector3(-w1, y1, z1), P_HEAD, b]], Vector3.UP)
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


## A brown hare: a long back, big haunches, long black-tipped ears up and a
## white scut.
static func hare_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft(st, [[-0.15, 0.0, 0.0, 0.18], [-0.12, 0.05, 0.06, 0.175], [-0.05, 0.075, 0.085, 0.16], [0.05, 0.095, 0.105, 0.155],
		[0.14, 0.1, 0.11, 0.15], [0.2, 0.07, 0.08, 0.14], [0.23, 0.0, 0.0, 0.14]], 8, P_BACK, P_BELLY)
	_loft(st, [[-0.29, 0.0, 0.0, 0.2], [-0.27, 0.025, 0.025, 0.205], [-0.22, 0.05, 0.055, 0.22], [-0.16, 0.05, 0.055, 0.22], [-0.12, 0.044, 0.05, 0.205], [-0.08, 0.0, 0.0, 0.19]], 7, P_BACK, P_BELLY)
	for sx: float in [1.0, -1.0]:
		if lod == 0:
			_stick(st, Vector3(sx * 0.045, 0.24, -0.215), Vector3(sx * 0.052, 0.24, -0.225), 0.012, 0.011, P_TIP, P_TIP)
		# the long ears up and back, cupped forward, black at the tips
		var en := Vector3(sx, 0.1, -0.3).normalized()
		_ear(st, Vector3(sx * 0.015, 0.25, -0.195), Vector3(sx * 0.025, 0.26, -0.16), Vector3(sx * 0.03, 0.37, -0.17), Vector3(sx * 0.04, 0.36, -0.125),
			Vector3(sx * 0.045, 0.43, -0.12), -en * 0.012, P_BACK, P_TIP, P_TIP, 0.0)
		_stick(st, Vector3(sx * 0.035, 0.12, -0.07), Vector3(sx * 0.03, 0.0, -0.09), 0.014, 0.01, P_BELLY, P_BELLY)
		# the big hind leg folded under the haunch: the thigh forward to the
		# knee, back to the heel, and the long foot flat along the ground
		_chain(st, [Vector3(sx * 0.055, 0.16, 0.12), Vector3(sx * 0.07, 0.08, 0.05), Vector3(sx * 0.066, 0.03, 0.15), Vector3(sx * 0.058, 0.014, 0.05), Vector3(sx * 0.055, 0.012, -0.01)],
			[Vector2(0.04, 0.065), Vector2(0.03, 0.04), Vector2(0.018, 0.022), Vector2(0.016, 0.014), Vector2(0.014, 0.01)], P_BACK, 0.0, 6, [], true)
	_loft(st, [[0.2, 0.0, 0.0, 0.17], [0.225, 0.032, 0.03, 0.175], [0.26, 0.0, 0.0, 0.175]], 6, P_BILL, P_BILL)
	return st.commit()


## A fish a third of a metre long: a perch in the rivers, a mackerel at sea
## (the shader paints which). Deepest behind the head, narrowing to the tail
## stock; a big eye, spiny and soft dorsal fins, a pair of fins under the
## chest and behind the gills, an anal fin, and a deep-forked tail.
static func fish_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bend := Vector2(-0.08, 0.22)
	_loft(st, [[-0.172, 0.0, 0.0, -0.004], [-0.165, 0.01, 0.012, -0.003], [-0.148, 0.018, 0.026, 0.0], [-0.12, 0.025, 0.04, 0.004],
		[-0.085, 0.029, 0.05, 0.007], [-0.04, 0.03, 0.054, 0.008], [0.01, 0.027, 0.049, 0.007], [0.055, 0.02, 0.036, 0.005],
		[0.09, 0.012, 0.022, 0.003], [0.115, 0.007, 0.012, 0.001], [0.13, 0.0, 0.0, 0.0]], 10, P_BACK, P_BELLY, bend)
	var side := Vector3.RIGHT
	for sx: float in [1.0, -1.0]:
		# the eye: a gold ring flush with the head, the black pupil standing proud of it
		if lod > 0:
			continue
		var ec := Vector3(sx * 0.02, 0.012, -0.132)
		_stick(st, ec - Vector3(sx * 0.004, 0.0, 0.0), ec, 0.0098, 0.0094, P_HEAD, P_HEAD)
		_stick(st, ec, ec + Vector3(sx * 0.0042, 0.0, 0.0), 0.0058, 0.0052, P_TIP, P_TIP)
		# the fins behind the gills, and under the chest, laid back along the body
		var sn := Vector3(sx * 0.3, 1.0, 0.0).normalized()
		_flat(st, [[Vector3(sx * 0.026, -0.008, -0.098), P_WING, 0.1], [Vector3(sx * 0.044, -0.02, -0.052), P_WING, 0.2], [Vector3(sx * 0.03, -0.022, -0.075), P_WING, 0.15]], sn)
		_flat(st, [[Vector3(sx * 0.01, -0.043, -0.078), P_WING, 0.1], [Vector3(sx * 0.02, -0.07, -0.04), P_WING, 0.2], [Vector3(sx * 0.008, -0.047, -0.045), P_WING, 0.15]], Vector3(sx, -0.3, 0.0).normalized())
	# the tail: two pointed lobes and the fork between
	var rt := Vector3(0.0, 0.011, 0.122)
	var rb := Vector3(0.0, -0.011, 0.122)
	var ut := Vector3(0.0, 0.072, 0.232)
	var lt := Vector3(0.0, -0.072, 0.232)
	var fk := Vector3(0.0, 0.0, 0.192)
	_flat(st, [[rt, P_WING, 0.85], [Vector3(0.0, 0.045, 0.16), P_WING, 0.92], [ut, P_WING, 1.0]], side)
	_flat(st, [[rt, P_WING, 0.85], [ut, P_WING, 1.0], [fk, P_WING, 1.0]], side)
	_flat(st, [[rt, P_WING, 0.85], [fk, P_WING, 1.0], [rb, P_WING, 0.85]], side)
	_flat(st, [[rb, P_WING, 0.85], [fk, P_WING, 1.0], [lt, P_WING, 1.0]], side)
	_flat(st, [[rb, P_WING, 0.85], [lt, P_WING, 1.0], [Vector3(0.0, -0.045, 0.16), P_WING, 0.92]], side)
	# the spiny first dorsal fin (tall at the front) and the soft second, and the anal fin
	var d0 := Vector3(0.0, 0.056, -0.075)
	var d1 := Vector3(0.0, 0.098, -0.05)
	var d2 := Vector3(0.0, 0.088, -0.02)
	var d3 := Vector3(0.0, 0.07, 0.012)
	var d4 := Vector3(0.0, 0.052, 0.018)
	_flat(st, [[d0, P_WING, 0.05], [d1, P_WING, 0.08], [Vector3(0.0, 0.06, -0.03), P_WING, 0.1]], side)
	_flat(st, [[Vector3(0.0, 0.06, -0.03), P_WING, 0.1], [d1, P_WING, 0.08], [d2, P_WING, 0.12]], side)
	_flat(st, [[Vector3(0.0, 0.06, -0.03), P_WING, 0.1], [d2, P_WING, 0.12], [d3, P_WING, 0.2]], side)
	_flat(st, [[Vector3(0.0, 0.06, -0.03), P_WING, 0.1], [d3, P_WING, 0.2], [d4, P_WING, 0.22]], side)
	_flat(st, [[Vector3(0.0, 0.047, 0.022), P_WING, 0.25], [Vector3(0.0, 0.074, 0.04), P_WING, 0.3], [Vector3(0.0, 0.03, 0.07), P_WING, 0.4]], side)
	_flat(st, [[Vector3(0.0, 0.074, 0.04), P_WING, 0.3], [Vector3(0.0, 0.05, 0.078), P_WING, 0.45], [Vector3(0.0, 0.03, 0.07), P_WING, 0.4]], side)
	_flat(st, [[Vector3(0.0, -0.032, 0.035), P_WING, 0.3], [Vector3(0.0, -0.064, 0.055), P_WING, 0.38], [Vector3(0.0, -0.022, 0.078), P_WING, 0.45]], side)
	return st.commit()


## A bottlenose dolphin, 2.2 m: the short beak, the rounded melon, a tall
## curved dorsal fin, flippers, and flukes that beat up and down.
static func dolphin_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bend := Vector2(-0.2, 1.15)
	# (slim from above: the beak, the melon rising behind it, the widest at the
	# flippers, then the tail stock narrowing and deepening to the flukes)
	_loft(st, [[-1.1, 0.0, 0.0, -0.03], [-1.06, 0.028, 0.024, -0.03], [-0.97, 0.042, 0.04, -0.025], [-0.92, 0.065, 0.075, 0.0],
		[-0.85, 0.11, 0.125, 0.03], [-0.7, 0.15, 0.165, 0.04], [-0.45, 0.185, 0.205, 0.03], [-0.15, 0.2, 0.215, 0.02], [0.15, 0.175, 0.2, 0.02],
		[0.45, 0.12, 0.15, 0.03], [0.7, 0.06, 0.1, 0.04], [0.88, 0.032, 0.06, 0.04], [0.98, 0.018, 0.03, 0.035], [1.02, 0.0, 0.0, 0.035]], 12, P_BACK, P_BELLY, bend)
	var side := Vector3.RIGHT
	# the dorsal fin, curving back
	_flat(st, [[Vector3(0, 0.2, -0.12), P_WING, 0.0], [Vector3(0, 0.4, 0.08), P_WING, 0.05], [Vector3(0, 0.21, 0.2), P_WING, 0.1]], side)
	_flat(st, [[Vector3(0, 0.4, 0.08), P_WING, 0.05], [Vector3(0, 0.47, 0.27), P_WING, 0.1], [Vector3(0, 0.21, 0.2), P_WING, 0.1]], side)
	for sx: float in [1.0, -1.0]:
		if lod == 0:
			_stick(st, Vector3(sx * 0.118, 0.04, -0.8), Vector3(sx * 0.13, 0.04, -0.805), 0.016, 0.013, P_TIP, P_TIP)
		# the flukes
		_flat(st, [[Vector3(0, 0.035, 0.92), P_WING, 1.0], [Vector3(sx * 0.3, 0.035, 1.12), P_WING, 1.0], [Vector3(sx * 0.1, 0.035, 1.17), P_WING, 1.0]], Vector3.UP)
		_flat(st, [[Vector3(0, 0.035, 0.92), P_WING, 1.0], [Vector3(sx * 0.1, 0.035, 1.17), P_WING, 1.0], [Vector3(0, 0.035, 1.09), P_WING, 1.0]], Vector3.UP)
		# a flipper
		_flat(st, [[Vector3(sx * 0.15, -0.1, -0.5), P_WING, 0.0], [Vector3(sx * 0.36, -0.2, -0.3), P_WING, 0.0], [Vector3(sx * 0.15, -0.1, -0.36), P_WING, 0.0]], Vector3(0, 1, 0))
	return st.commit()


## A smooth limb or neck: one tube through the points, an ellipse round each
## ([half width (x), half depth across the axis]), so a joint bends instead of
## showing two sticks meeting. The start is buried in the body (left open);
## `cap` domes the end. `uvs` gives each ring's UV (a leg's: which leg, how
## far down it); UV2 x is `w` (1 on the neck: it comes down to graze).
static func _chain(st: SurfaceTool, pts: Array[Vector3], rad: Array[Vector2], part: int, w: float, seg: int, uvs: Array[Vector2] = [], cap := false) -> void:
	seg = maxi(4, int(seg * [1.0, 0.75, 0.5][lod]))
	var n := pts.size()
	var rings: Array = []
	for i in n:
		var ax := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := (Vector3.RIGHT - ax * ax.x).normalized()
		var fwd := ax.cross(side)
		var r := rad[i]
		var ring: Array = []
		for k in seg:
			var a := TAU * k / seg
			var ca := cos(a)
			var sa := sin(a)
			ring.append([pts[i] + side * ca * r.x + fwd * sa * r.y, (side * ca * maxf(r.y, 1e-4) + fwd * sa * maxf(r.x, 1e-4)).normalized(), uvs[i] if i < uvs.size() else Vector2.ZERO])
		rings.append(ring)
	for i in n - 1:
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for k in seg:
			var k2 := (k + 1) % seg
			for v: Array in [r0[k], r1[k], r1[k2], r0[k], r1[k2], r0[k2]]:
				_vert(st, v[0], v[1], v[2], w, part)
	if cap:
		var out := (pts[n - 1] - pts[n - 2]).normalized()
		var tip := pts[n - 1] + out * minf(rad[n - 1].x, rad[n - 1].y) * 0.6
		var last: Array = rings[n - 1]
		for k in seg:
			var a: Array = last[k]
			var b: Array = last[(k + 1) % seg]
			_vert(st, a[0], ((a[1] as Vector3) + out).normalized(), a[2], w, part)
			_vert(st, b[0], ((b[1] as Vector3) + out).normalized(), b[2], w, part)
			_vert(st, tip, out, a[2], w, part)


static func _vert(st: SurfaceTool, p: Vector3, nrm: Vector3, uv: Vector2, w: float, part: int) -> void:
	st.set_uv(uv)
	st.set_uv2(Vector2(w, float(part) / 8.0))
	st.set_normal(nrm)
	st.add_vertex(p)


## An ear: a leaf from its base (front and back corners) out through its
## widest (mf, mb) to the tip, cupped: its middle drawn back by `cup`, so it
## reads as a hollow from the front. The lower half is `part`, the upper
## half's edge `mid` and its tip `tip_part`.
static func _ear(st: SurfaceTool, bf: Vector3, bb: Vector3, mf: Vector3, mb: Vector3, tip: Vector3, cup: Vector3, part: int, mid: int, tip_part: int, w: float) -> void:
	var s0 := (bf + bb) * 0.5 + cup
	var sm := (mf + mb) * 0.5 + cup * 0.7
	if lod == 2:
		s0 = (bf + bb) * 0.5
		sm = (mf + mb) * 0.5
	for t: Array in [[bf, s0, sm, part, part], [bf, sm, mf, part, part], [s0, bb, mb, part, part], [s0, mb, sm, part, part],
			[mf, sm, tip, mid, tip_part], [sm, mb, tip, mid, tip_part]]:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var nrm := (b - a).cross(c - a).normalized()
		_flat(st, [[a, t[3], w], [b, t[3], w], [c, t[4] if c == tip else t[3], w]], nrm)


## A leg from the shoulder or hip down through each joint: one smooth tube to
## the fetlock, wrist or heel, then the hoof or paw (`paw`) through the last
## `foot` points to the toe. UV x is which leg it is (1 fore left, 2 fore
## right, 3 hind left, 4 hind right), UV y how far down it (0 at the hip, 1 at
## the toe): the shader swings it from the hip and lifts the foot as it comes
## forward.
static func _limb(st: SurfaceTool, leg: int, pts: Array[Vector3], rad: Array[Vector2], paw: int, foot: int) -> void:
	var u := float(leg + 1)
	var hy := pts[0].y
	var n := pts.size()
	var uvs: Array[Vector2] = []
	for p in pts:
		uvs.append(Vector2(u, clampf(1.0 - p.y / hy, 0.0, 1.0)))
	var k := n - foot + 1
	_chain(st, pts.slice(0, k), rad.slice(0, k), P_WING, 0.0, 6, uvs.slice(0, k))
	_chain(st, pts.slice(k - 1), rad.slice(k - 1), paw, 0.0, 6, uvs.slice(k - 1), true)


## Four legs, a pair at each hip (left is -x: it faces -z), each through its
## joints [point (the right one), its ring], the last `foot` points the hoof
## or paw.
static func _limbs(st: SurfaceTool, fore: Array, hind: Array, paw: int, foot := 2) -> void:
	for leg in 4:
		var sx := -1.0 if leg % 2 == 0 else 1.0
		var pts: Array[Vector3] = []
		var rad: Array[Vector2] = []
		for j: Array in (fore if leg < 2 else hind):
			var p: Vector3 = j[0]
			pts.append(Vector3(p.x * sx, p.y, p.z))
			rad.append(j[1])
		_limb(st, leg, pts, rad, paw, foot)


## A white-tailed deer, a doe of 1.6 m: a deep chest and slim legs, a long
## neck, big ears, and the tail brown on top and white under (it goes up when
## she runs). The legs bend where a deer's do: the foreleg's elbow tucked
## under the chest and the knee low; the hind leg's ham and stifle, the hock
## high and pointing back, slim cannons and pasterns down to the hooves.
static func deer_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var no := Vector2(INF, INF)
	# the deep chest behind the shoulders, the flank tucked up, the round haunch,
	# and the rump falling away to the tail
	_loft(st, [[-0.68, 0.0, 0.0, 0.88], [-0.63, 0.09, 0.12, 0.88], [-0.54, 0.145, 0.2, 0.84], [-0.4, 0.165, 0.225, 0.8], [-0.2, 0.16, 0.2, 0.81],
		[0.02, 0.148, 0.172, 0.84], [0.22, 0.165, 0.19, 0.84], [0.38, 0.16, 0.18, 0.85], [0.5, 0.125, 0.14, 0.87], [0.57, 0.06, 0.07, 0.89],
		[0.6, 0.0, 0.0, 0.9]], 10, P_BACK, P_BELLY)
	# the neck, deep where it leaves the chest and slim at the throat, up and
	# forward to the long head: they come down together to graze
	_chain(st, [Vector3(0.0, 0.86, -0.4), Vector3(0.0, 0.98, -0.58), Vector3(0.0, 1.12, -0.71), Vector3(0.0, 1.25, -0.79)],
		[Vector2(0.11, 0.17), Vector2(0.085, 0.12), Vector2(0.066, 0.086), Vector2(0.06, 0.072)], P_BACK, 1.0, 8)
	_loft(st, [[-1.08, 0.0, 0.0, 1.19], [-1.05, 0.026, 0.03, 1.19], [-0.98, 0.04, 0.05, 1.21], [-0.9, 0.055, 0.065, 1.25],
		[-0.82, 0.068, 0.078, 1.28], [-0.76, 0.06, 0.065, 1.3], [-0.72, 0.0, 0.0, 1.3]], 8, P_BACK, P_HEAD, no, 1.0)
	# the black nose, and the white band behind it
	_loft(st, [[-1.1, 0.0, 0.0, 1.19], [-1.085, 0.022, 0.022, 1.19], [-1.06, 0.0, 0.0, 1.19]], 5, P_TIP, P_TIP, no, 1.0)
	if lod == 0:
		_loft(st, [[-1.065, 0.0, 0.0, 1.19], [-1.045, 0.031, 0.035, 1.192], [-1.02, 0.0, 0.0, 1.195]], 6, P_BILL, P_BILL, no, 1.0)
	for sx: float in [1.0, -1.0]:
		if lod == 0:
			_stick(st, Vector3(sx * 0.052, 1.3, -0.87), Vector3(sx * 0.06, 1.3, -0.885), 0.014, 0.012, P_TIP, P_TIP, 1.0)
		# the big ears, cupped, held out and turned to listen
		var en := Vector3(0.0, 0.3, -1.0).normalized()
		_ear(st, Vector3(sx * 0.04, 1.33, -0.8), Vector3(sx * 0.05, 1.35, -0.75), Vector3(sx * 0.12, 1.43, -0.8), Vector3(sx * 0.14, 1.39, -0.72),
			Vector3(sx * 0.2, 1.45, -0.75), -en * 0.024, P_BACK, P_BACK, P_TIP, 1.0)
		# a buck's antlers (UV x -2: a doe's are folded away): the main beam
		# back, out and round forward, a brow tine and two points up off it
		var ua := Vector2(-2.0, 0.0)
		var b0 := Vector3(sx * 0.04, 1.34, -0.82)
		var b1 := Vector3(sx * 0.13, 1.45, -0.78)
		var b2 := Vector3(sx * 0.18, 1.5, -0.86)
		var b3 := Vector3(sx * 0.13, 1.53, -0.97)
		_stick(st, b0, b1, 0.018, 0.015, P_HEAD, P_HEAD, 1.0, ua, ua)
		_stick(st, b1, b2, 0.015, 0.012, P_HEAD, P_HEAD, 1.0, ua, ua)
		_stick(st, b2, b3, 0.012, 0.008, P_HEAD, P_HEAD, 1.0, ua, ua)
		if lod < 2:
			_stick(st, b1.lerp(b2, 0.5), Vector3(sx * 0.16, 1.62, -0.82), 0.011, 0.006, P_HEAD, P_HEAD, 1.0, ua, ua)
			_stick(st, b2.lerp(b3, 0.5), Vector3(sx * 0.16, 1.63, -0.93), 0.01, 0.006, P_HEAD, P_HEAD, 1.0, ua, ua)
		if lod == 0:
			_stick(st, Vector3(sx * 0.07, 1.38, -0.81), Vector3(sx * 0.075, 1.47, -0.86), 0.01, 0.006, P_HEAD, P_HEAD, 1.0, ua, ua)
	_loft(st, [[0.55, 0.0, 0.0, 0.88], [0.58, 0.045, 0.022, 0.88], [0.68, 0.055, 0.024, 0.84], [0.77, 0.0, 0.0, 0.8]], 6, P_BACK, P_BILL, no, 0.0, -1.0)
	_limbs(st, [[Vector3(0.1, 0.84, -0.44), Vector2(0.06, 0.12)], [Vector3(0.1, 0.6, -0.36), Vector2(0.048, 0.075)], [Vector3(0.09, 0.45, -0.385), Vector2(0.032, 0.044)],
			[Vector3(0.085, 0.34, -0.405), Vector2(0.027, 0.034)], [Vector3(0.082, 0.2, -0.415), Vector2(0.018, 0.024)], [Vector3(0.08, 0.08, -0.42), Vector2(0.022, 0.028)],
			[Vector3(0.08, 0.04, -0.43), Vector2(0.019, 0.024)], [Vector3(0.08, 0.0, -0.465), Vector2(0.014, 0.016)]],
		[[Vector3(0.11, 0.86, 0.36), Vector2(0.075, 0.15)], [Vector3(0.12, 0.6, 0.3), Vector2(0.06, 0.11)], [Vector3(0.1, 0.47, 0.41), Vector2(0.038, 0.06)],
			[Vector3(0.09, 0.38, 0.5), Vector2(0.025, 0.04)], [Vector3(0.085, 0.22, 0.46), Vector2(0.018, 0.025)], [Vector3(0.08, 0.08, 0.42), Vector2(0.022, 0.028)],
			[Vector3(0.08, 0.04, 0.41), Vector2(0.019, 0.024)], [Vector3(0.08, 0.0, 0.375), Vector2(0.014, 0.016)]], P_TIP)
	return st.commit()


## A coyote, 0.85 m and long-legged: grizzled grey-brown, tawny legs, a narrow
## muzzle, tall cupped ears, and a bushy tail carried low. It stands on its
## toes (furred, the leg's colour): the wrist and the hock are up off the ground.
static func coyote_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var no := Vector2(INF, INF)
	# (a deep chest, the belly tucked up behind it, lean haunches)
	_loft(st, [[-0.43, 0.0, 0.0, 0.5], [-0.39, 0.065, 0.1, 0.49], [-0.3, 0.1, 0.145, 0.47], [-0.16, 0.095, 0.13, 0.48],
		[0.02, 0.078, 0.095, 0.5], [0.18, 0.085, 0.1, 0.5], [0.32, 0.075, 0.085, 0.51], [0.39, 0.0, 0.0, 0.52]], 10, P_BACK, P_BELLY)
	# (the ruff makes the neck thick)
	_chain(st, [Vector3(0.0, 0.48, -0.26), Vector3(0.0, 0.56, -0.36), Vector3(0.0, 0.63, -0.44)],
		[Vector2(0.08, 0.13), Vector2(0.072, 0.1), Vector2(0.06, 0.075)], P_BACK, 1.0, 8)
	_loft(st, [[-0.72, 0.0, 0.0, 0.58], [-0.7, 0.018, 0.02, 0.585], [-0.62, 0.028, 0.032, 0.6], [-0.54, 0.055, 0.055, 0.635],
		[-0.46, 0.068, 0.07, 0.655], [-0.41, 0.0, 0.0, 0.66]], 8, P_BACK, P_HEAD, no, 1.0)
	_loft(st, [[-0.735, 0.0, 0.0, 0.58], [-0.72, 0.014, 0.014, 0.58], [-0.7, 0.0, 0.0, 0.58]], 5, P_TIP, P_TIP, no, 1.0)
	for sx: float in [1.0, -1.0]:
		if lod == 0:
			_stick(st, Vector3(sx * 0.042, 0.66, -0.555), Vector3(sx * 0.05, 0.662, -0.565), 0.01, 0.009, P_TIP, P_TIP, 1.0)
		# tall pointed ears, cupped forward, dark at the tips
		var en := Vector3(0.0, 0.2, -1.0).normalized()
		_ear(st, Vector3(sx * 0.02, 0.69, -0.5), Vector3(sx * 0.075, 0.68, -0.45), Vector3(sx * 0.038, 0.75, -0.492), Vector3(sx * 0.078, 0.745, -0.458),
			Vector3(sx * 0.065, 0.81, -0.475), -en * 0.014, P_BACK, P_BACK, P_TIP, 1.0)
	# the bushy tail carried low, black at the tip
	_loft(st, [[0.36, 0.0, 0.0, 0.49], [0.4, 0.035, 0.04, 0.46], [0.5, 0.05, 0.055, 0.38], [0.58, 0.044, 0.047, 0.29], [0.64, 0.0, 0.0, 0.22]], 7, P_BACK, P_BELLY, no, 0.0, -1.0)
	_loft(st, [[0.59, 0.0, 0.0, 0.28], [0.61, 0.036, 0.038, 0.255], [0.66, 0.0, 0.0, 0.2]], 6, P_TIP, P_TIP, no, 0.0, -1.0)
	_limbs(st, [[Vector3(0.06, 0.5, -0.27), Vector2(0.04, 0.08)], [Vector3(0.065, 0.33, -0.22), Vector2(0.032, 0.048)], [Vector3(0.055, 0.2, -0.25), Vector2(0.022, 0.03)],
			[Vector3(0.05, 0.1, -0.27), Vector2(0.018, 0.022)], [Vector3(0.05, 0.04, -0.28), Vector2(0.02, 0.024)], [Vector3(0.05, 0.0, -0.32), Vector2(0.02, 0.016)]],
		[[Vector3(0.07, 0.5, 0.24), Vector2(0.05, 0.1)], [Vector3(0.075, 0.33, 0.2), Vector2(0.042, 0.075)], [Vector3(0.065, 0.24, 0.28), Vector2(0.028, 0.045)],
			[Vector3(0.058, 0.16, 0.335), Vector2(0.018, 0.026)], [Vector3(0.052, 0.04, 0.29), Vector2(0.018, 0.022)], [Vector3(0.05, 0.0, 0.25), Vector2(0.02, 0.016)]], P_WING)
	return st.commit()


## A black bear, 1.6 m: a heavy body higher at the rump, thick legs on broad
## flat paws (it walks on its soles), a short neck, a broad head with small
## round ears, and a pale muzzle.
static func bear_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var no := Vector2(INF, INF)
	# (a hump of muscle over the shoulders, the back sagging behind it, the rump high)
	_loft(st, [[-0.68, 0.0, 0.0, 0.6], [-0.62, 0.16, 0.19, 0.6], [-0.5, 0.25, 0.29, 0.61], [-0.36, 0.28, 0.33, 0.63], [-0.12, 0.29, 0.3, 0.6],
		[0.18, 0.3, 0.31, 0.61], [0.4, 0.27, 0.285, 0.63], [0.54, 0.17, 0.18, 0.63], [0.62, 0.0, 0.0, 0.6]], 10, P_BACK, P_BELLY)
	_chain(st, [Vector3(0.0, 0.66, -0.46), Vector3(0.0, 0.7, -0.62), Vector3(0.0, 0.73, -0.76)],
		[Vector2(0.18, 0.2), Vector2(0.17, 0.19), Vector2(0.14, 0.15)], P_BACK, 1.0, 8, [], true)
	# the big round head, broader than it is tall, and the pale muzzle out in front of it
	_loft(st, [[-0.88, 0.0, 0.0, 0.73], [-0.86, 0.11, 0.09, 0.73], [-0.8, 0.165, 0.135, 0.745], [-0.74, 0.165, 0.135, 0.742], [-0.69, 0.13, 0.11, 0.735], [-0.65, 0.0, 0.0, 0.725]], 8, P_BACK, P_BACK, no, 1.0)
	_loft(st, [[-1.02, 0.0, 0.0, 0.67], [-1.0, 0.04, 0.04, 0.67], [-0.94, 0.06, 0.056, 0.68], [-0.86, 0.08, 0.075, 0.7], [-0.8, 0.0, 0.0, 0.71]], 7, P_HEAD, P_HEAD, no, 1.0)
	_loft(st, [[-1.035, 0.0, 0.0, 0.675], [-1.02, 0.028, 0.025, 0.675], [-1.0, 0.0, 0.0, 0.675]], 5, P_TIP, P_TIP, no, 1.0)
	for sx: float in [1.0, -1.0]:
		if lod == 0:
			_stick(st, Vector3(sx * 0.07, 0.79, -0.85), Vector3(sx * 0.078, 0.79, -0.866), 0.013, 0.011, P_TIP, P_TIP, 1.0)
		# small round ears, well apart
		_stick(st, Vector3(sx * 0.1, 0.83, -0.76), Vector3(sx * 0.115, 0.885, -0.755), 0.042, 0.036, P_BACK, P_BACK, 1.0)
	_limbs(st, [[Vector3(0.15, 0.58, -0.38), Vector2(0.11, 0.16)], [Vector3(0.155, 0.36, -0.33), Vector2(0.09, 0.11)], [Vector3(0.15, 0.2, -0.355), Vector2(0.07, 0.08)],
			[Vector3(0.145, 0.1, -0.375), Vector2(0.065, 0.07)], [Vector3(0.145, 0.04, -0.42), Vector2(0.075, 0.05)], [Vector3(0.145, 0.0, -0.5), Vector2(0.07, 0.03)]],
		[[Vector3(0.16, 0.6, 0.36), Vector2(0.13, 0.18)], [Vector3(0.165, 0.38, 0.3), Vector2(0.1, 0.12)], [Vector3(0.155, 0.2, 0.36), Vector2(0.075, 0.085)],
			[Vector3(0.15, 0.1, 0.42), Vector2(0.07, 0.075)], [Vector3(0.15, 0.04, 0.34), Vector2(0.075, 0.05)], [Vector3(0.15, 0.0, 0.24), Vector2(0.07, 0.03)]], P_TIP, 3)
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
