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
			_offroad(k, team, rng_seed, key.trim_prefix("offroad").trim_prefix("_"))
		"mb4wd", "mb4wd_lmg", "mb4wd_at":
			_mb4wd(k, team, rng_seed, key.trim_prefix("mb4wd").trim_prefix("_"))
		"fia_truck", "fia_truck_box":
			_truck(k, team, rng_seed, key.trim_prefix("fia_truck").trim_prefix("_"))
		"van_transport", "van_ambulance", "van_services":
			_van(k, team, rng_seed, key.trim_prefix("van_"))
		"quadbike":
			_quad(k, rng_seed)
		"hatchback", "hatchback_sport":
			_hatch(k, rng_seed, key == "hatchback_sport", team)
		"suv":
			_suv(k, rng_seed, team)
		"kart":
			_kart(k, rng_seed)
		"tractor":
			_tractor(k, rng_seed)
		"ed1":
			_ed1(k, team)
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

## Offroad: a Mitsubishi L200-style two-door pickup with an Audi Q7-ish face -
## the tall single-frame grille, swept headlights, flared arches - a single cab
## and a long open bed. Variants: "" plain, "hmg" an M2 on a pedestal with a
## gunner's shield, "at" an SPG-9 on a tripod, "repair" a workshop bed.
static func _offroad(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var col := _paint(rng_seed, 11 + v.length(), v != "")
	# A pickup the fighters have taken into the field is years from its last
	# polish: chalky, matte paint worn through at the edges, where a parked
	# one keeps its showroom clear coat.
	var fin := "car_paint" if v == "" or k.wreck else "paint"
	var hw := 0.89
	var zf := -1.58
	var zr := 1.42
	var wr := 0.38
	var ar := 0.47
	# the wheels: the trim's silver alloys, but about one pickup in three (and
	# more of the fighters') on the base model's black-painted steel wheels,
	# so a row of them isn't stamped from one mould; a wreck's stay silver
	# (a parked one's chosen by its paint, its look, so each look is one model)
	var rim_mat := "steel"
	var rim := Color(0.6, 0.61, 0.6)
	var rim_pick := absi(hash(rng_seed * 23 + 9)) if v != "" else absi(hash(_paint(rng_seed, 11, false)))
	if not k.wreck and rim_pick % (2 if v != "" else 3) == 0:
		rim_mat = "gunmetal_w"
		rim = Color(0.12, 0.12, 0.12)
	# ladder frame, the wheel tubs behind the wheels, axles and diffs, exhaust
	k._box(m, Vector3(0.9, 0.2, 4.5), Vector3(0, 0.46, 0.05), "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.66, z), Vector3(1.24, 0.48, 0.9))
	k._cyl(m, 0.06, 0.06, 1.3, Vector3(0, wr, zr), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	k._add(m, Res.sphere(0.14, 10), "gunmetal_w", null, Vector3(0.08, wr, zr), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	k._box(m, Vector3(0.7, 0.12, 0.5), Vector3(0, 0.32, zf), "gunmetal_w")
	# the exhaust tucked up under the frame rail, out past the rear bumper
	VehicleFittings.exhaust_run(k, m, [Vector3(0.38, 0.33, 0.15), Vector3(0.38, 0.33, 2.34)], 0.035, Vector3.ZERO, Vector3.ZERO, Vector2(0.12, 0.045))
	# the cab and front wings in one panel, the nose a loft with its corners
	# rounded off for the headlights to wrap round, the bed separate
	_xbody(k, m, "civ_off_body", [-2.26, 0.5, 0.33, 0.5, 0.33, 1.21, -0.92, 1.2, -2.26, 1.05],
		-hw, hw, 0.04, [[zf, wr, ar]], fin, col, 8, [], ROLL_BOXY)
	var nlo := [-0.72, -2.53, 0.72, -2.53, 0.89, -2.38, 0.89, -2.24, -0.89, -2.24, -0.89, -2.38]
	var nhi := [-0.68, -2.45, 0.68, -2.45, 0.87, -2.32, 0.87, -2.24, -0.87, -2.24, -0.87, -2.32]
	_yloft(k, m, "civ_off_nose", [nlo, nhi], [0.47, 1.05], 0.05, fin, col)
	var lo3 := _ring(nlo, 0.47)
	var hi3 := _ring(nhi, 1.05)
	var nin := Vector3(0, 0.8, -2.0)
	for f: int in [1, 5]:
		var fc := _face(lo3, hi3, f)
		var a := 0.1 if f == 1 else 0.0
		_pane(k, m, "civ_off_hlc%d" % f, fc, nin, a, a + 0.9, 0.64, 0.9, 0.0, 0.02, "gunmetal_w")
		_pane(k, m, "civ_off_hlcl%d" % f, fc, nin, a + 0.06, a + 0.84, 0.68, 0.87, 0.02, 0.008, "signal_lens", LENS)
	var ff := _face(lo3, hi3, 0)
	for s: int in [0, 1]:
		var u0 := 0.0 if s == 0 else 0.76
		_pane(k, m, "civ_off_hl%d" % s, ff, nin, u0, u0 + 0.24, 0.62, 0.9, 0.0, 0.02, "gunmetal_w")
		_pane(k, m, "civ_off_hll%d" % s, ff, nin, u0 + 0.02, u0 + 0.22, 0.66, 0.87, 0.02, 0.008, "signal_lens", LENS)
		for j in 2:
			var pu := u0 + 0.04 + j * 0.09 + (0.0 if s == 0 else 0.02)
			_pane(k, m, "civ_off_prj%d%d" % [s, j], ff, nin, pu, pu + 0.07, 0.7, 0.83, 0.028, 0.01, "signal_lens", HEAD)
		_pane(k, m, "civ_off_drl%d" % s, ff, nin, u0 + 0.02, u0 + 0.22, 0.6, 0.625, 0.02, 0.008, "signal_lens", Color(0.95, 0.95, 0.9))
		_pane(k, m, "civ_off_fog%d" % s, ff, nin, u0 + 0.06, u0 + 0.16, 0.14, 0.22, 0.0, 0.02, "signal_lens", LENS)
	# the black lower lip and the intake under the grille
	_pane(k, m, "civ_off_lip", ff, nin, 0.08, 0.92, 0.0, 0.1, 0.0, 0.04, "plain_dark", TRIM)
	_xbody(k, m, "civ_off_bedb", [0.39, 0.5, 2.5, 0.5, 2.5, 0.96, 0.39, 0.96], -hw, hw, 0.03, [[zr, wr, ar]], fin, col, 8, [], ROLL_BOXY)
	k._box(m, Vector3(1.6, 0.6, 0.08), Vector3(0, 0.85, 0.36), "plain_dark")
	# bed: walls on the tub, a ribbed liner, wheel tubs, the tailgate
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.3, 2.11), Vector3(s * (hw - 0.04), 1.1, 1.445), fin, col)
		_rolled(k, m, "civ_off_rail", Vector3(s * (hw - 0.05), 1.265, 1.445), Vector3(0.11, 0.035, 2.11), fin, col.darkened(0.08))
		VehicleWheelArches.tub(k, m, Vector3(s * 0.71, 1.06, zr), Vector3(0.2, 0.2, 0.92), s)
	k._box(m, Vector3(hw * 2.0, 0.3, 0.08), Vector3(0, 1.1, 0.43), fin, col)
	VehicleCargo.sideboard(k, m, Vector3(hw * 2.0 - 0.02, 0.32, 0.07), Vector3(0, 1.1, 2.47), fin, col, Vector3.ZERO, 2)
	k._box(m, Vector3(0.36, 0.04, 0.02), Vector3(0, 1.17, 2.51), "plain_dark", TRIM, Vector3.ZERO, false)
	k._box(m, Vector3(1.6, 0.02, 1.98), Vector3(0, 0.97, 1.45), "rubber")
	for i in 7:
		k._box(m, Vector3(0.05, 0.022, 1.96), Vector3(-0.66 + i * 0.22, 0.982, 1.45), "rubber", null, Vector3.ZERO, false)
	# glasshouse: windscreen raked hard back, a short cab with its back window
	var lo := _ring([-0.86, -0.92, 0.86, -0.92, 0.86, 0.32, -0.86, 0.32], 1.21)
	var hi := _ring([-0.71, -0.3, 0.71, -0.3, 0.73, 0.26, -0.73, 0.26], 1.79)
	_glasshouse(k, m, "civ_off", lo, hi, 0.04, col, fin)
	var inside := Vector3(0, 1.5, -0.2)
	_pane(k, m, "civ_off_ws", _face(lo, hi, 0), inside, 0.03, 0.97, 0.04, 0.95, 0.0, 0.012, "glass")
	# a parked one's sun shade up behind the windscreen, on some (by paint;
	# a pickup being driven has none up)
	if v == "" and team < 0 and absi(hash([col, 43])) % 4 == 0:
		VehicleEquipment.sunshade(k, m, _face(lo, hi, 0), inside, VehicleEquipment.SHADES[absi(hash([col, 44])) % VehicleEquipment.SHADES.size()])
	_pane(k, m, "civ_off_bw", _face(lo, hi, 2), inside, 0.12, 0.88, 0.22, 0.86, 0.0, 0.012, "glass")
	_pane(k, m, "civ_off_swr", _face(lo, hi, 1), inside, 0.06, 0.94, 0.08, 0.9, 0.0, 0.012, "glass")
	_pane(k, m, "civ_off_swl", _face(lo, hi, 3), inside, 0.06, 0.94, 0.08, 0.9, 0.0, 0.012, "glass")
	# doors: shut lines, handles, mirrors; side steps under them
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.88, 0.22]:
			VehicleBody.seam(k, m, [Vector3(s * (hw + 0.002), 1.19, z), Vector3(s * (hw + 0.002), 0.53, z)])
		VehicleDoors.pull(k, m, Vector3(s * (hw + 0.001), 1.1, 0.08), Vector3(s, 0, 0), Vector3.BACK, 0.13, 0.006, "plain_dark", TRIM)
		_mirror(k, m, s, Vector3(s * 0.86, 1.27, -0.78), 0.1, Vector3(0.1, 0.13, 0.17), "car_paint", col)
		VehicleFrames.step(k, m, Vector3(s * 0.86, 0.42, -0.28), Vector2(0.14, 1.6), Vector3.ZERO, "plain_dark", TRIM)
		k._box(m, Vector3(0.02, 0.09, 1.92), Vector3(s * (hw + 0.004), 0.56, -0.12), "plain_dark", TRIM)
		k._box(m, Vector3(0.012, 0.022, 2.5), Vector3(s * (hw + 0.002), 1.04, -0.97), "car_paint", col.darkened(0.25), Vector3.ZERO, false)
		k._box(m, Vector3(0.012, 0.022, 2.08), Vector3(s * (hw + 0.002), 1.04, 1.45), "car_paint", col.darkened(0.25), Vector3.ZERO, false)
		k._box(m, Vector3(0.04, 0.08, 0.06), Vector3(s * 0.8, 0.46, -0.85), "gunmetal_w", null, Vector3.ZERO, false)
		k._box(m, Vector3(0.04, 0.08, 0.06), Vector3(s * 0.8, 0.46, 0.3), "gunmetal_w", null, Vector3.ZERO, false)
		# flared arches in black plastic
		_flare(k, m, "civ_off_ff%d" % int(s), zf, wr, ar - 0.01, ar + 0.07, s * hw - 0.03, s * hw + 0.04, 0.27, PI - 0.27, "plain_dark", TRIM, 7)
		_flare(k, m, "civ_off_fr%d" % int(s), zr, wr, ar - 0.01, ar + 0.07, s * hw - 0.03, s * hw + 0.04, 0.27, PI - 0.27, "plain_dark", TRIM, 7)
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.765, wr, z), wr, 0.27, rim_mat, rim)
		# tall tail lights on the bed corners
		_lamp(k, m, Vector3(0.1, 0.32, 0.05), Vector3(s * (hw - 0.05), 1.05, 2.505), TAIL)
		_lamp(k, m, Vector3(0.1, 0.08, 0.05), Vector3(s * (hw - 0.05), 0.85, 2.505), AMBER)
	# fuel filler on the bed side
	VehicleFittings.filler(k, m, Vector3(-hw - 0.005, 0.84, 1.95), 0.06, Vector3.LEFT, "car_paint", col.darkened(0.1))
	# the bonnet's shut line along the wing tops and across above the grille
	_bonnet_line(k, m, [-2.26, 0.5, 0.33, 0.5, 0.33, 1.21, -0.92, 1.2, -2.26, 1.05], 0.74, -0.96, -2.22)
	# the face: the tall single-frame grille in a bright surround, slats, the
	# centre bar on them, plate. The grille's plane leans back with the nose,
	# 3 cm ahead of it (its domain y is height), so its recessed core shows.
	var slope := 0.08 / 0.58
	var gp := VehicleModels._v2([-0.4, 0.52, 0.4, 0.52, 0.44, 0.6, 0.37, 0.97, -0.37, 0.97, -0.44, 0.6])
	var face := VehicleSurface.plane(Vector3(0, 0, -2.53 - 0.47 * slope - 0.03), Vector3.LEFT, Vector3(0, 1, slope))
	VehicleFittings.vent(k, m, face, gp, "steel", Color(0.62, 0.63, 0.62), 5)
	k._box(m, Vector3(0.05, 0.28, 0.02), Vector3(0, 0.82, -2.53 + 0.35 * slope - 0.065), "steel", Color(0.6, 0.61, 0.6), Vector3(slope, 0, 0), false)
	_plate(k, m, Vector3(0, 0.62, -2.53 + 0.15 * slope - 0.05), false, 0.52, slope)
	for s: float in [-1.0, 1.0]:
		_lamp(k, m, Vector3(0.05, 0.04, 0.12), Vector3(s * 0.9, 0.98, -2.22), AMBER)
	# wipers, the aerial on the wing by the windscreen pillar
	for x: float in [-0.32, 0.22]:
		VehicleFittings.parked_wiper(k, m, Vector3(x, 1.235, -0.86), 0.5, Vector3(-0.8, 0, 0.12))
	VehicleFittings.antenna(k, m, Vector3(0.84, 1.2, -0.88), 0.0, Vector3(0, 0.9, 0.13), 0.006, "gunmetal_w", null, "whip")
	# rear: step bumper with its tread, plate, tow ball (its mount reaching
	# back under the bumper from a plate bolted inside it; the box 20 cm deep
	# for a ball 4 cm in radius, its crown 0.58 m up)
	VehicleMounts.bumper(k, m, Vector3(1.76, 0.16, 0.16), Vector3(0, 0.55, 2.56), "steel", Color(0.5, 0.5, 0.5))
	VehicleFrames.step(k, m, Vector3(0, 0.64, 2.58), Vector2(0.5, 0.12), Vector3.ZERO, "plain_dark", TRIM)
	_plate(k, m, Vector3(0, 0.79, 2.515), true)
	VehicleMounts.hitch(k, m, Vector3(0, 0.49, 2.606), Vector3(0.14, 0.18, 0.2), Vector3.ZERO, "ball")
	# Some owners snap a soft tonneau over the empty bed, on the rails and two
	# bows (the paint picks it, as the stock keys a parked pickup): black
	# vinyl when new, a few summers on a charcoal the sun has dulled. It is
	# matt, a rubbery leather-grain vinyl with only a soft sheen (in the
	# glossy coating, a mid grey, it mirrored the sky as a blank pale card
	# over half the truck from above).
	if v == "" and absi(hash([col, 37])) % 5 < 2:
		VehicleEquipment.bed_cover(k, m, Vector3(0, 1.284, 1.45), Vector2(1.8, 2.1), 2, Color(0.07, 0.07, 0.068) if absi(hash([col, 37])) % 5 == 0 else Color(0.13, 0.13, 0.125), "rubber")
	elif v == "" and not k.wreck and absi(hash([col, 37])) % 5 == 2:
		# or a load roped down in the bed under a tarp: a blue polythene one
		# from the hardware shop, glossy and smooth, or an old army drab in
		# cotton duck
		var poly := absi(hash([col, 38])) % 3 != 0
		VehicleCloth.load_cover(k, Vector3(0, 0.99, 1.72), Vector3(1.3, 0.42, 1.2), Color(0.15, 0.29, 0.52) if poly else Color(0.3, 0.32, 0.23), false, "coated" if poly else "canvas_white")
	match v:
		"hmg":
			_off_hmg(k, team)
		"at":
			_off_at(k, team)
		"repair":
			_off_repair(k, team)


## An M2 on a tall pedestal in the bed, its bore half a metre over the cab
## roof so it fires forward over the cab, behind a gunner's shield; the
## gunner on the bed floor behind it, the grips at his chest. The kit is in
## the bed's back corners, clear of where he stands.
static func _off_hmg(k: VehicleModels, team: int) -> void:
	var m := k.root
	var floor_y := 0.993
	var base := Vector3(0, floor_y, 1.35)
	var pivot := Vector3(0, 1.94, 1.35)
	for i in 2:
		VehicleFittings.ammo_can(k, m, Vector3(-0.6, floor_y + 0.095 + i * 0.19, 2.25), OD, Vector3(0, PI / 2, 0), Vector3(0.14, 0.19, 0.3))
	VehicleCargo.crate_stack(k, m, Vector3(0.58, floor_y, 2.24), Vector3(0.38, 0.25, 0.3), Vector3i.ONE, "wood")
	_bed_guard(k, 0.6, 2.06)
	k.turret = k._pivot(m, pivot)
	var t := k.turret
	# the pintle post braced on its bolted plate, the swivel and cradle on top
	VehicleMounts.pedestal(k, m, base, pivot, t, "gunmetal_w", null, 0.46, Vector2(0.048, 0.056))
	var tip := _m2(k, t, 0.36)
	k.mg_tip = k._tip(t, tip)
	# the shield: a plate with the barrel's slot, wings wrapped back, a vision slit
	VehicleMounts.gun_shield(k, t, Vector3(0, 0.388, -0.42), Vector2(0.62, 0.46), "paint", Color(0.2, 0.21, 0.19), 0.1, Vector2(0.2, -0.45), Vector2(0.11, 0.17), 0.02)
	k.gunner_floor = {"on": m, "y": floor_y, "area": Rect2(Vector2(-0.6, 0.62), Vector2(1.2, 1.68))}
	_team_side(k, team)


## An SPG-9 on its tripod in the bed.
static func _off_at(k: VehicleModels, team: int) -> void:
	var m := k.root
	var top := Vector3(0, 1.7, 1.45)
	for a: float in [0.0, 2.2, -2.2]:
		var foot := Vector3(sin(a) * 0.62, 0.99, 1.45 + cos(a) * 0.55)
		_rod(k, m, top + Vector3(0, -0.08, 0), foot, 0.028, "paint", OD)
		k._box(m, Vector3(0.1, 0.02, 0.1), foot, "gunmetal_w")
	k._cyl(m, 0.06, 0.07, 0.14, top + Vector3(0, -0.06, 0), Vector3.ZERO, "paint", OD, 10)
	# crates of rounds in the bed, the one by the tailgate strapped down
	VehicleCargo.crate_stack(k, m, Vector3(-0.35, 0.98, 2.25), Vector3(0.7, 0.24, 0.3), Vector3i.ONE, "wood_dark", null, 0.0, [0.0])
	VehicleCargo.crate_stack(k, m, Vector3(-0.35, 0.98, 0.7), Vector3(0.7, 0.24, 0.3), Vector3i.ONE, "wood_dark")
	_bed_guard(k, 0.72, 2.2)
	k.turret = k._pivot(m, top)
	var t := k.turret
	k._cyl(t, 0.07, 0.07, 0.1, Vector3(0, 0.05, 0), Vector3.ZERO, "paint", OD, 10)
	var tip := _spg9(k, t, 0.33)
	k.gun_tip = k._tip(t, tip)
	k.mg_tip = k.gun_tip
	_team_side(k, team)


## The workshop pickup: tool chests, a spare wheel, jerrycans, gas bottles and
## a little davit crane over the tailgate; an amber beacon on the cab.
static func _off_repair(k: VehicleModels, team: int) -> void:
	var m := k.root
	var tc := Color(0.55, 0.16, 0.12)
	for s: float in [-1.0, 1.0]:
		# a tool chest along each side, its lid hinged outboard and latched inboard
		VehicleEquipment.storage(k, m, Vector3(s * 0.56, 1.19, 0.98), Vector3(1.0, 0.42, 0.42), "paint", tc if s < 0 else Color(0.3, 0.32, 0.33), Vector3(0, s * PI / 2, 0))
	_spare(k, m, Vector3(0.0, 1.36, 0.6), 0.36, 0.25, Vector3(PI / 2, 0, 0), "steel", Color(0.55, 0.56, 0.55))
	VehicleWheels.carrier(k, m, Vector3(0.0, 1.36, 0.6), 0.36, 0.25, Vector3(PI / 2, 0, 0), "cradle", Vector3(0.0, 0.98, 0.6))
	for i in 3:
		_jerrycan(k, m, Vector3(-0.6 + i * 0.19, 0.98, 2.2), [Color(0.3, 0.33, 0.22), Color(0.5, 0.1, 0.08), Color(0.3, 0.33, 0.22)][i])
	# a welding set's two bottles racked across the bed, capped
	VehicleEquipment.gas_bottle(k, m, [Vector3(0.62, 1.43, 1.85), Vector3(0.4, 1.43, 1.85)], 0.1, 0.9, [Color(0.2, 0.3, 0.22), Color(0.6, 0.5, 0.18)], Vector3.BACK)
	# the davit: a post in the corner, a boom swung out over the tailgate,
	# its hook on the wire from the boom's end; the brace and winch drum on the post
	var post := Vector3(0.7, 0.98, 2.32)
	var yc := Color(0.55, 0.45, 0.16)
	VehicleMounts.crane(k, m, post, post + Vector3(0, 0.78, 0), post + Vector3(-0.35, 0.86, 0.5), Vector2(0.07, 0.08), "paint", yc, Vector3.ZERO, Vector3(0.05, 0.06, 0.82), Vector3.ZERO, [], post + Vector3(-0.35, 0.46, 0.5), Vector3.INF, Vector3(0.04, 0.08, 0.03))
	_strut(k, m, post + Vector3(0, 0.45, 0), post + Vector3(-0.2, 0.8, 0.28), 0.04, 0.04, "paint", yc)
	k._cyl(m, 0.05, 0.05, 0.08, post + Vector3(0.0, 0.55, 0.07), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 10)
	# the amber beacon on its bar on the cab roof
	VehicleFittings.light_bar(k, m, Vector3(0, 1.815, 0.0), Vector3(0.5, 0.05, 0.16), [AMBER], "beacon", Vector3(0.08, 0.1, 0.07))
	_team_side(k, team)


## What the fighters have put up round an armed Offroad's bed, z0..z1 along
## it (clear of the kit in the back corners), from its kit seed: on a quarter,
## steel plates bolted up inside the bed's walls to chest height, cut from
## whatever they found, their bolt heads inside the bed; on the rest nothing.
## Never on a wreck or scenery.
static func _bed_guard(k: VehicleModels, z0: float, z1: float) -> void:
	var m := k.root
	var rng := VehicleCargo.kit(k, m, Vector3(0, 1.28, (z0 + z1) * 0.5), 43)
	if rng == null or k.wreck:
		return
	var pick := rng.randf()
	if pick >= 0.55 and pick < 0.8:
		var steel: Color = [Color(0.3, 0.29, 0.26), Color(0.4, 0.4, 0.38), Color(0.36, 0.27, 0.19)][rng.randi_range(0, 2)]
		var length := minf(z1 - z0, 1.4)
		for s: float in [-1.0, 1.0]:
			VehicleMounts.applique(k, m, Vector3(s * 0.804, 1.265, z0 + length * 0.5), Vector3(length, 0.57, 0.012), Vector3(0, -s * PI / 2, 0), "rust_steel" if steel.b < 0.2 else "gunmetal_w", steel, Vector2i(4, 2))


## The irregulars' recognition panel on the doors.
static func _team_side(k: VehicleModels, team: int, x := 0.895, y := 0.82, z := -0.35) -> void:
	k._team_mark(k.root, team, Vector3(x, y, z), Vector3(0.02, 0.18, 0.4))
	k._team_mark(k.root, team, Vector3(-x, y, z), Vector3(0.02, 0.18, 0.4))


# --- MB 4WD -----------------------------------------------------------------------

## MB 4WD: a two-door Jeep Wrangler (JK) - the flat face with its seven-slot
## grille and round headlights, a flat bonnet between flat-topped wings with
## squared flares, an upright windscreen frame, a tub with exposed door
## hinges, the spare on the tailgate and a sport bar inside. The plain one has
## a soft top; the technicals ride open with a gun on a pintle over the rear:
## "lmg" an LIM-85, "at" an SPG-9.
static func _mb4wd(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var col := _paint(rng_seed, 23 + v.length(), v != "")
	# (a fielded one's paint worn matte, as the offroad's)
	var fin := "car_paint" if v == "" or k.wreck else "paint"
	var hw := 0.84
	var zf := -1.22
	var zr := 1.2
	var wr := 0.39
	var ar := 0.5
	var bar := Color(0.1, 0.1, 0.1)
	# frame, wheel tubs, axles (solid beam axles front and rear), the skid plate
	k._box(m, Vector3(0.86, 0.18, 3.9), Vector3(0, 0.5, 0.0), "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.7, z), Vector3(1.2, 0.5, 0.95))
		k._cyl(m, 0.06, 0.06, 1.3, Vector3(0, wr, z), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
		k._add(m, Res.sphere(0.13, 10), "gunmetal_w", null, Vector3(0.1, wr, z), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	k._box(m, Vector3(0.7, 0.05, 0.9), Vector3(0, 0.36, -0.5), "gunmetal_w")
	# the exhaust along the skid plate's edge, hung from the frame rail above
	VehicleFittings.exhaust_run(k, m, [Vector3(-0.35, 0.36, -0.6), Vector3(-0.35, 0.36, 1.8)], 0.035, Vector3.ZERO, Vector3.ZERO, Vector2.ZERO, 0.05)
	# the tub: a floor pan with the arches cut out, walls standing on it
	_xbody(k, m, "civ_mb_tub", [-0.84, 0.58, 1.98, 0.58, 1.98, 0.97, -0.84, 0.97], -hw, hw, 0.035, [[zf, wr, ar], [zr, wr, ar]], fin, col, 5, [], ROLL_BOXY)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.07, 0.25, 2.82), Vector3(s * (hw - 0.033), 1.06, 0.57), fin, col)
	k._box(m, Vector3(hw * 2.0 + 0.004, 0.25, 0.08), Vector3(0, 1.06, 1.94), fin, col)
	k._box(m, Vector3(hw * 2.0, 0.3, 0.16), Vector3(0, 1.07, -0.78), fin, col)
	# bonnet over a narrow engine bay, then the flat-topped wings with flares
	k._box(m, Vector3(1.2, 0.36, 1.1), Vector3(0, 0.78, -1.4), "plain_dark")
	# (the G's bonnet is near flat, pressed with only a faint dome: crowned
	# as a saloon's, the sun gathered on it in one hot round spot; a wreck
	# keeps the bonnet it had)
	_xbody(k, m, "civ_mb_bonnet", [-1.96, 0.9, -0.84, 0.9, -0.84, 1.17, -1.96, 1.12], -0.71, 0.71, 0.03, [], fin, col, 8, [], ROLL_BOXY, VehicleWheelArches.CROWN if k.wreck else 0.08)
	for s: float in [-1.0, 1.0]:
		var x0 := 0.6 if s > 0 else -0.95
		_xbody(k, m, "civ_mb_wing%d" % int(s), [-2.0, 0.76, -1.9, 0.68, -0.84, 0.6, -0.84, 1.06, -1.98, 1.06], x0, x0 + 0.35, 0.03, [[zf, wr, ar]], fin, col, 5, [], ROLL_BOXY)
		_flare(k, m, "civ_mb_ff%d" % int(s), zf, wr, ar - 0.01, ar + 0.07, s * 0.92 - 0.04, s * 0.92 + 0.05, 0.3, PI - 0.15, "plain_dark", TRIM, 5)
		_flare(k, m, "civ_mb_fr%d" % int(s), zr, wr, ar - 0.01, ar + 0.07, s * hw - 0.03, s * hw + 0.05, 0.38, PI - 0.38, "plain_dark", TRIM, 5)
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.79, wr, z), wr, 0.29, "gunmetal_w", Color(0.25, 0.25, 0.24))
		# hood latches, indicator on the wing, exposed hinges, the door's
		# shut lines and handle, a black mirror, rock rails
		k._box(m, Vector3(0.05, 0.05, 0.1), Vector3(s * 0.69, 1.14, -1.8), "plain_dark", TRIM)
		_lamp(k, m, Vector3(0.1, 0.04, 0.12), Vector3(s * 0.8, 1.065, -1.88), AMBER)
		# (the left door's hinges are the mirror image of the right's)
		for y: float in [0.75, 1.06]:
			VehicleDoors.hinge(k, m, Vector3(s * hw, y, -0.78), Vector3(s, 0, 0), Vector3.UP, 0.014, "plain_dark", TRIM, s < 0.0)
		# (each shut line as (z, its foot): the front one stops on the arch)
		for e: Vector2 in [Vector2(-0.82, 0.7), Vector2(0.3, 0.58)]:
			VehicleBody.seam(k, m, [Vector3(s * (hw + 0.006), 1.18, e.x), Vector3(s * (hw + 0.006), e.y, e.x)])
		VehicleBody.seam(k, m, [Vector3(s * (hw + 0.006), 1.175, -0.81), Vector3(s * (hw + 0.006), 1.175, 0.29)])
		VehicleDoors.pull(k, m, Vector3(s * (hw + 0.004), 1.08, 0.18), Vector3(s, 0, 0), Vector3.BACK, 0.12, 0.006, "plain_dark", TRIM)
		_mirror(k, m, s, Vector3(s * 0.85, 1.12, -0.72), 0.12, Vector3(0.05, 0.16, 0.14), "plain_dark", TRIM)
		_rod(k, m, Vector3(s * 0.8, 0.5, -0.75), Vector3(s * 0.8, 0.5, 0.65), 0.04, "plain_dark", TRIM, 8)
		# square tail lights on the rear corners
		_lamp(k, m, Vector3(0.12, 0.26, 0.04), Vector3(s * 0.74, 0.98, 1.99), TAIL)
		_lamp(k, m, Vector3(0.12, 0.06, 0.04), Vector3(s * 0.74, 0.82, 1.99), AMBER)
	# the face: seven slots between round headlights, bumper with tow hooks.
	# The slots are the gaps between eight body-coloured bars of a grille set
	# 3 cm proud of the leaning panel, inside the headlights' bezels; it fills
	# the opening below the bonnet's nose, which covers the panel above 0.9 m.
	var slope := 0.06 / 0.48
	var gp := VehicleModels._v2([-0.68, 0.62, 0.68, 0.62, 0.7, 0.68, 0.7, 1.08, -0.7, 1.08, -0.7, 0.68])
	k._add(m, VehicleModels.solid([_zring(gp, -1.92, slope, 0.62), _zring(gp, -1.97, slope, 0.62)], "civ_mb_grille"), fin, col, Vector3.ZERO)
	var lean := Vector3(-slope, PI, 0)
	VehicleFittings.grille(k, m, Vector3(0, 0.78, -1.97 + 0.16 * slope) + Basis.from_euler(lean).z * 0.03, Vector2(0.7, 0.24), lean, fin, col, 8, true)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.5, 0.88, -1.975 + 0.26 * slope), Vector3(0.25, 0.25, 0.04), -1.0, [0.1], Rect2(), "", Vector3.ZERO, "round", Vector3(slope, 0, 0), "plain_dark", TRIM)
		_lamp(k, m, Vector3(0.1, 0.05, 0.03), Vector3(s * 0.5, 0.69, -1.97), AMBER)
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.5, 0.56, -2.07), -1.0, Vector3(0.06, 0.08, 0.1), 0.03, "paint", Color(0.45, 0.08, 0.06))
	VehicleMounts.bumper(k, m, Vector3(1.86, 0.18, 0.16), Vector3(0, 0.6, -1.99), "plain_dark", bar)
	_plate(k, m, Vector3(0, 0.6, -2.075), false)
	# windscreen: an upright frame folding on the cowl, wipers
	var wlo := Vector3(0, 1.17, -0.8)
	var whi := Vector3(0, 1.72, -0.53)
	for s: float in [-1.0, 1.0]:
		_strut(k, m, wlo + Vector3(s * 0.73, 0, 0), whi + Vector3(s * 0.73, 0, 0), 0.07, 0.06, fin, col)
		k._box(m, Vector3(0.05, 0.06, 0.08), wlo + Vector3(s * 0.66, 0.0, 0.06), "plain_dark", TRIM)
	_strut(k, m, wlo + Vector3(-0.76, 0.02, 0), wlo + Vector3(0.76, 0.02, 0), 0.07, 0.06, fin, col)
	_strut(k, m, whi + Vector3(-0.76, 0, 0), whi + Vector3(0.76, 0, 0), 0.08, 0.06, fin, col)
	var wc := [wlo + Vector3(-0.7, 0.03, 0), wlo + Vector3(0.7, 0.03, 0), whi + Vector3(0.7, -0.03, 0), whi + Vector3(-0.7, -0.03, 0)]
	_pane(k, m, "civ_mb_ws", wc, Vector3(0, 1.4, 0.0), 0.0, 1.0, 0.0, 1.0, -0.01, 0.012, "glass")
	for x: float in [-0.36, 0.2]:
		VehicleFittings.parked_wiper(k, m, Vector3(x, 1.24, -0.84), 0.45, Vector3(-0.6, 0, 0.1))
	VehicleFittings.antenna(k, m, Vector3(0.8, 1.06, -1.0), 0.0, Vector3(0, 0.89, 0.15), 0.006, "gunmetal_w", null, "whip")
	# inside: dash, the wheel (left-hand drive), two buckets and a bench
	VehicleCab.dashboard(k, m, Vector3(1.5, 0.16, 0.24), Vector3(0, 1.2, -0.62), "plain_dark", TRIM)
	VehicleCab.steering_wheel(k, m, Vector3(-0.38, 1.33, -0.42), 0.19, Vector3(1.1, 0, 0), "plain_dark", TRIM)
	_rod(k, m, Vector3(-0.38, 1.33, -0.42), Vector3(-0.38, 1.22, -0.6), 0.025, "plain_dark", TRIM, 6)
	# An open Wrangler's seats are trimmed to sit out the rain: a stain-shedding
	# woven cloth, black or dark slate, on most, vinyl-faced leather, black or
	# saddle, on the rest (the paint picks which, as the stock keys a parked
	# one). (A wreck keeps the trim it always had.)
	var trim := absi(hash([col, 47]))
	var vinyl_trim := trim % 3 == 0
	var seat_mat := "plastic" if k.wreck else ("coated" if vinyl_trim else "nylon")
	var seat_col := Color(0.16, 0.16, 0.15)
	if not k.wreck:
		seat_col = [Color(0.09, 0.09, 0.09), Color(0.3, 0.22, 0.15) if vinyl_trim else Color(0.2, 0.21, 0.22)][(trim >> 3) % 2]
	# (under a roof the backs are a hand lower, so the headrests clear its
	# lining: at full height they stood up through the top as two dark
	# slots on it; a wreck keeps its seats)
	var back_h := 0.56 if v == "" and not k.wreck else 0.62
	for s: float in [-1.0, 1.0]:
		VehicleCab.seat(k, m, Vector3(s * 0.38, 1.04, -0.08), Vector3(0.5, back_h, 0.5), Vector3.ZERO, seat_col, seat_mat, true)
	# the rear bench on the tub floor, its back leaning away from the sitters
	VehicleCab.bench(k, m, Vector3(0, 1.04, 0.95), Vector3(1.4, 0.12, 0.45), Vector3.FORWARD, Vector3(-0.04, 0.5, 0.12), "plain" if k.wreck else seat_mat, seat_col, 0.0, false, 0.12, 0.035)
	# the sport bar: a hoop behind the front seats, rails forward to the
	# windscreen frame and back down to the rear corners, a diagonal clamped
	# between the hoop and each rear rail, the feet bolted down
	var bt := 1.76
	var sport: Array = [[Vector3(-0.72, 1.0, 0.42), Vector3(-0.72, bt, 0.38), Vector3(0.72, bt, 0.38), Vector3(0.72, 1.0, 0.42)]]
	for s: float in [-1.0, 1.0]:
		sport.append([Vector3(s * 0.72, bt, 0.38), Vector3(s * 0.72, bt, -0.5)])
		sport.append([Vector3(s * 0.72, bt, 0.38), Vector3(s * 0.72, bt, 1.4), Vector3(s * 0.72, 1.0, 1.84), 0.035])
		sport.append([Vector3(s * 0.72, 1.45, 0.4), Vector3(s * 0.72, 1.2, 1.7), 0.03])
	VehicleFrames.roll_bar(k, m, sport, 0.04, "plain", bar)
	# The bar is padded where heads and shoulders meet it: thick foam sleeves
	# in black vinyl zipped round the hoop and the rails over the seats,
	# satin over the bar's matt powder coat and a hand thicker, on the open
	# ones the crews ride in (under the plain one's soft top the hood sits on
	# the bare bars; the rear rails stop short of the gun's cross bar). A
	# wreck's burnt off.
	if not k.wreck and v != "":
		var pad := 0.062
		_bent(k, m, [Vector3(-0.72, 1.3, 0.405), Vector3(-0.72, bt - 0.12, 0.385), Vector3(-0.6, bt, 0.38), Vector3(0.6, bt, 0.38), Vector3(0.72, bt - 0.12, 0.385), Vector3(0.72, 1.3, 0.405)], pad, "coated", bar.lightened(0.02), 8)
		for s: float in [-1.0, 1.0]:
			_rod(k, m, Vector3(s * 0.72, bt, 0.24), Vector3(s * 0.72, bt, -0.38), pad, "coated", bar.lightened(0.02), 8)
			_rod(k, m, Vector3(s * 0.72, bt, 0.52), Vector3(s * 0.72, bt, 1.0), pad, "coated", bar.lightened(0.02), 8)
	# rear: spare wheel on the tailgate, bumper, plate; the fuel filler on the
	# left quarter, its cap seated on the tub's side
	_spare(k, m, Vector3(0, 1.08, 2.11), wr, 0.27, Vector3(PI / 2, 0, 0), "gunmetal_w", Color(0.25, 0.25, 0.24))
	VehicleWheels.carrier(k, m, Vector3(0, 1.08, 2.11), wr, 0.27, Vector3(PI / 2, 0, 0), "hub", Vector3(0, 1.08, 1.98))
	# Most owners fit a vinyl cover over the tailgate spare: black, grey, tan
	# or colour-matched, some with a printed band. (The paint picks it, since
	# the stock keys a parked car by its paint alone.)
	var cover := absi(hash([col, 31]))
	if cover % 5 < 3:
		var vinyl: Array[Color] = [Color(0.07, 0.07, 0.07), Color(0.07, 0.07, 0.07), Color(0.28, 0.28, 0.27), Color(0.4, 0.36, 0.28), col.darkened(0.12)]
		var vc := vinyl[(cover >> 3) % vinyl.size()]
		VehicleEquipment.wheel_cover(k, m, Vector3(0, 1.08, 2.11), wr, 0.27, Vector3(PI / 2, 0, 0), vc, Color(0.78, 0.78, 0.74) if (cover >> 6) % 2 == 0 and vc.v < 0.3 else (null as Variant))
	VehicleMounts.bumper(k, m, Vector3(1.8, 0.16, 0.14), Vector3(0, 0.58, 2.03), "plain_dark", bar)
	_plate(k, m, Vector3(-0.55, 0.85, 1.985), true)
	k._box(m, Vector3(0.04, 0.06, 0.1), Vector3(0.0, 0.48, 2.08), "gunmetal_w")
	VehicleFittings.filler(k, m, Vector3(-hw - 0.005, 0.9, 1.6), 0.06, Vector3.LEFT, "plain_dark", TRIM)
	match v:
		"lmg", "at":
			_mb_gun(k, team, v == "at")
		_:
			_mb_top(k, rng_seed, col, fin)


## The plain MB 4WD's top: dark canvas over the bars, clear side and rear
## curtains; or, on most bought new (chosen by `paint`, the parked car's
## look), the factory hardtop in the body's paint.
static func _mb_top(k: VehicleModels, rng_seed := 0, paint: Variant = null, fin := "car_paint") -> void:
	var m := k.root
	var lo := _ring([-0.83, -0.52, 0.83, -0.52, 0.83, 1.97, -0.83, 1.97], 1.12)
	var hi := _ring([-0.78, -0.5, 0.78, -0.5, 0.78, 1.9, -0.78, 1.9], 1.82)
	# Two owners in three keep the factory hardtop: a GRP shell in the body's
	# colour (white on some, as the dealers sold it), its top pressed with a
	# crown and a drip rail along each side over the door glass. Only a soft
	# top is black, and its bows show through it. (A black slab of a roof on
	# a white car read as a plastic lid; a wreck keeps the hood it had.)
	var ph := absi(hash([paint, 59])) if paint is Color else 0
	if paint is Color and not k.wreck and rng_seed != 0 and ph % 3 != 0:
		var shell: Color = paint if (ph >> 3) % 3 != 0 else Color(0.76, 0.75, 0.71)
		_yloft(k, m, "civ_mb_hard", [[-0.83, -0.52, 0.83, -0.52, 0.83, 1.97, -0.83, 1.97], [-0.78, -0.5, 0.78, -0.5, 0.78, 1.9, -0.78, 1.9]], [1.12, 1.82], 0.05, fin, shell, Vector3.ZERO, 0.4)
		var cabin := Vector3(0, 1.4, 0.7)
		# (the shell's glass is fixed: one rear pane, two along each side)
		_pane(k, m, "civ_mb_hardr", _face(lo, hi, 2), cabin, 0.1, 0.9, 0.3, 0.86, 0.0, 0.01, "glass")
		_pane(k, m, "civ_mb_hardsr", _face(lo, hi, 1), cabin, 0.05, 0.4, 0.24, 0.86, 0.0, 0.01, "glass")
		_pane(k, m, "civ_mb_hardsr2", _face(lo, hi, 1), cabin, 0.46, 0.92, 0.24, 0.86, 0.0, 0.01, "glass")
		_pane(k, m, "civ_mb_hardsl", _face(lo, hi, 3), cabin, 0.6, 0.95, 0.24, 0.86, 0.0, 0.01, "glass")
		_pane(k, m, "civ_mb_hardsl2", _face(lo, hi, 3), cabin, 0.08, 0.54, 0.24, 0.86, 0.0, 0.01, "glass")
		for s: float in [-1.0, 1.0]:
			# the drip rail: a lip rolled out of the shell's edge just under
			# the roof's turn, from the windscreen header to the back
			_rolled(k, m, "civ_mb_drip", Vector3(s * 0.795, 1.765, 0.7), Vector3(0.025, 0.018, 2.44), fin, shell.darkened(0.08))
			# the door frames the shell's front edge closes on
			k._box(m, Vector3(0.02, 0.62, 0.03), Vector3(s * 0.815, 1.47, 0.3), "plain_dark", TRIM, Vector3(0, 0, -s * 0.07), false)
		# (the shell's joint to the tub, a dark line round its foot)
		_gap(k, m, [Vector3(-0.835, 1.125, -0.5), Vector3(-0.835, 1.125, 1.975), Vector3(0.835, 1.125, 1.975), Vector3(0.835, 1.125, -0.5)], 0.005)
		return
	# The soft top is whatever its owner had made or bought: the black factory
	# hood, an ex-army olive one, a khaki or a sun-bleached sand duck, a shade
	# faded on some (seed 0, scenery's one look, keeps the black). (Chosen by
	# the paint, as the hardtop is, so every parked one of a paint is alike;
	# a wreck keeps the pick its seed made.)
	var tops: Array[Color] = [Color(0.13, 0.13, 0.12), Color(0.27, 0.29, 0.2), Color(0.38, 0.34, 0.25), Color(0.5, 0.46, 0.37)]
	var th := absi(hash(rng_seed * 53 + 7)) if k.wreck or not (paint is Color) else ph >> 5
	var pick := 0 if rng_seed == 0 else th % tops.size()
	# Army-surplus olive and the sand and khaki ducks go on the olive and sand
	# bodies they came off or match; on any other paint the hood is the black
	# the dealer fitted, or on a white or silver car one in three is the
	# dark grey vinyl sold for the pale paints (an olive hood on a white car
	# read as a camo tarp thrown over a civilian one; one in the body's own
	# white read as a featureless lid, its bows' clamps black blocks at the
	# windscreen's corners). A wreck keeps its pick.
	var own_colour := false
	if not k.wreck and paint is Color and rng_seed != 0:
		var c: Color = paint
		if not ((c.g > c.r + 0.03 and c.g > c.b + 0.03) or c.g > c.b + 0.08):
			own_colour = c.v > 0.5 and (th >> 2) % 3 == 0
			pick = 0
	var top: Color = tops[0] if rng_seed == 0 else tops[pick].lerp(Color(0.55, 0.53, 0.48), 0.12 * float((th >> 4) % 3))
	if own_colour:
		top = Color(0.22, 0.22, 0.215)
	# The factory hood and the khaki replacements sold for it are vinyl:
	# smooth, a little glossy, even in tone. The ex-army olive and the
	# bleached sand are cotton duck, matte and mottled by the weather. (A
	# wreck's burns away as the duck always has.)
	var hood := "coated" if pick % 2 == 0 and not k.wreck else "canvas"
	_yloft(k, m, "civ_mb_top", [[-0.83, -0.52, 0.83, -0.52, 0.83, 1.97, -0.83, 1.97], [-0.78, -0.5, 0.78, -0.5, 0.78, 1.9, -0.78, 1.9]], [1.12, 1.82], 0.05, hood, top)
	var inside := Vector3(0, 1.4, 0.7)
	_pane(k, m, "civ_mb_topr", _face(lo, hi, 2), inside, 0.12, 0.88, 0.28, 0.85, 0.0, 0.01, "glass")
	_pane(k, m, "civ_mb_topsr", _face(lo, hi, 1), inside, 0.05, 0.4, 0.22, 0.85, 0.0, 0.01, "glass")
	_pane(k, m, "civ_mb_topsr2", _face(lo, hi, 1), inside, 0.48, 0.92, 0.22, 0.85, 0.0, 0.01, "glass")
	_pane(k, m, "civ_mb_topsl", _face(lo, hi, 3), inside, 0.6, 0.95, 0.22, 0.85, 0.0, 0.01, "glass")
	_pane(k, m, "civ_mb_topsl2", _face(lo, hi, 3), inside, 0.08, 0.52, 0.22, 0.85, 0.0, 0.01, "glass")
	# the door frames the curtains zip into, the bows under the roof
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.02, 0.62, 0.03), Vector3(s * 0.815, 1.47, 0.3), "plain_dark", TRIM, Vector3(0, 0, -s * 0.07), false)
	for z: float in [0.35, 1.15]:
		k._box(m, Vector3(1.5, 0.025, 0.06), Vector3(0, 1.826, z), hood, Color(0.11, 0.11, 0.1) if rng_seed == 0 else top.darkened(0.15), Vector3.ZERO, false)


## The technical's pintle on a bar across the sport bar, with the gun.
static func _mb_gun(k: VehicleModels, team: int, at: bool) -> void:
	var m := k.root
	_rod(k, m, Vector3(-0.72, 1.76, 1.15), Vector3(0.72, 1.76, 1.15), 0.035, "gunmetal_w", null, 8)
	# ammunition stowed in the back corners, clear of the gunner's feet
	for s: float in [-1.0, 1.0]:
		VehicleFittings.ammo_can(k, m, Vector3(s * 0.58, 0.715, 1.84), OD, Vector3(0, PI / 2, 0), Vector3(0.14, 0.19, 0.3))
	k.turret = k._pivot(m, Vector3(0, 1.94, 1.15))
	var t := k.turret
	# the post clamped to the bar; the recoilless rifle's cradle is the
	# broader one, its cheeks reaching up to the gun's saddle
	VehicleMounts.pedestal(k, m, Vector3(0, 1.76, 1.15), Vector3(0, 1.94, 1.15), t, "gunmetal_w", null, 0.0, Vector2(0.045, 0.05), 0, Vector3(0.063, 0.12, 0.12) if at else Vector3(0.04, 0.1, 0.08), 0.035)
	if at:
		var tip := _spg9(k, t, 0.27)
		k.gun_tip = k._tip(t, tip)
		k.mg_tip = k.gun_tip
	else:
		var tip := _lmg(k, t, 0.17)
		k.mg_tip = k._tip(t, tip)
		# the gunner on the tub floor behind the bench, the gun at his chest
		k.gunner_floor = {"on": m, "y": 0.62, "area": Rect2(Vector2(-0.5, 1.3), Vector2(1.0, 0.55))}
	_team_side(k, team, 0.85, 0.82, -0.3)


# --- Truck ------------------------------------------------------------------------

## Truck: an Iveco Daily 4x4 - a tall, narrow forward-control cab perched over
## the front axle behind a short sloping nose, a heavy bumper, big single
## tyres all round. "" a dropside bed with benches for a fighter cell, "box"
## a box body.
static func _truck(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var col := _paint(rng_seed, 37 + v.length(), true)
	var hw := 1.0
	var zf := -1.75
	var zr := 1.65
	var wr := 0.46
	var ar := 0.56
	var dark := Color(0.14, 0.14, 0.14)
	# ladder frame, beam axles with their diffs, fuel tank, battery box (the
	# frame's channel rails and cross members, where one slab read as a
	# grey beam under the bed)
	VehicleRunningGear.frame(k, m, Vector3(0, 0.88, 0.05), 0.45, 5.3, Vector2(0.09, 0.22), [-2.45, -0.95, 0.6, 2.55])
	VehicleWheelArches.tub(k, m, Vector3(0, 1.0, zf), Vector3(1.3, 0.5, 1.05))
	for z: Variant in [zf, zr]:
		k._cyl(m, 0.07, 0.07, 1.5, Vector3(0, wr, z), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
		k._add(m, Res.sphere(0.17, 10), "gunmetal_w", null, Vector3(0.12, wr, z), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
		_rod(k, m, Vector3(-0.42, wr + 0.05, z), Vector3(-0.42, 0.85, z), 0.05, "gunmetal_w", null, 6)
		_rod(k, m, Vector3(0.42, wr + 0.05, z), Vector3(0.42, 0.85, z), 0.05, "gunmetal_w", null, 6)
	VehicleRunningGear.fuel_tank(k, m, Vector3(-0.7, 0.82, -0.35), Vector3(0.42, 0.42, 0.95), -1.0, "steel", Color(0.45, 0.45, 0.44))
	# (the battery box a lidded bin on the right rail, its catches outboard)
	VehicleEquipment.storage(k, m, Vector3(0.72, 0.82, -0.35), Vector3(0.55, 0.32, 0.3), "gunmetal_w", null, Vector3(0, -PI / 2, 0))
	# the exhaust outboard of the right rail, its end open under the bed
	VehicleFittings.exhaust_run(k, m, [Vector3(0.55, 0.62, -0.1), Vector3(0.55, 0.62, 1.3)], 0.05)
	# the cab over the front wheels, the short nose in front of it. The cab is
	# its lower half up to the waist, then a hollow glasshouse: the one-piece
	# windscreen and the door windows open on the seats, dash and wheel inside
	# (VehicleCab's, as the military cabs'), the roof pressed and rolled over
	# its edges, the back wall. (A solid cab behind dark panes read as a
	# painted box from the battle camera, where every truck shows its cab.)
	# The cab is in the fleet's commercial enamel gone flat with work and sun
	# (a showroom clear coat lit the roof in a white blob from above). A wreck
	# keeps the finish it was built in.
	var fin := "car_paint" if k.wreck else "paint"
	_xbody(k, m, "civ_tr_cab_lo", [-2.3, 0.88, -1.1, 0.88, -1.1, 1.8, -2.3, 1.8], -hw, hw, 0.02, [[zf, wr, ar]], fin, col, 8, [], ROLL_BOXY)
	_xbody(k, m, "civ_tr_nose", [-2.8, 0.95, -2.27, 0.95, -2.27, 1.8, -2.68, 1.64, -2.8, 1.3], -0.97, 0.97, 0.05, [[zf, wr, ar]], fin, col, 8, [0.3, 0.1, 0.0, 0.0], ROLL_BOXY)
	var inside := Vector3(0, 2.2, -1.6)
	var ws := [Vector3(-hw, 1.8, -2.3), Vector3(hw, 1.8, -2.3), Vector3(hw, 2.64, -1.92), Vector3(-hw, 2.64, -1.92)]
	VehicleCab.framed_face(k, m, ws, inside, [Rect2(0.05, 0.06, 0.9, 0.86)], fin, col)
	for s: float in [-1.0, 1.0]:
		var side := [Vector3(s * hw, 1.8, -2.3), Vector3(s * hw, 1.8, -1.1), Vector3(s * hw, 2.64, -1.1), Vector3(s * hw, 2.64, -1.92)]
		VehicleCab.framed_face(k, m, side, inside, [Rect2(0.07, 0.07, 0.68, 0.84)], fin, col)
	k._box(m, Vector3(hw * 2.0, 0.84, 0.1), Vector3(0, 2.22, -1.15), fin, col)
	var roof := [-hw, -1.92, hw, -1.92, hw, -1.1, -hw, -1.1]
	_yloft(k, m, "civ_tr_roof", [roof, roof], [2.595, 2.685], 0.035, fin, col, Vector3.ZERO, 0.18)
	# (the furniture scaled into the cab as VehicleCab.upper fits it)
	var fit := Vector3(hw / 1.17, 0.84 / 0.91, (-1.1 + 2.11) / 1.51)
	# (a working truck's seats in black vinyl, wiped down, not a car's cloth)
	VehicleCab.interior(k, Vector3(0, 1.8 - 1.95 * fit.y, -1.1 + 2.91 * fit.z), fit, Color(0.1, 0.1, 0.1), "coated")
	# the cab's back window in its rubber seal
	VehicleGlazing.rectangle(k, m, Vector2(1.4, 0.4), Vector3(0, 2.2, -1.095), Vector3.ZERO, false, null, 0.02)
	for s: float in [-1.0, 1.0]:
		# shut lines, handle, the steps behind the wheel, mirrors on long arms
		VehicleBody.seam(k, m, [Vector3(s * (hw + 0.005), 2.525, -1.2), Vector3(s * (hw + 0.005), 0.975, -1.2)])
		VehicleBody.seam(k, m, [Vector3(s * (hw + 0.005), 1.04, -2.155), Vector3(s * (hw + 0.005), 1.04, -1.205)])
		VehicleDoors.pull(k, m, Vector3(s * (hw + 0.001), 1.72, -1.4), Vector3(s, 0, 0), Vector3.BACK, 0.16, 0.0075, "plain_dark", TRIM)
		for y: float in [0.5, 0.78]:
			VehicleFrames.step(k, m, Vector3(s * 0.86, y, -1.12), Vector2(0.3, 0.2), Vector3.ZERO, "steel", Color(0.4, 0.4, 0.4))
		k._box(m, Vector3(0.04, 0.45, 0.04), Vector3(s * 0.99, 0.66, -1.04), "gunmetal_w")
		_strut(k, m, Vector3(s * 0.98, 2.3, -2.05), Vector3(s * 1.2, 2.25, -2.05), 0.04, 0.04, "plain_dark", TRIM)
		_strut(k, m, Vector3(s * 0.98, 1.9, -2.15), Vector3(s * 1.2, 1.95, -2.05), 0.04, 0.04, "plain_dark", TRIM)
		k._box(m, Vector3(0.06, 0.42, 0.2), Vector3(s * 1.22, 2.1, -2.05), "plain_dark", TRIM)
		# black flares on the front arch, mudflaps
		_flare(k, m, "civ_tr_ff%d" % int(s), zf, wr, ar - 0.01, ar + 0.06, s * hw - 0.03, s * hw + 0.05, 0.3, PI - 0.25, "plain_dark", TRIM, 7)
		VehicleFittings.mudflap(k, m, Vector3(s * 0.86, 0.42, zr + 0.62), Vector2(0.3, 0.4))
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.86, wr, z), wr, 0.32, "paint", Color(0.42, 0.43, 0.42))
		# the rear wheel's mudguard under the bed
		_flare(k, m, "civ_tr_fr%d" % int(s), zr, wr, wr + 0.06, wr + 0.1, s * 0.86 - 0.19, s * 0.86 + 0.19, 0.15, PI - 0.15, "plain_dark", TRIM, 6)
		# headlights in the nose corners (the cluster lens, the main beam
		# inboard in it), indicators, roof markers
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.67, 1.48, -2.75), Vector3(0.4, 0.2, 0.06), -1.0, [Rect2(Vector2(0, 0.01), Vector2(0.34, 0.15)), Rect2(Vector2(s * -0.07, 0.01), Vector2(0.1, 0.1))], Rect2(), "", Vector3.ZERO, "box", Vector3(0.34, s * 0.12, 0))
		_lamp(k, m, Vector3(0.06, 0.06, 0.1), Vector3(s * 0.94, 1.46, -2.62), AMBER, Vector3(0, s * 0.5, 0))
		_lamp(k, m, Vector3(0.12, 0.06, 0.08), Vector3(s * 0.55, 2.7, -1.95), AMBER)
	_lamp(k, m, Vector3(0.12, 0.06, 0.08), Vector3(0, 2.7, -1.95), AMBER)
	# grille between the lamps, 3 cm proud of the leaning nose; the 4x4's
	# steel bumper with a winch, the tow hooks painted red under it, plate
	var slope := 0.12 / 0.34
	var lean := Vector3(-slope, PI, 0)
	VehicleFittings.grille(k, m, Vector3(0, 1.47, -2.8 + 0.17 * slope) + Basis.from_euler(lean).z * 0.03, Vector2(0.7, 0.3), lean, "plain", dark, 4)
	VehicleMounts.bumper(k, m, Vector3(2.04, 0.3, 0.18), Vector3(0, 1.08, -2.86), "steel", Color(0.3, 0.3, 0.3))
	VehicleEquipment.winch(k, m, Vector3(0, 0.84, -2.82), Vector3(0.6, 0.24, 0.2))
	for s: float in [-1.0, 1.0]:
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.7, 0.88, -2.95), -1.0, Vector3(0.08, 0.1, 0.12), 0.04, "paint", Color(0.5, 0.1, 0.07))
		VehicleFittings.headlamp(k, m, Vector3(s * 0.75, 1.1, -2.96) + Vector3(0, 0, -0.015), 0.05)
	_plate(k, m, Vector3(0, 1.1, -2.96), false)
	# the radio whip on the cab roof's left back corner
	VehicleFittings.antenna(k, m, Vector3(-0.9, 2.667, -1.4), 0.0, Vector3(-0.05, 0.733, 0.1), 0.007, "gunmetal_w", null, "whip")
	if v == "box":
		_truck_box(k, team)
	else:
		_truck_bed(k, team)


## The dropside bed: an aluminium-sided deck of hardwood on its runners, a
## headboard with a cab guard, dropsides on three stake posts a side and the
## tailgate; benches down both sides for the fighters.
static func _truck_bed(k: VehicleModels, team: int) -> void:
	var m := k.root
	var al := Color(0.62, 0.63, 0.62)
	VehicleCargo.flatbed(k, m, -1.0, 2.8, 2.1, 1.25, "paint", al, 0.42, 3, 0.5, 0.76, 0.1, "wood_dark", null, Vector3(0.4, 0.14, 0.15), 0.05)
	for s: float in [-1.0, 1.0]:
		# a bench facing inboard along each side on its folding legs, hinged to
		# the dropside, its back board high on the side above it
		VehicleCab.bench(k, m, Vector3(s * 0.8, 1.6, 0.95), Vector3(0.32, 0.05, 3.3), Vector3(-s, 0, 0), Vector3(0.145, 0.14, 0.04), "wood", null, 0.325, true)
	_truck_rear(k, 2.82)
	k._team_mark(m, team, Vector3(1.06, 1.46, 0.9), Vector3(0.02, 0.24, 0.6))
	k._team_mark(m, team, Vector3(-1.06, 1.46, 0.9), Vector3(0.02, 0.24, 0.6))


## The box body: a plain van box on the chassis, ribbed, its rails and
## clearance markers, barn doors at the back; side marker lamps low down.
static func _truck_box(k: VehicleModels, team: int) -> void:
	var m := k.root
	var bc := Color(0.74, 0.73, 0.69)
	k._box(m, Vector3(0.95, 0.14, 3.8), Vector3(0, 1.08, 0.9), "gunmetal_w")
	VehicleCargo.shelter(k, m, -0.98, 2.82, 2.1, 1.16, 2.8, "paint", bc, Rect2(), 2, -1, 0.04)
	for s: float in [-1.0, 1.0]:
		for z: float in [0.4, 1.9]:
			VehicleFittings.marker(k, m, Vector3(s * 1.07, 1.3, z), Vector3(0.03, 0.05, 0.08), s, AMBER)
		# the red clearance lamps high on the back corners
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.95, 2.74, 2.825), Vector2(0.06, 0.06), TAIL)
	# the wind deflector over the cab
	k._box(m, Vector3(1.9, 0.12, 0.3), Vector3(0, 2.74, -1.2), "plain_dark", TRIM, Vector3(-0.3, 0, 0))
	_truck_rear(k, 2.84)
	k._team_mark(m, team, Vector3(1.072, 2.0, 0.4), Vector3(0.02, 0.3, 0.7))
	k._team_mark(m, team, Vector3(-1.072, 2.0, 0.4), Vector3(0.02, 0.3, 0.7))


## Tail lights, plate and the underrun bar at the back of the truck. Each
## cluster's housing carries, outboard to inboard, the red tail lens, the
## amber indicator and the clear reversing lamp.
static func _truck_rear(k: VehicleModels, z: float) -> void:
	var m := k.root
	k._box(m, Vector3(1.9, 0.12, 0.1), Vector3(0, 0.98, z - 0.05), "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.36, 0.14, 0.06), Vector3(s * 0.75, 0.98, z + 0.0), "plain_dark", TRIM)
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.84, 0.98, z + 0.035), Vector2(0.14, 0.1), TAIL)
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.7, 0.98, z + 0.035), Vector2(0.08, 0.1), AMBER)
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.61, 0.98, z + 0.035), Vector2(0.06, 0.1), HEAD)
		k._box(m, Vector3(0.06, 0.4, 0.06), Vector3(s * 0.7, 0.68, z - 0.2), "gunmetal_w")
	VehicleMounts.bumper(k, m, Vector3(1.8, 0.1, 0.08), Vector3(0, 0.5, z - 0.18), "steel", Color(0.4, 0.4, 0.4))
	_plate(k, m, Vector3(0, 0.8, z - 0.1), true)
	k._box(m, Vector3(0.15, 0.1, 0.18), Vector3(0, 0.78, z - 0.2), "gunmetal_w")


# --- Van --------------------------------------------------------------------------

## Van: a Mercedes-Benz Sprinter (NCV3) with the high roof - the short
## sloping bonnet with its three-slat grille and big swept headlights, a
## steep windscreen, the high roof rising behind it, a sliding side door and
## rear barn doors. "transport" a minibus with windows all round; "ambulance"
## white with red bands, crosses and a light bar; "services" a utility van in
## safety orange with a ladder on the roof rack.
static func _van(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var amb := v == "ambulance"
	var srv := v == "services"
	var col := Color(0.8, 0.79, 0.76) if amb else (Color(0.72, 0.44, 0.15) if srv else _paint(rng_seed, 41, false))
	var hw := 0.99
	var zf := -1.98
	var zr := 1.69
	var wr := 0.35
	var ar := 0.43
	k._box(m, Vector3(1.1, 0.2, 5.3), Vector3(0, 0.42, 0.0), "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.55, z), Vector3(1.3, 0.42, 0.85))
	k._cyl(m, 0.06, 0.06, 1.4, Vector3(0, wr, zr), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	k._add(m, Res.sphere(0.14, 10), "gunmetal_w", null, Vector3(0.0, wr, zr), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	# the exhaust under the floor, its end open behind the rear axle
	VehicleFittings.exhaust_run(k, m, [Vector3(-0.5, 0.3, 0.9), Vector3(-0.5, 0.3, 2.9)], 0.035)
	# the bonnet, and the body with the windscreen and the high roof
	_xbody(k, m, "civ_van_nose", [-2.92, 0.36, -2.05, 0.36, -2.05, 1.28, -2.62, 1.11, -2.86, 0.97, -2.96, 0.7], -hw, hw, 0.05, [[zf, wr, ar]], "car_paint", col, 8, [0.5, 0.17, 0.0, 0.0], ROLL)
	var inside := Vector3(0, 1.4, 0.0)
	var ws := [Vector3(-hw, 1.29, -2.08), Vector3(hw, 1.29, -2.08), Vector3(hw, 2.15, -1.42), Vector3(-hw, 2.15, -1.42)]
	var wins := [[-1.95, -1.3]]
	if k.wreck:
		# (a wreck keeps its solid body behind dark panes)
		_xbody(k, m, "civ_van_body", [-2.1, 0.36, 2.95, 0.36, 2.95, 2.5, 2.88, 2.6, -0.6, 2.6, -1.0, 2.56, -1.42, 2.15, -2.08, 1.29, -2.1, 1.25],
			-hw, hw, 0.07, [[zf, wr, ar], [zr, wr, ar]], "car_paint", col, 8, [0.0, 0.0, 0.1, 0.04], ROLL)
		_pane(k, m, "civ_van_ws", ws, inside, 0.05, 0.95, 0.05, 0.94, 0.0, 0.012, "glass")
	else:
		_van_cab(k, col, ws, zf, zr, wr, ar)
		wins = []
	# windows: the cab doors always; the rest on the minibus, rear doors on all.
	# Behind the cab a van's glass is factory privacy glass, near black, so
	# what shows on it is the sky's reflection, not a blue tile (a wreck's
	# stay as they were).
	var privacy: Variant = (null as Variant) if k.wreck else Color(0.045, 0.05, 0.055)
	if v == "transport":
		wins.append_array([[-1.05, 0.3], [0.5, 1.45], [1.65, 2.75]])
	for s: float in [-1.0, 1.0]:
		for w: Variant in wins:
			var za: float = w[0]
			var zb: float = w[1]
			var zt := za + (0.5 if za < -1.5 else 0.0)
			if s < 0.0 and za > -1.1 and za < 0.0:
				za = -1.15
			var c := [Vector3(s * hw, 1.38, za), Vector3(s * hw, 1.38, zb), Vector3(s * hw, 2.02, zb), Vector3(s * hw, 2.02, zt)]
			_pane(k, m, "civ_van_w%d_%d" % [int(s), int(za * 10)], c, inside, 0.0, 1.0, 0.0, 1.0, 0.0, 0.012, "glass", privacy if za > -1.5 else null)
		# shut lines: cab door, and on the right the sliding door with its rail
		VehicleBody.seam(k, m, [Vector3(s * (hw + 0.004), 2.05, -1.2), Vector3(s * (hw + 0.004), 0.35, -1.2)])
		VehicleDoors.pull(k, m, Vector3(s * (hw + 0.001), 1.22, -1.36), Vector3(s, 0, 0), Vector3.BACK, 0.16, 0.0075, "plain_dark", TRIM)
		_mirror(k, m, s, Vector3(s * 0.96, 1.45, -1.95), 0.12, Vector3(0.08, 0.32, 0.18), "plain_dark", TRIM)
		# a black rubbing strip, the flares' lips, the tall tail lights
		k._box(m, Vector3(0.02, 0.12, 4.8), Vector3(s * (hw + 0.006), 0.5, 0.05), "plain_dark", TRIM)
		for z: Variant in [zf, zr]:
			_flare(k, m, "civ_van_fl%d%d" % [int(s), int(z)], z, wr, ar - 0.01, ar + 0.035, s * hw - 0.03, s * hw + 0.02, 0.4, PI - 0.4, "plain_dark", TRIM, 6)
			k._wheel(m, Vector3(s * 0.85, wr, z), wr, 0.235, "steel", Color(0.5, 0.51, 0.5))
		_lamp(k, m, Vector3(0.1, 0.5, 0.05), Vector3(s * (hw - 0.06), 0.82, 2.955), TAIL)
		_lamp(k, m, Vector3(0.1, 0.1, 0.05), Vector3(s * (hw - 0.06), 0.62, 2.96), AMBER)
		# rear doors: windows, hinges
		if not amb:
			VehicleGlazing.rectangle(k, m, Vector2(0.74, 0.62), Vector3(s * 0.44, 1.88, 2.952), Vector3.ZERO, false, privacy, 0.012)
		# (the left leaf's hinges are the mirror image of the right's)
		for y: float in [0.7, 2.2]:
			VehicleDoors.hinge(k, m, Vector3(s * 0.93, y, 2.95), Vector3.BACK, Vector3.UP, 0.02, "gunmetal_w", null, s < 0.0)
	for z: float in [-1.12, 0.38]:
		VehicleBody.seam(k, m, [Vector3(hw + 0.004, 2.095, z), Vector3(hw + 0.004, 0.345, z)])
	# (the rail run back from the door along the window line, 1 cm proud)
	VehicleDoors.slide_rail(k, m, VehicleSurface.plane(Vector3(hw, 1.355, 2.9), Vector3(0, 0, -2.5), Vector3(0, 0.03, 0)), 2.5, 0.01, 0.002, "plain_dark")
	VehicleDoors.pull(k, m, Vector3(hw + 0.001, 1.25, 0.25), Vector3.RIGHT, Vector3.BACK, 0.16, 0.0075, "plain_dark", TRIM)
	# the barn doors' meeting line and the handle on the right-hand leaf
	VehicleBody.seam(k, m, [Vector3(0, 2.45, 2.952), Vector3(0, 0.45, 2.952)])
	VehicleDoors.pull(k, m, Vector3(0.1, 1.28, 2.951), Vector3.BACK, Vector3.RIGHT, 0.14, 0.007, "plain_dark", TRIM)
	_lamp(k, m, Vector3(0.3, 0.05, 0.04), Vector3(0, 2.56, 2.94), TAIL)
	# rear bumper with its step, plate
	VehicleMounts.bumper(k, m, Vector3(1.96, 0.2, 0.16), Vector3(0, 0.46, 2.98), "plain_dark", TRIM, Vector3.ZERO, true)
	VehicleFrames.step(k, m, Vector3(0, 0.57, 3.0), Vector2(0.8, 0.2), Vector3.ZERO, "plain", Color(0.18, 0.18, 0.18))
	_plate(k, m, Vector3(0, 0.75, 2.96), true)
	# the face: the three-slat grille 3 cm proud of the leaning nose, the star
	# on its slats, big swept headlights, the bumper
	var slope := (2.86 - 2.96) / (0.97 - 0.7)
	var lean := Vector3(slope, PI, 0)
	var out := Basis.from_euler(lean).z
	var gc := Vector3(0, 0.83, -2.96 - 0.13 * slope) + out * 0.03
	VehicleFittings.grille(k, m, gc, Vector2(0.66, 0.24), lean, "steel", Color(0.48, 0.49, 0.49), 3)
	k._cyl(m, 0.06, 0.06, 0.03, gc + out * 0.035, Vector3(PI / 2 - slope, 0, 0), "steel", Color(0.6, 0.6, 0.6), 12, false)
	for s: float in [-1.0, 1.0]:
		# the big headlight: across the front corner and back along the wing
		var up := Vector3(0, 1, 0.37).normalized()
		_slab(k, m, Vector3(s * 0.42, 0.9, -2.9), Vector3(s * 0.8, 0.92, -2.885), 0.21, 0.05, "gunmetal_w", null, up)
		_slab(k, m, Vector3(s * 0.79, 0.92, -2.88), Vector3(s * 0.95, 0.98, -2.64), 0.21, 0.05, "gunmetal_w", null, up)
		_slab(k, m, Vector3(s * 0.44, 0.9, -2.915), Vector3(s * 0.79, 0.92, -2.9), 0.17, 0.03, "signal_lens", LENS, up)
		_slab(k, m, Vector3(s * 0.81, 0.925, -2.89), Vector3(s * 0.96, 0.98, -2.66), 0.17, 0.03, "signal_lens", LENS, up)
		_slab(k, m, Vector3(s * 0.5, 0.91, -2.925), Vector3(s * 0.6, 0.91, -2.92), 0.09, 0.03, "signal_lens", HEAD, up)
		_slab(k, m, Vector3(s * 0.64, 0.92, -2.92), Vector3(s * 0.74, 0.92, -2.915), 0.09, 0.03, "signal_lens", HEAD, up)
		_slab(k, m, Vector3(s * 0.88, 0.96, -2.8), Vector3(s * 0.95, 0.98, -2.68), 0.06, 0.035, "signal_lens", AMBER, up)
		VehicleFittings.headlamp(k, m, Vector3(s * 0.7, 0.5, -3.0) + Vector3(0, 0, -0.015), 0.045)
	# the moulded bumper, the slatted intake low in its face (the bumper's black
	# face behind the slats), the plate; wipers parked under the windscreen
	VehicleMounts.bumper(k, m, Vector3(1.98, 0.34, 0.18), Vector3(0, 0.53, -2.92), "plain_dark", TRIM, Vector3.ZERO, true)
	VehicleFittings.grille(k, m, Vector3(0, 0.47, -3.025), Vector2(0.9, 0.12), Vector3(0, PI, 0), "gunmetal_w", null, 3)
	_plate(k, m, Vector3(0, 0.62, -3.015), false)
	for x: float in [-0.3, 0.25]:
		VehicleFittings.parked_wiper(k, m, Vector3(x, 1.33, -2.07), 0.6, Vector3(-0.9, 0, 0.1))
	# the short bonnet's shut line, wing to wing over the headlights
	_bonnet_line(k, m, [-2.92, 0.36, -2.05, 0.36, -2.05, 1.28, -2.62, 1.11, -2.86, 0.97, -2.96, 0.7], 0.8, -2.13, -2.66)
	# the high roof's two raised ribs, pressed along it to stiffen the long
	# panel (as a slab it was the biggest dead-flat face the battle camera
	# saw on a van); the ambulance's conversion roof is smooth under its cross.
	# (Low and broad, 1 cm proud, a shade darker in their shallow shadow: a
	# taller rolled rib flashed a white line down the roof from above.)
	if not amb and not k.wreck:
		for x: float in [-0.52, 0.52]:
			_rolled(k, m, "civ_van_rib2", Vector3(x, 2.603, 1.1), Vector3(0.09, 0.012, 3.2), "car_paint", col.darkened(0.08))
	match v:
		"ambulance":
			_van_ambulance(k)
		"services":
			_van_services(k)
		_:
			# the minibus's roof: the saloon's air-conditioning pod and an
			# escape hatch, the only things on the long white roof
			# (both moulded, their tops rolled over and crowned)
			_rolled(k, m, "civ_van_ac", Vector3(0, 2.65, 1.55), Vector3(0.8, 0.1, 0.62), "plain", Color(0.72, 0.72, 0.7))
			VehicleFittings.grille(k, m, Vector3(0, 2.7 + 0.03, 1.55), Vector2(0.56, 0.36), Vector3(-PI / 2, 0, 0), "plain", Color(0.3, 0.3, 0.3), 6)
			_rolled(k, m, "civ_van_hatch", Vector3(0, 2.62, 0.2), Vector3(0.5, 0.04, 0.5), "plain", Color(0.62, 0.63, 0.62))
			_gap(k, m, [Vector3(-0.22, 2.643, -0.02), Vector3(0.22, 2.643, -0.02), Vector3(0.22, 2.643, 0.42), Vector3(-0.22, 2.643, 0.42), Vector3(-0.22, 2.643, -0.02)], 0.004)
			k._team_mark(m, team, Vector3(hw + 0.01, 1.0, 1.2), Vector3(0.02, 0.2, 0.5))
			k._team_mark(m, team, Vector3(-hw - 0.01, 1.0, 1.2), Vector3(0.02, 0.2, 0.5))


## The van's cab as a cab: its lower half up to the waist, then a hollow
## glasshouse whose steep windscreen and door windows open on the seats, dash
## and wheel inside (VehicleCab's, fitted as the FIA truck's are), the sloped
## front of the high roof over it. Behind the seats the bulkhead shuts off
## the body, its face lined in dark grey, and the body runs on from there.
## (A solid cab behind dark panes read as a box with stickers on a street
## where every other cab shows the people in it.) `ws` is the windscreen's
## face, its corners as _pane takes them.
static func _van_cab(k: VehicleModels, col: Color, ws: Array, zf: float, zr: float, wr: float, ar: float) -> void:
	var m := k.root
	var hw := 0.99
	var zb := -1.15
	var waist := 1.38
	# (where the windscreen's line crosses the waist)
	var zw := -2.08 + (waist - 1.29) / (2.15 - 1.29) * 0.66
	_xbody(k, m, "civ_van_cab_lo", [-2.1, 0.36, zb, 0.36, zb, waist, zw + 0.06, waist, -2.08, 1.29, -2.1, 1.25], -hw, hw, 0.07, [[zf, wr, ar]], "car_paint", col, 8, [], ROLL)
	# (a high roof is a long, near-flat pressing stiffened by its ribs, not a
	# domed lid: crowned as a car's, its whole length gathered the sun into
	# one blown-white blob from above)
	_xbody(k, m, "civ_van_rear", [zb, 0.36, 2.95, 0.36, 2.95, 2.5, 2.88, 2.6, -0.6, 2.6, -1.0, 2.56, zb, 2.414], -hw, hw, 0.07, [[zr, wr, ar]], "car_paint", col, 8, [0.0, 0.0, 0.1, 0.04], ROLL, 0.08)
	var inside := Vector3(0, 1.8, -1.5)
	var faces := [[ws, inside, [Rect2(0.04, 0.06, 0.92, 0.88)]],
		[[Vector3(-hw, 2.15, -1.42), Vector3(hw, 2.15, -1.42), Vector3(hw, 2.414, zb), Vector3(-hw, 2.414, zb)], inside, []]]
	for s: float in [-1.0, 1.0]:
		faces.append([[Vector3(s * hw, waist, zw), Vector3(s * hw, waist, zb), Vector3(s * hw, 2.414, zb), Vector3(s * hw, 2.15, -1.42)], inside, [Rect2(0.08, 0.06, 0.7, 0.58)]])
	_clear_cab(k, m, faces, "car_paint", col)
	# the cab floor's dark mat and the bulkhead's lining, seen through the glass
	k._box(m, Vector3(hw * 2.0 - 0.12, 0.012, 0.76), Vector3(0, waist + 0.007, -1.56), "plain_dark", Color(0.07, 0.07, 0.07))
	k._box(m, Vector3(hw * 2.0 - 0.12, 0.98, 0.012), Vector3(0, waist + 0.5, zb - 0.008), "plain_dark", Color(0.17, 0.17, 0.18))
	# (the furniture fitted between the dash under the windscreen's foot and
	# the bulkhead; a van's seats in dark grey cloth)
	var fit := Vector3(hw / 1.17, 0.85, 0.62)
	# (mid grey, so through the windscreen they read as seats, not as a
	# black block)
	VehicleCab.interior(k, Vector3(0, waist - 1.95 * fit.y, 0.82), fit, Color(0.24, 0.24, 0.25), "fabric")


## Red bands and crosses, a light bar over the cab and beacons at the back.
static func _van_ambulance(k: VehicleModels) -> void:
	var m := k.root
	var red := Color(0.62, 0.1, 0.08)
	var hw := 0.99
	# The crosses are painted straight on the white body (the rear one on a
	# white panel across the doors' windows), and stay on a wreck.
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.012, 0.18, 4.95), Vector3(s * (hw + 0.004), 1.06, 0.42), "paint", red, Vector3.ZERO, false)
		VehicleMarkings.cross(k, m, Vector3(s * (hw + 0.004), 1.78, 1.05), Vector2(0.42, 0.42), Vector3(0, s * PI / 2, 0), null, red, 1.0, 0.31, 0.012, "paint", false, false)
		# a red beacon on each back corner of the roof
		VehicleFittings.light_bar(k, m, Vector3(s * 0.85, 2.6, 2.82), Vector3.ZERO, [red], "beacon", Vector3(0.07, 0.1, 0.065))
		if k.wreck:
			k._box(m, Vector3(0.74, 0.62, 0.012), Vector3(s * 0.44, 1.88, 2.952), "glass", null, Vector3.ZERO, false)
		else:
			# The treatment room's rear windows are lined: a pale grey blind
			# drawn behind the glass for the patient's privacy, so each reads
			# as glass over cloth in its rubber seal (a bare dark pane read as
			# a navy tile painted on the doors). (Its seal stays under the
			# panel the rear cross is painted on across the two windows.)
			# The glass is dark, the room unlit behind it, and the blind is
			# drawn down over its upper two thirds: a paler band under the
			# same glass, the dark strip below it the room seen past its hem
			# (one grey all over read as a matt panel painted on the doors).
			VehicleGlazing.rectangle(k, m, Vector2(0.74, 0.62), Vector3(s * 0.44, 1.88, 2.946), Vector3.ZERO, false, Color(0.12, 0.125, 0.13), 0.012)
			k._box(m, Vector3(0.71, 0.4, 0.002), Vector3(s * 0.44, 1.977, 2.9525), "glass", Color(0.25, 0.255, 0.25), Vector3.ZERO, false)
	VehicleMarkings.cross(k, m, Vector3(0, 1.75, 2.958), Vector2(0.62, 0.42), Vector3.ZERO, Color(0.85, 0.84, 0.8), red, 0.857, 0.238, 0.012, "paint", false, false)
	k._box(m, Vector3(1.94, 0.15, 0.03), Vector3(0, 0.83, -2.98), "paint", red, Vector3(0.35, 0, 0), false)
	# the big cross on the roof
	VehicleMarkings.cross(k, m, Vector3(0, 2.605, 1.0), Vector2(1.0, 1.0), Vector3(-PI / 2, 0, 0), null, red, 1.0, 0.3, 0.012, "paint", false, false)
	# light bar: red lenses either side of white
	VehicleFittings.light_bar(k, m, Vector3(0, 2.66, -0.75), Vector3(1.5, 0.1, 0.28), [red, red, Color(0.9, 0.9, 0.86), red, red], "emergency", Vector3(0.26, 0.09, 0.24), -1.0, "plain", Color(0.22, 0.22, 0.22))


## Safety orange with a white band, a ladder on the roof rack, a beacon,
## chevrons on the rear doors.
static func _van_services(k: VehicleModels) -> void:
	var m := k.root
	var hw := 0.99
	var al := Color(0.55, 0.56, 0.55)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.012, 0.12, 4.95), Vector3(s * (hw + 0.004), 1.08, 0.42), "paint", Color(0.82, 0.82, 0.78), Vector3.ZERO, false)
	# the roof rack: rails on four feet a side, five cross bars clamped on them
	VehicleCargo.roof_rack(k, m, Vector3(0, 2.59, 1.0), Vector3(1.56, 0.155, 3.5), 4, 5, "paint", al)
	# the ladder
	for x: float in [-0.2, 0.2]:
		k._box(m, Vector3(0.05, 0.06, 3.2), Vector3(x, 2.81, 1.05), "steel", Color(0.7, 0.7, 0.68))
	for i in 10:
		k._box(m, Vector3(0.4, 0.025, 0.03), Vector3(0, 2.81, -0.4 + i * 0.32), "steel", Color(0.7, 0.7, 0.68), Vector3.ZERO, false)
	# amber beacon on its bar over the cab
	VehicleFittings.light_bar(k, m, Vector3(0, 2.63, -0.8), Vector3(0.6, 0.06, 0.2), [AMBER], "beacon", Vector3(0.09, 0.12, 0.08), -1.0, "plain_dark", TRIM)
	# red and white chevrons on the lower rear doors
	for i in 6:
		var x := -0.75 + i * 0.3
		var cc := Color(0.62, 0.1, 0.08) if i % 2 == 0 else Color(0.85, 0.85, 0.8)
		k._box(m, Vector3(0.16, 0.6, 0.012), Vector3(x, 1.0, 2.956), "paint", cc, Vector3(0, 0, 0.7 if x < 0.0 else -0.7), false)


# --- Quadbike ---------------------------------------------------------------------

## Quadbike: a Yamaha Grizzly 450 ATV - balloon tyres, the moulded front and
## rear fender bodies with tubular racks on top, a saddle, handlebars with
## the headlight pod, floorboards, a brush guard and the exhaust out back.
static func _quad(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	var pal := [Color(0.24, 0.32, 0.2), Color(0.45, 0.12, 0.1), Color(0.15, 0.22, 0.36), Color(0.5, 0.45, 0.33), Color(0.13, 0.13, 0.13)]
	var col: Color = pal[absi(hash(rng_seed * 31 + 5)) % pal.size()]
	var dark := Color(0.12, 0.12, 0.12)
	var zf := -0.6
	var zr := 0.62
	# frame, engine, swingarm
	for s: float in [-1.0, 1.0]:
		_bent(k, m, [Vector3(s * 0.15, 0.32, -0.85), Vector3(s * 0.15, 0.28, -0.3), Vector3(s * 0.15, 0.28, 0.6), Vector3(s * 0.15, 0.45, 0.85)], 0.025, "gunmetal_w", null, 6)
		# double wishbones, the knuckle between them and a red coil-over to
		# each front wheel
		VehicleRunningGear.wishbone(k, m, Vector3(s * 0.15, 0.3, zf - 0.08), Vector3(s * 0.38, 0.27, zf), Vector3(s * 0.15, 0.42, zf + 0.06), Vector3(s * 0.36, 0.36, zf),
			Vector2(0.06, 0.036), Vector2(0.06, 0.036), Vector3(s * 0.15, 0.62, zf + 0.12), Vector3(s * 0.33, 0.32, zf + 0.02), 0.025, true, "gunmetal_w", null, Color(0.55, 0.12, 0.08))
		_rod(k, m, Vector3(s * 0.15, 0.32, 0.05), Vector3(s * 0.2, 0.3, zr), 0.03, "gunmetal_w", null, 6)
	k._box(m, Vector3(0.3, 0.28, 0.5), Vector3(0, 0.42, 0.02), "gunmetal_w")
	k._box(m, Vector3(0.22, 0.2, 0.22), Vector3(0, 0.6, -0.12), "metal_dark", null, Vector3(-0.4, 0, 0))
	k._cyl(m, 0.06, 0.06, 1.2, Vector3(0, 0.3, zr), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	k._add(m, Res.sphere(0.1, 10), "gunmetal_w", null, Vector3(0.0, 0.3, zr))
	# the front body over the wheels, the console and tank, the rear body. An
	# ATV's bodywork is moulded polypropylene coloured right through, grained
	# and satin, not a car's clear-coated steel (in car paint it read as a
	# glossy toy); the seat is black vinyl and the floorboards black plastic.
	# (a wreck keeps the finishes it was built in)
	var body := "car_paint" if k.wreck else "plain_dark"
	var vinyl := "plain" if k.wreck else "plain_dark"
	if k.wreck:
		_xbody(k, m, "civ_quad_front", [-0.98, 0.56, -0.24, 0.56, -0.2, 0.7, -0.34, 0.84, -0.9, 0.85, -1.0, 0.72], -0.57, 0.57, 0.04, [[zf, 0.29, 0.35]], body, col, 7, [0.22, 0.08, 0.0, 0.0], ROLL)
		_xbody(k, m, "civ_quad_rear", [0.24, 0.56, 0.98, 0.56, 1.0, 0.7, 0.92, 0.84, 0.3, 0.85, 0.2, 0.7], -0.58, 0.58, 0.04, [[zr, 0.3, 0.36]], body, col, 7, [0.0, 0.0, 0.2, 0.07], ROLL)
	else:
		# The flat-topped middle of each body carries its rack; outboard of
		# it the fenders are moulded wings that rise over each wheel in a
		# crowned hump and fall away fore and aft, as an ATV's do (one slab
		# with the arch cut out of it read as a box on truck wheels).
		_xbody(k, m, "civ_quad_front_mid", [-0.98, 0.56, -0.24, 0.56, -0.2, 0.7, -0.34, 0.84, -0.9, 0.85, -1.0, 0.72], -0.33, 0.33, 0.04, [], body, col, 7, [0.22, 0.04, 0.0, 0.0], ROLL)
		_xbody(k, m, "civ_quad_rear_mid", [0.24, 0.56, 0.98, 0.56, 1.0, 0.7, 0.92, 0.84, 0.3, 0.85, 0.2, 0.7], -0.33, 0.33, 0.04, [], body, col, 7, [0.0, 0.0, 0.2, 0.04], ROLL)
		for s: float in [-1.0, 1.0]:
			var x0 := 0.3 if s > 0.0 else -0.58
			# (each wing's edges roll over 6 cm into its sides, as a moulded
			# fender's do, where a 3.5 cm turn left a slab with a cut chamfer)
			_xbody(k, m, "civ_quad_ffw%d" % int(s), [-1.0, 0.56, -0.2, 0.56, -0.2, 0.66, -0.29, 0.78, -0.43, 0.855, -0.6, 0.88, -0.77, 0.86, -0.91, 0.79, -1.0, 0.67],
				x0, x0 + 0.28, 0.06, [[zf, 0.29, 0.35]], body, col, 7, [], ROLL)
			_xbody(k, m, "civ_quad_rfw%d" % int(s), [0.2, 0.56, 1.0, 0.56, 1.0, 0.67, 0.92, 0.79, 0.79, 0.865, 0.62, 0.895, 0.45, 0.87, 0.31, 0.8, 0.22, 0.68],
				x0, x0 + 0.28, 0.06, [[zr, 0.3, 0.36]], body, col, 7, [], ROLL)
			# The fender's mouth is moulded with a lip, a rim standing 1.5 cm
			# proud of its outer face and turned under round the tyre, that
			# stiffens the thin shell and throws the mud off: from the side it
			# draws the arch as a rolled edge, not a hole cut in a block.
			# (one moulded band per arch, no separate liner: the lip is the
			# shell's own plastic, turned)
			var xa := minf(s * 0.545, s * 0.595)
			var xb := maxf(s * 0.545, s * 0.595)
			k._add(m, VehicleWheelArches._arc_band(zf, 0.29, 0.35, 0.39, 0.86, PI - 0.86, 6, xa, xb, 0.008), body, col.darkened(0.08), Vector3.ZERO)
			k._add(m, VehicleWheelArches._arc_band(zr, 0.3, 0.36, 0.4, 0.79, PI - 0.79, 6, xa, xb, 0.008), body, col.darkened(0.08), Vector3.ZERO)
	k._add(m, VehicleModels.loft("civ_quad_tank", [-0.22, -0.4, 0.22, -0.4, 0.2, 0.05, -0.2, 0.05], [-0.15, -0.3, 0.15, -0.3, 0.14, 0.0, -0.14, 0.0], 0.62, 0.92, 0.03), body, col, Vector3.ZERO)
	if k.wreck:
		k._add(m, VehicleModels.loft("civ_quad_seat", [-0.19, -0.04, 0.19, -0.04, 0.19, 0.62, -0.19, 0.62], [-0.16, 0.0, 0.16, 0.0, 0.16, 0.58, -0.16, 0.58], 0.8, 0.95, 0.035), vinyl, dark, Vector3.ZERO)
	else:
		# An ATV's saddle is a foam pad moulded to the rider: narrow at the
		# front, where the knees grip the tank, broadening over the rear
		# fender, its top crowned and rolled into its sides (a flat-topped box
		# of a seat read as a black brick from above).
		_yloft(k, m, "civ_quad_saddle", [[-0.11, -0.07, 0.11, -0.07, 0.19, 0.17, 0.19, 0.62, -0.19, 0.62, -0.19, 0.17],
			[-0.085, -0.04, 0.085, -0.04, 0.165, 0.19, 0.165, 0.59, -0.165, 0.59, -0.165, 0.19]], [0.8, 0.96], 0.05, vinyl, dark.darkened(0.3), Vector3.ZERO, 0.45)
	# floorboards with their raised lips
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.34, 0.04, 0.5), Vector3(s * 0.38, 0.4, 0.0), vinyl, dark)
		k._box(m, Vector3(0.04, 0.08, 0.5), Vector3(s * 0.56, 0.44, 0.0), vinyl, dark)
		k._box(m, Vector3(0.26, 0.2, 0.04), Vector3(s * 0.38, 0.5, -0.24), vinyl, dark, Vector3(-0.3, 0, 0))
		k._box(m, Vector3(0.26, 0.2, 0.04), Vector3(s * 0.38, 0.5, 0.24), vinyl, dark, Vector3(0.3, 0, 0))
		# (an ATV runs on knobbly low-pressure tyres, deep lugs across their
		# crowns, not a road car's fine tread)
		var tread := "road" if k.wreck else "offroad"
		if k.wreck:
			VehicleWheels.pneumatic(k, m, Vector3(s * 0.47, 0.29, zf), 0.29, 0.2, "steel", Color(0.45, 0.46, 0.45), tread)
			VehicleWheels.pneumatic(k, m, Vector3(s * 0.455, 0.3, zr), 0.3, 0.25, "steel", Color(0.45, 0.46, 0.45), tread)
		else:
			# (an ATV's own rim: see VehicleWheels._atv_wheel)
			VehicleWheels.pneumatic(k, m, Vector3(s * 0.47, 0.29, zf), 0.29, 0.2, "steel", Color(0.45, 0.46, 0.45), "atv")
			VehicleWheels.pneumatic(k, m, Vector3(s * 0.455, 0.3, zr), 0.3, 0.25, "steel", Color(0.45, 0.46, 0.45), "atv")
	# tubular racks front and back (powder-coated steel tube: matte, worn
	# bright where loads are strapped down)
	var tube := "plain" if k.wreck else "paint"
	for r: Variant in [[-0.95, -0.42], [0.42, 0.96]]:
		var z0: float = r[0]
		var z1: float = r[1]
		var y := 0.9
		for x: float in [-0.44, 0.44]:
			_rod(k, m, Vector3(x, y, z0), Vector3(x, y, z1), 0.016, tube, dark, 6)
		for i in 5:
			var z := lerpf(z0, z1, i / 4.0)
			_rod(k, m, Vector3(-0.44, y, z), Vector3(0.44, y, z), 0.014, tube, dark, 6)
		for x: float in [-0.3, 0.3]:
			for z: Variant in [z0 + 0.05, z1 - 0.05]:
				_rod(k, m, Vector3(x, 0.84, z), Vector3(x, y, z), 0.014, tube, dark, 6)
	# handlebars and the pod with its headlight, grips, levers
	_rod(k, m, Vector3(0, 0.7, -0.32), Vector3(0, 1.0, -0.4), 0.025, "gunmetal_w", null, 6)
	_bent(k, m, [Vector3(-0.42, 1.06, -0.32), Vector3(-0.2, 1.02, -0.4), Vector3(0.2, 1.02, -0.4), Vector3(0.42, 1.06, -0.32)], 0.014, "gunmetal_w", null, 6)
	for s: float in [-1.0, 1.0]:
		_rod(k, m, Vector3(s * 0.33, 1.05, -0.34), Vector3(s * 0.44, 1.065, -0.31), 0.022, "rubber", null, 8)
		k._box(m, Vector3(0.1, 0.02, 0.02), Vector3(s * 0.28, 1.06, -0.38), "gunmetal_w", null, Vector3(0, s * 0.3, 0), false)
		_lamp(k, m, Vector3(0.12, 0.06, 0.03), Vector3(s * 0.2, 0.74, -0.995), LENS)
		_lamp(k, m, Vector3(0.05, 0.04, 0.03), Vector3(s * 0.2, 0.74, -1.005), HEAD)
	# (the pod is the headlight's housing, the lamp low in its tilted face)
	VehicleFittings.lamp_unit(k, m, Vector3(0, 1.0, -0.47), Vector3(0.24, 0.14, 0.16), -1.0, [Rect2(Vector2(0, -0.027), Vector2(0.12, 0.07))], Rect2(), "", Vector3.ZERO, "box", Vector3(0.2, 0, 0), "paint" if k.wreck else body, col)
	k._box(m, Vector3(0.1, 0.03, 0.06), Vector3(0, 1.09, -0.45), "plain", dark, Vector3(0.3, 0, 0), false)
	# the brush guard, its cross bar clamped across the legs a third of the
	# way up; the tail light, the exhaust from the engine back through its
	# silencer, a tow hitch
	var guard_foot := Vector3(0.24, 0.42, -0.9)
	var guard_top := Vector3(0.22, 0.66, -1.04)
	var cross := guard_foot.lerp(guard_top, 1.0 / 3.0)
	VehicleFrames.bull_bar(k, m, [[guard_foot * Vector3(-1, 1, 1), guard_top * Vector3(-1, 1, 1), guard_top, guard_foot], [cross * Vector3(-1, 1, 1), cross, 0.016]], 0.02, "plain", dark, 0, 6)
	_lamp(k, m, Vector3(0.14, 0.06, 0.03), Vector3(0, 0.72, 1.0), TAIL)
	VehicleFittings.exhaust_run(k, m, [Vector3(0.14, 0.5, 0.1), Vector3(0.25, 0.56, 0.65), Vector3(0.25, 0.56, 0.94)], 0.025, Vector3(0.25, 0.56, 0.8), Vector3(0.11, 0.11, 0.3), Vector2(0.06, 0.025), 0.0, "steel")
	VehicleMounts.hitch(k, m, Vector3(0, 0.36, 0.92), Vector3(0.06, 0.06, 0.16))
	_plate(k, m, Vector3(-0.22, 0.66, 1.005), true, 0.2)


# --- Hatchback --------------------------------------------------------------------

## Hatchback: a compact five-door after the Hyundai i-Blue concept - a low
## pointed nose, a long raked windscreen, a rising beltline and a short,
## steep hatch. The Sport sits lower on dark wheels, with a roof spoiler, a
## splitter and skirts and a two-tone racing livery.
static func _hatch(k: VehicleModels, rng_seed: int, sport: bool, team := -1) -> void:
	var m := k.root
	var col := _paint(rng_seed, 53, false)
	var acc := Color(0.82, 0.81, 0.77)
	if sport:
		var liv := [[Color(0.12, 0.2, 0.42), Color(0.82, 0.81, 0.77)], [Color(0.6, 0.12, 0.09), Color(0.82, 0.81, 0.77)],
			[Color(0.78, 0.77, 0.73), Color(0.14, 0.14, 0.15)], [Color(0.13, 0.13, 0.14), Color(0.75, 0.55, 0.12)],
			[Color(0.7, 0.55, 0.14), Color(0.13, 0.13, 0.14)]]
		var lv: Array = liv[absi(hash(rng_seed * 13 + 3)) % liv.size()]
		col = lv[0]
		acc = lv[1]
	var dy := -0.045 if sport else 0.0
	var key := "civ_hbs" if sport else "civ_hb"
	var hw := 0.88
	var zf := -1.31
	var zr := 1.34
	var wr := 0.31
	k._box(m, Vector3(1.2, 0.16, 3.6), Vector3(0, 0.3 + dy, 0.0), "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.48 + dy, z), Vector3(1.24, 0.36, 0.72))
	var prof := [-2.1, 0.28, 2.1, 0.28, 2.18, 0.55, 2.15, 1.02, 1.6, 1.06, -0.75, 0.96, -1.95, 0.78, -2.15, 0.62, -2.17, 0.45]
	for i in range(1, prof.size(), 2):
		prof[i] = float(prof[i]) + dy
	# The i-Blue's nose is one smooth curve round into the wings: the body is
	# cut into strips across its length, and the plan's rounded corners took
	# only the few where the corners start, leaving four flat facets at each
	# front corner that flashed in turn. An arch far below the body adds a
	# strip at each of its chords without cutting anything, so one laid over
	# the nose's rounding gives it twice the strips there (bunched toward the
	# tip, where the curve is tightest). A wreck keeps the old body.
	var arches := [[zf, wr, 0.37], [zr, wr, 0.37]]
	if not k.wreck:
		# (one only: two more, over the nose's tip and the tail's corners,
		# cut strips so narrow at the body's rounded ends that each dropped a
		# spike under its corner)
		arches.append([-2.17 + 0.275, -5.0, 0.275])
	_xbody(k, m, key + ("_body" if k.wreck else "_body_nose"), prof, -hw, hw, 0.06, arches, "car_paint", col, 8, [0.55, 0.2, 0.45, 0.16], ROLL)
	# glasshouse
	var lo := PackedVector3Array([Vector3(-0.8, 0.965 + dy, -0.75), Vector3(0.8, 0.965 + dy, -0.75), Vector3(0.76, 1.035 + dy, 1.98), Vector3(-0.76, 1.035 + dy, 1.98)])
	var hi := PackedVector3Array([Vector3(-0.67, 1.47 + dy, -0.08), Vector3(0.67, 1.47 + dy, -0.08), Vector3(0.62, 1.42 + dy, 1.45), Vector3(-0.62, 1.42 + dy, 1.45)])
	_glasshouse(k, m, key, lo, hi, 0.03, col)
	var inside := Vector3(0, 1.2 + dy, 0.6)
	_pane(k, m, key + "_ws", _face(lo, hi, 0), inside, 0.03, 0.97, 0.04, 0.95, 0.0, 0.012, "glass")
	# (only in a parked car: see _suv)
	if team < 0 and absi(hash([col, 43])) % 4 == 0:
		VehicleEquipment.sunshade(k, m, _face(lo, hi, 0), inside, VehicleEquipment.SHADES[absi(hash([col, 44])) % VehicleEquipment.SHADES.size()])
	_pane(k, m, key + "_rw", _face(lo, hi, 2), inside, 0.08, 0.92, 0.12, 0.9, 0.0, 0.012, "glass")
	if not sport:
		# The roof is the body's own pressing on most: the concept's
		# panoramic glass on some (chosen with the paint, as a parked car
		# is keyed by it), a small tilting sunroof over the front seats on
		# others. (Every one under a dark glass lid read from above as a
		# black hole in the street.) A wreck keeps its glass.
		# (Two in three now keep the plain painted roof, one in six the
		# sunroof, one in six the glass, and that glass is the concept's
		# framed panel inside a broad band of the roof's paint, not a lid to
		# its edges: from above, a dark slab the size of the roof read as a
		# black hole in the street on any paint.)
		var roof_kind: int = 0 if k.wreck else [3, 1, 2, 2, 2, 2][absi(hash([col, 57])) % 6]
		if roof_kind == 0:
			_pane(k, m, key + "_roof", [hi[0], hi[1], hi[2], hi[3]], inside, 0.1, 0.9, 0.06, 0.9, 0.0, 0.006, "glass")
		elif roof_kind == 1:
			_pane(k, m, key + "_sun_roof", [hi[0], hi[1], hi[2], hi[3]], inside, 0.24, 0.76, 0.1, 0.42, 0.0, 0.006, "glass")
		elif roof_kind == 3:
			# (opaque, as every roof's glass is: the lining is behind it)
			_pane(k, m, key + "_pano_roof", [hi[0], hi[1], hi[2], hi[3]], inside, 0.2, 0.8, 0.12, 0.74, 0.0, 0.006, "glass")
	# the shoulder: a crease pressed along the flank under the beltline, its
	# shadowed underside a fine dark line from wing to tail (the door's top
	# half leans in above it on the real car; a slab side read as cut sheet)
	if not k.wreck:
		for s: float in [-1.0, 1.0]:
			_slab(k, m, Vector3(s * (hw + 0.002), 0.78 + dy, -1.4), Vector3(s * (hw + 0.002), 0.92 + dy, 1.9), 0.014, 0.008, "car_paint", col.darkened(0.3), Vector3.UP)
	for f: int in [1, 3]:
		var a: bool = f == 1
		for w: Variant in [[0.04, 0.42], [0.47, 0.75], [0.79, 0.9]]:
			var u0: float = w[0] if a else 1.0 - float(w[1])
			var u1: float = w[1] if a else 1.0 - float(w[0])
			_pane(k, m, "%s_sw%d_%d" % [key, f, int(u0 * 100)], _face(lo, hi, f), inside, u0, u1, 0.07, 0.9, 0.0, 0.012, "glass")
	_car_details(k, m, dy, zr, 0.97 + dy)
	# the bonnet's shut line; the tailgate's down the back to the bumper's
	# parting line across the tail, and the black diffuser under it
	_bonnet_line(k, m, prof, 0.66, -0.8, -1.88)
	# one ordinary hatchback in five on a bonnet from the breaker's yard
	var odd := absi(hash(rng_seed * 31 + 7))
	if not sport and not k.wreck and odd % 5 == 0:
		_odd_bonnet(k, m, prof, 0.66, -0.84, -1.84, col, odd >> 4)
	var tz := func(y: float) -> float: return 2.18 - (y - 0.55 - dy) * 0.03 / 0.47 + 0.004
	_gap(k, m, [Vector3(-0.6, 1.0 + dy, tz.call(1.0 + dy)), Vector3(-0.6, 0.6 + dy, tz.call(0.6 + dy)), Vector3(0.6, 0.6 + dy, tz.call(0.6 + dy)), Vector3(0.6, 1.0 + dy, tz.call(1.0 + dy))])
	VehicleBody.seam(k, m, [Vector3(-0.66, 0.555 + dy, 2.184), Vector3(0.66, 0.555 + dy, 2.184)], 0.004)
	k._box(m, Vector3(1.24, 0.12, 0.024), Vector3(0, 0.367 + dy, 2.138), "plain_dark", TRIM, Vector3(0.29, 0, 0))
	for s: float in [-1.0, 1.0]:
		# red reflectors in the bumper's corners
		_lamp(k, m, Vector3(0.1, 0.03, 0.012), Vector3(s * 0.56, 0.5 + dy, 2.17), TAIL)
		if not sport:
			# black sill mouldings between the arches (the Sport has skirts)
			k._box(m, Vector3(0.03, 0.09, 1.86), Vector3(s * (hw + 0.002), 0.355 + dy, 0.015), "plain_dark", TRIM)
	for s: float in [-1.0, 1.0]:
		for z: Variant in [zf, zr]:
			if sport:
				k._wheel(m, Vector3(s * 0.765, wr, z), wr, 0.215, "gunmetal_w", Color(0.18, 0.18, 0.18))
			else:
				k._wheel(m, Vector3(s * 0.765, wr, z), wr, 0.205, "steel", Color(0.6, 0.61, 0.6))
		# door shut lines (z, foot): front door, rear door, the rear one
		# stopping on the wheel arch; the body-coloured handles
		for e: Vector2 in [Vector2(-0.72, 0.34), Vector2(0.44, 0.34), Vector2(1.26, 0.68)]:
			VehicleBody.seam(k, m, [Vector3(s * (hw + 0.002), 0.94 + dy, e.x), Vector3(s * (hw + 0.002), e.y + dy, e.x)])
		for z: float in [0.2, 1.1]:
			VehicleDoors.pull(k, m, Vector3(s * (hw + 0.001), 0.88 + dy, z), Vector3(s, 0, 0), Vector3.BACK, 0.12, 0.005, "car_paint", col.darkened(0.15))
		_mirror(k, m, s, Vector3(s * 0.8, 1.02 + dy, -0.62), 0.1, Vector3(0.1, 0.09, 0.15), "car_paint", col)
	# the face: swept lamps, a slim upper grille, the wide lower intake
	for s: float in [-1.0, 1.0]:
		var up := Vector3(0, 1, 0.5).normalized()
		_slab(k, m, Vector3(s * 0.4, 0.68 + dy, -2.14), Vector3(s * 0.8, 0.735 + dy, -1.88), 0.1, 0.05, "gunmetal_w", null, up)
		_slab(k, m, Vector3(s * 0.42, 0.685 + dy, -2.155), Vector3(s * 0.79, 0.74 + dy, -1.9), 0.075, 0.03, "signal_lens", LENS, up)
		_slab(k, m, Vector3(s * 0.48, 0.69 + dy, -2.16), Vector3(s * 0.6, 0.71 + dy, -2.1), 0.05, 0.03, "signal_lens", HEAD, up)
		# the tail clusters wrapping round the corners: a black housing, the
		# red lens with the clear reversing lamp inboard of it, the amber
		# indicator at the tip on the wing
		var wrapped := Vector3(s * 0.76, 0, 0.65) * 0.007
		_slab(k, m, Vector3(s * 0.38, 0.88 + dy, 2.166), Vector3(s * 0.69, 0.885 + dy, 2.159), 0.13, 0.03, "plain_dark", TRIM, Vector3.UP)
		_slab(k, m, Vector3(s * 0.68, 0.885 + dy, 2.154), Vector3(s * 0.85, 0.9 + dy, 1.954), 0.13, 0.03, "plain_dark", TRIM, Vector3.UP)
		_slab(k, m, Vector3(s * 0.47, 0.882 + dy, 2.173), Vector3(s * 0.69, 0.885 + dy, 2.166), 0.1, 0.03, "signal_lens", TAIL, Vector3.UP)
		_slab(k, m, Vector3(s * 0.4, 0.88 + dy, 2.174), Vector3(s * 0.47, 0.882 + dy, 2.173), 0.1, 0.03, "signal_lens", HEAD, Vector3.UP)
		_slab(k, m, Vector3(s * 0.68, 0.885 + dy, 2.16) + wrapped, Vector3(s * 0.8, 0.895 + dy, 2.02) + wrapped, 0.1, 0.03, "signal_lens", TAIL, Vector3.UP)
		_slab(k, m, Vector3(s * 0.8, 0.895 + dy, 2.02) + wrapped, Vector3(s * 0.85, 0.9 + dy, 1.96) + wrapped, 0.1, 0.03, "signal_lens", AMBER, Vector3.UP)
		VehicleFittings.headlamp(k, m, Vector3(s * 0.62, 0.42 + dy, -2.15) + Vector3(0, 0, -0.015), 0.035)
	k._box(m, Vector3(0.5, 0.05, 0.03), Vector3(0, 0.66 + dy, -2.155), "plain", Color(0.06, 0.06, 0.06), Vector3(0.6, 0, 0), false)
	k._box(m, Vector3(0.9, 0.16, 0.03), Vector3(0, 0.44 + dy, -2.175), "plain", Color(0.06, 0.06, 0.06), Vector3.ZERO, false)
	_plate(k, m, Vector3(0, 0.5 + dy, -2.19), false, 0.46)
	_plate(k, m, Vector3(0, 0.7 + dy, 2.165), true, 0.46)
	_rod(k, m, Vector3(0, 1.08 + dy, 2.02), Vector3(0, 1.0 + dy, 2.12), 0.006, "plain_dark", TRIM, 4, false)
	k._box(m, Vector3(0.05, 0.05, 0.14), Vector3(0, 1.45 + dy, 1.2), "plain_dark", TRIM)
	if sport:
		_hatch_sport(k, acc, dy)


## Racing stripes over bonnet, roof and tail, the roof spoiler, a splitter
## and side skirts.
static func _hatch_sport(k: VehicleModels, acc: Color, dy: float) -> void:
	var m := k.root
	for x: float in [-0.14, 0.14]:
		_slab(k, m, Vector3(x, 0.965 + dy + 0.004, -0.78), Vector3(x, 0.785 + dy + 0.004, -1.93), 0.18, 0.006, "car_paint", acc, Vector3(1, 0, 0))
		_slab(k, m, Vector3(x, 0.785 + dy + 0.004, -1.93), Vector3(x, 0.63 + dy, -2.13), 0.18, 0.006, "car_paint", acc, Vector3(1, 0, 0))
		_slab(k, m, Vector3(x, 1.474 + dy, -0.05), Vector3(x, 1.424 + dy, 1.42), 0.18, 0.006, "car_paint", acc, Vector3(1, 0, 0))
		_slab(k, m, Vector3(x, 1.0 + dy, 2.163), Vector3(x, 0.8 + dy, 2.175), 0.006, 0.18, "car_paint", acc, Vector3(0, 0, 1))
	# spoiler over the hatch on two stays, its end plates
	var sp := Vector3(0, 1.44 + dy, 1.5)
	k._add(m, VehicleModels.loft("civ_hbs_wing", [-0.62, -0.06, 0.62, -0.06, 0.62, 0.16, -0.62, 0.16], [-0.62, -0.06, 0.62, -0.06, 0.62, 0.12, -0.62, 0.12], 0.0, 0.035, 0.012), "car_paint", acc, sp)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.025, 0.08, 0.24), sp + Vector3(s * 0.62, 0.0, 0.05), "car_paint", acc)
		k._box(m, Vector3(0.02, 0.06, 0.04), sp + Vector3(s * 0.3, -0.03, 0.02), "plain_dark", TRIM)
		k._box(m, Vector3(0.05, 0.07, 2.45), Vector3(s * 0.875, 0.3 + dy, 0.0), "plain_dark", TRIM)
		k._box(m, Vector3(0.012, 0.08, 2.45), Vector3(s * 0.9, 0.44 + dy, 0.0), "car_paint", acc, Vector3.ZERO, false)
	k._box(m, Vector3(1.7, 0.03, 0.12), Vector3(0, 0.27 + dy, -2.14), "plain_dark", TRIM)
	k._box(m, Vector3(1.4, 0.06, 0.1), Vector3(0, 0.3 + dy, 2.14), "plain_dark", TRIM)
	# twin tailpipes out of the diffuser
	for x: float in [0.35, 0.47]:
		VehicleFittings.exhaust(k, m, Vector3(x, 0.3 + dy, 2.11), Vector3.BACK, 0.1, 0.035, false)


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


# --- SUV --------------------------------------------------------------------------

## SUV: a BMW X6 (E71) - a big high-shouldered body on large wheels under a
## coupe roofline sloping all the way to the boot lip, the twin kidney grille,
## twin ring headlights, L-shaped tail lights and quad exhausts.
static func _suv(k: VehicleModels, rng_seed: int, team := -1) -> void:
	var m := k.root
	var col := _paint(rng_seed, 61, false)
	var hw := 0.97
	var zf := -1.5
	var zr := 1.43
	var wr := 0.37
	# An X6 stands on 21 cm of clearance, its sills a hand higher off the road
	# than a saloon's: everything above the springs sits `lift` higher on the
	# same wheels (a body as low as the hatchback's read as a coupe). The
	# wheels, their arch mouldings and the tailpipes stay where they were;
	# the arches are cut round the wheels where they stand. A wreck keeps
	# its old ride height.
	var lift := 0.0 if k.wreck else 0.07
	var up := Vector3(0, lift, 0)
	k._box(m, Vector3(1.3, 0.16, 4.2), Vector3(0, 0.4, 0.0) + up, "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.6, z) + up, Vector3(1.35, 0.42, 0.82))
	var prof := [-2.36, 0.41, 2.36, 0.41, 2.45, 0.67, 2.44, 1.17, 2.3, 1.28, 1.6, 1.3, -0.62, 1.21, -2.2, 1.05, -2.42, 0.93, -2.45, 0.67]
	if not k.wreck:
		# The X6's shoulder climbs steeply from the A-pillar to the tail, so
		# its body side stands tall and its side glass is a short slot at the
		# back: the beltline here rises 6 cm more toward the C-pillar, over
		# the foot of the rear glass (a low level waist read as a saloon's).
		# (and the tail is the tailgate's top, a lip at the end of the
		# sloping glass: no boot deck behind it)
		prof = [-2.36, 0.41, 2.36, 0.41, 2.45, 0.67, 2.44, 1.17, 2.43, 1.29, 2.3, 1.33, 1.6, 1.36, -0.62, 1.21, -2.2, 1.05, -2.42, 0.93, -2.45, 0.67]
		for i in range(1, prof.size(), 2):
			prof[i] = float(prof[i]) + lift
	# (the arches cut close round the big wheels, 3 cm of gap over the tyre
	# under their cladding, as an X6's are filled by its 19-inch wheels: a
	# hand's gap over small-looking alloys read as a saloon's. A wreck keeps
	# its old arches.)
	var arch := 0.43 if k.wreck else 0.4
	# (In plan the tail's corners turn in round a broad radius into the
	# tailgate, as the X6's bumper and quarters wrap round: cut off over half
	# a metre they read as one flat slab across the back. A wreck keeps its
	# old corners.)
	var rnd := [0.6, 0.22, 0.5, 0.16] if k.wreck else [0.6, 0.22, 0.58, 0.22]
	_xbody(k, m, "civ_suv_body" if k.wreck else "civ_suv_body_tall", prof, -hw, hw, 0.07, [[zf, wr, arch], [zr, wr, arch]], "car_paint", col, 8, rnd, ROLL)
	# (where the body's side stands at z, for the lamps wrapped round the tail)
	var side_at := func(z: float) -> float: return hw - VehicleWheelArches._taper(z, [-2.45, 2.45, rnd[0], rnd[1], rnd[2], rnd[3]])
	var lo := PackedVector3Array([Vector3(-0.88, 1.21, -0.62), Vector3(0.88, 1.21, -0.62), Vector3(0.8, 1.285, 2.05), Vector3(-0.8, 1.285, 2.05)])
	if not k.wreck:
		# The X6 is a fastback: its rear glass runs on down the roof's slope
		# to the tailgate's lip at the very tail, with no boot behind it
		# (ending on a deck 40 cm short of the tail, the glass made the
		# three-box saloon's stepped rear window).
		lo = PackedVector3Array([Vector3(-0.88, 1.21, -0.62), Vector3(0.88, 1.21, -0.62), Vector3(0.77, 1.31, 2.36), Vector3(-0.77, 1.31, 2.36)])
	# (the roof runs on over the rear seats before it falls to the boot lip,
	# so the cabin stands as tall and long as an SUV's: a short roof on a long
	# deck read as a saloon's). A wreck keeps its old, shorter roof.
	var hi := PackedVector3Array([Vector3(-0.7, 1.72, 0.06), Vector3(0.7, 1.72, 0.06), Vector3(0.66, 1.69, 1.08), Vector3(-0.66, 1.69, 1.08)])
	if k.wreck:
		hi = PackedVector3Array([Vector3(-0.69, 1.7, 0.12), Vector3(0.69, 1.7, 0.12), Vector3(0.64, 1.66, 0.85), Vector3(-0.64, 1.66, 0.85)])
	for i in 4:
		lo[i] = lo[i] + up
		hi[i] = hi[i] + up
	# (the live SUV's longer, higher roof and its glass under keys of their
	# own: a wreck keeps the old roof under the old ones, and the mesh cache
	# is by key)
	var gk := "civ_suv" if k.wreck else "civ_suv_hi"
	_glasshouse(k, m, gk, lo, hi, 0.04, col)
	var inside := Vector3(0, 1.4, 0.5) + up
	_pane(k, m, gk + "_ws", _face(lo, hi, 0), inside, 0.03, 0.97, 0.04, 0.95, 0.0, 0.012, "glass")
	# (a shade is put up only in a parked car: one being driven shows its
	# dash through the glass, where a shade turned the windscreen to a pale
	# opaque card)
	if team < 0 and absi(hash([col, 43])) % 4 == 0:
		VehicleEquipment.sunshade(k, m, _face(lo, hi, 0), inside, VehicleEquipment.SHADES[absi(hash([col, 44])) % VehicleEquipment.SHADES.size()])
	_pane(k, m, gk + "_rw", _face(lo, hi, 2), inside, 0.1, 0.9, 0.16, 0.88, 0.0, 0.012, "glass")
	# the sliding sunroof over the front seats (opaque: the roof lining is
	# behind it)
	_pane(k, m, gk + "_roof", [hi[0], hi[1], hi[2], hi[3]], inside, 0.18, 0.82, 0.1, 0.7, 0.0, 0.006, "glass")
	for f: int in [1, 3]:
		var a: bool = f == 1
		for w: Variant in [[0.03, 0.43], [0.47, 0.8]]:
			var u0: float = w[0] if a else 1.0 - float(w[1])
			var u1: float = w[1] if a else 1.0 - float(w[0])
			_pane(k, m, (gk + "_sw%d_%d") % [f, int(u0 * 100)], _face(lo, hi, f), inside, u0, u1, 0.1, 0.88, 0.0, 0.012, "glass")
	_car_details(k, m, 0.05 + lift, zr, 1.19 + lift)
	# the alloys: silver, but one owner in three ordered them in anthracite (a
	# street of these on one wheel read as stamped from one mould; a wreck's
	# stay silver; chosen by the paint, which is the parked car's look, so
	# every SUV of a paint is the same model)
	var rim := Color(0.55, 0.56, 0.56)
	if not k.wreck and absi(hash(_paint(rng_seed, 61, false))) % 3 == 0:
		rim = Color(0.17, 0.17, 0.18)
	# the long bonnet's shut line, the tailgate's down the tail to above the
	# bumper (its glass is the rear window above)
	_bonnet_line(k, m, prof, 0.72, -0.66, -2.16)
	var tz := func(y: float) -> float: return 2.45 - (y - lift - 0.67) * 0.01 / 0.5 + 0.004
	var lip := 1.22 if k.wreck else _prof_top(prof, 2.39) + 0.003
	_gap(k, m, [Vector3(-0.58, lip, 2.39), Vector3(-0.58, 1.15 + lift, tz.call(1.15 + lift)), Vector3(-0.58, 0.76 + lift, tz.call(0.76 + lift)), Vector3(0.58, 0.76 + lift, tz.call(0.76 + lift)), Vector3(0.58, 1.15 + lift, tz.call(1.15 + lift)), Vector3(0.58, lip, 2.39)])
	for s: float in [-1.0, 1.0]:
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.835, wr, z), wr, 0.26, "steel", rim)
			# (an SUV's arches carry a broad black moulding, standing out
			# from the body, that a saloon's lack)
			if k.wreck:
				_flare(k, m, "civ_suv_fl%d%d" % [int(s), int(z)], z, wr, 0.42, 0.46, s * hw - 0.03, s * hw + 0.025, 0.42, PI - 0.42, "plain_dark", TRIM, 7)
			else:
				_flare(k, m, "civ_suv_mf%d%d" % [int(s), int(z)], z, wr, 0.39, 0.47, minf(s * (hw - 0.03), s * (hw + 0.035)), maxf(s * (hw - 0.03), s * (hw + 0.035)), 0.36, PI - 0.36, "plain_dark", TRIM, 7)
		# doors, chrome handles, the shoulder crease, black skirts, mirrors
		# (each shut line as (z, its foot): the rear one stops on the arch)
		for e: Vector2 in [Vector2(-0.6, 0.51 + lift), Vector2(0.46, 0.51 + lift), Vector2(1.36, 0.8)]:
			# (up to the rising shoulder, under its rolled edge)
			var top := 1.21 if k.wreck else maxf(1.21 + lift, _prof_top(prof, e.x) - 0.015)
			VehicleBody.seam(k, m, [Vector3(s * (hw + 0.002), top, e.x), Vector3(s * (hw + 0.002), e.y, e.x)])
		for z: float in [0.22, 1.18]:
			VehicleDoors.pull(k, m, Vector3(s * (hw + 0.001), 1.1 + lift, z), Vector3(s, 0, 0), Vector3.BACK, 0.15, 0.006, "steel", Color(0.65, 0.66, 0.66))
		k._box(m, Vector3(0.012, 0.02, 3.4), Vector3(s * (hw + 0.002), 1.06 + lift, 0.1), "car_paint", col.darkened(0.25), Vector3.ZERO, false)
		# (the sills' black cladding a hand deep, up to the arches' mouldings;
		# on the raised body it runs 25 cm up from the sill's foot, the
		# unpainted band round an SUV's lower body the eye reads it by)
		if k.wreck:
			k._box(m, Vector3(0.03, 0.12, 2.0), Vector3(s * (hw + 0.004), 0.48, -0.04), "plain_dark", TRIM)
		else:
			k._box(m, Vector3(0.035, 0.25, 1.98), Vector3(s * (hw + 0.006), 0.595, -0.04), "plain_dark", TRIM)
		_mirror(k, m, s, Vector3(s * 0.88, 1.27, -0.5) + up, 0.1, Vector3(0.12, 0.11, 0.17), "car_paint", col)
		# headlights flanking the kidneys, two rings in each, wrapping round
		var lean_up := Vector3(0, 1, 0.1).normalized()
		_slab(k, m, Vector3(s * 0.31, 0.87, -2.445) + up, Vector3(s * 0.67, 0.875, -2.445) + up, 0.12, 0.04, "gunmetal_w", null, lean_up)
		_slab(k, m, Vector3(s * 0.66, 0.875, -2.44) + up, Vector3(s * 0.88, 0.9, -2.23) + up, 0.11, 0.04, "gunmetal_w", null, lean_up)
		_slab(k, m, Vector3(s * 0.32, 0.87, -2.465) + up, Vector3(s * 0.66, 0.875, -2.465) + up, 0.09, 0.02, "signal_lens", LENS, lean_up)
		_slab(k, m, Vector3(s * 0.67, 0.877, -2.455) + up, Vector3(s * 0.885, 0.9, -2.25) + up, 0.08, 0.02, "signal_lens", LENS, lean_up)
		for j in 2:
			k._add(m, Res.torus(0.03, 0.042), "signal_lens", HEAD, Vector3(s * (0.42 + j * 0.15), 0.872, -2.478) + up, Vector3(PI / 2, 0, 0))
		# the L-shaped tail lights across the corners in their black housings,
		# the clear reversing lamp in the inboard end, a reflector under them
		# (the corner's run from the tail's face to the quarter where the body
		# stands there, so it lies on the corner however round it turns)
		var wrapped := Vector3(s * 0.83, 0, 0.56) * 0.007
		var c0 := Vector3(s * 0.74, 1.1 + lift, 2.444)
		var c1 := Vector3(s * 0.93, 1.1 + lift, 2.164)
		if not k.wreck:
			c0 = Vector3(s * (float(side_at.call(2.444)) - 0.005), 1.1 + lift, 2.444)
			c1 = Vector3(s * (float(side_at.call(2.2)) - 0.005), 1.1 + lift, 2.2)
		_slab(k, m, Vector3(s * 0.38, 1.1, 2.449) + up, Vector3(s * 0.75, 1.1, 2.449) + up, 0.13, 0.03, "plain_dark", TRIM, Vector3.UP)
		_slab(k, m, c0, c1, 0.13, 0.03, "plain_dark", TRIM, Vector3.UP)
		_slab(k, m, Vector3(s * 0.48, 1.1, 2.457) + up, Vector3(s * 0.75, 1.1, 2.457) + up, 0.1, 0.03, "signal_lens", TAIL, Vector3.UP)
		_slab(k, m, Vector3(s * 0.4, 1.1, 2.458) + up, Vector3(s * 0.48, 1.1, 2.458) + up, 0.1, 0.03, "signal_lens", HEAD, Vector3.UP)
		_slab(k, m, c0 + Vector3(0, 0, 0.006) + wrapped, c1 + Vector3(0, 0, 0.006) + wrapped, 0.1, 0.03, "signal_lens", TAIL, Vector3.UP)
		_slab(k, m, Vector3(s * 0.55, 0.62, 2.455) + up, Vector3(s * 0.75, 0.62, 2.455) + up, 0.03, 0.02, "signal_lens", TAIL, Vector3.UP)
		# lower intakes and fog lights, exhausts
		k._box(m, Vector3(0.32, 0.17, 0.03), Vector3(s * 0.52, 0.6, -2.455) + up, "plain", Color(0.06, 0.06, 0.06), Vector3.ZERO, false)
		VehicleFittings.headlamp(k, m, Vector3(s * 0.52, 0.6, -2.47) + Vector3(0, 0, -0.015) + up, 0.04)
		for x: float in [0.5, 0.62]:
			VehicleFittings.exhaust(k, m, Vector3(s * x, 0.47, 2.37), Vector3.BACK, 0.1, 0.04, false)
	# the twin kidneys: chrome-rimmed grilles of upright slats, 3 cm proud of
	# the nose
	for s: float in [-1.0, 1.0]:
		var lean := Vector3(-0.1, PI, 0)
		VehicleFittings.grille(k, m, Vector3(s * 0.15, 0.83, -2.432) + up + Basis.from_euler(lean).z * 0.03, Vector2(0.24, 0.18), lean, "steel", Color(0.7, 0.71, 0.7), 5, true)
	k._box(m, Vector3(0.5, 0.12, 0.03), Vector3(0, 0.55, -2.455) + up, "plain", Color(0.06, 0.06, 0.06), Vector3.ZERO, false)
	# (on the raised body the front bumper's black splitter closes the gap
	# under its nose, the cladding's band carried round the front)
	if not k.wreck:
		k._box(m, Vector3(1.3, 0.08, 0.07), Vector3(0, 0.52, -2.39), "plain_dark", TRIM)
	# (the rear bumper's black lower valance; on the raised body it runs down
	# to the sill line, the tailpipes through its foot)
	if k.wreck:
		k._box(m, Vector3(1.4, 0.12, 0.06), Vector3(0, 0.45, 2.42), "plain_dark", TRIM)
	else:
		k._box(m, Vector3(1.36, 0.14, 0.06), Vector3(0, 0.51, 2.41), "plain_dark", TRIM)
	_plate(k, m, Vector3(0, 0.7, -2.47) + up, false, 0.5)
	_plate(k, m, Vector3(0, 0.93, 2.455) + up, true, 0.5)
	k._box(m, Vector3(0.05, 0.05, 0.14), Vector3(0, 1.69 if k.wreck else 1.715 + lift, 0.72), "plain_dark", TRIM)


# --- Kart -------------------------------------------------------------------------

## Kart: a racing go-kart - a bare tube frame on four small slicks, the nose
## fairing, a front panel with its number in front of the wheel, side pods,
## a moulded seat, the two-stroke beside it and a rear bumper.
static func _kart(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	var liv := [[Color(0.7, 0.14, 0.1), Color(0.85, 0.84, 0.8)], [Color(0.14, 0.3, 0.6), Color(0.85, 0.7, 0.15)],
		[Color(0.85, 0.6, 0.12), Color(0.12, 0.12, 0.13)], [Color(0.16, 0.48, 0.26), Color(0.85, 0.84, 0.8)],
		[Color(0.84, 0.83, 0.79), Color(0.7, 0.14, 0.1)], [Color(0.85, 0.4, 0.1), Color(0.14, 0.3, 0.6)]]
	var lv: Array = liv[absi(hash(rng_seed * 17 + 9)) % liv.size()]
	var col: Color = lv[0]
	var acc: Color = lv[1]
	var tube := Color(0.55, 0.56, 0.57)
	var zf := -0.52
	var zr := 0.5
	# the frame: two main rails, cross members, the front stubs
	for s: float in [-1.0, 1.0]:
		_bent(k, m, [Vector3(s * 0.15, 0.09, -0.72), Vector3(s * 0.24, 0.07, -0.35), Vector3(s * 0.26, 0.07, 0.35), Vector3(s * 0.2, 0.09, 0.62)], 0.016, "steel", tube, 6)
		_rod(k, m, Vector3(s * 0.15, 0.09, zf), Vector3(s * 0.48, 0.12, zf), 0.014, "steel", tube, 6)
		_rod(k, m, Vector3(s * 0.26, 0.07, -0.2), Vector3(s * 0.55, 0.08, -0.2), 0.012, "steel", tube, 6)
		_rod(k, m, Vector3(s * 0.26, 0.07, 0.25), Vector3(s * 0.62, 0.08, 0.25), 0.012, "steel", tube, 6)
		k._wheel(m, Vector3(s * 0.56, 0.13, zf), 0.13, 0.13, "steel", Color(0.7, 0.7, 0.7))
		k._wheel(m, Vector3(s * 0.6, 0.14, zr), 0.14, 0.2, "steel", Color(0.7, 0.7, 0.7))
	for z: float in [-0.6, -0.1, 0.35]:
		_rod(k, m, Vector3(-0.24, 0.07, z), Vector3(0.24, 0.07, z), 0.014, "steel", tube, 6)
	k._box(m, Vector3(0.44, 0.012, 0.9), Vector3(0, 0.06, -0.25), "gunmetal_w")
	k._cyl(m, 0.022, 0.022, 1.3, Vector3(0, 0.14, zr), Vector3(0, 0, PI / 2), "steel", tube, 8)
	k._cyl(m, 0.09, 0.09, 0.012, Vector3(-0.32, 0.14, zr), Vector3(0, 0, PI / 2), "gunmetal_w", null, 14)
	k._cyl(m, 0.08, 0.08, 0.012, Vector3(0.2, 0.14, zr), Vector3(0, 0, PI / 2), "steel", Color(0.6, 0.6, 0.6), 14)
	# nose fairing, front panel, pods in the livery
	if k.wreck:
		k._add(m, VehicleModels.loft("civ_kart_nose", [-0.38, -0.92, 0.38, -0.92, 0.5, -0.66, -0.5, -0.66], [-0.28, -0.88, 0.28, -0.88, 0.42, -0.68, -0.42, -0.68], 0.05, 0.15, 0.02), "car_paint", col, Vector3.ZERO)
		k._add(m, VehicleModels.loft("civ_kart_nose_tip", [-0.28, -0.88, 0.28, -0.88, 0.42, -0.68, -0.42, -0.68], [-0.2, -0.82, 0.2, -0.82, 0.3, -0.72, -0.3, -0.72], 0.15, 0.18), "paint", acc, Vector3.ZERO)
	else:
		# The nose cone is blow-moulded like the pods: its top rolled over
		# into its walls and crowned, the livery's panel moulded into its
		# crown inside that roll (cut as a faceted wedge it read as a toy's
		# with dead-sharp edges, the panel overhanging it).
		# (Kart bodywork is rotomoulded polyethylene, its colour in the
		# plastic: a satin, faintly waxy finish. In a car's clear-coated
		# paint the white pods caught the sun as a hot round blob.)
		_yloft(k, m, "civ_kart_nose_r", [[-0.38, -0.92, 0.38, -0.92, 0.5, -0.66, -0.5, -0.66], [-0.28, -0.88, 0.28, -0.88, 0.42, -0.68, -0.42, -0.68]], [0.05, 0.15], 0.04, "plastic", col, Vector3.ZERO, 0.4)
		_yloft(k, m, "civ_kart_nose_tip_r", [[-0.24, -0.845, 0.24, -0.845, 0.375, -0.71, -0.375, -0.71], [-0.19, -0.82, 0.19, -0.82, 0.29, -0.725, -0.29, -0.725]], [0.145, 0.172], 0.012, "paint", acc, Vector3.ZERO, 0.3)
	k._add(m, VehicleModels.loft("civ_kart_panel", [-0.2, -0.47, 0.2, -0.47, 0.2, -0.43, -0.2, -0.43], [-0.16, -0.4, 0.16, -0.4, 0.16, -0.36, -0.16, -0.36], 0.1, 0.42), "car_paint" if k.wreck else "plastic", col, Vector3.ZERO)
	k._box(m, Vector3(0.24, 0.17, 0.012), Vector3(0, 0.3, -0.425), "paint", Color(0.88, 0.87, 0.83), Vector3(-0.22, 0, 0), false)
	# The driver's race number painted on the panel and the pods' plates (two
	# black blocks per plate read as holes cut in the white). A wreck keeps
	# its blocks.
	var number := str(2 + absi(hash(rng_seed * 5 + 1)) % 97)
	var ink := Color(0.08, 0.08, 0.08)
	if k.wreck:
		k._box(m, Vector3(0.06, 0.12, 0.014), Vector3(-0.04, 0.3, -0.43), "paint", ink, Vector3(-0.22, 0, 0), false)
		k._box(m, Vector3(0.06, 0.12, 0.014), Vector3(0.05, 0.3, -0.43), "paint", ink, Vector3(-0.22, 0, 0), false)
	else:
		var face := Basis.from_euler(Vector3(-0.22, 0, 0)).z * -1.0
		VehicleMarkings.face_text(k, m, number, 0.11, Vector3(0, 0.3, -0.425) + face * 0.006, Vector3.LEFT, face, ink, "tail", 0.2, 0.002)
	for s: float in [-1.0, 1.0]:
		var pb := [0.27, -0.34, 0.66, -0.26, 0.66, 0.3, 0.27, 0.3]
		var pt := [0.3, -0.28, 0.62, -0.22, 0.62, 0.26, 0.3, 0.26]
		if s < 0.0:
			pb = [-0.66, -0.26, -0.27, -0.34, -0.27, 0.3, -0.66, 0.3]
			pt = [-0.62, -0.22, -0.3, -0.28, -0.3, 0.26, -0.62, 0.26]
		if k.wreck:
			k._add(m, VehicleModels.loft("civ_kart_pod%d" % int(s), pb, pt, 0.06, 0.2, 0.02), "car_paint", col, Vector3.ZERO)
		else:
			# (a pod is a blow-moulded shell, its top rolled over into its
			# walls and crowned, not a box with a cut chamfer; its corners
			# are moulded round in plan too, the front one swept back where
			# it meets the wheel, so from above it reads as a moulding, not a
			# white slab with four dead-sharp corners)
			var rb := [0.3, -0.34, 0.6, -0.275, 0.66, -0.21, 0.66, 0.25, 0.61, 0.3, 0.31, 0.3, 0.27, 0.26, 0.27, -0.3]
			var rt := [0.31, -0.29, 0.57, -0.235, 0.62, -0.18, 0.62, 0.22, 0.585, 0.26, 0.315, 0.26, 0.29, 0.235, 0.29, -0.26]
			if s < 0.0:
				# (mirrored, and walked the other way round so it still winds
				# as the right pod does)
				var lb := []
				var lt := []
				for i in range(rb.size() - 2, -1, -2):
					lb.append_array([-float(rb[i]), rb[i + 1]])
					lt.append_array([-float(rt[i]), rt[i + 1]])
				rb = lb
				rt = lt
			_yloft(k, m, "civ_kart_pod_r%d" % int(s), [rb, rt], [0.06, 0.2], 0.035, "plastic", col, Vector3.ZERO, 0.4)
		k._box(m, Vector3(0.012, 0.1, 0.22), Vector3(s * 0.645, 0.13, 0.05), "paint", Color(0.88, 0.87, 0.83), Vector3.ZERO, false)
		if k.wreck:
			k._box(m, Vector3(0.014, 0.07, 0.04), Vector3(s * 0.65, 0.13, 0.02), "paint", ink, Vector3.ZERO, false)
			k._box(m, Vector3(0.014, 0.07, 0.04), Vector3(s * 0.65, 0.13, 0.08), "paint", ink, Vector3.ZERO, false)
		else:
			VehicleMarkings.face_text(k, m, number, 0.07, Vector3(s * 0.651, 0.13, 0.05), Vector3(0, 0, -s), Vector3(s, 0, 0), ink, "tail", 0.18, 0.002)
		k._box(m, Vector3(0.26, 0.012, 0.04), Vector3(s * 0.46, 0.205, -0.1), "paint", acc, Vector3.ZERO, false)
	# seat, steering wheel and column, pedals
	if k.wreck:
		VehicleCab.seat(k, m, Vector3(0, 0.1, 0.18), Vector3(0.36, 0.38, 0.32), Vector3.ZERO, Color(0.1, 0.1, 0.1), "plain")
	else:
		# A kart's seat is one glass-fibre shell, unpadded: a pan the driver
		# sits low in, its back leaning well back and its sides rising round
		# his hips, flared out at their tops and sloping down toward his knees
		# (a cushion and a backrest read as an office chair bolted to the
		# frame).
		var shell := Color(0.08, 0.08, 0.085)
		# (the pan tilted back toward the backrest, as a kart driver sits)
		k._add(m, BevelMesh.make(Vector3(0.3, 0.045, 0.27), 0.015), "plain", shell, Vector3(0, 0.115, 0.17), Vector3(0.18, 0, 0))
		k._add(m, BevelMesh.make(Vector3(0.34, 0.4, 0.03), 0.012), "plain", shell, Vector3(0, 0.31, 0.33), Vector3(0.3, 0, 0))
		# (the sides are moulded in one with the pan: their feet sit down in
		# the pan's edge along its length and their backs against the
		# backrest, where steeper and higher they stood off it as two loose
		# plates with daylight under them)
		for s: float in [-1.0, 1.0]:
			k._add(m, BevelMesh.make(Vector3(0.025, 0.2, 0.22), 0.01), "plain", shell, Vector3(s * 0.16, 0.19, 0.22), Vector3(-0.15, 0, -0.2 * s), Vector3.ONE, false)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.05, 0.08, 0.02), Vector3(s * 0.08, 0.12, -0.6), "gunmetal_w", null, Vector3(0.4, 0, 0), false)
	_rod(k, m, Vector3(0, 0.1, -0.55), Vector3(0, 0.42, -0.2), 0.012, "steel", tube, 6)
	VehicleCab.steering_wheel(k, m, Vector3(0, 0.43, -0.19), 0.145, Vector3(1.05, 0, 0), "plain", Color(0.1, 0.1, 0.1))
	k._box(m, Vector3(0.1, 0.06, 0.03), Vector3(0, 0.44, -0.2), "gunmetal_w", null, Vector3(1.05 - PI / 2, 0, 0), false)
	# the two-stroke to the right of the seat, its airbox and silencer
	k._box(m, Vector3(0.18, 0.16, 0.2), Vector3(0.38, 0.17, 0.28), "metal_dark")
	k._cyl(m, 0.06, 0.06, 0.12, Vector3(0.38, 0.3, 0.26), Vector3(0, 0, 0.3), "metal_dark", null, 10)
	for i in 4:
		k._cyl(m, 0.08, 0.08, 0.01, Vector3(0.38 + 0.01 * i, 0.26 + 0.03 * i, 0.26), Vector3(0, 0, 0.3), "metal_dark", null, 10, false)
	k._cyl(m, 0.06, 0.06, 0.18, Vector3(0.38, 0.2, 0.08), Vector3(PI / 2, 0, 0), "plain", Color(0.15, 0.15, 0.15), 10)
	VehicleFittings.exhaust_run(k, m, [Vector3(0.38, 0.2, 0.38), Vector3(0.42, 0.24, 0.48), Vector3(0.33, 0.28, 0.6), Vector3(0.3, 0.28, 0.83)], 0.022, Vector3(0.3, 0.28, 0.72), Vector3(0.09, 0.09, 0.22), Vector2.ZERO, 0.0, "steel", Color(0.55, 0.55, 0.53))
	# rear bumper and its plate
	if k.wreck:
		k._add(m, VehicleModels.loft("civ_kart_rb", [-0.62, 0.7, 0.62, 0.7, 0.58, 0.84, -0.58, 0.84], [-0.6, 0.72, 0.6, 0.72, 0.56, 0.8, -0.56, 0.8], 0.06, 0.15, 0.015), "plain", Color(0.1, 0.1, 0.1), Vector3.ZERO)
	else:
		# (the rear bumper's moulding rolled over as the nose's is)
		_yloft(k, m, "civ_kart_rb_r", [[-0.62, 0.7, 0.62, 0.7, 0.58, 0.84, -0.58, 0.84], [-0.6, 0.72, 0.6, 0.72, 0.56, 0.8, -0.56, 0.8]], [0.06, 0.15], 0.03, "plain", Color(0.1, 0.1, 0.1), Vector3.ZERO, 0.3)
	for s: float in [-1.0, 1.0]:
		_rod(k, m, Vector3(s * 0.2, 0.09, 0.6), Vector3(s * 0.3, 0.12, 0.72), 0.014, "steel", tube, 6)
	k._box(m, Vector3(0.2, 0.13, 0.012), Vector3(0, 0.22, 0.52), "paint", Color(0.88, 0.87, 0.83), Vector3(0.35, 0, 0), false)


# --- Tractor ----------------------------------------------------------------------

## Tractor: a Zetor 8011/8811-style farm tractor - the long red bonnet with a
## grille and weights in front, small front wheels on a beam axle, the big
## rear wheels with deep chevron treads under wide mudguards, the glazed
## safety cab with its white roof, the exhaust stack, the three-point hitch.
static func _tractor(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	var red := Color(0.58, 0.14, 0.1).lerp(Color(0.55, 0.42, 0.34), float(absi(hash(rng_seed * 3 + 1)) % 4) * 0.06)
	var cream := Color(0.82, 0.8, 0.74)
	var grey := Color(0.18, 0.18, 0.18)
	var zf := -1.55
	var zr := 0.85
	var rr := 0.75
	var ry := 0.81
	var fr := 0.44
	var fy := 0.46
	# engine, gearbox and the rear axle housings, the front beam axle
	k._box(m, Vector3(0.56, 0.4, 2.1), Vector3(0, 0.66, -1.1), "metal_dark")
	k._box(m, Vector3(0.62, 0.62, 1.1), Vector3(0, 0.74, 0.45), "metal_dark")
	k._box(m, Vector3(0.7, 0.5, 0.5), Vector3(0, 0.82, zr), "metal_dark")
	k._cyl(m, 0.13, 0.17, 1.3, Vector3(0, ry, zr), Vector3(0, 0, PI / 2), "metal_dark", null, 12)
	k._box(m, Vector3(1.45, 0.14, 0.16), Vector3(0, fy + 0.02, zf), "paint", grey)
	k._cyl(m, 0.08, 0.08, 0.3, Vector3(0, fy + 0.08, zf), Vector3(PI / 2, 0, 0), "metal_dark", null, 8)
	# the bonnet, its grille and lamps, the weights hung on the front
	_xbody(k, m, "civ_tr_bonnet", [-2.12, 0.86, -0.36, 0.86, -0.36, 1.64, -1.95, 1.58, -2.12, 1.46], -0.38, 0.38, 0.04, [], "paint", red, 8, [], ROLL_BOXY)
	VehicleFittings.grille(k, m, Vector3(0, 1.15, -2.15), Vector2(0.6, 0.5), Vector3(0, PI, 0), "paint", grey.lightened(0.15), 6)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.23, 1.4, -2.13), Vector3(0.14, 0.1, 0.05), -1.0, [Rect2(Vector2.ZERO, Vector2(0.11, 0.07))], Rect2(), "", Vector3.ZERO, "box", Vector3.ZERO, "paint", grey)
		# louvres along the bonnet sides
		for i in 5:
			k._box(m, Vector3(0.012, 0.03, 0.2), Vector3(s * 0.382, 1.3 - i * 0.07, -1.2), "plain", Color(0.07, 0.07, 0.07), Vector3.ZERO, false)
	k._box(m, Vector3(0.3, 0.1, 0.3), Vector3(0, 0.62, -2.2), "paint", grey)
	for i in 5:
		k._box(m, Vector3(0.82, 0.34, 0.045), Vector3(0, 0.78, -2.19 - i * 0.05), "paint", grey.lightened(0.05))
	k._box(m, Vector3(0.1, 0.12, 0.42), Vector3(0, 1.0, -2.3), "paint", grey)
	# wheels: small fronts under cycle wings, big rears with chevron lugs
	for s: float in [-1.0, 1.0]:
		k._wheel(m, Vector3(s * 0.72, fy, zf), fr, 0.2, "paint", red)
		_flare(k, m, "civ_trc_fw%d" % int(s), zf, fy, fr + 0.05, fr + 0.08, s * 0.72 - 0.13, s * 0.72 + 0.13, 0.5, PI - 0.3, "paint", red, 5)
		_rod(k, m, Vector3(s * 0.72, fy + 0.53, zf - 0.1), Vector3(s * 0.62, fy + 0.05, zf), 0.02, "paint", grey, 6)
		var w := k._wheel(m, Vector3(s * 0.84, ry, zr), rr, 0.44, "paint", red)
		for i in 22:
			var a := TAU * i / 22.0
			for side: float in [-1.0, 1.0]:
				var lug: Variant = k._add(w, Res.box(Vector3(0.24, 0.05, 0.07)), "rubber", null, Vector3(side * 0.11, sin(a) * (rr + 0.01), cos(a) * (rr + 0.01)))
				k._turn(lug, Basis(Vector3.RIGHT, -a) * Basis(Vector3.UP, side * 0.45))
		# the mudguards: a wide curved guard and its inner wall
		_flare(k, m, "civ_trc_rw%d" % int(s), zr, ry, rr + 0.1, rr + 0.13, s * 0.84 - 0.27, s * 0.84 + 0.27, 0.12, PI - 0.12, "paint", red, 8)
		var x0 := 0.58 if s > 0 else -0.62
		var half := []
		for i in 9:
			var a := lerpf(0.12, PI - 0.12, i / 8.0)
			half.append_array([zr + (rr + 0.12) * cos(a), ry + (rr + 0.12) * sin(a)])
		_xbody(k, m, "civ_trc_wall%d" % int(s), half, x0, x0 + 0.04, 0.012, [], "paint", red)
		_lamp(k, m, Vector3(0.08, 0.12, 0.05), Vector3(s * 1.0, 1.15, zr + 0.88), TAIL)
		_lamp(k, m, Vector3(0.08, 0.06, 0.05), Vector3(s * 1.0, 1.28, zr - 0.72), AMBER)
	# the cab: floor, posts, white roof, glass all round
	k._box(m, Vector3(1.3, 0.1, 1.6), Vector3(0, 1.2, 0.42), "paint", grey)
	var cx := 0.66
	var cz0 := -0.36
	var cz1 := 1.22
	var cy0 := 1.22
	var cy1 := 2.58
	for p: Vector2 in [Vector2(-cx, cz0), Vector2(cx, cz0), Vector2(-cx, cz1), Vector2(cx, cz1)]:
		k._box(m, Vector3(0.06, cy1 - cy0, 0.06), Vector3(p.x, (cy0 + cy1) * 0.5, p.y), "paint", grey)
	# The safety cab's big panes in their rubber glazing seals. On a working
	# tractor they're clear, one sheet of glass for the cab (see _clear_cab),
	# so the seat, the wheel and the console show through them as they do
	# across a field; the low panes by the feet and a wreck's stay dark.
	# (Opaque all round, under the white roof, the cab read as a fridge.)
	var sheet := []
	var big := [[Vector2(cx * 2.0 - 0.06, 0.92), Vector3(0, 2.12, cz0), Vector3.ZERO], [Vector2(cx * 2.0 - 0.06, 0.82), Vector3(0, 2.12, cz1), Vector3.ZERO]]
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.05, 0.05, cz1 - cz0), Vector3(s * cx, 1.7, (cz0 + cz1) * 0.5), "paint", grey)
		big.append([Vector2(cz1 - cz0 - 0.08, cy1 - 1.72), Vector3(s * cx, (1.72 + cy1) * 0.5, (cz0 + cz1) * 0.5), Vector3(0, PI / 2, 0)])
		if k.wreck:
			VehicleGlazing.rectangle(k, m, Vector2(0.34, 0.44), Vector3(s * cx, 1.47, cz0 + 0.2), Vector3(0, PI / 2, 0), false, null, 0.012)
		else:
			# (the low pane by the feet is the same clear glass: dark, it
			# was the one pane that showed, a grey tile low on the cab)
			big.append([Vector2(0.34, 0.44), Vector3(s * cx, 1.47, cz0 + 0.2), Vector3(0, PI / 2, 0)])
		VehicleDoors.pull(k, m, Vector3(s * (cx + 0.006), 1.9, 0.3), Vector3(s, 0, 0), Vector3.BACK, 0.14, 0.008, "plain_dark", TRIM)
		_mirror(k, m, s, Vector3(s * (cx + 0.02), 2.3, cz0), 0.22, Vector3(0.05, 0.22, 0.14), "plain_dark", TRIM)
		_lamp(k, m, Vector3(0.12, 0.08, 0.06), Vector3(s * 0.45, 2.62, cz1 + 0.12), HEAD)
	for b: Array in big:
		var size: Vector2 = b[0]
		if k.wreck:
			VehicleGlazing.rectangle(k, m, size, b[1], b[2], false, null, 0.012)
			continue
		# (a tractor cab's glazing rubbers are broad, 4 cm of black round
		# every pane: with clear glass they're what tells the eye there's a
		# pane there at all, where a thin seal left an open roll frame)
		var border := minf(0.04, minf(size.x, size.y) * 0.1)
		k._add(m, VehicleGlazing._frame(size, border, 0.012 + 0.02), "rubber", null, b[1], b[2], Vector3.ONE, false)
		# The doors' big panes are glazed glass with the sky's sheen down
		# them, as a cab's side glass shows from across a field: clear on
		# every face, the cab read as a bare roll cage from the side. The
		# windscreen, the rear screen and the low panes stay clear, so the
		# seat, the wheel and the console still show through the cab.
		if absf((b[2] as Vector3).y) > 0.1 and size.y > 0.6:
			k._add(m, VehicleGlazing._pane(size, 0.012), "glass", null, b[1], b[2], Vector3.ONE, false)
			continue
		sheet.append([VehicleGlazing._pane(size, 0.0), Transform3D(Basis.from_euler(b[2]), b[1])])
	if not sheet.is_empty():
		_clear_cab(k, m, [], "paint", grey, sheet)
		# The windscreen's and rear screen's tops are tinted against the sun,
		# a grey-green band under the roof that shows the glass's sheen, and
		# the windscreen's wiper is parked across its foot.
		for b: Array in [big[0], big[1]]:
			var size: Vector2 = b[0]
			var band := Vector2(size.x - 0.08, 0.2)
			# (a film on the inner face, just behind the clear sheet)
			var at: Vector3 = b[1] + Vector3(0, size.y * 0.5 - 0.04 - band.y * 0.5, 0.007 * signf((cz0 + cz1) * 0.5 - float((b[1] as Vector3).z)))
			k._box(m, Vector3(band.x, band.y, 0.006), at, "glass", Color(0.11, 0.15, 0.13), Vector3.ZERO, false)
		VehicleFittings.parked_wiper(k, m, Vector3(0.05, 1.76, cz0 - 0.014), 0.55, Vector3(0, 0, 0.12))
	k._box(m, Vector3(cx * 2.0, 0.05, 0.05), Vector3(0, 1.66, cz0), "paint", grey)
	k._box(m, Vector3(cx * 2.0, 0.42, 0.04), Vector3(0, 1.48, cz1), "paint", red)
	if k.wreck:
		k._add(m, VehicleModels.loft("civ_trc_roof", [-0.76, -0.5, 0.76, -0.5, 0.76, 1.34, -0.76, 1.34], [-0.7, -0.44, 0.7, -0.44, 0.7, 1.28, -0.7, 1.28], cy1, cy1 + 0.14, 0.03, 0.015), "paint", cream, Vector3.ZERO)
	else:
		# The roof is a moulded GRP canopy, its edge rolled down over the
		# cab and its top crowned, a shade off-white with sun and dust (a flat
		# white slab flared from the battle camera); its lining dark under it.
		_yloft(k, m, "civ_trc_roof", [[-0.76, -0.5, 0.76, -0.5, 0.76, 1.34, -0.76, 1.34], [-0.72, -0.46, 0.72, -0.46, 0.72, 1.3, -0.72, 1.3]], [cy1, cy1 + 0.14], 0.07, "paint", cream.darkened(0.06), Vector3.ZERO, 0.35)
		k._box(m, Vector3(cx * 2.0 - 0.04, 0.012, cz1 - cz0 - 0.04), Vector3(0, cy1 - 0.004, (cz0 + cz1) * 0.5), "plain_dark", Color(0.14, 0.14, 0.14), Vector3.ZERO, false)
		# the instrument console on the steering column, the hand throttle and
		# the gear and range levers by the seat, the floor's rubber mat
		VehicleCab.dashboard(k, m, Vector3(0.34, 0.22, 0.16), Vector3(0, 1.66, -0.2), "plain_dark", TRIM, Vector3(-0.45, 0, 0))
		for l: Vector3 in [Vector3(0.3, 0.42, 0.46), Vector3(0.36, 0.36, 0.56)]:
			_rod(k, m, Vector3(l.x, 1.26, l.z), Vector3(l.x + 0.02, 1.26 + l.y, l.z - 0.08), 0.01, "metal_dark", null, 5, false)
			k._add(m, Res.sphere(0.025, 6), "plain_dark", Color(0.6, 0.12, 0.08) if l.x < 0.33 else TRIM, Vector3(l.x + 0.02, 1.27 + l.y, l.z - 0.08), Vector3.ZERO, Vector3.ONE, false)
		k._box(m, Vector3(1.2, 0.01, 1.0), Vector3(0, 1.255, 0.2), "rubber", Color(0.07, 0.07, 0.07), Vector3.ZERO, false)
	k._box(m, Vector3(0.3, 0.03, 0.3), Vector3(0.2, cy1 + 0.15, 0.4), "paint", cream.darkened(0.1))
	VehicleFittings.light_bar(k, m, Vector3(-0.3, cy1 + 0.14, 0.0), Vector3.ZERO, [AMBER], "beacon", Vector3(0.05, 0.08, 0.05))
	# inside: the seat and the wheel
	VehicleCab.seat(k, m, Vector3(0, 1.62, 0.6), Vector3(0.45, 0.5, 0.42), Vector3.ZERO, Color(0.15, 0.15, 0.14), "plain")
	VehicleCab.steering_wheel(k, m, Vector3(0, 1.95, -0.05), 0.2, Vector3(0.5, 0, 0), "plain_dark", TRIM)
	_rod(k, m, Vector3(0, 1.95, -0.05), Vector3(0, 1.62, -0.32), 0.03, "plain_dark", TRIM, 6)
	# exhaust stack with its silencer and rain cap, the air intake stack with
	# its pre-cleaner
	VehicleFittings.exhaust(k, m, Vector3(0.22, 1.575, -0.62), Vector3.UP, 1.25, 0.06)
	VehicleFittings.silencer(k, m, Vector3(0.22, 1.95, -0.62), Vector3(0.16, 0.45, 0.16), "metal_dark")
	k._box(m, Vector3(0.14, 0.012, 0.14), Vector3(0.22, 2.84, -0.6), "metal_dark", null, Vector3(0.4, 0, 0))
	VehicleFittings.air_cleaner(k, m, Vector3(-0.22, 1.88, -0.62), 0.05, 0.5, "paint", grey, Vector2(0.08, 0.1))
	# steps on the left, the three-point hitch and the PTO at the back
	for y: float in [0.62, 0.92]:
		VehicleFrames.step(k, m, Vector3(-0.52, y, -0.15), Vector2(0.24, 0.2), Vector3.ZERO, "paint", grey)
	# (both treads hung from the cab floor on a pair of flat straps down their
	# outer end, as a tractor's boarding steps are: alone they floated off the
	# gearbox)
	for z: float in [-0.23, -0.07]:
		_strut(k, m, Vector3(-0.635, 0.6, z), Vector3(-0.635, 1.17, z), 0.03, 0.012, "paint", grey, false)
	for s: float in [-1.0, 1.0]:
		_rod(k, m, Vector3(s * 0.3, 0.55, zr + 0.1), Vector3(s * 0.42, 0.48, zr + 0.95), 0.03, "paint", grey, 6)
		_rod(k, m, Vector3(s * 0.32, 1.05, zr + 0.2), Vector3(s * 0.4, 0.55, zr + 0.6), 0.02, "paint", grey, 6)
	_rod(k, m, Vector3(0, 1.06, zr + 0.25), Vector3(0, 0.95, zr + 0.9), 0.035, "paint", grey, 6)
	k._cyl(m, 0.035, 0.035, 0.18, Vector3(0, 0.62, zr + 0.35), Vector3(PI / 2, 0, 0), "steel", null, 8)
	k._box(m, Vector3(0.3, 0.06, 0.4), Vector3(0, 0.5, zr + 0.4), "paint", grey)
	_plate(k, m, Vector3(0, 1.3, cz1 + 0.04), true, 0.34)


# --- ED-1 -------------------------------------------------------------------------

## ED-1: a small tracked EOD robot, PackBot / Talon-like - a low hull between
## two rubber tracks with flippers at the front, a folding two-link arm on a
## turntable carrying the sensor head and its gripper, whip antennas.
static func _ed1(k: VehicleModels, team: int) -> void:
	var m := k.root
	var col := Color(0.33, 0.35, 0.27) if team == 0 else (Color(0.5, 0.46, 0.36) if team == 1 else Color(0.42, 0.43, 0.42))
	var dark := Color(0.12, 0.12, 0.12)
	_xbody(k, m, "civ_ed1_hull", [-0.36, 0.06, 0.32, 0.06, 0.38, 0.12, 0.36, 0.23, -0.32, 0.23, -0.38, 0.15], -0.19, 0.19, 0.015, [], "paint", col)
	k._box(m, Vector3(0.3, 0.012, 0.4), Vector3(0, 0.236, 0.02), "plain", dark, Vector3.ZERO, false)
	var tp := PackedVector2Array([Vector2(-0.43, 0.11), Vector2(-0.37, 0.008), Vector2(0.37, 0.008), Vector2(0.43, 0.11), Vector2(0.38, 0.2), Vector2(-0.38, 0.2)])
	for s: float in [-1.0, 1.0]:
		VehicleTracks.shoes(k, m, s * 0.25, 0.11, tp, 0.012, 0.035)
		for z: float in [-0.33, 0.33]:
			k._wheel(m, Vector3(s * 0.31, 0.1, z), 0.085, 0.02, "paint", col.darkened(0.2))
		for z: float in [-0.15, 0.0, 0.15]:
			k._wheel(m, Vector3(s * 0.31, 0.07, z), 0.05, 0.016, "gunmetal_w")
		# the flippers, swung forward and up off the front sprockets
		var fp := k._pivot(m, Vector3(s * 0.34, 0.1, -0.33))
		fp.rotation.x = 0.35
		VehicleTracks.shoes(k, fp, 0.0, 0.06, PackedVector2Array([Vector2(0, -0.085), Vector2(-0.2, -0.05), Vector2(-0.24, 0), Vector2(-0.2, 0.05), Vector2(0, 0.085), Vector2(0.07, 0)]), 0.012, 0.035)
		k._cyl(fp, 0.04, 0.04, 0.07, Vector3.ZERO, Vector3(0, 0, PI / 2), "paint", col.darkened(0.2), 10)
		# carry handles on the hull sides
		_bent(k, m, [Vector3(s * 0.19, 0.18, -0.1), Vector3(s * 0.2, 0.26, -0.08), Vector3(s * 0.2, 0.26, 0.08), Vector3(s * 0.19, 0.18, 0.1)], 0.01, "plain", dark, 6)
		_lamp(k, m, Vector3(0.05, 0.03, 0.02), Vector3(s * 0.12, 0.2, -0.375), HEAD, Vector3(0.6, 0, 0))
		_rod(k, m, Vector3(s * 0.14, 0.24, 0.3), Vector3(s * 0.15, 0.62, 0.32), 0.004, "plain", dark, 4, false)
		k._cyl(m, 0.012, 0.014, 0.05, Vector3(s * 0.14, 0.26, 0.3), Vector3.ZERO, "plain", dark, 6)
	# the payload box at the back
	k._box(m, Vector3(0.26, 0.08, 0.16), Vector3(0, 0.27, 0.22), "paint", col.darkened(0.1))
	k._box(m, Vector3(0.1, 0.02, 0.04), Vector3(0, 0.32, 0.22), "plain", dark, Vector3.ZERO, false)
	# the arm, folded: turntable, shoulder, upper arm back, forearm forward
	k._cyl(m, 0.07, 0.075, 0.04, Vector3(0, 0.255, -0.06), Vector3.ZERO, "plain", dark, 14)
	k._box(m, Vector3(0.1, 0.08, 0.1), Vector3(0, 0.3, -0.06), "paint", col)
	var sh := Vector3(0, 0.32, -0.06)
	var el := Vector3(0, 0.38, 0.24)
	var wr := Vector3(0, 0.44, -0.12)
	_strut(k, m, sh, el, 0.06, 0.05, "paint", col)
	k._cyl(m, 0.035, 0.035, 0.1, el, Vector3(0, 0, PI / 2), "plain", dark, 10)
	k._cyl(m, 0.035, 0.035, 0.1, sh, Vector3(0, 0, PI / 2), "plain", dark, 10)
	_strut(k, m, el + Vector3(0.0, 0.02, 0), wr, 0.05, 0.04, "paint", col)
	_rod(k, m, sh + Vector3(0.04, 0.02, 0), el + Vector3(0.04, 0.03, 0), 0.008, "plain", dark, 4, false)
	# the sensor head: cameras and a light, the gripper's jaws under it
	k._box(m, Vector3(0.14, 0.08, 0.12), wr + Vector3(0, 0.04, -0.03), "paint", col.darkened(0.15))
	for x: float in [-0.035, 0.035]:
		k._cyl(m, 0.022, 0.022, 0.03, wr + Vector3(x, 0.05, -0.095), Vector3(PI / 2, 0, 0), "glass", null, 10, false)
	_lamp(k, m, Vector3(0.04, 0.02, 0.02), wr + Vector3(0, 0.02, -0.095), HEAD)
	k._box(m, Vector3(0.04, 0.03, 0.06), wr + Vector3(0, 0.1, -0.02), "plain", dark)
	for x: float in [-0.025, 0.025]:
		k._box(m, Vector3(0.012, 0.07, 0.03), wr + Vector3(x, -0.03, -0.06), "gunmetal_w", null, Vector3(0.3, 0, 0), false)
	k._team_mark(m, team, Vector3(0.0, 0.237, -0.22), Vector3(0.14, 0.01, 0.08))
