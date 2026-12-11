class_name VmCsat
extends RefCounted
## Procedural models: CSAT ground vehicles (Ifrit, Qilin, Marid, Kamysh, Varsuk, Futura, Angara, Tigris, Sochor, Tempest).
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys must be unique per shape).
##
## Hulls are shared where the real vehicles share them: the Karatel (Ifrits),
## the LSV (Qilins), the Arma 6x6 (Marid), the Stalker (Kamysh, Tigris), the
## T-100 (Varsuk, Futura, Sochor), the T-14 (Angaras) and the Typhoon-K
## (Tempests). CSAT paint is the arid hex camouflage, camo_tank_rebel.

## Every model key this file builds (the Field Manual's model pages list them).
const KEYS: Array[String] = ["ifrit", "ifrit_hmg", "ifrit_gmg", "qilin", "qilin_mg", "qilin_at", "marid", "kamysh", "tigris", "varsuk", "futura", "sochor",
	"angara", "angara_k", "tempest", "tempest_ammo", "tempest_repair", "tempest_medical", "tempest_fuel", "tempest_cram", "tempest_sam"]

const CAM := "camo_tank_rebel"
const WHEEL_PAINT := Color(0.31, 0.29, 0.22)  # road wheels and hubs, a shade darker than the hull
const OLIVE := Color(0.3, 0.31, 0.23)  # ammo boxes, launchers, canvas


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"ifrit":
			_ifrit(k, team, "")
		"ifrit_hmg":
			_ifrit(k, team, "hmg")
		"ifrit_gmg":
			_ifrit(k, team, "gmg")
		"qilin":
			_qilin(k, team, "")
		"qilin_mg":
			_qilin(k, team, "mg")
		"qilin_at":
			_qilin(k, team, "at")
		"marid":
			_marid(k, team, rng_seed)
		"kamysh":
			_kamysh(k, team, rng_seed)
		"tigris":
			_tigris(k, team, rng_seed)
		"varsuk":
			_varsuk(k, team, rng_seed)
		"futura":
			_futura(k, team, rng_seed)
		"sochor":
			_sochor(k, team, rng_seed)
		"angara":
			_angara(k, team, false, rng_seed)
		"angara_k":
			_angara(k, team, true, rng_seed)
		"tempest":
			_tempest(k, team, "")
		"tempest_ammo":
			_tempest(k, team, "ammo")
		"tempest_repair":
			_tempest(k, team, "repair")
		"tempest_medical":
			_tempest(k, team, "medical")
		"tempest_cram":
			_tempest(k, team, "cram")
		"tempest_fuel":
			_tempest(k, team, "fuel")
		"tempest_sam":
			_tempest(k, team, "sam")
		_:
			return false
	return true


# --- shared geometry helpers -------------------------------------------------------

## An 8-sided cross-section across x at z, symmetric about x = 0: the bottom
## (half-width bw at y0), the lower chine (cw, yc), the belt line (ww, yw) and
## the roof edge (rw, yr). Successive sections lofted with VehicleModels.solid
## make faceted hulls.
static func _sec(z: float, bw: float, y0: float, cw: float, yc: float, ww: float, yw: float, rw: float, yr: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-bw, y0, z), Vector3(bw, y0, z), Vector3(cw, yc, z), Vector3(ww, yw, z),
		Vector3(rw, yr, z), Vector3(-rw, yr, z), Vector3(-ww, yw, z), Vector3(-cw, yc, z)])


## A section hull (_sec sections, nose first) as welded plate: every crease
## along it (the roof edges, the belt line, the chines) cut back `b` along both
## plates, and the nose and tail plates' edges chamfered as much, so no edge of
## the hull is a knife edge. The narrow facets catch the light along the hull
## and round its nose and tail from any camera (VehicleBody.armour).
static func _hull(sections: Array, key: String, b: float, nose := -1.0, tail := -1.0) -> ArrayMesh:
	return VehicleBody.armour(sections, key, b if tail < 0.0 else tail, b if nose < 0.0 else nose, b)


## A loft whose top edge is chamfered `b` all round, and its upright corners
## as much: the cast or welded edges of a turret, which a plain two-ring loft
## leaves dead sharp. Outlines as for VehicleModels.loft, convex, x and z pairs.
static func _chamfer_loft(key: String, bottom: Array, top: Array, y0: float, y1: float, b: float) -> ArrayMesh:
	return VehicleBody.armour([VehicleModels.ring_y(VehicleModels._v2(bottom), y0), VehicleModels.ring_y(VehicleModels._v2(top), y1)], key, b, 0.0, b)


## A hull block (outlines as for _chamfer_loft) whose top meets the body
## above it: its upright corners and bottom edge broken `b`, its top left
## square so it seats flush.
static func _block(key: String, bottom: Array, top: Array, y0: float, y1: float, b: float) -> ArrayMesh:
	return VehicleBody.armour([VehicleModels.ring_y(VehicleModels._v2(bottom), y0), VehicleModels.ring_y(VehicleModels._v2(top), y1)], key, 0.0, b, b)


## The three-figure tactical number a crew paints on its vehicle: battalion,
## company, then the vehicle in it (Russian practice, which CSAT follows),
## drawn from the vehicle's own seed by VehicleMarkings.tactical_number, so
## two tanks of a kind differ and the same tank reads the same on every peer.
## They are painted in heavy stencil bars on the flanks
## (VehicleMarkings.side_number) in chalked white enamel.
const TAC := ["123", "1234", "0123456789"]


## XZ outline pairs mirrored to the -x side.
static func _mx(pairs: Array) -> Array:
	var o := []
	for i in range(0, pairs.size(), 2):
		o.append(-float(pairs[i]))
		o.append(pairs[i + 1])
	return o


## Euler rotation that turns +Y onto d (the second axis hint keeps +X near `xh`).
static func _aim_y(d: Vector3, xh := Vector3.RIGHT) -> Vector3:
	var y := d.normalized()
	if absf(y.dot(xh.normalized())) > 0.95:
		xh = Vector3.FORWARD
	var z := xh.cross(y).normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, z).get_euler()


## A round bar from a to b.
static func _tube(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, r: float, mat: String, col: Variant = null, segs := 8, shadow := true) -> Variant:
	return VehicleFrames.tube(k, p, a, b, r, mat, col, segs, shadow)


## A flat plate whose length runs from a to b, `w` wide (along x unless the
## plate runs along x) and `t` thick.
static func _plate(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, w: float, t: float, mat: String, col: Variant = null, xh := Vector3.RIGHT, shadow := true) -> Variant:
	return k._add(p, Res.box(Vector3(w, (b - a).length(), t)), mat, col, (a + b) * 0.5, _aim_y(b - a, xh), Vector3.ONE, shadow)


## A pane (glass, a hatch, a grille) lying on a sloped face: centre c, `up`
## the in-face direction its height runs along, size (width along x, height).
static func _pane(k: VehicleModels, p: Node3D, c: Vector3, up: Vector3, s: Vector2, mat: String, col: Variant = null, t := 0.03, xh := Vector3.RIGHT) -> Variant:
	if mat == "glass":
		return VehicleGlazing.rectangle(k, p, s, c, _aim_y(up, xh), false, col, t)
	var u := up.normalized() * s.y * 0.5
	return _plate(k, p, c - u, c + u, s.x, t, mat, col, xh, false)


## The faceted arch of an armoured car over a wheel: three flat plates folded
## into one band, mitred where they meet, its outer face where the old plates'
## was (x + w/2). `inner` is the hull's side under the arch's top (|x|): the
## band runs from 3 cm inside it, so the arch is welded to the hull rather
## than standing off it (zero: the band is `w` wide about x). Its underside,
## over the tyre, is dark, as a wheel well's is.
static func _arch(k: VehicleModels, p: Node3D, x: float, z: float, r: float, w: float, y_top: float, mat := CAM, inner := 0.0) -> void:
	var s := 1.0 if x >= 0.0 else -1.0
	var x_out := x + s * w * 0.5
	var x_in := s * (inner - 0.03) if inner > 0.0 else x - s * w * 0.5
	var x0 := minf(x_in, x_out)
	var x1 := maxf(x_in, x_out)
	# the arch's top edge in side view (z, y), front foot to rear foot, and the
	# band's underside 5 cm in, then the dark well face under that
	var top := [Vector2(z - r * 1.18, y_top - r * 0.62), Vector2(z - r * 0.55, y_top), Vector2(z + r * 0.55, y_top), Vector2(z + r * 1.18, y_top - r * 0.62)]
	var axle := Vector2(z, y_top - r)
	var under := _arch_offset(top, axle, 0.05)
	var well := _arch_offset(top, axle, 0.058)
	for i in 3:
		var key := "csat_arch_%.3f_%.3f_%.3f_%.3f_%.3f_%d" % [z, r, y_top, x0, x1, i]
		# counter-clockwise in (z, y): along the underside, back along the top
		var band := [under[i].x, under[i].y, under[i + 1].x, under[i + 1].y, top[i + 1].x, top[i + 1].y, top[i].x, top[i].y]
		k._add(p, VehicleModels.extrude_x(key, band, x0, x1), mat, null, Vector3.ZERO)
		var lining := [well[i].x, well[i].y, well[i + 1].x, well[i + 1].y, under[i + 1].x, under[i + 1].y, under[i].x, under[i].y]
		k._add(p, VehicleModels.extrude_x(key + "_well", lining, x0 + 0.01, x1 - 0.01), "plain_dark", Color(0.12, 0.12, 0.11), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)


## A polyline moved `d` toward `centre`, its corners mitred (each pair of
## neighbouring segments' offset lines meet), its ends square to their segments.
static func _arch_offset(line: Array, centre: Vector2, d: float) -> Array:
	var normals: Array[Vector2] = []
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var n := Vector2(-(b - a).y, (b - a).x).normalized()
		if n.dot(centre - (a + b) * 0.5) < 0.0:
			n = -n
		normals.append(n)
	var out := []
	for i in line.size():
		var p: Vector2 = line[i]
		if i == 0:
			out.append(p + normals[0] * d)
		elif i == line.size() - 1:
			out.append(p + normals[i - 1] * d)
		else:
			var m := (normals[i - 1] + normals[i]).normalized()
			out.append(p + m * d / maxf(0.3, m.dot(normals[i])))
	return out


## A headlight cluster facing -z: housing, two lenses and a wire guard.
static func _headlight(k: VehicleModels, p: Node3D, pos: Vector3, guard := true) -> void:
	var lenses := [Rect2(Vector2(-0.06, 0), Vector2(0.1, 0.09)), Rect2(Vector2(0.07, 0), Vector2(0.08, 0.07))]
	VehicleFittings.lamp_unit(k, p, pos, Vector3(0.26, 0.15, 0.1), -1.0, lenses, Rect2(), "cage" if guard else "", Vector3(0.28, 0.18, 0.09))


## A tail light pair facing +z.
static func _taillight(k: VehicleModels, p: Node3D, pos: Vector3) -> void:
	VehicleFittings.tail_cluster(k, p, pos, Vector3(0.2, 0.1, 0.05), Vector2(0.07, 0.06), 0.045)



## A whip antenna on a base.
static func _antenna(k: VehicleModels, p: Node3D, pos: Vector3, h: float) -> void:
	VehicleFittings.antenna(k, p, pos, h)


## A tow hook/shackle facing along `dir` (-1 front, +1 rear).
static func _tow(k: VehicleModels, p: Node3D, pos: Vector3, dir: float) -> void:
	VehicleFittings.tow_shackle(k, p, pos, dir, Vector3(0.12, 0.12, 0.14), 0.05)



## A jerrycan standing upright, its face toward x.
static func _jerrycan(k: VehicleModels, p: Node3D, pos: Vector3, col := OLIVE, rot := Vector3.ZERO) -> void:
	VehicleFittings.jerrycan(k, p, pos, col, rot, 0.16)



## A round hatch with its hinge (a cupola lid).
static func _hatch(k: VehicleModels, p: Node3D, pos: Vector3, r: float, mat := CAM, col: Variant = null) -> void:
	VehicleFittings.hatch(k, p, pos + Vector3(0, 0.08, 0), r, mat, col)



## A periscope head facing along yaw (0: forward).
static func _periscope(k: VehicleModels, p: Node3D, pos: Vector3, yaw := 0.0) -> void:
	VehicleFittings.periscope(k, p, pos, Vector3(0.2, 0.1, 0.12), Vector3(0, yaw, 0))



## A bank of smoke dischargers on its bracket on the side `s` (-1 left, +1
## right), a row of `n` tubes firing forward and outward.
static func _smoke(k: VehicleModels, p: Node3D, pos: Vector3, s: float, n := 3, yaw := 0.45) -> void:
	var turn := Basis(Vector3.UP, s * -yaw)
	var aim := Basis.from_euler(Vector3(-0.9, s * -yaw, 0))
	var tubes := []
	for i in n:
		tubes.append(Transform3D(aim, pos + turn * Vector3(0, 0, -0.1 + i * 0.13) + Vector3(0, 0.03, 0)))
	VehicleFittings.smoke_bank(k, p, pos + Vector3(0, -0.06, 0.05), Vector3(0.16, 0.08, 0.1 + n * 0.12), Vector3(0, s * -yaw, 0), tubes, 0.045, 0.26)


const X90 := Vector3(PI / 2, 0, 0)  # a cylinder lying along Z (barrels)
const Z90 := Vector3(0, 0, PI / 2)  # a cylinder lying along X (shafts)


## The Kord 12.7 mm (6P49, the vehicle gun) on its own pivot `g` at the
## receiver's centre, along -Z to its muzzle `length` ahead, `s` its scale.
## Russian vehicles carry it where a NATO one carries the M2, and it reads
## nothing like one: a slim receiver under its feed cover, the buffer's round
## housing on the back plate, and a bare barrel - no perforated jacket, it
## cools in the air - with the carrying handle on its clamp near the
## receiver, the gas cylinder slung under its rear half to the gas block, and
## at its end the big ported muzzle brake that tames its recoil. It feeds
## from the side `feed` (-1 left, +1 right), the charging handle on the other.
## The caller hangs its box on the cradle and gives the pivot to
## k.gun_assembly, so the box elevates with the gun.
static func _kord(k: VehicleModels, g: Node3D, length: float, s := 1.0, feed := -1.0) -> void:
	var st := VehicleWeapons.STEEL
	VehicleMounts.receiver(k, g, Vector3(0.105, 0.14, 0.56) * s, Vector3.ZERO, st)
	# the feed cover over the front half, its rear sight leaf behind it, the
	# buffer housing on the back plate
	k._add(g, BevelMesh.make(Vector3(0.112, 0.035, 0.3) * s, 0.007 * s), st, null, Vector3(0, 0.084, -0.1) * s)
	k._box(g, Vector3(0.03, 0.032, 0.008) * s, Vector3(0, 0.115, 0.07) * s, st, null, Vector3.ZERO, false)
	k._cyl(g, 0.04 * s, 0.044 * s, 0.06 * s, Vector3(0, -0.01, 0.305) * s, X90, st, null, 10)
	# the feedway in the receiver's side under the cover, the charging handle
	# on the other side
	k._box(g, Vector3(0.006, 0.04, 0.11) * s, Vector3(feed * 0.0535, 0.035, -0.06) * s, "plain_dark", Color(0.03, 0.03, 0.03), Vector3.ZERO, false)
	VehicleBody.rod(k, g, Vector3(-feed * 0.052, -0.01, 0.1) * s, Vector3(-feed * 0.1, -0.01, 0.1) * s, 0.008 * s, "steel", null, 6, false)
	# the barrel nut where the barrel locks in, then the tube tapering to the brake
	var brake := 0.15 * s
	var b0 := -0.3 * s
	var b1 := -length + brake - 0.01 * s
	k._cyl(g, 0.036 * s, 0.036 * s, 0.05 * s, Vector3(0, 0, b0), X90, st, null, 12)
	k._cyl(g, 0.023 * s, 0.018 * s, b0 - b1, Vector3(0, 0, (b0 + b1) * 0.5), X90, st, null, 10)
	# the carrying handle on its clamp a hand ahead of the receiver
	var hz := b0 - 0.2 * s
	k._cyl(g, 0.03 * s, 0.03 * s, 0.035 * s, Vector3(0, 0, hz), X90, st, null, 10, false)
	VehicleDoors.pull(k, g, Vector3(0, 0.03 * s, hz), Vector3.UP, Vector3.FORWARD, 0.15 * s, 0.009 * s, st)
	# the gas cylinder under the barrel's rear half, the gas block at its front
	var gz := lerpf(b0, b1, 0.48)
	k._cyl(g, 0.014 * s, 0.014 * s, b0 - 0.03 * s - gz, Vector3(0, -0.046 * s, (b0 - 0.03 * s + gz) * 0.5), X90, st, null, 8, false)
	k._add(g, BevelMesh.make(Vector3(0.04, 0.08, 0.06) * s, 0.006 * s), st, null, Vector3(0, -0.026 * s, gz))
	# the muzzle brake: a thick ported can on the barrel's end, two rows of
	# windows a side where the gas turns out (soot-black), its front lip, the bore
	var r := 0.034 * s
	var m0 := -length + brake
	k._cyl(g, r * 0.86, r, brake * 0.18, Vector3(0, 0, m0 - brake * 0.09), X90, st, null, 12)
	k._cyl(g, r, r, brake * 0.82, Vector3(0, 0, -length + brake * 0.41), X90, st, null, 12)
	for f: float in [0.36, 0.62, 0.86]:
		for side: float in [-1.0, 1.0]:
			k._box(g, Vector3(0.012, 0.036, 0.024) * s, Vector3(side * r * 0.86, 0, lerpf(m0, -length, f)), "plain_dark", Color(0.05, 0.05, 0.045), Vector3.ZERO, false)
	k._cyl(g, r * 1.06, r * 1.06, 0.01 * s, Vector3(0, 0, -length + 0.005 * s), X90, st, null, 12, false)
	VehicleWeapons._bore(k, g, -length, 0.012 * s)


## An automatic grenade launcher of the AGS-17 pattern on its own pivot `g`
## at the receiver's centre, along -Z to its muzzle `length` ahead: the boxy
## receiver under its long top cover, and the barrel's signature - a stack
## of cooling fins round its rear two thirds, the tube bare ahead of them to
## a plain muzzle - where a Mk 19 has a smooth jacket. It feeds from the
## side `feed`. The caller gives the pivot to k.gun_assembly.
static func _ags(k: VehicleModels, g: Node3D, length: float, feed := 1.0) -> void:
	var st := VehicleWeapons.STEEL
	VehicleMounts.receiver(k, g, Vector3(0.15, 0.17, 0.5), Vector3(0, 0, 0.03), st)
	k._add(g, BevelMesh.make(Vector3(0.152, 0.04, 0.3), 0.008), st, null, Vector3(0, 0.1, -0.05))
	k._add(g, BevelMesh.make(Vector3(0.13, 0.13, 0.03), 0.006), st, null, Vector3(0, -0.005, 0.295))
	k._box(g, Vector3(0.006, 0.05, 0.12), Vector3(feed * 0.0765, 0.03, -0.07), "plain_dark", Color(0.03, 0.03, 0.03), Vector3.ZERO, false)
	# the barrel's locking collar in the receiver's face, the tube to the muzzle
	k._cyl(g, 0.056, 0.056, 0.05, Vector3(0, 0, -0.245), X90, st, null, 12)
	var b0 := -0.27
	k._cyl(g, 0.03, 0.03, length + b0 - 0.02, Vector3(0, 0, (b0 - length + 0.02) * 0.5), X90, st, null, 10)
	# the fins, a finger apart, over the barrel's rear two thirds
	var fin_end := lerpf(b0, -length, 0.66)
	var fins := 9
	for i in fins:
		var z := lerpf(b0 - 0.03, fin_end, float(i) / (fins - 1))
		k._cyl(g, 0.054, 0.054, 0.012, Vector3(0, 0, z), X90, st, null, 12, false)
	k._cyl(g, 0.037, 0.034, 0.03, Vector3(0, 0, -length + 0.015), X90, st, null, 10)
	VehicleWeapons._bore(k, g, -length, 0.016)


## A flexible feed chute from the mouth of a gun's box at `a`, arched over
## `b`, into the feedway at `c` (all in the gun's space, across x): two
## runs of hinged steel links `w` wide along the gun, the hinge at the arch.
static func _chute(k: VehicleModels, g: Node3D, a: Vector3, b: Vector3, c: Vector3, w: float) -> void:
	for leg: Array in [[a, b], [b, c]]:
		_plate(k, g, leg[0], leg[1], w, 0.028, "metal_dark", Color(0.12, 0.12, 0.11), Vector3.BACK, false)
	k._cyl(g, 0.02, 0.02, w + 0.02, b, X90, "metal_dark", Color(0.12, 0.12, 0.11), 8, false)


## A remote weapon station on the roof (the Arbalet-DM pattern on Russian
## armoured cars): the turntable and its armoured base, two yoke arms
## carrying the elevating mass on a cross shaft - the cradle with a 12.7 mm
## Kord ("hmg") or a grenade launcher ("gmg"), its ammunition box hung on the
## feed side and chuted into the gun, the optical unit (television, thermal
## and laser windows) on the other, all laid together as real stations lay
## them - or a 7.62 ("mmg") or a 30 mm cannon ("ac30") with a fixed sight
## and box. Returns the traversing pivot; the muzzle is stored in k.mg_tip.
static func _rcws(k: VehicleModels, p: Node3D, pos: Vector3, gun: String, mat := CAM) -> Node3D:
	var t := k._pivot(p, pos)
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 0.3, 0.34, 0.1, "gunmetal_w", null, 16)
	k._add(t, VehicleModels.loft("csat_rcws_ped", [-0.2, -0.22, 0.2, -0.22, 0.2, 0.26, -0.2, 0.26], [-0.16, -0.16, 0.16, -0.16, 0.16, 0.22, -0.16, 0.22], 0.1, 0.36, 0.015), mat, null, Vector3.ZERO)
	var y := 0.5
	if gun == "hmg" or gun == "gmg":
		# the grenade launcher feeds from its right, the Kord from its left
		var fs := 1.0 if gun == "gmg" else -1.0
		var gz := 0.0 if gun == "gmg" else 0.02
		var length := 0.82 if gun == "gmg" else 1.72
		# the yoke arms, the trunnion bosses at their heads on the shaft's line
		for sx: float in [-0.17, 0.17]:
			k._add(t, BevelMesh.make(Vector3(0.045, 0.2, 0.2), 0.008), mat, null, Vector3(sx, 0.43, gz))
			k._cyl(t, 0.05, 0.05, 0.06, Vector3(sx, y, gz), Z90, "gunmetal_w", null, 12)
		var g := k._pivot(t, Vector3(0, y, gz))
		var port := 0.0525
		if gun == "gmg":
			_ags(k, g, length, fs)
			port = 0.075
		else:
			_kord(k, g, length)
		# the cross shaft from the receiver out through each arm's boss
		for side: float in [-1.0, 1.0]:
			k._cyl(g, 0.026, 0.026, 0.215 - port, Vector3(side * (0.215 + port) * 0.5, 0, 0), Z90, "gunmetal_w", null, 10, false)
		# the box on the feed side, its chute arched over into the feedway
		VehicleFittings.ammo_can(k, g, Vector3(fs * 0.3, -0.04, 0.04), OLIVE, Vector3.ZERO, Vector3(0.17, 0.26, 0.42))
		_chute(k, g, Vector3(fs * 0.235, 0.105, -0.1), Vector3(fs * 0.15, 0.15, -0.08), Vector3(fs * (port + 0.01), 0.05, -0.06), 0.09)
		# the optical unit on the other side under its armoured lid: the
		# thermal imager's big window, the television camera's and the laser
		# rangefinder's small one under them
		VehicleMounts.sight(k, g, Vector3(-fs * 0.31, 0.04, -0.03), Vector3(0.2, 0.25, 0.32), [Rect2(Vector2(-fs * 0.035, 0.035), Vector2(0.085, 0.085)), Rect2(Vector2(fs * 0.05, 0.045), Vector2(0.05, 0.05)), Rect2(Vector2(fs * 0.04, -0.06), Vector2(0.06, 0.035))], mat)
		k._add(g, BevelMesh.make(Vector3(0.22, 0.025, 0.36), 0.008), mat, null, Vector3(-fs * 0.31, 0.178, -0.04))
		k.gun_assembly(g, Vector3(0, 0, -length))
		k.mg_tip = k._tip(t, Vector3(0, y, -0.82 if gun == "gmg" else -1.7))
		return t
	# the trunnion arms either side of the cradle
	for sx: float in [-0.17, 0.17]:
		VehicleMounts.mantlet(k, t, Vector3(0.05, 0.22, 0.24), Vector3(sx, 0.44, 0.0), mat)
	match gun:
		# The guns feed from the station's own box beside them, so none carries a can.
		"ac30":
			VehicleMounts.receiver(k, t, Vector3(0.28, 0.26, 0.8), Vector3(0, y, 0.0))
			VehicleWeapons.autocannon(k, t, Vector3(0, y, -0.4), Vector3(0, y, -2.33), Vector2(0.07, 0.3), Vector2(0.045, 0.04), Vector2(0.06, 0.16))
			k.mg_tip = k._tip(t, Vector3(0, y, -2.35))
		_:
			VehicleWeapons.mmg(k, t, Vector3(0, y, 0.0), Vector3(0, y + 0.02, -0.92), 1.4, 0.0, false)
			k.mg_tip = k._tip(t, Vector3(0, y + 0.02, -0.92))
	# the sight head beside the gun under its lid, the ammunition box on the other side
	VehicleMounts.sight(k, t, Vector3(0.33, y + 0.06, -0.02), Vector3(0.24, 0.26, 0.34), [Rect2(Vector2(-0.05, 0.02), Vector2(0.08, 0.08)), Rect2(Vector2(0.06, 0.02), Vector2(0.06, 0.06))], mat)
	k._box(t, Vector3(0.22, 0.04, 0.3), Vector3(0.33, y + 0.2, -0.02), mat)
	k._box(t, Vector3(0.18, 0.26, 0.42), Vector3(-0.3, y - 0.02, 0.05), "paint", OLIVE)
	k._box(t, Vector3(0.12, 0.04, 0.16), Vector3(-0.21, y + 0.06, -0.08), "gunmetal_w", null, Vector3(0, 0, -0.5), false)
	return t


# --- Ifrit: ZiL Karatel ------------------------------------------------------------

## Armoured glass: laminated blocks several centimetres thick, whose depth
## turns the light through them green-black (a thin pane's blue-grey read as
## opaque navy on an armoured car).
const ARMOR_GLASS := Color(0.05, 0.08, 0.065)

## ZiL-4327 Karatel ("Punisher"): a faceted armoured body like a stealth
## fighter's - the long tapered bonnet between angular wheel arches, the
## steeply raked windscreen with its two small panes, upper sides leaning in
## hard over a near-vertical belt, small slit windows, the door seams, the rear
## door with the spare wheel beside it. `arm`: "" (unarmed: a roof hatch),
## "hmg" (RCWS 12.7 mm) or "gmg" (RCWS 40 mm).
static func _ifrit(k: VehicleModels, team: int, arm: String) -> void:
	var m := k.root
	var c := CAM
	# the V-shaped belly between the wheels
	k._add(m, VehicleModels.loft("csat_ifr_belly", [-0.3, -2.3, 0.3, -2.3, 0.3, 2.5, -0.3, 2.5], [-0.84, -2.55, 0.84, -2.55, 0.84, 2.8, -0.84, 2.8], 0.42, 1.02), c, null, Vector3.ZERO)
	# the faceted body: nose, bonnet, windscreen, cabin, rear face
	var body := [
		_sec(-3.17, 0.56, 1.02, 0.66, 1.06, 0.84, 1.24, 0.56, 1.3),
		_sec(-3.08, 0.62, 0.98, 0.72, 1.03, 0.94, 1.28, 0.64, 1.38),
		_sec(-1.3, 0.88, 0.98, 1.0, 1.03, 1.22, 1.5, 0.95, 1.75),
		_sec(-0.45, 0.88, 0.98, 1.0, 1.03, 1.22, 1.5, 0.8, 2.5),
		_sec(2.98, 0.88, 0.98, 1.0, 1.03, 1.22, 1.5, 0.8, 2.5),
		_sec(3.16, 0.84, 1.02, 0.96, 1.06, 1.15, 1.5, 0.75, 2.44)]
	k._add(m, _hull(body, "csat_ifr_body", 0.035), c, null, Vector3.ZERO)
	# The body is welded from flat plate, and the welds along its creases are
	# what make its facets read as plate from any distance: the belt line
	# where the upper plates start leaning in (on the body ahead of and
	# behind the doors, which carry their own part of it), the roof's long
	# edges and the foot of the windscreen. Each bead lies in its crease's
	# chamfer, half sunk, so it catches the light as a ground weld does (a
	# wreck's body stays as it was).
	if not k.wreck:
		for s: float in [-1.0, 1.0]:
			_weld(k, m, [Vector3(s * 0.926, 1.28, -3.06), Vector3(s * 1.206, 1.5, -1.3), Vector3(s * 1.206, 1.5, -0.43)])
			_weld(k, m, [Vector3(s * 1.206, 1.5, 1.89), Vector3(s * 1.206, 1.5, 2.98), Vector3(s * 1.137, 1.5, 3.15)])
			_weld(k, m, [Vector3(s * 0.789, 2.484, -0.43), Vector3(s * 0.789, 2.484, 2.98), Vector3(s * 0.74, 2.425, 3.15)])
		_weld(k, m, [Vector3(-0.9, 1.742, -1.296), Vector3(0.9, 1.742, -1.296)])
	# the lower nose (grille and bumper) and the tail below the rear door
	k._add(m, _block("csat_ifr_nose", [-0.78, -3.04, 0.78, -3.04, 0.78, -2.45, -0.78, -2.45], [-0.84, -3.19, 0.84, -3.19, 0.84, -2.42, -0.84, -2.42], 0.55, 1.03, 0.03), c, null, Vector3.ZERO)
	k._add(m, _block("csat_ifr_tail", [-0.86, 2.5, 0.86, 2.5, 0.86, 3.05, -0.86, 3.05], [-1.0, 2.45, 1.0, 2.45, 1.0, 3.15, -1.0, 3.15], 0.6, 1.03, 0.03), c, null, Vector3.ZERO)
	# the door sills between the wheels, their ends cut to the arches
	var sill := [0.8, -0.98, 0.92, -0.98, 0.92, 1.05, 0.8, 1.05]
	var sill_t := [0.8, -1.26, 1.01, -1.26, 1.01, 1.32, 0.8, 1.32]
	k._add(m, VehicleModels.loft("csat_ifr_sill_r", sill, sill_t, 0.6, 1.02), c, null, Vector3.ZERO)
	k._add(m, VehicleModels.loft("csat_ifr_sill_l", _mx(sill), _mx(sill_t), 0.6, 1.02), c, null, Vector3.ZERO)
	# a raised panel down the bonnet and the air intake grille before the screen
	_plate(k, m, Vector3(0, 1.415, -2.95), Vector3(0, 1.735, -1.45), 0.62, 0.05, c)
	var bn := Vector3(0, 1.78, -0.37).normalized()
	VehicleFittings.grille(k, m, Vector3(0, 1.73, -1.62) + bn * 0.025, Vector2(1.05, 0.26), _face_rot(bn, Vector3(0, 0.37, 1.78)), c, null, 6, true)
	# the windscreen: two small panes in the raked front of the cabin, each a
	# block of armoured glass several centimetres thick seated on a steel frame
	# that stands proud of the plate round it (a wreck's panes and fittings
	# stay as they were)
	var wu := Vector3(0, 0.75, 0.85)
	var wn := Vector3(0, 0.85, -0.75).normalized() * 0.016
	var live := not k.wreck
	for s: float in [-1.0, 1.0]:
		if live:
			_pane(k, m, Vector3(s * 0.38, 2.14, -0.86) + wn * 1.4, wu, Vector2(0.66, 0.54), c, null, 0.07)
			VehicleMaterials.glaze(k, _pane(k, m, Vector3(s * 0.38, 2.14, -0.86) + wn * 4.3, wu, Vector2(0.56, 0.44), "glass", ARMOR_GLASS), "armor_glass", ARMOR_GLASS)
		else:
			_pane(k, m, Vector3(s * 0.38, 2.14, -0.86) + wn, wu, Vector2(0.56, 0.44), "glass")
		# its wiper parked along the pane's foot, the spindle below its outer
		# corner (on the frame, the blade on the glass)
		var wa := wu.normalized()
		VehicleFittings.wiper(k, m, Vector3(s * 0.6, 2.14, -0.86) - wa * 0.25 + wn * (3.7 if live else 0.5), Vector3(s * 0.38, 2.14, -0.86) - wa * 0.17 + wn * (5.8 if live else 2.4), Vector3.RIGHT, wn, 0.4)
		# A-pillar cover strips on the screen's facets
		_pane(k, m, Vector3(s * 0.84, 1.98, -0.92), Vector3(s * -0.15, 0.75, 0.85), Vector2(0.06, 0.95), c, null, 0.04)
	# (the post between the panes standing just proud of their frames)
	if live:
		_pane(k, m, Vector3(0, 2.14, -0.86) + wn * 1.4, wu, Vector2(0.12, 0.62), c, null, 0.13)
	else:
		_pane(k, m, Vector3(0, 2.14, -0.86) + wn, wu, Vector2(0.12, 0.62), c, null, 0.05)
	# side windows, door seams and lever handles, the doors' steps
	for s: float in [-1.0, 1.0]:
		var up := Vector3(s * -0.4, 1.0, 0)
		var on := Vector3(s * 0.928, 0.371, 0) * 0.014
		for wz: float in [0.15, 1.3]:
			if not live:
				_pane(k, m, Vector3(s * 0.99, 2.02, wz) + on, up, Vector2(0.62, 0.36), "glass", null, 0.03, Vector3.BACK)
				continue
			# thick armoured glass on a frame bolted over the opening
			_pane(k, m, Vector3(s * 0.99, 2.02, wz) + on * 1.6, up, Vector2(0.76, 0.5), c, null, 0.07, Vector3.BACK)
			VehicleMaterials.glaze(k, _pane(k, m, Vector3(s * 0.99, 2.02, wz) + on * 4.9, up, Vector2(0.62, 0.36), "glass", ARMOR_GLASS, 0.03, Vector3.BACK), "armor_glass", ARMOR_GLASS)
			# (its bolts along the frame's foot: a bolt head here costs as much as
			# the frame, so two, where the light catches them under the glass)
			for bz: float in [-0.25, 0.25]:
				VehicleBody.fastener(k, m, Vector3(s * 0.99, 2.02, wz + bz) - up.normalized() * 0.228 + on * 4.1, on.normalized(), 0.011, c, null)
		# each door's gap runs up the body from the chine over the belt to the roof edge
		for sz: float in [-0.4, 0.72, 1.86]:
			VehicleBody.seam(k, m, [Vector3(s * 1.0, 1.03, sz), Vector3(s * 1.22, 1.5, sz), Vector3(s * 0.8, 2.5, sz)])
		if live:
			_ifrit_side(k, m, s, c)
		for hz: float in [0.55, 1.7]:
			VehicleDoors.lever(k, m, Vector3(s * 1.16, 1.38, hz - 0.045), Vector3(s, 0, 0), Vector3.BACK, 0.125, 0.04)
		for sz: float in [0.15, 1.3]:
			VehicleFrames.step(k, m, Vector3(s * 1.0, 0.62, sz - 0.2), Vector2(0.24, 0.42), Vector3.ZERO, "gunmetal_w", null)
		# mirrors on stalks at the screen's base
		VehicleFittings.mirror(k, m, Vector3(s * 1.35, 1.88, -1.26), Vector2(0.17, 0.26), -s * 0.3, [Vector3(s * 1.08, 1.62, -1.2)])
		# angular arches over the wheels and mud flaps behind them
		for wz: float in [-1.85, 1.9]:
			_arch(k, m, s * 1.14, wz, 0.56, 0.2, 1.16, CAM, 0.95)
			k._wheel(m, Vector3(s * 0.97, 0.55, wz), 0.55, 0.42)
		VehicleFittings.mudflap(k, m, Vector3(s * 0.97, 0.42, 2.58), Vector2(0.4, 0.36))
		# headlight clusters in the wings, rear lights, tow hooks
		_headlight(k, m, Vector3(s * 0.66, 1.0, -3.2))
		_taillight(k, m, Vector3(s * 0.95, 1.22, 3.15))
		_tow(k, m, Vector3(s * 0.5, 0.62, -3.12), -1.0)
		# whip antennas at the rear roof corners
		_antenna(k, m, Vector3(s * 0.62, 2.5, 2.78), 2.1 if s > 0 else 1.6)
	# the grille in the nose, which leans forward toward its top, the bumper
	var fn := Vector3(0, -0.15, -0.47).normalized()
	VehicleFittings.grille(k, m, Vector3(0, 0.84, -3.12) + fn * 0.04, Vector2(0.8, 0.36), _face_rot(fn, Vector3(0, 0.47, -0.15)), c, null, 5)
	VehicleMounts.bumper(k, m, Vector3(1.9, 0.18, 0.2), Vector3(0, 0.58, -3.08), "steel", Color(0.3, 0.29, 0.25))
	# the rear: the door with its window and hinges, the spare wheel, the step
	VehicleDoors.leaf(k, m, Vector3(0.8, 1.2, 0.04), Vector3(0.38, 1.66, 3.17), c, null, Vector3.ZERO, 2)
	if not k.burnt:
		VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.36, 0.26), Vector3(0.38, 1.98, 3.195), Vector3.ZERO, false, (null as Variant) if k.wreck else ARMOR_GLASS), "armor_glass", ARMOR_GLASS)
	for hy: float in [1.25, 2.05]:
		VehicleDoors.hinge(k, m, Vector3(0.78, hy, 3.19), Vector3.BACK, Vector3.UP, 0.02, "gunmetal_w")
	VehicleDoors.pull(k, m, Vector3(0.05, 1.6, 3.19), Vector3.BACK, Vector3.UP, 0.16)
	VehicleWheels.spare(k, m, Vector3(-0.5, 1.62, 3.38), 0.52, 0.36, Vector3(PI / 2, 0, 0), "gunmetal_w", null, "offroad", Vector3(-0.5, 1.62, 3.16))
	VehicleWheels.carrier(k, m, Vector3(-0.5, 1.62, 3.38), 0.52, 0.36, Vector3(PI / 2, 0, 0), "hub", Vector3(-0.5, 1.62, 3.16))
	VehicleFrames.step(k, m, Vector3(0, 0.66, 3.2), Vector2(1.7, 0.3), Vector3.ZERO, "steel", Color(0.3, 0.29, 0.25))
	_tow(k, m, Vector3(0, 0.75, 3.18), 1.0)
	# roof: rails on a foot at each end, the hatch or the weapon station
	VehicleCargo.roof_rack(k, m, Vector3(0, 2.49, 1.95), Vector3(1.36, 0.075, 1.6), 2, 0, "gunmetal_w", null, Vector2(0.04, 0.05))
	k._bag(m, Vector3(0.6, 0.18, 0.4), Vector3(0.3, 2.59, 1.95), "canvas", Color(0.34, 0.33, 0.25), Vector3(0, 0.1, 0))
	_hatch(k, m, Vector3(0, 2.5, 1.1), 0.32)
	if arm == "":
		_hatch(k, m, Vector3(0, 2.5, -0.05), 0.36)
		_periscope(k, m, Vector3(-0.45, 2.55, -0.35))
		_periscope(k, m, Vector3(0.45, 2.55, -0.35))
	else:
		_periscope(k, m, Vector3(-0.5, 2.55, -0.35))
		_periscope(k, m, Vector3(0.5, 2.55, -0.35))
		k.turret = _rcws(k, m, Vector3(0, 2.5, 0.05), arm)
	k._team_mark(m, team, Vector3(-0.2, 2.53, 2.65), Vector3(0.7, 0.02, 0.45))


## The fittings that break up one side `s` of a fielded Karatel's shell (a
## blank faceted body read as a soap bar): each door's two heavy hinges, a
## stowage bin on the rear quarter and a grab rail along the roof's edge, all
## on the hull's own planes.
static func _ifrit_side(k: VehicleModels, m: Node3D, s: float, c: String) -> void:
	# Each door hangs from its front edge on two heavy external hinges, one
	# on the lower plate and one on the leaning upper one: a knuckle on the
	# gap and its strap welded back along the door (plain blocks, since the
	# roster can't afford a hinge's every knuckle and bolt eight times over).
	# An armoured door weighs a few hundred kilograms, so its hinges are big:
	# knuckles 7 cm thick and a hand and a half long, standing well proud of
	# the plate, where 4 cm ones vanished into the camouflage at any range.
	var lower_n := Vector3(s * 0.906, -0.424, 0)
	var upper_n := Vector3(s * 0.922, 0.387, 0)
	for hz: float in [-0.4, 0.72]:
		for hinge: Array in [[Vector3(s * 1.103, 1.25, hz), lower_n, Vector3(s * 0.424, 0.906, 0)], [Vector3(s * 0.947, 2.15, hz), upper_n, Vector3(s * -0.387, 0.922, 0)]]:
			var at: Vector3 = hinge[0]
			var n: Vector3 = hinge[1]
			var axis: Vector3 = hinge[2]
			VehicleFrames.tube(k, m, at + n * 0.024 - axis * 0.09, at + n * 0.024 + axis * 0.09, 0.035, c, null, 6, false)
			k._box(m, Vector3(0.022, 0.12, 0.16), at + n * 0.011 + Vector3(0, 0, 0.08), c, null, Vector3(0, 0, atan2(n.y, n.x)), false)
	# a stowage bin on the rear quarter, hung on the leaning plate behind the
	# doors: a welded box, its lid's shut line under the top and two latches.
	# A crew's bin holds tools, chains and a jack, so it's deep (34 cm), and
	# from above it breaks the long plain flank behind the doors.
	var bin_rot := Vector3(0, 0, s * 0.3977)
	var bin_up := Vector3(s * -0.387, 0.922, 0)
	var bin := Vector3(s * 1.144, 1.939, 2.43) + upper_n * 0.07
	k._add(m, BevelMesh.make(Vector3(0.34, 0.42, 0.8), 0.022), c, null, bin, bin_rot)
	k._box(m, Vector3(0.344, 0.01, 0.804), bin + bin_up * 0.13, "rubber", null, bin_rot, false)
	for lz: float in [-0.25, 0.25]:
		k._box(m, Vector3(0.02, 0.06, 0.05), bin + upper_n * 0.17 + bin_up * 0.1 + Vector3(0, 0, lz), "metal_dark", null, bin_rot, false)
	# a grab rail along the roof's edge over the crew, for climbing up to the hatches
	# (its feet sunk in the roof, its bends gentle enough to need no joint balls)
	VehicleFrames.path(k, m, [Vector3(s * 0.68, 2.49, -0.22), Vector3(s * 0.68, 2.575, -0.1), Vector3(s * 0.68, 2.575, 0.85), Vector3(s * 0.68, 2.49, 0.97)], 0.016, c, null, 6, false, 0)


## A weld bead along `points` riding a crease of the Ifrit's body (see
## _ifrit): 1.6 cm round, casting no shadow, in a dark sandy brown. A bead
## left in the camouflage's own pattern vanished into it; the field-applied
## paint over a weld's ripples weathers darker than the flat plate round it
## (dirt keeps in them), so each crease reads as a line from range.
static func _weld(k: VehicleModels, p: Node3D, points: Array, r := 0.016) -> void:
	VehicleBody.bead(k, p, points, r, "paint", Color(0.27, 0.25, 0.19), 6, false)


## A minigun (the M134 pattern) on its own pivot `g` at its housing, the
## six barrels `ln` long ahead: the drum round the rotor with the bearing
## collar at its face, the feeder-delinker on its left that strips the rounds
## from the belt, the drive motor along its right, the control box under it,
## and behind it the spade grips with the trigger between them, as a
## vehicle's gunner works it; the ribbed flexible chute drops from the
## feeder's foot away to the left and back, where the box is. The caller
## gives the pivot to k.gun_assembly (the muzzle at -0.12 - ln).
static func _minigun(k: VehicleModels, g: Node3D, ln: float) -> void:
	var st := VehicleWeapons.STEEL
	k._cyl(g, 0.07, 0.07, 0.32, Vector3(0, 0, 0.1), X90, st, null, 14)
	k._cyl(g, 0.078, 0.078, 0.035, Vector3(0, 0, -0.065), X90, "metal_dark", null, 14)
	k._cyl(g, 0.074, 0.074, 0.02, Vector3(0, 0, 0.26), X90, "metal_dark", null, 14, false)
	k._add(g, BevelMesh.make(Vector3(0.085, 0.12, 0.18), 0.008), st, null, Vector3(-0.1, -0.01, 0.1))
	k._box(g, Vector3(0.012, 0.07, 0.11), Vector3(-0.146, -0.01, 0.1), "metal_dark", null, Vector3.ZERO, false)
	k._cyl(g, 0.036, 0.036, 0.19, Vector3(0.09, 0.05, 0.12), X90, "metal_dark", null, 10)
	k._cyl(g, 0.03, 0.03, 0.02, Vector3(0.09, 0.05, 0.225), X90, st, null, 10, false)
	k._add(g, BevelMesh.make(Vector3(0.1, 0.05, 0.12), 0.006), st, null, Vector3(0.0, -0.085, 0.16))
	VehicleWeapons.rotary(k, g, Vector3(0, 0, -0.1), Vector3(0, 0, -0.1 - ln), 6, 0.042, 0.013, [0.62, 1.0 - 0.03 / ln])
	for side: float in [-1.0, 1.0]:
		_tube(k, g, Vector3(side * 0.05, 0.0, 0.27), Vector3(side * 0.1, 0.0, 0.34), 0.012, st, null, 6)
		k._cyl(g, 0.02, 0.02, 0.15, Vector3(side * 0.1, 0.0, 0.35), Vector3.ZERO, "rubber", null, 6, false)
	k._box(g, Vector3(0.08, 0.03, 0.025), Vector3(0, 0.02, 0.33), "metal_dark", null, Vector3.ZERO, false)
	var chute: Array[Vector3] = [Vector3(-0.1, -0.07, 0.1), Vector3(-0.17, -0.12, 0.17), Vector3(-0.3, -0.15, 0.27), Vector3(-0.4, -0.16, 0.33)]
	VehicleFrames.path(k, g, chute, 0.032, "metal_dark", null, 8)
	for i in 3:
		var a := chute[i]
		var b := chute[i + 1]
		for f: float in [0.3, 0.75]:
			k._add(g, Res.torus(0.028, 0.039), "metal_dark", null, a.lerp(b, f), VehicleFrames.aim(b - a).get_euler(), Vector3.ONE, false)


# --- Qilin: ST Kinetics LSV Mk II --------------------------------------------------

## LSV Mk II: a low flat open body on big tyres, the short sloping nose with its
## grille and round lamps, a tubular roll cage over the crew carrying the
## weapon ring, the passengers' bench over the rear engine, the spare wheel and
## jerrycans on the tail. `arm`: "" (unarmed), "mg" (6.5 mm minigun) or "at"
## (Vorona missile launcher).
static func _qilin(k: VehicleModels, team: int, arm: String) -> void:
	var m := k.root
	var c := CAM
	# the belly pan and chassis rails
	k._box(m, Vector3(1.0, 0.14, 4.2), Vector3(0, 0.46, 0.1), "gunmetal_w")
	# the nose over the radiator: a sloping bonnet
	var nose := [
		_sec(-2.45, 0.42, 0.5, 0.54, 0.56, 0.57, 0.76, 0.5, 0.84),
		_sec(-2.36, 0.46, 0.46, 0.59, 0.52, 0.62, 0.8, 0.55, 0.92),
		_sec(-0.95, 0.6, 0.46, 0.7, 0.52, 0.74, 0.88, 0.7, 1.06)]
	k._add(m, _hull(nose, "csat_qil_nose", 0.025, -1.0, 0.0), c, null, Vector3.ZERO)
	# a vent in the bonnet before the screen
	var bn := Vector3(0, 1.41, -0.14)
	var bu := Vector3(0, 0.14, 1.41)
	VehicleFittings.grille(k, m, Vector3(0, 1.015, -1.45) + bn.normalized() * 0.025, Vector2(0.7, 0.36), _face_rot(bn, bu), c, null, 4)
	# the open crew tub: floor and low side walls, the rear engine deck
	k._box(m, Vector3(1.38, 0.1, 3.3), Vector3(0, 0.55, 0.75), c)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.06, 0.42, 1.6), Vector3(s * 0.69, 0.76, -0.15), c)
	k._add(m, VehicleModels.loft("csat_qil_deck", [-0.72, 0.8, 0.72, 0.8, 0.72, 2.42, -0.72, 2.42], [-0.7, 0.85, 0.7, 0.85, 0.7, 2.36, -0.7, 2.36], 0.5, 0.96, 0.03), c, null, Vector3.ZERO)
	# the dash under the screen frame, the steering wheel, the seats
	VehicleCab.dashboard(k, m, Vector3(1.3, 0.22, 0.3), Vector3(0, 0.98, -0.82), "plain_dark")
	_tube(k, m, Vector3(-0.36, 0.85, -0.72), Vector3(-0.36, 1.02, -0.58), 0.025, "gunmetal_w", null, 6, false)
	VehicleCab.steering_wheel(k, m, Vector3(-0.36, 1.04, -0.56), 0.17, Vector3(-1.0, 0, 0), "plain_dark")
	# (crew seats in a light vehicle's Cordura nylon covers, each with its
	# four-point harness; a wreck's stay the canvas that burns away)
	for sx: float in [-0.36, 0.36]:
		VehicleCab.seat(k, m, Vector3(sx, 0.7, -0.15), Vector3(0.44, 0.52, 0.44), Vector3.ZERO, Color(0.24, 0.24, 0.2), "canvas" if k.wreck else "nylon")
		VehicleCloth.harness(k, m, Vector3(sx, 0.7, -0.15), Vector3(0.44, 0.52, 0.44), Vector3.ZERO)
	# the passengers' benches over the engine, back to back, facing out, their
	# backs meeting on the centre line
	for s: float in [-1.0, 1.0]:
		VehicleCab.bench(k, m, Vector3(s * 0.25, 1.0, 1.6), Vector3(0.4, 0.08, 1.2), Vector3(s, 0, 0), Vector3(-0.06, 0.36, 0.05), "canvas", Color(0.24, 0.24, 0.2))
	# fenders: faceted mudguards over the wheels, steps between them
	for s: float in [-1.0, 1.0]:
		for wz: float in [-1.55, 1.5]:
			_arch(k, m, s * 0.87, wz, 0.43, 0.38, 0.98, CAM, 0.67)
			k._wheel(m, Vector3(s * 0.86, 0.42, wz), 0.42, 0.3)
		VehicleFrames.step(k, m, Vector3(s * 0.85, 0.62, 0.0), Vector2(1.7, 0.3), Vector3(0, PI / 2, 0), "gunmetal_w")
		k._box(m, Vector3(0.06, 0.2, 1.7), Vector3(s * 0.72, 0.62, 0.0), c)
		# round headlamps behind their guard straps, the tail lights
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.48, 0.74, -2.46), Vector3(0.17, 0.18, 0.08), -1.0, [0.065], Rect2(), "bar", Vector3(0.015, 0.2, 0.1), "round")
		_taillight(k, m, Vector3(s * 0.55, 0.85, 2.43))
		# mirrors on the screen frame
		VehicleFittings.mirror(k, m, Vector3(s * 0.82, 1.18, -0.92), Vector2(0.12, 0.14), -s * 0.3, [Vector3(s * 0.72, 1.18, -0.92)])
	# the exhaust's tail pipe out of the right rear, an open end
	VehicleFittings.exhaust_run(k, m, [Vector3(0.62, 0.62, 2.3), Vector3(0.62, 0.62, 2.6)], 0.045)
	# the grille, the bull bar's hoop over it and the bumper tube below
	VehicleFittings.grille(k, m, Vector3(0, 0.7, -2.48), Vector2(0.6, 0.22), Vector3(0, PI, 0), c, null, 4)
	var hoop := [Vector3(-0.32, 0.5, -2.45), Vector3(-0.32, 0.86, -2.6), Vector3(0.32, 0.86, -2.6), Vector3(0.32, 0.5, -2.45)]
	VehicleFrames.bull_bar(k, m, [hoop, [Vector3(-0.66, 0.55, -2.58), Vector3(0.66, 0.55, -2.58), 0.04]], 0.03)
	for s: float in [-1.0, 1.0]:
		_tow(k, m, Vector3(s * 0.4, 0.45, -2.42), -1.0)
	# the spare wheel upright on the tail, jerrycans beside it
	VehicleWheels.spare(k, m, Vector3(0, 0.98, 2.56), 0.4, 0.28, Vector3(PI / 2, 0, 0), "gunmetal_w", null, "offroad", Vector3(0, 0.84, 2.376))
	# its carrier bolted to the tail below the hub, rising from the deck's edge
	VehicleWheels.carrier(k, m, Vector3(0, 0.98, 2.56), 0.4, 0.28, Vector3(PI / 2, 0, 0), "hub", Vector3(0, 0.84, 2.376))
	for s: float in [-1.0, 1.0]:
		_jerrycan(k, m, Vector3(s * 0.56, 1.2, 2.3), OLIVE, Vector3(0, PI / 2, 0))
	# the roll cage: each side's A-pillar, roof rail and rear stay bent from one
	# tube, the B and C hoops' legs and the cross bars welded to it, the dash
	# bar across the front and a diagonal across the B hoop
	var r := 0.036
	var cage := []
	for s: float in [-1.0, 1.0]:
		cage.append([Vector3(s * 0.68, 1.0, -0.95), Vector3(s * 0.6, 1.66, -0.3), Vector3(s * 0.6, 1.72, 0.55), Vector3(s * 0.6, 1.4, 1.85), Vector3(s * 0.62, 0.96, 2.4)])
		cage.append([Vector3(s * 0.69, 0.96, 0.55), Vector3(s * 0.6, 1.72, 0.55)])
		cage.append([Vector3(s * 0.66, 0.96, 1.85), Vector3(s * 0.6, 1.4, 1.85)])
	cage.append([Vector3(-0.6, 1.66, -0.3), Vector3(0.6, 1.66, -0.3)])
	cage.append([Vector3(-0.6, 1.72, 0.55), Vector3(0.6, 1.72, 0.55)])
	cage.append([Vector3(-0.6, 1.4, 1.85), Vector3(0.6, 1.4, 1.85)])
	cage.append([Vector3(-0.68, 1.04, -0.95), Vector3(0.68, 1.04, -0.95)])
	cage.append([Vector3(-0.6, 1.72, 0.55), Vector3(0.6, 0.96, 0.55), r * 0.8])
	VehicleFrames.roll_bar(k, m, cage, r, c)
	# braces from the B hoop's feet up toward the rear rails
	for s: float in [-1.0, 1.0]:
		_tube(k, m, Vector3(s * 0.69, 0.96, 0.55), Vector3(s * 0.62, 1.42, 1.1), r * 0.8, c)
	# the weapon ring on the cage over the gunner's station, braced out to the
	# cage's sides; an armed Qilin's gun rides it on a carriage
	var rc := Vector3(0, 1.72, 0.12)
	var t: Node3D = k._pivot(m, rc + Vector3(0, 0.02, 0)) if arm != "" else null
	VehicleMounts.ring_mount(k, m, rc, 0.36, 0.03, "gunmetal_w", null, [Vector3(-0.6, 1.7, 0.12), Vector3(0.6, 1.7, 0.12)], t)
	_antenna(k, m, Vector3(-0.6, 1.4, 1.85), 1.8)
	k._team_mark(m, team, Vector3(0.725, 0.82, -0.5), Vector3(0.03, 0.16, 0.5))
	k._team_mark(m, team, Vector3(-0.725, 0.82, -0.5), Vector3(0.03, 0.16, 0.5))
	if arm == "":
		return
	k.turret = t
	# the gun's post on the carriage, its cradle on top
	VehicleMounts.pedestal(k, t, Vector3.ZERO, Vector3(0, 0.365, 0), null, "gunmetal_w", null, 0.0, Vector2(0.05, 0.06), 0)
	VehicleMounts.mantlet(k, t, Vector3(0.12, 0.1, 0.2), Vector3(0, 0.34, 0), "gunmetal_w")
	if arm == "mg":
		# the minigun on its cradle; its box open on a shelf off the post's
		# left, under the feeder, the chute dropping into it
		var gy := 0.42
		# (laid about the barrels' rear, where the gun always pivoted)
		var g := k._pivot(t, Vector3(0, gy, -0.25))
		var h := k._pivot(g, Vector3(0, 0, 0.12))
		_minigun(k, h, 0.65)
		k._fold(h)
		k.gun_assembly(g, Vector3(0, 0, -0.65))
		_plate(k, t, Vector3(-0.04, -0.02, 0.2), Vector3(-0.5, -0.02, 0.2), 0.1, 0.025, "gunmetal_w", null, Vector3.BACK)
		VehicleFittings.ammo_can(k, t, Vector3(-0.4, 0.12, 0.2), OLIVE, Vector3.ZERO, Vector3(0.2, 0.26, 0.34), true)
		k.mg_tip = k._tip(t, Vector3(0, gy, -0.9))
	else:
		# the Vorona: a fat launch tube on a cradle, the thermal sight beside it
		var gy := 0.48
		VehicleMounts.mantlet(k, t, Vector3(0.1, 0.16, 0.3), Vector3(0, gy - 0.08, 0.0), "gunmetal_w")
		VehicleWeapons.launch_tube(k, t, Vector3(0, gy + 0.04, -0.15), 0.1, 1.3, "paint", OLIVE)
		# the thermal sight looks out through one big objective, 11 cm across
		VehicleEquipment.sensor(k, t, Vector3(0.22, gy + 0.02, -0.1), Vector3(0.2, 0.2, 0.3), "paint", OLIVE.darkened(0.1), "box", Vector3.ZERO, 1, Vector3.ZERO, 0.055)
		k._box(t, Vector3(0.05, 0.12, 0.12), Vector3(0.12, gy - 0.1, 0.25), "gunmetal_w")
		k.gun_tip = k._tip(t, Vector3(0, gy + 0.04, -0.85))
		k.mg_tip = k.gun_tip


# --- more shared helpers: faces, tracks --------------------------------------------

## A box lying on a face: `n` the face's outward normal, `ay` the in-face
## direction its height runs along, size (width, height, thickness). It sits
## on the face (pushed out by half its thickness); `psi` turns it in the face.
static func _onface(k: VehicleModels, p: Node3D, c: Vector3, n: Vector3, ay: Vector3, s: Vector3, mat: String, col: Variant = null, psi := 0.0, shadow := true) -> Variant:
	var z := n.normalized()
	var y := (ay - z * ay.dot(z)).normalized()
	var x := y.cross(z).normalized()
	if psi != 0.0:
		var x2 := x * cos(psi) + y * sin(psi)
		y = -x * sin(psi) + y * cos(psi)
		x = x2
	return k._add(p, Res.box(s), mat, col, c + z * s.z * 0.5, Basis(x, y, z).get_euler(), Vector3.ONE, shadow)


## The rotation _onface gives a part on a face (local +Z out along `n`, +Y
## along `ay`), for the shared fittings that take one. `back` turns it about
## its height to face the wall instead: a bin's lid hinges then sit against
## the face and its catches on the outside.
static func _face_rot(n: Vector3, ay: Vector3, back := false) -> Vector3:
	var z := n.normalized()
	var y := (ay - z * ay.dot(z)).normalized()
	var x := y.cross(z).normalized()
	return (Basis(-x, y, -z) if back else Basis(x, y, z)).get_euler()


## A road wheel spinning about x: rubber tyre, painted disc, hub.
static func _rwheel(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float, col := WHEEL_PAINT) -> Node3D:
	return VehicleWheels.road(k, p, pos, r, w, "paint", col)


## A toothed drive sprocket spinning about x: twin toothed rings, as on a
## T-72 or BMP, the single-pin track's guide horns running between them.
static func _sprocket(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float, col := WHEEL_PAINT) -> Node3D:
	return VehicleWheels.sprocket(k, p, pos, r, w, "paint", col, 8, true)



## Tracked running gear on both sides at +-x: the track belt as a loop of
## plates round the front wheel `f` and the rear wheel `r` (each Vector3(z,
## y, radius)) and under the road wheels (at the z's in `road`, radius rr),
## the sprocket at the front or the rear, the idler at the other end, return
## rollers under the top run.
static func _running_gear(k: VehicleModels, p: Node3D, x: float, w: float, f: Vector3, r: Vector3, road: Array, rr: float, sprocket_front: bool, rollers: Array = []) -> void:
	var t := 0.08
	var pts: Array[Vector2] = []
	for i in 5:
		var a := deg_to_rad(90.0 + i * 37.5)
		pts.append(Vector2(f.x + cos(a) * (f.z + t), f.y + sin(a) * (f.z + t)))
	pts.append(Vector2(float(road[0]) - rr * 0.2, 0.0))
	pts.append(Vector2(float(road[road.size() - 1]) + rr * 0.2, 0.0))
	for i in 5:
		var a := deg_to_rad(-60.0 + i * 37.5)
		pts.append(Vector2(r.x + cos(a) * (r.z + t), r.y + sin(a) * (r.z + t)))
	var top_y := maxf(f.y + f.z, r.y + r.z)
	# (the return run rests on the rollers' tops and hangs between them)
	var tops: Array = []
	for z: Variant in rollers:
		tops.append(Vector3(z, top_y - 0.09, 0.09))
	var outline := VehicleTracks.on_rollers(k, PackedVector2Array(pts), tops, t)
	for s: float in [-1.0, 1.0]:
		VehicleTracks.shoes(k, p, s * x, w, outline, t, 0.20, false, false, t * 0.5)
		for z: Variant in road:
			_rwheel(k, p, Vector3(s * x, rr + t, z), rr, w * 0.72)
		for z: Variant in rollers:
			VehicleWheels.roller(k, p, Vector3(s * x, top_y - 0.09, z), 0.09, w * 0.5)
		if sprocket_front:
			_sprocket(k, p, Vector3(s * x, f.y, f.x), f.z, w)
			_rwheel(k, p, Vector3(s * x, r.y, r.x), r.z, w * 0.72)
		else:
			_rwheel(k, p, Vector3(s * x, f.y, f.x), f.z, w * 0.72)
			_sprocket(k, p, Vector3(s * x, r.y, r.x), r.z, w)


## A block of reactive armour bricks on a face: rows x cols bricks of size
## `b`, centred on c, the face given by its normal n and up direction ay, the
## bricks `gap` apart (across, up the face). A single brick is a 1 x 1 block.
## Bricks are expended and replaced in the field, and a replacement comes
## from the depot in its factory paint, not the tank's camouflage: about one
## brick in seven on a crewed vehicle (VehicleCargo.kit, so each tank's
## patchwork is its own and peers agree) is a flat olive, green or sand one.
static func _era(k: VehicleModels, p: Node3D, c: Vector3, n: Vector3, ay: Vector3, rows: int, cols: int, b: Vector3, psi := 0.0, mat := CAM, gap := Vector2(0.025, 0.025)) -> void:
	var z := n.normalized()
	var y := (ay - z * ay.dot(z)).normalized()
	var x := y.cross(z).normalized()
	if psi != 0.0:
		var x2 := x * cos(psi) + y * sin(psi)
		y = -x * sin(psi) + y * cos(psi)
		x = x2
	var rotation := Basis(x, y, z).get_euler()
	for i in rows:
		for j in cols:
			var o := x * (j - (cols - 1) * 0.5) * (b.x + gap.x) + y * (i - (rows - 1) * 0.5) * (b.y + gap.y)
			var at := c + o + z * b.z * 0.5
			var rng := VehicleCargo.kit(k, p, at, 9)
			if rng != null and rng.randf() < 0.14:
				VehicleMounts.era_brick(k, p, at, b, rotation, "paint", VehicleCargo.kit_colour(rng, ERA_SPARE[rng.randi_range(0, ERA_SPARE.size() - 1)], VehicleCargo.KIT_PAINT, 1.0))
			else:
				VehicleMounts.era_brick(k, p, at, b, rotation, mat)


## Replacement reactive armour bricks' factory paints: Russian green, a
## darker olive and a desert sand.
const ERA_SPARE: Array[Color] = [Color(0.29, 0.31, 0.21), Color(0.24, 0.26, 0.19), Color(0.47, 0.42, 0.31)]


# --- Marid: Otokar Arma 6x6 --------------------------------------------------------

## Otokar Arma 6x6: a tall boxy hull with a sharp wedge nose, a long glacis
## with the driver's windows at its top, upper sides leaning in over a crease
## that runs the length of the hull, the lower hull narrowing into a V between
## six evenly spaced wheels, the rear ramp with its door and the water jets,
## and twin remote weapon stations (12.7 mm and 40 mm) side by side on the roof.
static func _marid(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var m := k.root
	var c := CAM
	var hull := [
		_sec(-3.5, 0.82, 1.04, 1.18, 1.1, 1.3, 1.24, 1.08, 1.32),
		_sec(-2.85, 0.8, 0.5, 0.98, 1.18, 1.45, 1.42, 1.15, 1.7),
		_sec(-2.0, 0.8, 0.5, 0.98, 1.2, 1.45, 1.42, 1.15, 2.2),
		_sec(3.3, 0.8, 0.5, 0.98, 1.2, 1.45, 1.42, 1.15, 2.2),
		_sec(3.5, 0.76, 0.58, 0.94, 1.22, 1.4, 1.42, 1.1, 2.14)]
	k._add(m, _hull(hull, "csat_marid_hull", 0.05), c, null, Vector3.ZERO)
	# the glacis plane (for things mounted on it)
	var gu := Vector3(0, 0.5, 0.85).normalized()
	var gn := Vector3(0, 0.85, -0.5).normalized()
	# the driver's windows at the top of the glacis, front left, and his hatch
	for wx: float in [-0.88, -0.4]:
		VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.4, 0.3), Vector3(wx, 1.97, -2.4) + gn * 0.015, _face_rot(gn, gu), false, null, 0.03), "armor_glass", ARMOR_GLASS)
	_onface(k, m, Vector3(-0.64, 2.0, -2.35), gn, gu, Vector3(1.0, 0.42, 0.02), "gunmetal_w", null, 0.0, false)
	_hatch(k, m, Vector3(-0.62, 2.2, -1.55), 0.3)
	_hatch(k, m, Vector3(0.62, 2.2, -1.55), 0.3)
	_periscope(k, m, Vector3(0.62, 2.25, -1.95))
	# the engine's louvres on the right of the glacis, exhaust on the right side
	VehicleFittings.grille(k, m, Vector3(0.62, 1.72, -2.84) + gn * 0.02, Vector2(0.82, 0.66), _face_rot(gn, gu), c, null, 5)
	# headlight clusters and tow hooks on the nose, smoke dischargers
	for s: float in [-1.0, 1.0]:
		_headlight(k, m, Vector3(s * 1.0, 1.42, -3.36))
		_tow(k, m, Vector3(s * 0.55, 1.0, -3.5), -1.0)
		_smoke(k, m, Vector3(s * 1.0, 2.28, -1.85), s, 4, 0.5)
	# the wheels on three evenly spaced axles, mud flaps
	for s: float in [-1.0, 1.0]:
		for wz: float in [-2.0, -0.2, 1.6]:
			k._wheel(m, Vector3(s * 1.15, 0.6, wz), 0.6, 0.46)
		VehicleFittings.mudflap(k, m, Vector3(s * 1.15, 0.5, 2.3), Vector2(0.44, 0.4))
	# the lower side plates down from the belt line between the wheels, an
	# arch over each: the hull's underside leans in over the tyres, so the
	# plate carries the side's line down and each wheel turns in its well
	VmCore.wheel_wells(k, m, "csat_marid_wells", 1.39, 1.44, 0.8, 1.4, -2.8, 3.25, [-2.0, -0.2, 1.6], 0.6, 0.72, 0.9, c)
	# the crease's side: vision blocks and firing ports along the troop
	# compartment, stowage boxes, the exhaust
	var su := Vector3(-0.3, 0.78, 0)
	for s: float in [-1.0, 1.0]:
		var sn := Vector3(s * 0.933, 0.359, 0)
		var sup := Vector3(s * su.x, su.y, 0)
		for vz: float in [0.35, 1.25, 2.15]:
			VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.24, 0.2), Vector3(s * 1.285, 1.86, vz) + sn.normalized() * 0.015, _face_rot(sn, sup), false, null, 0.03), "armor_glass", VehicleMounts.BLOCK)
			# each block's frame cast with the side and painted with it, an
			# armoured brow over it against splinters and the rain (a bare
			# steel frame round it read as a pale outline drawn on the side)
			_onface(k, m, Vector3(s * 1.285, 1.86, vz), sn, sup, Vector3(0.34, 0.3, 0.015), "gunmetal_w" if k.wreck else c, null, 0.0, false)
			if not k.wreck:
				_onface(k, m, Vector3(s * 1.285, 1.86, vz) + sup.normalized() * 0.175, sn, sup, Vector3(0.38, 0.05, 0.08), c)
			k._cyl(m, 0.05, 0.06, 0.06, Vector3(s * 1.41, 1.5, vz + 0.35), Vector3(0, 0, s * (PI / 2 - 0.37)), "gunmetal_w", null, 8, false)
		VehicleEquipment.storage(k, m, Vector3(s * 1.3, 1.82, -1.2) + sn.normalized() * 0.08, Vector3(0.9, 0.5, 0.16), c, null, _face_rot(sn, sup, true))
		# grab rails along the roof edge
		VehicleDoors.pull(k, m, Vector3(s * 1.1, 2.20, 1.6), Vector3.UP, Vector3.BACK, 2.6, 0.016)
	# the engine's exhaust outlet on the right side ahead of the vision blocks:
	# a housing welded flat on the leaning plate in the hull's paint, its
	# louvres raked down (a bare steel box tilted out against the lean read as
	# a black slab standing off the side); a wreck keeps the old box
	if k.wreck:
		k._box(m, Vector3(0.12, 0.36, 0.6), Vector3(1.38, 1.66, -0.5), "gunmetal_w", null, Vector3(0, 0, -0.37))
	else:
		var en := Vector3(0.933, 0.359, 0).normalized()
		var eu := Vector3(-0.359, 0.933, 0)
		# (between the bin ahead and the tactical number behind)
		_onface(k, m, Vector3(1.358, 1.66, -0.52), en, eu, Vector3(0.44, 0.34, 0.05), c)
		VehicleFittings.grille(k, m, Vector3(1.358, 1.66, -0.52) + en * 0.075, Vector2(0.36, 0.26), _face_rot(en, eu), c, null, 4)
	# rear: the ramp with its door, hinges, water jets, lights, stowage
	VehicleDoors.leaf(k, m, Vector3(1.7, 1.45, 0.05), Vector3(0, 1.38, 3.5), c, null, Vector3.ZERO, 2)
	VehicleDoors.leaf(k, m, Vector3(0.62, 1.15, 0.03), Vector3(0.38, 1.5, 3.535), c, null, Vector3.ZERO, 2)
	if not k.burnt:
		VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.22, 0.18), Vector3(0.38, 1.82, 3.555), Vector3.ZERO), "armor_glass", VehicleMounts.BLOCK)
	VehicleDoors.pull(k, m, Vector3(0.12, 1.5, 3.55), Vector3.BACK, Vector3.UP, 0.16)
	for hx: float in [-0.6, 0.6]:
		VehicleDoors.hinge(k, m, Vector3(hx, 0.7, 3.525), Vector3.BACK, Vector3.RIGHT, 0.05, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		k._cyl(m, 0.17, 0.2, 0.18, Vector3(s * 1.08, 0.86, 3.44), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 12)
		k._cyl(m, 0.12, 0.12, 0.2, Vector3(s * 1.08, 0.86, 3.46), Vector3(PI / 2, 0, 0), "rubber", null, 10, false)
		_taillight(k, m, Vector3(s * 1.08, 1.9, 3.48))
		_tow(k, m, Vector3(s * 0.55, 0.62, 3.45), 1.0)
		_antenna(k, m, Vector3(s * 0.95, 2.2, 3.0), 2.2 if s < 0 else 1.7)
		_jerrycan(k, m, Vector3(s * 1.08, 1.35, 3.62), OLIVE, Vector3(0, PI / 2, 0))
	# roof: the troop compartment's hatches, a stowage basket
	for s: float in [-1.0, 1.0]:
		VehicleFittings.panel_hatch(k, m, Vector3(s * 0.48, 2.23, 1.9), Vector3(0.62, 0.06, 0.8), c)
	VehicleMounts.basket(k, m, Vector3(0, 2.23, 2.95), Vector3(1.4, .27, 0.7))
	k._bag(m, Vector3(0.7, 0.26, 0.5), Vector3(-0.3, 2.37, 2.95), "canvas", Color(0.33, 0.33, 0.24), Vector3(0, 0.1, 0))
	k._box(m, Vector3(0.45, 0.22, 0.4), Vector3(0.35, 2.35, 3.0), "paint", OLIVE)
	k._team_mark(m, team, Vector3(0, 2.235, 0.85), Vector3(0.7, 0.02, 0.5))
	var kit_side := -1.0 if posmod(rng_seed, 2) == 0 else 1.0
	# the section's kit on the roof aft of the weapon stations' sweep, left or
	# right as the crew stowed it: a strapped kit bag in the crew's dull canvas,
	# or two ammunition cans (a patch too narrow for the cans turned every
	# bundle into a duffel, a pale smooth pill on the roof once sun-faded)
	VmCore.roof_kit(k, m, Vector3(-kit_side * 0.76, 2.2, 0.8), 0.0, Vector2(0.5, 0.78), 2, Color(0.27, 0.28, 0.2))
	# the tactical number low on each upper side, between the exhaust and the
	# first firing port
	VehicleMarkings.side_number(k, m, VehicleMarkings.tactical_number(rng_seed, TAC), 0.18, Vector3(1.45, 1.42, 3.3), Vector3(1.45, 1.42, -2.0), Vector3(1.15, 2.2, -2.0), Vector3(1.15, 2.2, 3.3), Vector2(0.585, 0.23))
	# twin remote weapon stations on one ring: the 12.7 mm on the left, the
	# 40 mm on the right, the sight head between them
	var t := k._pivot(m, Vector3(0, 2.2, -0.45))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 0.52, 0.56, 0.1, "gunmetal_w", null, 18)
	k._add(t, _chamfer_loft("csat_marid_rws", [-0.42, -0.36, 0.42, -0.36, 0.46, 0.3, -0.46, 0.3], [-0.36, -0.28, 0.36, -0.28, 0.4, 0.24, -0.4, 0.24], 0.1, 0.34, 0.04), c, null, Vector3.ZERO)
	var y := 0.52
	VehicleMounts.sight(k, t, Vector3(0, y + 0.02, -0.08), Vector3(0.26, 0.3, 0.36), [Rect2(Vector2(-0.06, 0.03), Vector2(0.09, 0.09)), Rect2(Vector2(0.07, 0.03), Vector2(0.07, 0.07))], c)
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.05, 0.24, 0.3), Vector3(s * 0.15, y - 0.06, 0.0), c)
	# the Kord on the left and the grenade launcher on the right, each on a
	# cradle of its own on a stub shaft out of the arm beside it, its box hung
	# on the cradle's outboard side and chuted over into its feedway
	for side: float in [-1.0, 1.0]:
		var gz := 0.02 if side > 0.0 else 0.0
		var g := k._pivot(t, Vector3(side * 0.3, y, gz))
		var port := 0.075 if side > 0.0 else 0.0525
		if side > 0.0:
			_ags(k, g, 0.77, side)
		else:
			_kord(k, g, 1.66, 1.0, side)
		k._cyl(g, 0.026, 0.026, 0.15 - port, Vector3(-side * (0.15 + port) * 0.5, 0, 0), Z90, "gunmetal_w", null, 10, false)
		k._add(g, BevelMesh.make(Vector3(0.12, 0.04, 0.22), 0.006), "gunmetal_w", null, Vector3(side * 0.12, -0.08, 0.03))
		VehicleFittings.ammo_can(k, g, Vector3(side * 0.21, -0.04, 0.04), OLIVE, Vector3.ZERO, Vector3(0.15, 0.24, 0.38))
		_chute(k, g, Vector3(side * 0.155, 0.095, -0.1), Vector3(side * (port + 0.05), 0.135, -0.08), Vector3(side * (port + 0.01), 0.05, -0.06), 0.08)
		k.gun_assembly(g, Vector3(0, 0, -0.77 if side > 0.0 else -1.66))
	k.mg_tip = k._tip(t, Vector3(0.3, y, -0.75))
	k.gun_tip = k._tip(t, Vector3(-0.3, y, -1.66))


# --- Kamysh and Tigris: BM-2T Stalker -----------------------------------------------

## BM-2T Stalker: a long, low, faceted hull - the sharp nose, a long shallow
## glacis over the front engine, upper sides leaning in hard over the side
## skirts, the rear door - on six road wheels a side, the sprocket at the
## front. Returns the turret ring's centre.
static func _stalker(k: VehicleModels, team: int, rng_seed := 0) -> Vector3:
	var m := k.root
	var c := CAM
	var hull := [
		_sec(-3.88, 0.9, 0.88, 1.0, 0.94, 1.5, 1.02, 1.18, 1.07),
		_sec(-3.42, 1.02, 0.42, 1.08, 0.95, 1.7, 1.1, 1.3, 1.3),
		_sec(-2.3, 1.02, 0.42, 1.08, 0.95, 1.7, 1.1, 1.24, 1.72),
		_sec(3.5, 1.02, 0.42, 1.08, 0.95, 1.7, 1.1, 1.24, 1.72),
		_sec(3.86, 0.98, 0.58, 1.06, 0.95, 1.62, 1.1, 1.16, 1.6)]
	k._add(m, _hull(hull, "csat_stalker_hull", 0.05), c, null, Vector3.ZERO)
	_running_gear(k, m, 1.36, 0.56, Vector3(-3.32, 0.58, 0.27), Vector3(3.3, 0.56, 0.27), [-2.45, -1.45, -0.45, 0.55, 1.55, 2.55], 0.33, true, [-1.95, 0.05, 2.05])
	# side skirts in bolted sections, the front one angled up toward the sprocket
	for s: float in [-1.0, 1.0]:
		for i in 5:
			VehicleEquipment.skirt(k, m, Vector3(s * 1.69, 0.84, -2.15 + i * 1.33), Vector3(0.06, 0.54, 1.3), s, c, null, Vector3(0, 0, s * -0.1))
		VehicleEquipment.skirt_bow(k, m, Vector3(s * 1.66, 0.9, -3.15), Vector3(0.06, 0.4, 0.75), s, c, null, Vector3(-0.45, 0, s * -0.1))
	# the glacis: driver's hatch and periscopes front left, engine louvres
	# front right, headlights in guards at the corners, tow hooks on the nose
	var gu := Vector3(0, 0.42, 1.12).normalized()
	var gn := Vector3(0, 1.12, -0.42).normalized()
	_hatch(k, m, Vector3(-0.62, 1.72, -2.0), 0.3)
	for i in 3:
		_periscope(k, m, Vector3(-0.92 + i * 0.3, 1.73, -2.38), (i - 1) * 0.35)
	# spare track links bolted across the glacis ahead of the driver, where a
	# tracked carrier's crew keeps them to hand (on the plate, 45 cm up it
	# from the nose's knuckle)
	VehicleTracks.spare_links(k, m, Vector3(-0.6, 1.469, -2.97), Vector3.RIGHT, gn, 4, Vector3(0.17, 0.5, 0.045), 0.19)
	VehicleFittings.grille(k, m, Vector3(0.55, 1.4575, -3.0) + gn * 0.03, Vector2(1.0, 0.9), _face_rot(gn, gu), c, null, 6)
	for s: float in [-1.0, 1.0]:
		_headlight(k, m, Vector3(s * 1.28, 1.22, -3.42))
		_tow(k, m, Vector3(s * 0.6, 0.86, -3.84), -1.0)
	_onface(k, m, Vector3(0, 1.2, -3.55), gn, gu, Vector3(1.6, 0.16, 0.06), "gunmetal_w")
	# upper sides: stowage boxes and vision blocks, the exhaust on the right
	var su := Vector3(-0.46, 0.62, 0)
	for s: float in [-1.0, 1.0]:
		var sn := Vector3(s * 0.62, 0.46, 0).normalized()
		var sup := Vector3(s * su.x, su.y, 0)
		var bin := _face_rot(sn, sup, true)
		VehicleEquipment.storage(k, m, Vector3(s * 1.47, 1.41, 1.8) + sn * 0.09, Vector3(1.6, 0.42, 0.18), c, null, bin)
		VehicleEquipment.storage(k, m, Vector3(s * 1.47, 1.41, -0.9) + sn * 0.07, Vector3(0.7, 0.36, 0.14), c, null, bin)
		for vz: float in [0.6, 1.2]:
			VehicleGlazing.rectangle(k, m, Vector2(0.18, 0.14), Vector3(s * 1.43, 1.46, vz) + sn * 0.015, _face_rot(sn, sup), false, null, 0.03)
			# the armoured brow welded over each block, its shadow on the glass
			# (wrecks keep their old look)
			if not k.wreck:
				_onface(k, m, Vector3(s * 1.43, 1.46, vz) + sup.normalized() * 0.115, sn, sup, Vector3(0.28, 0.045, 0.07), c)
	# the engine's exhaust outlet on the right side: a housing welded to the
	# plate in the hull's paint with its louvres raked down to throw the gas
	# clear (a bare steel box there read from above as a black hole in the
	# side); a wreck keeps the old box
	var en := Vector3(0.62, 0.46, 0).normalized()
	var eu := Vector3(-0.46, 0.62, 0)
	if k.wreck:
		_onface(k, m, Vector3(1.45, 1.43, -1.85), en, eu, Vector3(0.6, 0.3, 0.08), "gunmetal_w")
	else:
		_onface(k, m, Vector3(1.45, 1.43, -1.85), en, eu, Vector3(0.64, 0.34, 0.05), c)
		VehicleFittings.grille(k, m, Vector3(1.45, 1.43, -1.85) + en * 0.075, Vector2(0.56, 0.26), _face_rot(en, eu), c, null, 4)
	# the exhaust's soot, streaked back along the side to the forward bin
	VehicleBody.soot(k, m, Vector3(1.455, 1.43, -1.55), Vector3.BACK, Vector3(-0.46, 0.62, 0), Vector3(0.62, 0.46, 0), 0.45, 0.3)
	# the rear: the troop door, its hinges and vision block, lights, stowage
	VehicleDoors.leaf(k, m, Vector3(0.9, 0.95, 0.05), Vector3(0, 1.08, 3.84), c, null, Vector3.ZERO, 2)
	if not k.burnt:
		VehicleGlazing.rectangle(k, m, Vector2(0.2, 0.12), Vector3(0, 1.38, 3.87), Vector3.ZERO)
	for hy: float in [0.78, 1.36]:
		VehicleDoors.hinge(k, m, Vector3(-0.47, hy, 3.865), Vector3.BACK, Vector3.UP, 0.017, "gunmetal_w")
	VehicleDoors.pull(k, m, Vector3(0.36, 1.1, 3.865), Vector3.BACK, Vector3.UP, 0.14)
	for s: float in [-1.0, 1.0]:
		_taillight(k, m, Vector3(s * 1.25, 1.35, 3.76))
		_tow(k, m, Vector3(s * 0.75, 0.75, 3.86), 1.0)
		# a stowage bin either side of the door, its catches on the outside,
		# sprayed with the hull's camouflage as the factory fits it (bare
		# steel, the pair read from the battle camera as two cream tiles on
		# the tail); a wreck keeps its old bins
		if k.wreck:
			VehicleEquipment.storage(k, m, Vector3(s * 1.0, 1.25, 3.95), Vector3(0.55, 0.5, 0.3), "steel", Color(0.32, 0.31, 0.25), Vector3(0, PI, 0))
		else:
			VehicleEquipment.storage(k, m, Vector3(s * 1.0, 1.25, 3.95), Vector3(0.55, 0.5, 0.3), c, null, Vector3(0, PI, 0))
		_antenna(k, m, Vector3(s * 0.95, 1.72, 3.3), 2.2 if s < 0 else 1.6)
	# roof: the troop compartment's hatches behind the turret
	for s: float in [-1.0, 1.0]:
		VehicleFittings.panel_hatch(k, m, Vector3(s * 0.48, 1.74, 2.4), Vector3(0.6, 0.05, 0.75), c)
	# the section's camouflage net rolled and strapped across the roof behind them
	VehicleCloth.roll(k, m, Vector3(0, 1.84, 2.95), 0.12, 1.3, Vector3(0, 0, PI / 2), Color(0.36, 0.35, 0.26))
	# the side's mark on the clear roof between the turret's rear and the
	# troop hatches, where the turret's sweep passes over it (behind the roll
	# it lay half under it, its tips poking out either side)
	k._team_mark(m, team, Vector3(0, 1.735, 1.78), Vector3(0.7, 0.02, 0.38))
	# the tactical number on each upper side, between the bins and the vision
	# blocks, as big as the side takes (40 cm figures, read from the battle
	# camera; the sloped side faces up at it)
	VehicleMarkings.side_number(k, m, VehicleMarkings.tactical_number(rng_seed, TAC), 0.38, Vector3(1.7, 1.1, 3.5), Vector3(1.7, 1.1, -2.3), Vector3(1.24, 1.72, -2.3), Vector3(1.24, 1.72, 3.5), Vector2(0.61, 0.5))
	return Vector3(0, 1.72, -0.35)


## BTR-K Kamysh: the Stalker with a Samson RCWS-30 style unmanned turret - a
## low faceted box with the 30 mm cannon, the sight heads on its roof and a
## twin Titan launcher on each side.
static func _kamysh(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := CAM
	var t := k._pivot(k.root, _stalker(k, team, rng_seed))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 0.95, 1.0, 0.1, c, null, 20)
	k._add(t, _chamfer_loft("csat_kam_tur", [-0.62, -1.15, 0.62, -1.15, 0.95, -0.6, 0.95, 1.05, -0.95, 1.05, -0.95, -0.6],
		[-0.5, -0.88, 0.5, -0.88, 0.8, -0.45, 0.8, 0.92, -0.8, 0.92, -0.8, -0.45], 0.08, 0.62, 0.06), c, null, Vector3.ZERO)
	# the bustle box at the back
	k._box(t, Vector3(1.5, 0.42, 0.42), Vector3(0, 0.33, 1.15), c)
	# mantlet, the 30 mm with its barrel jacket and muzzle brake, the coax
	# one gun mask carries the cannon and, on its left, the PKT, whose barrel
	# leaves the mask's face through an armoured port
	VehicleMounts.mantlet(k, t, Vector3(0.62, 0.38, 0.3), Vector3(-0.02, 0.35, -1.18), c)
	VehicleWeapons.autocannon(k, t, Vector3(0.08, 0.36, -1.3), Vector3(0.08, 0.36, -3.78), Vector2(0.075, 0.5), Vector2(0.048, 0.042), Vector2(0.065, 0.2))
	k.mg_tip = k._tip(t, Vector3(0.08, 0.36, -3.8))
	VehicleWeapons.coax(k, t, Vector3(-0.2, 0.3, -1.4), 0.35, 0.022)
	k._cyl(t, 0.057, 0.053, 0.04, Vector3(-0.2, 0.3, -1.35), X90, "gunmetal_w", null, 12)
	k._cyl(t, 0.033, 0.033, 0.012, Vector3(-0.2, 0.3, -1.374), X90, "metal_dark", null, 10, false)
	# the gunner's sight head (front left) and the commander's panoramic sight
	VehicleMounts.sight(k, t, Vector3(-0.42, 0.77, -0.45), Vector3(0.34, 0.3, 0.42), [Rect2(Vector2(-0.06, 0.02), Vector2(0.12, 0.12)), Rect2(Vector2(0.09, 0.02), Vector2(0.08, 0.08))], c)
	VehicleMounts.sight(k, t, Vector3(0.45, 1.02, 0.3), Vector3(0.3, 0.24, 0.3), [Rect2(Vector2(0, 0.01), Vector2(0.18, 0.1))], c, null, Vector3(0.1, 0.12, 0.4))
	# the twin Titan launchers on arms either side, smoke dischargers behind
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.25, 0.14, 0.3), Vector3(s * 0.98, 0.42, 0.05), "gunmetal_w")
		# (the launchers come painted in the turret's sand, as the turret's
		# other fittings: olive boxes were the darkest thing on a sand hull;
		# a wreck keeps its old ones)
		VehicleWeapons.missile_box(k, t, Vector3(s * 1.2, 0.5, -0.15), Vector3(0.32, 0.6, 1.35), 2, 1, 0.1, "paint", OLIVE if k.wreck else GUN_PAINT, Vector3.ZERO, false, Vector3(-s, 0, 0), Vector2(0, 0.28))
		_smoke(k, t, Vector3(s * 0.85, 0.55, 0.65), s, 3, 1.2)
	_antenna(k, t, Vector3(-0.6, 0.62, 0.9), 1.6)


## ZSU-39 Tigris: the Stalker with a Marconi Marksman turret - a big boxy
## turret with a 35 mm cannon on each side, the tracking radar between them at
## the front, the search radar on its mast at the back, missile boxes on top.
static func _tigris(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := CAM
	var t := k._pivot(k.root, _stalker(k, team, rng_seed))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.0, 1.05, 0.1, c, null, 20)
	k._add(t, _chamfer_loft("csat_tig_tur", [-0.95, -1.35, 0.95, -1.35, 1.2, -0.95, 1.2, 1.35, -1.2, 1.35, -1.2, -0.95],
		[-0.8, -0.95, 0.8, -0.95, 1.05, -0.7, 1.05, 1.2, -1.05, 1.2, -1.05, -0.7], 0.08, 1.05, 0.07), c, null, Vector3.ZERO)
	# the guns: a 35 mm on each side in its armoured gun house - the front
	# plate raked back over the barrel's collar, the sides leaning in a
	# little, a bolted access door on the outer face - on the trunnion block
	# out of the turret's flank, the ammunition feed's fairing behind it; on
	# each barrel, behind the brake, the muzzle velocity sensor's coil, which
	# times every round leaving so the fire control knows the barrel's wear
	for s: float in [-1.0, 1.0]:
		var gx: float = s * 1.42
		VehicleMounts.mantlet(k, t, Vector3(0.16, 0.3, 0.5), Vector3(s * 1.22, 0.6, -0.3), "gunmetal_w")
		k._add(t, _chamfer_loft("csat_tig_house", [-0.15, -0.75, 0.15, -0.75, 0.15, 0.75, -0.15, 0.75], [-0.13, -0.57, 0.13, -0.57, 0.13, 0.73, -0.13, 0.73], -0.21, 0.22, 0.03), c, null, Vector3(gx, 0.6, -0.35))
		VehicleMounts.applique(k, t, Vector3(gx + s * 0.15, 0.58, -0.2), Vector3(0.62, 0.26, 0.02), Vector3(0, s * PI / 2, 0), c, null, Vector2i(3, 2))
		k._add(t, BevelMesh.make(Vector3(0.26, 0.2, 0.6), 0.03), c, null, Vector3(gx, 0.6, 0.6))
		k._cyl(t, 0.1, 0.1, 0.12, Vector3(gx, 0.62, -1.04), X90, "gunmetal_w", null, 14)
		var g := k._pivot(t, Vector3(gx, 0.62, -1.08))
		VehicleWeapons.autocannon(k, g, Vector3.ZERO, Vector3(0, 0, -2.91), Vector2(0.07, 0.4), Vector2(0.046, 0.04), Vector2(0.06, 0.26))
		k._cyl(g, 0.068, 0.068, 0.26, Vector3(0, 0, -2.52), X90, "gunmetal_w", null, 14)
		for z: float in [-2.39, -2.65]:
			k._cyl(g, 0.074, 0.074, 0.02, Vector3(0, 0, z), X90, "metal_dark", null, 14, false)
		k._add(g, BevelMesh.make(Vector3(0.06, 0.05, 0.14), 0.006), "gunmetal_w", null, Vector3(0, 0.085, -2.52))
		k.gun_assembly(g, Vector3(0, 0, -2.91))
		_smoke(k, t, Vector3(s * 1.0, 0.95, 0.9), s, 3, 1.3)
	k.mg_tip = k._tip(t, Vector3(1.42, 0.62, -4.0))
	k.gun_tip = k._tip(t, Vector3(-1.42, 0.62, -4.0))
	# the tracking radar in its housing on the front of the roof
	k._box(t, Vector3(0.7, 0.45, 0.5), Vector3(0, 1.25, -0.55), c)
	# (its face the radome over the dish: a pale grey fibreglass cover, as
	# the Marksman's is, where a bare dark disc read as a hole; a wreck keeps
	# the dark disc)
	k._cyl(t, 0.3, 0.3, 0.06, Vector3(0, 1.27, -0.83), Vector3(PI / 2, 0, 0), "plain_dark" if k.wreck else "plastic", (null as Variant) if k.wreck else RADOME, 16)
	# the optical sight beside it
	VehicleMounts.sight(k, t, Vector3(-0.6, 1.2, -0.4), Vector3(0.3, 0.3, 0.36), [Rect2(Vector2(0, 0.02), Vector2(0.18, 0.14))], c)
	# the search radar: a flat antenna on a mast at the back
	k._cyl(t, 0.12, 0.15, 0.5, Vector3(0, 1.3, 0.75), Vector3.ZERO, "gunmetal_w", null, 10)
	k._box(t, Vector3(0.3, 0.12, 0.3), Vector3(0, 1.58, 0.75), "gunmetal_w")
	VehicleMounts.radar_array(k, t, Vector3(1.5, 0.55, 0.1), Vector3(0, 1.85, 0.78), "paint", Color(0.36, 0.35, 0.3), Vector3(-0.25, 0, 0))
	# twin missile boxes either side of the mast
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.12, 0.2, 0.3), Vector3(s * 0.72, 1.15, 0.5), "gunmetal_w")
		VehicleWeapons.missile_box(k, t, Vector3(s * 0.72, 1.4, 0.35), Vector3(0.36, 0.34, 1.15), 1, 2, 0.065, "paint", OLIVE if k.wreck else GUN_PAINT, Vector3.ZERO, false, Vector3.DOWN, Vector2(0.17, 0))
	_hatch(k, t, Vector3(0.55, 1.05, 0.2), 0.25)


# --- Varsuk, Futura, Sochor: the T-100 hull ----------------------------------------

const GUN_PAINT := Color(0.43, 0.39, 0.3)
## A tracking radar's fibreglass radome: pale grey, weathered toward the hull.
const RADOME := Color(0.46, 0.46, 0.42)


## T-100 hull (Object 640 / T-80 lineage): the long shallow upper glacis faced
## with a chevron of reactive armour, the lower glacis under the nose, the low
## hull between fender shelves, side skirts with ERA on their front half, the
## engine deck with its grilles and the turbine's wide exhaust at the back;
## seven road wheels a side, the sprocket at the rear. Returns the turret
## ring's centre. `lock`: a gun's travel lock folds down the glacis's middle,
## so the chevron's arms stand apart to leave it room.
static func _t100(k: VehicleModels, _team: int, lock := false) -> Vector3:
	var m := k.root
	var c := CAM
	var hull := [
		_sec(-3.75, 1.0, 0.9, 1.08, 0.95, 1.56, 0.99, 1.52, 1.02),
		_sec(-3.3, 1.04, 0.42, 1.08, 0.95, 1.62, 1.02, 1.58, 1.16),
		_sec(-2.2, 1.04, 0.42, 1.08, 0.95, 1.62, 1.02, 1.58, 1.5),
		_sec(3.55, 1.04, 0.42, 1.08, 0.95, 1.62, 1.02, 1.58, 1.5),
		_sec(3.75, 1.0, 0.6, 1.06, 0.95, 1.6, 1.02, 1.55, 1.36)]
	k._add(m, _hull(hull, "csat_t100_hull", 0.05), c, null, Vector3.ZERO)
	_running_gear(k, m, 1.33, 0.58, Vector3(-3.3, 0.55, 0.27), Vector3(3.36, 0.56, 0.29), [-2.55, -1.7, -0.85, 0.0, 0.85, 1.7, 2.55], 0.33, false, [-2.1, -0.42, 1.27])
	# the glacis: a chevron of reactive armour plates, the driver's hatch and
	# periscope at its top, headlights at its corners, tow hooks on the nose
	var gu := Vector3(0, 0.48, 1.55).normalized()
	var gn := Vector3(0, 1.55, -0.48).normalized()
	var g0 := Vector3(0, 1.02, -3.75)
	for s: float in [-1.0, 1.0]:
		if k.wreck:
			for i in 3:
				var d := 0.28 + i * 0.44
				_era(k, m, g0 + gu * d + Vector3(s * 0.56, 0, 0), gn, gu, 1, 1, Vector3(0.92, 0.4, 0.1), s * 0.24)
		else:
			# Kontakt-5 style: each arm of the V two rows of three heavy
			# boxes packed edge to edge, rising outward 17 degrees from the
			# apex low on the centreline, so the arms close in under the
			# driver and leave him the notch between them, their outer ends
			# clear of the headlights (three loose slabs a side, turned the
			# other way and spread apart, read as tiles dropped on the plate)
			# (with a travel lock, two boxes to an arm, set out past its arms)
			var tilt2 := 0.3
			var reach := 0.64 if lock else 0.625
			_era(k, m, g0 + gu * (0.42 + reach * sin(tilt2)) + Vector3(s * reach * cos(tilt2), 0, 0), gn, gu, 2, 2 if lock else 3, Vector3(0.33, 0.3, 0.13), -s * tilt2, CAM, Vector2(0.02, 0.02))
		_headlight(k, m, Vector3(s * 1.36, 1.2, -3.2))
		_tow(k, m, Vector3(s * 0.75, 0.84, -3.76), -1.0)
		# the track guards on their gussets, the front mudguards raked down
		# over the idlers
		VehicleBody.track_guard(k, m, Vector3(s * 1.7, 1.03, 0.05), Vector3(0.24, 0.05, 7.4), s, c, null, 6, 0.0, Vector2(0.3, 0.23))
		# a tow cable stowed along each guard beside the hull, its eyes flat on
		# the guard over their pegs: Soviet-lineage tanks carry one a side
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.71, 1.077, -2.6), Vector3(s * 1.71, 1.077, 1.15)], 0.022, 0.0, -1, Vector3.UP)
	_onface(k, m, g0 + gu * 1.45, gn, gu, Vector3(0.7, 0.24, 0.05), c)
	_hatch(k, m, Vector3(0, 1.5, -2.02), 0.27)
	_periscope(k, m, Vector3(0, 1.5, -2.36))
	# side skirts: reactive armour on the front three sections, rubber behind
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var z := -2.95 + i * 1.12
			if i < 3:
				VehicleEquipment.skirt(k, m, Vector3(s * 1.79, 0.8, z), Vector3(0.06, 0.5, 1.08), s, c)
				_era(k, m, Vector3(s * 1.82, 0.8, z), Vector3(s, 0, 0), Vector3.UP, 1, 3, Vector3(0.32, 0.44, 0.1))
			else:
				# the rubber sections are painted over with the hull's
				# camouflage, as Russian crews' are (left bare black they
				# read from above as a hole in the hull's side); a wreck
				# keeps its bare rubber
				VehicleEquipment.skirt(k, m, Vector3(s * 1.79, 0.79, z), Vector3(0.05, 0.52, 1.08), s, "rubber" if k.wreck else c)
				k._box(m, Vector3(0.07, 0.04, 1.08), Vector3(s * 1.8, 1.0, z), "gunmetal_w", null, Vector3.ZERO, false)
		# stowage along the fenders behind the turret: bins left, fuel tanks right
		if s < 0.0:
			for i in 3:
				VehicleEquipment.storage(k, m, Vector3(s * 1.66, 1.23, 1.6 + i * 0.68), Vector3(0.26, 0.36, 0.62), c)
		else:
			# the external tanks are drained first and dumped or shot away, so
			# about a crew in four has lost the rearmost and one in ten the
			# middle one too, their brackets bare (from the kit seed, so
			# neighbours differ; scenery and wrecks carry all three)
			var rng := VehicleCargo.kit(k, m, Vector3(s * 1.66, 1.25, 1.6), 0x7100)
			var roll := rng.randf() if rng != null else 1.0
			var tanks := 1 if roll < 0.1 else (2 if roll < 0.25 else 3)
			for i in 3:
				if i < tanks:
					# (painted with the hull as a T-72's or T-90's fender tanks
					# are: bare steel, the row read from above as three cream
					# drums on a camouflaged hull; a wreck keeps its bare ones)
					VehicleRunningGear.fuel_tank(k, m, Vector3(s * 1.66, 1.25, 1.6 + i * 0.68), Vector3(0.4, 0.4, 0.6), s, "steel" if k.wreck else c, Color(0.33, 0.32, 0.25) if k.wreck else (null as Variant))
				else:
					# the empty cradle: its two strap brackets on the guard
					for dz: float in [-0.18, 0.18]:
						k._box(m, Vector3(0.36, 0.05, 0.04), Vector3(s * 1.66, 1.075, 1.6 + i * 0.68 + dz), "gunmetal_w", null, Vector3.ZERO, false)
	# engine deck: grilles and the access panels
	VehicleFittings.grille(k, m, Vector3(0, 1.535, 2.6), Vector2(2.3, 1.4), Vector3(-PI / 2, 0, 0), c, null, 6)
	k._box(m, Vector3(1.0, 0.04, 0.8), Vector3(0, 1.51, 1.45), c)
	# the rear: the turbine's exhaust grille leaning back off the plate, the
	# unditching beam, lights, hooks
	var tilt := Basis.from_euler(Vector3(-0.3, 0, 0))
	VehicleFittings.grille(k, m, Vector3(0, 1.16, 3.76) + tilt.z * 0.03, Vector2(1.5, 0.3), Vector3(-0.3, 0, 0), "gunmetal_w", null, 4)
	# the turbine's soot blackening the rear plate under its exhaust
	VehicleBody.soot(k, m, Vector3(0, 1.0, 3.75), Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, 0.3, 1.5)
	k._cyl(m, 0.13, 0.13, 2.8, Vector3(0, 1.62, 3.5), Vector3(0, 0, PI / 2), "bark")
	VmCore._beam_fittings(k, m, Vector3(0, 1.62, 3.5), 1.4, 0.13, 0.13, [-1.15, 1.15])
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.2, 0.2), Vector3(s * 1.45, 1.6, 3.5), "gunmetal_w")
		_taillight(k, m, Vector3(s * 1.38, 1.12, 3.74))
		_tow(k, m, Vector3(s * 0.75, 0.78, 3.76), 1.0)
	return Vector3(0, 1.5, -0.2)


## A 125 mm gun along -z from z0 at height y on parent p (under a turret):
## the barrel with its thermal sleeve bands, the fume extractor, the muzzle
## and its reference sensor clamped on top. Returns the muzzle marker.
static func _gun125(k: VehicleModels, p: Node3D, y: float, z0: float, length: float, extractor := true) -> Node3D:
	VehicleFittings.barrel(k, p, Vector3(0, y, z0), Vector3(0, y, z0 - length), 0.10, "paint", GUN_PAINT)
	if extractor:
		VehicleFittings.evacuator(k, p, Vector3(0, y, z0 - length * 0.58), 0.15, 0.62, "paint", GUN_PAINT)
	var mrs := z0 - length + 0.2
	VehicleWeapons.muzzle_sensor(k, p, Vector3(0, y + 0.12, mrs), Vector3(0.06, 0.05, 0.1), Vector3(0, y, mrs), 0.10, "gunmetal_w")
	return k._tip(p, Vector3(0, y, z0 - length - 0.05))


## A commander's cupola with its remote-controlled Kord, the gun facing
## forward: four vision blocks across the front, the hatch lid, and on the
## cupola's front the T-90's kind of mount - laid from inside under armour,
## not from the open hatch - a bracket carrying one trunnion cheek on the
## gun's left with the elevation drive on its outside, the cradle tray under
## the gun and its box on the right, chuted over into the feed.
static func _cupola_mg(k: VehicleModels, p: Node3D, pos: Vector3, mat := CAM) -> void:
	VehicleMounts.cupola(k, p, pos + Vector3(0, 0.1, 0), 0.36, 0.39, 0.2, 4, -0.825, 0.55, mat, null, Vector3(0.12, 0.07, 0.05))
	k._cyl(p, 0.3, 0.3, 0.06, pos + Vector3(0, 0.23, 0.05), Vector3.ZERO, mat, null, 14)
	var at := pos + Vector3(0.0, 0.46, -0.2)
	k._add(p, BevelMesh.make(Vector3(0.22, 0.07, 0.24), 0.01), mat, null, pos + Vector3(-0.02, 0.29, -0.2))
	k._add(p, BevelMesh.make(Vector3(0.035, 0.2, 0.18), 0.008), mat, null, at + Vector3(-0.1, -0.09, 0.0))
	k._add(p, BevelMesh.make(Vector3(0.06, 0.1, 0.13), 0.008), "gunmetal_w", null, at + Vector3(-0.15, -0.07, 0.02))
	k._cyl(p, 0.04, 0.04, 0.05, at + Vector3(-0.1, 0, 0), Z90, "gunmetal_w", null, 12)
	var g := k._pivot(p, at)
	_kord(k, g, 1.3, 1.0, 1.0)
	k._cyl(g, 0.022, 0.022, 0.05, Vector3(-0.075, 0, 0), Z90, "gunmetal_w", null, 10, false)
	k._add(g, BevelMesh.make(Vector3(0.34, 0.03, 0.32), 0.006), "gunmetal_w", null, Vector3(0.1, -0.085, 0.02))
	VehicleFittings.ammo_can(k, g, Vector3(0.2, 0.03, 0.04), OLIVE, Vector3.ZERO, Vector3(0.14, 0.2, 0.34))
	_chute(k, g, Vector3(0.145, 0.15, -0.08), Vector3(0.1, 0.17, -0.07), Vector3(0.0625, 0.05, -0.06), 0.08)
	k.gun_assembly(g, Vector3(0, 0, -1.3))


## T-100 Varsuk: the Black Eagle's wide welded turret with reactive armour on
## its cheeks, the enormous box bustle of the autoloader behind it, Drozd
## launchers on its flanks, the commander's cupola with its 12.7 mm, the long
## 125 mm with its fume extractor.
static func _varsuk(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := CAM
	var t := k._pivot(k.root, _t100(k, team))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.12, 1.16, 0.1, c, null, 22)
	k._add(t, _chamfer_loft("csat_var_tur", [-0.7, -1.55, 0.7, -1.55, 1.38, -0.95, 1.42, 0.95, 1.2, 1.2, -1.2, 1.2, -1.42, 0.95, -1.38, -0.95],
		[-0.58, -1.38, 0.58, -1.38, 1.22, -0.82, 1.27, 0.88, 1.08, 1.1, -1.08, 1.1, -1.27, 0.88, -1.22, -0.82], 0.06, 0.78, 0.07), c, null, Vector3.ZERO)
	# the bustle: a long box hung off the turret's back
	k._add(t, _chamfer_loft("csat_var_bus", [-1.1, 1.0, 1.1, 1.0, 1.05, 2.9, -1.05, 2.9], [-1.05, 1.0, 1.05, 1.0, 1.0, 2.82, -1.0, 2.82], 0.14, 0.74, 0.05), c, null, Vector3.ZERO)
	# its roof: the autoloader's access covers forward, the ammunition
	# compartment's blow-off panels aft, each a chamfered plate bolted down
	# round its edge in the turret's paint (bare dark plates read from above
	# as holes in the roof)
	for s: float in [-1.0, 1.0]:
		VehicleMounts.applique(k, t, Vector3(s * 0.5, 0.755, 2.4), Vector3(0.56, 0.4, 0.03), Vector3(-PI / 2, 0, 0), c, null, Vector2i(3, 2))
		VehicleMounts.applique(k, t, Vector3(s * 0.45, 0.76, 1.55), Vector3(0.7, 0.5, 0.05), Vector3(-PI / 2, 0, 0), c, null, Vector2i(3, 2))
	k._box(t, Vector3(0.6, 0.22, 0.04), Vector3(0.5, 0.45, 2.88), c)
	# reactive armour on the cheeks either side of the mantlet, and on the roof
	# behind them: the roof bricks lie along each cheek's top edge, square to
	# it and inside its chamfer (bricks hung over the edge would stand on
	# nothing), two on the right and one on the left, where the gunner's sight
	# takes the roof behind it
	for s: float in [-1.0, 1.0]:
		var n := Vector3(s * 0.662, 0.2, -0.75).normalized()
		_era(k, t, Vector3(s * 0.97, 0.42, -1.18), n, Vector3.UP, 2, 3, Vector3(0.26, 0.3, 0.14))
		var along := Vector3(s * 0.753, 0, 0.659)
		var roof := Vector3(s * 0.677, 0.78, -0.936) if s > 0.0 else Vector3(-0.553, 0.78, -1.045)
		_era(k, t, roof, Vector3.UP, Vector3(along.z, 0, -along.x), 1, 2 if s > 0.0 else 1, Vector3(0.3, 0.3, 0.1), 0.0, CAM, Vector2(0.03, 0.03))
	# mantlet, gun, coax; the gun's pleated canvas boot strapped round the
	# mantlet's face and tied round the barrel, as on every T-72 and T-90
	VehicleMounts.mantlet(k, t, Vector3(0.72, 0.5, 0.3), Vector3(0, 0.42, -1.58), c, null, Vector3.ZERO, Vector2(0.1, 0.26))
	k.gun_tip = _gun125(k, t, 0.42, -1.9, 5.4)
	VehicleWeapons.coax(k, t, Vector3(0.3, 0.33, -1.85), 0.3, 0.022)
	k.mg_tip = k._tip(t, Vector3(0.3, 0.33, -2.0))
	# commander's cupola (right) with the 12.7 mm, gunner's sight (left front)
	_cupola_mg(k, t, Vector3(0.6, 0.78, 0.25))
	VehicleMounts.sight(k, t, Vector3(-0.66, 0.95, -0.58), Vector3(0.4, 0.34, 0.46), [Rect2(Vector2(0, 0.03), Vector2(0.28, 0.16))], c)
	_hatch(k, t, Vector3(-0.55, 0.78, 0.35), 0.26)
	# Drozd launchers on the flanks, forward by the cheeks where the real
	# system's tubes cover the frontal arc, their radar heads on the cheeks, smoke
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.12, 0.16, 0.5), Vector3(s * 1.415, 0.4, -0.5), "gunmetal_w")
		for i in 2:
			VehicleWeapons.missile_box(k, t, Vector3(s * (1.555 + i * 0.03), 0.3 + i * 0.22, -0.57 - i * 0.04), Vector3(0.22, 0.2, 0.46), 1, 2, 0.065, "paint", OLIVE if k.wreck else GUN_PAINT, Vector3(-0.12, s * 0.25, 0), false, Vector3(-s, 0, 0))
		VehicleMounts.radar_array(k, t, Vector3(0.22, 0.14, 0.16), Vector3(s * 1.1, 0.86, -0.82), "gunmetal_w", null, Vector3(0, s * -0.7, 0))
		_smoke(k, t, Vector3(s * 1.3, 0.7, 0.35), s, 4, 0.9)
		# antennas at the bustle's back corners
		_antenna(k, t, Vector3(s * 0.8, 0.76, 2.6), 2.0 if s < 0 else 1.5)
	# the tactical number on the turret's flanks, under the smoke dischargers
	# (36 cm figures, the size a crew paints them to be read across a field,
	# on the flank's rear half, clear of the launchers' shadow even from a low
	# front quarter)
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, TAC), 0.36, Vector3(1.42, 0.06, 0.95), Vector3(1.38, 0.06, -0.95), Vector3(1.22, 0.78, -0.82), Vector3(1.27, 0.78, 0.88), Vector2(0.22, 0.33))
	# stowage on the bustle's back, a wind sensor mast
	k._bag(t, Vector3(1.6, 0.36, 0.3), Vector3(0, 0.5, 3.02), "canvas", Color(0.33, 0.33, 0.24))
	# the crew's tarpaulin rolled and strapped across the back of the bustle roof
	VehicleCloth.roll(k, t, Vector3(0, 0.91, 2.62), 0.14, 1.3, Vector3(0, 0, PI / 2), Color(0.36, 0.35, 0.26))
	VehicleMounts.mast_segment(k, t, Vector3(0.2, 0.95, 1.2), 0.35, 0.015, "gunmetal_w", null)
	k._team_mark(t, team, Vector3(1.09, 0.45, 1.55), Vector3(0.03, 0.24, 0.7))
	k._team_mark(t, team, Vector3(-1.09, 0.45, 1.55), Vector3(0.03, 0.24, 0.7))
	# spare track links hung on the bustle's flanks behind the panels, on the
	# side plate (which leans in 5 cm up its height and narrows 5 cm aft)
	for s: float in [-1.0, 1.0]:
		VehicleTracks.spare_links(k, t, Vector3(s * 1.036, 0.44, 2.5), Vector3.BACK, Vector3(s, 0.083, 0.026), 4, Vector3(0.17, 0.5, 0.045), 0.19)


## T-100X Futura: the Varsuk's hull under an experimental turret - two faceted
## wedge tiers, low and sharp-nosed, the railgun's twin flat rails in a boxy
## shroud with spacer bands, a capacitor bank at the back.
static func _futura(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := CAM
	var t := k._pivot(k.root, _t100(k, team))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.12, 1.16, 0.1, c, null, 22)
	k._add(t, _chamfer_loft("csat_fut_tur", [-0.45, -1.95, 0.45, -1.95, 1.42, -0.75, 1.48, 1.4, 1.15, 2.35, -1.15, 2.35, -1.48, 1.4, -1.42, -0.75],
		[-0.32, -1.62, 0.32, -1.62, 1.14, -0.55, 1.2, 1.3, 0.92, 2.15, -0.92, 2.15, -1.2, 1.3, -1.14, -0.55], 0.06, 0.6, 0.04), c, null, Vector3.ZERO)
	k._add(t, _chamfer_loft("csat_fut_top", [-0.3, -1.55, 0.3, -1.55, 1.06, -0.5, 1.12, 1.25, 0.86, 2.05, -0.86, 2.05, -1.12, 1.25, -1.06, -0.5],
		[-0.16, -0.95, 0.16, -0.95, 0.68, -0.25, 0.74, 1.0, 0.56, 1.7, -0.56, 1.7, -0.74, 1.0, -0.68, -0.25], 0.6, 0.86, 0.04), c, null, Vector3.ZERO)
	# seams of the panels on the faceted roof
	for s: float in [-1.0, 1.0]:
		_plate(k, t, Vector3(s * 0.46, 0.75, -1.2), Vector3(s * 0.9, 0.74, -0.3), 0.025, 0.02, "gunmetal_w", null, Vector3.UP, false)
	# the railgun: a boxy shroud round the breech end, two flat rails ahead
	# held by spacer bands, an open frame at the muzzle
	var gy := 0.42
	k._box(t, Vector3(0.5, 0.46, 2.4), Vector3(0, gy, -2.6), c)
	for i in 4:
		k._box(t, Vector3(0.52, 0.03, 0.12), Vector3(0, gy + 0.24, -1.9 - i * 0.45), "gunmetal_w", null, Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.07, 0.26, 4.0), Vector3(s * 0.085, gy, -5.75), "gunmetal_w")
		k._box(t, Vector3(0.02, 0.2, 4.0), Vector3(s * 0.045, gy, -5.75), "steel", Color(0.45, 0.4, 0.33), Vector3.ZERO, false)
	for i in 4:
		k._box(t, Vector3(0.34, 0.34, 0.1), Vector3(0, gy, -4.3 - i * 0.95), c)
	k._box(t, Vector3(0.36, 0.06, 0.22), Vector3(0, gy + 0.16, -7.68), "gunmetal_w")
	k._box(t, Vector3(0.36, 0.06, 0.22), Vector3(0, gy - 0.16, -7.68), "gunmetal_w")
	k.gun_tip = k._tip(t, Vector3(0, gy, -7.8))
	# the capacitor bank and its cooling vents at the back
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.6, 0.36, 0.7), Vector3(s * 0.48, 0.42, 2.5), c)
		VehicleFittings.grille(k, t, Vector3(s * 0.48, 0.45, 2.86), Vector2(0.5, 0.2), Vector3.ZERO, "gunmetal_w", null, 4)
		_smoke(k, t, Vector3(s * 1.18, 0.55, 0.6), s, 4, 1.0)
		_antenna(k, t, Vector3(s * 0.7, 0.75, 1.9), 1.8 if s < 0 else 1.3)
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, TAC), 0.34, Vector3(1.48, 0.06, 1.4), Vector3(1.42, 0.06, -0.75), Vector3(1.14, 0.6, -0.55), Vector3(1.2, 0.6, 1.3), Vector2(0.43, 0.4))
	# sights: the gunner's block, the commander's panoramic head, a remote MG
	VehicleMounts.sight(k, t, Vector3(-0.42, 0.98, -0.25), Vector3(0.36, 0.26, 0.4), [Rect2(Vector2(0, 0.02), Vector2(0.26, 0.12))], c)
	VehicleMounts.sight(k, t, Vector3(0.45, 1.25, 0.6), Vector3(0.3, 0.22, 0.3), [Rect2(Vector2(0, 0.01), Vector2(0.18, 0.1))], c, null, Vector3(0.08, 0.1, 0.41))
	_rcws(k, t, Vector3(-0.3, 0.86, 1.0), "hmg")
	# the side's mark on the roof's clear right half behind the commander's
	# sight (centred, the remote gun's base hid half of it)
	k._team_mark(t, team, Vector3(0.3, 0.865, 1.36), Vector3(0.5, 0.02, 0.34))


## 2S9 Sochor: the T-100 hull under a big flat-sided howitzer turret (2S35
## Koalitsiya-like) with the long 152 mm overhanging the nose, its muzzle brake
## and fume extractor, a remote 12.7 mm on the roof, a travel lock folded on
## the glacis. The barrel rides k.elev (pivot at the trunnions).
static func _sochor(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := CAM
	var m := k.root
	var ring := _t100(k, team, true)
	var t := k._pivot(m, ring + Vector3(0, 0, 0.5))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.2, 1.25, 0.1, c, null, 22)
	k._add(t, _chamfer_loft("csat_sch_tur", [-1.5, -2.0, 1.5, -2.0, 1.62, -1.5, 1.62, 2.75, -1.62, 2.75, -1.62, -1.5],
		[-1.3, -1.45, 1.3, -1.45, 1.46, -1.1, 1.48, 2.62, -1.48, 2.62, -1.46, -1.1], 0.06, 1.28, 0.08), c, null, Vector3.ZERO)
	# flat sides: a crew door, stowage boxes, vents; the ammunition door at the back
	for s: float in [-1.0, 1.0]:
		# each crew door's sealed face looks out of its own side
		VehicleDoors.leaf(k, t, Vector3(0.03, 0.85, 0.7), Vector3(s * 1.565, 0.62, 0.4), c, null, Vector3(0, 0, s * 0.11), 0, s)
		VehicleDoors.pull(k, t, Vector3(s * 1.58, 0.62, 0.15), Vector3(s * cos(0.11), sin(0.11), 0), Vector3.BACK, 0.14)
		VehicleEquipment.storage(k, t, Vector3(s * 1.72, 0.45, 1.75), Vector3(0.3, 0.42, 1.0), c, null, Vector3.ZERO)
		# a louvred vent on the side plate, which has leaned in to 1.5 m out at
		# the vent's height
		var lean := (Basis.from_euler(Vector3(0, 0, s * 0.11)) * Basis.from_euler(Vector3(0, s * PI / 2, 0))).get_euler()
		VehicleFittings.grille(k, t, Vector3(s * 1.505, 0.95, -0.6), Vector2(0.5, 0.3), lean, "gunmetal_w", null, 4)
		_smoke(k, t, Vector3(s * 1.42, 1.02, -1.25), s, 4, 0.6)
		_antenna(k, t, Vector3(s * 1.2, 1.28, 2.4), 2.0 if s < 0 else 1.5)
	# grab handles along each flank's top, which the crew climb by and hold
	# when riding on the roof, and the tarpaulin rolled across the roof's back
	for s: float in [-1.0, 1.0]:
		for hz: float in [-0.25, 0.9, 1.7, 2.35]:
			VehicleDoors.pull(k, t, Vector3(s * 1.497, 1.15, hz), Vector3(s * cos(0.11), sin(0.11), 0), Vector3.BACK, 0.3, 0.014)
	VehicleCloth.roll(k, t, Vector3(-0.72, 1.41, 2.36), 0.13, 1.0, Vector3(0, 0, PI / 2), Color(0.36, 0.35, 0.26))
	# the tactical number on the turret's flanks ahead of the crew doors
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, TAC), 0.45, Vector3(1.62, 0.06, 2.75), Vector3(1.62, 0.06, -1.5), Vector3(1.46, 1.28, -1.1), Vector3(1.48, 1.28, 2.62), Vector2(0.776, 0.36))
	VehicleDoors.leaf(k, t, Vector3(1.0, 0.7, 0.04), Vector3(0.45, 0.6, 2.69), c, null, Vector3.ZERO, 2)
	VehicleDoors.pull(k, t, Vector3(0.0, 0.6, 2.71), Vector3.BACK, Vector3.UP, 0.16)
	# roof: hatches, the commander's panoramic sight, the remote 12.7 mm
	_hatch(k, t, Vector3(0.65, 1.28, 0.5), 0.3)
	_hatch(k, t, Vector3(-0.2, 1.28, 1.6), 0.28)
	VehicleMounts.sight(k, t, Vector3(0.75, 1.68, -0.6), Vector3(0.34, 0.26, 0.34), [Rect2(Vector2(0, 0.02), Vector2(0.2, 0.12))], c, null, Vector3(0.1, 0.12, 0.41))
	VehicleMounts.sight(k, t, Vector3(-0.85, 1.42, -0.85), Vector3(0.36, 0.3, 0.44), [Rect2(Vector2(0, 0.03), Vector2(0.24, 0.14))], c)
	_rcws(k, t, Vector3(-0.65, 1.28, 0.6), "hmg")
	k._team_mark(t, team, Vector3(0.5, 1.285, 2.0), Vector3(0.7, 0.02, 0.5))
	# the crew's kit on the roof's free plate aft of the hatches, each side,
	# clear of the mark, the rolled tarpaulin and the remote gun's base (a
	# howitzer's crew lives on its turret roof: from above, 7 m² of bare plate
	# read as a box lid)
	VmCore.roof_kit(k, t, Vector3(1.0, 1.28, 1.3), 0.0, Vector2(0.44, 0.55), 0, Color(0.36, 0.35, 0.26))
	VmCore.roof_kit(k, t, Vector3(-1.0, 1.28, 1.45), 0.0, Vector2(0.42, 0.5), 1, Color(0.36, 0.35, 0.26))
	# the barrel on its trunnions: mantlet, recoil cylinders, fume extractor,
	# the long tube ending inside the double-baffle muzzle brake's sleeve
	var e := k._pivot(t, Vector3(0, 0.72, -1.5))
	k.elev = e
	VehicleMounts.mantlet(k, e, Vector3(0.82, 0.66, 0.6), Vector3(0, 0.0, -0.38), c)
	for s: float in [-1.0, 1.0]:
		VehicleFrames.ram(k, e, Vector3(s * 0.2, 0.22, -1.35), Vector3(s * 0.2, 0.22, -0.45), 0.07, "gunmetal_w", null, 0.35, Vector3.RIGHT, false, false)
	k._cyl(e, 0.22, 0.2, 0.6, Vector3(0, 0, -0.95), Vector3(PI / 2, 0, 0), "paint", GUN_PAINT, 14)
	VehicleFittings.barrel(k, e, Vector3(0, 0, -1.1), Vector3(0, 0, -6.8), 0.115, "paint", GUN_PAINT)
	VehicleFittings.evacuator(k, e, Vector3(0, 0, -3.2), 0.2, 0.7, "paint", GUN_PAINT)
	VehicleWeapons.muzzle_brake(k, e, Vector3(0, 0, -6.66), Vector3(0, 0, -7.15), Vector2(0.42, 0.36), "double", "gunmetal_w", null, 0.115)
	k.gun_tip = k._tip(e, Vector3(0, 0, -7.2))
	# the travel lock, folded down on the glacis: two arms converging from
	# their hinges on the nose to the cradle
	var gu := Vector3(0, 0.48, 1.55).normalized()
	VehicleMounts.travel_lock(k, m, Vector3(0, 1.2, -3.6), Vector3(0, 1.5, -2.64), Vector3(0, gu.z, -gu.y))


# --- Angara: T-14 Armata -----------------------------------------------------------

## A run of slat armour: horizontal bars between posts, from a to b (the
## run's bottom line), `h` tall, standing off the hull along `out`. The bars
## take `mat` (the hull's paint: the cages come painted with the tank).
static func _slats(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, h: float, out: Vector3, mat := "gunmetal_w") -> void:
	VehicleMounts.slats(k, p, a, b, h, 0.13, false, mat, null, mat)
	for at: Vector3 in [a, b]:
		VehicleFrames.beam(k, p, at + Vector3.UP * h * 0.5, at + Vector3.UP * h * 0.5 - out * 0.16, 0.04, 0.04, "gunmetal_w" if k.wreck else mat)



## T-14 hull: long and tall, the glacis faced with reactive armour, the crew
## capsule in the front with its three hatches side by side, tall skirts with
## reactive armour on their front sections, slat cages round the engine bay at
## the back; seven road wheels a side, the sprocket at the rear. Returns the
## turret ring's centre.
static func _t14(k: VehicleModels, team: int) -> Vector3:
	var m := k.root
	var c := CAM
	var hull := [
		_sec(-4.35, 1.0, 0.98, 1.08, 1.02, 1.6, 1.06, 1.56, 1.1),
		_sec(-3.9, 1.04, 0.45, 1.1, 1.0, 1.68, 1.1, 1.64, 1.3),
		_sec(-2.75, 1.04, 0.45, 1.1, 1.0, 1.68, 1.1, 1.64, 1.85),
		_sec(4.1, 1.04, 0.45, 1.1, 1.0, 1.68, 1.1, 1.64, 1.85),
		_sec(4.35, 1.0, 0.7, 1.06, 1.0, 1.62, 1.1, 1.58, 1.65)]
	k._add(m, _hull(hull, "csat_t14_hull", 0.06), c, null, Vector3.ZERO)
	_running_gear(k, m, 1.38, 0.6, Vector3(-3.9, 0.6, 0.28), Vector3(3.92, 0.6, 0.29), [-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0], 0.36, false, [-2.5, -0.5, 1.5])
	# the glacis: a grid of reactive armour blocks, the lights, tow hooks; the
	# track guards on their gussets, the front mudguards raked over the idlers
	var gu := Vector3(0, 0.75, 1.6).normalized()
	var gn := Vector3(0, 1.6, -0.75).normalized()
	var g0 := Vector3(0, 1.1, -4.35)
	_era(k, m, g0 + gu * 0.79, gn, gu, 3, 6, Vector3(0.48, 0.44, 0.12), 0.0, c, Vector2(0.03, 0.03))
	for s: float in [-1.0, 1.0]:
		_headlight(k, m, Vector3(s * 1.45, 1.25, -3.95))
		_tow(k, m, Vector3(s * 0.8, 0.88, -4.36), -1.0)
		VehicleBody.track_guard(k, m, Vector3(s * 1.72, 1.12, 0.05), Vector3(0.24, 0.05, 8.3), s, c, null, 7, 0.0, Vector2(0.4, 0.3))
		# the tow cable along each guard, ahead of the slat cages
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.76, 1.165, -3.3), Vector3(s * 1.76, 1.165, 1.0)], 0.02, 0.0, -1, Vector3.UP)
		# spare track links on the hull's flank above the guard, behind the
		# crew capsule (the plate leans in 4 cm up its height)
		VehicleTracks.spare_links(k, m, Vector3(s * 1.659, 1.5, -1.0), Vector3.BACK, Vector3(s, 0.053, 0), 4, Vector3(0.17, 0.5, 0.045), 0.19)
	# the crew capsule: three hatches abreast, periscopes ahead of each
	for i in 3:
		var hx := (i - 1) * 0.82
		_hatch(k, m, Vector3(hx, 1.85, -2.3), 0.27)
		for j in 2:
			_periscope(k, m, Vector3(hx + (j - 0.5) * 0.24, 1.87, -2.66), (j - 0.5) * 0.4)
	# tall skirts: reactive armour forward, plain plates aft; slat cages round
	# the engine bay
	for s: float in [-1.0, 1.0]:
		for i in 7:
			var z := -3.55 + i * 1.08
			VehicleEquipment.skirt(k, m, Vector3(s * 1.8, 0.8, z), Vector3(0.06, 0.66, 1.04), s, c)
			if i < 4:
				_era(k, m, Vector3(s * 1.83, 0.8, z), Vector3(s, 0, 0), Vector3.UP, 1, 3, Vector3(0.31, 0.58, 0.12))
			else:
				k._box(m, Vector3(0.07, 0.04, 1.04), Vector3(s * 1.81, 1.08, z), "gunmetal_w", null, Vector3.ZERO, false)
		_slats(k, m, Vector3(s * 1.84, 1.15, 1.25), Vector3(s * 1.84, 1.15, 4.3), 0.72, Vector3(s, 0, 0), c)
	_slats(k, m, Vector3(-1.84, 0.95, 4.5), Vector3(1.84, 0.95, 4.5), 0.92, Vector3(0, 0, 1), c)
	# engine deck: grilles, the exhaust on the left, stowage boxes on the deck
	VehicleFittings.grille(k, m, Vector3(0, 1.885, 3.1), Vector2(2.4, 1.6), Vector3(-PI / 2, 0, 0), c, null, 6)
	# (the outlet: a housing in the hull's paint with its louvres raked down,
	# as the T-14's long exhaust on the left flank has; a bare steel slab
	# there read as a black hole behind the cage, and a wreck keeps it)
	if k.wreck:
		k._box(m, Vector3(0.12, 0.4, 1.0), Vector3(-1.68, 1.5, 2.2), "gunmetal_w")
	else:
		k._box(m, Vector3(0.12, 0.4, 1.0), Vector3(-1.68, 1.5, 2.2), c)
		VehicleFittings.grille(k, m, Vector3(-1.77, 1.5, 2.2), Vector2(0.92, 0.32), _face_rot(Vector3.LEFT, Vector3.UP), c, null, 5)
	# the diesel's soot streaked back along the flank behind the cages from
	# the outlet's after end
	VehicleBody.soot(k, m, Vector3(-1.659, 1.5, 2.7), Vector3.BACK, Vector3(0.053, 0.9986, 0), Vector3(-0.9986, 0.053, 0), 1.0, 0.3)
	for s: float in [-1.0, 1.0]:
		VehicleEquipment.storage(k, m, Vector3(s * 1.3, 2.03, 3.45), Vector3(0.5, 0.36, 1.2), c)
		_taillight(k, m, Vector3(s * 1.35, 1.45, 4.36))
		_tow(k, m, Vector3(s * 0.75, 0.9, 4.36), 1.0)
	k._team_mark(m, team, Vector3(1.645, 1.5, 0.6), Vector3(0.03, 0.26, 0.8))
	k._team_mark(m, team, Vector3(-1.645, 1.5, 0.6), Vector3(0.03, 0.26, 0.8))
	return Vector3(0, 1.85, 0.55)


## T-140 Angara: the T-14's unmanned turret - a faceted casing with steeply
## sloped faces and a narrow gun slot, the 125 mm without a fume extractor,
## Afghanit launch tubes round its base and smoke launchers on its roof, the
## gunner's and commander's sights, radar panels on its corners and a remote
## 12.7 mm (or, for the command tank, a remote 30 mm turret) on top.
static func _angara(k: VehicleModels, team: int, command: bool, rng_seed := 0) -> void:
	var c := CAM
	var t := k._pivot(k.root, _t14(k, team))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.2, 1.25, 0.1, c, null, 22)
	k._add(t, _chamfer_loft("csat_ang_tur", [-0.55, -1.85, 0.55, -1.85, 1.35, -1.15, 1.45, 1.4, 1.15, 2.1, -1.15, 2.1, -1.45, 1.4, -1.35, -1.15],
		[-0.42, -1.55, 0.42, -1.55, 1.12, -1.0, 1.2, 1.3, 0.95, 1.9, -0.95, 1.9, -1.2, 1.3, -1.12, -1.0], 0.06, 0.74, 0.05), c, null, Vector3.ZERO)
	k._add(t, _chamfer_loft("csat_ang_top", [-0.9, -0.6, 0.9, -0.6, 0.95, 1.6, -0.95, 1.6], [-0.8, -0.4, 0.8, -0.4, 0.85, 1.5, -0.85, 1.5], 0.74, 0.86, 0.04), c, null, Vector3.ZERO)
	# the gun slot and its mask, the 125 mm, the coax: the slot's dark mouth
	# closed by the gun's canvas boot, strapped round the mask and tied round
	# the barrel (the slot a little narrower than the boot, so no corner of it
	# shows past the cloth)
	VehicleMounts.mantlet(k, t, Vector3(0.5, 0.42, 0.3), Vector3(0, 0.42, -1.82), c, null, Vector3.ZERO, Vector2(0.1, 0.24))
	k._box(t, Vector3(0.26, 0.26, 0.04), Vector3(0, 0.42, -1.98), "plain_dark", null, Vector3.ZERO, false)
	k.gun_tip = _gun125(k, t, 0.42, -1.98, 5.1, false)
	VehicleWeapons.coax(k, t, Vector3(0.32, 0.3, -1.85), 0.3, 0.022)
	k.mg_tip = k._tip(t, Vector3(0.32, 0.3, -2.0))
	# Afghanit: five launch tubes in a housing low on each flank, firing out
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.36, 0.3, 1.5), Vector3(s * 1.45, 0.2, -0.35), c, null, Vector3(0, s * -0.16, 0))
		# each tube's mouth angled out of the housing and a little forward
		for i in 5:
			var z := -0.95 + i * 0.3
			var a := Vector3(s * 1.5, 0.2, z)
			var out := Vector3(s * 0.32, 0, -0.14)
			VehicleWeapons.launch_tube(k, t, a + out * 0.5, 0.075, out.length(), "paint", OLIVE, null, out)
		# radar panels on the corners, each aperture facing out
		var fn := Vector3(s * 0.659, 0.18, -0.753).normalized()
		var bn := Vector3(s * 0.92, 0.15, 0.39).normalized()
		VehicleMounts.radar_array(k, t, Vector3(0.26, 0.24, 0.03), Vector3(s * 0.86, 0.46, -1.38) + fn * 0.015, "gunmetal_w", null, _face_rot(fn, Vector3.UP, true))
		VehicleMounts.radar_array(k, t, Vector3(0.26, 0.24, 0.03), Vector3(s * 1.18, 0.46, 1.67) + bn * 0.015, "gunmetal_w", null, _face_rot(bn, Vector3.UP, true))
		# the soft-kill smoke launchers on the roof
		var tubes := []
		for i in 3:
			tubes.append(Transform3D(Basis.from_euler(Vector3(-0.8, s * -0.3, 0)), Vector3(s * (0.7 + i * 0.13), 0.95, -0.62 + i * 0.05 * s)))
		VehicleFittings.smoke_bank(k, t, Vector3(s * 0.85, 0.84, -0.55), Vector3(0.5, 0.18, 0.34), Vector3(0, s * -0.3, 0), tubes, 0.045, 0.2)
		_antenna(k, t, Vector3(s * 0.85, 0.74, 1.75), 2.0 if s < 0 else 1.5)
	# the tactical number high on the casing's flanks, behind the Afghanit housings
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, TAC), 0.4, Vector3(1.45, 0.06, 1.4), Vector3(1.35, 0.06, -1.15), Vector3(1.12, 0.74, -1.0), Vector3(1.2, 0.74, 1.3), Vector2(0.21, 0.6))
	# the gunner's sight (front left) and the commander's panoramic sight
	VehicleMounts.sight(k, t, Vector3(-0.5, 1.0, -0.2), Vector3(0.44, 0.34, 0.5), [Rect2(Vector2(0, 0.03), Vector2(0.3, 0.16))], c)
	VehicleMounts.sight(k, t, Vector3(0.55, 1.4, 0.5), Vector3(0.4, 0.3, 0.4), [Rect2(Vector2(0, 0.02), Vector2(0.26, 0.14))], c, null, Vector3(0.12, 0.14, 0.54))
	# the remote weapon on top: a 12.7 mm, or the command tank's 30 mm turret
	if command:
		# the remote 30 mm module (the Epoch pattern): its armoured casing,
		# the gun's mask out of its face carrying the cannon and the coaxial
		# PKT beside it, laid with them; the optical unit on its roof, the
		# dual-feed box on its left with a chute into the casing's flank
		var rw := k._pivot(t, Vector3(-0.1, 0.86, 0.95))
		k._add(rw, _chamfer_loft("csat_ang_k30", [-0.4, -0.45, 0.4, -0.45, 0.45, 0.45, -0.45, 0.45], [-0.32, -0.32, 0.32, -0.32, 0.38, 0.38, -0.38, 0.38], 0.04, 0.42, 0.04), c, null, Vector3.ZERO)
		VehicleMounts.applique(k, rw, Vector3(0.0, 0.43, 0.12), Vector3(0.5, 0.36, 0.02), Vector3(-PI / 2, 0, 0), c, null, Vector2i(3, 2))
		var g := k._pivot(rw, Vector3(0, 0.26, -0.65))
		VehicleMounts.mantlet(k, g, Vector3(0.34, 0.24, 0.2), Vector3(0.04, 0.0, 0.12), c)
		VehicleWeapons.autocannon(k, g, Vector3.ZERO, Vector3(0, 0, -1.975), Vector2(0.06, 0.4), Vector2(0.04, 0.035), Vector2(0.055, 0.15))
		VehicleWeapons.coax(k, g, Vector3(0.14, -0.04, -0.06), 0.16, 0.018)
		k.gun_assembly(g, Vector3(0, 0, -1.975))
		VehicleMounts.sight(k, rw, Vector3(0.28, 0.56, -0.12), Vector3(0.22, 0.22, 0.28), [Rect2(Vector2(-0.035, 0.03), Vector2(0.08, 0.08)), Rect2(Vector2(0.06, 0.035), Vector2(0.05, 0.05)), Rect2(Vector2(0.04, -0.055), Vector2(0.06, 0.035))], c)
		k._add(rw, BevelMesh.make(Vector3(0.24, 0.025, 0.32), 0.008), c, null, Vector3(0.28, 0.685, -0.13))
		VehicleFittings.ammo_can(k, rw, Vector3(-0.52, 0.22, 0.05), OLIVE, Vector3.ZERO, Vector3(0.2, 0.28, 0.42))
		_plate(k, rw, Vector3(-0.45, 0.37, -0.06), Vector3(-0.37, 0.33, -0.06), 0.1, 0.03, "metal_dark", Color(0.12, 0.12, 0.11), Vector3.BACK, false)
		k.mg_tip = k._tip(rw, Vector3(0, 0.26, -2.65))
	else:
		_rcws(k, t, Vector3(-0.1, 0.86, 0.95), "hmg")
	k._team_mark(t, team, Vector3(0.0, 0.865, -0.1), Vector3(0.6, 0.02, 0.4))


# --- Tempest: KamAZ-63968 Typhoon-K -------------------------------------------------

const CANVAS_TAN := Color(0.47, 0.42, 0.31)  # on canvas_white: tints above the preset's base would clip


## Typhoon-K cab and chassis: the armoured cab-over with its two big flat
## windscreen panes, thick side windows and doors, the massive bumper with the
## headlights, a ladder of steps, mirrors on long arms; the frame, the fuel
## tank and the exhaust stack behind the cab, six wheels (one axle at the
## front, two at the back). The mission module goes on from z = -2.1.
## (`_salt` drew the roof's recognition panel apart for each mission module;
## the roof carries none now.)
static func _typhoon(k: VehicleModels, team: int, _salt := 0) -> void:
	var m := k.root
	var c := CAM
	k._box(m, Vector3(0.95, 0.28, 8.4), Vector3(0, 0.96, 0.05), "gunmetal_w")
	var cab := [
		_sec(-4.45, 0.86, 1.32, 1.04, 1.38, 1.08, 2.0, 1.03, 2.05),
		_sec(-4.15, 1.04, 1.3, 1.24, 1.36, 1.27, 2.1, 1.27, 2.1),
		_sec(-2.32, 1.04, 1.3, 1.24, 1.36, 1.27, 2.1, 1.27, 2.1),
		_sec(-2.24, 1.0, 1.34, 1.2, 1.4, 1.23, 2.1, 1.23, 2.1)]
	k._add(m, _hull(cab, "csat_typh_open_cab", 0.04, 0.03, 0.0), c, null, Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		VehicleDoors.rectangle(k, m, Vector3(side * 1.275, 1.75, -3.24), Vector2(1.30, 0.44), Vector3(0, side * PI / 2, 0), c)
	VehicleCab.upper(k, Vector2(1.27, 1.14), Vector2(2.1, 3.12), Vector2(-4.44, -4.15), -2.27, c)
	# the bumper block under the cab's nose
	k._add(m, VehicleModels.loft("csat_typh_bump", [-1.18, -4.6, 1.18, -4.6, 1.18, -3.75, -1.18, -3.75], [-1.22, -4.66, 1.22, -4.66, 1.22, -3.72, -1.22, -3.72], 0.72, 1.34, 0.03), c, null, Vector3.ZERO)
	# the windscreen: two big flat panes, a pillar between them
	var wu := Vector3(0, 1.07, 0.3).normalized()
	var wn := Vector3(0, 0.3, -1.07).normalized()
	_onface(k, m, Vector3(0, 2.6, -4.3), wn, wu, Vector3(0.12, 1.0, 0.04), c)
	_onface(k, m, Vector3(0, 3.06, -4.18), wn, wu, Vector3(2.1, 0.1, 0.06), c)
	# a wiper parked along the foot of each pane, its spindle by the outer
	# pillar (the panes lie in the cab's front face, 2.1 m up at -4.44 to
	# 3.12 m at -4.15)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.wiper(k, m, Vector3(s * 1.01, 2.161, -4.423) + wn * 0.004, Vector3(s * 0.622, 2.304, -4.382) + wn * 0.014, Vector3.RIGHT, wn, 0.62)
	# the grille on the cab front, headlights and tow hooks in the bumper
	VehicleFittings.grille(k, m, Vector3(0, 1.7, -4.51), Vector2(1.5, 0.48), Vector3(0, PI, 0), c, null, 5)
	for s: float in [-1.0, 1.0]:
		_headlight(k, m, Vector3(s * 0.88, 1.18, -4.68))
		_tow(k, m, Vector3(s * 0.45, 0.8, -4.65), -1.0)
		# the step ladder under the door, behind the front wheel
		VehicleFrames.ladder(k, m, Vector3(s * 1.1, 0.62, -2.32), 0.3, 0.33, 2, 0.3, Vector3(0, -s * PI / 2, 0))
		# mirrors on long arms
		VehicleFittings.mirror(k, m, Vector3(s * 1.55, 2.5, -4.2), Vector2(0.22, 0.42), -s * 0.3, [Vector3(s * 1.2, 2.5, -4.25)])
		# the front wheel under its faceted arch, the rear tandem
		_arch(k, m, s * 1.13, -3.05, 0.64, 0.26, 1.34, CAM, 0.85)
		k._wheel(m, Vector3(s * 1.0, 0.62, -3.05), 0.62, 0.48)
		k._wheel(m, Vector3(s * 1.0, 0.62, 1.55), 0.62, 0.48)
		k._wheel(m, Vector3(s * 1.0, 0.62, 3.0), 0.62, 0.48)
		VehicleFittings.mudflap(k, m, Vector3(s * 1.0, 0.5, 3.75), Vector2(0.5, 0.42))
		# the rear tandem's mudguard
		VehicleBody.fender(k, m, Vector3(s * 1.0, 1.35, 2.28), Vector3(0.56, 0.05, 2.4), s, "gunmetal_w")
		_taillight(k, m, Vector3(s * 0.95, 0.98, 4.48))
	# fuel tank and battery box on the frame, the exhaust stack behind the cab
	VehicleRunningGear.fuel_tank(k, m, Vector3(0.95, 0.95, -1.2), Vector3(0.5, 0.52, 1.4), 1.0, "paint", Color(0.32, 0.31, 0.25), false)
	VehicleEquipment.storage(k, m, Vector3(-0.95, 0.95, -1.5), Vector3(0.5, 0.45, 0.8), "gunmetal_w")
	VehicleFittings.exhaust(k, m, Vector3(1.05, 1.3, -2.18), Vector3.UP, 1.95, 0.06)
	# the rear underrun bar
	VehicleMounts.bumper(k, m, Vector3(2.2, 0.14, 0.14), Vector3(0, 0.75, 4.45), "paint", Color(0.3, 0.29, 0.25))
	# roof: hatch, antennas, a twin work light facing forward
	_hatch(k, m, Vector3(0.3, 3.13, -3.0), 0.3)
	_antenna(k, m, Vector3(-0.85, 3.12, -2.5), 2.0)
	VehicleFittings.light_bar(k, m, Vector3(-0.6, 3.18, -3.95), Vector3(0.3, 0.12, 0.12), [Color.WHITE, Color.WHITE], "work", Vector3.ZERO, -1.0, "gunmetal_w", null)
	k._team_mark(m, team, Vector3(0.0, 3.145, -3.7), Vector3(0.6, 0.02, 0.4))
	# (no air-recognition panel on the cab roof: even folded and faded it was
	# the loudest patch on the truck from the battle camera, a pink or orange
	# tile; a truck's crew keeps its panel in the cab)
	# the crew's own kit beside the hatch on the roof's right, where the man
	# in it can reach down for it (one hatch on a bare plate read as nothing
	# from above)
	VmCore.roof_kit(k, m, Vector3(0.88, 3.12, -3.15), 0.0, Vector2(0.3, 0.8), 3, Color(0.4, 0.38, 0.29))


## Tempest: the Typhoon-K with its mission module. `kind`: "" (troops under a
## canvas cover over armoured sides), "ammo" (crates and a loading crane),
## "repair" (a workshop body and a crane), "medical" (an armoured ambulance
## body) or "fuel" (a tank).
static func _tempest(k: VehicleModels, team: int, kind: String) -> void:
	var m := k.root
	var c := CAM
	_typhoon(k, team, 0 if kind == "" else hash(kind) & 0xffff)
	match kind:
		"cram":
			# the bare bed, the gun mount bolted down over the tandem
			_tempest_flatbed(k, 0.0, false)
			cram_mount(k, Vector3(0, 1.52, 1.3), c, true)
		"ammo":
			_tempest_flatbed(k, 0.4)
			# long missile crates stacked three high forward, rows of ammunition
			# boxes behind them, each stack on its pallet and strapped down, cans
			# at the tail. Shorter stacked cases preserve the clearance below the
			# folded boom. The last row, under the boom's head and its hook
			# block, is a layer of shorter cases, so a tarp lashed over it
			# clears the hook (at the full height the boom's end ran into it).
			for x: float in [-0.54, 0.54]:
				VehicleCargo.crate_stack(k, m, Vector3(x, 1.51, -0.55), Vector3(1.0, 0.93, 1.9), Vector3i(1, 3, 1), "paint", OLIVE, 0.1, [-0.55, 0.55], -0.08)
			for z: float in [0.95, 1.83, 2.71]:
				var high := 0.92 if z < 2.5 or k.wreck else 0.8
				VehicleCargo.crate_stack(k, m, Vector3(0, 1.51, z), Vector3(2.1, high, 0.8), Vector3i(3, 2, 1), "paint", OLIVE.darkened(0.06), 0.1, [0.0], -0.12)
			for j in 4:
				k._box(m, Vector3(0.4, 0.3, 0.55), Vector3((j - 1.5) * 0.5, 1.66, 3.8), "paint", Color(0.27, 0.29, 0.21))
			# the loading crane behind the cab on its king post, its boom folded
			# back over the load, the extension run out to the hook at its end
			var cc := Color(0.5, 0.45, 0.32)
			VehicleMounts.crane(k, m, Vector3(0.75, 1.495, -1.78), Vector3(0.75, 2.6, -1.65), Vector3(0.75, 2.6, 1.65), Vector2(0.2, 0.2), "paint", cc, Vector3.ZERO, Vector3(0.17, 0.21, 0.95), Vector3(0.36, 0.26, 0.42), [], Vector3(0.75, 2.46, 2.8), Vector3(0.75, 2.6, 2.8))
			VehicleMounts.boom_box(k, m, Vector3(0.14, 0.14, 1.2), Vector3(0.75, 2.6, 2.2), "paint", cc.darkened(0.15))
		"repair":
			_tempest_flatbed(k, 0.0)
			_tempest_box(k, -2.05, 2.15, 3.05, "csat_typh_shop")
			for s: float in [-1.0, 1.0]:
				# roller shutters on the sides, toolboxes under the body
				VehicleCargo.roller_shutter(k, m, Vector3(s * 1.25, 2.25, -0.95), Vector2(1.6, 1.15), Vector3(s, 0, 0), CAM, null, 8)
				VehicleCargo.roller_shutter(k, m, Vector3(s * 1.25, 2.25, 1.05), Vector2(1.4, 1.15), Vector3(s, 0, 0), CAM)
				VehicleEquipment.storage(k, m, Vector3(s * 1.05, 1.1, 0.0), Vector3(1.1, 0.36, 0.42), "steel", Color(0.32, 0.31, 0.25), _locker(s))
			# the workshop's back door onto the platform, hinged on its right; its
			# sill clears the body's bottom rail
			VehicleCargo.body_door(k, m, Vector3(-0.3, 2.215, 2.15), Vector2(0.9, 1.27), Vector3.BACK, 1, c)
			# the crane on the open platform behind on its king post, its boom
			# luffed down along the roof onto its rest, the hook block at its head
			VehicleMounts.crane(k, m, Vector3(0.6, 1.495, 3.3), Vector3(0.6, 3.26, 3.45), Vector3(0.6, 3.26, 0.25), Vector2(0.22, 0.24), "paint", Color(0.5, 0.45, 0.32), Vector3.ZERO, Vector3(0.22, 0.26, 1.45), Vector3(0.4, 0.3, 0.5), [Vector3(0.6, 2.6, 3.15), Vector3(0.6, 3.18, 2.2), 0.06], Vector3(0.6, 3.3, 0.18), Vector3.INF, Vector3(0.12, 0.2, 0.12))
			k._box(m, Vector3(0.1, 0.12, 0.1), Vector3(0.6, 3.1, 0.6), "gunmetal_w")
			# a spare wheel standing on the platform, the welding set's oxygen and
			# acetylene bottles in their rack against the bed side
			VehicleWheels.spare(k, m, Vector3(-0.55, 2.14, 3.6), 0.6, 0.45, Vector3(PI / 2, 0, 0))
			VehicleWheels.carrier(k, m, Vector3(-0.55, 2.14, 3.6), 0.6, 0.45, Vector3(PI / 2, 0, 0), "cradle", Vector3(-0.55, 1.5, 3.6))
			VehicleEquipment.gas_bottle(k, m, [Vector3(-0.95, 1.95, 2.55), Vector3(-0.95, 1.95, 2.8)], 0.1, 0.9, [Color(0.25, 0.32, 0.3), Color(0.5, 0.42, 0.2)], Vector3.LEFT)
		"medical":
			_tempest_flatbed(k, 0.0, false)
			_tempest_box(k, -2.05, 4.42, 3.22, "csat_typh_med")
			for s: float in [-1.0, 1.0]:
				for wz: float in [-0.6, 0.5]:
					VehicleGlazing.rectangle(k, m, Vector2(0.5, 0.34), Vector3(s * 1.255, 2.55, wz), Vector3(0, PI / 2, 0), false, null, 0.03)
				_cross(k, m, Vector3(s * 1.26, 2.4, 2.2), Vector3(s, 0, 0))
				VehicleEquipment.storage(k, m, Vector3(s * 1.05, 1.15, 0.2), Vector3(1.2, 0.36, 0.3), "steel", Color(0.32, 0.31, 0.25), _locker(s))
			# the rear door with its window and steps (its sill clear of the
			# body's bottom rail), the cross beside it, the roof's air units
			VehicleCargo.body_door(k, m, Vector3(-0.2, 2.29, 4.42), Vector2(1.0, 1.42), Vector3.BACK, 1, c)
			if not k.burnt:
				VehicleGlazing.rectangle(k, m, Vector2(0.36, 0.3), Vector3(-0.2, 2.7, 4.445), Vector3.ZERO)
			_cross(k, m, Vector3(0.75, 2.6, 4.45), Vector3(0, 0, 1))
			for sy: float in [0.95, 1.25]:
				VehicleFrames.step(k, m, Vector3(-0.2, sy, 4.62), Vector2(0.9, 0.3), Vector3.ZERO, "gunmetal_w", null)
			# (the treads carried by a stringer at each end, hung from the body's
			# bottom rail and leaning out: alone they floated behind the bumper)
			for x: float in ([] if k.wreck else [-0.66, 0.26]):
				VehicleFrames.beam(k, m, Vector3(x, 0.9, 4.73), Vector3(x, 1.52, 4.44), 0.014, 0.05, "gunmetal_w")
			k._box(m, Vector3(1.0, 0.3, 0.9), Vector3(0, 3.38, -1.2), "gunmetal_w")
			k._box(m, Vector3(0.6, 0.2, 0.6), Vector3(0.4, 3.32, 2.6), c)
			_cross(k, m, Vector3(0, 3.235, 1.0), Vector3.UP)
		"sam":
			# the Rhea: four fat canisters, two over two, and a search radar
			# under its radome with the tracking array in front of it (VmSam)
			_tempest_flatbed(k, 0.0, false)
			VmSam.battery(k, m, 1.5, 2.45, -1.5, c, null, 2, 2, Vector3(1.5, 1.3, 3.4), true)
		"fuel":
			_tempest_flatbed(k, 0.0, false)
			VehicleEquipment.vessel(k, m, Vector3(0, 2.38, 0.9), Vector3(2.36, 1.72, 5.72), [-2.1, 0.0, 2.1], c)
			# the walkway along the crown over three manholes between folding
			# handrails, the ladder up the barrel's back
			VehicleEquipment.tanker_top(k, m, Vector3(0, 2.38, 0.9), Vector3(2.36, 1.72, 5.72), c, null, Vector3(0.7, 5.0, 0.0), [-0.8, 0.8, 2.4], Vector2(0.38, 0.31), 0.25, Vector3(0.62, 1.35, 3.78), 0.5)
			for s: float in [-1.0, 1.0]:
				VehicleEquipment.storage(k, m, Vector3(s * 1.05, 1.15, 0.0), Vector3(1.4, 0.36, 0.3), "steel", Color(0.32, 0.31, 0.25), _locker(s))
			# the pump cabinet with its outlet and the hose reel at the back
			VehicleEquipment.pump_cabinet(k, m, Vector3(-0.6, 1.85, 4.1), Vector3(1.0, 0.7, 0.6), Vector3.BACK, "gunmetal_w", null, 1)
			VehicleFrames.hose_reel(k, m, Vector3(-0.6, 1.9, 4.42), 0.24, 0.5)
			if not k.burnt:
				k._box(m, Vector3(0.4, 0.3, 0.02), Vector3(0, 2.75, 3.77), "paint", Color(0.55, 0.36, 0.1), Vector3.ZERO, false)
		_:
			# troops: armoured sides, the canvas cover on its bows
			_tempest_flatbed(k, 0.62, true, true)
			var tilt := VehicleCargo.tilt_colour(k, m, CANVAS_TAN)
			VehicleCloth.canopy(k, m, [Vector2(-1.25, 2.1), Vector2(-1.12, 3.2), Vector2(-0.95, 3.3), Vector2(0.95, 3.3), Vector2(1.12, 3.2), Vector2(1.25, 2.1)], [-2.0, -1.6, -0.42, 0.76, 1.94, 3.12, 4.30, 4.38], tilt)
			var strap := tilt.darkened(0.25)
			# Over each bow the roof is cinched down by a webbing strap from
			# eave to eave, lying on the cloth as it rounds the roof's edges and
			# buckled to the eave rails, so a side curtain rolls up under it (a
			# wreck's keep the old canvas battens).
			var over: Array = []
			var section: Array[Vector2] = [Vector2(-1.25, 2.1), Vector2(-1.12, 3.2), Vector2(-0.95, 3.3), Vector2(0.95, 3.3), Vector2(1.12, 3.2), Vector2(1.25, 2.1)]
			for j in range(1, section.size() - 1):
				var d0 := section[j - 1]
				var d1 := section[j + 1]
				var d := (d1 - d0).normalized()
				over.append(section[j] + Vector2(-d.y, d.x) * 0.004)
			for i in 6:
				var z := -1.6 + i * 1.18
				if not k.wreck:
					var path: Array = []
					for q: Vector2 in over:
						path.append(Vector3(q.x, q.y, z))
					VehicleCloth.strap(k, m, path, 0.06, strap, Vector3.BACK)
					continue
				k._box(m, Vector3(1.92, 0.03, 0.08), Vector3(0, 3.31, z), "canvas_white", strap, Vector3.ZERO, false)
				for s: float in [-1.0, 1.0]:
					_plate(k, m, Vector3(s * 1.262, 2.1, z), Vector3(s * 1.132, 3.2, z), 0.08, 0.03, "canvas_white", strap, Vector3.BACK, false)
					_plate(k, m, Vector3(s * 1.135, 3.2, z), Vector3(s * 0.95, 3.31, z), 0.08, 0.03, "canvas_white", strap, Vector3.BACK, false)
			# the back flap let half down from the rear bow, hung from the
			# bow's own section and rolled up at its foot, the dim inside under
			# it (a wreck's keeps its old sheet)
			if k.wreck:
				k._box(m, Vector3(2.1, 0.9, 0.04), Vector3(0, 2.62, 4.4), "canvas_white", tilt.darkened(0.12))
			else:
				VehicleCloth.back_flap(k, m, section, 4.38, 2.7, tilt.darkened(0.06))
			for s: float in [-1.0, 1.0]:
				k._box(m, Vector3(0.06, 0.08, 0.02), Vector3(s * 0.7, 2.15, 4.43), "gunmetal_w", null, Vector3.ZERO, false)
			# the boarding ladder hung on the tailgate, its stiles toward the truck
			VehicleFrames.ladder(k, m, Vector3(0, 0.9, 4.55), 0.5, 0.3, 3, 0.05, Vector3(0, PI, 0), "gunmetal_w")


## A counter-rocket, artillery and mortar gun mount bolted to a truck's deck,
## its turntable at `at` (on the deck). Plain: the land Phalanx - a 20 mm
## six-barrelled cannon in a yoke under the tall pale radome that holds its
## search and tracking radars, the ammunition drum under the gun. `twin`: the
## Pantsir pattern - an armoured turret with a rotary 30 mm on each flank, the
## tracking radar's drum on its face and the search radar's bar over the back.
## Behind either stands the generator and electronics cabinet it runs off.
## The guns are noted as the vehicle's machine gun (k.mg_tip), so the crew lay
## them and they recoil as any mounted gun does.
static func cram_mount(k: VehicleModels, at: Vector3, cam: String, twin: bool) -> void:
	var m := k.root
	var pale: Variant = (null as Variant) if k.wreck else Color(0.7, 0.7, 0.66)
	var dome := "plain_dark" if k.wreck else "plastic"
	# the pallet it's bolted to, the cabinet and the generator behind it
	k._add(m, VehicleMounts._bevel(Vector3(2.1, 0.1, 2.4), 0.02), "gunmetal_w", null, at + Vector3(0, 0.05, 0))
	k._add(m, VehicleMounts._bevel(Vector3(1.9, 0.95, 1.0), 0.03), cam, null, at + Vector3(0, 0.475, 2.35))
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.5, 0.5, 0.03), at + Vector3(s * 0.5, 0.5, 2.86), "gunmetal_w", null, Vector3.ZERO, false)
	k._add(m, VehicleMounts._bevel(Vector3(1.5, 0.7, 0.9), 0.03), cam, null, at + Vector3(0, 0.35, -1.75))
	k._cyl(m, 0.05, 0.05, 0.5, at + Vector3(0.6, 0.95, -1.75), Vector3.ZERO, "gunmetal_w", null, 8)
	var t := k._pivot(m, at + Vector3(0, 0.1, 0))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.06, 0), 0.82, 0.9, 0.12, "gunmetal_w", null, 20)
	if not twin:
		# the barbette, the yoke's two arms, the drum between them under the gun
		k._cyl(t, 0.6, 0.72, 0.5, Vector3(0, 0.37, 0), Vector3.ZERO, cam, null, 16)
		for s: float in [-1.0, 1.0]:
			k._add(t, VehicleMounts._bevel(Vector3(0.16, 0.95, 0.6), 0.03), cam, null, Vector3(s * 0.56, 1.05, 0.0))
		k._cyl(t, 0.36, 0.36, 0.7, Vector3(0, 0.95, 0.05), Vector3(0, 0, PI / 2), "gunmetal_w", null, 14)
		# the gun out of the yoke's face, its muzzle clamp ahead
		var gy := 1.28
		k._add(t, VehicleMounts._bevel(Vector3(0.5, 0.42, 0.6), 0.03), cam, null, Vector3(0, gy, -0.25))
		var tip := VehicleWeapons.rotary(k, t, Vector3(0, gy, -0.5), Vector3(0, gy, -2.05), 6, 0.062, 0.02, [0.45, 0.9])
		k.mg_tip = k._tip(t, tip)
		# the radome: a drum with a domed crown, standing over the gun
		k._cyl(t, 0.46, 0.46, 1.05, Vector3(0, 2.1, 0.1), Vector3.ZERO, dome, pale, 18)
		VehicleMounts.radome(k, t, Vector3(0, 2.62, 0.1), Vector3(0.92, 0.6, 0.92), dome, pale)
		k._cyl(t, 0.48, 0.48, 0.06, Vector3(0, 1.58, 0.1), Vector3.ZERO, "gunmetal_w", null, 18, false)
		# the tracking radar's window low on the radome's face, the camera beside it
		k._box(t, Vector3(0.2, 0.16, 0.2), Vector3(0.6, 1.72, -0.2), "gunmetal_w")
		return
	# the armoured turret, the sloped face plate
	var b0 := [-0.8, -0.95, 0.8, -0.95, 0.95, -0.6, 0.95, 0.95, -0.95, 0.95, -0.95, -0.6]
	var b1 := [-0.62, -0.6, 0.62, -0.6, 0.78, -0.4, 0.78, 0.85, -0.78, 0.85, -0.78, -0.4]
	k._add(t, _chamfer_loft("csat_cram_tur", b0, b1, 0.12, 1.1, 0.04), cam, null, Vector3.ZERO)
	var gy2 := 0.62
	for s: float in [-1.0, 1.0]:
		# each gun's trunnion housing on the flank and the gun out of it
		k._add(t, VehicleMounts._bevel(Vector3(0.3, 0.4, 0.9), 0.03), cam, null, Vector3(s * 1.08, gy2, -0.1))
		var tip2 := VehicleWeapons.rotary(k, t, Vector3(s * 1.08, gy2, -0.55), Vector3(s * 1.08, gy2, -2.3), 6, 0.07, 0.022, [0.45, 0.9])
		if s > 0.0:
			k.mg_tip = k._tip(t, tip2)
		k._box(t, Vector3(0.2, 0.22, 0.4), Vector3(s * 1.08, gy2 - 0.3, 0.05), "gunmetal_w")
	# the tracking radar (a dish in a drum behind its cover) on the face, the
	# optical sight beside it, the search radar's bar on its post over the back
	k._cyl(t, 0.34, 0.34, 0.28, Vector3(0, 1.38, -0.4), Vector3(PI / 2, 0, 0), cam, null, 16)
	k._cyl(t, 0.29, 0.29, 0.04, Vector3(0, 1.38, -0.56), Vector3(PI / 2, 0, 0), dome, (null as Variant) if k.wreck else RADOME, 16, false)
	VehicleMounts.sight(k, t, Vector3(-0.5, 1.24, -0.3), Vector3(0.26, 0.24, 0.3), [Rect2(Vector2(0, 0.02), Vector2(0.18, 0.12))], cam)
	k._cyl(t, 0.07, 0.09, 0.5, Vector3(0, 1.35, 0.55), Vector3.ZERO, "gunmetal_w", null, 10)
	VehicleMounts.radar_array(k, t, Vector3(1.3, 0.34, 0.06), Vector3(0, 1.75, 0.55), "gunmetal_w", null, Vector3(-0.2, 0, 0))


## The Tempest's load bed from behind the cab to the tail on its subframe,
## with low armoured sides `h` tall and four stake posts a side (none when 0)
## and the headboard. `tilted`: the bed is under the troop body's canvas
## cover, its deck in the cover's shade: the sky's light is shut out as well as
## the sun's, which the renderer doesn't know, so lit like an open deck it read
## bright past the half-let-down flap; it's taken down as the tilt's liner is
## (a wreck's stays as it was).
static func _tempest_flatbed(k: VehicleModels, h: float, head := true, tilted := false) -> void:
	var deck: Variant = Color(0.46, 0.42, 0.32).darkened(0.45) if tilted and not k.wreck else (null as Variant)
	VehicleCargo.flatbed(k, k.root, -2.105, 4.445, 2.5, 1.5, CAM, null, h, 4 if h > 0.0 else 0, 1.1 if head else 0.0, 0.0, 0.14, CAM if deck != null else "", deck, Vector3(1.1, 0.08, 0.2), 0.07)


## A closed armoured box body on the bed from z0 to z1, its roof at `top`, the
## roof's edges chamfered. Its sides are left plain for the shutters, windows
## and crosses each body carries, and its doors are each body's own (the
## shelter names its own mesh, so `_key` is no longer needed).
static func _tempest_box(k: VehicleModels, z0: float, z1: float, top: float, _key: String) -> void:
	VehicleCargo.shelter(k, k.root, z0, z1, 2.5, 1.5, top, CAM, null, Rect2(), 0, 0, 0.0, 0.15, 0.0, 0)


## The rotation of an underbody locker on the side `s`: the lid of a
## VehicleEquipment.storage box becomes the door on its outer face, hinged
## along its top edge, the box's length along the truck.
static func _locker(s: float) -> Vector3:
	return Basis(Vector3(0, 0, s), Vector3(s, 0, 0), Vector3.UP).get_euler()


## A muted medical cross on a pale square laid on the face at pos, facing
## along n (gone on a wreck).
static func _cross(k: VehicleModels, p: Node3D, pos: Vector3, n: Vector3) -> void:
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3(0, 0, -1)
	VehicleMarkings.cross(k, p, pos + n * 0.006, Vector2(0.62, 0.62), _face_rot(n, up), Color(0.72, 0.7, 0.64), Color(0.48, 0.09, 0.07), 0.742, 0.226, 0.012)
