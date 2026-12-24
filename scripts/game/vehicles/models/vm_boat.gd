class_name VmBoat
extends RefCounted
## Procedural models: boats and the SDV.
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys must be unique per shape).
##
## The map has no water yet, so a boat sits with its keel on y = 0 (on a
## trailer, or beached) and its outboards trimmed up just clear of the ground.
## Planing hulls are lofted through many cross-sections (a V-bottom with hard
## chines, sharp at the stem, flat at the transom); inflatable tubes are runs
## of capsules along the outline.
##
## Each boat's builder has a file of its own (VmZodiac, VmMotorboat, VmRhib,
## VmSdv, VmSurc, VmScooter); this one picks the builder by key and keeps the
## parts they share.

## Every model key this file builds (the Field Manual's model pages list them).
const KEYS: Array[String] = ["assault_boat", "motorboat", "rhib", "sdv", "speedboat_minigun", "speedboat_hmg", "water_scooter"]

## Station spacing along a hull, transom (0) to stem (1): closer toward the
## bow, where the shape changes fastest.
const US := [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.58, 0.66, 0.73, 0.79, 0.84, 0.88, 0.915, 0.945, 0.97, 0.988, 1.0]

## Planing hulls (see _station): z0 the transom, len, b sheer half-beam, bc
## chine half-beam, kh keel half-width, ys0/ys1 sheer height aft/at the stem,
## dr0/dr1 deadrise aft/forward (rad), fore where the forefoot starts to rise
## (0..1 from the transom), kb keel height at the stem and kp its curve,
## ent/entc where the sheer/chine start to narrow, pb/pc how full the bow is in
## plan, cl chine lift toward the bow; kn/th a knuckle (that fraction of the
## way from the chine to the sheer) with the sides tumbling home above it;
## marks: depths below the sheer where a painted stripe runs (extra section
## points there keep the stripe on flat faces).
const MOTORBOAT := {"z0": 2.9, "len": 5.9, "b": 1.12, "bc": 0.82, "kh": 0.03, "ys0": 0.9, "ys1": 1.28, "dr0": 0.33, "dr1": 0.9,
	"fore": 0.45, "kb": 1.02, "kp": 2.2, "ent": 0.4, "entc": 0.3, "pb": 2.3, "pc": 1.6, "cl": 0.12, "marks": [0.25, 0.15]}
const RHIB := {"z0": 3.75, "len": 7.85, "b": 1.08, "bc": 0.98, "kh": 0.04, "ys0": 0.82, "ys1": 1.12, "dr0": 0.42, "dr1": 0.95,
	"fore": 0.42, "kb": 0.88, "kp": 2.0, "ent": 0.35, "entc": 0.3, "pb": 1.8, "pc": 1.5, "cl": 0.1}
const SURC := {"z0": 5.7, "len": 11.8, "b": 1.55, "bc": 1.38, "kh": 0.05, "ys0": 1.3, "ys1": 1.75, "dr0": 0.36, "dr1": 0.95,
	"fore": 0.4, "kb": 1.38, "kp": 2.0, "ent": 0.5, "entc": 0.4, "pb": 1.8, "pc": 1.4, "cl": 0.12, "kn": 0.55, "th": 0.9}
const SCOOTER := {"z0": 1.48, "len": 3.18, "b": 0.6, "bc": 0.5, "kh": 0.02, "ys0": 0.4, "ys1": 0.55, "dr0": 0.38, "dr1": 0.85,
	"fore": 0.4, "kb": 0.42, "kp": 2.0, "ent": 0.45, "entc": 0.35, "pb": 2.8, "pc": 2.0, "cl": 0.05, "marks": [0.12, 0.075]}

const STAINLESS := Color(0.62, 0.63, 0.63)


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"assault_boat":
			VmZodiac.build(k, team)
		"motorboat":
			VmMotorboat.build(k, rng_seed, team)
		"rhib":
			VmRhib.build(k, team)
		"sdv":
			VmSdv.build(k, team)
		"speedboat_minigun":
			VmSurc.build(k, team, false)
		"speedboat_hmg":
			VmSurc.build(k, team, true)
		"water_scooter":
			VmScooter.build(k, rng_seed)
		_:
			return false
	return true


# --- hull geometry -----------------------------------------------------------------
## A hull station is [z, side]: side is the right half of the cross-section as
## [x, y, x, y, ...] from the keel up to the sheer, heights rising, with the
## same number of points at every station of one hull.

static func _station(p: Dictionary, u: float) -> Array:
	var s := clampf((u - float(p["ent"])) / (1.0 - float(p["ent"])), 0.0, 1.0)
	var sc := clampf((u - float(p["entc"])) / (1.0 - float(p["entc"])), 0.0, 1.0)
	var f := clampf((u - float(p["fore"])) / (1.0 - float(p["fore"])), 0.0, 1.0)
	var bs: float = float(p["b"]) * (1.0 - pow(s, float(p["pb"])))
	var kh: float = float(p["kh"]) * (1.0 - s)
	var bc: float = clampf(float(p["bc"]) * (1.0 - pow(sc, float(p["pc"]))), kh, maxf(bs, kh))
	var ky: float = float(p["kb"]) * pow(f, float(p["kp"]))
	var ys := _sheer(p, u)
	var dr := lerpf(float(p["dr0"]), float(p["dr1"]), pow(u, 1.5))
	var cy := clampf(ky + (bc - kh) * tan(dr) + float(p["cl"]) * pow(u, 3.0), ky, ys - 0.03)
	var side := [kh, ky, bc, cy]
	if p.has("kn"):
		side.append_array([bs, lerpf(cy, ys, float(p["kn"])), bs * float(p["th"]), ys])
	else:
		# extra points on the topsides at "marks" (depths below the sheer), so a
		# painted stripe there lies on flat faces of the hull, not across them
		for d: Variant in p.get("marks", []):
			var y := clampf(ys - float(d), cy, ys)
			side.append_array([lerpf(bc, bs, (y - cy) / maxf(ys - cy, 1e-5)), y])
		side.append_array([bs, ys])
	# keep the section convex: a deep-V bow can't flare out above its chine,
	# so there the chine eases onto the straight line from keel to sheer
	var n := side.size() >> 1
	for _pass in 2:
		for i in range(1, n - 1):
			var ay: float = side[i * 2 - 1]
			var cy2: float = side[i * 2 + 3]
			var t := (float(side[i * 2 + 1]) - ay) / maxf(cy2 - ay, 1e-5)
			var xc := lerpf(side[i * 2 - 2], side[i * 2 + 2], t)
			if float(side[i * 2]) < xc + 0.004:
				side[i * 2] = xc + 0.004
	return [float(p["z0"]) - u * float(p["len"]), side]


static func _sheer(p: Dictionary, u: float) -> float:
	return float(p["ys0"]) + (float(p["ys1"]) - float(p["ys0"])) * u * u


## Where the stem is at height y (on the forefoot's curve).
static func _stem(p: Dictionary, y: float) -> float:
	var f := pow(clampf(y / float(p["kb"]), 0.0, 1.0), 1.0 / float(p["kp"]))
	return float(p["z0"]) - (float(p["fore"]) + f * (1.0 - float(p["fore"]))) * float(p["len"])


## The station parameter (0 transom .. 1 stem) at z.
static func _u(p: Dictionary, z: float) -> float:
	return clampf((float(p["z0"]) - z) / float(p["len"]), 0.0, 1.0)


## The stations between u0 and u1 (both ends included).
static func _hull(p: Dictionary, u0 := 0.0, u1 := 1.0) -> Array:
	var out := [_station(p, u0)]
	for u: Variant in US:
		if u > u0 + 0.004 and u < u1 - 0.004:
			out.append(_station(p, u))
	out.append(_station(p, u1))
	return out


## Half-width of a section at height y.
static func _hw(side: Array, y: float) -> float:
	var n := side.size() >> 1
	if y <= float(side[1]):
		return side[0]
	for i in range(1, n):
		var y1: float = side[i * 2 + 1]
		if y <= y1:
			var y0: float = side[i * 2 - 1]
			return lerpf(side[i * 2 - 2], side[i * 2], (y - y0) / maxf(y1 - y0, 1e-5))
	return side[n * 2 - 2]


static func _top(st: Array) -> float:
	var side: Array = st[1]
	return side[side.size() - 1]


static func _beam(st: Array) -> float:
	var side: Array = st[1]
	return side[side.size() - 2]


## The hull section between heights y0 and y1 (clamped to the hull) as a
## convex ring; `crown` raises the middle of the top (a cambered deck),
## `inset` pulls the sides in.
static func _band(st: Array, y0: float, y1: float, crown := 0.0, inset := 0.0) -> PackedVector3Array:
	var z: float = st[0]
	var side: Array = st[1]
	var n := side.size() >> 1
	var a := clampf(y0, side[1], side[n * 2 - 1])
	var b := clampf(y1, side[1], side[n * 2 - 1])
	var ys := []
	for i in n:
		ys.append(clampf(side[i * 2 + 1], a, b))
	var r := PackedVector3Array()
	for y: Variant in ys:
		r.append(Vector3(maxf(_hw(side, y) - inset, 0.0), y, z))
	r.append(Vector3(0, b + crown, z))
	for i in range(n - 1, -1, -1):
		r.append(Vector3(-maxf(_hw(side, ys[i]) - inset, 0.0), ys[i], z))
	return r


## A thin skin on one side (s = +-1) of the hull between heights y0 and y1:
## `out` proud of the hull, `inn` into it (topsides, a painted stripe).
static func _skin(st: Array, y0: float, y1: float, out: float, inn: float, s: float) -> PackedVector3Array:
	var z: float = st[0]
	var side: Array = st[1]
	var n := side.size() >> 1
	var a := clampf(y0, side[1], side[n * 2 - 1])
	var b := clampf(y1, side[1], side[n * 2 - 1])
	var wa := _hw(side, a)
	var wb := _hw(side, b)
	return PackedVector3Array([Vector3(s * (wa + out), a, z), Vector3(s * (wb + out), b, z), Vector3(s * (wb - inn), b, z), Vector3(s * (wa - inn), a, z)])


static func _band_mesh(sts: Array, y0: float, y1: float, crown := 0.0, inset := 0.0) -> ArrayMesh:
	var rings := []
	for st: Variant in sts:
		rings.append(_band(st, y0, y1, crown, inset))
	return _faired(rings)


## Below this many degrees between neighbouring facets, plating lofted
## through the stations is shaded as one fair curve.
const FAIR := 28.0

## A hull (or a strake of it) lofted through its stations and shaded fair:
## normals are averaged across the gentle bends from station to station and
## round a rounded section, while the chines, the keel's V and the sheer stay
## sharp, as on a moulded or plated hull. Shaded a facet per station, a bow
## read as a fan of planks. Same vertices as VehicleModels.solid; cached by
## shape.
static func _faired(rings: Array) -> ArrayMesh:
	return VehicleProfiles.loft(rings, FAIR)


## A piece of the hull's section between za and zb (a bulkhead, a transom, a
## seat box built into the hull).
static func _slab(p: Dictionary, key: String, za: float, zb: float, y0: float, y1: float, inset := 0.0) -> ArrayMesh:
	return VehicleModels.solid([_band(_station(p, _u(p, za)), y0, y1, 0.0, inset), _band(_station(p, _u(p, zb)), y0, y1, 0.0, inset)], key)


## A non-skid deck overlay `t` thick, `inset` in from the sheer.
static func _deck_mesh(key: String, sts: Array, inset: float, t: float) -> ArrayMesh:
	var rings := []
	for st: Variant in sts:
		var ys := _top(st)
		var x := maxf(_beam(st) - inset, 0.02)
		rings.append(VmCore.ring_z([x, ys - 0.03, x, ys + t, -x, ys + t, -x, ys - 0.03], st[0]))
	return VehicleModels.solid(rings, key)


## A strip along a run of points (a rubbing strake, a spray rail): a small
## rectangle across each point, the points in order along z.
static func _strip(key: String, pts: Array, hw: float, hh: float) -> ArrayMesh:
	var rings := []
	for q: Variant in pts:
		var c: Vector3 = q
		rings.append(PackedVector3Array([Vector3(c.x - hw, c.y - hh, c.z), Vector3(c.x + hw, c.y - hh, c.z), Vector3(c.x + hw, c.y + hh, c.z), Vector3(c.x - hw, c.y + hh, c.z)]))
	return VehicleModels.solid(rings, key)


## A ring at height y from [x, z, x, z, ...].
static func _ry(xz: Array, y: float) -> PackedVector3Array:
	return VehicleModels.ring_y(VehicleModels._v2(xz), y)


## A chamfered rectangle outline [x, z, ...]: w wide, l long, centred on zc,
## the corners cut by cf at the front and cr at the back.
static func _rr(w: float, l: float, zc: float, cf: float, cr: float) -> Array:
	var x := w * 0.5
	var f := zc - l * 0.5
	var b := zc + l * 0.5
	return [-x + cf, f, x - cf, f, x, f + cf, x, b - cr, x - cr, b, -x + cr, b, -x, b - cr, -x, f + cf]


## A rounded rectangle outline [x, z, ...]: w wide, l long, centred on zc,
## corner radius rf at the front and rb at the back, k points to a corner.
static func _rnd(w: float, l: float, zc: float, rf: float, rb: float, k := 3) -> Array:
	var out := []
	var x := w * 0.5
	var f := zc - l * 0.5
	var b := zc + l * 0.5
	for c: Variant in [[x - rf, f + rf, rf, -PI / 2], [x - rb, b - rb, rb, 0.0], [-x + rb, b - rb, rb, PI / 2], [-x + rf, f + rf, rf, PI]]:
		for i in k:
			var a: float = float(c[3]) + (PI / 2) * i / (k - 1)
			out.append_array([float(c[0]) + cos(a) * float(c[2]), float(c[1]) + sin(a) * float(c[2])])
	return out


## A streamlined strut outline [x, z, ...]: w thick, c chord from z0 aft.
static func _foil(w: float, c: float, z0: float) -> Array:
	var h := w * 0.5
	return [0.0, z0, h * 0.7, z0 + c * 0.06, h, z0 + c * 0.28, h * 0.8, z0 + c * 0.62, h * 0.12, z0 + c,
		-h * 0.12, z0 + c, -h * 0.8, z0 + c * 0.62, -h, z0 + c * 0.28, -h * 0.7, z0 + c * 0.06]


## A rounded-rectangle (superellipse) ring across z: half-width a, half-height
## b about height yc; e = 2 is an ellipse, higher is squarer.
static func _sring(a: float, b: float, yc: float, z: float, e: float, n := 20) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in n:
		var t := TAU * i / n
		var c := cos(t)
		var s := sin(t)
		r.append(Vector3(a * signf(c) * pow(absf(c), 2.0 / e), yc + b * signf(s) * pow(absf(s), 2.0 / e), z))
	return r


# --- part helpers ------------------------------------------------------------------

## Euler angles that turn +Y onto d (either way along it).
static func _aim(d: Vector3) -> Vector3:
	var n := d.normalized()
	if n.y < 0.0:
		n = -n
	if n.y > 0.99999:
		return Vector3.ZERO
	return Basis(Quaternion(Vector3.UP, n)).get_euler()


## A rod from a to b (rails, ropes, struts).
static func _rod(k: VehicleModels, parent: Node3D, a: Vector3, b: Vector3, r: float, mat: String, col: Variant = null, segs := 6, shadow := false) -> void:
	VehicleFrames.tube(k, parent, a, b, r, mat, col, segs, shadow)


## An inflatable tube along a path: a capsule per leg, the joints rounding
## themselves off.
static func _tube(k: VehicleModels, parent: Node3D, pts: Array, r: float, mat: String, col: Variant = null) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var mesh: Mesh = VehicleModels._capsule(r, a.distance_to(b) + r * 2.0) if r >= 0.1 else Res.capsule(r, a.distance_to(b) + r * 2.0, 8)
		if r >= 0.1 and not k.wreck:
			# A blown-up tube is round: its section in 24 sides, so its
			# outline and the light along it don't break into flats, and
			# no rings down its straight length, where they add nothing (a
			# wreck's keeps the old one).
			mesh = _round_tube(r, a.distance_to(b) + r * 2.0)
		k._add(parent, mesh, mat, col, (a + b) * 0.5, _aim(b - a))


static var _round_tubes := {}


## A capsule for an inflatable tube's leg, cached by its size.
static func _round_tube(r: float, h: float) -> CapsuleMesh:
	var key := "%.2f,%.2f" % [r, h]
	if not _round_tubes.has(key):
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = h
		m.radial_segments = 24
		m.rings = 3
		_round_tubes[key] = m
	return _round_tubes[key]


## A RIB's jockey seat, `at` the foot of its pedestal on the deck: a moulded
## pedestal the crew straddle, a saddle cushion crowned in its middle and
## rolled over its edges, and a raised bolster at its back to brace against
## when the boat slams through a sea (marine vinyl, the hull's moulding).
static func _jockey(k: VehicleModels, parent: Node3D, at: Vector3, hc: Color) -> void:
	var j := k._pivot(parent, at)
	k._add(j, VehicleModels.solid([_ry(_rr(0.34, 0.5, 0.0, 0.05, 0.05), 0.0), _ry(_rr(0.3, 0.46, 0.0, 0.06, 0.06), 0.49)], "boat_rhib_jockey"), "plain", hc, Vector3.ZERO)
	var vinyl := Color(0.12, 0.12, 0.12)
	k._add(j, VehicleProfiles.loft([_ry(_rnd(0.34, 0.58, 0.0, 0.06, 0.08), 0.488), _ry(_rnd(0.36, 0.6, 0.0, 0.08, 0.1), 0.53),
		_ry(_rnd(0.35, 0.58, 0.0, 0.1, 0.11), 0.585), _ry(_rnd(0.27, 0.5, 0.0, 0.1, 0.1), 0.615)], 50.0), "coated", vinyl, Vector3.ZERO)
	k._add(j, VehicleProfiles.loft([_ry(_rnd(0.34, 0.16, 0.2, 0.05, 0.06), 0.6), _ry(_rnd(0.34, 0.15, 0.205, 0.06, 0.06), 0.69),
		_ry(_rnd(0.28, 0.1, 0.215, 0.04, 0.04), 0.73)], 50.0), "coated", vinyl.lightened(0.03), Vector3.ZERO)
	# the welt round the cushion's edge, catching the light
	k._add(j, VehicleProfiles.loft([_ry(_rnd(0.365, 0.61, 0.0, 0.085, 0.105), 0.55), _ry(_rnd(0.365, 0.61, 0.0, 0.085, 0.105), 0.562)], 50.0, false), "coated", vinyl.darkened(0.3), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	k._fold(j)


## Points every `step` metres along a polyline (both ends kept).
static func _resample(pts: Array, step: float) -> Array:
	var out := [pts[0]]
	var carry := 0.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := a.distance_to(b)
		var t := step - carry
		while t < d:
			out.append(a.lerp(b, t / d))
			t += step
		carry = d - (t - step)
	if (out[out.size() - 1] as Vector3).distance_to(pts[pts.size() - 1]) > step * 0.3:
		out.append(pts[pts.size() - 1])
	return out


## The path pushed `out` outward in plan (away from the centreline, round a
## bow centred on cz) and `up`.
static func _offset(pts: Array, out: float, up: float, cz: float) -> Array:
	var res := []
	for i in pts.size():
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var t := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var nrm := Vector3(-t.z, 0, t.x)
		var p: Vector3 = pts[i]
		if nrm.dot(Vector3(p.x, 0, p.z - cz)) < 0.0:
			nrm = -nrm
		res.append(p + nrm * out + Vector3(0, up, 0))
	return res


## The hardware along an inflatable tube: a rubbing strake low on its outer
## side, a lifeline looped through patches along the top, carrying handles on
## the inboard side. `ax` is the tube's centreline (one side, aft to bow).
static func _tube_kit(k: VehicleModels, parent: Node3D, ax: Array, r: float, cz: float, mat: String, col: Color, s: float) -> void:
	var side := []
	for q: Variant in ax:
		var v: Vector3 = q
		side.append(Vector3(v.x * s, v.y, v.z))
	# (the strake is solid black rubber, darker than the coated cloth it's
	# glued to, so the tube's side reads as two tones)
	_tube(k, parent, _offset(side, r * 0.92, -r * 0.2, cz), 0.045, mat, col.darkened(0.3 if k.wreck else 0.62))
	var rs := _resample(side, r * 1.05)
	var hi := _offset(rs, (r + 0.012) * cos(0.88), (r + 0.012) * sin(0.88), cz)
	var lo := _offset(rs, (r + 0.012) * cos(0.72), (r + 0.012) * sin(0.72), cz)
	var prev: Vector3 = hi[0]
	# The grab line is laid polyester rope rove through the tube's D-rings
	# (a wreck's stays the cloth that burns away).
	var line := "canvas" if k.wreck else "rope"
	for i in range(1, rs.size()):
		var q: Vector3 = hi[i] if i % 2 == 0 else lo[i]
		_rod(k, parent, prev, q, 0.011, line, Color(0.17, 0.17, 0.16), 5)
		if i % 2 == 0:
			k._box(parent, Vector3(0.07, 0.03, 0.07), q, mat, col.lightened(0.08), Vector3.ZERO, false)
		prev = q
	# carrying handles on the inboard top
	var inner := _offset(rs, -(r + 0.01) * cos(1.0), (r + 0.01) * sin(1.0), cz)
	for i in range(2, inner.size() - 3, 4):
		k._box(parent, Vector3(0.05, 0.04, 0.2), inner[i], "rubber", null, Vector3.ZERO, false)


## `text` painted along the topsides of side s (+-1) in VehicleMarkings'
## hull lettering, `height` tall, centred at z `zc` and `below` under the
## sheer, following it up toward the bow; it reads toward the bow on the right
## side and aft on the left, as from a boat alongside.
static func _lettering(k: VehicleModels, m: Node3D, p: Dictionary, s: float, text: String, zc: float, below: float, height: float, col: Color) -> void:
	var project := func(q: Vector2) -> Vector3:
		var z := zc - s * q.x
		var st := _station(p, _u(p, z))
		var y := _sheer(p, _u(p, z)) - below + q.y
		return Vector3(s * (_hw(st[1], y) + 0.004), y, z)
	VehicleMarkings.digits(k, m, text, height, project, Vector3(s, 0, 0), col, Vector2.ZERO, "hull", "paint", true, 0)


## A thin panel laid on the quad face p0-p1-p2-p3 (a window, a hatch, a
## door), `inset` in from its edges, `t` thick, standing `lift` proud of the
## face (outward = away from `inside`).
static func _panel(k: VehicleModels, parent: Node3D, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, inside: Vector3, inset: float, t: float, mat: String, col: Variant = null, lift := 0.0, door := false) -> void:
	var u := ((p1 - p0) + (p2 - p3)) * 0.5
	var v := ((p3 - p0) + (p2 - p1)) * 0.5
	var c := (p0 + p1 + p2 + p3) * 0.25
	var n := u.cross(v).normalized()
	if n.dot(c - inside) < 0.0:
		n = -n
	var x := u.normalized()
	var y := n.cross(x).normalized()
	var rotation := Basis(x, y, n).get_euler()
	var center := c + n * lift
	var size := Vector3(maxf(u.length() - inset * 2.0, 0.02), maxf(v.length() - inset * 2.0, 0.02), t)
	if door:
		VehicleDoors.leaf(k, parent, size, center, mat, col, rotation, 2)
	elif mat == "glass":
		VehicleGlazing.rectangle(k, parent, Vector2(size.x, size.y), center, rotation, false, col, t)
	else:
		k._box(parent, size, center, mat, col, rotation, false)


## A door leaf laid on the quad face p0-p1-p2-p3 as _panel lays a panel there
## (same inset, thickness and lift), with a door's folded edge, gasket and
## screws; its hinges and handle stay with the caller.
static func _leaf(k: VehicleModels, parent: Node3D, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, inside: Vector3, inset: float, t: float, mat: String, col: Variant = null, lift := 0.0) -> void:
	_panel(k, parent, p0, p1, p2, p3, inside, inset, t, mat, col, lift, true)


## A point of a flat [x, z, ...] outline at height y.
static func _pt(xz: Array, i: int, y: float) -> Vector3:
	return Vector3(xz[i * 2], y, xz[i * 2 + 1])


## A horn cleat at pos, its horns along `yaw` (0 = fore and aft).
static func _cleat(k: VehicleModels, parent: Node3D, pos: Vector3, yaw := 0.0, sc := 1.0) -> void:
	VehicleMarine.mooring(k, parent, pos, Vector3(0.2, 0.065, 0.045) * sc, yaw + PI / 2, "cleat", "steel", STAINLESS)


## A propeller on an axis along z: a hub with a tail cone and n twisted blades.
static func _prop(k: VehicleModels, parent: Node3D, pos: Vector3, r: float, n: int, mat: String, col: Variant = null) -> void:
	VehicleMarine.propeller(k, parent, pos, r, n, mat, col)


## An outboard motor hung on a transom. `pos` is its tilt tube on the top of
## the transom's aft face, the leg reaching `leg` below it to the
## anti-ventilation plate; `s` scales it (0.75 a 55 hp tiller motor, 1 a
## 150 hp, 1.15 a 250 hp). It's trimmed up just far enough that the skeg and
## propeller clear the ground. Returns the tilting motor (-z toward the boat).
static func _outboard(k: VehicleModels, parent: Node3D, pos: Vector3, s: float, leg: float, cowl: String, ccol: Variant, low: String, lcol: Variant, key: String) -> Node3D:
	# the clamp bracket on the transom and its tilt tube
	k._box(parent, Vector3(0.26 * s, 0.3 * s, 0.07), pos + Vector3(0, -0.13 * s, -0.02), "gunmetal_w")
	k._cyl(parent, 0.028 * s, 0.028 * s, 0.32 * s, pos + Vector3(0, 0, 0.02), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8, false)
	var mo := k._pivot(parent, pos + Vector3(0, 0, 0.03))
	var th := 0.0
	while th < 1.3:
		var lowest := minf(-(leg + 0.32 * s) * cos(th) + 0.42 * s * sin(th), -(leg + 0.27 * s) * cos(th) + 0.6 * s * sin(th))
		if pos.y + lowest >= 0.03:
			break
		th += 0.02
	mo.rotation.x = -th
	# swivel bracket and the leg, a streamlined strut down to the gearcase
	k._box(mo, Vector3(0.16 * s, 0.3 * s, 0.12 * s), Vector3(0, -0.1 * s, 0.07 * s), low, lcol)
	var c := 0.36 * s
	# (a cast leg, shaded round its streamlined section, crisp at its trailing edge)
	k._add(mo, VehicleProfiles.loft([_ry(_foil(0.17 * s, c, 0.04 * s), 0.0), _ry(_foil(0.1 * s, c * 0.85, 0.08 * s), -leg - 0.07 * s)], 50.0), low, lcol, Vector3.ZERO)
	# anti-ventilation plate, the gearcase torpedo, skeg and propeller
	k._box(mo, Vector3(0.34 * s, 0.018, 0.42 * s), Vector3(0, -leg, 0.28 * s), low, lcol)
	k._add(mo, Res.sphere(0.5, 14), low, lcol, Vector3(0, -leg - 0.1 * s, 0.27 * s), Vector3.ZERO, Vector3(0.15 * s, 0.15 * s, 0.6 * s))
	k._box(mo, Vector3(0.024, 0.2 * s, 0.15 * s), Vector3(0, -leg - 0.21 * s, 0.4 * s), low, lcol, Vector3(-0.3, 0, 0))
	k._box(mo, Vector3(0.05, 0.05, 0.1) * s, Vector3(0, -leg - 0.035 * s, 0.42 * s), "gunmetal_w", null, Vector3.ZERO, false)
	_prop(k, mo, Vector3(0, -leg - 0.1 * s, 0.6 * s), 0.17 * s, 3, "steel", Color(0.48, 0.48, 0.47))
	# the lower cowl (apron), the cowling with its parting line and air intake
	# (moulded like the cowling over it, its corners rounded the same way)
	k._add(mo, VehicleProfiles.loft([_ry(_rnd(0.4 * s, 0.58 * s, 0.29 * s, 0.07 * s, 0.14 * s), -0.045 * s), _ry(_rnd(0.42 * s, 0.6 * s, 0.29 * s, 0.08 * s, 0.15 * s), 0.125 * s)], 50.0), low, lcol, Vector3.ZERO)
	var w := 0.5 * s
	var l := 0.74 * s
	var h := 0.6 * s
	var zc := 0.3 * s
	var y0 := 0.12 * s
	# (a moulded cowling: shaded round its corners and over its shoulder into
	# the top, as the light rolls over a real one; flat facets read as a box.
	# A real cowl's shoulder is one rolled radius into a domed top, so the
	# shoulder is two rings on that curve and the lid a low crown over it,
	# not a step onto a flat cap)
	k._add(mo, VehicleProfiles.loft([_ry(_rnd(w, l, zc, 0.1 * s, 0.2 * s), y0), _ry(_rnd(w * 1.03, l * 1.02, zc + 0.01 * s, 0.11 * s, 0.21 * s), y0 + h * 0.55),
		_ry(_rnd(w * 0.97, l * 0.98, zc + 0.02 * s, 0.105 * s, 0.205 * s), y0 + h * 0.8), _ry(_rnd(w * 0.9, l * 0.93, zc + 0.035 * s, 0.1 * s, 0.19 * s), y0 + h * 0.9),
		_ry(_rnd(w * 0.79, l * 0.86, zc + 0.05 * s, 0.09 * s, 0.17 * s), y0 + h * 0.965), _ry(_rnd(w * 0.6, l * 0.72, zc + 0.07 * s, 0.07 * s, 0.13 * s), y0 + h * 1.015)], 50.0), cowl, ccol, Vector3.ZERO)
	k._add(mo, VehicleModels.solid([_ry(_rr(w + 0.014, l + 0.014, zc, 0.1 * s, 0.17 * s), y0 + 0.015), _ry(_rr(w + 0.014, l + 0.014, zc, 0.1 * s, 0.17 * s), y0 + 0.05 * s)], key + "_band"), low, lcol, Vector3.ZERO)
	k._box(mo, Vector3(w * 0.42, 0.05 * s, 0.03), Vector3(0, y0 + h * 0.8, zc + l * 0.5 + 0.01), "gunmetal_w", null, Vector3.ZERO, false)
	return mo


## Moves a tilted assembly's parts onto its parent, where they already are:
## the Field Manual stands a model on the lowest corner of its parts' boxes,
## and a rotated sub-node's box reaches lower than its parts do.
static func _bake(k: VehicleModels, pv: Node3D) -> void:
	k._fold(pv)


# --- Zodiac F470 ---------------------------------------------------------------------
# --- civilian motorboat -----------------------------------------------------------
# --- RHIB ------------------------------------------------------------------------------
# --- SDV --------------------------------------------------------------------------------
# --- SURC speedboat ------------------------------------------------------------------
# --- water scooter -------------------------------------------------------------------


# --- parts shared by several vehicles' builders ----------------------------------------

## A flat outline [x, z, ...] scaled about (0, zc).
static func _scale_xz(xz: Array, f: float, zc: float) -> Array:
	var out := []
	for i in range(0, xz.size(), 2):
		out.append_array([float(xz[i]) * f, zc + (float(xz[i + 1]) - zc) * f])
	return out
