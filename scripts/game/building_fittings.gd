class_name BuildingFittings
extends RefCounted
## The fittings and stores buildings share: rainwater goods (gutters, hoppers,
## downpipes), chimneys, flues and stacks, the plant on a roof (an air
## conditioner, a water tank, a dish), masts and aerials, flagpoles, lamps,
## what's fixed to a house's walls (a meter box, an outside tap, an air
## conditioner, a dish, the number and letterbox by its door, the mat on its
## step), and the drums, crates and pallets lying round every yard, depot and dock.
## Positions are in the kit's frame (see BuildingKit); y = 0 is the ground or
## whatever the fitting stands on.

const IRON := Color(0.21, 0.22, 0.21)  # painted cast iron (gutters, downpipes)
const TERRACOTTA := Color(0.56, 0.3, 0.2)
## Lead flashing, weathered to its dull blue-grey.
const LEAD := Color(0.4, 0.42, 0.44)
## The cement a chimney's pots are bedded in.
const FLAUNCHING := Color(0.42, 0.41, 0.38)
const DRUMS := [Color(0.24, 0.32, 0.42), Color(0.5, 0.17, 0.12), Color(0.3, 0.33, 0.2), Color(0.58, 0.45, 0.14), Color(0.42, 0.42, 0.4)]


# --- rainwater -------------------------------------------------------------------------

## A gutter from `a` to `b` (level), its open side up and its front lip
## towards `outward`: a channel on brackets, a rolled front bead, stopped ends.
static func gutter(k: BuildingKit, a: Vector3, b: Vector3, outward: Vector3, col := IRON) -> void:
	var dir := b - a
	var ln := dir.length()
	if ln < 0.1:
		return
	var z := Vector3(outward.x, 0, outward.z).normalized()
	var x := Vector3.UP.cross(z)
	var key := "gutter|%.2f" % snappedf(ln, 0.05)
	k.part(BuildingKit.shape(key, func() -> Array:
		var l := snappedf(ln, 0.05)
		var out: Array = [
			BuildingKit.piece(Vector3(l, 0.012, 0.1), Vector3(0, -0.045, 0)),
			BuildingKit.piece(Vector3(l, 0.09, 0.024), Vector3(0, -0.0, 0.05)),
			BuildingKit.piece(Vector3(l, 0.1, 0.012), Vector3(0, 0.005, -0.05)),
		]
		for e: float in [-1.0, 1.0]:
			out.append(BuildingKit.piece(Vector3(0.012, 0.09, 0.11), Vector3(e * l * 0.5, -0.005, 0)))
		return out), "paint", Transform3D(Basis(x, Vector3.UP, z), (a + b) * 0.5), col)


## A hopper head at `p` (its rim), collecting from a scupper or a gutter outlet.
static func hopper(k: BuildingKit, p: Vector3, col := IRON) -> void:
	k.cyl(0.13, 0.07, 0.2, p + Vector3(0, -0.1, 0), "paint", col, Vector3(0, PI * 0.25, 0), 4)
	k.plate(Vector3(0.2, 0.03, 0.2), p + Vector3(0, 0.0, 0), "paint", col.lightened(0.05))


## A downpipe from a gutter outlet at `top` down to `bottom` by the foot of
## the wall: square-section (as most are), a swan neck back to the wall if
## they don't line up, collared joints, clips every metre and a half holding
## it to the wall, a shoe kicking the water out at the foot.
static func downpipe(k: BuildingKit, top: Vector3, bottom: Vector3, r := 0.04, col := IRON) -> void:
	var w := r * 2.0
	var off := Vector2(bottom.x - top.x, bottom.z - top.z)
	var pts: Array[Vector3] = [top]
	if off.length() > 0.03:
		pts.append(top + Vector3(0, -0.12, 0))
		pts.append(Vector3(bottom.x, top.y - 0.12 - maxf(0.2, off.length() * 0.9), bottom.z))
	pts.append(bottom + Vector3(0, 0.14, 0))
	for i in pts.size() - 1:
		k.bar(pts[i], pts[i + 1], w, w, "paint", col)
		if i > 0:
			k.plate(Vector3(w + 0.024, 0.06, w + 0.024), pts[i], "paint", col)
	var back := Vector3(top.x - bottom.x, 0, top.z - bottom.z).normalized()
	if back.is_zero_approx():
		back = Vector3.FORWARD
	var run := pts[pts.size() - 2].y - pts[pts.size() - 1].y
	var n := maxi(1, int(run / 1.5))
	for i in n:
		var y := bottom.y + 0.6 + i * run / n
		k.plate(Vector3(w + 0.03, 0.045, w + 0.03) + Vector3(absf(back.z), 0, absf(back.x)) * 0.08, Vector3(bottom.x, y, bottom.z) - back * 0.012, "paint", col.darkened(0.15))
	# the shoe at its foot throws the water out over a gully: a trap in the
	# ground under a square grating
	var foot := bottom + Vector3(0, 0.14, 0)
	k.bar(foot, foot + back * 0.15 + Vector3(0, -0.1, 0), w, w, "paint", col, false)
	var gully := Vector3(bottom.x, bottom.y - 0.09, bottom.z) + back * 0.17
	k.plate(Vector3(0.3, 0.07, 0.3), gully, "paint", col.darkened(0.35))


# --- chimneys, flues and stacks ----------------------------------------------------------

## A brick chimney stack from `base` (inside the roof) up to `top`: the stack,
## an oversailing course near the top, a cast cap and its pots bedded in a
## slope of cement (the flaunching), black round their mouths, now and then
## one taller or under a cowl. Given `roof` (the covering's top at a point x,
## z: a Callable), the lead flashed round it where it comes through: an apron
## down the low side, a back gutter on the high, steps up the sides.
static func chimney(k: BuildingKit, base: Vector3, size: Vector2, top: float, material := "brick", col := Color(0.56, 0.3, 0.21), pots := 2, roof := Callable()) -> void:
	var h := top - base.y
	var kind := BuildingMaterials.surface(material)
	k.box(Vector3(size.x, h, size.y), base + Vector3(0, h * 0.5, 0), kind, col)
	k.box(Vector3(size.x + 0.08, 0.1, size.y + 0.08), Vector3(base.x, top - 0.16, base.z), kind, col.darkened(0.08))
	k.box(Vector3(size.x + 0.1, 0.07, size.y + 0.1), Vector3(base.x, top + 0.035, base.z), kind, col.darkened(0.25))
	# (which pots are taller or cowled goes by where the stack stands, so the
	# roof's own draws stay as they were)
	var pick := absi(int(base.x * 37.0) * 13 + int(base.z * 53.0) * 7)
	for i in pots:
		var x := base.x + (float(i) - (pots - 1) * 0.5) * size.x * 0.45
		var ph := 0.34 if (pick + i) % 3 != 0 else 0.5
		k.cyl(0.13, 0.2, 0.07, Vector3(x, top + 0.105, base.z), "paint", FLAUNCHING, Vector3.ZERO, 6, false)
		k.cyl(0.1, 0.11, ph, Vector3(x, top + 0.07 + ph * 0.5, base.z), "paint", TERRACOTTA.darkened(0.06 * ((pick >> i) % 3)), Vector3.ZERO, 6)
		k.cyl(0.103, 0.103, 0.07, Vector3(x, top + 0.035 + ph, base.z), "paint", SOOT.lerp(TERRACOTTA, 0.25), Vector3.ZERO, 6, false)
		if (pick >> (i + 2)) % 4 == 0:
			# a cowl against the downdraught: a hood on its stays
			k.cyl(0.15, 0.07, 0.12, Vector3(x, top + 0.07 + ph + 0.12, base.z), "paint", IRON, Vector3.ZERO, 6, false)
		else:
			k.cyl(0.07, 0.07, 0.01, Vector3(x, top + 0.075 + ph, base.z), "paint", Color(0.04, 0.04, 0.04), Vector3.ZERO, 6, false)
	if roof.is_valid():
		var hx := size.x * 0.5 + 0.015
		var hz := size.y * 0.5 + 0.015
		for sz: float in [-1.0, 1.0]:
			var z := base.z + sz * hz
			var y: float = maxf(roof.call(base.x - hx, z), roof.call(base.x + hx, z))
			k.plate(Vector3(hx * 2.0 + 0.02, 0.16, 0.012), Vector3(base.x, y + 0.05, z + sz * 0.006), "paint", LEAD)
		for sx: float in [-1.0, 1.0]:
			var x := base.x + sx * (hx + 0.006)
			var a := Vector3(x, float(roof.call(x, base.z - hz)) + 0.05, base.z - hz - 0.012)
			var b := Vector3(x, float(roof.call(x, base.z + hz)) + 0.05, base.z + hz + 0.012)
			k.beam(a, b, 0.012, 0.16, "paint", LEAD)


## A tall works chimney from `base`: tapered, banded with iron hoops, a cap
## round its mouth and the soot inside it.
static func stack(k: BuildingKit, base: Vector3, r_bottom: float, r_top: float, h: float, material := "brick", col := Color(0.58, 0.37, 0.28)) -> void:
	var kind := BuildingMaterials.surface(material)
	k.cyl(r_top, r_bottom, h, base + Vector3(0, h * 0.5, 0), kind, col, Vector3.ZERO, 12)
	for f: float in [0.3, 0.6, 0.88]:
		var r := lerpf(r_bottom, r_top, f) + 0.02
		k.cyl(r, r, 0.07, base + Vector3(0, h * f, 0), "metal_dark", IRON, Vector3.ZERO, 12, false)
	k.cyl(r_top + 0.05, r_top + 0.05, 0.22, base + Vector3(0, h + 0.05, 0), "concrete", Color(0.5, 0.49, 0.46), Vector3.ZERO, 12)
	k.cyl(r_top - 0.04, r_top - 0.04, 0.02, base + Vector3(0, h + 0.161, 0), "plain_dark", Color(0.03, 0.03, 0.03), Vector3.ZERO, 12, false)


const SOOT := Color(0.05, 0.048, 0.045)
const RUST := Color(0.4, 0.24, 0.13)


## A boiler's steel stack out through a roof at `base`, rising `h` above it:
## a kerb round the hole and a storm collar over the kerb to keep the rain
## out, the stack in flanged lengths, a band above the top joint with guys
## from it to blocks at `anchors` (on the roof: a stack this tall can't be
## trusted to its base alone in a wind), a rain cap on stays over the mouth.
## Weathered as one is after years of firing: its top blackened, soot run
## down from it and rust weeping from the joints (`wear` places the streaks).
static func steel_stack(k: BuildingKit, base: Vector3, r: float, h: float, anchors: Array, wear: RandomNumberGenerator, col := Color(0.38, 0.35, 0.31)) -> void:
	var kerb := 0.18
	k.box(Vector3(r * 2.0 + 0.3, kerb, r * 2.0 + 0.3), base + Vector3(0, kerb * 0.5, 0), "concrete", Color(0.5, 0.5, 0.47))
	k.plate(Vector3(r * 2.0 + 0.36, 0.02, r * 2.0 + 0.36), base + Vector3(0, kerb + 0.01, 0), "steel", col.lightened(0.12), Vector3.ZERO, true)
	k.cyl(r + 0.02, r + 0.13, 0.14, base + Vector3(0, kerb + 0.09, 0), "steel", col.lightened(0.08), Vector3.ZERO, 14)
	# the steel, darkening up into the soot that blackens the top
	var y0 := base.y + kerb
	var top := base.y + h
	var black := top - 0.7
	var at := Vector3(base.x, 0, base.z)
	var y := y0
	for band: Vector2 in [Vector2(top - 1.45, 0.0), Vector2(top - 1.2, 0.25), Vector2(top - 0.95, 0.5), Vector2(black, 0.75)]:
		if band.x - y > 0.01:
			k.cyl(r, r, band.x - y, at + Vector3(0, (y + band.x) * 0.5, 0), "steel", col.lerp(SOOT, band.y), Vector3.ZERO, 14)
			y = band.x
	k.cyl(r, r, top - black, at + Vector3(0, (black + top) * 0.5, 0), "plain_dark", SOOT, Vector3.ZERO, 14)
	k.cyl(r + 0.022, r + 0.022, 0.06, at + Vector3(0, top - 0.03, 0), "plain_dark", SOOT, Vector3.ZERO, 14)
	# the flanged joints, a length every metre and a half or less, rust
	# weeping from each
	var lengths := maxi(2, int((top - y0) / 1.4))
	var joints: Array[float] = []
	for i in range(1, lengths):
		var jy := y0 + (top - y0) * i / lengths
		joints.append(jy)
		k.cyl(r + 0.04, r + 0.04, 0.05, at + Vector3(0, jy, 0), "steel", col.darkened(0.15), Vector3.ZERO, 14, false)
		for s in 4:
			_streak(k, at, r, jy - 0.03, wear.randf() * TAU, wear.randf_range(0.3, 1.0), wear.randf_range(0.05, 0.11), RUST, col)
	for s in 6:
		_streak(k, at, r, black + 0.05, wear.randf() * TAU, wear.randf_range(0.4, 1.5), wear.randf_range(0.05, 0.12), SOOT, col)
	# the guys, from a band just over the top joint
	var gy: float = joints[joints.size() - 1] + 0.14
	k.cyl(r + 0.03, r + 0.03, 0.1, at + Vector3(0, gy, 0), "metal_dark", IRON, Vector3.ZERO, 14)
	for foot: Vector3 in anchors:
		var out := Vector3(foot.x - at.x, 0, foot.z - at.z).normalized()
		var lug := at + Vector3(0, gy, 0) + out * (r + 0.03)
		k.plate(Vector3(0.1, 0.1, 0.012), lug + out * 0.04, "metal_dark", IRON, Vector3(0, atan2(out.x, out.z), 0))
		BuildingWire.guy(k, lug + out * 0.08, foot, false, "block")
	# the rain cap over the mouth, on four stays, its underside sooted
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		k.rod(at + d * r + Vector3(0, top - 0.04, 0), at + d * r * 1.25 + Vector3(0, top + 0.24, 0), 0.014, "plain_dark", SOOT, 4, false)
	k.cyl(r * 1.52, r * 1.52, 0.012, at + Vector3(0, top + 0.245, 0), "plain_dark", SOOT, Vector3.ZERO, 14, false)
	k.cyl(0.03, r * 1.6, r * 0.55, at + Vector3(0, top + 0.25 + r * 0.275, 0), "plain", col.lerp(SOOT, 0.45), Vector3.ZERO, 14)


## A streak run down a round stack from `y` (soot from the top, rust from a
## joint), `run` long, `w` wide, facing out at `angle` round it, fading
## from `from` into the steel `col` as it runs.
static func _streak(k: BuildingKit, at: Vector3, r: float, y: float, angle: float, run: float, w: float, from: Color, col: Color) -> void:
	var out := Vector3(cos(angle), 0, sin(angle))
	var face := Vector3(0, atan2(out.x, out.z), 0)
	for seg in 3:
		var sl := run / 3.0
		k.block(Vector3(w * (1.0 - seg * 0.25), sl, 0.006), at + out * (r + 0.004) + Vector3(0, y - sl * (seg + 0.5), 0), "plain", from.lerp(col, 0.25 + seg * 0.25), face, false)


## A flue or vent pipe from `base`, `h` tall, under a cowl that keeps the
## rain out: a collar where it leaves the roof, a cap on three stays.
static func flue(k: BuildingKit, base: Vector3, r: float, h: float, col := Color(0.25, 0.26, 0.25), kind := "metal_dark") -> void:
	k.cyl(r + 0.03, r + 0.05, 0.08, base + Vector3(0, 0.04, 0), kind, col.darkened(0.15), Vector3.ZERO, 10, false)
	k.cyl(r, r, h, base + Vector3(0, h * 0.5, 0), kind, col, Vector3.ZERO, 10)
	k.cyl(0.0, r * 2.3, r * 1.2, base + Vector3(0, h + r * 1.4, 0), kind, col, Vector3.ZERO, 10)
	for i in 3:
		var a := TAU * i / 3.0
		k.rod(base + Vector3(cos(a) * r, h - 0.02, sin(a) * r), base + Vector3(cos(a) * r * 1.4, h + r * 0.9, sin(a) * r * 1.4), 0.008, kind, col, 4, false)


# --- plant -------------------------------------------------------------------------------

## A split air-conditioning unit standing at `base`, facing +z turned by `yaw`:
## the casing, the fan guard and its motor, side louvres, the feet.
static func ac_unit(k: BuildingKit, base: Vector3, yaw := 0.0, col := Color(0.78, 0.78, 0.75)) -> void:
	var a := k.at_point(base, Vector3(0, yaw, 0))
	for x: float in [-0.3, 0.3]:
		a.plate(Vector3(0.06, 0.06, 0.52), Vector3(x, 0.03, 0), "metal_dark", Color(0.3, 0.3, 0.29), Vector3.ZERO, true)
	a.box(Vector3(0.8, 0.55, 0.32), Vector3(0, 0.335, 0), "paint", col)
	# the coil it draws its air through, across its back and down its left
	# end behind a wire guard: a dark finned panel
	a.plate(Vector3(0.72, 0.46, 0.006), Vector3(0, 0.335, -0.162), "metal_dark", Color(0.2, 0.21, 0.2))
	a.plate(Vector3(0.006, 0.46, 0.26), Vector3(-0.402, 0.335, 0), "metal_dark", Color(0.2, 0.21, 0.2))
	a.cyl(0.19, 0.19, 0.02, Vector3(-0.1, 0.335, 0.162), "plain_dark", Color(0.06, 0.06, 0.06), Vector3(PI * 0.5, 0, 0), 14, false)
	a.part(BuildingKit.ring(0.17, 0.2), "metal_dark", Mats.place(Vector3(-0.1, 0.335, 0.168), Vector3(PI * 0.5, 0, 0)), Color(0.35, 0.35, 0.34), false)
	a.plate(Vector3(0.38, 0.016, 0.01), Vector3(-0.1, 0.335, 0.172), "metal_dark", Color(0.35, 0.35, 0.34))
	a.plate(Vector3(0.016, 0.38, 0.01), Vector3(-0.1, 0.335, 0.172), "metal_dark", Color(0.35, 0.35, 0.34))
	a.cyl(0.05, 0.05, 0.03, Vector3(-0.1, 0.335, 0.17), "metal_dark", Color(0.3, 0.3, 0.3), Vector3(PI * 0.5, 0, 0), 8, false)
	for i in 5:
		a.plate(Vector3(0.18, 0.012, 0.01), Vector3(0.24, 0.17 + i * 0.075, 0.163), "paint", col.darkened(0.3))
	a.rod(Vector3(0.36, 0.12, -0.12), Vector3(0.36, 0.12, -0.4), 0.012, "metal_dark", Color(0.6, 0.45, 0.3), 4, false)


# --- on a house's walls ------------------------------------------------------------------
# (in a kit at the wall's outer face: x along it, y up from the ground, +z out)

const BRASS := Color(0.62, 0.48, 0.22)
## A house number's plate and figures: blue enamel, white, black and brass.
const NUMBERS := [[Color(0.1, 0.2, 0.45), Color(0.92, 0.92, 0.88)], [Color(0.92, 0.91, 0.86), Color(0.08, 0.08, 0.08)],
	[Color(0.12, 0.12, 0.12), Color(0.62, 0.48, 0.22)], [Color(0.55, 0.22, 0.14), Color(0.92, 0.9, 0.84)]]
const LETTERBOXES := [Color(0.15, 0.25, 0.18), Color(0.55, 0.12, 0.1), Color(0.12, 0.12, 0.12), Color(0.5, 0.5, 0.48)]
const MATS := [Color(0.5, 0.38, 0.22), Color(0.14, 0.14, 0.13), Color(0.36, 0.13, 0.1)]
const HOSES := [Color(0.15, 0.4, 0.15), Color(0.75, 0.6, 0.1), Color(0.2, 0.22, 0.25)]
## The seven segments a figure is made of ([x0, y0, x1, y1] in a cell 0.6
## wide and 1 high: top, upper right, lower right, bottom, lower left, upper
## left, middle), and which of them each of 0 to 9 lights (a bit each).
const _SEGMENTS := [[0.0, 0.84, 0.6, 1.0], [0.44, 0.5, 0.6, 1.0], [0.44, 0.0, 0.6, 0.5], [0.0, 0.0, 0.6, 0.16],
	[0.0, 0.0, 0.16, 0.5], [0.0, 0.5, 0.16, 1.0], [0.0, 0.42, 0.6, 0.58]]
const _FIGURES := [63, 6, 91, 79, 102, 109, 125, 7, 127, 111]


## The cabinet the mains come in at, on a wall with its foot at `p`: low on
## the wall for the electricity, standing on the ground for the gas (`gas`).
## A moulded box with its door, the window the meter's read through, a key
## slot, and (off the ground) the duct the cable comes up in.
static func meter_box(k: BuildingKit, p: Vector3, gas := false) -> void:
	var s := Vector3(0.45, 0.5, 0.24) if gas else Vector3(0.4, 0.55, 0.19)
	var col := Color(0.78, 0.74, 0.62) if gas else Color(0.82, 0.8, 0.73)
	k.box(s, p + Vector3(0, s.y * 0.5, s.z * 0.5), "paint", col)
	k.plate(Vector3(s.x - 0.05, s.y - 0.05, 0.01), p + Vector3(0, s.y * 0.5, s.z + 0.004), "paint", col.darkened(0.08))
	k.plate(Vector3(0.14, 0.09, 0.008), p + Vector3(0, s.y * 0.66, s.z + 0.01), "glass", Color(0.25, 0.28, 0.3))
	k.plate(Vector3(0.025, 0.04, 0.008), p + Vector3(s.x * 0.32, s.y * 0.45, s.z + 0.01), "metal_dark", Color(0.2, 0.2, 0.2))
	if p.y > 0.05:
		k.box(Vector3(0.12, p.y + 0.04, 0.1), Vector3(p.x, p.y * 0.5 - 0.02, 0.05), "paint", col.darkened(0.15))


## An air conditioner's outdoor unit on two angle brackets, their top at `p`
## (on the face): the brackets bolted to the wall, the unit on them, its pipes
## in white trunking from its side into the wall, the drain run down.
static func wall_unit(k: BuildingKit, p: Vector3, col := Color(0.8, 0.8, 0.77)) -> void:
	var steel := Color(0.32, 0.32, 0.31)
	for x: float in [-0.3, 0.3]:
		k.plate(Vector3(0.04, 0.04, 0.5), p + Vector3(x, -0.02, 0.25), "metal_dark", steel, Vector3.ZERO, true)
		k.plate(Vector3(0.05, 0.5, 0.012), p + Vector3(x, -0.25, 0.006), "metal_dark", steel)
		k.bar(p + Vector3(x, -0.46, 0.012), p + Vector3(x, -0.04, 0.42), 0.03, 0.03, "metal_dark", steel, false)
	ac_unit(k, p + Vector3(0, 0, 0.24), 0.0, col)
	var duct := Color(0.88, 0.88, 0.85)
	k.box(Vector3(0.1, 0.06, 0.06), Vector3(p.x + 0.44, p.y + 0.16, 0.24), "paint", duct)
	k.box(Vector3(0.06, 0.06, 0.22), Vector3(p.x + 0.5, p.y + 0.16, 0.13), "paint", duct)
	k.box(Vector3(0.07, 0.55, 0.05), Vector3(p.x + 0.5, p.y + 0.41, 0.025), "paint", duct)
	k.rod(p + Vector3(-0.34, 0.0, 0.22), p + Vector3(-0.34, -0.06, 0.02), 0.008, "rubber", Color(0.08, 0.08, 0.08), 4, false)
	k.rod(p + Vector3(-0.34, -0.06, 0.02), Vector3(p.x - 0.34, 0.25, 0.02), 0.008, "rubber", Color(0.08, 0.08, 0.08), 4, false)


## A satellite dish on an arm off the wall at `p` (on the face), aimed by
## `aim` (pitch out from the wall, yaw): the wall plate, the arm, the dish,
## and its cable clipped down the wall to where it goes in.
static func wall_dish(k: BuildingKit, p: Vector3, aim := Vector3(0.9, 0.0, 0), col := DISH) -> void:
	var steel := Color(0.45, 0.45, 0.44)
	k.plate(Vector3(0.16, 0.24, 0.012), p + Vector3(0, 0, 0.006), "steel", steel)
	k.bar(p + Vector3(0, 0, 0.012), p + Vector3(0, 0, 0.32), 0.04, 0.04, "steel", steel, false)
	dish(k, p + Vector3(0, -0.02, 0.32), 0.3, aim, col, 0.14)
	var black := Color(0.08, 0.08, 0.08)
	k.rod(p + Vector3(0.03, -0.02, 0.31), p + Vector3(0.1, -0.14, 0.012), 0.005, "rubber", black, 4, false)
	k.rod(p + Vector3(0.1, -0.14, 0.012), Vector3(p.x + 0.1, maxf(0.9, p.y - 1.2), 0.012), 0.005, "rubber", black, 4, false)


## An outside tap at `p` (on the face): the copper pipe up to it out of the
## ground, the bib tap with its spout and handle; with `hose` (its colour) a
## hose coiled on a hook beside it, its end run down to the ground.
static func tap(k: BuildingKit, p: Vector3, hose: Variant = null) -> void:
	k.rod(Vector3(p.x, 0.0, 0.025), p + Vector3(0, 0, 0.025), 0.01, "metal_dark", Color(0.55, 0.34, 0.2), 6, false)
	k.rod(p + Vector3(0, 0, 0.025), p + Vector3(0, 0, 0.09), 0.016, "metal", BRASS, 6, false)
	k.rod(p + Vector3(0, 0, 0.09), p + Vector3(0, -0.06, 0.1), 0.011, "metal", BRASS, 6, false)
	k.rod(p + Vector3(0, 0, 0.07), p + Vector3(0, 0.035, 0.07), 0.006, "metal", BRASS, 4, false)
	k.plate(Vector3(0.07, 0.012, 0.02), p + Vector3(0, 0.04, 0.07), "paint", Color(0.55, 0.12, 0.1))
	if hose == null:
		return
	var hook := p + Vector3(0.36, 0.38, 0)
	k.bar(hook, hook + Vector3(0, 0, 0.14), 0.025, 0.025, "metal_dark", IRON, false)
	for i in 3:
		var r := 0.17 + i * 0.01
		k.part(BuildingKit.ring(r - 0.012, r + 0.012), "rubber", Mats.place(hook + Vector3(0.0, -r + 0.01, 0.05 + i * 0.026), Vector3(PI * 0.5, 0, 0.1 * i)), hose, false)
	k.rod(hook + Vector3(-0.17, -0.2, 0.06), Vector3(hook.x - 0.24, 0.02, 0.12), 0.012, "rubber", hose, 4, false)


## A house's number beside its door, `n` on a plate (its middle at `p`, on
## the face): the plate with its rim, the figures standing off it.
static func house_number(k: BuildingKit, p: Vector3, n: int, plate: Color, figure: Color) -> void:
	var digits := str(n)
	var h := 0.085
	var cw := h * 0.6
	var gap := h * 0.25
	var span := digits.length() * cw + (digits.length() - 1) * gap
	k.plate(Vector3(span + 0.08, h + 0.07, 0.012), p + Vector3(0, 0, 0.006), "paint", figure)
	k.plate(Vector3(span + 0.06, h + 0.05, 0.003), p + Vector3(0, 0, 0.0135), "paint", plate)
	for i in digits.length():
		var x0 := -span * 0.5 + i * (cw + gap)
		var lit: int = _FIGURES[digits.unicode_at(i) - 48]
		for s in 7:
			if (lit & (1 << s)) == 0:
				continue
			var r: Array = _SEGMENTS[s]
			var lo := Vector2(x0 + r[0] * h, r[1] * h - h * 0.5)
			var hi := Vector2(x0 + r[2] * h, r[3] * h - h * 0.5)
			k.plate(Vector3(hi.x - lo.x, hi.y - lo.y, 0.002), p + Vector3((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, 0.016), "paint", figure, Vector3.ZERO, false)


## `text` stencilled in paint on a face, `h` tall and centred on the face
## kit's origin, laid just proud of it, in the army's stencil type: strokes a
## seventh of the height, round bowls on the figures and capitals, broken by
## the bridges that held the stencil card's islands in (see _stencil_glyph).
## With `halo` (the colour of what it's sprayed on) the overspray round it: a
## fringe of the paint thinned into that colour. One cached flat mesh a text.
static func stencil(k: BuildingKit, text: String, h: float, col: Color, halo: Variant = null) -> void:
	if halo is Color:
		# (two fringes, the outer fainter: the mist of paint round each stroke)
		for f: Array in [[0.26, 0.22], [0.2, 0.48]]:
			k.part(_stencil_mesh(text, h, float(f[0])), "paint", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0055 + float(f[1]) * 0.002)), (halo as Color).lerp(col, float(f[1])), false)
	# (clear of the grime laid over a face at 2 to 4 mm)
	k.part(_stencil_mesh(text, h, 0.14), "paint", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.008)), col, false)


static var _stencils := {}


## (`text`'s flat mesh in strokes `width` of the height wide, `h` tall and
## centred on the origin, cached a text: each character's triangles, cached a
## character, scaled and laid side by side, so a building's own number costs
## no stroking)
static func _stencil_mesh(text: String, h: float, width: float) -> ArrayMesh:
	var key := "stencil|%s|%.3f|%.2f" % [text, h, width]
	var m: ArrayMesh = _stencils.get(key)
	if m != null:
		return m
	var total := -0.22
	for i in text.length():
		total += float(_glyph(text[i], width)[0]) + 0.22
	var x := -total * 0.5
	var v := PackedVector3Array()
	for i in text.length():
		var g := _glyph(text[i], width)
		v.append_array(Transform3D(Basis.from_scale(Vector3(h, h, 1.0)), Vector3(x * h, -0.5 * h, 0)) * (g[1] as PackedVector3Array))
		x += float(g[0]) + 0.22
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.BACK)
	m = BuildingKit._commit(v, n)
	_stencils[key] = m
	return m


## A character's [width, triangles] in strokes `width` of its height wide,
## a unit tall from its baseline at its cell's left (cached).
static func _glyph(ch: String, width: float) -> Array:
	var key := "%s|%.2f" % [ch, width]
	var g: Array = _glyphs.get(key, [])
	if not g.is_empty():
		return g
	var shape := _stencil_glyph(ch)
	var strokes: Array = []
	for line: PackedVector2Array in shape[1]:
		for j in line.size() - 1:
			strokes.append([line[j], line[j + 1]])
	var tris := VehicleMarkings.stroke_triangles(strokes, width, width * 0.5)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in range(0, tris.size(), 3):
		BuildingKit._tri(v, n, Vector3(tris[i].x, tris[i].y, 0), Vector3(tris[i + 1].x, tris[i + 1].y, 0), Vector3(tris[i + 2].x, tris[i + 2].y, 0), Vector3.BACK)
	g = [float(shape[0]), v]
	_glyphs[key] = g
	return g


static var _glyphs := {}


## A character of the stencil type as [width, polylines], in units of its
## height from its baseline: the stroke's centre line, a stroke's half-width
## in from the cell's edges. Bowls are arcs; where a stroke would close an
## island (an 0, a 6, an 8, an R, a D) it stops short and leaves the bridge.
static func _stencil_glyph(ch: String) -> Array:
	match ch:
		"0", "O":
			var w := 0.6 if ch == "0" else 0.7
			var cx := w * 0.5
			return [w, [_arc(cx, 0.5, cx - 0.07, 0.43, 104.0, 256.0), _arc(cx, 0.5, cx - 0.07, 0.43, -76.0, 76.0)]]
		"1":
			return [0.34, [PackedVector2Array([Vector2(0.27, 0.07), Vector2(0.27, 0.93), Vector2(0.07, 0.78)])]]
		"2":
			var two := _arc(0.3, 0.7, 0.23, 0.23, 160.0, -30.0)
			two.append_array(PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.53, 0.07)]))
			return [0.6, [two]]
		"3":
			var three := _arc(0.3, 0.72, 0.22, 0.21, 155.0, -90.0)
			three.append_array(_arc(0.3, 0.29, 0.23, 0.22, 90.0, -155.0))
			return [0.6, [three]]
		"4":
			return [0.6, [PackedVector2Array([Vector2(0.42, 0.07), Vector2(0.42, 0.93)]), PackedVector2Array([Vector2(0.34, 0.86), Vector2(0.07, 0.32), Vector2(0.56, 0.32)])]]
		"5":
			return [0.6, [PackedVector2Array([Vector2(0.53, 0.93), Vector2(0.1, 0.93), Vector2(0.08, 0.55)]), _arc(0.29, 0.32, 0.24, 0.25, 150.0, -150.0)]]
		"6", "9":
			var lines := [_arc(0.33, 0.5, 0.26, 0.43, 55.0, 200.0), _arc(0.3, 0.28, 0.23, 0.21, -175.0, 105.0)]
			if ch == "9":
				for i in lines.size():
					var turned := PackedVector2Array()
					for p: Vector2 in lines[i]:
						turned.append(Vector2(0.6 - p.x, 1.0 - p.y))
					lines[i] = turned
			return [0.6, lines]
		"7":
			return [0.6, [PackedVector2Array([Vector2(0.06, 0.93), Vector2(0.54, 0.93), Vector2(0.2, 0.07)])]]
		"8":
			return [0.6, [_arc(0.3, 0.73, 0.2, 0.2, 104.0, 256.0), _arc(0.3, 0.73, 0.2, 0.2, -76.0, 76.0),
				_arc(0.3, 0.28, 0.23, 0.21, 104.0, 256.0), _arc(0.3, 0.28, 0.23, 0.21, -76.0, 76.0)]]
		"R":
			var bowl := PackedVector2Array([Vector2(0.16, 0.93)])
			bowl.append_array(_arc(0.29, 0.72, 0.24, 0.21, 90.0, -90.0))
			bowl.append(Vector2(0.16, 0.51))
			return [0.6, [PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.07, 0.93)]), bowl, PackedVector2Array([Vector2(0.3, 0.51), Vector2(0.54, 0.07)])]]
		"D":
			var d := PackedVector2Array([Vector2(0.16, 0.93)])
			d.append_array(_arc(0.26, 0.5, 0.27, 0.43, 90.0, -90.0))
			d.append(Vector2(0.16, 0.07))
			return [0.6, [PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.07, 0.93)]), d]]
		"C":
			return [0.6, [_arc(0.33, 0.5, 0.26, 0.43, 50.0, 310.0)]]
		"S":
			var ess := _arc(0.3, 0.72, 0.22, 0.21, 15.0, 270.0)
			ess.append_array(_arc(0.3, 0.29, 0.23, 0.22, 90.0, -165.0))
			return [0.6, [ess]]
		"E":
			return [0.58, [PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.07, 0.93)]), PackedVector2Array([Vector2(0.16, 0.93), Vector2(0.53, 0.93)]),
				PackedVector2Array([Vector2(0.16, 0.5), Vector2(0.43, 0.5)]), PackedVector2Array([Vector2(0.16, 0.07), Vector2(0.53, 0.07)])]]
		"T":
			return [0.6, [PackedVector2Array([Vector2(0.03, 0.93), Vector2(0.57, 0.93)]), PackedVector2Array([Vector2(0.3, 0.84), Vector2(0.3, 0.07)])]]
		"I":
			return [0.14, [PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.07, 0.93)])]]
		"N":
			return [0.6, [PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.07, 0.93)]), PackedVector2Array([Vector2(0.12, 0.84), Vector2(0.48, 0.16)]),
				PackedVector2Array([Vector2(0.53, 0.07), Vector2(0.53, 0.93)])]]
		"Y":
			return [0.6, [PackedVector2Array([Vector2(0.03, 0.93), Vector2(0.3, 0.5), Vector2(0.57, 0.93)]), PackedVector2Array([Vector2(0.3, 0.5), Vector2(0.3, 0.07)])]]
		"K":
			return [0.6, [PackedVector2Array([Vector2(0.07, 0.07), Vector2(0.07, 0.93)]), PackedVector2Array([Vector2(0.53, 0.93), Vector2(0.17, 0.46)]),
				PackedVector2Array([Vector2(0.27, 0.58), Vector2(0.54, 0.07)])]]
		"W":
			return [0.74, [PackedVector2Array([Vector2(0.03, 0.93), Vector2(0.2, 0.07), Vector2(0.37, 0.62), Vector2(0.54, 0.07), Vector2(0.71, 0.93)])]]
		"-":
			return [0.46, [PackedVector2Array([Vector2(0.07, 0.48), Vector2(0.39, 0.48)])]]
	return [0.18, []]


## Points round an ellipse centred on (`cx`, `cy`), `rx` by `ry`, from `a0`
## to `a1` degrees (90 the top), a step every fifteen degrees or so.
static func _arc(cx: float, cy: float, rx: float, ry: float, a0: float, a1: float) -> PackedVector2Array:
	var steps := maxi(2, ceili(absf(a1 - a0) / 15.0))
	var out := PackedVector2Array()
	for i in steps + 1:
		var a := deg_to_rad(lerpf(a0, a1, float(i) / steps))
		out.append(Vector2(cx + rx * cos(a), cy + ry * sin(a)))
	return out


## A letterbox on the wall at `p` (its middle, on the face): the box, its
## lid sloped over the slot to shed the rain, the name card.
static func letterbox(k: BuildingKit, p: Vector3, col: Color) -> void:
	k.box(Vector3(0.26, 0.34, 0.1), p + Vector3(0, 0, 0.05), "paint", col)
	k.plate(Vector3(0.28, 0.025, 0.13), p + Vector3(0, 0.18, 0.06), "paint", col.darkened(0.15), Vector3(0.25, 0, 0))
	k.plate(Vector3(0.18, 0.014, 0.006), p + Vector3(0, 0.1, 0.102), "plain_dark", Color(0.05, 0.05, 0.05))
	k.plate(Vector3(0.1, 0.035, 0.004), p + Vector3(0, -0.05, 0.102), "paint", Color(0.9, 0.88, 0.82))


## A doormat lying at `p` (its middle, on the step): the mat, its border.
static func doormat(k: BuildingKit, p: Vector3, col: Color) -> void:
	k.plate(Vector3(0.8, 0.014, 0.48), p + Vector3(0, 0.007, 0), "canvas", col.darkened(0.3), Vector3.ZERO, false)
	k.plate(Vector3(0.7, 0.004, 0.38), p + Vector3(0, 0.016, 0), "canvas", col, Vector3.ZERO, false)


## A water tank on its stand at `base`: legs and a frame, the drum banded
## round, a lid and the pipe down from it.
static func water_tank(k: BuildingKit, base: Vector3, r := 0.45, h := 1.0, col := Color(0.15, 0.17, 0.2)) -> void:
	var lift := 0.25
	for i in 4:
		var a := PI * 0.25 + i * PI * 0.5
		var p := base + Vector3(cos(a), 0, sin(a)) * r * 0.75
		k.plate(Vector3(0.05, lift, 0.05), p + Vector3(0, lift * 0.5, 0), "steel", Color(0.32, 0.32, 0.3), Vector3.ZERO, true)
	k.plate(Vector3(r * 1.7, 0.05, r * 1.7), base + Vector3(0, lift, 0), "steel", Color(0.32, 0.32, 0.3), Vector3.ZERO, true)
	k.cyl(r, r, h, base + Vector3(0, lift + h * 0.5 + 0.025, 0), "paint", col, Vector3.ZERO, 14)
	for f: float in [0.25, 0.75]:
		k.cyl(r + 0.012, r + 0.012, 0.04, base + Vector3(0, lift + 0.025 + h * f, 0), "paint", col.darkened(0.2), Vector3.ZERO, 14, false)
	k.cyl(r * 0.35, r * 0.35, 0.06, base + Vector3(0, lift + h + 0.055, 0), "paint", col.lightened(0.1), Vector3.ZERO, 10, false)
	k.rod(base + Vector3(r * 0.95, lift + 0.12, 0), base + Vector3(r * 1.2, 0.02, 0), 0.025, "metal_dark", Color(0.3, 0.3, 0.3), 6, false)


## A dish reflector's matte light grey (a white dish would focus the sun on its
## feed, so they're painted flat and pale, and the years grey them).
const DISH := Color(0.5, 0.51, 0.49)


## A satellite dish at `base` aimed by `aim` (pitch, yaw, roll of its
## boresight from straight up): its pole, the mount head clamped on top, the
## reflector on its hub, and the feed. A small dish (a house's, `r` under half
## a metre) is an offset dish, its LNB on an arm up from its lower rim; a big
## one is a terminal's prime-focus dish, deeper, its feed horn and the boxes
## behind it (LNB, transmitter) held at the focus on four struts from the rim,
## its elevation set by a screw jack from the pole to its back. `frame`: it
## stands on a flat roof as such things do, on a ballast frame (steel sections
## on rubber pads weighed down with concrete blocks) rather than through the
## membrane. The rolled rim and the back are a shade darker: what the rain
## leaves on them.
static func dish(k: BuildingKit, base: Vector3, r := 0.38, aim := Vector3(-0.9, 0.6, 0), col := DISH, post := 0.45, frame := false) -> void:
	var big := r > 0.5
	var galv := Color(0.46, 0.47, 0.45)
	var pr := 0.03 if not big else 0.05
	if frame:
		post -= 0.12
		base = _ballast_frame(k, base, maxf(0.9, r * 1.4))
	k.cyl(pr, pr, post, base + Vector3(0, post * 0.5, 0), "galvanised", galv, Vector3.ZERO, 8)
	var head := base + Vector3(0, post, 0)
	k.cyl(pr + 0.014, pr + 0.014, 0.06 + r * 0.12, head - Vector3(0, 0.03 + r * 0.06, 0), "galvanised", galv.darkened(0.12), Vector3.ZERO, 8)
	var deep := 0.3 if big else 0.2
	var t := maxf(0.005, r * 0.01)
	var hub := maxf(0.04, r * 0.1)
	var place := Mats.place(head + Basis.from_euler(aim) * Vector3(0, hub + t + 0.01, 0), aim)
	var d := k.moved(place)
	d.part(reflector(r, deep), "plain", Transform3D.IDENTITY, col)
	# (its rim and back a shade lighter than its face: the same paint, in
	# the shade of a tilted dish, would otherwise read near black)
	d.part(reflector(r, deep, true), "plain", Transform3D.IDENTITY, col.lightened(0.3))
	# the hub the reflector is bolted to, and the bracket back to the head
	d.cyl(hub * 0.9, hub, hub, Vector3(0, -t - hub * 0.5, 0), "galvanised", galv, Vector3.ZERO, 8)
	k.bar(head, place * Vector3(0, -t - hub, 0), pr * 1.4, pr * 1.4, "galvanised", galv)
	var depth := r * deep
	if big:
		# the back frame the reflector's petals are bolted to: four ribs out
		# from the hub, each in two lengths that follow the bowl's curve a
		# hand behind it
		for i in 4:
			var a := PI * 0.25 + i * PI * 0.5
			var pts: Array[Vector3] = []
			for u: float in [0.1, 0.45, 0.8]:
				pts.append(Vector3(cos(a) * r * u, depth * u * u - t - 0.035, sin(a) * r * u))
			for j in 2:
				d.bar(pts[j], pts[j + 1], 0.035, 0.05, "galvanised", galv)
	var grey := Color(0.24, 0.25, 0.25)
	if big:
		var f := r * r / (4.0 * depth)
		for i in 4:
			var a := PI * 0.25 + i * PI * 0.5
			# (25 mm tubes: thinner ones break up into dots at any distance)
			d.rod(Vector3(cos(a) * r * 0.93, depth * 0.865 + 0.01, sin(a) * r * 0.93), Vector3(cos(a) * 0.05, f + 0.12, sin(a) * 0.05), 0.0125, "plain", col.darkened(0.06), 6)
		# the feed horn looking down into the dish, the LNB and the
		# transmitter (BUC) behind it, the cable down a strut
		# (the horn a flared cone, its mouth a dark round opening with a
		# flange round it, read from the dish's side; the LNB a short round
		# can behind it, the BUC a finned block)
		d.cyl(0.04, 0.11, 0.2, Vector3(0, f + 0.1, 0), "plain", col.darkened(0.1), Vector3.ZERO, 12)
		d.cyl(0.125, 0.125, 0.015, Vector3(0, f + 0.0075, 0), "plain", col.darkened(0.2), Vector3.ZERO, 12, false)
		d.cyl(0.1, 0.1, 0.004, Vector3(0, f - 0.002, 0), "plain_dark", Color(0.05, 0.05, 0.05), Vector3.ZERO, 12, false)
		d.cyl(0.045, 0.045, 0.12, Vector3(0, f + 0.26, 0), "plain_dark", grey, Vector3.ZERO, 8)
		d.box(Vector3(0.2, 0.12, 0.14), Vector3(0.0, f + 0.38, 0.04), "plain", col.darkened(0.15))
		for fx: float in [-0.06, -0.02, 0.02, 0.06]:
			d.plate(Vector3(0.008, 0.1, 0.04), Vector3(fx, f + 0.38, 0.13), "plain", col.darkened(0.22))
		d.rod(Vector3(0.03, f + 0.35, 0.1), Vector3(cos(PI * 0.75) * r * 0.9, depth * 0.81 + 0.03, sin(PI * 0.75) * r * 0.9), 0.008, "rubber", Color(0.06, 0.06, 0.06), 4, false)
		# the elevation jack: from a clamp low on the pole to the back of
		# the dish's lower half
		var low := head - Vector3(0, minf(post * 0.7, r * 0.5), 0)
		k.cyl(pr + 0.012, pr + 0.012, 0.08, low, "galvanised", galv.darkened(0.12), Vector3.ZERO, 8)
		k.rod(low, place * Vector3(0, depth * 0.36 - t - 0.02, r * 0.6), 0.022, "galvanised", galv, 6)
		return
	# an offset dish: the arm up from its lower rim to the LNB at its focus
	var lnb := Vector3(0, r * 0.95, r * 0.42)
	d.bar(Vector3(0, depth * 0.85, r * 0.9), lnb + Vector3(0, -0.04, 0.02), 0.022, 0.016, "galvanised", galv)
	d.cyl(0.022, 0.03, 0.05, lnb + Vector3(0, -0.02, 0), "plain", col.darkened(0.05), Vector3(-0.35, 0, 0), 6, false)
	d.box(Vector3(0.05, 0.1, 0.06), lnb + Vector3(0, 0.05, 0.01), "plain_dark", grey, Vector3(-0.35, 0, 0))


## A dish's reflector of radius `r` (one cached mesh a size): a bowl pressed
## `deep` (its depth over its radius); or with `rim` the rest of it, the rim
## rolled into a bead round its edge to stiffen it and the back a skin's
## thickness under the face (two meshes, so the rim can be tinted apart).
static func reflector(r: float, deep: float, rim := false) -> ArrayMesh:
	var big := r > 0.5
	var depth := r * deep
	var t := maxf(0.005, r * 0.01)
	var b := maxf(0.008, r * 0.022)
	var segs := 40 if big else 24
	var p := PackedVector2Array()
	if not rim:
		var rings := 5 if big else 3
		for i in rings + 1:
			var u := float(i) / rings
			p.append(Vector2(r * u, depth * u * u))
		return BuildingKit.lathe("dish|%.3f|%.2f" % [r, deep], p, segs)
	# (round the bead clockwise from its top, so its outside stays on the left)
	for deg: float in ([90.0, 20.0, -50.0, -120.0] if big else [90.0, 0.0, -90.0]):
		p.append(Vector2(r, depth - b) + Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg))) * b)
	var back := 2
	for i in range(back, -1, -1):
		var u := float(i) / back * (r - b) / r
		p.append(Vector2(r * u, depth * u * u - t))
	var key := "dish_back|%.3f|%.2f" % [r, deep]
	if _backs.has(key):
		return _backs[key]
	# (the back of a tilted dish faces the roof under it, and lit only from
	# there it went near black; out in the open a light grey shell takes the
	# sky round it as well, so its normals lean out toward the rim, as a
	# rounder shell's would, and it shades from the sky above to the roof)
	var m := BuildingKit.lathe("dish_rim|%.3f|%.2f" % [r, deep], p, segs)
	var arrays := m.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in norms.size():
		var out := Vector3(verts[i].x, 0.0, verts[i].z)
		# (the back's faces only: not the bead's underside, turned in)
		if norms[i].y < -0.3 and out.length() > 1e-4 and norms[i].dot(out) >= 0.0:
			norms[i] = (norms[i] + out.normalized() * 2.4 * sqrt(minf(1.0, out.length() / r))).normalized()
	m = BuildingKit._commit(verts, norms)
	_backs[key] = m
	return m


static var _backs := {}


## The ballast frame a mast or dish stands on on a flat roof, at `base`
## (the roof's top), `span` across: two steel channels on rubber pads, two
## cross members with the foot plate the pole is bolted to, concrete blocks
## laid along them. Returns where the pole stands.
static func _ballast_frame(k: BuildingKit, base: Vector3, span: float) -> Vector3:
	var galv := Color(0.44, 0.45, 0.43)
	var h := 0.12
	for sx: float in [-1.0, 1.0]:
		var x := sx * span * 0.4
		for sz: float in [-1.0, 1.0]:
			k.plate(Vector3(0.14, 0.012, 0.14), base + Vector3(x, 0.006, sz * span * 0.42), "rubber", Color(0.07, 0.07, 0.07), Vector3.ZERO, true)
		k.block(Vector3(0.08, 0.06, span), base + Vector3(x, 0.042, 0), "galvanised", galv)
		k.block(Vector3(span * 0.8 + 0.08, 0.05, 0.08), base + Vector3(0, 0.097, sx * span * 0.22), "galvanised", galv)
		# the blocks, three a side, laid along each channel's outer flange
		for i in 3:
			var z := (i - 1) * span * 0.3 + (0.04 if sx > 0.0 else -0.04)
			k.block(Vector3(0.22, 0.1, 0.42), base + Vector3(x + sx * 0.16, 0.05, z), "precast", Color(0.5, 0.49, 0.46).darkened(0.05 * ((i + int(sx) + 3) % 3)))
	k.plate(Vector3(0.36, 0.016, span * 0.44 + 0.08), base + Vector3(0, h + 0.008, 0), "galvanised", galv.darkened(0.08), Vector3.ZERO, true)
	return base + Vector3(0, h + 0.016, 0)


## A pipe run from `a` to `b` held off a wall, `wall` the offset from its
## axis to the wall's face: flanged joints every three metres or so, a
## bracket back to the wall between each pair. `into_wall`: it comes out of
## the wall at one end and goes back in at the other (a service run between
## two parts of a building), an elbow and a flange on the wall at each.
static func pipe(k: BuildingKit, a: Vector3, b: Vector3, r: float, col: Color, wall: Vector3, kind := "steel", into_wall := false) -> void:
	k.rod(a, b, r, kind, col, 10)
	var n := maxi(1, int(a.distance_to(b) / 3.0))
	var rot := BuildingKit.aim(b - a).get_euler()
	var w := wall.normalized()
	for i in n + 1:
		k.cyl(r + 0.035, r + 0.035, 0.05, a.lerp(b, float(i) / n), kind, col.darkened(0.12), rot, 10, false)
	for i in n:
		var q := a.lerp(b, (i + 0.5) / n)
		k.beam(q + w * r, q + wall, 0.05, 0.05, "metal_dark", IRON, false)
		k.plate(Vector3(0.012, 0.14, 0.14) if absf(w.x) > 0.5 else Vector3(0.14, 0.14, 0.012), q + wall - w * 0.006, "metal_dark", IRON)
	if into_wall:
		for e: Vector3 in [a, b]:
			k.rod(e, e + wall, r, kind, col, 10)
			k.part(Res.sphere(r, 10), kind, Transform3D(Basis.IDENTITY, e), col)
			k.cyl(r + 0.06, r + 0.06, 0.03, e + wall - w * 0.015, kind, col.darkened(0.12), BuildingKit.aim(w).get_euler(), 10, false)


# --- masts, aerials, flags, lamps -------------------------------------------------------

## A sectional radio mast from `base`, `h` tall, guyed at two levels to
## `guys` anchors round it, an aerial array at the top.
## `spread` is how far out the anchors are as a share of its height, `foot`
## the height they're made fast at (the ground, or the roof it stands on).
static func mast(k: BuildingKit, base: Vector3, h: float, guys := 3, yaw := 0.0, col := Color(0.25, 0.26, 0.27), spread := 0.45, foot := NAN, levels: Array = [0.5, 0.9]) -> void:
	k.box(Vector3(0.36, 0.12, 0.36), base + Vector3(0, 0.06, 0), "concrete", Color(0.5, 0.49, 0.46))
	var sections := 3
	for i in sections:
		var r0 := lerpf(0.07, 0.035, float(i) / sections)
		var r1 := lerpf(0.07, 0.035, float(i + 1) / sections)
		var y0 := h * i / sections
		k.cyl(r1, r0, h / sections, base + Vector3(0, y0 + h / sections * 0.5, 0), "steel", col, Vector3.ZERO, 8)
		if i > 0:
			k.cyl(r0 + 0.015, r0 + 0.015, 0.1, base + Vector3(0, y0, 0), "steel", col.darkened(0.1), Vector3.ZERO, 8, false)
	# the aerial: a whip and a crossed dipole
	k.rod(base + Vector3(0, h, 0), base + Vector3(0, h + 1.6, 0), 0.012, "metal_dark", null, 4, false)
	for s: float in [-1.0, 1.0]:
		k.rod(base + Vector3(0, h - 0.4, 0), base + Vector3(s * 1.2, h + 0.5, 0), 0.012, "steel", col, 4, false)
	var fy := base.y if is_nan(foot) else foot
	for lvl: float in levels:
		for i in guys:
			var a := yaw + TAU * i / guys
			var anchor := Vector3(base.x, fy, base.z) + Vector3(cos(a), 0, sin(a)) * h * spread
			BuildingWire.guy(k, base + Vector3(0, h * lvl, 0), anchor, false, "picket" if is_nan(foot) else "block")


## A whip aerial on its base at `base`.
static func whip(k: BuildingKit, base: Vector3, h := 2.4, lean := Vector3(0.05, 0, 0.04)) -> void:
	k.cyl(0.04, 0.05, 0.08, base + Vector3(0, 0.04, 0), "metal_dark", Color(0.2, 0.2, 0.2), Vector3.ZERO, 8, false)
	k.cyl(0.02, 0.02, 0.14, base + Vector3(0, 0.15, 0), "rubber", null, Vector3.ZERO, 6, false)
	k.part(Res.cyl(0.006, 0.011, h, 4), "metal_dark", Transform3D(Basis.from_euler(lean), base + Vector3(0, 0.22, 0) + Basis.from_euler(lean) * Vector3(0, h * 0.5, 0)), Color(0.15, 0.15, 0.15), false)


## A flagpole at `base`, `h` tall: a footing, the tapered pole, the truck and
## finial at the top, the halyard down to its cleat. Returns where the flag's
## hoist (its top inner corner) hangs, for the builder's own flag.
static func flagpole(k: BuildingKit, base: Vector3, h: float, col := Color(0.8, 0.8, 0.78), footing := true) -> Vector3:
	if footing:
		k.cyl(0.22, 0.28, 0.3, base + Vector3(0, 0.15, 0), "concrete", Color(0.52, 0.5, 0.47), Vector3.ZERO, 10)
	k.cyl(0.04, 0.065, h, base + Vector3(0, h * 0.5, 0), "steel", col, Vector3.ZERO, 8)
	k.cyl(0.055, 0.055, 0.08, base + Vector3(0, h + 0.02, 0), "steel", col.darkened(0.2), Vector3.ZERO, 8, false)
	k.part(Res.sphere(0.07, 6), "paint", Transform3D(Basis.IDENTITY, base + Vector3(0, h + 0.12, 0)), Color(0.75, 0.62, 0.25), false)
	k.rod(base + Vector3(0.06, 1.1, 0), base + Vector3(0.06, h - 0.05, 0), 0.005, "canvas", Color(0.75, 0.72, 0.62), 3, false)
	k.plate(Vector3(0.03, 0.14, 0.03), base + Vector3(0.075, 1.15, 0), "metal_dark", IRON)
	return base + Vector3(0.06, h - 0.1, 0)


## A lamp post at `base` with its lantern out on an arm along `out`.
static func lamp(k: BuildingKit, base: Vector3, out: Vector3, h := 4.6, col := Color(0.22, 0.23, 0.24)) -> void:
	var o := Vector3(out.x, 0, out.z).normalized()
	k.cyl(0.11, 0.13, 0.35, base + Vector3(0, 0.175, 0), "metal", col, Vector3.ZERO, 8)
	k.cyl(0.06, 0.08, h, base + Vector3(0, h * 0.5, 0), "metal", col, Vector3.ZERO, 8)
	var top := base + Vector3(0, h - 0.05, 0)
	k.beam(top, top + o * 0.9 + Vector3(0, 0.06, 0), 0.06, 0.08, "metal", col, false)
	k.beam(top + Vector3(0, -0.5, 0), top + o * 0.5 + Vector3(0, 0.02, 0), 0.04, 0.04, "metal", col, false)
	var head := top + o * 0.88
	k.box(Vector3(0.38, 0.1, 0.22), head, "metal", Color(0.3, 0.3, 0.3), Vector3(0, atan2(o.x, o.z) + PI * 0.5, 0), false)
	k.plate(Vector3(0.3, 0.012, 0.15), head + Vector3(0, -0.055, 0), "glass", Color(0.55, 0.52, 0.45), Vector3(0, atan2(o.x, o.z) + PI * 0.5, 0))


# --- stores ------------------------------------------------------------------------------

## A 200-litre drum at `base` (standing, or lying with its axis along `yaw`):
## the shell, its two rolling hoops and rims, the bungs in the lid.
static func drum(k: BuildingKit, base: Vector3, col: Color, lying := false, yaw := 0.0, kind := "car_paint") -> void:
	var rot := Vector3(0, yaw, PI * 0.5) if lying else Vector3(0, yaw, 0)
	var d := k.at_point(base + (Vector3(0, 0.29, 0) if lying else Vector3(0, 0.44, 0)), rot)
	d.cyl(0.29, 0.29, 0.88, Vector3.ZERO, kind, col, Vector3.ZERO, 14)
	for y: float in [-0.43, -0.15, 0.15, 0.43]:
		d.cyl(0.3, 0.3, 0.025 if absf(y) < 0.3 else 0.03, Vector3(0, y, 0), kind, col.darkened(0.15), Vector3.ZERO, 14, false)
	d.cyl(0.035, 0.035, 0.02, Vector3(0.17, 0.445, 0.05), "steel", Color(0.4, 0.4, 0.38), Vector3.ZERO, 6, false)
	d.cyl(0.022, 0.022, 0.02, Vector3(-0.16, 0.445, -0.08), "steel", Color(0.4, 0.4, 0.38), Vector3.ZERO, 6, false)


## A crate `size` standing at `base` turned by `yaw`: the box, battens round
## each end, rope handles; with `lid` the lid boards' line round the top.
static func crate(k: BuildingKit, base: Vector3, size: Vector3, col: Color, yaw := 0.0, kind := "wood", handles := true, lid := true) -> void:
	var c := k.at_point(base, Vector3(0, yaw, 0))
	c.box(size, Vector3(0, size.y * 0.5, 0), kind, col)
	for sx: float in [-1.0, 1.0]:
		c.plate(Vector3(0.05, size.y + 0.01, size.z + 0.01), Vector3(sx * (size.x * 0.5 - 0.06), size.y * 0.5, 0), kind, col.darkened(0.15), Vector3.ZERO, true)
		if handles:
			c.part(BuildingKit.ring(0.03, 0.05), "canvas", Mats.place(Vector3(sx * (size.x * 0.5 + 0.01), size.y * 0.55, 0), Vector3(0, 0, PI * 0.5)), Color(0.55, 0.5, 0.36), false)
	if lid:
		c.plate(Vector3(size.x - 0.2, 0.012, size.z + 0.006), Vector3(0, size.y - 0.06, 0), kind, col.darkened(0.3))


## A wooden pallet `size` (x by z) at `base`: deck boards on three stringers,
## boards under them; its deck is 0.13 m up.
static func pallet(k: BuildingKit, base: Vector3, size := Vector2(1.15, 1.0), col := Color(0.55, 0.45, 0.32), yaw := 0.0) -> void:
	k.part(BuildingKit.shape("pallet|%.2f|%.2f" % [size.x, size.y], func() -> Array:
		var out: Array = []
		var boards := maxi(4, int(round(size.y / 0.18)))
		for s in boards:
			out.append(BuildingKit.piece(Vector3(size.x, 0.022, 0.12), Vector3(0, 0.119, -size.y * 0.5 + 0.06 + s * (size.y - 0.12) / (boards - 1))))
		for s in 3:
			var x := -size.x * 0.5 + 0.05 + s * (size.x - 0.1) * 0.5
			out.append(BuildingKit.piece(Vector3(0.1, 0.09, size.y), Vector3(x, 0.063, 0)))
		for s in 3:
			out.append(BuildingKit.piece(Vector3(size.x, 0.018, 0.1), Vector3(0, 0.009, -size.y * 0.5 + 0.05 + s * (size.y - 0.1) * 0.5)))
		return out), "wood", Mats.place(base, Vector3(0, yaw, 0)), col)


## How high the square's paving stands over a bollard's anchor: the bollard is
## set into it, its foot bedded below the slabs' top.
const BOLLARD_PAVING := 0.1
## The cast body's profile, turned round its axis: (radius, height over the
## paving) from the foot up. The pattern of the old town bollards: a plinth
## with a rounded arris, a cove into the shaft, the shaft tapering a little as
## it rises, a collar of a square bead between fillet steps, a recessed neck
## for the reflective band, a second bead under a cornice that oversails it
## (BOLLARD_DOME), and the dome rising to a ball (BOLLARD_KNOB). A casting's
## mouldings are crisp: every turn of the profile sharper than BOLLARD_CREASE
## (degrees) is an arris, the rest (the cove, the dome) runs smooth. (The
## plinth and the ball are parts of their own: boots wear the one, hands the
## other.) Twelve sides up to the cornice and no more rings than the shapes
## need: a post is a handful of pixels at the battle camera.
const BOLLARD_FOOT := [Vector2(0.112, -0.03), Vector2(0.112, 0.048), Vector2(0.109, 0.057), Vector2(0.101, 0.063)]
const BOLLARD_BODY := [Vector2(0.101, 0.063), Vector2(0.095, 0.072), Vector2(0.0905, 0.11), Vector2(0.0852, 0.62),
	Vector2(0.098, 0.632), Vector2(0.098, 0.652), Vector2(0.0905, 0.662), Vector2(0.084, 0.668),
	Vector2(0.084, 0.778), Vector2(0.0905, 0.782), Vector2(0.098, 0.79), Vector2(0.098, 0.802), Vector2(0.105, 0.81)]
## The cornice and the dome over it, turned with twice the sides: their rims
## are what an eye runs round from above, and twelve sides showed as corners
## there. (Their first ring is drawn in to the twelve faces below, so the two
## meet edge to edge.) The dome is closed: the ball stands in it.
const BOLLARD_DOME := [Vector2(0.105, 0.81), Vector2(0.106, 0.826), Vector2(0.092, 0.834), Vector2(0.0754, 0.8787),
	Vector2(0.0432, 0.9029), Vector2(0.0, 0.912)]
const BOLLARD_CREASE := 36.0
## The ball on top, on a short neck (its foot hidden in the dome): where
## hands rest and rub the paint through to the iron.
const BOLLARD_KNOB := [Vector2(0.0115, 0.907), Vector2(0.0115, 0.9145), Vector2(0.0205, 0.923), Vector2(0.021, 0.935),
	Vector2(0.0135, 0.9465), Vector2(0.0, 0.9515)]
## What throws its shadow: eight sides inside the casting, never seen, a
## tenth of the casting's triangles in every shadow map.
const BOLLARD_SHADOW := [Vector2(0.078, -0.01), Vector2(0.078, 0.84), Vector2(0.0, 0.908)]
## The mortar it was bedded in, struck off round the plinth with a trowel: a
## fillet a finger high against the iron, thinning out across the slabs to an
## edge the trowel left ragged (each post's its own: see _mortar).
const BOLLARD_MORTAR_SIDES := 20
## The reflective band round the neck (heights over the paving): the bottom
## of it, where the splash and the dirt reach, in two strips of their own, the
## lower the grubbier. It's a film stuck to the iron: its corners a millimetre
## off the neck's (BOLLARD_BAND_R; the neck's are 0.084 out).
const BOLLARD_BAND := [0.7055, 0.7115, 0.7185, 0.7695]
const BOLLARD_BAND_R := 0.0852
## How many of the band's faces are left on a peeled one (the next one torn
## off at the middle, the rest bare).
const BOLLARD_PEEL := 6
const BOLLARD_SIDES := 12

static var _bollard_bands := {}


## A bollard's band, the first thing its generator `rng` is asked for (so
## the views can find a peeled one: see tests/fixtures/environment-views.gd):
## [the face it starts from, whether it's half peeled away].
static func bollard_band(rng: RandomNumberGenerator) -> Array:
	return [rng.randi_range(0, BOLLARD_SIDES - 1), rng.randf() < 0.25]


## A cast-iron street bollard, its anchor at `base` under the square's paving,
## its carriageway side towards +z: a body cast in one piece to the old pattern
## (BOLLARD_BODY, BOLLARD_DOME), set through the slabs and bedded in mortar,
## a band of reflective sheeting round its neck to catch the headlights.
## Painted gloss black (`col`). It wears where a real one does: bumpers chip
## it through to the iron on the carriageway side, rust weeping from the
## bigger chips; boots kick the plinth; hands rub the ball on top bright. Each
## from `k`'s generator: here and there one a degree out of plumb, one with
## its plinth scraped, one with its band half peeled.
static func bollard(k: BuildingKit, base: Vector3, col := Color(0.12, 0.12, 0.125)) -> void:
	var rng := k.rng
	var band: Array = bollard_band(rng)
	var lean := Vector3.ZERO
	if rng.randf() < 0.12:
		var la := rng.randf() * TAU
		lean = Vector3(cos(la), 0, sin(la)) * deg_to_rad(rng.randf_range(0.8, 1.6))
	var p := k.at_point(base + Vector3(0, BOLLARD_PAVING, 0), lean)
	# (turned round +z by the lathe; stood up here, once for every bollard)
	var up := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
	p.part(BuildingKit.shape("bollard_body", func() -> Array: return [[VehicleProfiles.revolve(BOLLARD_BODY, BOLLARD_SIDES, BOLLARD_CREASE), up]]), "iron_black", Transform3D.IDENTITY, col, false)
	p.part(BuildingKit.shape("bollard_dome", func() -> Array: return [[_onto_faces(BOLLARD_DOME, BOLLARD_SIDES * 2, BOLLARD_CREASE), up]]), "iron_black", Transform3D.IDENTITY, col, false)
	p.part(BuildingKit.shape("bollard_foot", func() -> Array: return [[VehicleProfiles.revolve(BOLLARD_FOOT, BOLLARD_SIDES, 50.0), up]]), "iron_black_worn", Transform3D.IDENTITY, col)
	p.part(BuildingKit.shape("bollard_knob", func() -> Array: return [[VehicleProfiles.revolve(BOLLARD_KNOB, BOLLARD_SIDES, 50.0), up]]), "iron_polished", Transform3D.IDENTITY, null, false)
	p.part(BuildingKit.shape("bollard_shadow", func() -> Array: return [[VehicleProfiles.revolve(BOLLARD_SHADOW, 8, 89.0), up]]), "iron_black_worn", Transform3D.IDENTITY, col)
	var step := TAU / BOLLARD_SIDES
	# the sheeting, wrapped round the neck and standing a hair proud of its
	# corners, grimed by the street's splash and the weather and darker
	# towards its lower edge; on one post in four half of it peeled away (see
	# bollard_band), a turn of the post round from wherever the fitter started
	var turn := Transform3D(Basis(Vector3.UP, step * int(band[0])), Vector3.ZERO)
	var peeled: bool = band[1]
	var b: Array = BOLLARD_BAND
	# (a shade at a time, so it reads as dirt settling, not a painted stripe)
	var grime := [Color(0.66, 0.655, 0.64), Color(0.57, 0.56, 0.54), Color(0.48, 0.47, 0.45)]
	if peeled:
		var torn: Array = _torn_band(rng)
		for i in 3:
			p.part(torn[i], "reflective", turn, grime[i], false)
		p.part(torn[3], "plain", turn, Color(0.44, 0.43, 0.39), false)
	else:
		p.part(_band("upper", [[0, BOLLARD_SIDES, b[2], b[3]]]), "reflective", turn, grime[0], false)
		p.part(_band("middle", [[0, BOLLARD_SIDES, b[1], b[2]]]), "reflective", turn, grime[1], false)
		p.part(_band("lower", [[0, BOLLARD_SIDES, b[0], b[1]]]), "reflective", turn, grime[2], false)
	if not peeled:
		# (where its ends overlap)
		var so := _facet_out(rng.randi_range(0, BOLLARD_SIDES - 1))
		p.plate(Vector3(0.012, b[3] - b[0], 0.0008), so * (BOLLARD_BAND_R * cos(step * 0.5) + 0.0004) + Vector3(0, (b[0] + b[3]) * 0.5, 0), "reflective", Color(0.62, 0.63, 0.64), Vector3(0, atan2(so.x, so.z), 0))
	# bumpers: chips through the paint at their height on the carriageway side
	# (the four faces towards +z), each a ragged flake: the bare iron in it,
	# rust at the heart of the old ones, a ring of the primer round it where
	# the topcoat flaked off further than the primer did (a post's primer is
	# grey or red oxide), rust running down from the bigger ones. A bumper
	# dragged along it leaves a cluster of scratches, now and then a smear of
	# the other car's paint. Built here as flat pieces of the faces they're
	# on, so they lie on the casting, not on a box.
	var wear := {}
	var primer := Color(0.2, 0.085, 0.055) if rng.randf() < 0.7 else Color(0.34, 0.335, 0.32)
	# (round where the bumpers come, a hand high: most on the face that takes
	# the knocks, the odd one a face either side)
	var hit_face := rng.randi_range(8, 9)
	var hit_y := rng.randf_range(0.4, 0.52)
	for i in rng.randi_range(4, 5):
		var y := clampf(hit_y + rng.randf_range(-0.06, 0.06), 0.35, 0.6)
		var face := hit_face + (rng.randi_range(-1, 1) if rng.randf() < 0.4 else 0)
		_chip(wear, rng, face, y, _shaft_r(y), rng.randf_range(0.006, 0.016), primer)
	_scrapes(wear, rng)
	# a plinth kicked down to the iron
	if rng.randf() < 0.18:
		_chip(wear, rng, rng.randi_range(6, 11), rng.randf_range(0.02, 0.03), 0.112, rng.randf_range(0.007, 0.012), primer)
	for key: String in wear:
		var w: Array = wear[key]
		p.part(_wear_mesh(w[2], w[3]), w[0], Transform3D.IDENTITY, w[1], false)
	# the mortar it was bedded in (level: the paving was laid to the post)
	var bed: Array = _mortar(rng)
	var at := Transform3D(Basis.IDENTITY, base + Vector3(0, BOLLARD_PAVING, 0))
	var mix := rng.randf_range(0.9, 1.05)
	k.part(bed[0], "mortar_bed", at, Color(0.34 * mix, 0.345 * mix, 0.35 * mix), false)
	if bed[1] != null:
		k.part(bed[1], "mortar_bed", at, Color(0.08, 0.08, 0.075), false)


## (for bollard: the lathe's `prof` turned with `sides` faces, a multiple of
## the casting's, its first ring drawn in to the casting's BOLLARD_SIDES faces
## so it meets the part under it edge to edge, no slit between)
static func _onto_faces(prof: Array, sides: int, crease: float) -> ArrayMesh:
	var src: Array = VehicleProfiles.revolve(prof, sides, crease).get_meta(&"src")
	var vs: PackedVector3Array = (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var first: Vector2 = prof[0]
	var step := TAU / BOLLARD_SIDES
	for i in vs.size():
		var v := vs[i]
		if absf(v.z - first.y) < 1e-5:
			var t := atan2(v.y, v.x)
			var r := first.x * cos(step * 0.5) / cos(fposmod(t, step) - step * 0.5)
			vs[i] = Vector3(cos(t) * r, sin(t) * r, v.z)
	return _wear_mesh(vs, src[Mesh.ARRAY_NORMAL])


## (for bollard: a mesh of `vs` and `ns`, kept for the bake)
static func _wear_mesh(vs: PackedVector3Array, ns: PackedVector3Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	Mats.keep_arrays(am, arr)
	return am


## (for bollard: the bed of mortar round its foot, from `rng`: [the bed, its
## cracks or null]. The trowel struck it off against the plinth and left it
## to thin out across the slabs, so its edge, where it runs under the paving's
## top, wanders in and out by a couple of centimetres all the way round, and
## its back dips and swells; it has dried with hairline cracks running out
## from the iron.)
static func _mortar(rng: RandomNumberGenerator) -> Array:
	var n := BOLLARD_MORTAR_SIDES
	var ph0 := rng.randf() * TAU
	var ph1 := rng.randf() * TAU
	# [radius, height] of each ring at each side: the edge under the slabs'
	# top, the back of the fillet, against the plinth's faces
	# (where the edge comes up out of the slabs at each side: swinging in and
	# out round the post, jagged from side to side, a bite out of it here and
	# there where a lump came away)
	var edge: Array[float] = []
	for j in n:
		var t := TAU * j / n
		var e := 0.138 + 0.008 * sin(2.0 * t + ph0) + 0.005 * sin(5.0 * t + ph1) + rng.randf_range(-0.006, 0.006)
		if rng.randf() < 0.2:
			e -= 0.01
		edge.append(clampf(e, 0.122, 0.152))
	var rings := []
	for ring in 3:
		var row: Array[Vector2] = []
		for j in n:
			match ring:
				0:
					row.append(Vector2(edge[j] + 0.004, -0.0025))
				1:
					row.append(Vector2(0.1075 + (edge[j] - 0.1075) * 0.55, 0.007 + rng.randf_range(-0.003, 0.003)))
				_:
					row.append(Vector2(0.1075, 0.015 + rng.randf_range(-0.0015, 0.001)))
		rings.append(row)
	var pts := []
	for row: Array[Vector2] in rings:
		var ring_pts := PackedVector3Array()
		for j in n:
			var t := TAU * j / n
			ring_pts.append(Vector3(cos(t) * row[j].x, row[j].y, -sin(t) * row[j].x))
		pts.append(ring_pts)
	# (smooth: each point's normal from its neighbours across and round)
	var nrm := []
	for i in 3:
		var a: PackedVector3Array = pts[i]
		var b: PackedVector3Array = pts[mini(i + 1, 2)]
		var c: PackedVector3Array = pts[maxi(i - 1, 0)]
		var ring_n := PackedVector3Array()
		for j in n:
			var nn := (b[j] - c[j]).cross(a[(j + 1) % n] - a[(j + n - 1) % n]).normalized()
			ring_n.append(nn if nn.y > 0.0 else -nn)
		nrm.append(ring_n)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	for i in 2:
		var lo: PackedVector3Array = pts[i]
		var hi: PackedVector3Array = pts[i + 1]
		var nlo: PackedVector3Array = nrm[i]
		var nhi: PackedVector3Array = nrm[i + 1]
		for j in n:
			var j1 := (j + 1) % n
			var f := (nlo[j] + nlo[j1] + nhi[j1] + nhi[j]).normalized()
			VehicleProfiles._tri(vs, ns, lo[j], lo[j1], hi[j1], nlo[j], nlo[j1], nhi[j1], f)
			VehicleProfiles._tri(vs, ns, lo[j], hi[j1], hi[j], nlo[j], nhi[j1], nhi[j], f)
	# two hairline cracks from the iron out across the fillet, wandering as
	# they go and gone fine before the edge, on the carriageway side (+z),
	# where the knocks from the street pushed the post
	var cv := PackedVector3Array()
	var cn := PackedVector3Array()
	for c in 2:
		var j := posmod(roundi(n * 0.75) + (rng.randi_range(-3, 2) if c == 0 else rng.randi_range(-6, 5)), n)
		var u := rng.randf_range(0.25, 0.75)
		var reach := rng.randf_range(0.55, 0.75)
		var line := PackedVector3Array()
		for k in 3:
			line.append(_on_bed(pts, j, u, 0.03 + (reach - 0.03) * k / 2.0) + Vector3(0, 0.0012, 0))
			u = clampf(u + rng.randf_range(-0.3, 0.3), 0.05, 0.95)
		for k in 2:
			var side := (line[k + 1] - line[k]).cross(Vector3.UP).normalized()
			var w0 := lerpf(0.0017, 0.0004, k / 2.0) * 0.5
			var w1 := lerpf(0.0017, 0.0004, (k + 1) / 2.0) * 0.5
			VehicleProfiles._tri(cv, cn, line[k] - side * w0, line[k] + side * w0, line[k + 1] + side * w1, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP)
			VehicleProfiles._tri(cv, cn, line[k] - side * w0, line[k + 1] + side * w1, line[k + 1] - side * w1, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP)
	return [_wear_mesh(vs, ns), _wear_mesh(cv, cn) if not cv.is_empty() else null]


## (for _mortar: the point on the bed `pts` (its rings, outer to inner)
## across side `j` at `u` of the way round it, `s` of the way out from the
## iron to the edge)
static func _on_bed(pts: Array, j: int, u: float, s: float) -> Vector3:
	var n: int = (pts[0] as PackedVector3Array).size()
	var q := (1.0 - s) * 2.0
	var i := mini(floori(q), 1)
	var lo: PackedVector3Array = pts[i]
	var hi: PackedVector3Array = pts[i + 1]
	var a := lo[j].lerp(lo[(j + 1) % n], u)
	var b := hi[j].lerp(hi[(j + 1) % n], u)
	return a.lerp(b, q - i)
## (for bollard: a chip on face `face` at height `y`, the casting's corners
## `corner` out there, `size` its rough radius: a ragged polygon, bitten into
## here and there, stretched and turned at random, kept to its face so it lies
## flat on it; round it a ring of the primer, wider in places, where the
## topcoat flaked off further than the primer did; in it the bare iron, rust
## at the heart of the old ones (and all over the oldest), and running down
## from the big ones)
static func _chip(wear: Dictionary, rng: RandomNumberGenerator, face: int, y: float, corner: float, size: float, primer: Color) -> void:
	var out := _facet_out(face)
	var along := Vector3(-out.z, 0, out.x)
	var n := rng.randi_range(6, 7)
	var stretch := rng.randf_range(1.0, 1.6)
	var turn := rng.randf() * TAU
	var outline := PackedVector2Array()
	var rim := PackedVector2Array()
	var reach := 0.0
	for k in n:
		var a := TAU * (k + rng.randf_range(-0.35, 0.35)) / n
		var r := size * rng.randf_range(0.55, 1.0)
		# (a bite out of it)
		if rng.randf() < 0.25:
			r *= 0.5
		outline.append(Vector2(cos(a) * r * stretch, sin(a) * r).rotated(turn))
		rim.append(outline[k] * rng.randf_range(1.35, 1.9))
		reach = maxf(reach, absf(rim[k].x))
	# (kept to its face, rim and all: across a corner it would stand off the next)
	var half := corner * sin(PI / BOLLARD_SIDES) * 0.95
	if reach > half:
		for k in n:
			outline[k] *= half / reach
			rim[k] *= half / reach
		reach = half
	var centre := out * corner * cos(PI / BOLLARD_SIDES) + along * rng.randf_range(reach - half, half - reach) + Vector3(0, y, 0)
	_flake(_bucket(wear, "plain", primer), centre, along, out, rim, 1.0, 0.0006)
	# (a newer chip shows the iron, grey and a little bright, the rust starting
	# at its heart; an old one has rusted over)
	if rng.randf() < 0.7:
		_flake(_bucket(wear, "plain", Color(0.22, 0.215, 0.21)), centre, along, out, outline, 1.0, 0.0009)
		if size > 0.007 and rng.randf() < 0.5:
			_flake(_bucket(wear, "plain", Color(0.17, 0.08, 0.042)), centre, along, out, outline, rng.randf_range(0.35, 0.55), 0.0011)
	else:
		_flake(_bucket(wear, "plain", Color(0.19, 0.09, 0.048)), centre, along, out, outline, 1.0, 0.0009)
	if size > 0.009 and rng.randf() < 0.6:
		# the run: thin, tapering, wandering a little as it goes down
		var run_mesh := _bucket(wear, "plain", Color(0.13, 0.065, 0.036))
		var top := centre + Vector3(0, -size * 0.6, 0) + out * 0.0008
		var width := size * rng.randf_range(0.3, 0.5)
		var length := rng.randf_range(0.02, 0.06)
		var phase := rng.randf() * TAU
		var prev_l := top - along * width * 0.5
		var prev_r := top + along * width * 0.5
		for j in range(1, 3):
			var t := j / 2.0
			var wob := sin(phase + t * 4.0) * 0.0012 * t
			# (the shaft swells a little as the run goes down it: kept on it)
			var swell := (_shaft_r(y - size * 0.6 - length * t) - corner) * cos(PI / BOLLARD_SIDES) if corner < 0.1 else 0.0
			var c := top + Vector3(0, -length * t, 0) + along * clampf(wob, -width, width) + out * swell
			var hw := width * 0.5 * (1.0 - t * 0.9)
			var l := c - along * hw
			var r := c + along * hw
			_wear_tri(run_mesh, prev_l, prev_r, r, out)
			_wear_tri(run_mesh, prev_l, r, l, out)
			prev_l = l
			prev_r = r


## (for _chip: `outline` (around `centre`, in the face's plane: x along it, y
## up), scaled by `grow`, laid `lift` off the face)
static func _flake(into: Array, centre: Vector3, along: Vector3, out: Vector3, outline: PackedVector2Array, grow: float, lift: float) -> void:
	var c := centre + out * lift
	var last := outline[outline.size() - 1] * grow
	for p1 in outline:
		var p0 := last
		last = p1 * grow
		_wear_tri(into, c, c + along * p0.x + Vector3(0, p0.y, 0), c + along * last.x + Vector3(0, last.y, 0), out)


## (for bollard: a bumper's scrape along the carriageway side: three to five
## scratches, each bowed a little and fine at both ends, following the
## casting's faces round. The grit on a bumper drags its own lines: bunched
## here, a gap there, one run long and the next short, most of them only
## through the gloss to the grey under it and one now and then to the iron.
## One time in five the other car's paint smeared along it.)
static func _scrapes(wear: Dictionary, rng: RandomNumberGenerator) -> void:
	var mid := PI * 1.5 + rng.randf_range(-0.3, 0.3)
	var y := rng.randf_range(0.4, 0.55)
	var slope := rng.randf_range(-0.015, 0.015)
	var h := y
	for k in rng.randi_range(3, 5):
		var run := rng.randf_range(0.025, 0.15) / 0.088
		var t0 := mid - run * rng.randf_range(0.2, 0.8)
		var grey: Color = [Color(0.17, 0.17, 0.165), Color(0.2, 0.2, 0.195), Color(0.23, 0.23, 0.225)][rng.randi_range(0, 2)] if rng.randf() < 0.75 else Color(0.29, 0.285, 0.275)
		_scratch(_bucket(wear, "plain", grey), t0, t0 + run, h, slope + rng.randf_range(-0.006, 0.006), rng.randf_range(-0.003, 0.003), rng.randf_range(0.0006, 0.0018), 0.0008)
		h += rng.randf_range(0.0012, 0.004) if rng.randf() < 0.65 else rng.randf_range(0.007, 0.014)
	if rng.randf() < 0.2:
		var paints := [Color(0.42, 0.22, 0.19), Color(0.27, 0.31, 0.4), Color(0.56, 0.56, 0.54), Color(0.31, 0.35, 0.28)]
		var run := rng.randf_range(0.03, 0.06) / 0.088
		_scratch(_bucket(wear, "paint", paints[rng.randi_range(0, paints.size() - 1)]), mid - run * 0.5, mid + run * 0.5, y + 0.006, slope, 0.0, rng.randf_range(0.002, 0.0035), 0.0007)


## (for _scrapes: one strip from lathe angle `t0` to `t1` round the shaft,
## starting at height `y`, rising `slope` over its length and bowed by `sag`,
## `width` across at its middle and to nothing at its ends, `lift` off the
## faces: a point at every corner it crosses, so it never cuts one)
static func _scratch(into: Array, t0: float, t1: float, y: float, slope: float, sag: float, width: float, lift: float) -> void:
	var step := TAU / BOLLARD_SIDES
	var ts: Array[float] = [t0]
	var edge := ceilf(t0 / step) * step
	while edge < t1:
		if edge > t0 + 0.001:
			ts.append(edge)
		edge += step
	ts.append(t1)
	# (and a point halfway along each face, for the bow and the taper)
	var all: Array[float] = []
	for i in ts.size() - 1:
		all.append(ts[i])
		all.append((ts[i] + ts[i + 1]) * 0.5)
	all.append(t1)
	var prev_lo := Vector3.ZERO
	var prev_hi := Vector3.ZERO
	for i in all.size():
		var t: float = all[i]
		var s := (t - t0) / (t1 - t0)
		var h := y + slope * s + sag * 4.0 * s * (1.0 - s)
		var face := floori(t / step)
		var f := t / step - face
		var corner := _shaft_r(h)
		var a := Vector3(cos(face * step), 0, -sin(face * step)) * corner
		var b := Vector3(cos((face + 1) * step), 0, -sin((face + 1) * step)) * corner
		var out := _facet_out(posmod(face, BOLLARD_SIDES))
		var pt := a.lerp(b, f) + Vector3(0, h, 0) + out * lift
		var hw := width * 0.5 * pow(sin(PI * s), 0.7)
		var lo := pt - Vector3(0, hw, 0)
		var hi := pt + Vector3(0, hw, 0)
		if i > 0:
			_wear_tri(into, prev_lo, lo, hi, out)
			_wear_tri(into, prev_lo, hi, prev_hi, out)
		prev_lo = lo
		prev_hi = hi


## (for the wear: the mesh of one surface and colour, [kind, colour, vertices,
## normals], made the first time it's asked for)
static func _bucket(wear: Dictionary, kind: String, col: Color) -> Array:
	var key := "%s|%s" % [kind, col]
	if not wear.has(key):
		wear[key] = [kind, col, PackedVector3Array(), PackedVector3Array()]
	return wear[key]


## (for the wear: one triangle into `into` (see _bucket), facing `n`)
static func _wear_tri(into: Array, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var vs: PackedVector3Array = into[2]
	var ns: PackedVector3Array = into[3]
	VehicleProfiles._tri(vs, ns, a, b, c, n, n, n, n)
	into[2] = vs
	into[3] = ns


## (for bollard: a band half torn away, its own for each post: the film left
## from face 0 round to an edge that wanders across the band as it tore, and
## beyond the edge a strip of the glue it left on the iron, dull and patchy.
## The three strips of the band, upper to lower, then the glue)
static func _torn_band(rng: RandomNumberGenerator) -> Array:
	var b: Array = BOLLARD_BAND
	var step := TAU / BOLLARD_SIDES
	var levels: Array[float] = []
	var edge: Array[float] = []
	var glue: Array[float] = []
	# (the tear wanders as it runs across the band, and the glue it left with it)
	var e := BOLLARD_PEEL + rng.randf_range(-0.2, 0.8)
	var g := rng.randf_range(0.08, 0.25)
	for k in 6:
		levels.append(lerpf(b[0], b[3], k / 5.0))
		edge.append(e * step)
		glue.append(g)
		e += rng.randf_range(-0.22, 0.22)
		g = clampf(g + rng.randf_range(-0.07, 0.07), 0.03, 0.35)
	var out := []
	for strip: Array in [[b[2], b[3]], [b[1], b[2]], [b[0], b[1]]]:
		var rows := []
		for y: float in _strip_levels(levels, strip[0], strip[1]):
			rows.append([y, 0.0, _along(levels, edge, y)])
		out.append(_wrap_rows(rows, BOLLARD_BAND_R))
	var rows := []
	for y: float in levels:
		var t := _along(levels, edge, y)
		rows.append([y, t, t + _along(levels, glue, y)])
	# (on the neck, a hair proud of its faces)
	out.append(_wrap_rows(rows, 0.0848))
	return out


## (for _torn_band: `lo` and `hi` and the `levels` between them)
static func _strip_levels(levels: Array[float], lo: float, hi: float) -> Array[float]:
	var ys: Array[float] = [lo]
	for y in levels:
		if y > lo + 0.0005 and y < hi - 0.0005:
			ys.append(y)
	ys.append(hi)
	return ys


## (for _torn_band: `values` at `levels`, read at `y` between them)
static func _along(levels: Array[float], values: Array[float], y: float) -> float:
	for k in levels.size() - 1:
		if y <= levels[k + 1]:
			return lerpf(values[k], values[k + 1], clampf((y - levels[k]) / (levels[k + 1] - levels[k]), 0.0, 1.0))
	return values[values.size() - 1]


## (for _torn_band: a piece of film round the post, `rows` of [height, from
## angle, to angle] bottom to top, on the lathe's faces `r` out at their
## corners: cut face by face, so it lies flat on each and never cuts across a
## corner of the neck under it; smooth round, as the band is)
static func _wrap_rows(rows: Array, r: float) -> ArrayMesh:
	var step := TAU / BOLLARD_SIDES
	var first := BOLLARD_SIDES * 4
	var last := -BOLLARD_SIDES * 4
	for row: Array in rows:
		first = mini(first, floori(float(row[1]) / step))
		last = maxi(last, ceili(float(row[2]) / step))
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	for k in rows.size() - 1:
		var lo: Array = rows[k]
		var hi: Array = rows[k + 1]
		for i in range(first, last):
			var t0 := i * step
			var t1 := (i + 1) * step
			# (what of each height's span lies on this face: none, a point at its edge)
			var ta := clampf(lo[1], t0, t1)
			var tb := clampf(lo[2], t0, t1)
			var tc := clampf(hi[2], t0, t1)
			var td := clampf(hi[1], t0, t1)
			if tb - ta < 1e-6 and tc - td < 1e-6:
				continue
			var a := _on_faces(ta, r) + Vector3(0, lo[0], 0)
			var bb := _on_faces(tb, r) + Vector3(0, lo[0], 0)
			var c := _on_faces(tc, r) + Vector3(0, hi[0], 0)
			var d := _on_faces(td, r) + Vector3(0, hi[0], 0)
			var na := Vector3(cos(ta), 0, -sin(ta))
			var nb := Vector3(cos(tb), 0, -sin(tb))
			var nc := Vector3(cos(tc), 0, -sin(tc))
			var nd := Vector3(cos(td), 0, -sin(td))
			var f := _facet_out(posmod(i, BOLLARD_SIDES))
			VehicleProfiles._tri(vs, ns, a, bb, c, na, nb, nc, f)
			VehicleProfiles._tri(vs, ns, a, c, d, na, nc, nd, f)
	return _wear_mesh(vs, ns)


## (for the band: the point at lathe angle `t` on the faces whose corners are `r` out)
static func _on_faces(t: float, r: float) -> Vector3:
	var step := TAU / BOLLARD_SIDES
	var face := floori(t / step)
	return Vector3(cos(face * step), 0, -sin(face * step)).lerp(Vector3(cos((face + 1) * step), 0, -sin((face + 1) * step)), t / step - face) * r


## (for bollard: which way the lathe's `i`th face looks, in the post's frame)
static func _facet_out(i: int) -> Vector3:
	var t := (i + 0.5) * TAU / BOLLARD_SIDES
	return Vector3(cos(t), 0, -sin(t))


## (for bollard: the shaft's radius at `y` over the paving, at its corners)
static func _shaft_r(y: float) -> float:
	return lerpf(0.0905, 0.0852, clampf((y - 0.11) / 0.51, 0.0, 1.0))


## (for bollard: the band, its `spans` [from face, to face, bottom, top]
## round the neck, on the lathe's corners so it clears the neck's all round)
static func _band(key: String, spans: Array) -> ArrayMesh:
	if _bollard_bands.has(key):
		return _bollard_bands[key]
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var r := BOLLARD_BAND_R
	for s: Array in spans:
		for i in range(int(s[0]), int(s[1])):
			var t0 := i * TAU / BOLLARD_SIDES
			var t1 := (i + 1) * TAU / BOLLARD_SIDES
			var n0 := Vector3(cos(t0), 0, -sin(t0))
			var n1 := Vector3(cos(t1), 0, -sin(t1))
			var a := n0 * r + Vector3(0, s[2], 0)
			var c := n1 * r + Vector3(0, s[2], 0)
			var d := n1 * r + Vector3(0, s[3], 0)
			var e := n0 * r + Vector3(0, s[3], 0)
			var f := (n0 + n1).normalized()
			VehicleProfiles._tri(vs, ns, a, c, d, n0, n1, n1, f)
			VehicleProfiles._tri(vs, ns, a, d, e, n0, n1, n0, f)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	Mats.keep_arrays(am, arr)
	_bollard_bands[key] = am
	return am
