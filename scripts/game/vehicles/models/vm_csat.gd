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
##
## Each family's builders have a file of their own (VmIfrit, VmQilin, VmMarid,
## VmStalker, VmT100, VmArmata, VmTempest); this one picks the builder by key
## and keeps the parts they share.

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
			VmIfrit.build(k, team, "")
		"ifrit_hmg":
			VmIfrit.build(k, team, "hmg")
		"ifrit_gmg":
			VmIfrit.build(k, team, "gmg")
		"qilin":
			VmQilin.build(k, team, "")
		"qilin_mg":
			VmQilin.build(k, team, "mg")
		"qilin_at":
			VmQilin.build(k, team, "at")
		"marid":
			VmMarid.build(k, team, rng_seed)
		"kamysh":
			VmStalker.kamysh(k, team, rng_seed)
		"tigris":
			VmStalker.tigris(k, team, rng_seed)
		"varsuk":
			VmT100.varsuk(k, team, rng_seed)
		"futura":
			VmT100.futura(k, team, rng_seed)
		"sochor":
			VmT100.sochor(k, team, rng_seed)
		"angara":
			VmArmata.build(k, team, false, rng_seed)
		"angara_k":
			VmArmata.build(k, team, true, rng_seed)
		"tempest":
			VmTempest.build(k, team, "")
		"tempest_ammo":
			VmTempest.build(k, team, "ammo")
		"tempest_repair":
			VmTempest.build(k, team, "repair")
		"tempest_medical":
			VmTempest.build(k, team, "medical")
		"tempest_cram":
			VmTempest.build(k, team, "cram")
		"tempest_fuel":
			VmTempest.build(k, team, "fuel")
		"tempest_sam":
			VmTempest.build(k, team, "sam")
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
# --- Qilin: ST Kinetics LSV Mk II --------------------------------------------------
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
# --- Kamysh and Tigris: BM-2T Stalker -----------------------------------------------
# --- Varsuk, Futura, Sochor: the T-100 hull ----------------------------------------
# --- Angara: T-14 Armata -----------------------------------------------------------
# --- Tempest: KamAZ-63968 Typhoon-K -------------------------------------------------


# --- parts shared by several vehicles' builders ----------------------------------------

## Armoured glass: laminated blocks several centimetres thick, whose depth
## turns the light through them green-black (a thin pane's blue-grey read as
## opaque navy on an armoured car).
const ARMOR_GLASS := Color(0.05, 0.08, 0.065)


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


const GUN_PAINT := Color(0.43, 0.39, 0.3)


## A tracking radar's fibreglass radome: pale grey, weathered toward the hull.
const RADOME := Color(0.46, 0.46, 0.42)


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


## A run of slat armour: horizontal bars between posts, from a to b (the
## run's bottom line), `h` tall, standing off the hull along `out`. The bars
## take `mat` (the hull's paint: the cages come painted with the tank).
static func _slats(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, h: float, out: Vector3, mat := "gunmetal_w") -> void:
	VehicleMounts.slats(k, p, a, b, h, 0.13, false, mat, null, mat)
	for at: Vector3 in [a, b]:
		VehicleFrames.beam(k, p, at + Vector3.UP * h * 0.5, at + Vector3.UP * h * 0.5 - out * 0.16, 0.04, 0.04, "gunmetal_w" if k.wreck else mat)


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
