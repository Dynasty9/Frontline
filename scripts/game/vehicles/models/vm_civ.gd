class_name VmCiv
extends RefCounted
## Procedural models: FIA, Syndikat and civilian ground vehicles (Offroad, MB 4WD, Truck, Van, Quadbike, Hatchback, SUV, Kart, Tractor, ED-1 mini UGV).
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys must be unique per shape).
##
## The bodies are side profiles extruded across the width with chamfered
## edges (_xbody), their wheel arches cut round; glasshouses are lofted
## between the beltline and the roof and glazed with panes laid on their
## faces (_pane). Paint is sun-faded civilian colour picked by the seed, so a
## street of them isn't uniform.
##
## Each model's builder has a file of its own (VmOffroad, VmMb4wd, VmCivTruck,
## VmVan, VmQuadbike, VmHatchback, VmSuv, VmKart, VmTractor, VmEd1); this one
## picks the builder by key and keeps the parts they share.

## Every model key this file builds (the Field Manual's model pages list them).
const KEYS: Array[String] = ["offroad", "offroad_hmg", "offroad_at", "offroad_repair", "mb4wd", "mb4wd_lmg", "mb4wd_at",
	"fia_truck", "fia_truck_box", "van_transport", "van_ambulance", "van_services", "quadbike", "hatchback",
	"hatchback_sport", "suv", "kart", "tractor", "ed1"]

## Sun-faded civilian paints: white, silver, dark blue, maroon, beige, dark green, black.
const CIVIL := [Color(0.74, 0.73, 0.69), Color(0.55, 0.56, 0.56), Color(0.17, 0.21, 0.3), Color(0.29, 0.1, 0.1),
	Color(0.64, 0.58, 0.46), Color(0.2, 0.26, 0.2), Color(0.12, 0.12, 0.12)]
## What irregulars drive: the same, plus their own rattle-can sand, olive and a rust brown.
const IRREG := [Color(0.74, 0.73, 0.69), Color(0.55, 0.56, 0.56), Color(0.17, 0.21, 0.3), Color(0.29, 0.1, 0.1),
	Color(0.64, 0.58, 0.46), Color(0.2, 0.26, 0.2), Color(0.12, 0.12, 0.12), Color(0.56, 0.5, 0.38),
	Color(0.34, 0.35, 0.27), Color(0.42, 0.29, 0.2)]

const TRIM := Color(0.12, 0.12, 0.12)  # black plastic: bumpers, flares, mirrors
# (laid in plain_dark, the plastic finish: unpainted moulded trim is grained
# and satin, where plain on a car took the body's clear coat and glinted)
const HEAD := Color(0.86, 0.86, 0.81)  # headlight bulbs, projectors
const LENS := Color(0.5, 0.53, 0.55)  # headlight clusters behind the glass
const TAIL := Color(0.52, 0.06, 0.05)  # tail lights
const AMBER := Color(0.8, 0.46, 0.1)  # indicators, beacons
const OD := Color(0.3, 0.32, 0.23)  # olive drab weapon paint
## Pressed car panels roll over their edges: the bodies' normals are averaged
## across edges flatter than this many degrees (see VehicleWheelArches._xprism).
const ROLL := 50.0
## Boxier bodies (the pickup, the trucks, the Jeep's panels) keep their
## chamfers crisp and soften only the gentle bends of their profiles.
const ROLL_BOXY := 35.0


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"offroad", "offroad_hmg", "offroad_at", "offroad_repair":
			VmOffroad.build(k, team, rng_seed, key.trim_prefix("offroad").trim_prefix("_"))
		"mb4wd", "mb4wd_lmg", "mb4wd_at":
			VmMb4wd.build(k, team, rng_seed, key.trim_prefix("mb4wd").trim_prefix("_"))
		"fia_truck", "fia_truck_box":
			VmCivTruck.build(k, team, rng_seed, key.trim_prefix("fia_truck").trim_prefix("_"))
		"van_transport", "van_ambulance", "van_services":
			VmVan.build(k, team, rng_seed, key.trim_prefix("van_"))
		"quadbike":
			VmQuadbike.build(k, rng_seed)
		"hatchback", "hatchback_sport":
			VmHatchback.build(k, rng_seed, key == "hatchback_sport", team)
		"suv":
			VmSuv.build(k, rng_seed, team)
		"kart":
			VmKart.build(k, rng_seed)
		"tractor":
			VmTractor.build(k, rng_seed)
		"ed1":
			VmEd1.build(k, team)
		_:
			return false
	return true


# --- paint ------------------------------------------------------------------------

## What a parked car of this kind and seed looks like, as a key for
## VehicleModels' stock: the seed picks its paint (or the sport's livery) and
## nothing else, and burnt out it has none. "" for a kind not worked out here.
## (tests/vehicle-stock.test.mjs builds each to check.)
static func look(key: String, rng_seed: int, is_burnt: bool) -> String:
	var paint: Variant
	match key:
		"hatchback":
			paint = _paint(rng_seed, 53, false)
		"hatchback_sport":
			paint = absi(hash(rng_seed * 13 + 3)) % 5
		"suv":
			paint = _paint(rng_seed, 61, false)
		"offroad":
			paint = _paint(rng_seed, 11, false)
		"mb4wd":
			paint = _paint(rng_seed, 23, false)
		_:
			return ""
	return key + ("/burnt" if is_burnt else "/" + str(paint))


## A faded paint for this vehicle: `salt` keeps different models built with the
## same seed from all coming out the same colour.
static func _paint(rng_seed: int, salt: int, irregular := false) -> Color:
	var pal: Array = IRREG if irregular else CIVIL
	var h := absi(hash(rng_seed * 7919 + salt * 104729))
	var c: Color = pal[h % pal.size()]
	# a little dust and sun on top of it
	return c.lerp(Color(0.55, 0.5, 0.42), float((h >> 4) % 4) * 0.04)


# --- geometry helpers -------------------------------------------------------------

static func _inset(p: PackedVector2Array, d: Array) -> PackedVector2Array:
	return VehicleWheelArches._inset(p, d)


static func _clip(p: PackedVector2Array, f: Array, nrm: Vector2, c: float, cut: bool) -> Array:
	return VehicleWheelArches._clip(p, f, nrm, c, cut)


static func _xprism(k: VehicleModels, parent: Node3D, key: String, p: PackedVector2Array, f: Array, x0: float, x1: float, ch: float, mat: String, col: Variant = null, rnd: Array = []) -> Variant:
	return VehicleWheelArches._xprism(k, parent, key, p, f, x0, x1, ch, mat, col, rnd)


static func _xring(p: PackedVector2Array, x: float, s: float, rnd: Array) -> PackedVector3Array:
	return VehicleWheelArches._xring(p, x, s, rnd)


static func _taper(z: float, rnd: Array) -> float:
	return VehicleWheelArches._taper(z, rnd)


static func _xbody(k: VehicleModels, parent: Node3D, key: String, prof: Array, x0: float, x1: float, ch: float, arches: Array, mat: String, col: Variant = null, segs := 8, rnd: Array = [], roll := 0.0, crown := VehicleWheelArches.CROWN) -> void:
	VehicleWheelArches._xbody(k, parent, key, prof, x0, x1, ch, arches, mat, col, segs, rnd, roll, crown)


static func _flare(k: VehicleModels, parent: Node3D, key: String, zc: float, yc: float, r0: float, r1: float, x0: float, x1: float, a0: float, a1: float, mat: String, col: Variant = null, segs := 6) -> void:
	VehicleWheelArches._flare(k, parent, key, zc, yc, r0, r1, x0, x1, a0, a1, mat, col, segs)


## How far a pressed roof's shading normals lean out at the middle of each
## edge (the tangent of the lean): a car's roof, a cab's top, is pressed with
## a crown, so the sun's highlight is a soft patch sliding across it. A
## dead-flat top caught the highlight everywhere at once and flared white
## from the RTS camera, whatever its paint.
const CROWN := 0.28


## A loft through plan outlines (x, z pairs, convex, same point count) at the
## given heights, the top edge rolled over by ch: pressed sheet turns over a
## cab's or a roof's edge in a curve (here a quarter round in two facets,
## shaded smooth into the sides), not at a single cut chamfer between two
## hard creases. The top is crowned by `crown` (see CROWN). Returns the mesh
## instance.
static func _yloft(k: VehicleModels, parent: Node3D, key: String, outlines: Array, ys: Array, ch: float, mat: String, col: Variant = null, pos := Vector3.ZERO, crown := CROWN) -> Variant:
	var rings := []
	var n := outlines.size()
	for i in n:
		var o := VehicleModels._v2(outlines[i])
		var y: float = ys[i]
		if i == n - 1 and ch > 0.0:
			var below := VehicleModels._v2(outlines[i - 1])
			var yb: float = ys[i - 1]
			var t := ch / maxf(0.01, y - yb)
			var mid := PackedVector2Array()
			for j in o.size():
				mid.append(o[j].lerp(below[j], t))
			var d := []
			for j in o.size():
				d.append(ch)
			var top := _inset(o, d)
			# (the roll's middle, 45 degrees round the quarter from the side to the top)
			var shoulder := PackedVector2Array()
			for j in o.size():
				shoulder.append(top[j].lerp(mid[j], 0.707))
			rings.append(VehicleModels.ring_y(mid, y - ch))
			rings.append(VehicleModels.ring_y(shoulder, y - ch * 0.293))
			rings.append(VehicleModels.ring_y(top, y))
		else:
			rings.append(VehicleModels.ring_y(o, y))
	return k._add(parent, roofed(rings, key, crown), mat, col, pos)


## A box of `size` at `center` whose top is pressed sheet, rolled over its
## edges and crowned (see _yloft): a pickup bed's top rail, a roof pod. It
## catches the light as a rounded edge and a soft highlight, where a box's
## flat top flashed white end to end from the RTS camera.
static func _rolled(k: VehicleModels, parent: Node3D, key: String, center: Vector3, size: Vector3, mat: String, col: Variant = null) -> void:
	var h := Vector2(size.x, size.z) * 0.5
	var outline := [-h.x, -h.y, h.x, -h.y, h.x, h.y, -h.x, h.y]
	_yloft(k, parent, key, [outline, outline], [-size.y * 0.5, size.y * 0.5], minf(size.y * 0.6, h.x * 0.6), mat, col, center)


static var _roofs := {}


## A closed solid lofted through `rings` (convex, the same point count) whose
## last ring is a roof: the sides shaded smooth across edges flatter than
## ROLL degrees, so a rolled edge reads as one curve; the roof a fan from its
## middle whose normals lean out toward its edge by `crown` (see CROWN); the
## first ring capped flat. Cached by `key` (and the crown); public, so any
## family can crown a cab or a car's roof with it.
static func roofed(rings: Array, key: String, crown := CROWN) -> ArrayMesh:
	var cache_key := "%s|%.3f" % [key, crown]
	if _roofs.has(cache_key):
		return _roofs[cache_key]
	var body := VehicleProfiles.loft(rings, ROLL, false)
	var src: Array = body.get_meta(&"src")
	var vs: PackedVector3Array = (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var ns: PackedVector3Array = (src[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	for e: int in [0, rings.size() - 1]:
		var r: PackedVector3Array = rings[e]
		var c := VehicleModels._centroid(r)
		var out := c - VehicleModels._centroid(rings[1 if e == 0 else rings.size() - 2])
		var pn := Vector3.ZERO
		for i in range(1, r.size() - 1):
			pn += (r[i] - r[0]).cross(r[i + 1] - r[0])
		if pn.length_squared() < 1e-10:
			continue
		pn = pn.normalized()
		if pn.dot(out) < 0.0:
			pn = -pn
		var lean := crown if e > 0 else 0.0
		# (the lean measured across and along the roof separately, so a long
		# narrow top, a bed rail's, is crowned across its width too)
		var across := (Vector3.RIGHT - pn * pn.x).normalized()
		var along := pn.cross(across)
		var reach := Vector2(0.001, 0.001)
		for q in r:
			var d := q - c
			reach = Vector2(maxf(reach.x, absf(d.dot(across))), maxf(reach.y, absf(d.dot(along))))
		var rn := PackedVector3Array()
		for q in r:
			var d := q - c
			rn.append((pn + (across * d.dot(across) / reach.x + along * d.dot(along) / reach.y) * lean).normalized())
		for i in r.size():
			var j := (i + 1) % r.size()
			VehicleProfiles.tri(vs, ns, c, r[i], r[j], pn, rn[i], rn[j], pn)
	var mesh := Res.triangles(vs, ns)
	_roofs[cache_key] = mesh
	return mesh


## The height of a side profile's (z, y pairs, as _xbody takes) top edge at z.
static func _prof_top(prof: Array, z: float) -> float:
	var top := -INF
	var n := prof.size() >> 1
	for i in n:
		var a := Vector2(prof[i * 2], prof[i * 2 + 1])
		var b := Vector2(prof[(i * 2 + 2) % prof.size()], prof[(i * 2 + 3) % prof.size()])
		if (z - a.x) * (z - b.x) <= 0.0 and absf(b.x - a.x) > 1e-5:
			top = maxf(top, lerpf(a.y, b.y, (z - a.x) / (b.x - a.x)))
	return top


## The bonnet's shut line seen from above: a U of seam along the tops of the
## wings `x` either side of the centre, from the scuttle at `z0` forward to
## `z1`, and across the nose there, lying on the profile's top edge. Every
## car's bonnet is a separate pressing, and its gap is the line that breaks
## up the biggest panel the RTS camera sees.
static func _bonnet_line(k: VehicleModels, m: Node3D, prof: Array, x: float, z0: float, z1: float) -> void:
	var left := []
	var right := []
	for i in 5:
		var z := lerpf(z0, z1, i / 4.0)
		var y := _prof_top(prof, z) + 0.003
		left.append(Vector3(-x, y, z))
		right.push_front(Vector3(x, y, z))
	_gap(k, m, left + right)


## A bonnet from a breaker's yard, never painted to match: a film on the
## profile's top edge between the bonnet's shut lines (`x` either side of the
## centre, from the scuttle at `z0` to `z1` at the nose, as _bonnet_line
## takes them), grey primer (matt) or another car's colour, picked by `pick`
## and never one close to the car's own `col`. Seen from above the bonnet is
## the biggest panel a car shows the battle camera, so one car in a few with
## an odd one keeps a street of one shape from looking stamped from one mould.
static func _odd_bonnet(k: VehicleModels, m: Node3D, prof: Array, x: float, z0: float, z1: float, col: Color, pick: int) -> void:
	var spares: Array[Color] = [Color(0.46, 0.46, 0.43), Color(0.72, 0.71, 0.67), Color(0.2, 0.26, 0.36), Color(0.4, 0.14, 0.11)]
	var i := pick % spares.size()
	if absf(spares[i].r - col.r) + absf(spares[i].g - col.g) + absf(spares[i].b - col.b) < 0.2:
		i = (i + 1) % spares.size()
	var nose := Vector3(0, _prof_top(prof, z1) + 0.003, z1)
	var scuttle := Vector3(0, _prof_top(prof, z0) + 0.003, z0)
	_slab(k, m, nose, scuttle, 0.006, (x - 0.02) * 2.0, "paint" if i == 0 else "car_paint", spares[i])


## A panel gap on a car's body lying face up: a matt black bead, so it reads
## as the shadowed gap it is rather than catching the sun as trim would.
static func _gap(k: VehicleModels, m: Node3D, pts: Array, r := 0.005) -> void:
	VehicleBody.bead(k, m, pts, r, "rubber", Color(0.03, 0.03, 0.03), 5, false)


## A thin plate laid on a face given by its four corners (in order round it):
## the part [u0, u1] x [v0, v1] of it (u along c0-c1, v from c0-c1 to c3-c2),
## `out` proud of the face and `thick` thick, along the normal away from `inside`.
static func _pane(k: VehicleModels, parent: Node3D, key: String, c: Array, inside: Vector3, u0: float, u1: float, v0: float, v1: float, out: float, thick: float, mat: String, col: Variant = null) -> Variant:
	var clear := mat == "glass" and (key.begins_with("civ_off_") or key.begins_with("civ_hb") or key.begins_with("civ_suv")) and not key.ends_with("_roof")
	return VehicleGlazing.quad(k, parent, key, c, inside, Rect2(u0, v0, u1 - u0, v1 - v0), out, thick, mat, col, clear)


## A cab's hollow faces and their clear glass: each face is [corners, inside,
## openings] as VehicleCab.framed_face takes them, its shell in `mat`, each
## opening sealed in rubber as VehicleGlazing.polygon seals it. The panes are
## gathered into one sheet of clear glass (VehicleCab.mesh_glass: a near and
## a distant instance for the whole cab, where a pane each cost two more
## instances per window). `extra` adds already placed glass meshes, each
## [mesh, Transform3D], to the sheet.
static func _clear_cab(k: VehicleModels, parent: Node3D, faces: Array, mat: String, col: Variant = null, extra: Array = []) -> void:
	var glass := []
	for f: Array in faces:
		var surface := VehicleSurface.quad(f[0], f[1])
		var holes: Array[Rect2] = []
		holes.assign(f[2])
		k._add(parent, surface.shell(Rect2(0, 0, 1, 1), holes, 0.065), mat, col, Vector3.ZERO)
		for hole in holes:
			var outline := PackedVector2Array([hole.position, Vector2(hole.end.x, hole.position.y), hole.end, Vector2(hole.position.x, hole.end.y)])
			var shortest := INF
			for i in outline.size():
				shortest = minf(shortest, surface.point(outline[i]).distance_to(surface.point(outline[(i + 1) % outline.size()])))
			var seal := minf(0.014, shortest * 0.045)
			VehicleBody.boundary(k, parent, surface, outline, 0.012, seal, false, 0)
			VehicleBody._seal(k, parent, surface, outline, 0.012 - seal, seal * 0.42, 0, "metal_dark", null, VehicleBody.SEAL_ALL)
			glass.append([VehicleGlazing._crowned(surface.patch(outline, 0.012 * 0.6, 0.0, 0)), Transform3D.IDENTITY])
	glass.append_array(extra)
	# (joined from the arrays the panes keep: SurfaceTool.append_from read
	# each back from the renderer, a wait on the render thread apiece)
	if not glass.is_empty() and not k.burnt:
		VehicleCab.mesh_glass(k, parent, MeshArrays.joined(glass))


## The corners of face i of a loft between two rings (bottom i, i+1, top i+1, i).
static func _face(lo: PackedVector3Array, hi: PackedVector3Array, i: int) -> Array:
	var j := (i + 1) % lo.size()
	return [lo[i], lo[j], hi[j], hi[i]]


static func _ring(o: Array, y: float) -> PackedVector3Array:
	return VehicleModels.ring_y(VehicleModels._v2(o), y)


## A ring in the XY plane (an outline seen from the front) on a face leaning
## back: z = z0 at height y0, moving `slope` back per metre up.
static func _zring(p: PackedVector2Array, z0: float, slope: float, y0: float) -> PackedVector3Array:
	var r := PackedVector3Array()
	for q in p:
		r.append(Vector3(q.x, q.y, z0 + (q.y - y0) * slope))
	return r


## A box from a to b (w across, t thick), its width kept as level as it goes.
static func _strut(k: VehicleModels, parent: Node3D, a: Vector3, b: Vector3, w: float, t: float, mat: String, col: Variant = null, shadow := true) -> Variant:
	return VehicleFrames.beam(k, parent, a, b, w, t, mat, col, shadow, true)


## A box from a to b (its length), h tall about `up`, t thick: lamps and
## panels laid along a curving surface.
static func _slab(k: VehicleModels, parent: Node3D, a: Vector3, b: Vector3, h: float, t: float, mat: String, col: Variant = null, up := Vector3.UP, shadow := false) -> Variant:
	var mi: Variant = k._add(parent, Res.box(Vector3((b - a).length(), h, t)), mat, col, (a + b) * 0.5, Vector3.ZERO, Vector3.ONE, shadow)
	var x := (b - a).normalized()
	var z := x.cross(up).normalized()
	k._turn(mi, Basis(x, z.cross(x), z))
	return mi


## A tube from a to b.
static func _rod(k: VehicleModels, parent: Node3D, a: Vector3, b: Vector3, r: float, mat: String, col: Variant = null, segs := 8, shadow := true) -> Variant:
	return VehicleFrames.tube(k, parent, a, b, r, mat, col, segs, shadow)


## A tube bent through the given points.
static func _bent(k: VehicleModels, parent: Node3D, pts: Array, r: float, mat: String, col: Variant = null, segs := 8) -> void:
	VehicleFrames.path(k, parent, pts, r, mat, col, segs)


## A basis whose Y runs along d (X kept as near world X as it can be).
static func _along(d: Vector3) -> Basis:
	var y := d.normalized()
	var ref := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var z := ref.cross(y).normalized()
	var x := y.cross(z)
	return Basis(x, y, z)


static func _lamp(k: VehicleModels, parent: Node3D, s: Vector3, pos: Vector3, c: Color, rot := Vector3.ZERO) -> void:
	if (c.is_equal_approx(HEAD) or c.is_equal_approx(LENS)) and pos.z < 0 and s.z < minf(s.x, s.y):
		VehicleFittings.rectangular_headlamp(k, parent, pos, Vector2(s.x, s.y), rot)
	else:
		k._add(parent, Res.box(s), "signal_lens", c, pos, rot, Vector3.ONE, false)


## A number plate facing -z (front) or +z (rear), in its holder, tilted
## back by rot_x on a raked face. Its registration comes from where it is.
static func _plate(k: VehicleModels, parent: Node3D, pos: Vector3, rear: bool, w := 0.52, rot_x := 0.0) -> void:
	VehicleMarkings.plate(k, parent, pos, Vector2(w, 0.12), Vector3.BACK if rear else Vector3.FORWARD, rot_x)


## A wing mirror on an arm from `base`, on side s (+1 right, -1 left): the
## housing `size` (width, height) out at the arm's reach, its glass facing
## back. The housing is the shared moulded black one, whatever the body's
## paint (`_mat` and `_col` are kept for the callers). A car's (`mat`
## car_paint) is a car's mirror instead: a shell moulded in the body's paint,
## `size.z` wide and `size.y` tall, on a short black foot out from `base`, as
## every road car's is; a truck's mirror on tubular arms and a ball joint read
## as fitted kit on a hatchback's door, and cost a thousand vertices a side.
static func _mirror(k: VehicleModels, parent: Node3D, s: float, base: Vector3, reach: float, size: Vector3, mat: String, col: Variant = null) -> void:
	if mat != "car_paint":
		VehicleFittings.mirror(k, parent, base + Vector3(s * (reach + size.x * 0.4), 0.04, 0.04), Vector2(size.x, size.y), s * 0.12, [base], mat, col)
		return
	var at := base + Vector3(s * (reach + size.z * 0.5), 0.05, 0.03)
	var mount := k._pivot(parent, at)
	mount.rotation.y = s * 0.12
	# (the foot runs from the door into the shell's inboard end)
	_strut(k, parent, base, at - mount.basis.x * s * size.z * 0.3, 0.05, 0.03, "plain_dark", TRIM, false)
	k._add(mount, BevelMesh.make(Vector3(size.z, size.y, 0.07), minf(0.022, size.y * 0.24)), mat, col, Vector3.ZERO)
	k._box(mount, Vector3(size.z - 0.025, size.y - 0.025, 0.006), Vector3(0, 0, 0.036), "mirror", Color(0.78, 0.82, 0.84), Vector3.ZERO, false)
	k._fold(mount)


## A jerrycan standing at pos (turned by yaw).
static func _jerrycan(k: VehicleModels, parent: Node3D, pos: Vector3, c: Color, yaw := 0.0) -> void:
	VehicleFittings.jerrycan(k, parent, pos + Vector3(0, 0.23, 0), c, Vector3(0, yaw, 0))


## A loose tyre on its rim lying flat (spare), centre at pos.
static func _spare(k: VehicleModels, parent: Node3D, pos: Vector3, r: float, w: float, rot := Vector3.ZERO, hub_mat := "steel", hub_col: Variant = null) -> void:
	VehicleWheels.spare(k, parent, pos, r, w, rot, hub_mat, hub_col, "road")


# --- weapons ----------------------------------------------------------------------

## M2 .50 cal along -z, the receiver's trunnion at y above the parent's origin:
## spade grips for the gunner standing behind it, the ammo can on the left.
## Returns the muzzle.
static func _m2(k: VehicleModels, t: Node3D, y: float) -> Vector3:
	return VehicleWeapons.hmg(k, t, Vector3(0, y, 0.12), Vector3(0, y, -1.45), 1.0, -1.0, true, "gunmetal_w", OD)


## M249-pattern light machine gun (the LIM-85) along -z: butt and pistol grip,
## the 200-round box under the left of the receiver. Returns the muzzle.
static func _lmg(k: VehicleModels, t: Node3D, y: float) -> Vector3:
	return VehicleWeapons.mmg(k, t, Vector3(0, y, 0.05), Vector3(0, y, -0.82), 1.0, -1.0, true, "gunmetal_w", OD)


## SPG-9 recoilless rifle along -z on its saddle, the trunnion at y. Returns the muzzle.
static func _spg9(k: VehicleModels, t: Node3D, y: float) -> Vector3:
	var g := Color(0.3, 0.32, 0.25)
	# the thin forward tube, the fat chamber, the venturi flaring at the back
	k._cyl(t, 0.05, 0.05, 1.25, Vector3(0, y, -0.62), Vector3(PI / 2, 0, 0), "paint", g, 12)
	k._cyl(t, 0.062, 0.062, 0.05, Vector3(0, y, -1.24), Vector3(PI / 2, 0, 0), "paint", g.darkened(0.2), 12, false)
	k._cyl(t, 0.085, 0.085, 0.55, Vector3(0, y, 0.25), Vector3(PI / 2, 0, 0), "paint", g, 12)
	k._cyl(t, 0.065, 0.085, 0.12, Vector3(0, y, -0.08), Vector3(PI / 2, 0, 0), "paint", g, 12)
	k._cyl(t, 0.11, 0.07, 0.3, Vector3(0, y, 0.67), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 12)
	k._cyl(t, 0.115, 0.115, 0.03, Vector3(0, y, 0.82), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 12, false)
	# clamping bands, the sight on the left (its objective window looking
	# forward in line with the rubber eyecup at the back), trigger group underneath
	for z: float in [-0.6, 0.05]:
		k._cyl(t, 0.07, 0.07, 0.04, Vector3(0, y, z), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 10, false)
	VehicleMounts.sight(k, t, Vector3(-0.13, y + 0.06, 0.0), Vector3(0.08, 0.13, 0.2), [Rect2(Vector2(0, 0.03), Vector2(0.05, 0.045))], "paint", g.darkened(0.15))
	k._cyl(t, 0.025, 0.025, 0.1, Vector3(-0.13, y + 0.1, 0.13), Vector3(PI / 2, 0, 0), "rubber", null, 8, false)
	k._box(t, Vector3(0.05, 0.06, 0.16), Vector3(0, y - 0.11, 0.12), "gunmetal_w")
	k._box(t, Vector3(0.035, 0.1, 0.04), Vector3(0, y - 0.17, 0.2), "gunmetal_w", null, Vector3(-0.3, 0, 0), false)
	# the saddle the tube sits in
	k._box(t, Vector3(0.2, 0.08, 0.26), Vector3(0, y - 0.1, 0.0), "paint", g.darkened(0.1))
	return Vector3(0, y, -1.27)


# --- Offroad ----------------------------------------------------------------------
# --- MB 4WD -----------------------------------------------------------------------
# --- Truck ------------------------------------------------------------------------
# --- Van --------------------------------------------------------------------------
# --- Quadbike ---------------------------------------------------------------------
# --- Hatchback --------------------------------------------------------------------
# --- SUV --------------------------------------------------------------------------
# --- Kart -------------------------------------------------------------------------
# --- Tractor ----------------------------------------------------------------------
# --- ED-1 -------------------------------------------------------------------------


# --- parts shared by several vehicles' builders ----------------------------------------

## The irregulars' recognition panel on the doors.
static func _team_side(k: VehicleModels, team: int, x := 0.895, y := 0.82, z := -0.35) -> void:
	k._team_mark(k.root, team, Vector3(x, y, z), Vector3(0.02, 0.18, 0.4))
	k._team_mark(k.root, team, Vector3(-x, y, z), Vector3(0.02, 0.18, 0.4))


## A glasshouse lofted from the beltline ring up to the roof ring, its roof's
## edge rolled over into the pillars and the roof crowned (see _yloft). mat is
## the body's finish (a fielded vehicle's worn paint instead of car paint).
static func _glasshouse(k: VehicleModels, parent: Node3D, key: String, lo: PackedVector3Array, hi: PackedVector3Array, ch: float, col: Color, mat := "car_paint") -> void:
	var c := VehicleModels._centroid(hi)
	var n := hi.size()
	# The pillars and headers stand `proud` out of the glasshouse's faces, and
	# the roof rolls over from their outer face: its edge in plan is the roof
	# ring's pushed out by that much along each face (further in plan on a
	# raked face). (The roof sat on the bare faces, so the strips' tops stood
	# round it as a thin rim of upturned ledges that caught the sun.)
	var proud := 0.03
	var plan := PackedVector2Array()
	var out := []
	for i in n:
		var j := (i + 1) % n
		plan.append(Vector2(hi[i].x, hi[i].z))
		var fn := (lo[j] - lo[i]).cross(hi[i] - lo[i]).normalized()
		out.append(-proud / maxf(Vector2(fn.x, fn.z).length(), 0.3))
	var wide := _inset(plan, out)
	var ts: Array[float] = []
	var mid := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var top := PackedVector3Array()
	for i in n:
		var t := ch / maxf(0.05, hi[i].y - lo[i].y)
		ts.append(t)
		var edge := Vector3(wide[i].x, hi[i].y, wide[i].y)
		mid.append(edge + (lo[i] - hi[i]) * t)
		var flat := Vector3(c.x, hi[i].y, c.z)
		top.append(edge + (flat - edge).normalized() * ch)
		# (45 degrees round the quarter about the roll's centre, level with
		# the pillars' top and in under the roof's edge)
		var centre := Vector3(top[i].x, mid[i].y, top[i].z)
		shoulder.append(centre + (mid[i] - centre) * 0.707 + (top[i] - centre) * 0.707)
	k._add(parent, roofed([mid, shoulder, top], key + "_open_roof"), mat, col, Vector3.ZERO)
	var inside := VehicleModels._centroid(lo).lerp(c, 0.5)
	for face in 4:
		# (the strips stop where the roof's roll starts on this face)
		var vt := 1.0 - minf(ts[face], ts[(face + 1) % n])
		var corners := _face(lo, hi, face)
		var openings: Array = [[0.03, 0.97]]
		var v0 := 0.04
		var v1 := 0.95
		if face == 2:
			openings = [[0.12, 0.88]] if key == "civ_off" else ([[0.1, 0.9]] if key.begins_with("civ_suv") else [[0.08, 0.92]])
			v0 = 0.22 if key == "civ_off" else (0.16 if key.begins_with("civ_suv") else 0.12)
			v1 = 0.86 if key == "civ_off" else (0.88 if key.begins_with("civ_suv") else 0.9)
		elif face in [1, 3]:
			openings = [[0.06, 0.94]] if key == "civ_off" else ([[0.03, 0.43], [0.47, 0.8]] if key.begins_with("civ_suv") else [[0.04, 0.42], [0.47, 0.75], [0.79, 0.9]])
			v0 = 0.08 if key == "civ_off" else (0.1 if key.begins_with("civ_suv") else 0.07)
			v1 = 0.88 if key.begins_with("civ_suv") else 0.9
			if face == 3:
				openings.reverse()
				for i in openings.size():
					openings[i] = [1.0 - openings[i][1], 1.0 - openings[i][0]]
		# Fill the complement of the actual window apertures, including the
		# wide C-pillars. This preserves the coupe and pickup silhouettes.
		# Under the windscreen the strip is the scuttle: the black plastic
		# cowl the wipers park on.
		var sill_black := face == 0
		_pane(k, parent, "%s_sill_%d" % [key, face], corners, inside, 0, 1, 0, v0, 0, 0.03, "plain_dark" if sill_black else mat, TRIM if sill_black else col)
		v1 = minf(v1, vt)
		if vt - v1 > 0.004:
			_pane(k, parent, "%s_header_%d" % [key, face], corners, inside, 0, 1, v1, vt, 0, 0.03, mat, col)
		var last := 0.0
		for i in openings.size() + 1:
			var finish: float = openings[i][0] if i < openings.size() else 1.0
			# The pillars between two side windows (the B-pillar, the rear
			# door's frame) are blacked out in gloss trim on a modern car, so
			# the side glass reads as one dark band.
			var between := face in [1, 3] and i > 0 and i < openings.size()
			_pane(k, parent, "%s_pillar_%d_%d" % [key, face, i], corners, inside, last, finish, v0, v1, 0, 0.035, "plain" if between else mat, TRIM if between else col)
			if i < openings.size():
				last = openings[i][1]
		if face in [1, 3]:
			# the waist moulding along the foot of the side glass
			_pane(k, parent, "%s_belt_%d" % [key, face], corners, inside, 0.0, 1.0, maxf(0.0, v0 - 0.045), v0, 0.004, 0.03, "plain_dark", TRIM)
	# The cabin floor seen through the glass: dark carpet, door cards and the
	# parcel shelf at the waist, not the body's painted top.
	var tray_lo := PackedVector3Array()
	var tray_hi := PackedVector3Array()
	var lc := VehicleModels._centroid(lo)
	for q in lo:
		var p := q + Vector3(lc.x - q.x, 0, lc.z - q.z).normalized() * 0.05
		tray_lo.append(p + Vector3(0, 0.002, 0))
		tray_hi.append(p + Vector3(0, 0.012, 0))
	k._add(parent, VehicleModels.solid([tray_lo, tray_hi], key + "_tray"), "plain_dark", Color(0.07, 0.07, 0.07), Vector3.ZERO)
	var height := hi[0].y - lo[0].y
	var sc := Vector3(absf(lo[0].x) / 1.17, height / 0.91, (hi[2].z - hi[0].z) / 1.51)
	var origin := Vector3(0, lo[0].y - 1.95 * sc.y, hi[2].z + 2.91 * sc.z)
	# Cloth seats, not the military cab's olive vinyl, in the trim the owner
	# chose with the paint (charcoal, grey, a blue-grey or a beige), so a
	# street of parked cars isn't trimmed alike. (A parked car carries no kit
	# seed, so the pick follows its paint, which its own seed chose.)
	# (Each a shade lighter than the cloth's own colour, as woven cloth
	# scatters the light behind tinted glass: at 0.13 the charcoal seat backs
	# read through the windows as black boxes. A wreck keeps the old
	# charcoal.)
	var trims := [Color(0.2, 0.2, 0.21), Color(0.27, 0.27, 0.28), Color(0.2, 0.22, 0.27), Color(0.42, 0.37, 0.3)]
	var pick: int = hash(k.kit_seed * 7 + 11) if k.kit_seed >= 0 else hash(col.to_html())
	var trim: Color = Color(0.13, 0.13, 0.14) if k.wreck else trims[absi(pick) % trims.size()]
	var rear := false
	if not k.wreck:
		# A car's dash lies under the foot of its raked windscreen; a
		# saloon's front seats sit at the B-pillars and its rear bench in the
		# rear doors, a pickup's pair just short of its cab's back wall.
		# (Fitted between the roof's ends, as a truck's cab is between its
		# screen and back wall, the dash sat under the B-pillars and a
		# saloon's front seats in the rear doors' windows, the front ones
		# showing empty, and the pickup's dash under its roof.)
		sc.z = 0.8 if key == "civ_off" else 0.95
		origin.z = lo[0].z + 0.32 + 4.17 * sc.z
		rear = key != "civ_off"
	VehicleCab.interior(k, origin, sc, trim, "fabric", rear)


## The bits every car has: the chassis under it, the exhaust along the floor
## (its end open under the back), wipers.
static func _car_details(k: VehicleModels, m: Node3D, dy: float, zr: float, ywiper: float) -> void:
	k._cyl(m, 0.05, 0.05, 1.3, Vector3(0, 0.31 + dy, zr), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	VehicleFittings.exhaust_run(k, m, [Vector3(-0.35, 0.22 + dy, 0.0), Vector3(-0.35, 0.22 + dy, 1.6)], 0.03)
	for x: float in [-0.3, 0.2]:
		VehicleFittings.parked_wiper(k, m, Vector3(x, ywiper + 0.02, -0.73), 0.48, Vector3(-1.0, 0, 0.1))
