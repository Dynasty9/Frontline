class_name LoftedHull
extends RefCounted
## A lofted fuselage. Stations [z, cy, rx, ry_top, ry_bottom, top_scale,
## bottom_scale] run front to back; each is a convex superellipse section of n
## points round (0, cy): p = 2 an ellipse, larger boxier; top/bottom_scale
## narrow the roof or the belly. n = 6 with phase 0 gives the chined, faceted
## section of a stealth airframe. Vertex t = 0 is the right flank at cy,
## t = n / 4 the roof, n / 2 the left flank, 3n / 4 the belly; fractional t
## lies on the facet between two vertices.
## (VmHeli builds its helicopters on it, and VmCore the Apache and the
## Black Hawk.)

var st: Array
var n := 12
var p := 2.0
var ph := 0.0

func _init(stations: Array, pts := 12, power := 2.0, phase := 0.0) -> void:
	st = stations
	n = pts
	p = power
	ph = phase

static func _full(s: Array) -> Array:
	var o := s.duplicate()
	while o.size() < 7:
		o.append(1.0)
	return o

## The section's parameters at z (linear between stations).
func at(z: float) -> Array:
	if z <= float(st[0][0]):
		return _full(st[0])
	for i in st.size() - 1:
		var b: Array = st[i + 1]
		if z <= float(b[0]):
			var fa := _full(st[i])
			var fb := _full(b)
			var f := (z - float(fa[0])) / maxf(float(fb[0]) - float(fa[0]), 1e-5)
			var o := []
			for j in 7:
				o.append(lerpf(float(fa[j]), float(fb[j]), f))
			return o
	return _full(st[st.size() - 1])

func vert(prm: Array, i: int) -> Vector2:
	var a := ph + TAU * float(posmod(i, n)) / float(n)
	var c := cos(a)
	var s := sin(a)
	var x := signf(c) * pow(absf(c), 2.0 / p) * float(prm[2])
	var y := signf(s) * pow(absf(s), 2.0 / p)
	x *= 1.0 + (float(prm[5]) - 1.0) * maxf(s, 0.0) + (float(prm[6]) - 1.0) * maxf(-s, 0.0)
	return Vector2(x, float(prm[1]) + y * (float(prm[3]) if s > 0.0 else float(prm[4])))

func _enorm(prm: Array, i: int) -> Vector2:
	var a := vert(prm, i)
	var b := vert(prm, i + 1)
	var d := b - a
	var nn := Vector2(d.y, -d.x).normalized()
	if nn.dot((a + b) * 0.5 - Vector2(0, float(prm[1]))) < 0.0:
		nn = -nn
	return nn

## The surface point at (z, t), pushed out along the facet normal by grow.
func pt(z: float, t: float, grow := 0.0) -> Vector3:
	var prm := at(z)
	var i := floori(t)
	var f := t - i
	var v := vert(prm, i).lerp(vert(prm, i + 1), f)
	var nn: Vector2
	if f < 0.002:
		nn = (_enorm(prm, i - 1) + _enorm(prm, i)).normalized()
	elif f > 0.998:
		nn = (_enorm(prm, i) + _enorm(prm, i + 1)).normalized()
	else:
		nn = _enorm(prm, i)
	v += nn * grow
	return Vector3(v.x, v.y, z)

func ring(z: float, grow := 0.0) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in n:
		r.append(pt(z, float(i), grow))
	return r

func mesh(key: String, grow := 0.0) -> ArrayMesh:
	var rings := []
	for s: Array in st:
		rings.append(ring(float(s[0]), grow))
	return VehicleModels.solid(rings, key)

## A panel laid on the hull between z0..z1 and t0..t1, standing grow
## proud and depth deep (sx = -1 mirrors it to the left).
func patch(key: String, z0: float, z1: float, t0: float, t1: float, grow := 0.012, depth := 0.03, sx := 1.0) -> ArrayMesh:
	var zs := [z0]
	for s: Array in st:
		if float(s[0]) > z0 + 0.01 and float(s[0]) < z1 - 0.01:
			zs.append(float(s[0]))
	zs.append(z1)
	var ts := [t0]
	for i in range(ceili(t0 + 0.01), floori(t1 - 0.01) + 1):
		ts.append(float(i))
	ts.append(t1)
	var rings := []
	for z: float in zs:
		var r := PackedVector3Array()
		for t: float in ts:
			var q := pt(z, t, grow)
			r.append(Vector3(q.x * sx, q.y, q.z))
		for j in range(ts.size() - 1, -1, -1):
			var q2 := pt(z, ts[j], -depth)
			r.append(Vector3(q2.x * sx, q2.y, q2.z))
		rings.append(r)
	return VehicleModels.solid(rings, key)
