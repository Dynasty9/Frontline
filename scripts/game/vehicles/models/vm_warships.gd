class_name VmWarships
extends RefCounted
## Procedural models: the warships (Warship) - the torpedo boat, the cruiser
## and the battleship. Conventions as in VmShips (whose hull lofting, paint
## bands, deck plates, decals and small fittings these share): local -Z is the
## bow, metres, y = 0 the keel, DRAFT the waterline's height above it.
##
## They're built to the game's scale, as the guns' ranges are (see
## VehicleRoster): a cruiser 66 m, a battleship 92 m, the ships shortened and
## their superstructures gathered up, but every gun, mount, door, rail and
## radar on them at its real size, so they stand by a patrol ship or a man on
## the beach as the real ships would. Each side has its own: the Coalition's
## (a Norrköping, a Ticonderoga, an Iowa) in US Navy haze grey on dark grey
## non-skid, the battleship's decks teak; CSAT's (a Shershen, a Slava, the
## unbuilt Project 24) in the Russian navy's bluish grey, its decks the red-
## brown of Soviet deck paint, with their own guns, masts and radars.

## Every model key this file builds (the Field Manual's model pages list them).
const KEYS: Array[String] = ["torpedo_boat", "cruiser", "battleship"]

## The waterline's height above the keel for each hull.
const DRAFT := {"torpedo_boat": 1.3, "cruiser": 2.6, "battleship": 3.4}

## Hulls (see VmShips._station for what each value is).
## The torpedo boat: a long, low hard-chine steel hull with a flared bow.
const TB := {"z0": 16.6, "len": 34.0, "b": 3.2, "bc": 2.95, "kh": 0.12, "yd0": 2.55, "yd1": 3.45, "bw0": 0.0, "bw1": 0.55,
	"bws": 0.72, "bwe": 0.97, "dr0": 0.22, "dr1": 0.95, "fore": 0.66, "kp": 2.4, "ent": 0.5, "entc": 0.38, "pb": 2.2, "pc": 1.5,
	"cl": 0.3, "tr": 0.94, "tru": 0.2, "wl0": 1.0, "wl1": 1.55,
	"us": [0.0, 0.05, 0.1, 0.16, 0.22, 0.3, 0.38, 0.46, 0.54, 0.6, 0.66, 0.72, 0.77, 0.82, 0.86, 0.9, 0.93, 0.955, 0.975, 0.99, 1.0]}
## The cruiser: a fine round-bilge destroyer hull, its sheer rising to a high
## flared bow, a narrow transom.
const CR := {"z0": 32.5, "len": 66.0, "b": 4.5, "bc": 4.3, "kh": 0.16, "yd0": 4.9, "ydm": 4.8, "um": 0.3, "yd1": 6.7, "dp": 2.4,
	"bw0": 0.0, "bw1": 0.9, "bws": 0.8, "bwe": 0.97, "dr0": 0.1, "dr1": 0.8, "fore": 0.78, "kp": 2.2, "ent": 0.46, "entc": 0.36,
	"pb": 2.0, "pc": 1.6, "cl": 0.15, "tr": 0.86, "tru": 0.22, "e0": 2.6, "e1": 1.3, "wl0": 2.2, "wl1": 2.95,
	"us": [0.0, 0.03, 0.07, 0.12, 0.18, 0.24, 0.3, 0.36, 0.42, 0.48, 0.54, 0.6, 0.66, 0.71, 0.76, 0.8, 0.84, 0.88, 0.91, 0.94, 0.96, 0.98, 0.992, 1.0]}
## The battleship: long and full amidships behind her armour belt, the bow
## fine and raked with the Iowas' bulbous forefoot left out, the stern round.
const BB := {"z0": 45.5, "len": 92.0, "b": 6.5, "bc": 6.35, "kh": 0.2, "yd0": 6.0, "ydm": 5.9, "um": 0.36, "yd1": 8.3, "dp": 2.2,
	"bw0": 0.0, "bw1": 0.6, "bws": 0.86, "bwe": 0.98, "dr0": 0.04, "dr1": 0.7, "fore": 0.82, "kp": 2.0, "ent": 0.5, "entc": 0.4,
	"pb": 2.3, "pc": 1.9, "cl": 0.1, "tr": 0.72, "tru": 0.16, "e0": 3.2, "e1": 1.4, "wl0": 2.9, "wl1": 3.75,
	"us": [0.0, 0.02, 0.05, 0.09, 0.14, 0.2, 0.26, 0.32, 0.38, 0.44, 0.5, 0.56, 0.62, 0.67, 0.72, 0.77, 0.81, 0.85, 0.88, 0.91, 0.94, 0.96, 0.98, 0.992, 1.0]}

const RED := Color(0.32, 0.12, 0.1)  # anti-fouling below the boot-top
const BOOT := Color(0.06, 0.06, 0.065)
const GLASS := Color(0.08, 0.1, 0.12)
const WHITE := Color(0.86, 0.86, 0.83)


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"torpedo_boat":
			_torpedo_boat(k, team, rng_seed)
		"cruiser":
			_cruiser(k, team, rng_seed)
		"battleship":
			_battleship(k, team, rng_seed)
		_:
			return false
	return true


## The side's paint: hull and superstructure greys, deck, and whose ship it is.
static func _pal(team: int) -> Dictionary:
	if team == 1:
		# the Russian navy's bluish-grey, its decks red-brown
		return {"hull": Color(0.4, 0.45, 0.49), "sup": Color(0.44, 0.49, 0.53), "deck": Color(0.3, 0.19, 0.16), "csat": true}
	return {"hull": VmShips.HAZE, "sup": VmShips.HAZE.lightened(0.05), "deck": Color(0.24, 0.25, 0.26), "csat": false}


# --- shared construction -------------------------------------------------------------

## The hull: its three painted bands, the bulwark at the bow, the deck plate
## (`deck_kind` its surface), a rubbing strake and a toe rail along the deck's
## edge, draft marks and the hull number.
static func _hull(k: VehicleModels, m: Node3D, p: Dictionary, key: String, pal: Dictionary, deck_kind: String, number: String, num_z: float, num_h: float) -> void:
	var hc: Color = pal.hull
	VmShips._hull_bands(k, m, p, ["plain", RED, "plain", BOOT, "plain", hc], "plain", hc, 0.07, float(p["bws"]) - 0.05)
	var deck_col: Color = pal.deck if deck_kind != "wood" else Color(0.55, 0.43, 0.3)
	k._add(m, VmShips._deck_mesh("ws_%s_deck" % key, VmShips._hull(p), 0.06, 0.014), "plain" if k.wreck else deck_kind, deck_col, Vector3.ZERO)
	var zt: float = p["z0"]
	for s: float in [-1.0, 1.0]:
		var rub := []
		var toe := []
		for st: Array in VmShips._hull(p, 0.0, 0.985):
			var d: float = st[2]
			rub.append(Vector3(s * (VmBoat._hw(st[1], d - 0.3) + 0.03), d - 0.3, st[0]))
			toe.append(Vector3(s * (VmBoat._hw(st[1], d) - 0.04), d + 0.05, st[0]))
		k._add(m, VmBoat._strip("ws_%s_rub%d" % [key, int(s)], rub, 0.05, 0.07), "plain", hc.darkened(0.15), Vector3.ZERO)
		k._add(m, VmBoat._strip("ws_%s_toe%d" % [key, int(s)], toe, 0.03, 0.06), "plain", hc, Vector3.ZERO)
		if number != "":
			VmShips._digits(k, m, p, s, number, num_z, float(p["wl1"]) + (VmShips._dk(p, num_z) - float(p["wl1"])) * 0.55, num_h, WHITE, Color(0.06, 0.06, 0.06))
		# draft marks at the stem and the stern
		for i in 5:
			var y := float(p["wl0"]) - 0.6 + i * 0.4
			VmShips._decal(k, m, p, s, VmShips._stem_z(p, y) + 0.5, y, 0.22, 0.06, "plain", WHITE)
			VmShips._decal(k, m, p, s, zt - 0.3, y, 0.22, 0.06, "plain", WHITE)
		# the hawse pipe the anchor chain runs out of, the anchor stowed in it
		var hz := VmShips._stem_z(p, VmShips._dk(p, VmShips._stem_z(p, 4.0))) + float(p["len"]) * 0.05
		var hy := VmShips._dk(p, hz) - 0.9 - float(p["len"]) * 0.006
		var tf := VmShips._surf(p, s, hz, hy)
		var asz := float(p["b"]) * 0.18
		k._cyl(m, asz * 0.42, asz * 0.42, 0.1, tf.origin + tf.basis.z * 0.02, (tf.basis * Basis(Vector3.RIGHT, PI / 2)).get_euler(), "plain_dark", Color(0.05, 0.05, 0.05), 14, false)
		VmShips._bx(k, m, Vector3(0.12, asz * 1.6, asz * 0.9), tf.origin + tf.basis.z * 0.08 + Vector3(0, -asz * 0.7, 0), "metal_dark", Color(0.12, 0.12, 0.12), (tf.basis).get_euler())
		VmShips._streak(k, m, p, s, hz, hy - asz * 0.4, asz * 0.6, hy - float(p["wl1"]) + 0.2, Color(0.28, 0.14, 0.07), hc, 0.2)


## Rails round the open deck from station u0 to u1 (stanchions and two
## lines), both sides, skipping where `skip` (z ranges [a, b]) says a
## structure stands at the edge.
static func _rails(k: VehicleModels, m: Node3D, p: Dictionary, u0: float, u1: float, skip: Array = []) -> void:
	var step := 1.8
	for s: float in [-1.0, 1.0]:
		var pts := []
		var z := float(p["z0"]) - u0 * float(p["len"]) - 0.25
		var z_end := float(p["z0"]) - u1 * float(p["len"])
		while z > z_end:
			var cut := false
			for r: Array in skip:
				if z > float(r[0]) and z < float(r[1]):
					cut = true
			if not cut:
				var st := VmShips._at(p, z)
				var d: float = st[2]
				pts.append(Vector3(s * (VmBoat._hw(st[1], d) - 0.12), d, z))
			else:
				pts.append(Vector3.INF)
			z -= step
		for i in pts.size():
			var q: Vector3 = pts[i]
			if q == Vector3.INF:
				continue
			VmShips._rod(k, m, q, q + Vector3(0, 1.05, 0), 0.025, "steel", VmShips.STAINLESS, 4, true)
			if i > 0 and pts[i - 1] != Vector3.INF:
				var q0: Vector3 = pts[i - 1]
				VmShips._rod(k, m, q0 + Vector3(0, 1.05, 0), q + Vector3(0, 1.05, 0), 0.012, "steel", VmShips.STAINLESS, 4)
				VmShips._rod(k, m, q0 + Vector3(0, 0.55, 0), q + Vector3(0, 0.55, 0), 0.008, "steel", VmShips.STAINLESS, 4)


## A deckhouse: a chamfered block w x l centred on zc from y0 up to y1, its
## walls leaning in by `lean` (a stealthy modern ship's do), edges rounded off.
static func _house(k: VehicleModels, m: Node3D, w: float, l: float, zc: float, y0: float, y1: float, cf: float, cr: float, col: Color, lean := 0.0) -> void:
	var a := VmBoat._rr(w, l, zc, cf, cr)
	var b := VmBoat._rr(w - lean * 2.0, l - lean * 2.0, zc, maxf(cf - lean * 0.4, 0.0), maxf(cr - lean * 0.4, 0.0))
	var key := "ws_house_%.2f_%.2f_%.2f_%.2f_%.2f_%.2f_%.2f_%.2f" % [w, l, zc, y0, y1, cf, cr, lean]
	k._add(m, VehicleModels.loft(key, a, b, y0, y1, 0.05), "plain", col, Vector3.ZERO)
	# the roof's own deck: a non-skid walkway inside a painted margin
	if not k.wreck and not k.burnt and w > 2.0:
		var c := VmBoat._rr(w - lean * 2.0 - 0.5, l - lean * 2.0 - 0.5, zc, maxf(cf - lean * 0.4 - 0.2, 0.0), maxf(cr - lean * 0.4 - 0.2, 0.0))
		k._add(m, VehicleModels.loft(key + "_mat", c, c, y1, y1 + 0.012), "nonslip", col.darkened(0.42), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)


## A row of `n` windows across a wall facing `face` (+-x or +-z) at `at` (the
## row's middle), each w x h, with a dark frame band round the lot.
static func _windows(k: VehicleModels, m: Node3D, at: Vector3, face: Vector3, n: int, w: float, h: float, gap: float, col: Color, tilt := 0.0) -> void:
	var along := Vector3.UP.cross(face).normalized()
	var rot := Basis(along, Vector3.UP, face).rotated(along, tilt).get_euler()
	var span := n * w + (n - 1) * gap
	VmShips._bx(k, m, Vector3(span + 0.2, h + 0.16, 0.03), at + face * 0.01, "paint", col.darkened(0.55), rot, false)
	for i in n:
		var c := at + along * (-span * 0.5 + w * 0.5 + i * (w + gap)) + face * 0.03
		VmShips._bx(k, m, Vector3(w, h, 0.02), c, "glass", GLASS, rot, false)


## A watertight door (frame, leaf, dogs) in a wall facing `face`, its foot at `at`.
static func _door(k: VehicleModels, m: Node3D, at: Vector3, face: Vector3, col: Color) -> void:
	var along := Vector3.UP.cross(face).normalized()
	var rot := Basis(along, Vector3.UP, face).get_euler()
	VmShips._bx(k, m, Vector3(0.86, 1.86, 0.03), at + Vector3(0, 0.98, 0) + face * 0.01, "plain", col.darkened(0.14), rot, false)
	VmShips._bx(k, m, Vector3(0.7, 1.68, 0.05), at + Vector3(0, 0.98, 0) + face * 0.035, "plain", col, rot, false)
	for y: float in [0.5, 1.45]:
		VmShips._bx(k, m, Vector3(0.1, 0.04, 0.04), at + Vector3(0, y, 0) + face * 0.07 + along * 0.27, "gunmetal_w", null, rot, false)


## An inclined ladder up a wall: from `foot` on the deck to `head`.
static func _ladder(k: VehicleModels, m: Node3D, foot: Vector3, head: Vector3) -> void:
	var side := Vector3.UP.cross(head - foot).normalized() * 0.3
	if side.length() < 0.01:
		side = Vector3(0.3, 0, 0)
	for s: float in [-1.0, 1.0]:
		VmShips._rod(k, m, foot + side * s, head + side * s, 0.03, "gunmetal_w", null, 4, true)
		VmShips._rod(k, m, foot + side * s + Vector3(0, 0.9, 0), head + side * s + Vector3(0, 0.9, 0), 0.02, "steel", VmShips.STAINLESS, 4)
	var n := int(foot.distance_to(head) / 0.28)
	for i in range(1, n):
		var q := foot.lerp(head, float(i) / n)
		VmShips._bx(k, m, Vector3(0.6, 0.03, 0.14), q, "gunmetal_w", null, VehicleFrames.aim(side).get_euler(), false)


## A funnel w x l at zc on y0, h tall, raked aft a little, with its black top,
## the exhaust grilles and the soot down its after face.
static func _funnel(k: VehicleModels, m: Node3D, x: float, w: float, l: float, zc: float, y0: float, h: float, col: Color, csat: bool) -> void:
	var rake := h * 0.12
	var a := VmBoat._rnd(w, l, zc, w * 0.45, w * 0.3)
	var b := VmBoat._rnd(w * 0.9, l * 0.9, zc + rake, w * 0.4, w * 0.27)
	for i in range(0, a.size(), 2):
		a[i] = float(a[i]) + x
		b[i] = float(b[i]) + x
	var key := "ws_funnel_%.2f_%.2f_%.2f_%.2f_%.2f_%.2f" % [x, w, l, zc, y0, h]
	k._add(m, VehicleModels.loft(key, a, b, y0, y0 + h, 0.06), "plain", col, Vector3.ZERO)
	var top := VmBoat._scale_xz(b, 1.0, zc + rake)
	k._add(m, VehicleModels.loft(key + "_cap", top, VmBoat._scale_xz(top, 0.97, zc + rake), y0 + h - (0.9 if not csat else 0.6), y0 + h + 0.02), "plain_dark", BOOT, Vector3.ZERO)
	# the uptakes' mouths, and the cap of grating over them
	for dz: float in [-l * 0.22, l * 0.22]:
		k._cyl(m, w * 0.2, w * 0.2, 0.3, Vector3(x, y0 + h + 0.12, zc + rake + dz), Vector3.ZERO, "metal_dark", Color(0.05, 0.05, 0.05), 12)
	VmShips._bx(k, m, Vector3(w * 0.75, 0.04, l * 0.8), Vector3(x, y0 + h + 0.3, zc + rake), "gunmetal_w", null, Vector3.ZERO, false)
	VmShips._wall_streak(k, m, 1.0, x + w * 0.5, zc + l * 0.3, y0 + h - 0.6, 0.7, h * 0.45, Color(0.05, 0.05, 0.05), col, 0.2, ["plain", "plain", "plain_dark"])
	VmShips._wall_streak(k, m, -1.0, x - w * 0.5, zc + l * 0.3, y0 + h - 0.6, 0.7, h * 0.45, Color(0.05, 0.05, 0.05), col, -0.2, ["plain", "plain", "plain_dark"])


## A lattice mast from the deck (y0) to y1 at zc: four corner legs tapering
## to a point, cross-braced, with platforms at the levels given.
static func _lattice(k: VehicleModels, m: Node3D, zc: float, y0: float, y1: float, w0: float, w1: float, levels: Array, col: Color) -> void:
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var at := func(c: Vector2, y: float) -> Vector3:
		var w := lerpf(w0, w1, (y - y0) / (y1 - y0)) * 0.5
		return Vector3(c.x * w, y, zc + c.y * w)
	for c: Vector2 in corners:
		VmShips._rod(k, m, at.call(c, y0), at.call(c, y1), 0.07, "plain", col, 6, true)
	var n := int((y1 - y0) / 1.4)
	for i in n:
		var ya := y0 + (y1 - y0) * i / n
		var yb := y0 + (y1 - y0) * (i + 1) / n
		for j in 4:
			var c0: Vector2 = corners[j]
			var c1: Vector2 = corners[(j + 1) % 4]
			VmShips._rod(k, m, at.call(c0, ya), at.call(c1, yb), 0.03, "plain", col, 4, true)
			VmShips._rod(k, m, at.call(c0, yb), at.call(c1, yb), 0.03, "plain", col, 4, false)
	for y: float in levels:
		var w := lerpf(w0, w1, (y - y0) / (y1 - y0)) + 1.0
		VmShips._bx(k, m, Vector3(w, 0.06, w), Vector3(0, y, zc), "gunmetal_w", col)
		for c: Vector2 in corners:
			var q := Vector3(c.x * w * 0.5, y, zc + c.y * w * 0.5)
			VmShips._rod(k, m, q, q + Vector3(0, 0.9, 0), 0.02, "steel", VmShips.STAINLESS, 4)
		for j in 4:
			var c0: Vector2 = corners[j]
			var c1: Vector2 = corners[(j + 1) % 4]
			VmShips._rod(k, m, Vector3(c0.x * w * 0.5, y + 0.9, zc + c0.y * w * 0.5), Vector3(c1.x * w * 0.5, y + 0.9, zc + c1.y * w * 0.5), 0.015, "steel", VmShips.STAINLESS, 4)


## A yardarm across the mast at (y, zc), w wide, with its signal halyards and
## the whips at its ends.
static func _yard(k: VehicleModels, m: Node3D, y: float, zc: float, w: float, col: Color) -> void:
	VmShips._rod(k, m, Vector3(-w * 0.5, y, zc), Vector3(w * 0.5, y, zc), 0.05, "plain", col, 6, true)
	for s: float in [-1.0, 1.0]:
		VmShips._rod(k, m, Vector3(s * w * 0.45, y, zc), Vector3(s * w * 0.15, y - 2.5, zc + 1.5), 0.008, "plain_dark", Color(0.1, 0.1, 0.1), 3)
		VehicleFittings.antenna(k, m, Vector3(s * w * 0.48, y, zc), 0.0, Vector3(0, 1.6, 0.05), 0.012, "gunmetal_w", null, "whip")


## The flat face of a phased-array radar (an SPY-1's octagon) on a wall
## facing `face`, tilted back, r across.
static func _array_face(k: VehicleModels, m: Node3D, at: Vector3, face: Vector3, r: float, col: Color) -> void:
	var along := Vector3.UP.cross(face).normalized()
	var b := Basis(along, Vector3.UP, face).rotated(along, -0.3)
	var rot := (b * Basis(Vector3.RIGHT, PI / 2)).get_euler()
	k._cyl(m, r, r, 0.16, at + face * 0.05, rot, "plain", col.darkened(0.08), 8)
	k._cyl(m, r * 0.9, r * 0.9, 0.18, at + face * 0.06, rot, "plain", col.lightened(0.04), 8, false)


## Vertical launch cells: a raised deck plate n x m cells, each with its hatch.
static func _vls(k: VehicleModels, m: Node3D, at: Vector3, nx: int, nz: int, col: Color) -> void:
	var cell := 0.65
	VmShips._bx(k, m, Vector3(nx * cell + 0.3, 0.18, nz * cell + 0.3), at + Vector3(0, 0.09, 0), "plain", col.darkened(0.06))
	for i in nx:
		for j in nz:
			var c := at + Vector3((i - (nx - 1) * 0.5) * cell, 0.19, (j - (nz - 1) * 0.5) * cell)
			VmShips._bx(k, m, Vector3(cell - 0.08, 0.02, cell - 0.08), c, "plain", col.darkened(0.15 + 0.04 * ((i + j) % 2)), Vector3.ZERO, false)
	# the uptake hatch down the middle, where a missile's blast goes
	VmShips._bx(k, m, Vector3(0.3, 0.03, nz * cell), at + Vector3(0, 0.2, 0), "plain_dark", Color(0.12, 0.12, 0.12), Vector3.ZERO, false)


## A Phalanx close-in weapon system: the pedestal, the white search radar dome
## on top of the barbette, the rotary gun under it. `csat`: the Kashtan-style
## mount instead (a box turret with a twin rotary gun each side).
static func _ciws(k: VehicleModels, m: Node3D, pos: Vector3, yaw: float, csat: bool, col: Color) -> Node3D:
	var pv := k._pivot(m, pos)
	pv.rotation.y = yaw
	k._cyl(pv, 0.7, 0.75, 0.5, Vector3(0, 0.25, 0), Vector3.ZERO, "plain", col, 16)
	if csat:
		VmShips._bx(k, pv, Vector3(1.6, 1.0, 1.8), Vector3(0, 1.0, 0), "plain", col)
		k._add(pv, Res.sphere(0.45, 12), "plain", col.lightened(0.1), Vector3(0, 1.8, 0.2), Vector3.ZERO, Vector3(1.2, 0.7, 1.0))
		for s: float in [-1.0, 1.0]:
			VehicleWeapons.rotary(k, pv, Vector3(s * 1.0, 1.0, 0.2), Vector3(s * 1.0, 1.0, -1.7), 6, 0.12, 0.022)
	else:
		k._cyl(pv, 0.55, 0.55, 0.9, Vector3(0, 0.95, 0.1), Vector3.ZERO, "plain", WHITE, 16)
		k._add(pv, Res.sphere(0.55, 16), "plain", WHITE, Vector3(0, 1.6, 0.1), Vector3.ZERO, Vector3(1.0, 1.1, 1.0))
		VmShips._bx(k, pv, Vector3(0.5, 0.5, 0.7), Vector3(0, 0.7, -0.55), "plain", WHITE)
		VehicleWeapons.rotary(k, pv, Vector3(0, 0.75, -0.8), Vector3(0, 0.75, -2.3), 6, 0.1, 0.02)
	k._fold(pv)
	return pv


## A 5-inch gun mount, trained on the returned pivot: the Mk 45 Mod 4's
## faceted stealth shield, its long 62-calibre barrel in an elevating cradle
## (meta "elev"), muzzle at (0, 1.35, -8.6) at rest. `csat`: the AK-130's
## twin 130 mm in its boxy gunhouse instead.
static func _five_inch(k: VehicleModels, m: Node3D, pos: Vector3, col: Color, csat: bool) -> Node3D:
	k._cyl(m, 1.55, 1.6, 0.25, pos + Vector3(0, 0.12, 0), Vector3.ZERO, "plain", col.darkened(0.08), 24)
	var tv := k._pivot(m, pos + Vector3(0, 0.25, 0))
	var cradle := k._pivot(tv, Vector3(0, 1.1, -1.0))
	if csat:
		k._add(tv, VehicleModels.loft("ws_ak130", VmBoat._rr(3.4, 4.6, 0.3, 0.6, 0.3), VmBoat._rr(3.0, 3.9, 0.4, 0.5, 0.2), 0.0, 2.3, 0.08), "plain", col, Vector3.ZERO)
		for s: float in [-1.0, 1.0]:
			VehicleWeapons.autocannon(k, cradle, Vector3(s * 0.45, 0.0, 0.0), Vector3(s * 0.45, 0.0, -7.0), Vector2(0.2, 0.6), Vector2(0.075, 0.09), Vector2(0.11, 0.3))
		VmShips._bx(k, tv, Vector3(0.6, 0.5, 0.8), Vector3(0, 2.5, 0.8), "plain", col)
		k._cyl(tv, 0.2, 0.2, 0.2, Vector3(0, 2.85, 0.8), Vector3.ZERO, "glass", GLASS, 10, false)
		k.gun_tip = k._tip(cradle, Vector3(0.45, 0.0, -7.1))
	else:
		# the shield: a low wedge, its faces angled to throw radar off
		k._add(tv, VehicleModels.loft("ws_mk45", VmBoat._rr(2.8, 4.3, 0.4, 1.3, 0.4), VmBoat._rr(1.7, 2.9, 0.7, 0.85, 0.25), 0.0, 1.75, 0.05), "plain", col, Vector3.ZERO)
		VmShips._bx(k, tv, Vector3(0.34, 0.5, 0.9), Vector3(0, 1.1, -1.55), "plain", col)
		VehicleWeapons.autocannon(k, cradle, Vector3(0, 0.0, 0.2), Vector3(0, 0.0, -7.6), Vector2(0.17, 0.9), Vector2(0.07, 0.085), Vector2(0.09, 0.0))
		k.gun_tip = k._tip(cradle, Vector3(0, 0.0, -7.6))
	tv.set_meta("elev", cradle)
	return tv


## A 16-inch triple turret on its barbette: the armoured gunhouse with its
## sloped face plate, three 50-calibre barrels in their elevating cradle (meta
## "elev") with the canvas blast bags round their roots, the rangefinder's
## ears sticking out of the gunhouse's back corners, and the ventilators and
## periscope hoods on the roof. Trained on the returned pivot.
static func _triple(k: VehicleModels, m: Node3D, pos: Vector3, barbette: float, col: Color, csat: bool) -> Node3D:
	k._cyl(m, 4.6, 4.7, barbette, pos + Vector3(0, barbette * 0.5, 0), Vector3.ZERO, "plain", col.darkened(0.06), 32)
	var tv := k._pivot(m, pos + Vector3(0, barbette, 0))
	var front := VmBoat._rr(9.4, 12.0, 0.8, 2.6, 0.8)
	var top := VmBoat._rr(8.6, 10.6, 1.3, 1.9, 0.6)
	k._add(tv, VehicleModels.loft("ws_triple_%s" % ("c" if csat else "n"), front, top, 0.0, 3.2 if not csat else 3.5, 0.15), "plain", col, Vector3.ZERO)
	# the face plate: 17 inches of armour, its own slab
	VmShips._bx(k, tv, Vector3(5.2, 2.9, 0.35), Vector3(0, 1.6, -4.95), "plain", col.darkened(0.05), Vector3(-0.38, 0, 0))
	var cradle := k._pivot(tv, Vector3(0, 1.7, -4.4))
	for i in 3:
		var x := (i - 1) * 2.25
		# (the blast bag, then the barrel tapering to the muzzle)
		k._cyl(cradle, 0.55, 0.62, 1.3, Vector3(x, 0, -0.4), Vector3(PI / 2, 0, 0), "canvas", Color(0.85, 0.84, 0.78) if not csat else col.lightened(0.15), 14)
		VehicleWeapons.autocannon(k, cradle, Vector3(x, 0, -0.9), Vector3(x, 0, -17.5), Vector2(0.48, 3.0), Vector2(0.3, 0.38), Vector2(0.32, 0.0))
	k.gun_tip = k._tip(cradle, Vector3(0, 0, -17.6)) if k.gun_tip == null else k.gun_tip
	# the rangefinder ears at the gunhouse's back corners
	for s: float in [-1.0, 1.0]:
		k._cyl(tv, 0.45, 0.5, 1.4, Vector3(s * 4.6, 2.3, 4.6), Vector3(0, 0, PI / 2), "plain", col, 14)
		k._add(tv, Res.sphere(0.48, 10), "plain", col, Vector3(s * 5.3, 2.3, 4.6))
	# periscope hoods and ventilators on the roof
	for x: float in [-2.8, 0.0, 2.8]:
		VmShips._bx(k, tv, Vector3(0.9, 0.5, 1.1), Vector3(x, 3.4 if not csat else 3.7, -2.4), "plain", col)
		VmShips._bx(k, tv, Vector3(0.7, 0.05, 0.3), Vector3(x, 3.45 if not csat else 3.75, -2.95), "glass", GLASS, Vector3.ZERO, false)
	VmShips._bx(k, tv, Vector3(2.2, 0.6, 1.2), Vector3(0, 3.5 if not csat else 3.8, 3.4), "plain", col)
	if csat:
		# (the Soviet turret's roof-mounted rangefinder dome)
		k._add(tv, Res.sphere(0.9, 14), "plain", col.lightened(0.06), Vector3(0, 3.7, 1.0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
	tv.set_meta("elev", cradle)
	return tv


## A twin 5-inch/38 secondary mount (the Iowas' Mk 28 gunhouse; CSAT's a
## twin 152 mm), fixed at its trained bearing - they're there to look the part
## of the broadside, not to fight with.
static func _secondary(k: VehicleModels, m: Node3D, pos: Vector3, yaw: float, col: Color, csat: bool) -> void:
	var pv := k._pivot(m, pos)
	pv.rotation.y = yaw
	k._cyl(pv, 1.4, 1.45, 0.25, Vector3(0, 0.12, 0), Vector3.ZERO, "plain", col.darkened(0.06), 18)
	k._add(pv, VehicleModels.loft("ws_sec_%s" % ("c" if csat else "n"), VmBoat._rr(3.0, 4.0, 0.3, 0.9, 0.2), VmBoat._rr(2.7, 3.3, 0.45, 0.7, 0.15), 0.25, 2.3, 0.1), "plain", col, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		VmShips._rod(k, pv, Vector3(s * 0.55, 1.3, -1.4), Vector3(s * 0.55, 1.42, -5.0), 0.09, "plain", col, 10, true)
	k._fold(pv)


## A bank of torpedo tubes on its training mount: `n` tubes side by side, r
## in radius and `length` long, trained `yaw` off the bow.
static func _tubes(k: VehicleModels, m: Node3D, pos: Vector3, yaw: float, n: int, r: float, length: float, col: Color) -> void:
	var pv := k._pivot(m, pos)
	pv.rotation.y = yaw
	k._cyl(pv, r * 2.2, r * 2.4, 0.3, Vector3(0, 0.15, 0), Vector3.ZERO, "plain", col.darkened(0.08), 16)
	for i in n:
		var c := Vector3((i - (n - 1) * 0.5) * r * 2.3, 0.35 + r + (0.0 if n < 3 else float(i % 2) * r * 0.2), 0)
		k._cyl(pv, r, r, length, c, Vector3(PI / 2, 0, 0), "plain", col, 14)
		k._cyl(pv, r * 1.1, r * 1.1, 0.12, c + Vector3(0, 0, -length * 0.5), Vector3(PI / 2, 0, 0), "plain", col.darkened(0.12), 14)
		k._cyl(pv, r * 1.12, r * 1.12, 0.3, c + Vector3(0, 0, length * 0.5 - 0.15), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 14)
	VmShips._bx(k, pv, Vector3(n * r * 2.3, 0.12, length * 0.4), Vector3(0, 0.35, 0), "gunmetal_w", null)
	k._fold(pv)


## A ship's boat (a 7 m RHIB) on its davit cradle against a deckhouse wall.
static func _ships_boat(k: VehicleModels, m: Node3D, pos: Vector3, s: float) -> void:
	var pv := k._pivot(m, pos)
	for x: float in [-0.8, 0.8]:
		k._cyl(pv, 0.28, 0.28, 6.0, Vector3(x, 0.4, 0), Vector3(PI / 2, 0, 0), "rubber", Color(0.12, 0.12, 0.13), 12)
	k._add(pv, Res.sphere(0.28, 10), "rubber", Color(0.12, 0.12, 0.13), Vector3(0, 0.45, -3.0), Vector3.ZERO, Vector3(5.0, 1.0, 1.5))
	VmShips._bx(k, pv, Vector3(1.2, 0.3, 5.6), Vector3(0, 0.2, 0.1), "plain", Color(0.75, 0.74, 0.7))
	VmShips._bx(k, pv, Vector3(0.6, 0.7, 0.6), Vector3(0, 0.8, 0.8), "plain", Color(0.75, 0.74, 0.7))
	for z: float in [-1.8, 1.8]:
		VmShips._rod(k, pv, Vector3(-s * 1.2, -0.4, z), Vector3(-s * 1.2, 2.2, z), 0.07, "gunmetal_w", null, 6, true)
		VmShips._rod(k, pv, Vector3(-s * 1.2, 2.2, z), Vector3(0, 2.3, z), 0.06, "gunmetal_w", null, 6, true)
		VmShips._rod(k, pv, Vector3(0, 2.3, z), Vector3(0, 0.6, z), 0.012, "plain_dark", Color(0.1, 0.1, 0.1), 3)
	k._fold(pv)


## A liferaft canister rack along a rail.
static func _rafts(k: VehicleModels, m: Node3D, at: Vector3, n: int, along: Vector3) -> void:
	for i in n:
		var c := at + along * (i - (n - 1) * 0.5) * 0.9
		k._cyl(m, 0.3, 0.3, 1.2, c + Vector3(0, 0.38, 0), Vector3(0, 0, PI / 2) if absf(along.z) > 0.5 else Vector3(PI / 2, 0, 0), "plain", WHITE, 12)


# --- the torpedo boat ----------------------------------------------------------------------------

## A Norrköping-style fast attack craft: a long low hull, the gun on the
## foredeck, the deckhouse and enclosed bridge amidships under the lattice
## mast and its radars, the four big 533 mm tubes along the after deck,
## splayed out a few degrees for launching over the side, the exhausts and a
## stern light. CSAT's Shershen: the same layout with a twin 30 mm fore and
## aft and a heavier mast.
static func _torpedo_boat(k: VehicleModels, team: int, rng_seed: int) -> void:
	var m := k.root
	var p := TB
	var pal := _pal(team)
	var csat: bool = pal.csat
	var hc: Color = pal.hull
	var sc: Color = pal.sup
	_hull(k, m, p, "tb", pal, "nonslip", ("P1%02d" % (rng_seed % 40 + 50)) if not csat else ("%03d" % (rng_seed % 300 + 400)), -9.0, 0.9)
	_rails(k, m, p, 0.02, 0.86, [[-6.0, 4.0]])
	# --- the deckhouse and bridge
	var dz := -1.0
	var y0 := VmShips._dk(p, dz)
	_house(k, m, 4.6, 10.0, dz, y0 - 0.05, y0 + 2.1, 1.2, 0.3, sc, 0.12)
	_house(k, m, 3.6, 4.2, dz - 2.4, y0 + 2.1, y0 + 4.0, 1.0, 0.2, sc, 0.18)
	_windows(k, m, Vector3(0, y0 + 3.35, dz - 4.42), Vector3.FORWARD, 5, 0.52, 0.7, 0.08, sc, 0.28)
	for s: float in [-1.0, 1.0]:
		_windows(k, m, Vector3(s * 1.66, y0 + 3.35, dz - 2.6), Vector3(s, 0, 0), 3, 0.6, 0.6, 0.1, sc)
		_door(k, m, Vector3(s * 2.25, y0, dz + 1.6), Vector3(s, 0, 0), sc)
		VehicleFittings.nav_light(k, m, Vector3(s * 1.85, y0 + 3.9, dz - 2.0), Vector3(0.08, 0.14, 0.3), s)
	# the mast: a lattice tower with the search radar and the fire-control dish
	_lattice(k, m, dz + 0.8, y0 + 4.0, y0 + 9.6, 1.8, 0.4, [y0 + 6.6], sc)
	VehicleMounts.radar_array(k, m, Vector3(2.4, 0.3, 0.2), Vector3(0, y0 + 9.9, dz + 0.8), "plain", WHITE.darkened(0.05), Vector3(0, 0.5, 0))
	VehicleMounts.radome(k, m, Vector3(0, y0 + 7.4, dz - 0.4), Vector3.ONE * 1.0, "plain", WHITE)
	_yard(k, m, y0 + 8.4, dz + 0.8, 3.4, sc)
	VehicleFittings.dome_light(k, m, Vector3(0, y0 + 10.3, dz + 0.8), 0.07, Color(0.92, 0.92, 0.88))
	# --- the bow gun (the turret): a Bofors 40 mm in its rounded shield; CSAT's
	# a twin 30 mm AK-230 in its drum
	var gz := -10.2
	var gy := VmShips._dk(p, gz)
	k._cyl(m, 0.9, 0.95, 0.2, Vector3(0, gy + 0.1, gz), Vector3.ZERO, "plain", hc.darkened(0.08), 20)
	k.turret = k._pivot(m, Vector3(0, gy + 0.2, gz))
	if csat:
		k._add(k.turret, Res.sphere(0.95, 16), "plain", sc, Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1.0, 1.0, 1.15))
		for sx: float in [-0.28, 0.28]:
			VehicleWeapons.autocannon(k, k.turret, Vector3(sx, 0.75, -0.6), Vector3(sx, 0.75, -2.6), Vector2(0.06, 0.3), Vector2(0.03, 0.04), Vector2(0.04, 0.12))
		k.mg_tip = k._tip(k.turret, Vector3(0.28, 0.75, -2.65))
	else:
		k._add(k.turret, VehicleModels.loft("ws_bofors", VmBoat._rr(1.9, 2.4, 0.1, 0.8, 0.3), VmBoat._rr(1.5, 1.7, 0.2, 0.6, 0.25), 0.0, 1.35, 0.12, 0.0, true), "plain", sc, Vector3.ZERO)
		VehicleWeapons.autocannon(k, k.turret, Vector3(0, 0.8, -0.8), Vector3(0, 0.8, -3.3), Vector2(0.09, 0.4), Vector2(0.04, 0.05), Vector2(0.06, 0.24))
		k.mg_tip = k._tip(k.turret, Vector3(0, 0.8, -3.35))
	# --- the tubes: four, two each side, angled out a few degrees
	for s: float in [-1.0, 1.0]:
		for i in 2:
			var tz := 7.6 + i * 1.0
			var st := VmShips._at(p, tz)
			var x := VmBoat._hw(st[1], st[2]) - 0.55 - i * 0.75
			_tubes(k, m, Vector3(s * x, st[2], tz), s * -0.08, 1, 0.36, 7.0, hc)
	if csat:
		# (the Shershen's after twin 30 mm, fixed here: the turret is the bow gun)
		var az := 13.8
		var ay := VmShips._dk(p, az)
		k._cyl(m, 0.8, 0.85, 0.2, Vector3(0, ay + 0.1, az), Vector3.ZERO, "plain", hc.darkened(0.08), 18)
		k._add(m, Res.sphere(0.85, 14), "plain", sc, Vector3(0, ay + 0.5, az), Vector3.ZERO, Vector3(1.0, 1.0, 1.15))
		for sx: float in [-0.26, 0.26]:
			VmShips._rod(k, m, Vector3(sx, ay + 0.9, az + 0.5), Vector3(sx, ay + 1.05, az + 2.4), 0.04, "gunmetal_w", null, 6, true)
	else:
		# a 57 mm-style after mount is gone for the tubes; flares and chaff instead
		for s: float in [-1.0, 1.0]:
			var lz := 4.8
			var ly := VmShips._dk(p, lz)
			VmShips._bx(k, m, Vector3(0.7, 0.6, 0.6), Vector3(s * 1.6, ly + 0.3, lz), "plain", sc)
			for i in 3:
				k._cyl(m, 0.07, 0.07, 0.5, Vector3(s * 1.6 + (i - 1) * 0.18, ly + 0.75, lz - 0.1), Vector3(-0.6, 0, 0), "gunmetal_w", null, 8)
	# the after deck: exhaust stacks, a mooring winch, the ensign staff
	var ez := 4.0
	var ey := VmShips._dk(p, ez)
	for s: float in [-1.0, 1.0]:
		k._cyl(m, 0.18, 0.2, 1.2, Vector3(s * 0.7, ey + 0.6, ez), Vector3.ZERO, "plain", sc, 10)
		k._cyl(m, 0.14, 0.14, 0.1, Vector3(s * 0.7, ey + 1.2, ez), Vector3.ZERO, "plain_dark", BOOT, 10, false)
		VmShips._bitts(k, m, Vector3(s * 2.4, VmShips._dk(p, -12.5), -12.5), 0.0, 1.0, "plain", hc.darkened(0.15))
		VmShips._bitts(k, m, Vector3(s * 2.5, VmShips._dk(p, 14.5), 14.5), 0.0, 1.0, "plain", hc.darkened(0.15))
	var zt: float = p["z0"]
	var sy := VmShips._dk(p, zt)
	VmShips._rod(k, m, Vector3(0, sy, zt - 0.4), Vector3(0, sy + 3.0, zt - 0.2), 0.04, "plain", sc, 6, true)
	VmShips._flag(k, m, Vector3(0, sy + 2.95, zt - 0.18), team, 1.4, 0.85)
	VehicleFittings.dome_light(k, m, Vector3(0, sy + 1.0, zt - 0.32), 0.05, Color(0.92, 0.92, 0.88), Vector3.ONE, Vector3.BACK)


# --- the cruiser ------------------------------------------------------------------------------

## A Ticonderoga at game scale: the 5-inch mounts on the forecastle and the
## quarterdeck, a VLS block forward of each; the forward deckhouse with the
## bridge and two of the SPY-1's octagonal faces, its lattice foremast; the
## twin funnels; the after deckhouse with the other two faces and the mainmast;
## the Phalanx mounts, the Mk 32 torpedo tubes on the waist, the boats on
## their davits, the hangar and the helicopter deck at the stern. CSAT's
## Slava: the twin 130 mm fore and aft, the great slanted banks of missile
## tubes along the forward superstructure, a solid pyramid mast with the big
## back-to-back search radar, Kashtan mounts.
static func _cruiser(k: VehicleModels, team: int, rng_seed: int) -> void:
	var m := k.root
	var p := CR
	var pal := _pal(team)
	var csat: bool = pal.csat
	var hc: Color = pal.hull
	var sc: Color = pal.sup
	_hull(k, m, p, "cr", pal, "nonslip", ("%d" % (52 + rng_seed % 21)) if not csat else ("%03d" % (100 + rng_seed % 60)), -24.5, 2.2)
	_rails(k, m, p, 0.01, 0.92, [[-17.5, 15.5]])
	# --- the main guns: forward (the turret) and aft
	var gz := -21.0
	k.turret = _five_inch(k, m, Vector3(0, VmShips._dk(p, gz), gz), hc, csat)
	k.elev = k.turret.get_meta("elev")
	var az := 22.0
	var aft := _five_inch(k, m, Vector3(0, VmShips._dk(p, az), az), hc, csat)
	aft.set_meta("rest", PI)
	aft.set_meta("arc", deg_to_rad(150.0))
	aft.rotation.y = PI
	k.turrets.append(aft)
	# the forward VLS (or CSAT's: the deck hatches of the SA-N-6's revolving launchers)
	if csat:
		for i in 4:
			k._cyl(m, 0.9, 0.9, 0.12, Vector3(0, VmShips._dk(p, -16.0 + i * 2.1) + 0.06, -16.0 + i * 2.1), Vector3.ZERO, "plain", hc.darkened(0.12), 18)
	else:
		_vls(k, m, Vector3(0, VmShips._dk(p, -16.0), -16.0), 4, 8, hc)
	# --- the forward deckhouse: two levels, the bridge on top
	var y0 := VmShips._dk(p, -6.0)
	_house(k, m, 7.6, 12.0, -7.5, y0 - 0.05, y0 + 2.6, 1.6, 0.2, sc, 0.15)
	_house(k, m, 6.6, 9.0, -7.2, y0 + 2.6, y0 + 5.0, 1.4, 0.2, sc, 0.2)
	_house(k, m, 5.8, 4.4, -9.0, y0 + 5.0, y0 + 7.2, 1.2, 0.2, sc, 0.25)
	_windows(k, m, Vector3(0, y0 + 6.4, -11.08), Vector3.FORWARD, 7, 0.55, 0.85, 0.07, sc, 0.3)
	for s: float in [-1.0, 1.0]:
		_windows(k, m, Vector3(s * 2.58, y0 + 6.4, -9.2), Vector3(s, 0, 0), 3, 0.7, 0.75, 0.1, sc)
		# bridge wings
		VmShips._bx(k, m, Vector3(1.6, 0.12, 1.8), Vector3(s * 3.6, y0 + 5.6, -9.6), "plain", sc)
		VmShips._rod(k, m, Vector3(s * 4.35, y0 + 5.6, -10.4), Vector3(s * 4.35, y0 + 6.6, -10.4), 0.02, "steel", VmShips.STAINLESS, 4)
		VmShips._rod(k, m, Vector3(s * 4.35, y0 + 6.6, -10.4), Vector3(s * 4.35, y0 + 6.6, -8.8), 0.015, "steel", VmShips.STAINLESS, 4)
		_door(k, m, Vector3(s * 3.73, y0, -4.0), Vector3(s, 0, 0), sc)
		_door(k, m, Vector3(s * 3.21, y0 + 2.6, -5.2), Vector3(s, 0, 0), sc)
		_ladder(k, m, Vector3(s * 3.9, y0, -2.2), Vector3(s * 3.9, y0 + 2.6, -0.4))
		VehicleFittings.nav_light(k, m, Vector3(s * 4.3, y0 + 5.9, -9.0), Vector3(0.1, 0.16, 0.34), s)
		if not csat:
			# the forward pair of SPY-1 faces, on the house's forward quarters
			_array_face(k, m, Vector3(s * 2.5, y0 + 3.8, -11.4), Vector3(s * 0.6, 0, -0.8).normalized(), 1.5, sc)
		else:
			# the Slava's slanted missile tubes, four each side, alongside the house
			for i in 4:
				var tz := -15.0 + i * 2.6
				var tx := 3.05
				k._cyl(m, 0.62, 0.62, 9.5, Vector3(s * tx, y0 + 1.6 + i * 0.05, tz + 2.8), Vector3(PI / 2 - 0.16, 0, 0), "plain", sc, 14)
				k._cyl(m, 0.68, 0.68, 0.25, Vector3(s * tx, y0 + 0.85, tz - 1.85), Vector3(PI / 2 - 0.16, 0, 0), "plain", sc.darkened(0.1), 14)
	# --- the foremast
	if csat:
		k._add(m, VehicleModels.loft("ws_cr_pyramid", VmBoat._rr(3.6, 3.6, -5.6, 0.3, 0.3), VmBoat._rr(1.2, 1.2, -5.6, 0.1, 0.1), y0 + 7.2, y0 + 14.0, 0.05), "plain", sc, Vector3.ZERO)
		VehicleMounts.radar_array(k, m, Vector3(5.5, 2.2, 0.4), Vector3(0, y0 + 15.2, -5.6), "plain", sc.lightened(0.1), Vector3(0, 0.35, 0))
		VehicleMounts.radar_array(k, m, Vector3(4.6, 1.8, 0.35), Vector3(0, y0 + 15.2, -6.2), "plain", sc.lightened(0.1), Vector3(0, 0.35 + PI, 0))
	else:
		_lattice(k, m, -5.6, y0 + 7.2, y0 + 15.5, 2.6, 0.5, [y0 + 10.6, y0 + 13.4], sc)
		VehicleMounts.radar_array(k, m, Vector3(4.2, 0.9, 0.3), Vector3(0, y0 + 15.9, -5.6), "plain", sc.lightened(0.08), Vector3(0, 0.6, 0))
	_yard(k, m, y0 + 12.4, -5.6, 5.0, sc)
	VehicleMounts.radome(k, m, Vector3(0, y0 + 8.0, -3.0), Vector3.ONE * 1.3, "plain", WHITE)
	VehicleFittings.dome_light(k, m, Vector3(0, y0 + 16.6, -5.6), 0.08, Color(0.92, 0.92, 0.88))
	# --- the waist: twin funnels between the houses, the boats, the tubes
	var wy := VmShips._dk(p, 1.0)
	_house(k, m, 6.4, 12.0, 2.5, wy - 0.05, wy + 2.4, 0.4, 0.4, sc, 0.1)
	_funnel(k, m, 0.0, 3.0, 4.0, -0.6, wy + 2.4, 4.0, sc, csat)
	_funnel(k, m, 0.0, 3.0, 4.0, 6.6, wy + 2.4, 3.6, sc, csat)
	for s: float in [-1.0, 1.0]:
		_ships_boat(k, m, Vector3(s * 3.9, wy + 1.6, 2.8), s)
		var tz := 9.6
		var tst := VmShips._at(p, tz)
		_tubes(k, m, Vector3(s * (VmBoat._hw(tst[1], tst[2]) - 1.1), tst[2], tz), s * -(PI / 2 - 0.5), 3, 0.2, 2.8, hc)
		_rafts(k, m, Vector3(s * 3.4, wy + 2.4, -2.0), 3, Vector3(0, 0, 1))
	# --- the after deckhouse and mainmast
	var ay := VmShips._dk(p, 12.0)
	_house(k, m, 7.4, 6.0, 12.4, ay - 0.05, ay + 3.0, 0.4, 0.8, sc, 0.15)
	_house(k, m, 5.2, 4.0, 12.0, ay + 3.0, ay + 5.0, 0.4, 0.6, sc, 0.2)
	for s: float in [-1.0, 1.0]:
		if not csat:
			_array_face(k, m, Vector3(s * 2.45, ay + 3.9, 13.8), Vector3(s * 0.6, 0, 0.8).normalized(), 1.5, sc)
		_door(k, m, Vector3(s * 3.63, ay, 11.4), Vector3(s, 0, 0), sc)
	_lattice(k, m, 12.0, ay + 5.0, ay + 11.5, 2.0, 0.4, [ay + 8.4], sc)
	VehicleMounts.radar_array(k, m, Vector3(3.0, 0.6, 0.25), Vector3(0, ay + 11.8, 12.0), "plain", sc.lightened(0.08), Vector3(0, -0.4, 0))
	_yard(k, m, ay + 9.6, 12.0, 4.0, sc)
	# the close-in guns: one on the forward house roof, one aft over the hangar
	_ciws(k, m, Vector3(0, y0 + 5.0, -3.8), 0.0, csat, sc)
	_ciws(k, m, Vector3(0, ay + 5.0, 14.6), PI, csat, sc)
	k.mg_tip = k._tip(m, Vector3(0, y0 + 5.75, -6.2))
	# the after VLS, the helicopter deck's hangar door and markings at the stern
	if not csat:
		_vls(k, m, Vector3(0, VmShips._dk(p, 17.4), 17.4), 4, 5, hc)
	var hz := 28.0
	var hy := VmShips._dk(p, hz)
	if not k.wreck:
		VmShips._bx(k, m, Vector3(0.2, 0.012, 6.4), Vector3(0, hy + 0.02, hz - 1.0), "plain", WHITE, Vector3.ZERO, false)
		k._add(m, VmShips._torus(2.3, 2.45), "plain", WHITE, Vector3(0, hy + 0.02, hz - 1.0), Vector3(PI / 2, 0, 0), Vector3.ONE, false)
	var zt: float = p["z0"]
	var sy := VmShips._dk(p, zt)
	VmShips._rod(k, m, Vector3(0, sy, zt - 0.5), Vector3(0, sy + 3.6, zt - 0.3), 0.05, "plain", sc, 6, true)
	VmShips._flag(k, m, Vector3(0, sy + 3.55, zt - 0.28), team, 1.8, 1.1)
	# bitts and fairleads along the deck edges
	for s: float in [-1.0, 1.0]:
		for z: float in [-26.0, -12.0, 19.5, 29.5]:
			VmShips._bitts(k, m, Vector3(s * (VmBoat._hw(VmShips._at(p, z)[1], VmShips._dk(p, z)) - 0.7), VmShips._dk(p, z), z), 0.0, 1.3, "plain", hc.darkened(0.15))
	# the jackstaff at the stem
	var jz := VmShips._stem_z(p, VmShips._dk(p, -32.0)) + 0.8
	var jy := VmShips._dk(p, jz) + 0.6
	VmShips._rod(k, m, Vector3(0, jy, jz), Vector3(0, jy + 2.2, jz - 0.1), 0.035, "plain", sc, 6, true)


# --- the battleship ----------------------------------------------------------------------------

## An Iowa at game scale: turrets one and two forward, the second firing over
## the first; the armoured conning tower and the tall tower superstructure
## stepping up to the main battery director; the foremast; the two funnels;
## the mainmast; turret three aft; the twin 5-inch mounts down each side, the
## Phalanx mounts and missile boxes of her 1980s refit; the teak decks.
## CSAT's Project 24: the same guns and layout, a pyramid tower and a single
## big trunked funnel, Kashtan mounts.
static func _battleship(k: VehicleModels, team: int, rng_seed: int) -> void:
	var m := k.root
	var p := BB
	var pal := _pal(team)
	var csat: bool = pal.csat
	var hc: Color = pal.hull
	var sc: Color = pal.sup
	_hull(k, m, p, "bb", pal, "nonslip" if csat else "wood", ("%d" % (61 + rng_seed % 4)) if not csat else "", -36.0, 3.0)
	_rails(k, m, p, 0.01, 0.95, [])
	# --- the main battery
	var t1z := -26.0
	var t2z := -15.0
	var t3z := 27.0
	k.turret = _triple(k, m, Vector3(0, VmShips._dk(p, t1z), t1z), 0.6, hc, csat)
	k.elev = k.turret.get_meta("elev")
	var t2 := _triple(k, m, Vector3(0, VmShips._dk(p, t2z), t2z), 3.2, hc, csat)
	t2.set_meta("rest", 0.0)
	t2.set_meta("arc", deg_to_rad(150.0))
	k.turrets.append(t2)
	var t3 := _triple(k, m, Vector3(0, VmShips._dk(p, t3z), t3z), 1.0, hc, csat)
	t3.set_meta("rest", PI)
	t3.set_meta("arc", deg_to_rad(150.0))
	t3.rotation.y = PI
	k.turrets.append(t3)
	# --- the superstructure: the main deckhouse from turret two to turret three
	var y0 := VmShips._dk(p, 0.0)
	_house(k, m, 9.6, 30.0, 4.5, y0 - 0.05, y0 + 2.8, 2.2, 2.0, sc, 0.1)
	_house(k, m, 7.8, 22.0, 2.0, y0 + 2.8, y0 + 5.4, 2.0, 1.6, sc, 0.12)
	# the conning tower (armoured, round-fronted) and the tower bridge above it
	var cz := -7.0
	k._add(m, VehicleModels.loft("ws_bb_ct", VmBoat._rnd(5.2, 5.6, cz, 2.4, 0.6), VmBoat._rnd(5.0, 5.4, cz, 2.3, 0.6), y0 + 5.4, y0 + 8.4, 0.08), "plain", sc.darkened(0.04), Vector3.ZERO)
	for i in 6:
		var a := -0.9 + i * 0.36
		VmShips._bx(k, m, Vector3(0.5, 0.12, 0.05), Vector3(sin(a) * 2.52, y0 + 7.6, cz - cos(a) * 2.72), "glass", GLASS, Vector3(0, -a, 0), false)
	_house(k, m, 6.4, 6.4, cz + 1.0, y0 + 8.4, y0 + 10.8, 1.8, 0.4, sc, 0.15)
	_windows(k, m, Vector3(0, y0 + 10.0, cz - 2.18), Vector3.FORWARD, 6, 0.55, 0.8, 0.08, sc, 0.2)
	for s: float in [-1.0, 1.0]:
		VmShips._bx(k, m, Vector3(2.0, 0.15, 2.2), Vector3(s * 4.0, y0 + 9.4, cz - 0.6), "plain", sc)
		_windows(k, m, Vector3(s * 3.06, y0 + 10.0, cz + 1.0), Vector3(s, 0, 0), 3, 0.7, 0.8, 0.1, sc)
		VehicleFittings.nav_light(k, m, Vector3(s * 4.9, y0 + 9.7, cz - 0.4), Vector3(0.1, 0.16, 0.34), s)
	if csat:
		k._add(m, VehicleModels.loft("ws_bb_pyr", VmBoat._rr(5.0, 5.0, cz + 1.4, 0.5, 0.5), VmBoat._rr(1.8, 1.8, cz + 1.6, 0.2, 0.2), y0 + 10.8, y0 + 17.5, 0.06), "plain", sc, Vector3.ZERO)
		VehicleMounts.radar_array(k, m, Vector3(5.0, 1.6, 0.35), Vector3(0, y0 + 18.6, cz + 1.6), "plain", sc.lightened(0.1), Vector3(0, 0.25, 0))
	else:
		# the fire-control tower stepping up to the main battery director
		_house(k, m, 4.6, 4.6, cz + 1.4, y0 + 10.8, y0 + 13.0, 1.0, 0.4, sc, 0.15)
		_house(k, m, 3.2, 3.6, cz + 1.4, y0 + 13.0, y0 + 14.4, 0.8, 0.3, sc, 0.15)
		VmShips._bx(k, m, Vector3(3.6, 1.6, 2.8), Vector3(0, y0 + 15.2, cz + 0.8), "plain", sc)
		for s: float in [-1.0, 1.0]:
			k._cyl(m, 0.35, 0.35, 1.0, Vector3(s * 2.2, y0 + 15.2, cz + 0.8), Vector3(0, 0, PI / 2), "plain", sc, 10)
		# the foremast: the Iowas' tripod with its platforms and the big air search radar
		for leg: Vector3 in [Vector3(-1.6, 0, 2.6), Vector3(1.6, 0, 2.6), Vector3(0, 0, 4.6)]:
			VmShips._rod(k, m, Vector3(leg.x, y0 + 10.8, cz + leg.z), Vector3(0, y0 + 21.5, cz + 3.0), 0.18, "plain", sc, 8, true)
		VmShips._bx(k, m, Vector3(3.0, 0.15, 2.4), Vector3(0, y0 + 18.2, cz + 3.0), "gunmetal_w", sc)
		VehicleMounts.radar_array(k, m, Vector3(5.2, 2.4, 0.3), Vector3(0, y0 + 20.0, cz + 2.4), "plain", sc.lightened(0.05), Vector3(0, -0.2, 0))
	_yard(k, m, y0 + 17.2, cz + 3.0, 7.0, sc)
	VmShips._rod(k, m, Vector3(0, y0 + 21.5, cz + 3.0), Vector3(0, y0 + 24.5, cz + 3.2), 0.07, "plain", sc, 6, true)
	VehicleFittings.dome_light(k, m, Vector3(0, y0 + 24.6, cz + 3.2), 0.09, Color(0.92, 0.92, 0.88))
	# --- the funnels
	if csat:
		_funnel(k, m, 0.0, 4.6, 9.0, 4.6, y0 + 5.4, 6.6, sc, true)
	else:
		_funnel(k, m, 0.0, 3.8, 5.4, 1.6, y0 + 5.4, 6.2, sc, false)
		_funnel(k, m, 0.0, 3.8, 5.4, 9.6, y0 + 5.4, 5.6, sc, false)
	# --- the mainmast and the after director
	_lattice(k, m, 14.4, y0 + 5.4, y0 + 14.2, 2.4, 0.5, [y0 + 10.0], sc)
	VehicleMounts.radar_array(k, m, Vector3(3.6, 0.7, 0.28), Vector3(0, y0 + 14.5, 14.4), "plain", sc.lightened(0.08), Vector3(0, 0.7, 0))
	_yard(k, m, y0 + 12.0, 14.4, 5.0, sc)
	VmShips._bx(k, m, Vector3(3.2, 1.4, 2.6), Vector3(0, y0 + 6.1, 17.0), "plain", sc)
	# --- the secondary battery down each side, Phalanx mounts, missile boxes
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var z := -4.5 + i * 6.0
			_secondary(k, m, Vector3(s * 4.0, y0 + 2.8, z), s * -(PI / 2 - 0.2), sc, csat)
		_ciws(k, m, Vector3(s * 3.2, y0 + 5.4, -2.8), s * -0.6, csat, sc)
		_ciws(k, m, Vector3(s * 3.2, y0 + 5.4, 12.6), s * -(PI - 0.6), csat, sc)
		if not csat:
			# the armoured box launchers of the refit, between the funnels
			VmShips._bx(k, m, Vector3(2.0, 1.4, 4.4), Vector3(s * 2.6, y0 + 6.1, 5.6), "plain", sc.darkened(0.05))
			for j in 2:
				VmShips._bx(k, m, Vector3(1.6, 0.05, 2.0), Vector3(s * 2.6, y0 + 6.83, 4.5 + j * 2.2), "plain", sc.darkened(0.18), Vector3.ZERO, false)
		_ships_boat(k, m, Vector3(s * 5.1, y0 + 2.2, 13.0), s)
		_door(k, m, Vector3(s * 4.79, y0, 12.0), Vector3(s, 0, 0), sc)
		_door(k, m, Vector3(s * 4.79, y0, -6.0), Vector3(s, 0, 0), sc)
		_ladder(k, m, Vector3(s * 4.5, y0 + 2.8, 9.0), Vector3(s * 4.5, y0 + 5.4, 11.2))
		_rafts(k, m, Vector3(s * 3.7, y0 + 5.4, 8.0), 4, Vector3(0, 0, 1))
	k.mg_tip = k._tip(m, Vector3(3.2, y0 + 6.15, -4.9))
	# --- the forecastle's ground tackle, the quarterdeck's catapult-era cranes gone,
	# bitts, the jackstaff and the ensign
	for s: float in [-1.0, 1.0]:
		var wz := -36.0
		var wy := VmShips._dk(p, wz)
		k._cyl(m, 0.5, 0.5, 0.6, Vector3(s * 1.4, wy + 0.3, wz), Vector3.ZERO, "gunmetal_w", null, 14)
		VmShips._rod(k, m, Vector3(s * 1.4, wy + 0.05, wz - 0.4), Vector3(s * 2.4, wy + 0.05, wz - 3.4), 0.09, "metal_dark", Color(0.12, 0.12, 0.12), 6, false)
		for z: float in [-31.0, -20.0, 20.0, 35.0, 41.0]:
			VmShips._bitts(k, m, Vector3(s * (VmBoat._hw(VmShips._at(p, z)[1], VmShips._dk(p, z)) - 0.8), VmShips._dk(p, z), z), 0.0, 1.5, "plain", hc.darkened(0.15))
	var jz := VmShips._stem_z(p, VmShips._dk(p, -45.0)) + 1.0
	var jy := VmShips._dk(p, jz) + 0.6
	VmShips._rod(k, m, Vector3(0, jy, jz), Vector3(0, jy + 2.8, jz - 0.1), 0.045, "plain", sc, 6, true)
	var zt: float = p["z0"]
	var sy := VmShips._dk(p, zt)
	VmShips._rod(k, m, Vector3(0, sy, zt - 0.6), Vector3(0, sy + 4.2, zt - 0.4), 0.06, "plain", sc, 6, true)
	VmShips._flag(k, m, Vector3(0, sy + 4.15, zt - 0.38), team, 2.2, 1.35)
