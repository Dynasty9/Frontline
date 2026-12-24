class_name VmHeli
extends RefCounted
## Procedural models: helicopters and rotary drones.
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys must be unique per shape).
##
## Fuselages are Hulls: convex sections lofted along Z, with windows, doors,
## seams and livery laid on them as patches that follow the facets. Rotors,
## tail rotors, fantails, skids and the weapons are shared helpers below.
##
## Each model's builder has a file of its own (VmLittleBird, VmGhostHawk,
## VmHuron, VmBlackfoot, VmMohawk, VmHellcat, VmKajman, VmOrca, VmTaru,
## VmFalcon, VmRotaryDrones); this one picks the builder by key and keeps the
## parts they share.

## Every model key this file builds (the Field Manual's model pages list them).
const KEYS: Array[String] = ["pawnee", "hummingbird", "m900", "ghosthawk", "ghosthawk_stub", "huron", "blackfoot",
	"mohawk", "hellcat", "kajman", "orca", "orca_armed", "taru", "falcon", "darter", "utility_drone", "demining_drone"]

const NATO_BLACK := Color(0.2, 0.21, 0.22)
const NATO_GREY := Color(0.42, 0.45, 0.48)
const CSAT_SAND := Color(0.47, 0.44, 0.38)
const AAF_GREEN := Color(0.36, 0.39, 0.28)
## The sheen of a helicopter's clear cockpit glass (VmPlane.clear_glass):
## a dark grey, so the cockpit behind it reads near black with the crew's
## helmets the light shapes in it, as real glazing over a dark cockpit does
## (the jets' grey-blue laid a pale haze over everything seen through the
## flat panes from the side).
const PIT_GLASS := Color(0.17, 0.19, 0.21)


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"pawnee":
			VmLittleBird.build(k, team, rng_seed, 1)
		"hummingbird":
			VmLittleBird.build(k, team, rng_seed, 0)
		"m900":
			VmLittleBird.build(k, team, rng_seed, 2)
		"ghosthawk":
			VmGhostHawk.build(k, team, false)
		"ghosthawk_stub":
			VmGhostHawk.build(k, team, true)
		"huron":
			VmHuron.build(k, team)
		"blackfoot":
			VmBlackfoot.build(k, team)
		"mohawk":
			VmMohawk.build(k, team)
		"hellcat":
			VmHellcat.build(k, team)
		"kajman":
			VmKajman.build(k, team)
		"orca":
			VmOrca.build(k, team, false)
		"orca_armed":
			VmOrca.build(k, team, true)
		"taru":
			VmTaru.build(k, team)
		"falcon":
			VmFalcon.build(k, team)
		"darter":
			VmRotaryDrones.darter(k, team)
		"utility_drone":
			VmRotaryDrones.hexa(k, team, false)
		"demining_drone":
			VmRotaryDrones.hexa(k, team, true)
		_:
			return false
	return true


# --- hulls -----------------------------------------------------------------------

## A lofted fuselage. Stations [z, cy, rx, ry_top, ry_bottom, top_scale,
## bottom_scale] run front to back; each is a convex superellipse section of n
## points round (0, cy): p = 2 an ellipse, larger boxier; top/bottom_scale
## narrow the roof or the belly. n = 6 with phase 0 gives the chined, faceted
## section of a stealth airframe. Vertex t = 0 is the right flank at cy,
## t = n / 4 the roof, n / 2 the left flank, 3n / 4 the belly; fractional t
## lies on the facet between two vertices.
class Hull:
	extends RefCounted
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

	## A ring at every station, front to back, each pushed out by grow: the
	## hull's cross-sections, ready to loft (mesh, VehicleAircraft.cowling).
	func sections(grow := 0.0) -> Array:
		var out := []
		for s: Array in st:
			out.append(ring(float(s[0]), grow))
		return out

	func mesh(key: String, grow := 0.0) -> ArrayMesh:
		return VehicleModels.solid(sections(grow), key)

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


## The hull as a solid.
## `joins`: the panel joints' stations (z), where the hull's own every other
## station would fall wrongly (a nose given extra stations to round it).
static func _hull(k: VehicleModels, p: Node3D, h: Hull, key: String, mat: String, col: Variant = null, grow := 0.0, joins: Array = []) -> Variant:
	var mesh := h.mesh(key, grow)
	if h.n >= 10:
		mesh = VehicleBody.skin(mesh, key)
	var part: Variant = k._add(p, mesh, mat, col, Vector3.ZERO)
	if key.ends_with("_body") and h.n >= 10:
		# Panel joins follow the authored skin; glazing sits above them, so
		# seams cannot cut across a cockpit pane or change the hull outline.
		var zs: Array = joins.duplicate()
		if zs.is_empty():
			for station in range(2, h.st.size() - 2, 2):
				zs.append(float(h.st[station][0]))
		for z: float in zs:
			if float(h.at(z)[2]) < 0.35:
				continue
			var points: Array = []
			for t in h.n + 1:
				points.append(h.pt(z, float(t), grow + 0.006))
			VehicleBody.seam(k, p, points)
			for t: float in [0.15, 0.85, 1.15, 1.85]:
				var slot := t * h.n * 0.5
				var point := h.pt(z + 0.045, slot, grow + 0.012)
				var normal := (h.pt(z + 0.045, slot, grow + 0.022) - point).normalized()
				VehicleBody.fastener(k, p, point, normal)
	return part


## A patch on the hull, on the right (sx 1), the left (-1) or both (0).
static func _patch(k: VehicleModels, p: Node3D, h: Hull, key: String, z0: float, z1: float, t0: float, t1: float, mat: String, col: Variant = null, grow := 0.012, depth := 0.03, sx := 0.0) -> void:
	for s: float in ([1.0, -1.0] if sx == 0.0 else [sx]):
		if mat == "glass":
			_pane(k, p, h, key, z0, z1, t0, t1, col, grow, depth, s)
			continue
		var pkey := "%s%s" % [key, "r" if s > 0.0 else "l"]
		var mesh := h.patch(pkey, z0, z1, t0, t1, grow, depth, s)
		# (on a round hull a panel follows the skin's curve, shaded as smoothly
		# as the skin under it: flat-shaded, a livery top or a door panel showed
		# every facet as a stripe of sunlight from above, and the boom read as
		# an octagonal pipe; its cut edges keep their crease; wrecks are drawn
		# as they were)
		if h.n >= 10 and not k.wreck:
			mesh = VehicleBody.skin(mesh, pkey)
		var mi: Variant = k._add(p, mesh, mat, col, Vector3.ZERO)
		k._unshadow(mi)


## One pane of glass laid on the hull between z0..z1 and t0..t1 on one side
## (sx 1 or -1), in its rubber seal: the glass part (VmPlane.cockpit clears
## it over a crew).
static func _pane(k: VehicleModels, p: Node3D, h: Hull, key: String, z0: float, z1: float, t0: float, t1: float, col: Variant = null, grow := 0.012, depth := 0.03, sx := 1.0) -> Variant:
	var pkey := "%s%s" % [key, "r" if sx > 0.0 else "l"]
	var mesh := h.patch(pkey, z0, z1, t0, t1, grow, depth, sx)
	# (on a round hull the pane is curved glass, its reflection sliding
	# smoothly over it as the skin's light does, not broken at every facet)
	if h.n >= 10 and not k.wreck:
		mesh = VehicleBody.skin(mesh, pkey)
	return VehicleGlazing.polygon(k, p, _skin(h, z0, z1, t0, t1, sx), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), false, col, 0.012, 2, grow, mesh)


## The six-sided hull `h` with its roof sunk between z0 and z1 to make room
## for a cockpit under a glass canopy laid on h: the upper flanks stop a
## fraction `keep` of the way up their facet (along it, so they stay where
## the glass's sills sit on them) and a flat floor joins them, with a step
## down at either end (the cockpit's bulkheads). For a hexagonal (n 6,
## phase 0) round section (p 2) with an unscaled top, as the Comanche's.
## `round`: a section of eight or more points (the Little Bird's egg, the
## Ghost Hawk's faceted nose), whose roof only comes down: its widest points
## stay where they are, so the sills under the glass keep the hull's line.
static func _sunk(h: Hull, z0: float, z1: float, keep: float, rounded := false) -> Hull:
	var lowered := func(z: float) -> Array:
		var q := h.at(z)
		q[0] = z
		q[3] = float(q[3]) * keep
		if rounded:
			return q
		# (the facet's top corner, at 60 degrees, pulled along the facet
		# toward its foot: its x is widened back by the top scale)
		q[5] = 1.0 + (1.0 - keep) / sin(PI / 3.0)
		return q
	# [z, sunk] for each station: the hull's own, and a pair either side of
	# each step
	var marks: Array = [[z0 - 0.01, false], [z0 + 0.01, true], [z1 - 0.01, true], [z1 + 0.01, false]]
	for s: Array in h.st:
		var z: float = s[0]
		if z < z0 - 0.011 or z > z1 + 0.011:
			marks.append([z, false])
		elif z > z0 + 0.011 and z < z1 - 0.011:
			marks.append([z, true])
	marks.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var st: Array = []
	for mk: Array in marks:
		st.append(lowered.call(float(mk[0])) if mk[1] else h.at(float(mk[0])))
	return Hull.new(st, h.n, h.p, h.ph)


## A two-pilot flight deck under the clear windscreen `ws`, the pilots side
## by side as a utility helicopter's sit: VmPlane.cockpit for the right seat
## through the stations `cst` (their x the right seat's) and for the left
## through their mirror, each pilot's seat at z `seat`. The hull under the
## windscreen must be sunk (`_sunk`) for them to show.
static func _pilots(k: VehicleModels, p: Node3D, key: String, ws: Variant, cst: Array, seat: float) -> void:
	for s: float in [1.0, -1.0]:
		var st: Array = []
		for q: Array in cst:
			var o := q.duplicate()
			o[7] = float(o[7]) * s
			st.append(o)
		VmPlane.cockpit(k, p, key + ("r" if s > 0.0 else "l"), st, ws, [seat], PIT_GLASS, 0.4, Color(0.3, 0.31, 0.28), Color(0.4, 0.42, 0.33), false, false)
	_pedestal(k, p, cst, seat)


## The middle of a flight deck whose two pilots VmPlane.cockpit seats side
## by side (the right seat's stations `cst`, his seat at z `seat`, the tub's
## `floor` as cockpit's): the instrument panel's centre under the
## glareshield, which runs on across from one pilot's coaming to the
## other's, and the centre console (radios, navigation, engine controls)
## standing between their knees back to their seats, as every two-pilot
## helicopter's is; without them the two sat at two separate desks. Both are
## dark mouldings seen only through the glass, so they cast no shadow, and
## their sizes are snapped so few new meshes are cut. Wrecks have neither.
static func _pedestal(k: VehicleModels, p: Node3D, cst: Array, seat: float, floor_v := 0.4) -> void:
	if k.wreck or k.burnt:
		return
	var zc := maxf(seat - 0.62, float(cst[0][0]) + 0.22)
	var qc: Array = VmPlane.st_at(cst, zc)
	var hh := float(qc[3])
	var yt := float(qc[1]) + clampf(hh * 0.55, hh * floor_v + 0.04, hh - 0.1)
	var gap := maxf(float(qc[7]) - float(qc[2]) * 0.55, 0.05)
	k._add(p, BevelMesh.rolled(Vector3(snappedf(gap * 2.0 + 0.04, 0.05), 0.09, 0.28), 0.03), "plain_dark", Color(0.06, 0.065, 0.07), Vector3(0, yt - 0.045, zc), Vector3.ZERO, Vector3.ONE, false)
	var qs: Array = VmPlane.st_at(cst, seat - 0.2)
	var y_t := float(qs[1]) + float(qs[3]) * floor_v
	var z0 := zc + 0.1
	var z1 := seat + 0.05
	k._add(p, VehicleEquipment._plate(Vector3(0.24, 0.16, snappedf(z1 - z0, 0.05))), "plain_dark", Color(0.13, 0.135, 0.14), Vector3(0, y_t - 0.02, (z0 + z1) * 0.5), Vector3.ZERO, Vector3.ONE, false)


## The hull's skin between z0..z1 and t0..t1 as a surface (q.x along z, q.y
## across t), mirrored to the left for sx -1, facing out of its middle.
static func _skin(h: Hull, z0: float, z1: float, t0: float, t1: float, sx: float) -> VehicleSurface:
	var mid := h.pt((z0 + z1) * 0.5, (t0 + t1) * 0.5)
	var out := h.pt((z0 + z1) * 0.5, (t0 + t1) * 0.5, 0.01) - mid
	return VehicleSurface.new(func(q: Vector2) -> Vector3:
		var v := h.pt(lerpf(z0, z1, q.x), lerpf(t0, t1, q.y))
		return Vector3(v.x * sx, v.y, v.z), Vector3(out.x * sx, out.y, out.z))


## A sliding door's rail laid along the hull between z0..z1 and t0..t1, on the
## right (sx 1), the left (-1) or both (0): its flanges stand grow proud of
## the skin and it is seated depth into it.
static func _door_rail(k: VehicleModels, p: Node3D, h: Hull, z0: float, z1: float, t0: float, t1: float, grow := 0.012, depth := 0.03, sx := 0.0) -> void:
	for s: float in ([1.0, -1.0] if sx == 0.0 else [sx]):
		VehicleDoors.slide_rail(k, p, _skin(h, z0, z1, t0, t1, s), z1 - z0, grow, depth)


## An open cabin doorway on the hull between z0..z1 and t0..t1, on the right
## (sx 1), the left (-1) or both (0): the cabin dark beyond it, the floor's
## worn edge at the sill (t0..floor_t) catching the light, and `seats` troop
## seats facing out of it, as a Black Hawk's or a Chinook's are: each an
## aluminium tube frame standing from the floor to the cabin roof with a
## webbing pan (pan.x..pan.y) and back (pan.y..pan.z) slung between its rails.
## The fuselage is a solid, so the cabin is laid on its skin a few millimetres
## apart, back to front, which from the battle camera reads as a room behind
## the door. The seats' webbing is kit-seeded: a crew re-slings a torn seat in
## whatever webbing the depot has. Wrecks keep their doors shut. `dark` is
## the cabin's lining as it shows in the doorway's shade.
static func _cabin(k: VehicleModels, p: Node3D, h: Hull, key: String, z0: float, z1: float, t0: float, t1: float, floor_t: float, pan: Vector3, seats: int, web: Color, sx := 0.0, dark := Color(0.05, 0.05, 0.055)) -> void:
	_patch(k, p, h, key + "_dark", z0, z1, t0, t1, "plain_dark", dark, 0.006, 0.02, sx)
	if floor_t > t0:
		_patch(k, p, h, key + "_floor", z0, z1, t0, floor_t, "nonslip", Color(0.2, 0.205, 0.2), 0.009, 0.02, sx)
	var pitch := (z1 - z0) / float(seats)
	var half := minf(0.22, pitch * 0.5 - 0.03)
	var alloy := Color(0.5, 0.52, 0.53)
	for s: float in ([1.0, -1.0] if sx == 0.0 else [sx]):
		for i in seats:
			var zc := z0 + pitch * (float(i) + 0.5)
			var tag := "%s_s%d%s" % [key, i, "r" if s > 0.0 else "l"]
			var c := web
			var rng := VehicleCargo.kit(k, p, h.pt(zc, pan.y), 61 + i)
			if rng != null:
				c = VehicleCargo.kit_colour(rng, web, VehicleCargo.KIT_STRAP, 0.7)
			_patch(k, p, h, tag + "b", zc - half, zc + half, pan.y, pan.z, "webbing", c, 0.012, 0.02, s)
			_patch(k, p, h, tag + "p", zc - half, zc + half, pan.x, pan.y - 0.03, "webbing", c.lightened(0.12), 0.013, 0.02, s)
			for e: float in [-1.0, 1.0]:
				var ze := zc + e * (half + 0.012)
				_patch(k, p, h, tag + ("u" if e > 0.0 else "v"), ze - 0.016, ze + 0.016, floor_t, t1 - 0.02, "steel", alloy, 0.016, 0.02, s)
			_patch(k, p, h, tag + "t", zc - half - 0.03, zc + half + 0.03, pan.z, pan.z + 0.05, "steel", alloy, 0.016, 0.02, s)


## The windscreen wipers on a nose windscreen (the patch over the hull's
## z0..z1 and t0..t1, one pane across the nose, its foot at z0): at each
## fraction `at` across it a dark arm parked up the glass from its pivot cap
## at the foot, leaning in a little toward the middle, the rubber blade along
## its outer part, all standing just proud of the pane. Every helicopter's
## windscreen has them, and they give the glass its scale. Wrecks are left as
## they were.
static func _wipers(k: VehicleModels, p: Node3D, h: Hull, z0: float, z1: float, t0: float, t1: float, at := [0.36, 0.64], reach := 0.72) -> void:
	if k.wreck or k.burnt:
		return
	var pane := _skin(h, z0, z1, t0, t1, 1.0)
	for u: float in at:
		var lean := 0.05 * signf(0.5 - u)
		var a := pane.point(Vector2(0.07, u), 0.032)
		var b := pane.point(Vector2(reach, u + lean), 0.032)
		VehicleFrames.beam(k, p, a, b, 0.016, 0.01, "metal_dark", null, false)
		VehicleFrames.beam(k, p, pane.point(Vector2(lerpf(0.07, reach, 0.3), u + lean * 0.3), 0.02), pane.point(Vector2(reach - 0.02, u + lean), 0.02), 0.012, 0.014, "rubber", null, false)
		k._add(p, Res.sphere(0.022, 6), "metal_dark", null, a, Vector3.ZERO, Vector3.ONE, false)


## A tailplane (or a small wing) spanning the centreline, mirrored: airfoil
## sections from the root's leading edge `le` (chord `chord`, `depth` thick)
## out `span` to a tip `tip_chord` long, its leading edge swept back `sweep`
## there. A real stabiliser is a rounded-nosed aerofoil that tapers to its
## tips, not a plank: from above its nose rolls the light and its planform
## narrows. `free` rounds off a tip with nothing on it (no endplate fin);
## `both` false builds only the right half (a tailplane on one side of a
## pylon, its root at le.x).
static func _tailplane(k: VehicleModels, p: Node3D, le: Vector3, chord: float, tip_chord: float, span: float, depth: float, mat: String, col: Variant = null, sweep := 0.0, free := false, both := true) -> void:
	var tip_depth := depth * tip_chord / chord
	var stations: Array = [[le, chord, depth], [le + Vector3(span, 0, sweep), tip_chord, tip_depth]]
	if free:
		# the tip cap: the chord pulled in from both edges over a few centimetres
		stations.append([le + Vector3(span + tip_chord * 0.12, 0, sweep + tip_chord * 0.12), tip_chord * 0.72, tip_depth * 0.6])
	VehicleAirfoils.surface(k, p, stations, mat, col, [], both)


## The flat top of a fairing (the loft's top ring `outline`, x, z pairs, at
## height y, its edge chamfered `inset` back) as a real cowling's looks from
## above: the panels a mechanic lifts off to reach the gearbox and engines,
## split by dark joints at each z in `splits` and round the edge, and the
## panels numbered in `odd` (front to back) a shade darker - a cowling
## refitted from another airframe or touched up on its own, the patchwork
## every service helicopter wears. Paint (no silhouette, a few triangles),
## in the skin's own finish so camouflage carries on under it. `x` moves the
## outline across (an engine's cowling beside the centreline).
static func _cowl_top(k: VehicleModels, p: Node3D, outline: Array, y: float, inset: float, splits: Array, odd: Array, mat: String, col: Variant = null, x := 0.0) -> void:
	var placed := VehicleModels._v2(outline)
	for i in placed.size():
		placed[i] = placed[i] + Vector2(x, 0)
	var shrunk := Geometry2D.offset_polygon(placed, -(inset + 0.025))
	if shrunk.is_empty():
		return
	var top: PackedVector2Array = shrunk[0]
	var z0 := INF
	var z1 := -INF
	for q in top:
		z0 = minf(z0, q.y)
		z1 = maxf(z1, q.y)
	# (the paint face's metres: q.x runs aft along z, q.y out along x)
	var joints: Array = []
	var ring: Array = []
	for q in top:
		ring.append(Vector2(q.y, q.x))
	ring.append(ring[0])
	joints.append(ring)
	var bounds: Array = [z0]
	for z: float in splits:
		bounds.append(z)
		for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(-9, z), Vector2(9, z)]), top):
			var cut: PackedVector2Array = seg
			joints.append([Vector2(cut[0].y, cut[0].x), Vector2(cut[cut.size() - 1].y, cut[cut.size() - 1].x)])
	bounds.append(z1)
	var shade := PackedVector2Array()
	for i: int in odd:
		var slab := PackedVector2Array([Vector2(-9, bounds[i]), Vector2(9, bounds[i]), Vector2(9, bounds[i + 1]), Vector2(-9, bounds[i + 1])])
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(top, slab):
			var swapped := PackedVector2Array()
			for q in piece:
				swapped.append(Vector2(q.y, q.x))
			shade.append_array(VehicleAircraft._fill(swapped))
	var base: Color = col if col is Color else MaterialPresets.of(mat).get("col_a", Color(0.5, 0.5, 0.5))
	var layers: Array = []
	if shade.size() >= 3:
		layers.append([shade, Color(base.r * 0.8, base.g * 0.8, base.b * 0.8), mat])
	layers.append([VehicleAircraft.lines(joints, 0.022), Color(base.r * 0.5, base.g * 0.5, base.b * 0.5), mat])
	VehicleAircraft.paint(k, p, VehicleAircraft.face(Vector3(0, y, 0), Vector3.UP, Vector3.BACK), layers, mat)


## The skirt under a roof fairing: its bottom outline (x, z pairs at y0, moved
## `x` across) carried down `drop` onto the hull's curved roof. A real
## fairing's flanks are fastened down to the skin round its whole edge; a
## loft standing on the roof's crown leaves daylight under its overhanging
## sides, 10-40 cm of it, that the battle camera sees as a dark slot. Where
## the outline overhangs the hull's narrowing flank, the skirt's foot is
## pulled in onto the flank, so it slopes down into the side like a cowling's
## lower panel instead of hanging in the air.
static func _skirt(k: VehicleModels, p: Node3D, h: Hull, key: String, outline: Array, y0: float, drop: float, mat: String, col: Variant = null, x := 0.0) -> void:
	var flank := _flank_skin(h, 1.0)
	var foot := PackedVector3Array()
	var head := PackedVector3Array()
	for i in range(0, outline.size(), 2):
		var px: float = float(outline[i]) + x
		var pz: float = outline[i + 1]
		var yb := y0 - drop
		var w: float = (flank.call(Vector3(0, yb, pz)) as Vector3).x - 0.03
		foot.append(Vector3(signf(px) * minf(absf(px), w), yb, pz))
		head.append(Vector3(px, y0, pz))
	k._add(p, VehicleModels.solid([foot, head], key), mat, col, Vector3.ZERO)


## Which of `count` cowling panels (front to back) are off-shade on this
## airframe: drawn from its seed, so two of a kind side by side wear
## different patchworks; scenery and wrecks (seed -1) share one.
static func _patchwork(k: VehicleModels, count: int, salt: int) -> Array:
	var bits: int = 0b0101 if k.kit_seed < 0 else hash([k.kit_seed, salt])
	var out: Array = []
	for i in count:
		if (bits >> i) & 1:
			out.append(i)
	if out.size() == count:
		out.pop_back()  # (all of them refitted is one paint again)
	return out


## A cylinder from a to b (radius ra at a, rb at b).
static func _tube(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, ra: float, mat: String, col: Variant = null, segs := 8, rb := -1.0, shadow := true) -> Variant:
	return VehicleFrames.tube(k, p, a, b, ra, mat, col, segs, shadow, rb)


## A tube along a polyline.
static func _path(k: VehicleModels, p: Node3D, pts: Array, r: float, mat: String, col: Variant = null, segs := 8) -> void:
	VehicleFrames.path(k, p, pts, r, mat, col, segs)


## A box in a rotated frame (base, about origin) without a pivot node of its
## own, so it merges with the rest of its parent: blades round a hub.
static func _rbox(k: VehicleModels, p: Node3D, base: Basis, s: Vector3, lpos: Vector3, mat: String, col: Variant = null, lrot := Vector3.ZERO, shadow := true, origin := Vector3.ZERO) -> Variant:
	return k._box(p, s, origin + base * lpos, mat, col, (base * Basis.from_euler(lrot)).get_euler(), shadow)


## [material, colour] for an airframe: CSAT (team 1) gets sand (or its hex
## camouflage), everyone else the given paint.
static func _air(team: int, col: Color, hex := false) -> Array:
	if team == 1:
		return ["camo_tank_rebel", null] if hex else ["aircraft", CSAT_SAND]
	return ["aircraft", col]


# --- paint: insignia, numbers, soot ------------------------------------------------

## The national insignia a helicopter flies under: CSAT's red star for team 1,
## the AAF's roundel on its own types, otherwise the US low-visibility star.
static func _insignia_style(team: int, aaf := false) -> int:
	if team == 1:
		return VehicleAircraft.INSIGNIA_STAR
	return VehicleAircraft.INSIGNIA_ROUNDEL if aaf else VehicleAircraft.INSIGNIA_US


## A hull's flank on the right (side 1) or left (-1): a point moved across
## onto the facets at its station and height, found by halving the section
## between the belly and the roof (its height climbs steadily between them).
static func _flank_skin(h: Hull, side: float) -> Callable:
	var lo0 := (-PI / 2 - h.ph) * float(h.n) / TAU + 0.01
	var hi0 := (PI / 2 - h.ph) * float(h.n) / TAU - 0.01
	return func(q: Vector3) -> Vector3:
		var lo := lo0
		var hi := hi0
		for i in 18:
			var mid := (lo + hi) * 0.5
			if h.pt(q.z, mid).y < q.y:
				lo = mid
			else:
				hi = mid
		var v := h.pt(q.z, (lo + hi) * 0.5)
		return Vector3(v.x * side, v.y, q.z)


## A hull's roof: a point moved down onto the facets at its station and x,
## found by halving the section between its two flanks.
static func _roof_skin(h: Hull) -> Callable:
	var a0 := -h.ph * float(h.n) / TAU
	var a1 := (PI - h.ph) * float(h.n) / TAU
	return func(q: Vector3) -> Vector3:
		var lo := a0
		var hi := a1
		for i in 18:
			var mid := (lo + hi) * 0.5
			if h.pt(q.z, mid).x > q.x:
				lo = mid
			else:
				hi = mid
		return h.pt(q.z, (lo + hi) * 0.5)


## A tapered tube's skin (a tail boom from a, radius ra, to b, rb): a point
## moved straight out from the axis onto it.
static func _tube_skin(a: Vector3, b: Vector3, ra: float, rb: float) -> Callable:
	return func(q: Vector3) -> Vector3:
		var ax := b - a
		var f := clampf((q - a).dot(ax) / ax.length_squared(), 0.0, 1.0)
		var c := a + ax * f
		var out := q - c - ax.normalized() * (q - c).dot(ax.normalized())
		return c + out.normalized() * lerpf(ra, rb, f)


## Paint (VehicleAircraft layers) on both flanks of a hull, or one (sx 1
## right, -1 left), centred at station z, height y, reading toward the nose;
## `divisions` splits big triangles to follow the hull's curve (lettering
## comes in pieces already).
static func _flank_paint(k: VehicleModels, p: Node3D, h: Hull, z: float, y: float, layers: Array, sx := 0.0, divisions := 2) -> void:
	for sd: float in ([1.0, -1.0] if sx == 0.0 else [sx]):
		VehicleAircraft.paint(k, p, VehicleAircraft.face(Vector3(sd, y, z), Vector3(sd, 0, 0), Vector3(0, 0, -sd), _flank_skin(h, sd)), layers, "aircraft", divisions, 0.006)


## Paint on both faces of a flat fin or pylon (extruded across x, its faces
## at x = ±half) centred at station z, height y.
static func _fin_paint(k: VehicleModels, p: Node3D, half: float, z: float, y: float, layers: Array, x := 0.0) -> void:
	for sd: float in [-1.0, 1.0]:
		VehicleAircraft.paint(k, p, VehicleAircraft.face(Vector3(x + sd * half, y, z), Vector3(sd, 0, 0), Vector3(0, 0, -sd)), layers)


## Exhaust soot streaking aft along both flanks of a hull from station z at
## height y, `length` long and `width` wide at its broadest, darkening the
## hull's paint (mat, col) under it, `lift` off the skin (more where a
## painted patch already stands on it).
static func _flank_soot(k: VehicleModels, p: Node3D, h: Hull, z: float, y: float, length: float, width: float, mat: String, col: Variant, lift := 0.004) -> void:
	for sd: float in [1.0, -1.0]:
		VehicleAircraft.paint(k, p, VehicleAircraft.face(Vector3(sd, y, z), Vector3(sd, 0, 0), Vector3.BACK, _flank_skin(h, sd)), VehicleAircraft.soot(length, width, mat, col), mat, 0, lift)


## An airframe's own number: `fixed` for scenery and wrecks (one look per
## kind), else drawn from the vehicle's seed, each figure from its string in
## `places`, so two of a kind side by side carry different serials and bort
## numbers, as a unit's aircraft do (peers build the same: the seed is the
## entity's).
static func _number(k: VehicleModels, fixed: String, places: Array, salt := 0) -> String:
	return fixed if k.kit_seed < 0 else VehicleMarkings.tactical_number(k.kit_seed, places, salt)


## Oil weeping down both flanks of a hull from its shoulder at height y,
## `count` streaks a side between stations z0 and z1: gearbox and engine-deck
## seepage that runs down the skin and is dragged aft by the airflow, a dull
## stain in the paint's own finish (not soot-black), up to `length` long.
## Where each runs, its length and width come from the airframe's seed, so
## no two of a kind weep alike (scenery and wrecks share one set).
static func _weep(k: VehicleModels, p: Node3D, h: Hull, z0: float, z1: float, y: float, count: int, length: float, mat: String, col: Variant = null, lift := 0.004) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([k.kit_seed, 29, roundi(z0 * 10.0)])
	var base: Color = col if col is Color else MaterialPresets.of(mat).get("col_a", Color(0.5, 0.5, 0.5))
	for sd: float in [1.0, -1.0]:
		for i in count:
			var z := lerpf(z0, z1, (float(i) + rng.randf_range(0.15, 0.85)) / float(count))
			var run := Vector3(0, -1, rng.randf_range(0.2, 0.45)).normalized()
			var layers: Array = VehicleAircraft.soot(length * rng.randf_range(0.55, 1.0), rng.randf_range(0.13, 0.22), mat, base).slice(0, 2)
			for j in layers.size():
				var f: float = [0.9, 0.82][j]
				layers[j][1] = Color(base.r * f, base.g * f, base.b * f)
			VehicleAircraft.paint(k, p, VehicleAircraft.face(Vector3(sd, y, z), Vector3(sd, 0, 0), run, _flank_skin(h, sd)), layers, mat, 0, lift)


## A bort number red edged white, as Russian helicopters wear theirs.
static func _bort(text: String, height: float) -> Array:
	return [[VehicleAircraft.lettering(text, height, "tail", height * 0.07), VehicleAircraft.STAR_WHITE], [VehicleAircraft.lettering(text, height, "tail"), VehicleAircraft.STAR_RED]]


# --- rotors ----------------------------------------------------------------------

## A rotor: n blades of radius r and chord c round a hub at pos. The hub and
## blade grips stay; the blades sit in a node shown when slow, a blur disc
## when fast. The main rotor fills k.rotor / k.blades / k.blur, any other is
## appended to k.rotors with "Blades" and "Blur" children. tip: 0 square,
## 1 swept, 2 a BERP paddle.
static func _rotor(k: VehicleModels, p: Node3D, pos: Vector3, nb: int, r: float, c: float, main := true, phase := 0.0, droop := 0.02, hub := 0.28, tip := 0, bcol: Variant = null) -> Node3D:
	return VehicleRotors.main(k, p, pos, nb, r, c, main, phase, droop, hub, tip, bcol)


static func _tail_rotor(k: VehicleModels, p: Node3D, pos: Vector3, nb: int, r: float, c: float, side := 1.0, phase := 0.4) -> Node3D:
	return VehicleRotors.tail(k, p, pos, nb, r, c, side, phase)


## A fin (side profile pairs z, y, convex, extruded x0..x1) with a round duct
## through it at centre c, radius rd: the fin is built as convex slices round
## the hole, so the duct is open.
static func _ducted_fin(k: VehicleModels, p: Node3D, key: String, prof: Array, c: Vector2, rd: float, x0: float, x1: float, mat: String, col: Variant = null, segs := 16) -> void:
	var poly := VehicleModels._v2(prof)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var h0 := c + Vector2(cos(a0), sin(a0)) * rd
		var h1 := c + Vector2(cos(a1), sin(a1)) * rd
		var q0 := _ray_hit(c, Vector2(cos(a0), sin(a0)), poly)
		var q1 := _ray_hit(c, Vector2(cos(a1), sin(a1)), poly)
		var pts := [h0.x, h0.y, q0.x, q0.y]
		# the outline's corners inside this wedge, in angular order
		var mids := []
		for v in poly:
			var av := fposmod((v - c).angle() - a0, TAU)
			if av > 0.0001 and av < a1 - a0 - 0.0001:
				mids.append([av, v])
		mids.sort_custom(func(m1: Array, m2: Array) -> bool: return m1[0] < m2[0])
		for m: Array in mids:
			pts.append((m[1] as Vector2).x)
			pts.append((m[1] as Vector2).y)
		pts.append_array([q1.x, q1.y, h1.x, h1.y])
		k._add(p, VehicleModels.extrude_x("%s%d" % [key, i], pts, x0, x1), mat, col, Vector3.ZERO)


static func _ray_hit(c: Vector2, d: Vector2, poly: PackedVector2Array) -> Vector2:
	var best := INF
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var e := b - a
		var den := d.cross(e)
		if absf(den) < 1e-8:
			continue
		var t := (a - c).cross(e) / den
		var u := (a - c).cross(d) / den
		if t > 0.0 and u >= -1e-4 and u <= 1.0001:
			best = minf(best, t)
	return c + d * (best if best < INF else 0.0)


## A fan in a duct (spinning about X): the tail rotor of a fenestron.
static func _fan(k: VehicleModels, p: Node3D, pos: Vector3, nb: int, r: float, c: float) -> Node3D:
	var pivot := k._pivot(p, pos)
	k._cyl(pivot, r * 0.3, r * 0.3, 0.22, Vector3.ZERO, Vector3(0, 0, PI / 2), "gunmetal_w", null, 12)
	# The blades go in a "Blades" node that the blur disc replaces at flight
	# speed, as on an open tail rotor: a fan in its duct turns faster still,
	# and its blades would strobe. The hub stays: it barely turns to the eye.
	var bl := k._pivot(pivot, Vector3.ZERO)
	bl.name = "Blades"
	for i in nb:
		# unevenly spaced, as on the real fans (it spreads the noise)
		var bs := Basis.from_euler(Vector3(TAU * float(i) / float(nb) + sin(float(i) * 2.3) * 0.08, 0, 0))
		_rbox(k, bl, bs, Vector3(0.02, r * 0.68, c), Vector3(0, r * 0.62, 0), "aircraft", Color(0.17, 0.17, 0.18), Vector3(0, 0.35, 0))
	if not k.wreck:
		# (inside the duct's lip)
		var blur := VehiclePropellers.blur_disc(pivot, Vector2(r, r) * 1.92, VehicleModels._blur_mat(), PlaneMesh.FACE_X)
		Mats.set_inst(blur, &"blade_count", float(nb))
	k.tail_rotor = pivot
	return pivot


# --- landing gear ----------------------------------------------------------------

## Skids: tubes at ±x from z0 to z1 (upturned at the front), on cross tubes at
## the zs that rise to the belly (half width bx at height by).
static func _skids(k: VehicleModels, p: Node3D, x: float, z0: float, z1: float, cz: Array, bx: float, by: float, r := 0.045, mat := "gunmetal_w", col: Variant = null) -> void:
	for s: float in [-1.0, 1.0]:
		var y := r + 0.01
		var shoes := []
		for z: float in cz:
			shoes.append(Vector3(s * x, y, z))
		VehicleAircraft.skid_runner(k, p, [Vector3(s * x, y + 0.24, z0 - 0.26), Vector3(s * x, y, z0), Vector3(s * x, y, z1)], shoes, r, mat, col)
	for z: float in cz:
		var pts := [Vector3(-x, r + 0.01, z), Vector3(-x * 0.9, by * 0.55, z), Vector3(-bx, by, z),
			Vector3(bx, by, z), Vector3(x * 0.9, by * 0.55, z), Vector3(x, r + 0.01, z)]
		_path(k, p, pts, r * 1.1, mat, col, 8)


## A wheel on an oleo leg from the airframe (top) down to the axle.
static func _gear(k: VehicleModels, p: Node3D, top: Vector3, axle: Vector3, r: float, w: float, twin := false) -> void:
	VehicleAircraft.gear_leg(k, p, top, axle + Vector3(0, r * 0.3, 0), 0.075, Color(0.25, 0.27, 0.24))
	if twin:
		for s: float in [-1.0, 1.0]:
			k._wheel(p, axle + Vector3(s * (w * 0.5 + 0.03), 0, 0), r, w)
		_tube(k, p, axle - Vector3(w + 0.06, 0, 0), axle + Vector3(w + 0.06, 0, 0), 0.04, "gunmetal_w", null, 6)
	else:
		var sx := signf(axle.x - top.x) if absf(axle.x - top.x) > 0.02 else 0.0
		k._wheel(p, axle, r, w)
		if sx != 0.0:
			_tube(k, p, axle, axle - Vector3(sx * (w * 0.5 + 0.08), 0, 0), 0.045, "gunmetal_w", null, 6)


# --- weapons ---------------------------------------------------------------------

## An M134 minigun pointing -Z with its breech at pos; returns the muzzle.
## `feed` is the side its feeder (and so its chute) is on: -1 the left, as
## the gun comes, +1 the right (the feeder turned round, the motor with it),
## so a door gun on either side of the cabin feeds from inboard. `chute`
## replaces the door gun's chute with a path of the caller's (in the gun's
## space, from the feeder), where its ammunition box stands elsewhere; a
## fixed gun given one feeds through it from its box in the airframe.
static func _minigun(k: VehicleModels, p: Node3D, pos: Vector3, ln := 0.75, door := false, feed := -1.0, chute: Array[Vector3] = []) -> Vector3:
	# (on a pivot of its own at the housing: whoever lays it swings it whole)
	var g := k._pivot(p, pos)
	var fs := -feed
	# the housing, a drum round the rotor with the bearing collar at its
	# face; the feeder-delinker on its feed side, which strips the rounds
	# from the belt; the drive motor along the other; the control box under it
	var x90 := Vector3(PI / 2, 0, 0)
	k._cyl(g, 0.07, 0.07, 0.32, Vector3(0, 0, 0.1), x90, VehicleWeapons.STEEL, null, 14)
	k._cyl(g, 0.078, 0.078, 0.035, Vector3(0, 0, -0.065), x90, "metal_dark", null, 14)
	k._cyl(g, 0.074, 0.074, 0.02, Vector3(0, 0, 0.26), x90, "metal_dark", null, 14, false)
	k._add(g, BevelMesh.make(Vector3(0.085, 0.12, 0.18), 0.008), VehicleWeapons.STEEL, null, Vector3(-0.1 * fs, -0.01, 0.1))
	k._box(g, Vector3(0.012, 0.07, 0.11), Vector3(-0.146 * fs, -0.01, 0.1), "metal_dark", null, Vector3.ZERO, false)
	k._cyl(g, 0.036, 0.036, 0.19, Vector3(0.09 * fs, 0.05, 0.12), x90, "metal_dark", null, 10)
	k._cyl(g, 0.03, 0.03, 0.02, Vector3(0.09 * fs, 0.05, 0.225), x90, VehicleWeapons.STEEL, null, 10, false)
	k._add(g, BevelMesh.make(Vector3(0.1, 0.05, 0.12), 0.006), VehicleWeapons.STEEL, null, Vector3(0.0, -0.085, 0.16))
	# the six barrels from the rotor at the housing's face, clamped past
	# mid-length and just behind the muzzles
	VehicleWeapons.rotary(k, g, Vector3(0, 0, -0.1), Vector3(0, 0, -0.1 - ln), 6, 0.042, 0.013, [0.62, 1.0 - 0.03 / ln])
	var hands: Array = []
	var path: Array[Vector3] = chute.duplicate()
	if door:
		# a door gunner's spade grips behind the housing, the trigger
		# between them, and the flexible chute dropping away to the
		# ammunition box on the cabin floor
		for side: float in [-1.0, 1.0]:
			_tube(k, g, Vector3(side * 0.05, 0.0, 0.27), Vector3(side * 0.1, 0.0, 0.34), 0.012, VehicleWeapons.STEEL, null, 6)
			k._cyl(g, 0.02, 0.02, 0.15, Vector3(side * 0.1, 0.0, 0.35), Vector3.ZERO, "rubber", null, 6, false)
		k._box(g, Vector3(0.08, 0.03, 0.025), Vector3(0, 0.02, 0.33), "metal_dark", null, Vector3.ZERO, false)
		# the cradle the gun is clamped in, a cheek either side of the drum,
		# and its pintle stub standing down under the gun's axis into the
		# mount's socket (the gun traverses about it)
		k._box(g, Vector3(0.13, 0.022, 0.15), Vector3(0, -0.081, 0.0), VehicleWeapons.STEEL)
		for side: float in [-1.0, 1.0]:
			k._box(g, Vector3(0.012, 0.075, 0.12), Vector3(side * 0.077, -0.045, 0.0), VehicleWeapons.STEEL, null, Vector3.ZERO, false)
			k._cyl(g, 0.016, 0.016, 0.008, Vector3(side * 0.085, -0.03, 0.0), Vector3(0, 0, PI / 2), "metal_dark", null, 8, false)
		k._cyl(g, 0.018, 0.018, 0.09, Vector3(0, -0.135, 0.0), Vector3.ZERO, VehicleWeapons.STEEL, null, 8, false)
		# the chute out of the feeder's foot dropping away to the ammunition
		# box on the cabin floor
		if path.is_empty():
			for c: Vector3 in [Vector3(-0.1, -0.07, 0.1), Vector3(-0.13, -0.18, 0.14), Vector3(-0.12, -0.36, 0.22), Vector3(-0.06, -0.52, 0.3)]:
				path.append(Vector3(c.x * fs, c.y, c.z))
		hands = [Vector3(0.1, 0.0, 0.35), Vector3(-0.1, 0.0, 0.35)]
	else:
		# a fixed gun throws its cases and links down and back out of the
		# chute under the housing, clear of the airframe
		k._box(g, Vector3(0.05, 0.11, 0.045), Vector3(0, -0.12, 0.05), VehicleWeapons.STEEL, null, Vector3(-0.35, 0, 0), false)
	if not path.is_empty():
		# the feed chute (ribbed where its links hinge)
		_path(k, g, path, 0.034, "metal_dark", null, 8)
		for i in path.size() - 1:
			var a := path[i]
			var b := path[i + 1]
			for f: float in [0.3, 0.75]:
				k._add(g, Res.torus(0.03, 0.041), "metal_dark", null, a.lerp(b, f), VehicleFrames.aim(b - a).get_euler(), Vector3.ONE, false)
	k.gun_assembly(g, Vector3(0, 0, -0.12 - ln), hands)
	return pos + Vector3(0, 0, -0.12 - ln)


## A rocket pod along Z centred at pos: tubes in its face (7 or 19).
static func _rocket_pod(k: VehicleModels, p: Node3D, pos: Vector3, r: float, ln: float, mat := "paint", col: Variant = null, tubes := 7) -> void:
	VehicleAircraft.rocket_pod(k, p, pos, r, ln, mat, col, tubes)


## A missile along Z (nose at -Z) centred at pos: a Hellfire's blunt seeker
## cone in a lighter shade, and (with fins) its X of tail fins.
static func _missile(k: VehicleModels, p: Node3D, pos: Vector3, r: float, ln: float, col := Color(0.32, 0.34, 0.29), fins := true) -> void:
	var surfaces: Array = [VehicleAircraft.fin_set(ln * 0.34, ln * 0.46, r * 0.7)] if fins else []
	VehicleAircraft.missile(k, p, pos, ln * 0.94, r, col, VehicleAircraft.cone(ln * 0.14), surfaces, Vector2.ZERO, Vector3.ZERO, 0.0, "paint", col.lightened(0.15))


## A four-round Hellfire launcher hanging from pos (2 x 2 missiles on rails).
static func _hellfires(k: VehicleModels, p: Node3D, pos: Vector3, rounds := 4) -> void:
	# the spine under the pylon (the launcher's own rails hold the rounds, so
	# no sway braces), the cross beam the rails hang from
	VehicleAircraft.hardpoint(k, p, pos, 1.3, 0.2, null, 0.0, 0.12, "gunmetal_w", 0.0, false)
	k._box(p, Vector3(0.62, 0.06, 1.2), pos + Vector3(0, -0.22, 0.05), "gunmetal_w")
	for i in rounds:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var row := 0.0 if i < 2 else 1.0
		_missile(k, p, pos + Vector3(sx * 0.21, -0.36 - row * 0.3, 0.0), 0.085, 1.62, Color(0.3, 0.33, 0.26))


# --- MD 500 / Little Bird -----------------------------------------------------------
# --- UH-80 Ghost Hawk ----------------------------------------------------------------
# --- CH-67 Huron ----------------------------------------------------------------------
# --- AH-99 Blackfoot ------------------------------------------------------------------
# --- CH-49 Mohawk ---------------------------------------------------------------------
# --- WY-55 Hellcat --------------------------------------------------------------------
# --- Mi-48 Kajman ---------------------------------------------------------------------
# --- PO-30 Orca -----------------------------------------------------------------------
# --- Mi-290 Taru ----------------------------------------------------------------------
# --- MQ-12 Falcon ---------------------------------------------------------------------
# --- rotary drones --------------------------------------------------------------------


# --- parts shared by several vehicles' builders ----------------------------------------

## Flat [x, z, ...] pairs with x scaled by s (mirrors an outline to the left).
static func _mx(a: Array, s: float) -> Array:
	var o := a.duplicate()
	for i in range(0, o.size(), 2):
		o[i] = float(o[i]) * s
	return o


## The anti-collision beacon's lens: aviation red, bright enough to pick out
## on the cabin roof or the fin from the battle camera (the old deep red read
## as a dark speck); a wreck keeps the old one.
static func _beacon(k: VehicleModels) -> Color:
	return Color(0.55, 0.08, 0.06) if k.wreck else Color(0.82, 0.1, 0.07)


## A faceted canopy of flat panes: a glass loft between two XZ outlines (at
## y0 and y1), framed with bars along its edges in the airframe's paint.
## Returns the glass part (VmPlane.cockpit clears it over a crew).
static func _canopy(k: VehicleModels, p: Node3D, key: String, bottom: Array, top: Array, y0: float, y1: float, mat: String, col: Variant = null, r := 0.03) -> Variant:
	var glass: Variant = k._add(p, VehicleModels.loft(key, bottom, top, y0, y1), "glass", null, Vector3.ZERO)
	var nb := bottom.size() >> 1
	for i in nb:
		var j := (i + 1) % nb
		var b := Vector3(bottom[2 * i], y0, bottom[2 * i + 1])
		var t := Vector3(top[2 * i], y1, top[2 * i + 1])
		var t2 := Vector3(top[2 * j], y1, top[2 * j + 1])
		_tube(k, p, b, t, r, mat, col, 6)
		_tube(k, p, t, t2, r, mat, col, 6)
		k._add(p, Res.sphere(r, 6), mat, col, t)
	return glass


## A launcher of four anti-tank missile tubes (2 x 2) hanging from pos.
static func _atgm_tubes(k: VehicleModels, p: Node3D, pos: Vector3, ln := 1.9, r := 0.11) -> void:
	# the spine under the pylon (the tubes' frames hold them, so no sway
	# braces), the plate the tubes hang from
	VehicleAircraft.hardpoint(k, p, pos, ln * 0.6, 0.16, null, 0.0, 0.1, "gunmetal_w", 0.0, false)
	k._box(p, Vector3(r * 4.6, 0.05, ln * 0.7), pos + Vector3(0, -0.18, 0), "gunmetal_w")
	for i in 4:
		var x := (r * 1.08) * (-1.0 if i % 2 == 0 else 1.0)
		var y := -0.18 - r * 1.1 - (0.0 if i < 2 else r * 2.15)
		VehicleWeapons.launch_tube(k, p, pos + Vector3(x, y, 0), r, ln, "paint", Color(0.33, 0.35, 0.28))
	for z: float in [-ln * 0.38, ln * 0.38]:
		k._box(p, Vector3(r * 4.7, r * 4.6, 0.05), pos + Vector3(0, -0.18 - r * 2.15, z), "gunmetal_w", null, Vector3.ZERO, false)
