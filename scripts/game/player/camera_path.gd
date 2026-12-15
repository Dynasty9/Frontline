class_name CameraPath
extends RefCounted
## A camera move for footage (`--cam-path`): key poses at times, flown through
## smoothly, never stopping at a key between the first and the last. Each pose is
## where the camera looks (x, z), how far out it is, its pitch and its heading.
##
##     --cam-path=0,3,36,9,-14,0.4;6,8,10,28,-18,0.3;12,12,-20,40,-22,0.2
##
## is "t,x,z,zoom,pitch,yaw" keys split by ";", times in seconds from the start
## of the battle, the pitch in degrees, the heading in radians. Before the first
## key it holds the first pose and after the last the last one. It eases out of
## the first key and into the last.

const FIELDS := 6

## [t, x, z, zoom, pitch, yaw] each
var keys: Array[PackedFloat32Array] = []


## The path written as the switch takes it; null if it doesn't read.
static func parse(text: String) -> CameraPath:
	var p := CameraPath.new()
	for part: String in text.split(";", false):
		var bits := part.split(",")
		if bits.size() != FIELDS:
			push_warning("--cam-path: a key needs t,x,z,zoom,pitch,yaw: %s" % part)
			return null
		var k := PackedFloat32Array()
		for b: String in bits:
			k.append(float(b))
		p.keys.append(k)
	if p.keys.is_empty():
		return null
	p.keys.sort_custom(func(a: PackedFloat32Array, b: PackedFloat32Array) -> bool: return a[0] < b[0])
	return p


## The pose at `t` seconds: [x, z, zoom, pitch, yaw].
func sample(t: float) -> PackedFloat32Array:
	var n := keys.size()
	if t <= keys[0][0] or n == 1:
		return keys[0].slice(1)
	if t >= keys[n - 1][0]:
		return keys[n - 1].slice(1)
	var i := 0
	while i < n - 2 and t >= keys[i + 1][0]:
		i += 1
	var k1 := keys[i]
	var k2 := keys[i + 1]
	# (the ends are held still: the move eases out of the first key and into the last)
	var k0 := keys[i - 1] if i > 0 else k1
	var k3 := keys[i + 2] if i + 2 < n else k2
	var u := (t - k1[0]) / maxf(0.001, k2[0] - k1[0])
	var out := PackedFloat32Array()
	for f in range(1, FIELDS):
		out.append(_hermite(k0, k1, k2, k3, f, u))
	return out


## A cubic through k1 and k2 whose slopes there are the Catmull-Rom ones for
## unevenly spaced keys (zero at the path's two ends), so the move keeps its
## speed through each key.
static func _hermite(k0: PackedFloat32Array, k1: PackedFloat32Array, k2: PackedFloat32Array, k3: PackedFloat32Array, f: int, u: float) -> float:
	var span := k2[0] - k1[0]
	var m1 := 0.0 if k0 == k1 else (k2[f] - k0[f]) / maxf(0.001, k2[0] - k0[0]) * span
	var m2 := 0.0 if k3 == k2 else (k3[f] - k1[f]) / maxf(0.001, k3[0] - k1[0]) * span
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * k1[f] + (u3 - 2.0 * u2 + u) * m1 + (-2.0 * u3 + 3.0 * u2) * k2[f] + (u3 - u2) * m2
