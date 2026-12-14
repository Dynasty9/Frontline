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
			_zodiac(k, team)
		"motorboat":
			_motorboat(k, rng_seed, team)
		"rhib":
			_rhib(k, team)
		"sdv":
			_sdv(k, team)
		"speedboat_minigun":
			_surc(k, team, false)
		"speedboat_hmg":
			_surc(k, team, true)
		"water_scooter":
			_scooter(k, rng_seed)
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
static func _panel(k: VehicleModels, parent: Node3D, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, inside: Vector3, inset: float, t: float, mat: String, col: Variant = null, lift := 0.0) -> void:
	var u := ((p1 - p0) + (p2 - p3)) * 0.5
	var v := ((p3 - p0) + (p2 - p1)) * 0.5
	var c := (p0 + p1 + p2 + p3) * 0.25
	var n := u.cross(v).normalized()
	if n.dot(c - inside) < 0.0:
		n = -n
	var x := u.normalized()
	var y := n.cross(x).normalized()
	var b := Basis(x, y, n)
	if mat == "glass":
		VehicleGlazing.rectangle(k, parent, Vector2(maxf(u.length() - inset * 2.0, 0.02), maxf(v.length() - inset * 2.0, 0.02)), c + n * lift, b.get_euler(), false, col, t)
	else:
		k._box(parent, Vector3(maxf(u.length() - inset * 2.0, 0.02), maxf(v.length() - inset * 2.0, 0.02), t), c + n * lift, mat, col, b.get_euler(), false)


## A door leaf laid on the quad face p0-p1-p2-p3 as _panel lays a panel there
## (same inset, thickness and lift), with a door's folded edge, gasket and
## screws; its hinges and handle stay with the caller.
static func _leaf(k: VehicleModels, parent: Node3D, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, inside: Vector3, inset: float, t: float, mat: String, col: Variant = null, lift := 0.0) -> void:
	var u := ((p1 - p0) + (p2 - p3)) * 0.5
	var v := ((p3 - p0) + (p2 - p1)) * 0.5
	var c := (p0 + p1 + p2 + p3) * 0.25
	var n := u.cross(v).normalized()
	if n.dot(c - inside) < 0.0:
		n = -n
	var x := u.normalized()
	var y := n.cross(x).normalized()
	VehicleDoors.leaf(k, parent, Vector3(maxf(u.length() - inset * 2.0, 0.02), maxf(v.length() - inset * 2.0, 0.02), t), c + n * lift, mat, col, Basis(x, y, n).get_euler(), 2)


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

## Zodiac F470 combat rubber raiding craft: a U of black Hypalon tube round a
## flat floor, the tube ends running on past a low plywood transom with a
## 55 hp tiller outboard; lifelines, paddles and a fuel tank aboard.
static func _zodiac(k: VehicleModels, team: int) -> void:
	var m := k.root
	# The tubes and the floor are Hypalon: nylon cloth coated in rubber, a
	# soft dull sheen with the weave just showing through, not moulded
	# plastic (a wreck's keep the old finish).
	var tm := "plain_dark" if k.wreck else "coated"
	# (charcoal Hypalon, a shade off black so its black strake and paler seam
	# tapes show on it)
	var tc := Color(0.12, 0.12, 0.125) if k.wreck else Color(0.16, 0.165, 0.16)
	var r := 0.25
	var zt := 1.95  # the transom
	# the tube's centreline: straight sides into a round bow that kicks up
	var right := [Vector3(0.7, 0.27, zt), Vector3(0.7, 0.27, -0.55)]
	for i in range(1, 9):
		var a := PI * 0.5 * i / 8.0
		right.append(Vector3(0.7 * cos(a), 0.27 + 0.15 * pow(sin(a), 2.0), -0.55 - 1.55 * sin(a)))
	var path := right.duplicate()
	for i in range(right.size() - 2, -1, -1):
		var q: Vector3 = right[i]
		path.append(Vector3(-q.x, q.y, q.z))
	_tube(k, m, path, r, tm, tc)
	for s: float in [-1.0, 1.0]:
		# the tube ends: cones past the transom
		k._cyl(m, 0.16, r, 0.3, Vector3(s * 0.7, 0.27, zt + 0.15), Vector3(PI / 2, 0, 0), tm, tc, 16)
		k._add(m, Res.sphere(0.16, 14), tm, tc, Vector3(s * 0.7, 0.27, zt + 0.3))
		# compartment seams round the tube: the glued-on tapes over each
		# bulkhead, paler where the coating's worn on their edges (a wreck's
		# as they were)
		for z: float in [0.95, -0.35]:
			k._cyl(m, r + 0.007, r + 0.007, 0.035, Vector3(s * 0.7, 0.27, z), Vector3(PI / 2, 0, 0), tm, tc.darkened(0.35) if k.wreck else tc.lightened(0.12), 16, false)
		_tube_kit(k, m, right, r, -0.6, tm, tc, s)
		# inflation valves on top
		for z: float in [1.45, 0.2]:
			k._cyl(m, 0.035, 0.035, 0.03, Vector3(s * 0.7, 0.27 + r, z), Vector3.ZERO, "plain", Color(0.3, 0.3, 0.29), 8, false)
	k._cyl(m, 0.035, 0.035, 0.03, Vector3(0.0, 0.42 + r, -2.1), Vector3.ZERO, "plain", Color(0.3, 0.3, 0.29), 8, false)
	# the hull: a shallow V of fabric under a flat floor, rising into the bow
	var rings := []
	for z: Variant in [zt, 1.0, 0.0, -0.55, -0.95, -1.3, -1.6, -1.82, -1.98]:
		var f := clampf((-0.55 - z) / 1.55, 0.0, 1.0)
		var hw := 0.7 * sqrt(1.0 - f * f) - 0.08
		var ky := 0.2 * f * f
		var top := 0.21 + 0.12 * f * f
		rings.append(VmCore.ring_z([0.05, ky, hw * 0.8, ky + 0.07, hw, top, -hw, top, -hw * 0.8, ky + 0.07, -0.05, ky], z))
	k._add(m, VehicleModels.solid(rings, "boat_crrc_floor"), tm, tc.lightened(0.04), Vector3.ZERO)
	# aluminium floorboards: bare treadplate, scuffed dull and grey with salt
	# and boots, a shade lighter than the black of the tubes (in the tubes'
	# grey they read as more fabric; at 0.4 the diamond plate shone pale
	# inside the dark boat from above; a wreck's as before)
	for zz: Variant in [[1.88, 0.94], [0.9, -0.06], [-0.1, -1.0]]:
		k._box(m, Vector3(0.84, 0.02, zz[0] - zz[1]), Vector3(0, 0.218, (zz[0] + zz[1]) * 0.5), "plain_dark" if k.wreck else "tread", Color(0.2, 0.2, 0.2) if k.wreck else Color(0.26, 0.27, 0.26))
	# the transom with its knees and the motor pad
	k._box(m, Vector3(1.02, 0.5, 0.07), Vector3(0, 0.38, zt + 0.02), "paint", Color(0.12, 0.12, 0.12), Vector3(0.1, 0, 0))
	k._box(m, Vector3(0.34, 0.05, 0.15), Vector3(0, 0.635, zt + 0.045), "wood_dark")
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("boat_crrc_knee", [zt - 0.01, 0.6, zt - 0.01, 0.22, zt - 0.36, 0.22], -0.022, 0.022), "paint", Color(0.12, 0.12, 0.12), Vector3(s * 0.3, 0, 0))
	# 55 hp outboard on a tiller, its fuel tank and hose
	var mo := _outboard(k, m, Vector3(0, 0.62, zt + 0.1), 0.78, 0.5, "plain_dark", Color(0.14, 0.14, 0.145), "plain_dark", Color(0.12, 0.12, 0.125), "boat_crrc_ob")
	_rod(k, mo, Vector3(0, 0.1, 0.0), Vector3(0, 0.2, -0.62), 0.024, "gunmetal_w", null, 8, true)
	k._cyl(mo, 0.032, 0.032, 0.16, Vector3(0, 0.215, -0.7), _aim(Vector3(0, 0.1, -0.62)), "rubber", null, 8)
	_bake(k, mo)
	k._box(m, Vector3(0.34, 0.25, 0.5), Vector3(0.24, 0.355, 1.45), "paint", Color(0.27, 0.29, 0.21))
	k._box(m, Vector3(0.04, 0.05, 0.3), Vector3(0.24, 0.5, 1.45), "gunmetal_w", null, Vector3.ZERO, false)
	k._cyl(m, 0.035, 0.035, 0.04, Vector3(0.32, 0.49, 1.27), Vector3.ZERO, "plain", Color(0.18, 0.18, 0.17), 8, false)
	VehicleFrames.cable(k, m, [Vector3(0.24, 0.42, 1.7), Vector3(0.08, 0.62, 2.05)], 0.012, 0.03)
	# two paddles along the tubes, a rucksack and a dry bag lashed amidships
	for s: float in [-1.0, 1.0]:
		var pz := 0.35 if s > 0 else -0.05
		_rod(k, m, Vector3(s * 0.36, 0.25, pz + 0.75), Vector3(s * 0.36, 0.25, pz - 0.55), 0.016, "paint", Color(0.2, 0.21, 0.19), 6, true)
		k._box(m, Vector3(0.15, 0.02, 0.4), Vector3(s * 0.36, 0.25, pz - 0.75), "paint", Color(0.2, 0.21, 0.19))
	# (a soft pack slumped on the floorboards, its lid strapped over, not a
	# crate: a raider's pack is Cordura nylon, the dry bag PVC-coated cloth
	# with its top rolled down three times and buckled; a wreck's as before)
	VehicleCloth.bag(k, m, Vector3(0.42, 0.42, 0.52), Vector3(-0.12, 0.44, 0.35), "canvas" if k.wreck else "nylon", Color(0.33, 0.35, 0.25), Vector3(0, 0.18, 0))
	k._add(m, Res.capsule(0.13, 0.62, 12), "rubber" if k.wreck else "coated", Color(0.1, 0.1, 0.1), Vector3(0.15, 0.36, -0.45), Vector3(0, 0.35, PI / 2))
	if not k.wreck:
		# the rolled top: a flattened roll across the bag's end, its buckle
		var bag_axis := Basis.from_euler(Vector3(0, 0.35, PI / 2)) * Vector3.UP
		var roll_at := Vector3(0.15, 0.35, -0.45) + bag_axis * 0.3
		k._add(m, Res.capsule(0.05, 0.32, 8), "coated", Color(0.13, 0.13, 0.13), roll_at, Vector3(PI / 2, 0.35, 0.0), Vector3(1, 1, 0.75), false)
		k._box(m, Vector3(0.05, 0.03, 0.02), roll_at + Vector3(0, 0.04, 0), "plain_dark", Color(0.08, 0.08, 0.08), Vector3(0, 0.35, 0), false)
	# the bow's towing ring and grab handle
	k._add(m, Res.torus(0.025, 0.05), "gunmetal_w", null, Vector3(0, 0.33, -2.36), Vector3(0, 0, PI / 2))
	k._box(m, Vector3(0.24, 0.04, 0.05), Vector3(0, 0.45 + r - 0.01, -1.98), "rubber", null, Vector3.ZERO, false)
	k._team_mark(m, team, Vector3(0.32, 0.42, zt + 0.07), Vector3(0.2, 0.12, 0.012))


# --- civilian motorboat -----------------------------------------------------------

## A buoyancy vest left lying on a seat, front up: the nylon shell over its
## foam panels, the collar at its neck end, the zip down the middle and two
## webbing straps across it, each with its plastic buckle. `pos` is the
## middle of its underside, `yaw` turns it on the seat.
static func _life_jacket(k: VehicleModels, parent: Node3D, pos: Vector3, yaw: float, col: Color) -> void:
	var v := k._pivot(parent, pos)
	v.rotation.y = yaw
	# (the foam panels make it a soft pad, its corners rounded and its face
	# crowned, not a slab)
	k._add(v, VehicleProfiles.loft([_ry(_rnd(0.36, 0.46, 0.0, 0.07, 0.05), 0.0), _ry(_rnd(0.36, 0.46, 0.0, 0.07, 0.05), 0.03),
		_ry(_rnd(0.31, 0.41, 0.0, 0.055, 0.04), 0.05)], 50.0), "fabric", col, Vector3.ZERO)
	k._box(v, Vector3(0.3, 0.035, 0.09), Vector3(0, 0.06, -0.19), "fabric", col.darkened(0.12), Vector3.ZERO, false)
	k._box(v, Vector3(0.022, 0.006, 0.34), Vector3(0, 0.052, 0.04), "plain_dark", Color(0.1, 0.1, 0.1), Vector3.ZERO, false)
	for z: float in [-0.02, 0.13]:
		k._box(v, Vector3(0.372, 0.008, 0.032), Vector3(0, 0.051, z), "webbing", Color(0.08, 0.08, 0.08), Vector3.ZERO, false)
		k._box(v, Vector3(0.045, 0.014, 0.036), Vector3(0, 0.057, z), "plain_dark", Color(0.12, 0.12, 0.12), Vector3.ZERO, false)
	k._fold(v)


## The bimini top over a runabout's helm: acrylic canvas on three stainless
## bows that all pivot from one deck hinge a side, so the whole top folds
## aft. Most owners leave it up against the sun, the canvas crowned and
## slack between the bows, its valance hanging round the edge, two straps
## holding it back to the stern quarters; a third run with it folded down,
## the canvas zipped into its boot on the laid-back bows. The canvas comes
## in the usual chandlery colours, or matched to the hull's stripe.
static func _bimini(k: VehicleModels, m: Node3D, p: Dictionary, rng_seed: int, stripe: Color) -> void:
	var cloth: Color = [Color(0.13, 0.17, 0.27), Color(0.52, 0.48, 0.39), Color(0.11, 0.11, 0.115), stripe.darkened(0.2)][(rng_seed >> 2) % 4]
	var hz := 0.85  # the hinges, on the gunwale beside the helm bench
	var hst := _station(p, _u(p, hz))
	var hx := _beam(hst) - 0.07
	var hy := _top(hst)
	var top := 2.05
	var bows: Array[float] = [0.25, 0.85, 1.45]
	if (rng_seed >> 4) % 3 == 0:
		# folded: the bows laid back over the stern, the canvas in its boot
		var boot := Vector3(0, hy + 0.32, hz + 1.05)
		for s: float in [-1.0, 1.0]:
			for i in 3:
				_rod(k, m, Vector3(s * hx, hy + 0.02, hz), Vector3(s * 0.8, boot.y - 0.02 + i * 0.03, boot.z - 0.06 + i * 0.05), 0.012, "steel", STAINLESS, 5)
			# the rear support it rests in, down to the quarter
			var qst := _station(p, _u(p, boot.z + 0.35))
			_rod(k, m, Vector3(s * 0.8, boot.y - 0.05, boot.z), Vector3(s * (_beam(qst) - 0.07), _top(qst), boot.z + 0.35), 0.012, "steel", STAINLESS, 5)
		# (the boot: a zipped canvas sleeve round the folded top, its zip
		# along the top, pressed flat and wide by the bows and the cloth
		# folded in it: round, it stood up as a glossy sausage, its sheen one
		# hard line down its length)
		k._add(m, Res.capsule(0.085, 1.72, 10), "canvas", cloth, boot, Vector3(0, 0, PI / 2), Vector3(0.58, 1, 1.3))
		k._box(m, Vector3(1.5, 0.006, 0.014), boot + Vector3(0, 0.05, 0), "plain_dark", Color(0.08, 0.08, 0.08), Vector3.ZERO, false)
		return
	var corner: Array[float] = [top - 0.02, top + 0.02, top - 0.03]
	for b in 3:
		var z: float = bows[b]
		var y: float = corner[b] - 0.05
		var path := [Vector3(-hx, hy + 0.02, hz), Vector3(-0.76, y, z), Vector3(0.76, y, z), Vector3(hx, hy + 0.02, hz)]
		for i in path.size() - 1:
			_rod(k, m, path[i], path[i + 1], 0.013, "steel", STAINLESS, 5)
	# the canvas: crowned across, slack between the bows, its valance turned
	# down along all four edges (columns and rows at the very edge drop)
	var xs: Array[float] = [-0.9, -0.86, -0.5, 0.0, 0.5, 0.86, 0.9]
	var zs: Array[float] = [0.18, 0.23, 0.55, 0.85, 1.15, 1.47, 1.52]
	var pts := PackedVector3Array()
	for j in zs.size():
		var z: float = zs[j]
		var v := clampf((z - 0.25) / 1.2, 0.0, 1.0)
		var ridge := lerpf(corner[0], corner[1], v * 2.0) if v < 0.5 else lerpf(corner[1], corner[2], v * 2.0 - 1.0)
		var sag := 0.025 * absf(sin(v * TAU))
		for i in xs.size():
			var x: float = xs[i]
			var y := ridge + 0.06 * (1.0 - x * x / 0.74) - sag * (1.0 - absf(x) / 0.9)
			if i == 0 or i == xs.size() - 1 or j == 0 or j == zs.size() - 1:
				y -= 0.08
			pts.append(Vector3(x, y, z))
	k._add(m, VehicleMarine.cloth("boat_mb_bimini", pts, xs.size(), zs.size()), "canvas", cloth, Vector3.ZERO)
	# the straps back to the stern quarters that hold it up against the wind
	for s: float in [-1.0, 1.0]:
		var qst := _station(p, _u(p, 2.3))
		VehicleCloth.strap(k, m, [Vector3(s * 0.82, corner[2] - 0.06, 1.5), Vector3(s * (_beam(qst) - 0.07), _top(qst) + 0.02, 2.3)], 0.025, cloth.darkened(0.3), Vector3(1, 0, 0))


## A small open centre-console runabout: a white V-hull with a coloured stripe
## and rub rail, a short foredeck with a bow rail, the console with its wrap
## windscreen, a helm bench and a stern bench, a 115 hp outboard.
static func _motorboat(k: VehicleModels, rng_seed: int, team := -1) -> void:
	var m := k.root
	var p := MOTORBOAT
	var hm := "plain"
	var white := Color(0.86, 0.86, 0.83)
	var stripe: Color = [Color(0.16, 0.24, 0.38), Color(0.42, 0.14, 0.12), Color(0.15, 0.33, 0.33), Color(0.18, 0.28, 0.42)][rng_seed % 4]
	var vinyl := Color(0.86, 0.84, 0.78)
	var sole := 0.4
	var t := 0.06
	var zt: float = p["z0"]
	var zf := -1.5  # where the foredeck starts
	var uf := _u(p, zf)
	var aft := _hull(p, 0.0, uf)
	var fwd := _hull(p, uf, 1.0)
	var all := _hull(p)
	k._add(m, _band_mesh(aft, -9.0, sole), hm, white, Vector3.ZERO)
	k._add(m, _band_mesh(fwd, -9.0, 9.0, 0.05), hm, white, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		# topsides round the cockpit, in two runs so they keep the chine
		var lo := []
		var hi := []
		for st: Variant in aft:
			var side: Array = st[1]
			var cy := maxf(float(side[3]), sole)
			lo.append(_skin(st, sole, cy, 0.0, t, s))
			hi.append(_skin(st, cy, 99.0, 0.0, t, s))
		k._add(m, _faired(lo), hm, white, Vector3.ZERO)
		k._add(m, _faired(hi), hm, white, Vector3.ZERO)
		# the stripe, the rub rail under the sheer, spray rails on the bottom
		var sa := []
		var rail := []
		var chine := []
		var sp1 := []
		var sp2 := []
		for st: Variant in all:
			var side: Array = st[1]
			var ys := _top(st)
			var z: float = st[0]
			sa.append(_skin(st, ys - 0.25, ys - 0.15, 0.005, 0.03, s))
			rail.append(Vector3(s * (_beam(st) + 0.012), ys - 0.03, z))
			if z > -2.6:
				var kp := Vector2(side[0], side[1])
				var cp := Vector2(side[2], side[3])
				chine.append(Vector3(s * (cp.x + 0.012), cp.y - 0.006, z))
				var q1 := kp.lerp(cp, 0.38)
				var q2 := kp.lerp(cp, 0.7)
				sp1.append(Vector3(s * q1.x, q1.y - 0.006, z))
				sp2.append(Vector3(s * q2.x, q2.y - 0.006, z))
		k._add(m, _faired(sa), "plain", stripe, Vector3.ZERO)
		k._add(m, _strip("boat_mb_rail%d" % int(s), rail, 0.02, 0.026), "rubber", Color(0.12, 0.12, 0.12), Vector3.ZERO)
		k._add(m, _strip("boat_mb_chine%d" % int(s), chine, 0.022, 0.01), hm, white, Vector3.ZERO)
		k._add(m, _strip("boat_mb_sp1%d" % int(s), sp1, 0.018, 0.012), hm, white, Vector3.ZERO)
		k._add(m, _strip("boat_mb_sp2%d" % int(s), sp2, 0.018, 0.012), hm, white, Vector3.ZERO)
	# the transom above the sole, notched for the motor, and the splash well
	k._add(m, _slab(p, "boat_mb_tr_lo", zt - 0.07, zt, sole - 0.01, 0.7), hm, white, Vector3.ZERO)
	var ta := _station(p, _u(p, zt - 0.07))
	var tb := _station(p, 0.0)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.solid([_skin(ta, 0.7, 99.0, 0.0, 0.72, s), _skin(tb, 0.7, 99.0, 0.0, 0.72, s)], "boat_mb_tr_hi%d" % int(s)), hm, white, Vector3.ZERO)
	k._add(m, _slab(p, "boat_mb_well", zt - 0.46, zt - 0.06, sole - 0.01, 0.62, 0.02), hm, white, Vector3.ZERO)
	k._add(m, _slab(p, "boat_mb_bulk", zt - 0.5, zt - 0.44, sole - 0.01, 0.84, 0.02), hm, white, Vector3.ZERO)
	# the stern bench in front of it: its moulded base, the cushion and backrest
	k._add(m, _slab(p, "boat_mb_bench", zt - 0.95, zt - 0.5, sole - 0.01, 0.68, 0.03), hm, white, Vector3.ZERO)
	VehicleCab.bench(k, m, Vector3(0, 0.72, zt - 0.73), Vector3(1.55, 0.08, 0.42), Vector3.FORWARD, Vector3(0.03, 0.26, 0.08), "canvas_white", vinyl, 0.0, false, 0.12, 0.02)
	# the centre console: a sloped dash, a wrap windscreen, wheel and throttle
	var cz := -0.25
	k._add(m, VehicleModels.solid([_ry(_rr(0.76, 0.72, cz, 0.1, 0.03), sole - 0.01), _ry(_rr(0.76, 0.72, cz, 0.1, 0.03), 0.98), _ry(_rr(0.7, 0.38, cz - 0.15, 0.08, 0.02), 1.14)], "boat_mb_console", false, 0.03), hm, white, Vector3.ZERO)
	k._box(m, Vector3(0.72, 0.04, 0.4), Vector3(0, 1.15, cz - 0.15), hm, white.darkened(0.1))
	# the windscreen: a raked front pane and two side wings, framed, a grab rail on top
	var smoke := Color(0.2, 0.24, 0.27)
	VehicleGlazing.rectangle(k, m, Vector2(0.6, 0.32), Vector3(0, 1.276, -0.496), Vector3(0.55, 0, 0), false, smoke, 0.012)
	_rod(k, m, Vector3(-0.31, 1.41, -0.41), Vector3(0.31, 1.41, -0.41), 0.016, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		VehicleGlazing.rectangle(k, m, Vector2(0.24, 0.25), Vector3(s * 0.33, 1.27, -0.4), (Basis.from_euler(Vector3(0.0, -s * 0.22, 0)) * Basis(Vector3.UP, PI / 2)).get_euler(), false, smoke, 0.012)
		_rod(k, m, Vector3(s * 0.31, 1.41, -0.41), Vector3(s * 0.31, 1.14, -0.58), 0.016, "gunmetal_w")
		_rod(k, m, Vector3(s * 0.31, 1.41, -0.41), Vector3(s * 0.35, 1.15, -0.27), 0.014, "steel", STAINLESS)
	var dash := Vector3(0.46, 0, 0)  # the dash panel's tilt
	k._box(m, Vector3(0.26, 0.016, 0.15), Vector3(-0.12, 1.07, -0.06), "glass", null, dash, false)
	VehicleCab.steering_wheel(k, m, Vector3(0.12, 1.16, 0.03), 0.165, dash, "rubber", null)
	_rod(k, m, Vector3(0.12, 1.06, -0.03), Vector3(0.12, 1.16, 0.03), 0.02, "gunmetal_w")
	k._add(m, Res.sphere(0.05, 10), "glass", null, Vector3(0.0, 1.16, -0.48))
	k._box(m, Vector3(0.08, 0.1, 0.16), Vector3(0.41, 0.98, -0.05), "gunmetal_w")
	_rod(k, m, Vector3(0.43, 1.0, -0.05), Vector3(0.43, 1.18, 0.02), 0.012, "steel", STAINLESS)
	k._add(m, Res.sphere(0.025, 8), "rubber", null, Vector3(0.43, 1.19, 0.03))
	# a seat on a cool box in front of the console, the helm bench behind it
	k._box(m, Vector3(0.6, 0.34, 0.42), Vector3(0, sole + 0.17, -0.9), hm, white)
	VehicleCab.bench(k, m, Vector3(0, sole + 0.38, -0.9), Vector3(0.62, 0.08, 0.44), Vector3.FORWARD, Vector3.ZERO, "canvas_white", vinyl)
	k._box(m, Vector3(0.88, 0.42, 0.48), Vector3(0, sole + 0.21, 0.72), hm, white)
	VehicleCab.bench(k, m, Vector3(0, sole + 0.46, 0.72), Vector3(0.92, 0.09, 0.5), Vector3.FORWARD, Vector3(0.035, 0.36, 0.09), "canvas_white", vinyl, 0.0, false, 0.18, 0.045)
	# a life jacket thrown on the stern bench, on some boats a second on the
	# cool-box seat; every boat carries them, in whichever colour its owner
	# bought (a wreck's have burned)
	if not k.wreck:
		var vests: Array[Color] = [Color(0.92, 0.4, 0.08), Color(0.78, 0.17, 0.1), Color(0.86, 0.68, 0.1)]
		_life_jacket(k, m, Vector3(-0.2, sole + 0.505, 0.715), 0.15, vests[rng_seed % 3])
		if (rng_seed >> 1) % 2 == 0:
			_life_jacket(k, m, Vector3(0.03, sole + 0.42, -0.9), PI / 2 + 0.1, vests[(rng_seed + 1) % 3])
	_rod(k, m, Vector3(-0.44, sole + 0.93, 1.03), Vector3(0.44, sole + 0.93, 1.03), 0.014, "steel", STAINLESS)
	for s: float in [-1.0, 1.0]:
		_rod(k, m, Vector3(s * 0.44, sole + 0.93, 1.03), Vector3(s * 0.44, sole + 0.45, 0.98), 0.014, "steel", STAINLESS)
	if not k.wreck:
		_bimini(k, m, p, rng_seed, stripe)
	# the bow rail on its stanchions
	var rp := []
	for u: Variant in [uf + 0.03, 0.8, 0.86, 0.91, 0.95, 0.98]:
		var st := _station(p, u)
		rp.append(Vector3(maxf(_beam(st) - 0.08, 0.0), _top(st) + 0.38, st[0]))
	var tip := _station(p, 0.995)
	rp.append(Vector3(0, _top(tip) + 0.36, float(tip[0]) - 0.02))
	for s: float in [-1.0, 1.0]:
		for i in rp.size() - 1:
			var a: Vector3 = rp[i]
			var b: Vector3 = rp[i + 1]
			_rod(k, m, Vector3(s * a.x, a.y, a.z), Vector3(s * b.x, b.y, b.z), 0.014, "steel", STAINLESS)
		for i: int in [0, 2, 4]:
			var a: Vector3 = rp[i]
			_rod(k, m, Vector3(s * a.x, a.y, a.z), Vector3(s * a.x, a.y - 0.38, a.z), 0.013, "steel", STAINLESS)
	var tp: Vector3 = rp[rp.size() - 1]
	_rod(k, m, tp, tp - Vector3(0, 0.36, -0.02), 0.013, "steel", STAINLESS)
	# cleats, a bow navigation light, the stern light's pole
	var bst := _station(p, 0.86)
	_cleat(k, m, Vector3(0, _top(bst) + 0.04, bst[0]))
	# the bow line made off on it, its tail coiled down on the foredeck
	var lz := float(bst[0]) + 0.3
	VehicleMarine.line_coil(k, m, Vector3(0.04, _top(bst) + 0.07, bst[0]), Vector3(0.26, _top(_station(p, _u(p, lz))) + 0.025, lz), 0.12, 0.008, Color(0.82, 0.8, 0.74))
	for s: float in [-1.0, 1.0]:
		for z: Variant in [zt - 0.3, 0.2]:
			var st := _station(p, _u(p, z))
			_cleat(k, m, Vector3(s * (_beam(st) - 0.035), _top(st), z), 0.0, 0.8)
	var nst := _station(p, 0.965)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.nav_light(k, m, Vector3(s * 0.025, _top(nst) + 0.06, float(nst[0]) + 0.05), Vector3(0.045, 0.05, 0.08), s)
	var lst := _station(p, _u(p, zt - 0.2))
	var lx := -(_beam(lst) - 0.035)
	_rod(k, m, Vector3(lx, _top(lst), zt - 0.2), Vector3(lx, _top(lst) + 1.0, zt - 0.2), 0.014, "steel", STAINLESS)
	VehicleFittings.dome_light(k, m, Vector3(lx, _top(lst) + 1.03, zt - 0.2), 0.04, Color(0.9, 0.9, 0.86))
	# the flag of whoever has her now, tied on under the stern light
	VehicleMarine.ensign(k, m, Vector3(lx, _top(lst) + 0.97, zt - 0.18), team, 0.45, 0.28)
	# a non-skid sole between the topsides
	var sr := []
	for st: Variant in aft:
		var x := maxf(_hw(st[1], sole) - t - 0.012, 0.02)
		sr.append(VmCore.ring_z([x, sole - 0.01, x, sole + 0.01, -x, sole + 0.01, -x, sole - 0.01], st[0]))
	k._add(m, VehicleModels.solid(sr, "boat_mb_sole"), "nonslip", Color(0.7, 0.7, 0.68), Vector3.ZERO)
	# two fenders stowed on the sole, a VHF whip on the console
	for f: Variant in [[-0.62, 1.45, 0.25], [-0.46, 1.5, 0.0]]:
		var fz: float = f[1]
		VehicleMarine.fender(k, m, Vector3(f[0], sole + 0.085, fz), 0.075, 0.46, Vector3(PI / 2, f[2], 0), white, stripe)
	k._cyl(m, 0.025, 0.03, 0.08, Vector3(-0.39, 1.0, -0.05), Vector3.ZERO, "gunmetal_w", null, 8, false)
	_rod(k, m, Vector3(-0.39, 1.04, -0.05), Vector3(-0.42, 2.45, 0.12), 0.011, "plain", Color(0.85, 0.85, 0.82), 5)
	# the bow eye and the registration number on both bows
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.56, _stem(p, 0.56) - 0.03), 0.022, 0.045, Vector3.FORWARD, Vector3.RIGHT, "steel", STAINLESS)
	# (a state's letters and her number, three inches high: on a wreck the
	# paint has burned off with it)
	var reg := VehicleMarkings.craft_number(rng_seed, 2, 4)
	for s: float in [-1.0, 1.0]:
		_lettering(k, m, p, s, reg, -1.72, 0.1, 0.076, stripe.darkened(0.3))
	# 115 hp outboard on the transom notch
	_bake(k, _outboard(k, m, Vector3(0, 0.71, zt + 0.04), 0.92, 0.66, "plain", Color(0.86, 0.86, 0.84), "plain", Color(0.7, 0.7, 0.69), "boat_mb_ob"))
	# the PKM it's armed with: on a pintle stepped into the foredeck, where the
	# gunner can kneel behind it, its 100-round box hung on the right (a PK
	# feeds from the right and throws its links and cases out to the left)
	var pz := -1.72
	var pk_deck := _top(_station(p, _u(p, pz)))
	var pk_base := Vector3(0, pk_deck, pz)
	var pk_head := pk_base + Vector3(0, 0.56, 0)
	var pk := k._pivot(m, pk_head)
	k.turret = pk
	# (the round post turns in its socket with the gun, the cradle on top)
	VehicleMounts.pintle(k, pk, pk_base - pk_head, Vector3.ZERO, "gunmetal_w", null, Vector2(0.026, 0.034), Vector2(0.08, 0.13))
	var pk_muzzle := VehicleWeapons.mmg(k, pk, Vector3.ZERO, Vector3(0, 0, -0.98), 1.0, 1.0, true, "gunmetal_w", Color(0.3, 0.3, 0.26), true)
	k.mg_tip = k._tip(pk, pk_muzzle + Vector3(0, 0, -0.02))


# --- RHIB ------------------------------------------------------------------------------

## A centre-console rigid-hulled inflatable: a deep-V grey hull under a dark
## grey collar that rides up at the bow, the console with its windscreen
## under a radar arch, two rows of jockey seats, twin outboards.
static func _rhib(k: VehicleModels, team: int) -> void:
	var m := k.root
	var p := RHIB
	var hm := "plain"
	var hc := Color(0.36, 0.38, 0.4)
	# the collar is coated fabric (Hypalon over nylon), as a CRRC's tubes
	var cm := "plain_dark" if k.wreck else "coated"
	# (a navy RIB's grey Hypalon, its black strake and paler seam tapes on it)
	var cc := Color(0.19, 0.2, 0.21) if k.wreck else Color(0.24, 0.25, 0.26)
	var zt: float = p["z0"]
	var r := 0.28
	var all := _hull(p)
	k._add(m, _band_mesh(all, -9.0, 9.0, 0.0), hm, hc, Vector3.ZERO)
	k._add(m, _deck_mesh("boat_rhib_deck", _hull(p, 0.0, 0.93), 0.09, 0.012), "tread", Color(0.22, 0.23, 0.24), Vector3.ZERO)
	# spray rails along the bottom
	for s: float in [-1.0, 1.0]:
		var sp1 := []
		var sp2 := []
		for st: Variant in _hull(p, 0.0, 0.85):
			var side: Array = st[1]
			var kp := Vector2(side[0], side[1])
			var cp := Vector2(side[2], side[3])
			var q1 := kp.lerp(cp, 0.35)
			var q2 := kp.lerp(cp, 0.68)
			sp1.append(Vector3(s * q1.x, q1.y - 0.008, st[0]))
			sp2.append(Vector3(s * q2.x, q2.y - 0.008, st[0]))
		k._add(m, _strip("boat_rhib_sp1%d" % int(s), sp1, 0.022, 0.014), hm, hc, Vector3.ZERO)
		k._add(m, _strip("boat_rhib_sp2%d" % int(s), sp2, 0.022, 0.014), hm, hc, Vector3.ZERO)
	# the collar: runs along the sheer, kicks up at the bow, its ends past the transom
	var right := [Vector3(1.22, _sheer(p, 0.0) + 0.16, zt + 0.16)]
	for u: float in [0.0, 0.2, 0.4, 0.52, 0.62, 0.7, 0.77, 0.83, 0.88, 0.92, 0.955, 0.98]:
		var st := _station(p, u)
		var kick := 0.36 * pow(clampf((u - 0.45) / 0.55, 0.0, 1.0), 2.0)
		right.append(Vector3(maxf(_beam(st) + 0.14, 0.0), _top(st) + 0.16 + kick, st[0]))
	var nose := Vector3(0, _sheer(p, 1.0) + 0.16 + 0.36, zt - float(p["len"]) + 0.1)
	var path := right.duplicate()
	path.append(nose)
	for i in range(right.size() - 1, -1, -1):
		var q: Vector3 = right[i]
		path.append(Vector3(-q.x, q.y, q.z))
	_tube(k, m, path, r, cm, cc)
	var rk := right.duplicate()
	rk.append(nose)
	for s: float in [-1.0, 1.0]:
		var e: Vector3 = right[0]
		k._cyl(m, 0.19, r, 0.26, Vector3(s * e.x, e.y, e.z + 0.13), Vector3(PI / 2, 0, 0), cm, cc, 16)
		k._add(m, Res.sphere(0.19, 14), cm, cc, Vector3(s * e.x, e.y, e.z + 0.26))
		_tube_kit(k, m, rk, r, -1.5, cm, cc, s)
		for i: int in [2, 5, 8]:
			var a: Vector3 = right[i]
			var b: Vector3 = right[i + 1]
			k._cyl(m, r + 0.008, r + 0.008, 0.04, Vector3(s * a.x, a.y, a.z), _aim(Vector3(s * (b.x - a.x), b.y - a.y, b.z - a.z)), cm, cc.darkened(0.35) if k.wreck else cc.lightened(0.12), 16, false)
	# the centre console under its radar arch
	var cz := -0.75
	var dy := _top(_station(p, _u(p, cz)))
	k._add(m, VehicleModels.solid([_ry(_rr(0.95, 0.85, cz, 0.14, 0.05), dy - 0.03), _ry(_rr(0.95, 0.85, cz, 0.14, 0.05), dy + 0.8), _ry(_rr(0.88, 0.45, cz - 0.17, 0.12, 0.03), dy + 0.98)], "boat_rhib_console", false, 0.035), hm, hc, Vector3.ZERO)
	k._box(m, Vector3(0.78, 0.05, 0.12), Vector3(0, dy + 0.9, cz + 0.27), "gunmetal_w", null, Vector3(0.48, 0, 0), false)
	k._box(m, Vector3(0.3, 0.016, 0.2), Vector3(-0.15, dy + 0.9, cz + 0.2), "glass", null, Vector3(0.48, 0, 0), false)
	VehicleCab.steering_wheel(k, m, Vector3(0.18, dy + 0.98, cz + 0.32), 0.165, Vector3(0.48, 0, 0), "rubber", null)
	k._box(m, Vector3(0.08, 0.1, 0.16), Vector3(0.5, dy + 0.85, cz + 0.2), "gunmetal_w")
	for i in 2:
		_rod(k, m, Vector3(0.52, dy + 0.88, cz + 0.17 + i * 0.06), Vector3(0.52, dy + 1.06, cz + 0.24 + i * 0.06), 0.012, "gunmetal_w")
	# the smoked windscreen and its wings in their rubber seals
	VehicleGlazing.rectangle(k, m, Vector2(0.8, 0.42), Vector3(0, dy + 1.17, cz - 0.4), Vector3(0.42, 0, 0), false, Color(0.2, 0.24, 0.27), 0.014)
	_rod(k, m, Vector3(-0.42, dy + 1.4, cz - 0.31), Vector3(0.42, dy + 1.4, cz - 0.31), 0.016, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		VehicleGlazing.rectangle(k, m, Vector2(0.3, 0.36), Vector3(s * 0.44, dy + 1.15, cz - 0.28), (Basis.from_euler(Vector3(0.0, -s * 0.28, 0)) * Basis(Vector3.UP, PI / 2)).get_euler(), false, Color(0.2, 0.24, 0.27), 0.014)
		_rod(k, m, Vector3(s * 0.42, dy + 1.4, cz - 0.31), Vector3(s * 0.45, dy + 0.98, cz - 0.15), 0.016, "gunmetal_w")
		# side lights on the console's shoulders, the team panel below them
		VehicleFittings.nav_light(k, m, Vector3(s * 0.48, dy + 0.72, cz - 0.2), Vector3(0.03, 0.06, 0.1), s)
		k._team_mark(m, team, Vector3(s * 0.48, dy + 0.4, cz + 0.05), Vector3(0.012, 0.18, 0.36))
	# the arch: two legs a side up to a platform with the radar, lights, whips.
	# Each side is one tube bent up from its front foot, along under the
	# platform's edge and down to its back foot, the feet bolted to the deck on
	# plates; a rail between the legs is clamped on halfway up.
	var ah := dy + 1.95
	var am := "plain"
	var ac := Color(0.5, 0.52, 0.53)
	for s: float in [-1.0, 1.0]:
		VehicleFrames.roll_bar(k, m, [[Vector3(s * 0.62, dy + 0.015, cz - 0.55), Vector3(s * 0.5, ah, cz - 0.05), Vector3(s * 0.5, ah, cz + 0.35), Vector3(s * 0.62, dy + 0.015, cz + 0.85)],
			[Vector3(s * 0.585, dy + 0.75, cz - 0.38), Vector3(s * 0.585, dy + 0.75, cz + 0.68), 0.025]], 0.035, am, ac)
		VehicleFittings.antenna(k, m, Vector3(s * 0.42, ah + 0.02, cz + 0.32), 0.0, Vector3(s * 0.06, 1.98, 0.23), 0.01, "gunmetal_w", null, "whip", Vector3(0.02, 0.025, 0.12))
	k._box(m, Vector3(1.06, 0.05, 0.5), Vector3(0, ah + 0.01, cz + 0.15), am, ac)
	# The radar's radome (a small-boat set's, 0.6 m across and 0.25 m tall): a
	# short upright base, chamfered at its foot where it's bolted down, the
	# cover on it tapering in over a well-rounded shoulder to a low crowned
	# top, and the split line between them. A tall straight wall under a flat
	# cap read as a drum.
	# (A wreck's stays the drum it was.)
	if k.wreck:
		k._cyl(m, 0.3, 0.3, 0.2, Vector3(0, ah + 0.14, cz + 0.12), Vector3.ZERO, "plain", Color(0.82, 0.82, 0.79), 18)
		VehicleMounts.radome(k, m, Vector3(0, ah + 0.24, cz + 0.12), Vector3(1, 0.25, 1) * 0.6, "plain", Color(0.82, 0.82, 0.79))
	else:
		var rd := [Vector2(0.27, 0.0), Vector2(0.29, 0.012), Vector2(0.3, 0.03), Vector2(0.3, 0.105), Vector2(0.296, 0.14), Vector2(0.287, 0.175),
			Vector2(0.268, 0.205), Vector2(0.235, 0.228), Vector2(0.17, 0.244), Vector2(0.08, 0.252), Vector2(0.0, 0.254)]
		k._add(m, VehicleProfiles.revolve(rd, 20, 40.0), "plain", Color(0.82, 0.82, 0.79), Vector3(0, ah + 0.035, cz + 0.12), Vector3(-PI / 2, 0, 0))
		var split := []
		for i in 21:
			var a := TAU * i / 20.0
			split.append(Vector3(0, ah + 0.14, cz + 0.12) + Vector3(cos(a), 0, sin(a)) * 0.3)
		VehicleBody.seam(k, m, split, 0.004)
	# the masthead light's pole runs up into the light's base
	_rod(k, m, Vector3(0, ah + 0.03, cz + 0.36), Vector3(0, ah + 0.63, cz + 0.36), 0.018, am, ac)
	VehicleFittings.dome_light(k, m, Vector3(0, ah + 0.66, cz + 0.36), 0.04, Color(0.9, 0.9, 0.86))
	# a small ensign bent on to the pole under the light, flown aft over the
	# arch as a navy boat flies it underway (clear of the radome below)
	VehicleMarine.ensign(k, m, Vector3(0, ah + 0.6, cz + 0.385), team, 0.5, 0.28)
	VehicleFittings.searchlight(k, m, Vector3(0.36, ah + 0.13, cz - 0.08), Vector3.FORWARD, 0.09, 0.14, "", Vector3.ZERO, "gunmetal_w", null, 0.075)
	k._box(m, Vector3(0.12, 0.06, 0.04), Vector3(-0.32, ah + 0.07, cz - 0.05), "gunmetal_w")
	# The driver perches on the front of the first starboard seat to reach the wheel.
	var seat_z := cz + 1.3
	k.helm_seat = Vector3(0.31, _top(_station(p, _u(p, seat_z))) + 0.69, seat_z - 0.26)
	# two rows of jockey seats, each with a grab bar
	for zr: Variant in [cz + 1.3, cz + 2.15]:
		var sy := _top(_station(p, _u(p, zr)))
		for s: float in [-1.0, 1.0]:
			var x: float = s * 0.38
			if k.wreck:
				k._box(m, Vector3(0.34, 0.5, 0.5), Vector3(x, sy + 0.24, zr), hm, hc)
				VehicleCab.seat(k, m, Vector3(x, sy + 0.55, zr + 0.02), Vector3(0.36, 0.2, 0.6), Vector3.ZERO, Color(0.12, 0.12, 0.12), "rubber")
			else:
				# (upholstered in marine vinyl, a coated cloth that sheds the spray)
				_jockey(k, m, Vector3(x, sy - 0.01, zr + 0.02), hc)
			for dx: float in [-0.13, 0.13]:
				_rod(k, m, Vector3(x + dx, sy + 0.58, zr - 0.25), Vector3(x + dx, sy + 0.84, zr - 0.31), 0.015, "steel", STAINLESS)
			_rod(k, m, Vector3(x - 0.13, sy + 0.84, zr - 0.31), Vector3(x + 0.13, sy + 0.84, zr - 0.31), 0.015, "steel", STAINLESS)
	# a seat box forward of the console with its cushion, the stern locker
	var by := _top(_station(p, _u(p, -1.8)))
	k._box(m, Vector3(1.0, 0.44, 0.62), Vector3(0, by + 0.2, -1.8), hm, hc)
	VehicleCab.bench(k, m, Vector3(0, by + 0.46, -1.8), Vector3(0.96, 0.09, 0.58), Vector3.FORWARD, Vector3.ZERO, "plain_dark" if k.wreck else "coated", Color(0.12, 0.12, 0.12))
	var sy2 := _top(_station(p, _u(p, 2.95)))
	VehicleEquipment.storage(k, m, Vector3(0, sy2 + 0.18, 2.95), Vector3(1.3, 0.4, 0.75), hm, hc.darkened(0.25))
	# bow: an anchor locker hatch hinged at its forward edge (laid on the deck
	# as it rises to the bow), a cleat and the towing eye on the stem
	var hst := _station(p, 0.86)
	var hz := float(hst[0]) + 0.1
	var pitch := atan2(_top(_station(p, _u(p, hz - 0.21))) - _top(_station(p, _u(p, hz + 0.21))), 0.42)
	VehicleFittings.panel_hatch(k, m, Vector3(0, _top(hst) + 0.01, hz), Vector3(0.5, 0.03, 0.42), hm, hc.darkened(0.1), -1.0, true, Vector3(pitch, 0, 0))
	var cst := _station(p, 0.93)
	_cleat(k, m, Vector3(0, _top(cst), cst[0]))
	for s: float in [-1.0, 1.0]:
		_cleat(k, m, Vector3(s * 0.8, _sheer(p, 0.02), zt - 0.2), 0.0, 1.2)
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.62, _stem(p, 0.62) - 0.04), 0.025, 0.05, Vector3.FORWARD, Vector3.RIGHT, "steel", STAINLESS)
	# twin outboards and the tie bar between them
	for s: float in [-1.0, 1.0]:
		_bake(k, _outboard(k, m, Vector3(s * 0.46, _sheer(p, 0.0) + 0.02, zt + 0.04), 1.15, 0.78, "plain_dark", Color(0.12, 0.12, 0.125), "plain_dark", Color(0.1, 0.1, 0.105), "boat_rhib_ob"))
	_rod(k, m, Vector3(-0.46, 0.9, zt + 0.02), Vector3(0.46, 0.9, zt + 0.02), 0.018, "gunmetal_w")


# --- SDV --------------------------------------------------------------------------------

## SEAL Delivery Vehicle Mk 8 Mod 1: a free-flooding torpedo of a hull with a
## squarish section, four canopy hatches over the crew compartment, a mast
## with the periscope, a ducted propeller with cruciform control fins aft,
## and skids under it to sit on.
static func _sdv(k: VehicleModels, team: int) -> void:
	var m := k.root
	var bm := "plain_dark"
	var bc := Color(0.1, 0.1, 0.105)
	var yc := 0.78
	var secs := [[-3.35, 0.06, 0.05, 2.0], [-3.31, 0.26, 0.23, 2.2], [-3.2, 0.43, 0.37, 2.5], [-3.02, 0.57, 0.48, 2.9],
		[-2.78, 0.67, 0.56, 3.0], [-2.48, 0.73, 0.6, 3.2], [-2.15, 0.75, 0.62, 3.3], [1.3, 0.75, 0.62, 3.3],
		[1.75, 0.71, 0.59, 3.1], [2.15, 0.61, 0.51, 2.8], [2.5, 0.46, 0.4, 2.5], [2.8, 0.31, 0.28, 2.3], [3.02, 0.18, 0.17, 2.0]]
	var rings := []
	for q: Variant in secs:
		rings.append(_sring(q[1], q[2], yc, q[0], q[3], 24))
	k._add(m, _faired(rings), bm, bc, Vector3.ZERO)
	# the raised hatch deck over the crew compartment, and its four hatches
	var hd := _rr(1.22, 2.9, -0.5, 0.18, 0.12)
	k._add(m, VehicleModels.solid([_ry(hd, 1.3), _ry(_rr(1.18, 2.86, -0.5, 0.17, 0.11), 1.44)], "boat_sdv_deck", false, 0.03), bm, bc.lightened(0.04), Vector3.ZERO)
	# forward: the pilot's and navigator's canopy, split down the middle, with
	# viewports in its sloped front and sides
	var cb := _rr(1.08, 1.22, -1.33, 0.22, 0.08)
	var ct := _rr(0.84, 0.84, -1.24, 0.16, 0.06)
	k._add(m, VehicleModels.solid([_ry(cb, 1.43), _ry(ct, 1.62)], "boat_sdv_canopy", false, 0.03), bm, bc.lightened(0.08), Vector3.ZERO)
	var cin := Vector3(0, 1.45, -1.3)
	for tt: Variant in [[0.08, 0.44], [0.56, 0.92]]:
		_panel(k, m, _pt(cb, 0, 1.43).lerp(_pt(cb, 1, 1.43), tt[0]), _pt(cb, 0, 1.43).lerp(_pt(cb, 1, 1.43), tt[1]),
			_pt(ct, 0, 1.62).lerp(_pt(ct, 1, 1.62), tt[1]), _pt(ct, 0, 1.62).lerp(_pt(ct, 1, 1.62), tt[0]), cin, 0.03, 0.012, "glass", null, 0.0)
	for f: Variant in [[2, 3], [7, 6]]:
		_panel(k, m, _pt(cb, f[0], 1.43).lerp(_pt(cb, f[1], 1.43), 0.08), _pt(cb, f[0], 1.43).lerp(_pt(cb, f[1], 1.43), 0.45),
			_pt(ct, f[0], 1.62).lerp(_pt(ct, f[1], 1.62), 0.45), _pt(ct, f[0], 1.62).lerp(_pt(ct, f[1], 1.62), 0.08), cin, 0.03, 0.012, "glass", null, 0.0)
	_rod(k, m, Vector3(0, 1.625, -1.64), Vector3(0, 1.625, -0.84), 0.016, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		_rod(k, m, Vector3(s * 0.55, 1.45, -1.8), Vector3(s * 0.55, 1.45, -0.8), 0.018, "gunmetal_w")
		VehicleDoors.pull(k, m, Vector3(s * 0.3, 1.62, -1.0), Vector3.UP, Vector3.BACK, 0.12, 0.01, "gunmetal_w")
	# aft: the passengers' two flat hatches
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.52, 0.04, 1.18), Vector3(s * 0.29, 1.455, 0.33), bm, bc.lightened(0.08))
		k._box(m, Vector3(0.22, 0.012, 0.28), Vector3(s * 0.29, 1.478, 0.08), "glass", null, Vector3.ZERO, false)
		_rod(k, m, Vector3(s * 0.56, 1.46, -0.17), Vector3(s * 0.56, 1.46, 0.83), 0.018, "gunmetal_w")
		VehicleDoors.pull(k, m, Vector3(s * 0.12, 1.475, 0.68), Vector3.UP, Vector3.RIGHT, 0.12, 0.008, "gunmetal_w")
	_rod(k, m, Vector3(0, 1.45, -0.6), Vector3(0, 1.45, 0.95), 0.02, "gunmetal_w")
	# lifting eyes at the deck's corners
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.05, 1.05]:
			VehicleFittings.lifting_eye(k, m, Vector3(s * 0.48, 1.385, z), PI / 2, 0.05, false)
	# the mast with the periscope head and a comms antenna beside it
	k._add(m, VehicleModels.solid([_ry(_foil(0.22, 0.5, -2.55), 1.32), _ry(_foil(0.16, 0.36, -2.47), 1.62)], "boat_sdv_mast"), bm, bc, Vector3.ZERO)
	k._cyl(m, 0.04, 0.04, 0.5, Vector3(0, 1.85, -2.38), Vector3.ZERO, "gunmetal_w", null, 10)
	k._box(m, Vector3(0.09, 0.13, 0.14), Vector3(0, 2.15, -2.39), "gunmetal_w")
	k._box(m, Vector3(0.06, 0.06, 0.012), Vector3(0, 2.17, -2.465), "glass", null, Vector3.ZERO, false)
	_rod(k, m, Vector3(0.0, 1.62, -2.18), Vector3(0.0, 2.02, -2.12), 0.012, "gunmetal_w")
	k._cyl(m, 0.03, 0.03, 0.05, Vector3(0.0, 2.04, -2.12), Vector3.ZERO, "gunmetal_w", null, 8, false)
	# nose: the sonar window and two lamps
	k._add(m, Res.sphere(0.5, 16), "glass", null, Vector3(0, yc - 0.08, -3.22), Vector3.ZERO, Vector3(0.62, 0.42, 0.24))
	for s: float in [-1.0, 1.0]:
		VehicleFittings.searchlight(k, m, Vector3(s * 0.36, yc + 0.28, -3.0), Vector3.FORWARD, 0.06, 0.1)
	# the free-flooding hull's vent grilles and panel seams down each side
	for s: float in [-1.0, 1.0]:
		for zc: float in [-1.5, -0.4, 0.7]:
			k._box(m, Vector3(0.012, 0.2, 0.6), Vector3(s * 0.752, yc - 0.12, zc), "plain_dark", Color(0.05, 0.05, 0.05), Vector3.ZERO, false)
			for i in 4:
				k._box(m, Vector3(0.016, 0.018, 0.56), Vector3(s * 0.755, yc - 0.2 + i * 0.055, zc), bm, bc.lightened(0.05), Vector3.ZERO, false)
		k._box(m, Vector3(0.01, 0.012, 3.4), Vector3(s * 0.752, yc + 0.22, -0.4), "gunmetal_w", null, Vector3.ZERO, false)
		for z: float in [-2.05, 1.2]:
			k._box(m, Vector3(0.01, 0.5, 0.012), Vector3(s * 0.752, yc, z), "gunmetal_w", null, Vector3.ZERO, false)
		# the skids it rests on
		k._add(m, VehicleModels.extrude_x("boat_sdv_skid", [-2.5, 0.26, -2.2, 0.0, 1.7, 0.0, 1.95, 0.26], -0.045, 0.045), "metal_dark", null, Vector3(s * 0.42, 0, 0))
	# tail: the cone's end, cruciform fins and the duct round the propeller
	k._cyl(m, 0.04, 0.17, 0.2, Vector3(0, yc, 3.12), Vector3(PI / 2, 0, 0), bm, bc, 12)
	# (the fins carry the duct: their tips end in its wall, not through it)
	var fin := [2.2, 0.3, 3.05, 0.13, 3.24, 0.575, 2.8, 0.6]
	for s: float in [-1.0, 1.0]:
		var vf := []
		for i in range(0, fin.size(), 2):
			vf.append_array([fin[i], s * float(fin[i + 1])])
		k._add(m, VehicleModels.extrude_x("boat_sdv_vfin%d" % int(s), vf, -0.028, 0.028), bm, bc, Vector3(0, yc, 0))
		var hf := []
		for i in range(0, fin.size(), 2):
			hf.append_array([s * float(fin[i + 1]), fin[i]])
		k._add(m, VehicleModels.loft("boat_sdv_hfin%d" % int(s), hf, hf, -0.028, 0.028), bm, bc, Vector3(0, yc, 0))
	# (the duct is a moulded ring of aerofoil section, smooth all round: a
	# six-sided section stretched along the axis read as a faceted hoop)
	k._add(m, VehicleMarine._ring(0.57, 0.04, 28, 10), bm, bc, Vector3(0, yc, 3.1), Vector3(PI / 2, 0, 0), Vector3(1.0, 4.6, 1.0))
	_prop(k, m, Vector3(0, yc, 2.98), 0.48, 5, "metal_dark")
	k._team_mark(m, team, Vector3(0.62, 1.37, -0.5), Vector3(0.012, 0.08, 0.5))


# --- SURC speedboat ------------------------------------------------------------------

## The Speedboat: a futuristic Small Unit Riverine Craft. A long hard-chined
## hull with a knuckle and tumblehome sides, an armoured cabin amidships with
## slanted glass, a remote weapon station with a 40 mm GMG on the bow, an open
## troop deck aft with a ring-mounted gun (a minigun, or a 12.7 mm HMG on the
## CSAT boat), waterjets at the transom.
static func _surc(k: VehicleModels, team: int, csat: bool) -> void:
	var m := k.root
	var p := SURC
	var hm := "camo_tank_rebel" if csat else "plain"
	var hc: Variant = (null as Variant) if csat else Color(0.4, 0.42, 0.43)
	var dc := Color(0.33, 0.3, 0.23) if csat else Color(0.27, 0.28, 0.29)
	var zt: float = p["z0"]
	var all := _hull(p)
	k._add(m, _band_mesh(all, -9.0, 9.0, 0.0), hm, hc, Vector3.ZERO)
	# the fendering strake along the knuckle, spray rails on the bottom
	for s: float in [-1.0, 1.0]:
		var kn := []
		var sp1 := []
		var sp2 := []
		for st: Variant in all:
			var side: Array = st[1]
			var z: float = st[0]
			if float(side[4]) > 0.05:
				kn.append(Vector3(s * (float(side[4]) + 0.03), side[5], z))
			if z > -4.4:
				var kp := Vector2(side[0], side[1])
				var cp := Vector2(side[2], side[3])
				var q1 := kp.lerp(cp, 0.36)
				var q2 := kp.lerp(cp, 0.7)
				sp1.append(Vector3(s * q1.x, q1.y - 0.01, z))
				sp2.append(Vector3(s * q2.x, q2.y - 0.01, z))
		k._add(m, _strip("boat_surc_fender%d" % int(s), kn, 0.045, 0.07), "rubber", Color(0.11, 0.11, 0.11), Vector3.ZERO)
		k._add(m, _strip("boat_surc_sp1%d" % int(s), sp1, 0.03, 0.018), hm, hc, Vector3.ZERO)
		k._add(m, _strip("boat_surc_sp2%d" % int(s), sp2, 0.03, 0.018), hm, hc, Vector3.ZERO)
	# non-skid decks: the open troop deck aft and the foredeck
	var uc := _u(p, 1.2)
	k._add(m, _deck_mesh("boat_surc_deck_a", _hull(p, 0.005, uc), 0.17, 0.012), "nonslip", dc, Vector3.ZERO)
	k._add(m, _deck_mesh("boat_surc_deck_f", _hull(p, _u(p, -2.3), 0.9), 0.14, 0.012), "nonslip", dc, Vector3.ZERO)
	# armoured bulwarks round the troop deck, capped
	var aft := _hull(p, 0.0, uc)
	for s: float in [-1.0, 1.0]:
		var wr := []
		var cap := []
		for st: Variant in aft:
			var ys := _top(st)
			var x := _beam(st)
			wr.append(VmCore.ring_z([s * x, ys - 0.03, s * (x - 0.09), ys + 0.6, s * (x - 0.16), ys + 0.6, s * (x - 0.07), ys - 0.03], st[0]))
			cap.append(Vector3(s * (x - 0.125), ys + 0.61, st[0]))
		k._add(m, _faired(wr), hm, hc, Vector3.ZERO)
		k._add(m, _strip("boat_surc_cap%d" % int(s), cap, 0.06, 0.015), "gunmetal_w", null, Vector3.ZERO)
	# the bulwarks' ballistic panels: seams down their sloped faces
	for s: float in [-1.0, 1.0]:
		for z: float in [1.75, 2.85, 3.95, 5.05]:
			var st := _station(p, _u(p, z))
			k._box(m, Vector3(0.012, 0.58, 0.025), Vector3(s * (_beam(st) - 0.04), _top(st) + 0.29, z), "gunmetal_w", null, Vector3(0, 0, s * 0.148), false)
	# the transom's bulwark, with a gate in the middle
	var ys0 := _sheer(p, 0.0)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.95, 0.6, 0.07), Vector3(s * 0.85, ys0 + 0.28, zt - 0.05), hm, hc)
	# the cabin: near-vertical armoured walls, a band of steeply slanted glass
	var base := [-1.22, 1.2, 1.22, 1.2, 1.12, -1.6, 0.6, -2.5, -0.6, -2.5, -1.12, -1.6]
	var sill := [-1.19, 1.16, 1.19, 1.16, 1.09, -1.52, 0.57, -2.38, -0.57, -2.38, -1.09, -1.52]
	var roof := [-0.96, 0.95, 0.96, 0.95, 0.9, -0.78, 0.42, -1.32, -0.42, -1.32, -0.9, -0.78]
	var y0 := 1.25
	var y1 := 2.0
	var y2 := 2.66
	k._add(m, VehicleModels.solid([_ry(base, y0), _ry(sill, y1), _ry(roof, y2)], "boat_surc_cab", false, 0.04), hm, hc, Vector3.ZERO)
	# The cabin roof is a working deck (the mast, the radar and the dome are
	# tended from it): non-skid in the deck's colour inside a margin of the
	# cabin's paint, as on the patrol ship, so from above it reads as deck,
	# not as a pale slab in the sun.
	if not k.wreck and not k.burnt:
		var rm := _scale_xz(roof, 0.93, -0.15)
		k._add(m, VehicleModels.solid([_ry(rm, y2), _ry(rm, y2 + 0.012)], "boat_surc_roofmat"), "nonslip", dc, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	k._add(m, VehicleModels.solid([_ry(_scale_xz(sill, 1.012, -0.4), y1 - 0.035), _ry(_scale_xz(sill, 1.012, -0.4), y1 + 0.01)], "boat_surc_sill"), "gunmetal_w", null, Vector3.ZERO)
	var inside := Vector3(0, 1.9, -0.5)
	for f: Variant in [[2, 3], [3, 4], [4, 5]]:
		_panel(k, m, _pt(sill, f[0], y1), _pt(sill, f[1], y1), _pt(roof, f[1], y2), _pt(roof, f[0], y2), inside, 0.13, 0.03, "glass", null, 0.0)
	for f: Variant in [[1, 2], [5, 0]]:
		for tt: Variant in [[0.06, 0.46], [0.52, 0.94]]:
			var a0 := _pt(sill, f[0], y1).lerp(_pt(sill, f[1], y1), tt[0])
			var a1 := _pt(sill, f[0], y1).lerp(_pt(sill, f[1], y1), tt[1])
			var b1 := _pt(roof, f[0], y2).lerp(_pt(roof, f[1], y2), tt[1])
			var b0 := _pt(roof, f[0], y2).lerp(_pt(roof, f[1], y2), tt[0])
			_panel(k, m, a0, a1, b1, b0, inside, 0.11, 0.03, "glass", null, 0.0)
	# the rear: a door below, a window above it
	_leaf(k, m, _pt(base, 0, y0 + 0.08).lerp(_pt(base, 1, y0 + 0.08), 0.35), _pt(base, 0, y0 + 0.08).lerp(_pt(base, 1, y0 + 0.08), 0.65),
		_pt(sill, 0, y1).lerp(_pt(sill, 1, y1), 0.65), _pt(sill, 0, y1).lerp(_pt(sill, 1, y1), 0.35), inside, 0.02, 0.04, hm, hc, 0.01)
	_panel(k, m, _pt(sill, 0, y1).lerp(_pt(sill, 1, y1), 0.3), _pt(sill, 0, y1).lerp(_pt(sill, 1, y1), 0.7),
		_pt(roof, 0, y2).lerp(_pt(roof, 1, y2), 0.7), _pt(roof, 0, y2).lerp(_pt(roof, 1, y2), 0.3), inside, 0.12, 0.03, "glass", null, 0.0)
	VehicleDoors.pull(k, m, Vector3(0.28, 1.65, 1.21), Vector3.BACK, Vector3.UP, 0.12, 0.008, "gunmetal_w")
	# wipers on the windscreen, armour seams on the lower walls
	for s: float in [-1.0, 1.0]:
		VehicleFittings.wiper(k, m, Vector3(s * 0.2, 2.06, -2.34), Vector3(s * 0.12, 2.42, -1.78), Vector3.RIGHT, Vector3(0, 0.56, -0.36), 0.44)
		for z: float in [-0.9, 0.2]:
			k._box(m, Vector3(0.012, 0.7, 0.02), Vector3(s * 1.205, 1.62, z), "gunmetal_w", null, Vector3(0, 0, s * 0.04), false)
		# the boat's number on the cabin's armoured sides between the plate
		# seams (the hull's topsides are too low and tucked under the fender
		# to carry it), white on the navy's grey, black on CSAT's sand: its
		# own from the seed, a fixed one on scenery, burnt off a wreck (the
		# wall leans in 0.04 rad, the number with it)
		var hull_no := VehicleMarkings.tactical_number(k.kit_seed if k.kit_seed >= 0 else 7, ["123456789", "0123456789"], 5)
		VehicleMarkings.face_text(k, m, hull_no, 0.3, Vector3(s * 1.205, 1.6, -0.35), Vector3(0, 0, -s), Vector3(s, 0.04, 0), Color(0.12, 0.12, 0.11) if csat else Color(0.84, 0.84, 0.8), "hull", 0.85, 0.008)
		# side lights on the cabin's shoulders, the team panel aft of them
		VehicleFittings.nav_light(k, m, Vector3(s * 1.13, 1.9, -1.45), Vector3(0.05, 0.08, 0.14), s)
		k._team_mark(m, team, Vector3(s * 1.21, 1.62, 0.75), Vector3(0.012, 0.24, 0.5))
	# the roof: a raked mast with the radar, a satcom dome, whips, searchlight,
	# smoke dischargers at the front corners, grab rails
	k._add(m, VehicleModels.loft("boat_surc_mast", [-0.28, -0.3, 0.28, -0.3, 0.28, 0.72, -0.28, 0.72], [-0.15, 0.28, 0.15, 0.28, 0.15, 0.66, -0.15, 0.66], y2 - 0.02, y2 + 0.72, 0.025), hm, hc, Vector3.ZERO)
	k._cyl(m, 0.07, 0.08, 0.12, Vector3(0, y2 + 0.78, 0.48), Vector3.ZERO, "gunmetal_w", null, 10)
	VehicleMounts.radar_array(k, m, Vector3(1.3, 0.12, 0.16), Vector3(0, y2 + 0.88, 0.48), "plain", Color(0.75, 0.76, 0.75))
	_rod(k, m, Vector3(0, y2 + 0.7, 0.34), Vector3(0, y2 + 1.25, 0.34), 0.015, "gunmetal_w")
	VehicleFittings.dome_light(k, m, Vector3(0, y2 + 1.28, 0.34), 0.04, Color(0.9, 0.9, 0.86))
	VehicleMounts.radome(k, m, Vector3(0.55, y2 + 0.04, 0.55), Vector3(1, 0.85, 1) * 0.44, "plain", Color(0.72, 0.73, 0.72) if not csat else Color(0.55, 0.52, 0.44))
	for s: float in [-1.0, 1.0]:
		VehicleFittings.antenna(k, m, Vector3(s * 0.82, y2, 0.82), 0.0, Vector3(s * 0.06, 2.6, 0.53), 0.012, "gunmetal_w", null, "whip", Vector3(0.035, 0.04, 0.12))
		VehicleFrames.railing(k, m, [Vector3(s * 0.78, y2, -0.5), Vector3(s * 0.78, y2, 0.65)], 0.12, 0.016, "gunmetal_w")
		for i in 3:
			_rod(k, m, Vector3(s * (0.7 + i * 0.07), y2 + 0.05, -0.62 + i * 0.04), Vector3(s * (0.78 + i * 0.07), y2 + 0.24, -0.82 + i * 0.04), 0.04, "gunmetal_w", null, 8, true)
	VehicleFittings.searchlight(k, m, Vector3(-0.45, y2 + 0.1, -0.6), Vector3.FORWARD, 0.11, 0.16, "", Vector3.ZERO, "gunmetal_w", null, 0.1)
	k._box(m, Vector3(0.5, 0.06, 0.45), Vector3(0, y2 + 0.02, -0.25), hm, hc)
	# side-deck handrails along the cabin
	for s: float in [-1.0, 1.0]:
		var rp := []
		for z: float in [-2.0, -0.9, 0.2, 1.15]:
			var st := _station(p, _u(p, z))
			rp.append(Vector3(s * (_beam(st) - 0.05), _top(st), z))
		VehicleFrames.railing(k, m, rp, 0.55, 0.018)
	# the troop deck: benches with backrests along both bulwarks, facing inboard
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.46, 0.4, 3.5), Vector3(s * 1.02, 1.52, 3.45), hm, hc)
		for i in 4:
			var z := 1.95 + i * 0.95
			# (troop seats in coated marine vinyl, a wreck's as they were)
			VehicleCab.bench(k, m, Vector3(s * 1.02, 1.76, z), Vector3(0.44, 0.08, 0.86), Vector3(-s, 0, 0), Vector3(0.03, 0.38, 0.08), "plain_dark" if k.wreck else "coated", Color(0.14, 0.14, 0.13), 0.0, true, 0.14, 0.06)
	# the rear gun on its pedestal ring mount, looking aft over the quarter
	# (the post up from the deck into the race ring the gun's head turns on)
	var gy := _sheer(p, _u(p, 3.65))
	VehicleMounts.turret_ring(k, m, Vector3(0, gy + 0.78, 3.65), 0.24, 0.24, 0.08, "gunmetal_w", null, 16)
	var rg := k._pivot(m, Vector3(0, gy + 0.82, 3.65))
	rg.rotation.y = PI - 0.55
	# the head on the post: the swivel and the yoke the gun's cradle rides
	# in, its trunnion pin through the cheeks under the gun
	VehicleMounts.pedestal(k, m, Vector3(0, gy, 3.65), Vector3(0, gy + 0.82, 3.65), rg, hm, hc, 0.0, Vector2(0.13, 0.17), 0, Vector3(0.11, 0.21, 0.18))
	# the armoured gun shield the mount carries (a riverine boat's guns are
	# fought from an open deck at a few hundred metres): the front plate with
	# the barrel's tall slot and a ballistic window over it, a wing hinged to
	# each edge and swept back round the gunner, two struts back to the head.
	# Bare steel on the grey boat, the camouflage on CSAT's
	var sm := hm if csat else "gunmetal_w"
	VmCore._shield_face(k, rg, 0.0, 0.52, 0.8, 0.08, 0.68, [Rect2(-0.07, 0.19, 0.14, 0.22), Rect2(-0.22, 0.47, 0.44, 0.13)], [false, true], sm, 0.025)
	for sx: float in [-1.0, 1.0]:
		var wing := k._pivot(rg, Vector3(sx * (0.4 + 0.15 * sin(0.55)), 0.0, -0.52 + 0.15 * cos(0.55)))
		wing.rotation.y = -sx * (PI / 2.0 - 0.55)
		VmCore._shield_face(k, wing, 0.0, 0.0, 0.3, 0.1, 0.64, [], [], sm, 0.025)
		k._fold(wing)
		_rod(k, rg, Vector3(sx * 0.13, 0.05, -0.06), Vector3(sx * 0.3, 0.16, -0.5), 0.016, "gunmetal_w", null, 6, true)
	if csat:
		# 12.7 mm HMG: a long receiver, a heavy barrel with its flash hider,
		# the spade grips, the ammunition can on the left; its trunnion block
		# sits in the yoke over the post
		VehicleWeapons.hmg(k, rg, Vector3(0, 0.3, 0.24), Vector3(0, 0.3, -1.12), 1.0, -1.0, true, "gunmetal_w", Color(0.3, 0.32, 0.22))
	else:
		# M134 minigun: the door gun's housing, feeder, motor and spade grips;
		# its chute curls down from the feeder into the ammunition box hung
		# on the mount's left, so the gun swings with its ammunition
		var box := Vector3(-0.34, 0.12, 0.12)
		var chute: Array[Vector3] = [Vector3(-0.1, -0.07, 0.1), Vector3(-0.19, -0.05, 0.1), Vector3(-0.3, -0.03, 0.12)]
		VmHeli._minigun(k, rg, Vector3(0, 0.3, -0.1), 0.62, true, -1.0, chute)
		VehicleFittings.ammo_can(k, rg, box, Color(0.3, 0.32, 0.22), Vector3.ZERO, Vector3(0.18, 0.26, 0.34))
		k._box(rg, Vector3(0.2, 0.02, 0.36), box + Vector3(0, -0.14, 0), "gunmetal_w")
		_rod(k, rg, box + Vector3(0.1, -0.14, -0.12), Vector3(-0.12, 0.04, -0.04), 0.012, "gunmetal_w", null, 6, false)
	# bow remote weapon station: 40 mm GMG, sight on the right, ammo on the left
	var bu := _u(p, -4.1)
	var bdy := _sheer(p, bu)
	k._add(m, VehicleModels.loft("boat_surc_rws_base", _rr(0.82, 0.82, 0.0, 0.18, 0.18), _rr(0.7, 0.7, 0.0, 0.15, 0.15), -0.25, 0.22, 0.02), hm, hc, Vector3(0, bdy, -4.1))
	k.turret = k._pivot(m, Vector3(0, bdy + 0.22, -4.1))
	var tu := k.turret
	VehicleMounts.turret_ring(k, tu, Vector3(0, 0.05, 0), 0.34, 0.36, 0.1, "gunmetal_w", null, 16)
	k._add(tu, VehicleModels.loft("boat_surc_rws", [-0.34, -0.2, 0.34, -0.2, 0.34, 0.32, -0.34, 0.32], [-0.3, -0.08, 0.3, -0.08, 0.3, 0.28, -0.3, 0.28], 0.1, 0.36, 0.025), hm, hc, Vector3.ZERO)
	# the cradle's side plates, cut back at the top corners, a trunnion boss
	# on each over the elevation shaft between them
	for sx: float in [-1.0, 1.0]:
		k._add(tu, VehicleModels.extrude_x("boat_surc_rws_cheek", [-0.21, 0.33, 0.21, 0.33, 0.21, 0.58, 0.12, 0.68, -0.14, 0.68, -0.21, 0.6], -0.03, 0.03), hm, hc, Vector3(sx * 0.22, 0, 0))
		k._cyl(tu, 0.075, 0.075, 0.024, Vector3(sx * 0.262, 0.52, 0.0), Vector3(0, 0, PI / 2), hm, hc, 14)
		k._cyl(tu, 0.03, 0.03, 0.012, Vector3(sx * 0.28, 0.52, 0.0), Vector3(0, 0, PI / 2), "metal_dark", null, 8, false)
	k._cyl(tu, 0.05, 0.05, 0.5, Vector3(0, 0.52, 0.0), Vector3(0, 0, PI / 2), "gunmetal_w", null, 10, false)
	# the GMG feeds from the station's own box, not a container of its own
	VehicleWeapons.gmg(k, tu, Vector3(0, 0.55, -0.08), Vector3(0, 0.55, -1.08), 0.9, 0.0)
	k.mg_tip = k._tip(tu, Vector3(0, 0.55, -1.1))
	# the sight head: the day camera's window over the thermal imager's
	VehicleMounts.sight(k, tu, Vector3(0.38, 0.56, -0.08), Vector3(0.2, 0.24, 0.34), [Rect2(Vector2(0, 0.04), Vector2(0.08, 0.06)), Rect2(Vector2(0, -0.06), Vector2(0.08, 0.06))], hm, hc)
	# the ammunition container on its tray off the station's left side, a
	# strut under it, and the flexible chute (ribbed where its links hinge)
	# arching over the side plate into the launcher's feed
	var ammo := Vector3(-0.42, 0.53, 0.0)
	VehicleFittings.ammo_can(k, tu, ammo, Color(0.3, 0.32, 0.22), Vector3.ZERO, Vector3(0.24, 0.3, 0.4))
	k._box(tu, Vector3(0.3, 0.02, 0.42), Vector3(-0.42, 0.37, 0.0), "gunmetal_w")
	_rod(k, tu, Vector3(-0.54, 0.36, 0.0), Vector3(-0.3, 0.2, 0.0), 0.014, "gunmetal_w", null, 6, false)
	var feed: Array[Vector3] = [Vector3(-0.32, 0.67, -0.02), Vector3(-0.23, 0.73, -0.04), Vector3(-0.13, 0.67, -0.07)]
	VehicleFrames.path(k, tu, feed, 0.026, "metal_dark", null, 8)
	for i in feed.size() - 1:
		k._add(tu, Res.torus(0.022, 0.032), "metal_dark", null, feed[i].lerp(feed[i + 1], 0.5), VehicleFrames.aim(feed[i + 1] - feed[i]).get_euler(), Vector3.ONE, false)
	# foredeck: twin bitts, a cleat each side, the towing eye on the stem
	# (the bitts' posts 0.24 m apart, 6 cm round and 0.24 m tall)
	var fst := _station(p, 0.9)
	VehicleMarine.mooring(k, m, Vector3(0, _top(fst), float(fst[0])), Vector3(0.375, 0.24, 0.19), 0.0, "bitts", "gunmetal_w", null)
	# the bow line turned up on the bitts, its tail coiled down beside them
	VehicleMarine.line_coil(k, m, Vector3(0.1, _top(fst) + 0.16, float(fst[0])), Vector3(0.46, _top(fst), float(fst[0]) + 0.16), 0.15, 0.011, Color(0.2, 0.2, 0.19))
	VehicleMarine.bow_eye(k, m, Vector3(0, 1.05, zt - float(p["len"]) * 0.905), 0.04, 0.075, Vector3.FORWARD, Vector3.RIGHT, "gunmetal_w", null)
	for s: float in [-1.0, 1.0]:
		var cst := _station(p, 0.78)
		_cleat(k, m, Vector3(s * (_beam(cst) - 0.15), _top(cst), cst[0]), 0.0, 1.3)
		_cleat(k, m, Vector3(s * 1.15, ys0 + 0.6, zt - 0.3), 0.0, 1.3)
	# transom: twin waterjets with their steering nozzles and raised reversing
	# buckets, tucked under a stern step; the stern light
	k._add(m, VehicleModels.loft("boat_surc_step", [-1.25, zt - 0.02, 1.25, zt - 0.02, 1.15, zt + 0.5, -1.15, zt + 0.5], [-1.3, zt - 0.02, 1.3, zt - 0.02, 1.2, zt + 0.55, -1.2, zt + 0.55], 0.78, 0.96, 0.02), hm, hc, Vector3.ZERO)
	k._box(m, Vector3(2.2, 0.012, 0.45), Vector3(0, 0.966, zt + 0.27), "plain", dc)
	for s: float in [-1.0, 1.0]:
		var x: float = s * 0.72
		k._cyl(m, 0.17, 0.21, 0.36, Vector3(x, 0.5, zt + 0.18), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 14)
		k._cyl(m, 0.13, 0.16, 0.18, Vector3(x, 0.5, zt + 0.44), Vector3(PI / 2, 0, 0), "metal_dark", null, 14)
		k._box(m, Vector3(0.36, 0.26, 0.04), Vector3(x, 0.66, zt + 0.6), "gunmetal_w", null, Vector3(-0.3, 0, 0))
		for dx: float in [-0.19, 0.19]:
			k._box(m, Vector3(0.035, 0.05, 0.36), Vector3(x + dx, 0.66, zt + 0.42), "gunmetal_w", null, Vector3(0.15, 0, 0), false)
		_rod(k, m, Vector3(x + s * 0.24, 0.74, zt + 0.06), Vector3(x + s * 0.19, 0.58, zt + 0.4), 0.022, "steel", null, 6)
	# the towing eye standing out of the transom
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.66, zt + 0.05), 0.035, 0.065, Vector3.BACK, Vector3.RIGHT, "gunmetal_w", null)
	_rod(k, m, Vector3(1.1, ys0 + 0.6, zt - 0.1), Vector3(1.1, ys0 + 1.2, zt - 0.1), 0.014, "gunmetal_w")
	VehicleFittings.dome_light(k, m, Vector3(1.1, ys0 + 1.22, zt - 0.1), 0.035, Color(0.9, 0.9, 0.86))
	# the ensign on the stern light's pole, its fly hanging out over the step
	VehicleMarine.ensign(k, m, Vector3(1.1, ys0 + 1.16, zt - 0.08), team, 0.6, 0.36)


## A flat outline [x, z, ...] scaled about (0, zc).
static func _scale_xz(xz: Array, f: float, zc: float) -> Array:
	var out := []
	for i in range(0, xz.size(), 2):
		out.append_array([float(xz[i]) * f, zc + (float(xz[i + 1]) - zc) * f])
	return out


# --- water scooter -------------------------------------------------------------------

## A three-seat jet ski: a white V-hull with a bumper strake, the coloured
## deck with its rounded hood, the handlebar pod with mirrors and a smoked
## visor, a long stepped saddle between two footwells, the boarding platform,
## grab handle and the jet nozzle at the stern.
static func _scooter(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	var p := SCOOTER
	var liv: Color = [Color(0.58, 0.17, 0.13), Color(0.15, 0.38, 0.42), Color(0.17, 0.27, 0.46), Color(0.85, 0.47, 0.1)][rng_seed % 4]
	var hm := "plain"
	var white := Color(0.84, 0.84, 0.82)
	var dark := Color(0.13, 0.13, 0.14)
	var all := _hull(p)
	k._add(m, _band_mesh(all, -9.0, 9.0, 0.0), hm, white, Vector3.ZERO)
	# the bumper strake round the sheer and a livery band along each side
	for s: float in [-1.0, 1.0]:
		var rail := []
		var band := []
		for st: Variant in all:
			rail.append(Vector3(s * (_beam(st) + 0.01), _top(st) - 0.015, st[0]))
			band.append(_skin(st, _top(st) - 0.12, _top(st) - 0.075, 0.004, 0.02, s))
		k._add(m, _strip("boat_pwc_rail%d" % int(s), rail, 0.018, 0.022), "plain_dark", dark, Vector3.ZERO)
		k._add(m, _faired(band), hm, liv, Vector3.ZERO)
		# low gunwale lips round the footwells
		var lip := []
		for st: Variant in _hull(p, _u(p, 1.2), _u(p, -0.45)):
			var ys := _top(st)
			var x := _beam(st)
			lip.append(VmCore.ring_z([s * (x + 0.002), ys - 0.01, s * (x - 0.01), ys + 0.05, s * (x - 0.05), ys + 0.05, s * (x - 0.05), ys - 0.01], st[0]))
		k._add(m, VehicleModels.solid(lip, "boat_pwc_lip%d" % int(s)), "plain_dark", Color(0.2, 0.2, 0.21), Vector3.ZERO)
		# sponsons near the stern
		var sst := _station(p, 0.12)
		var side: Array = sst[1]
		k._box(m, Vector3(0.035, 0.045, 0.4), Vector3(s * (float(side[2]) + 0.018), float(side[3]) + 0.03, float(sst[0])), "plain_dark", dark)
	# the hood: a rounded dome rising from the bow to the handlebar pod
	var hood := []
	for zq: Variant in [[-0.42, 0.9], [-0.55, 0.92], [-0.75, 0.905], [-0.98, 0.85], [-1.2, 0.775], [-1.38, 0.705], [-1.52, 0.645], [-1.62, 0.6], [-1.67, 0.572], [-1.695, 0.555]]:
		var st := _station(p, _u(p, zq[0]))
		var by := _top(st) - 0.01
		var hw := _beam(st) + 0.012 - 0.05 * clampf((float(zq[0]) + 1.6) / 0.6, 0.0, 1.0)
		hood.append(_dome(hw, by, maxf(float(zq[1]) - by, 0.01), st[0], 2.2, 14))
	# (a moulded shell: shaded round over its dome and along it, where flat
	# facets read as a cut gemstone; the joint to the deck stays crisp)
	k._add(m, _moulded(hood, "boat_pwc_hood", 40.0), hm, liv, Vector3.ZERO)
	# the pedestal and the stepped three-place saddle on it
	var ped := []
	for q: Variant in [[-0.5, 0.26, 0.66], [-0.2, 0.27, 0.68], [0.6, 0.27, 0.68], [0.98, 0.24, 0.64], [1.1, 0.18, 0.56]]:
		var w: float = q[1]
		ped.append(VmCore.ring_z([w, 0.36, w + 0.01, 0.5, w - 0.04, q[2], -w + 0.04, q[2], -w - 0.01, 0.5, -w, 0.36], q[0]))
	k._add(m, _moulded(ped, "boat_pwc_ped", 40.0), hm, liv, Vector3.ZERO)
	var seat1 := []
	for q: Variant in [[-0.47, 0.15, 0.74], [-0.39, 0.215, 0.785], [0.12, 0.225, 0.795], [0.24, 0.2, 0.775]]:
		seat1.append(_cushion(q[1], 0.63, q[2], q[0]))
	# (the saddles are padded vinyl: shaded round across their crowns and
	# ends, the coated cloth's soft sheen, not the hull's hard plastic; a
	# wreck's keep the old finish)
	var saddle := "plain_dark" if k.wreck else "coated"
	k._add(m, _moulded(seat1, "boat_pwc_seat1", 50.0), saddle, dark, Vector3.ZERO)
	var seat2 := []
	for q: Variant in [[0.16, 0.2, 0.815], [0.28, 0.23, 0.85], [0.86, 0.23, 0.85], [0.99, 0.17, 0.805]]:
		seat2.append(_cushion(q[1], 0.63, q[2], q[0]))
	k._add(m, _moulded(seat2, "boat_pwc_seat2", 50.0), saddle, dark, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		# footwell mats
		k._box(m, Vector3(0.2, 0.012, 1.45), Vector3(s * 0.4, _sheer(p, 0.25) + 0.004, 0.35), "plain_dark", Color(0.22, 0.22, 0.22))
	# the boarding platform, its step and the grab handle behind the saddle
	k._box(m, Vector3(0.86, 0.014, 0.34), Vector3(0, 0.405, 1.29), "plain_dark", Color(0.22, 0.22, 0.22))
	VehicleFrames.step(k, m, Vector3(0, 0.24, 1.54), Vector2(0.22, 0.1), Vector3.ZERO, "plain_dark", dark)
	VehicleFrames.railing(k, m, [Vector3(-0.14, 0.6, 1.02), Vector3(0.14, 0.6, 1.02)], 0.2, 0.016, "plain_dark", dark, false, Vector3(0, 0, 0.04))
	# jet nozzle and reverse gate under the stern, tow eyes at both ends
	k._cyl(m, 0.075, 0.09, 0.18, Vector3(0, 0.2, 1.55), Vector3(PI / 2, 0, 0), "metal_dark", null, 12)
	k._cyl(m, 0.058, 0.07, 0.1, Vector3(0, 0.2, 1.69), Vector3(PI / 2, 0, 0), "metal_dark", null, 12)
	k._box(m, Vector3(0.17, 0.12, 0.022), Vector3(0, 0.27, 1.73), "plain_dark", dark, Vector3(-0.4, 0, 0))
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.36, 1.493), 0.016, 0.03, Vector3.BACK, Vector3.RIGHT, "steel", STAINLESS)
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.46, _stem(p, 0.46) - 0.02), 0.016, 0.03, Vector3.FORWARD, Vector3.RIGHT, "steel", STAINLESS)
	# the handlebar pod, bars and grips, a smoked visor, the display
	k._add(m, VehicleModels.loft("boat_pwc_pod", _rr(0.28, 0.28, -0.52, 0.08, 0.06), _rr(0.2, 0.18, -0.49, 0.06, 0.05), 0.88, 1.0, 0.015), hm, dark, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		_rod(k, m, Vector3(0, 0.99, -0.49), Vector3(s * 0.3, 1.02, -0.41), 0.015, "gunmetal_w", null, 6, true)
		k._cyl(m, 0.023, 0.023, 0.13, Vector3(s * 0.36, 1.025, -0.395), Vector3(0, 0, PI / 2), "rubber", null, 8)
		# mirrors on stalks off the pod
		_rod(k, m, Vector3(s * 0.12, 0.97, -0.58), Vector3(s * 0.3, 1.0, -0.62), 0.01, "plain_dark", dark)
		k._box(m, Vector3(0.11, 0.065, 0.03), Vector3(s * 0.34, 1.0, -0.62), hm, liv)
		k._box(m, Vector3(0.09, 0.05, 0.006), Vector3(s * 0.34, 1.0, -0.603), "glass", null, Vector3.ZERO, false)
	k._box(m, Vector3(0.1, 0.045, 0.04), Vector3(0.29, 0.995, -0.44), "plain_dark", dark)
	k._box(m, Vector3(0.28, 0.12, 0.008), Vector3(0, 1.03, -0.62), "glass", Color(0.2, 0.24, 0.27), Vector3(0.95, 0, 0), false)
	k._box(m, Vector3(0.13, 0.012, 0.08), Vector3(0, 1.005, -0.53), "glass", null, Vector3(0.3, 0, 0), false)
	# a strap across the pillion seat, grey panels down the pedestal's sides,
	# air vents on the hood's shoulders, the fuel cap
	k._box(m, Vector3(0.44, 0.012, 0.05), Vector3(0, 0.853, 0.58), "plain_dark", Color(0.08, 0.08, 0.08), Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.01, 0.09, 1.0), Vector3(s * 0.283, 0.48, 0.3), "plain", Color(0.33, 0.33, 0.34), Vector3.ZERO, false)
		# (on the hood's dome section at z = -0.75: half-width 0.495 from 0.464 up 0.441)
		if k.wreck:
			for i in 2:
				var a := deg_to_rad(31.0 + i * 9.0)
				var vp := Vector3(s * 0.495 * pow(cos(a), 2.0 / 2.2), 0.464 + 0.441 * pow(sin(a), 2.0 / 2.2), -0.75)
				k._box(m, Vector3(0.012, 0.022, 0.16), vp, "plain_dark", Color(0.06, 0.06, 0.06), Vector3(0, 0, s * a), false)
	if not k.wreck:
		# The engine breathes through a louvred intake moulded into the deck
		# just ahead of the handlebar pod, its slats across the hull in the
		# deck's grey trim over a dark recess, where spray can't reach it.
		# (Two black slits on each shoulder of the hood, under its curve,
		# read as a pair of eyes over a smile.)
		# (between the pod's front at z = -0.66 and the storage hatch behind
		# the bow, where the hood's crown is 0.905-0.91 m up)
		k._box(m, Vector3(0.26, 0.01, 0.09), Vector3(0, 0.905, -0.715), "plain_dark", Color(0.05, 0.05, 0.05), Vector3(-0.075, 0, 0), false)
		for i in 3:
			k._box(m, Vector3(0.24, 0.008, 0.02), Vector3(0, 0.911 - i * 0.002, -0.69 - i * 0.025), "plain_dark", Color(0.24, 0.24, 0.25), Vector3(0.45, 0, 0), false)
	VehicleFittings.filler(k, m, Vector3(0.2, 0.83, -1.05), 0.035, Basis.from_euler(Vector3(0.3, 0, -0.3)) * Vector3.UP, "plain_dark", dark)
	# the hood's storage hatch seam
	k._box(m, Vector3(0.008, 0.01, 0.42), Vector3(0, 0.905, -0.98), "plain_dark", dark, Vector3(0.24, 0, 0), false)


## A moulded shell lofted through `rings` (VehicleProfiles.loft: shaded round
## across bends gentler than `crease` degrees) and kept in VehicleModels'
## cache under `key`, as VehicleModels.solid keeps the faceted one, so the
## Field Manual and the fixtures still find the part by its name.
static func _moulded(rings: Array, key: String, crease: float) -> ArrayMesh:
	if not VehicleModels._cache.has(key):
		VehicleModels._cache[key] = VehicleProfiles.loft(rings, crease)
	return VehicleModels._cache[key]


## A saddle cross-section ring: half-width w, from y0 up to y1, rounded.
static func _cushion(w: float, y0: float, y1: float, z: float) -> PackedVector3Array:
	var h := y1 - y0
	return VmCore.ring_z([w * 0.9, y0, w, y0 + h * 0.35, w * 0.93, y0 + h * 0.7, w * 0.72, y0 + h * 0.93, w * 0.35, y1,
		-w * 0.35, y1, -w * 0.72, y0 + h * 0.93, -w * 0.93, y0 + h * 0.7, -w, y0 + h * 0.35, -w * 0.9, y0], z)


## A dome-shaped section standing on a base line (a hood, a fairing): half
## base width w at height y, h tall, squareness e, n points.
static func _dome(w: float, y: float, h: float, z: float, e: float, n: int) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in n:
		var a := PI * i / (n - 1)
		var c := cos(a)
		# At the last station rounding can put sin(PI) just below zero;
		# a fractional power would make the hood's vertices and normals NaN.
		r.append(Vector3(w * signf(c) * pow(absf(c), 2.0 / e), y + h * pow(maxf(sin(a), 0.0), 2.0 / e), z))
	return r


