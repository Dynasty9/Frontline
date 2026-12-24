class_name VmNato
extends RefCounted
## Procedural models: NATO ground vehicles (Hunter, Prowler, Marshall, Rhino, Slammer, Panther, Bobcat, Cheetah, Scorcher, Sandstorm, HEMTT, Stomper).
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys must be unique per shape).
##
## Each family's builders have a file of their own (VmHunter, VmProwler,
## VmNato8x8, VmMerkava, VmNamer, VmHemtt, VmStomper); this one picks the
## builder by key and keeps the parts they share.

## Every model key this file builds (the Field Manual's model pages list them).
const KEYS: Array[String] = ["hunter", "hunter_hmg", "hunter_gmg", "prowler", "prowler_hmg", "prowler_at",
		"marshall", "rhino", "rhino_up", "slammer", "slammer_up", "scorcher", "sandstorm", "panther", "bobcat", "cheetah",
		"hemtt", "hemtt_cargo", "hemtt_ammo", "hemtt_repair", "hemtt_medical", "hemtt_fuel", "stomper", "hemtt_cram", "hemtt_sam"]

const GUN := Color(0.3, 0.32, 0.24)  # painted gun barrels
const STOW := Color(0.33, 0.35, 0.25)  # olive stowage, ammo cans
const BAG := Color(0.38, 0.37, 0.27)  # canvas bags and covers


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"hunter":
			VmHunter.build(k, team, "", rng_seed)
		"hunter_hmg":
			VmHunter.build(k, team, "hmg", rng_seed)
		"hunter_gmg":
			VmHunter.build(k, team, "gmg", rng_seed)
		"prowler":
			VmProwler.build(k, team, "")
		"prowler_hmg":
			VmProwler.build(k, team, "hmg")
		"prowler_at":
			VmProwler.build(k, team, "at")
		"marshall":
			VmNato8x8.marshall(k, team, rng_seed)
		"rhino":
			VmNato8x8.rhino(k, team, false, rng_seed)
		"rhino_up":
			VmNato8x8.rhino(k, team, true, rng_seed)
		"slammer":
			VmMerkava.slammer(k, team, false, rng_seed)
		"slammer_up":
			VmMerkava.slammer(k, team, true, rng_seed)
		"scorcher":
			VmMerkava.scorcher(k, team, rng_seed)
		"sandstorm":
			VmMerkava.sandstorm(k, team)
		"panther":
			VmNamer.panther(k, team, rng_seed)
		"bobcat":
			VmNamer.bobcat(k, team, rng_seed)
		"cheetah":
			VmNamer.cheetah(k, team, rng_seed)
		"hemtt":
			VmHemtt.build(k, team, "troop", rng_seed)
		"hemtt_cargo":
			VmHemtt.build(k, team, "cargo", rng_seed)
		"hemtt_ammo":
			VmHemtt.build(k, team, "ammo", rng_seed)
		"hemtt_repair":
			VmHemtt.build(k, team, "repair", rng_seed)
		"hemtt_medical":
			VmHemtt.build(k, team, "medical", rng_seed)
		"hemtt_fuel":
			VmHemtt.build(k, team, "fuel", rng_seed)
		"hemtt_cram":
			VmHemtt.build(k, team, "cram", rng_seed)
		"hemtt_sam":
			VmHemtt.build(k, team, "sam", rng_seed)
		"stomper":
			VmStomper.build(k, team)
		_:
			return false
	return true


# --- shared helpers ------------------------------------------------------------------

static func _cam(team: int) -> String:
	return "camo_tank" if team != 1 else "camo_tank_rebel"


## A plate lying on a sloped face seen side-on: its length runs from a to b
## ((z, y) points), centred on x, pushed `push` out along the face's normal
## (outward is forward/up when a -> b climbs a front face). Glass is a pane in
## its rubber seal (VehicleGlazing.rectangle) on the same box.
static func _zy(k: VehicleModels, p: Node3D, x: float, w: float, a: Vector2, b: Vector2, t: float, push: float, mat: String, col: Variant = null, shadow := true) -> Variant:
	var d := b - a
	var dn := d.normalized()
	var n := Vector2(-dn.y, dn.x)
	var c := (a + b) * 0.5 + n * push
	if mat == "glass":
		return VehicleGlazing.rectangle(k, p, Vector2(w, d.length()), Vector3(x, c.y, c.x), Vector3(atan2(d.x, d.y), 0, 0), false, col, t)
	return k._box(p, Vector3(w, d.length(), t), Vector3(x, c.y, c.x), mat, col, Vector3(atan2(d.x, d.y), 0, 0), shadow)


## A grille (VehicleFittings.grille) lying on a sloped face as _zy lays a
## plate: its length runs from a to b ((z, y) points), centred on x, w wide,
## its centre pushed `push` out along the face's normal and its slats across
## the slope. Turned over from _zy's plate, so the grille faces out of the face.
static func _zy_grille(k: VehicleModels, p: Node3D, x: float, w: float, a: Vector2, b: Vector2, push: float, mat: String, count: int) -> void:
	var d := b - a
	var dn := d.normalized()
	var c := (a + b) * 0.5 + Vector2(-dn.y, dn.x) * push
	# (the Merkava and Namer hulls' perforated armour cover, not louvres)
	VehicleFittings.grille(k, p, Vector3(x, c.y, c.x), Vector2(w, d.length()), Vector3(atan2(d.x, d.y) + PI, 0, 0), mat, null, count, false, 3)


## An access hatch (VehicleFittings.panel_hatch) lying on a sloped face as _zy
## lays a plate: its length runs from a to b ((z, y) points, a -> b climbing
## a front face), centred on x, w wide and t thick, its centre pushed `push`
## out along the face's normal. Tilted back with the face, so its lid looks
## out of the plate; hinged along its upper edge, the handle by the lower one.
static func _zy_hatch(k: VehicleModels, p: Node3D, x: float, w: float, a: Vector2, b: Vector2, t: float, push: float, mat: String, col: Variant = null) -> void:
	var d := b - a
	var dn := d.normalized()
	var c := (a + b) * 0.5 + Vector2(-dn.y, dn.x) * push
	VehicleFittings.panel_hatch(k, p, Vector3(x, c.y, c.x), Vector3(w, t, d.length()), mat, col, 1.0, true, Vector3(-atan2(d.y, d.x), 0, 0))


## A plate on a side face sloping in (seen from the front): a, b are (x, y)
## points on the right-hand side, bottom to top; s = -1 mirrors it to the left.
## Glass is a pane in its rubber seal (VehicleGlazing.rectangle), its width
## turned to run along z.
static func _xy(k: VehicleModels, p: Node3D, s: float, z: float, l: float, a: Vector2, b: Vector2, t: float, push: float, mat: String, col: Variant = null, shadow := true) -> Variant:
	var d := b - a
	var dn := d.normalized()
	var n := Vector2(dn.y, -dn.x)
	var c := (a + b) * 0.5 + n * push
	var lean := Vector3(0, 0, s * atan2(-d.x, d.y))
	if mat == "glass":
		return VehicleGlazing.rectangle(k, p, Vector2(l, d.length()), Vector3(s * c.x, c.y, z), (Basis.from_euler(lean) * Basis(Vector3.UP, PI / 2)).get_euler(), false, col, t)
	return k._box(p, Vector3(t, d.length(), l), Vector3(s * c.x, c.y, z), mat, col, lean, shadow)


## A stowage bin (VehicleEquipment.storage) standing on a side face sloping
## in, laid as _xy lays a plate: a, b the face's (x, y) points on the
## right-hand side, bottom to top, s = -1 mirrors it; the bin t deep off the
## face and l long at z, its lid on the top edge.
static func _xy_bin(k: VehicleModels, p: Node3D, s: float, z: float, l: float, a: Vector2, b: Vector2, t: float, cam: String) -> void:
	var d := b - a
	var dn := d.normalized()
	var c := (a + b) * 0.5 + Vector2(dn.y, -dn.x) * t * 0.5
	VehicleEquipment.storage(k, p, Vector3(s * c.x, c.y, z), Vector3(t, d.length(), l), cam, null, Vector3(0, 0, s * atan2(-d.x, d.y)))


## A bolt-on armour module (VehicleMounts.applique) on a side face sloping in,
## laid as _xy lays a plate: a, b the face's (x, y) points on the right-hand
## side, bottom to top, s = -1 mirrors it; the module t thick off the face,
## l long at z and as tall as the face (less `trim` top and bottom); `bolts`
## (along, up) heavy bolt heads. Returns where its outer face's middle is.
static func _xy_module(k: VehicleModels, p: Node3D, s: float, z: float, l: float, a: Vector2, b: Vector2, t: float, cam: String, bolts := Vector2i(3, 2), trim := 0.03) -> Vector3:
	var d := b - a
	var dn := d.normalized()
	var n := Vector2(dn.y, -dn.x)
	var c := (a + b) * 0.5 + n * t * 0.5
	var up := Vector3(s * dn.x, dn.y, 0)
	var out := Vector3(s * n.x, n.y, 0)
	var pm := _module_paint(k, p, Vector3(s * c.x, c.y, z), cam)
	VehicleMounts.applique(k, p, Vector3(s * c.x, c.y, z), Vector3(l, d.length() - trim * 2.0, t), Basis(up.cross(out), up, out).get_euler(), pm[0], pm[1], bolts)
	return Vector3(s * c.x, c.y, z) + out * t * 0.5


## A bolt-on armour module's paint at `at` on p, [material, colour]: the
## vehicle's own camouflage, or for about one module in eight a replacement
## bolted on after a hit, from depot stock in its plain factory paint and not
## yet camouflaged, so no two of a crew's vehicles wear their repairs alike
## (from the kit seed; scenery and wrecks keep the builders' one look).
static func _module_paint(k: VehicleModels, p: Node3D, at: Vector3, cam: String) -> Array:
	var rng := VehicleCargo.kit(k, p, at, 13)
	if rng == null or rng.randf() >= 0.125:
		return [cam, null]
	return ["paint", VehicleCargo.kit_colour(rng, MODULE_SPARE[rng.randi_range(0, MODULE_SPARE.size() - 1)], VehicleCargo.KIT_PAINT, 1.0)]


## Replacement armour modules' factory paints: NATO green, a darker green
## and desert tan.
const MODULE_SPARE: Array[Color] = [Color(0.27, 0.3, 0.2), Color(0.22, 0.25, 0.17), Color(0.5, 0.44, 0.32)]


## Armoured glass: inches of laminate, green-blue through its depth where a
## windscreen's thin pane is near black.
const ARMOR_GLASS := Color(0.08, 0.13, 0.13)


## A tactical number stencilled on a flat face: `text` h tall, centred on
## `center` (a point on the face), reading along `along` as seen from outside,
## `out` the face's outward normal (VehicleMarkings.face_text: gone with the
## paint on a wreck). Crews paint these big on turret and hull sides so a
## commander can tell his vehicles apart; from the RTS camera they're the
## detail that reads. NATO's are CARC sand in heavy stencil bars.
static func _stencil(k: VehicleModels, p: Node3D, text: String, h: float, center: Vector3, along: Vector3, out: Vector3) -> void:
	VehicleMarkings.face_text(k, p, text, h, center, along, out, VehicleMarkings.STENCIL_SAND)


## The vehicle's tactical number from its seed (VehicleMarkings.tactical_number):
## NATO numbers a vehicle by its company letter (when `company`), its platoon
## and its place in the platoon, as "B12".
static func _tac(rng_seed: int, company := true) -> String:
	return VehicleMarkings.tactical_number(rng_seed, ["ABCD", "123", "1234"] if company else ["123", "1234"], 3)


## Exhaust soot, streaked back along a face from an outlet by the slipstream:
## a smear tapering away from it (VehicleMarkings, gone with the paint on a
## wreck), laid on the plane through `origin` (the outlet's trailing edge)
## spanned by `along` (the way the exhaust trails) and `up`, `out` the
## face's outward normal; `length` long, `height` tall at the outlet.
static func _soot(k: VehicleModels, p: Node3D, origin: Vector3, along: Vector3, up: Vector3, out: Vector3, length: float, height: float) -> void:
	# Soot thins into the paint toward its edges: VehicleBody.soot's graded
	# films, which carry the hull's camouflage through the faint outer ones
	# (two flat grey and black films ended in a hard line on the green). Its
	# outermost film runs 1.18 x as long and 1.3 x as tall as the size it's
	# given, so it is given less, to cover the plate it was fitted to.
	VehicleBody.soot(k, p, origin, along, up, out, length / 1.18, height / 1.3)


## A weld run along `points` (Vector3s; a closed loop repeats its first point
## last). Armour plate is welded at its joints, and the bead's round section
## riding a lofted hull's sharp edge catches the light along it as a real
## welded, ground edge does, where a dead-sharp corner reads as CG.
static func _weld(k: VehicleModels, p: Node3D, points: Array, mat: String, r := 0.016) -> void:
	VehicleBody.bead(k, p, points, r, mat, null, 6, false)


## The level outlines ((x, z) pairs) of a loft or solid as its rings, bottom
## to top: `levels` alternates outline and height.
static func _rings(levels: Array) -> Array:
	var rings := []
	for i in range(0, levels.size(), 2):
		rings.append(VehicleModels.ring_y(VehicleModels._v2(levels[i]), levels[i + 1]))
	return rings


## Where a weld runs round the top of a solid whose top edge
## VehicleModels.solid chamfers by `b` (the same rings, so the same cut): the
## middle of each corner's chamfer facet, visited in the order of `corners`
## (top ring indices; empty: the whole ring, closed). Plate cut and welded at
## a corner is ground back to a narrow facet with the bead filling it, so the
## bead lies along the facet catching the light, never standing proud of a
## corner the chamfer has cut away. `foot` instead returns the facet's lower
## edge at those corners, where a weld up a side meets it.
static func _seated(rings: Array, b: float, corners: Array = [], foot := false) -> Array:
	var c: Array = VehicleModels._chamfered(rings, b, true)
	var mid: PackedVector3Array = c[c.size() - 2]
	var cut: PackedVector3Array = c[c.size() - 1]
	if cut.size() != mid.size() or c.size() == rings.size():
		mid = rings[rings.size() - 1]
		cut = mid
	var order := corners
	if order.is_empty():
		order = range(cut.size())
		order.append(0)
	var pts := []
	for i: int in order:
		pts.append(mid[i] if foot else (mid[i] + cut[i]) * 0.5)
	return pts


## A point on a lofted solid's side face as VehicleModels.solid triangulates
## it: a, b the lower ring's corners, c, d the upper ring's above them (c
## over a), (u, v) across from a to b and up. The face is two triangles,
## a-b-d and a-d-c, folded along a-d where the rings aren't parallel (the
## Merkava's wedge), so seams and bolts laid on it follow the plate they're on.
static func _on_loft(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Vector2) -> Vector3:
	if uv.y <= uv.x:
		return a + (b - a) * uv.x + (d - b) * uv.y
	return a + (d - c) * uv.x + (c - a) * uv.y


## That face's normal at (u, v), turned toward `out`.
static func _loft_normal(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Vector2, out: Vector3) -> Vector3:
	var n := ((b - a).cross(d - b) if uv.y <= uv.x else (d - c).cross(c - a)).normalized()
	return n if n.dot(out) >= 0.0 else -n


## A joint between armour modules across that face, from uv0 to uv1, bent
## where it crosses the fold.
static func _loft_seam(k: VehicleModels, p: Node3D, q: Array, uv0: Vector2, uv1: Vector2) -> void:
	var pts := [_on_loft(q[0], q[1], q[2], q[3], uv0)]
	var e0 := uv0.y - uv0.x
	var e1 := uv1.y - uv1.x
	if e0 * e1 < 0.0:
		pts.append(_on_loft(q[0], q[1], q[2], q[3], uv0.lerp(uv1, e0 / (e0 - e1))))
	pts.append(_on_loft(q[0], q[1], q[2], q[3], uv1))
	VehicleBody.seam(k, p, pts, 0.008)


## The frame of a part lying flat on a face: x along ex, y along ey (squared
## up to ex), z standing out of the face toward `out`.
static func _face_basis(ex: Vector3, ey: Vector3, out: Vector3) -> Basis:
	var x := ex.normalized()
	var z := x.cross(ey).normalized()
	if z.dot(out) < 0.0:
		z = -z
		x = -x
	return Basis(x, z.cross(x), z)


## Reactive armour bricks in a grid on the quad face a-b (bottom edge) /
## c-d (top edge): nu across, nv up, each brick filling its cell less a gap
## and standing th proud of the face.
static func _era(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nu: int, nv: int, out: Vector3, cam: String, th := 0.1, u0 := 0.0, u1 := 1.0) -> void:
	var ex := b - a
	var ey := (c + d) * 0.5 - (a + b) * 0.5
	var cu := ex.length() * (u1 - u0) / nu
	var cv := ey.length() / nv
	var face := _face_basis(ex, ey, out)
	var rot := face.get_euler()
	var size := Vector3(cu - 0.05, cv - 0.05, th)
	for i in nu:
		for j in nv:
			var u := u0 + (u1 - u0) * (i + 0.5) / nu
			var v := (j + 0.5) / nv
			var pt := a.lerp(b, u).lerp(c.lerp(d, u), v)
			VehicleMounts.era_brick(k, p, pt + face.z * th * 0.5, size, rot, cam)


## A round tube from a to b (roll cages, rails, booms, hoses).
static func _tube(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, r: float, mat: String, col: Variant = null, segs := 8, shadow := true) -> Variant:
	return VehicleFrames.tube(k, p, a, b, r, mat, col, segs, shadow)


## A square-section beam from a to b.
static func _beam(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, w: float, h: float, mat: String, col: Variant = null) -> Variant:
	return VehicleFrames.beam(k, p, a, b, w, h, mat, col)


## A headlight facing f (-1 forward, 1 back): housing, lens, wire guard.
static func _lamp(k: VehicleModels, p: Node3D, pos: Vector3, r := 0.08, f := -1.0, guard := true) -> void:
	VehicleFittings.lamp_unit(k, p, pos, Vector3(r * 2.6, r * 2.3, 0.12), f, [r], Rect2(), "cage" if guard else "")


## A tail light cluster (red and amber) facing back.
static func _taillight(k: VehicleModels, p: Node3D, pos: Vector3) -> void:
	VehicleFittings.tail_cluster(k, p, pos)


## A jerrycan standing upright, its face toward x (s = side it faces).
static func _jerry(k: VehicleModels, p: Node3D, pos: Vector3, col := Color(0.3, 0.33, 0.22), rot := Vector3.ZERO) -> void:
	VehicleFittings.jerrycan(k, p, pos, col, rot)


## An ammo can (olive), its long side along z.
static func _ammo_can(k: VehicleModels, p: Node3D, pos: Vector3, rot := Vector3.ZERO) -> void:
	VehicleFittings.ammo_can(k, p, pos, STOW, rot)


## A whip antenna on a base.
static func _antenna(k: VehicleModels, p: Node3D, pos: Vector3, h := 2.2) -> void:
	VehicleFittings.antenna(k, p, pos, h)


## A cluster of smoke-grenade dischargers: n tubes fanned on a bracket on the
## side s, pointing out and up; yaw turns the bank (radians about Y).
static func _smoke(k: VehicleModels, p: Node3D, pos: Vector3, s: float, n := 4, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var aim := Basis.from_euler(Vector3(0, yaw, s * -0.9))
	var tubes := []
	for i in n:
		var o := b * Vector3(0, 0.07 + (i % 2) * 0.05, (i - (n - 1) * 0.5) * 0.12)
		tubes.append(Transform3D(aim, pos + o + Vector3(s * 0.06, 0.04, 0)))
	VehicleFittings.smoke_bank(k, p, pos, Vector3(0.14, 0.1, 0.12 * n + 0.04), Vector3(0, yaw, 0), tubes, 0.042, 0.22)


## A tow shackle (a U on its pin) at pos.
static func _shackle(k: VehicleModels, p: Node3D, pos: Vector3, f := -1.0) -> void:
	VehicleFittings.tow_shackle(k, p, pos, f, Vector3(0.14, 0.12, 0.1), 0.06)


## A static spare wheel (not spinning) lying with its axle along `axis`.
static func _spare(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float, rot: Vector3, against := Vector3.INF) -> void:
	VehicleWheels.spare(k, p, pos, r, w, rot, "gunmetal_w", null, "offroad", against)


## A stowage basket hung on a turret's back (or standing on a deck): the
## open wire basket (VehicleMounts.basket) on its floor at `floor_center`,
## `size` across, high and deep, and when `back` is ahead of its front edge
## (the turret's back face at the floor's height, in z) a bracket each side
## bolted to that face and running back under the floor, the basket painted
## olive. Crews stow their bags, cans and rolls in these, and seen from above
## it's the open mesh and the kit in it that read.
static func _bustle_basket(k: VehicleModels, p: Node3D, floor_center: Vector3, size: Vector3, back: float, cam: String) -> void:
	VehicleMounts.basket(k, p, floor_center, size, "paint", STOW)
	var front := floor_center.z - size.z * 0.5
	if back >= front:
		return
	for s: float in [-1.0, 1.0]:
		var x: float = floor_center.x + s * size.x * 0.36
		_beam(k, p, Vector3(x, floor_center.y - 0.03, back - 0.04), Vector3(x, floor_center.y - 0.03, front + size.z * 0.6), 0.05, 0.04, cam)


## Non-skid coating: grit laid in the vehicle's own drab paint, so it reads a
## shade darker and duller than the plate round it, never black (a near-black
## patch read from the RTS camera as a hole in the roof).
const NONSKID := Color(0.25, 0.27, 0.21)


## A non-skid walkway: the gritty coating laid where the crew climb and stand
## on a deck or roof, flat on the face at `center` (its top), `size` across
## and along, turned by `yaw`. Darker and rougher than the paint round it, so
## a big flat roof shows where it's walked on from the RTS camera, as real
## armour's do.
static func _walkway(k: VehicleModels, p: Node3D, center: Vector3, size: Vector2, yaw := 0.0) -> void:
	k._box(p, Vector3(size.x, 0.006, size.y), center + Vector3(0, 0.003, 0), "nonslip", NONSKID, Vector3(0, yaw, 0), false)


## The subdued identification panel (VehicleModels._team_mark).
static func _team_mark(k: VehicleModels, p: Node3D, team: int, pos: Vector3, s: Vector3) -> void:
	k._team_mark(p, team, pos, s)


## A seat: pan and back, facing f (-1 forward). A light vehicle's crew seats
## are covered in Cordura nylon, finer and with more sheen than the canvas of
## its benches (a wreck's stay the canvas that burns away), each with its
## four-point harness lying in it (VehicleCloth.harness).
static func _seat(k: VehicleModels, p: Node3D, pos: Vector3, f := -1.0, yaw := 0.0) -> void:
	var rot := Vector3(0, yaw + (PI if f > 0.0 else 0.0), 0)
	VehicleCab.seat(k, p, pos, Vector3(0.46, 0.5, 0.46), rot, Color(0.20, 0.21, 0.17), "canvas" if k.wreck else "nylon")
	VehicleCloth.harness(k, p, pos, Vector3(0.46, 0.5, 0.46), rot)


# --- weapons -----------------------------------------------------------------------

## A remote weapon station's ammunition box hung on its cradle (in the
## cradle's space): `center` and `size` the box's, `side` the side of the gun
## it hangs on, the flexible feed chute arching from the mouth in its lid,
## up over the yoke arm's bearing and down into the gun's feedway at `feed`
## (the chute `width` along the gun, as wide as a round is long). A station's
## gunner never touches the gun: a few hundred rounds ride in the box and the
## chute's articulated links feed them in at any elevation, the box going up
## and down with the gun on the cradle.
static func _rws_box(k: VehicleModels, cr: Node3D, center: Vector3, size: Vector3, side: float, feed: Vector3, width: float) -> void:
	# the box: its body, the lid clamped down over it, the lid's two latches
	# on the outboard face and the carrying handle on its end
	k._box(cr, size, center, "paint", STOW)
	var top := center.y + size.y * 0.5
	k._box(cr, Vector3(size.x + 0.012, 0.028, size.z + 0.012), Vector3(center.x, top + 0.008, center.z), "paint", STOW)
	for z: float in [-0.3, 0.3]:
		k._box(cr, Vector3(0.014, 0.05, 0.034), Vector3(center.x + side * (size.x * 0.5 + 0.007), top - 0.02, center.z + size.z * z), "gunmetal_w", null, Vector3.ZERO, false)
	VehicleDoors.pull(k, cr, Vector3(center.x, center.y + 0.02, center.z + size.z * 0.5 + 0.004), Vector3.BACK, Vector3.RIGHT, 0.1, 0.007, "gunmetal_w")
	# the chute's collar on the lid's inboard edge, where it leaves the box
	var mouth := Vector3(center.x - side * (size.x * 0.5 - 0.05), top + 0.03, feed.z)
	k._box(cr, Vector3(0.07, 0.03, width + 0.02), mouth - Vector3(0, 0.01, 0), "metal_dark", null, Vector3.ZERO, false)
	# the chute: one link every few centimetres along a curve that leaves the
	# lid straight up and enters the feedway level, each link the same steel
	# pressing (one mesh) laid along the curve, a dark gap between them
	var a := Vector2(mouth.x, mouth.y)
	var b := Vector2(feed.x + side * 0.012, feed.y)
	# (a box close beside the gun gets a tighter loop)
	var reach := absf(a.x - b.x)
	var c1 := a + Vector2(0, clampf(reach * 0.9, 0.12, 0.2))
	var c2 := b + Vector2(side * maxf(0.05, reach * 0.7), 0.0)
	var pts: Array[Vector2] = []
	for i in 25:
		var u := i / 24.0
		var v := 1.0 - u
		pts.append(a * v * v * v + c1 * 3.0 * v * v * u + c2 * 3.0 * v * u * u + b * u * u * u)
	var pitch := 0.03
	var run := 0.0
	var next := pitch * 0.5
	for i in pts.size() - 1:
		var d := pts[i + 1] - pts[i]
		var l := d.length()
		while next <= run + l:
			var at := pts[i] + d * ((next - run) / l)
			k._box(cr, Vector3(pitch * 0.8, 0.04, width), Vector3(at.x, at.y, feed.z), "gunmetal_w", null, Vector3(0, 0, atan2(d.y, d.x)), false)
			next += pitch
		run += l
	# the feedway's adapter on the receiver's side, the chute's last link in it
	k._box(cr, Vector3(0.02, 0.05, width * 0.8), Vector3(feed.x + side * 0.006, feed.y, feed.z), "metal_dark", null, Vector3.ZERO, false)


## A remote station's sensor unit, its centre at `center` (on the cradle, so
## it looks where the gun points): the armoured box with its three windows in
## the front, the big thermal imager's beside the day camera's over the laser
## rangefinder's, and its ballistic door swung up on its hinge over them as a
## brow against the sun (the crew close it on the move, against stones and
## fragments).
static func _rws_sensor(k: VehicleModels, cr: Node3D, center: Vector3, cam: String) -> void:
	var size := Vector3(0.24, 0.26, 0.36)
	VehicleMounts.sight(k, cr, center, size, [Rect2(Vector2(0.04, 0.0), Vector2(0.09, 0.09)), Rect2(Vector2(-0.065, 0.025), Vector2(0.06, 0.05)), Rect2(Vector2(-0.065, -0.06), Vector2(0.05, 0.035))], cam)
	# the door: hinged along the box's top front edge and lifted 25 degrees
	# past level, the hinge's knuckles along the edge
	var hinge := center + Vector3(0, size.y * 0.5, -size.z * 0.5)
	var lift := 0.44
	k._box(cr, Vector3(size.x + 0.02, 0.022, 0.24), hinge + Vector3(0, sin(lift) * 0.12 + 0.011, -cos(lift) * 0.12), cam, null, Vector3(lift, 0, 0))
	k._cyl(cr, 0.014, 0.014, size.x * 0.9, hinge + Vector3(0, 0.006, 0), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8, false)


## A remote weapon station (CROWS / Samson pattern) on a roof at pos: the
## mount ring and the azimuth drive, the yoke's two arms and, on the trunnions
## between them, the cradle that elevates whole: the gun, the sensor head
## outboard on its left and the ammunition box outboard on its right, the
## chute arching over the arm into the gun's feed, as a real station's does,
## so the sight always looks where the gun points. gun: "hmg", "gmg" or
## "both" (HMG left, GMG right; `fires` names the one the vehicle shoots,
## whose muzzle is k.mg_tip); sc scales the whole station. Becomes
## k.turret, k.mg_tip at the gun's muzzle - on a tank's turret roof, put
## k.turret back to the main turret afterwards (the station turns with it).
static func _rcws(k: VehicleModels, p: Node3D, pos: Vector3, gun: String, cam: String, sc := 1.0, fires := "hmg") -> Node3D:
	var t := k._pivot(p, pos)
	t.scale = Vector3.ONE * sc
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 0.34, 0.38, 0.1, cam, null, 16)
	# the azimuth drive's housing on the ring: a low armoured box with its
	# corners cut, painted with the vehicle
	k._add(t, VehicleModels.loft("nato_rws_base", [-0.2, -0.3, 0.2, -0.3, 0.3, -0.18, 0.3, 0.22, 0.22, 0.3, -0.22, 0.3, -0.3, 0.22, -0.3, -0.18], [-0.18, -0.28, 0.18, -0.28, 0.28, -0.16, 0.28, 0.2, 0.2, 0.28, -0.2, 0.28, -0.28, 0.2, -0.28, -0.16], 0.1, 0.25, 0.02), cam, null, Vector3.ZERO)
	var gy := 0.52
	if gun == "both":
		# Samson-style: the elevation drive's wide box between the two guns,
		# the sensor unit on it (laid on its own mirror), and the guns on one
		# cradle through the box, elevating together, each fed from a box hung
		# on its outboard side
		VehicleMounts.mantlet(k, t, Vector3(0.62, 0.34, 0.6), Vector3(0, 0.36, 0.05), cam)
		_rws_sensor(k, t, Vector3(0, 0.66, -0.02), cam)
		for s: float in [-1.0, 1.0]:
			k._cyl(t, 0.07, 0.07, 0.03, Vector3(s * 0.32, 0.42, -0.05), Vector3(0, 0, PI / 2), "gunmetal_w", null, 14)
		# (the cradle's origin sits on the gun the vehicle fires, so that gun
		# lies straight down its axis: the model lays the cradle by it)
		var ox := -0.86 if fires == "gmg" else 0.0
		var o := Vector3(ox, 0, 0)
		var bc := k._pivot(t, Vector3(-0.42 - ox, 0.42, -0.05))
		# the .50's cradle: its tray and cheeks, the box on the left
		k._box(bc, Vector3(0.24, 0.02, 0.5), Vector3(0, -0.15, -0.02) + o, "gunmetal_w")
		for x: float in [-0.11, 0.11]:
			k._box(bc, Vector3(0.016, 0.15, 0.42), Vector3(x, -0.07, -0.02) + o, "gunmetal_w")
		var a := VehicleWeapons.hmg(k, bc, o, Vector3(0, 0, -1.69) + o, 1.0, 0.0)
		_rws_box(k, bc, Vector3(-0.2, -0.08, 0.03) + o, Vector3(0.16, 0.26, 0.4), -1.0, Vector3(-0.071, 0.072, 0.03) + o, 0.15)
		# the grenade gun's, its outboard cheek carrying its box on the right
		k._box(bc, Vector3(0.3, 0.02, 0.5), Vector3(0.86, -0.15, -0.02) + o, "gunmetal_w")
		k._box(bc, Vector3(0.016, 0.17, 0.42), Vector3(1.0, -0.07, 0.02) + o, "gunmetal_w")
		var g := VehicleWeapons.gmg(k, bc, Vector3(0.86, 0, 0) + o, Vector3(0.86, 0, -0.9) + o, 1.0, 0.0, true, "gunmetal_w", STOW, 0.24, "mk19")
		_rws_box(k, bc, Vector3(1.1, -0.08, 0.06) + o, Vector3(0.18, 0.28, 0.42), 1.0, Vector3(0.98, 0.07, 0.06) + o, 0.13)
		var fired := g if fires == "gmg" else a
		var at := bc.position  # (the assembly folds the cradle away)
		k.gun_assembly(bc, fired)
		k.mg_tip = k._tip(t, at + fired)
		_smoke(k, t, Vector3(0, 0.3, 0.38), 1.0, 3, PI / 2)
		return t
	# the cradle's trunnions at the receiver's centre (the grenade gun's sits
	# a little further forward on it)
	var gz := -0.05 if gun == "gmg" else 0.0
	# the yoke: an arm each side up off the drive, its bearing hub round the
	# trunnion (round, so the chute arching over it clears it at any lay)
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.06, gy - 0.23, 0.24), Vector3(s * 0.2, (gy + 0.23) * 0.5, gz), cam)
		k._cyl(t, 0.075, 0.075, 0.06, Vector3(s * 0.2, gy, gz), Vector3(0, 0, PI / 2), cam, null, 14)
		# the harness out of the drive's back, clipped up the arm's back edge
		# and into its bearing: the sight's video and the elevation motor's
		# power cross the trunnion there
		VehicleFrames.cable(k, t, [Vector3(s * 0.1, 0.25, 0.26), Vector3(s * 0.12, 0.3, gz + 0.17), Vector3(s * 0.19, 0.36, gz + 0.135), Vector3(s * 0.19, gy - 0.07, gz + 0.13), Vector3(s * 0.19, gy - 0.03, gz + 0.07)], 0.012, 0.0, "rubber", null, false)
	# the cradle, elevating on the trunnions with everything it carries: the
	# tray the gun's trunnion block is pinned to and the cheeks either side
	var cr := k._pivot(t, Vector3(0, gy, gz))
	k._box(cr, Vector3(0.3, 0.02, 0.5), Vector3(0, -0.15, -0.02), "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		k._box(cr, Vector3(0.016, 0.15, 0.42), Vector3(s * 0.15, -0.07, -0.02), "gunmetal_w")
		# the trunnion's bearing cap outboard of the arm, and the bracket off it
		# that carries the sight head (left) or the ammunition box (right)
		k._cyl(cr, 0.042, 0.042, 0.016, Vector3(s * 0.238, 0, 0), Vector3(0, 0, PI / 2), "metal_dark", null, 12, false)
		k._box(cr, Vector3(0.014, 0.17, 0.2), Vector3(s * 0.253, -0.04, 0.02), "gunmetal_w")
	var tip: Vector3
	var feed: Vector3
	if gun == "gmg":
		tip = VehicleWeapons.gmg(k, cr, Vector3.ZERO, Vector3(0, 0, -0.9), 1.0, 0.0, true, "gunmetal_w", STOW, 0.24, "mk19")
		feed = Vector3(0.12, 0.07, 0.06)
		_rws_box(k, cr, Vector3(0.37, -0.08, 0.06), Vector3(0.22, 0.28, 0.42), 1.0, feed, 0.13)
	else:
		tip = VehicleWeapons.hmg(k, cr, Vector3.ZERO, Vector3(0, 0, -1.69), 1.0, 0.0)
		feed = Vector3(0.071, 0.072, 0.03)
		_rws_box(k, cr, Vector3(0.37, -0.07, 0.03), Vector3(0.2, 0.28, 0.42), 1.0, feed, 0.15)
	_rws_sensor(k, cr, Vector3(-0.38, 0.06, -0.06), cam)
	# the firing solenoid's lead from the cradle cheek to the gun's back plate
	VehicleFrames.cable(k, cr, [Vector3(0.15, -0.02, 0.17), Vector3(0.08, 0.0, 0.345)], 0.008, 0.03, "rubber", null, false)
	k.gun_assembly(cr, tip)
	k.mg_tip = k._tip(t, Vector3(0, gy, gz) + tip)
	return t


# --- Hunter: Oshkosh M-ATV ---------------------------------------------------------
# --- Prowler: Polaris DAGOR ---------------------------------------------------------
# --- 8x8s: Marshall (Patria AMV), Rhino (Rooikat MTTD) ---------------------------------
# --- tracked: the Merkava IV family ----------------------------------------------------
# --- tracked: the Namer family ---------------------------------------------------------
# --- HEMTT: Oshkosh M977 family ----------------------------------------------------------
# --- Stomper: NREC Crusher UGCV ----------------------------------------------------------


# --- parts shared by several vehicles' builders ----------------------------------------

## A track belt seen side-on, as a loop of link plates round the drive
## sprocket (front: z, y, r), the road wheels' bottoms (z0..z1 at ground) and
## the idler (rear: z, y, r), back along the top run. x is the belt's centre,
## w its width.
static func _track_loop(k: VehicleModels, m: Node3D, x: float, w: float, front: Vector3, rear: Vector3, z0: float, z1: float, th := 0.08) -> void:
	var pts: Array[Vector2] = []
	for i in 5:
		var a := deg_to_rad(90.0 + i * 30.0)
		pts.append(Vector2(front.x + cos(a) * front.z, front.y + sin(a) * front.z))
	pts.append(Vector2(z0, th))
	pts.append(Vector2(z1, th))
	for i in 5:
		var a := deg_to_rad(-60.0 + i * 37.5)
		pts.append(Vector2(rear.x + cos(a) * rear.z, rear.y + sin(a) * rear.z))
	VehicleTracks.shoes(k, m, x, w, PackedVector2Array(pts), th, 0.20, true, true)


## A tracked vehicle's road wheel: rubber tyre, the dished disc standing
## proud of it, the hub with its bolt ring. Lighter than k._wheel (a tank has
## sixteen of these) but registered the same way, so it spins.
static func _road_wheel(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float) -> Node3D:
	return VehicleWheels.road(k, p, pos, r, w)


## The Merkava IV's running gear either side: the track belt, six road wheels,
## the drive sprocket forward (front engine), the idler aft.
static func _mk_running(k: VehicleModels, m: Node3D) -> void:
	var tx := 1.42
	for s: float in [-1.0, 1.0]:
		_track_loop(k, m, s * tx, 0.64, Vector3(-3.28, 0.86, 0.36), Vector3(3.3, 0.66, 0.34), -2.55, 2.55)
		for i in 6:
			_road_wheel(k, m, Vector3(s * tx, 0.45, -2.45 + i * 0.98), 0.38, 0.56)
		VehicleWheels.sprocket(k, m, Vector3(s * tx, 0.86, -3.28), 0.36, 0.5, "gunmetal_w", null, 14)
		_road_wheel(k, m, Vector3(s * tx, 0.66, 3.3), 0.3, 0.5)
