class_name VmMb4wd
extends RefCounted
## MB 4WD: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## MB 4WD: a two-door Jeep Wrangler (JK) - the flat face with its seven-slot
## grille and round headlights, a flat bonnet between flat-topped wings with
## squared flares, an upright windscreen frame, a tub with exposed door
## hinges, the spare on the tailgate and a sport bar inside. The plain one has
## a soft top; the technicals ride open with a gun on a pintle over the rear:
## "lmg" an LIM-85, "at" an SPG-9.
static func build(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var col := VmCiv._paint(rng_seed, 23 + v.length(), v != "")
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
	VmCiv._xbody(k, m, "civ_mb_tub", [-0.84, 0.58, 1.98, 0.58, 1.98, 0.97, -0.84, 0.97], -hw, hw, 0.035, [[zf, wr, ar], [zr, wr, ar]], fin, col, 5, [], VmCiv.ROLL_BOXY)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.07, 0.25, 2.82), Vector3(s * (hw - 0.033), 1.06, 0.57), fin, col)
	k._box(m, Vector3(hw * 2.0 + 0.004, 0.25, 0.08), Vector3(0, 1.06, 1.94), fin, col)
	k._box(m, Vector3(hw * 2.0, 0.3, 0.16), Vector3(0, 1.07, -0.78), fin, col)
	# bonnet over a narrow engine bay, then the flat-topped wings with flares
	k._box(m, Vector3(1.2, 0.36, 1.1), Vector3(0, 0.78, -1.4), "plain_dark")
	# (the G's bonnet is near flat, pressed with only a faint dome: crowned
	# as a saloon's, the sun gathered on it in one hot round spot; a wreck
	# keeps the bonnet it had)
	VmCiv._xbody(k, m, "civ_mb_bonnet", [-1.96, 0.9, -0.84, 0.9, -0.84, 1.17, -1.96, 1.12], -0.71, 0.71, 0.03, [], fin, col, 8, [], VmCiv.ROLL_BOXY, VehicleWheelArches.CROWN if k.wreck else 0.08)
	for s: float in [-1.0, 1.0]:
		var x0 := 0.6 if s > 0 else -0.95
		VmCiv._xbody(k, m, "civ_mb_wing%d" % int(s), [-2.0, 0.76, -1.9, 0.68, -0.84, 0.6, -0.84, 1.06, -1.98, 1.06], x0, x0 + 0.35, 0.03, [[zf, wr, ar]], fin, col, 5, [], VmCiv.ROLL_BOXY)
		VmCiv._flare(k, m, "civ_mb_ff%d" % int(s), zf, wr, ar - 0.01, ar + 0.07, s * 0.92 - 0.04, s * 0.92 + 0.05, 0.3, PI - 0.15, "plain_dark", VmCiv.TRIM, 5)
		VmCiv._flare(k, m, "civ_mb_fr%d" % int(s), zr, wr, ar - 0.01, ar + 0.07, s * hw - 0.03, s * hw + 0.05, 0.38, PI - 0.38, "plain_dark", VmCiv.TRIM, 5)
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.79, wr, z), wr, 0.29, "gunmetal_w", Color(0.25, 0.25, 0.24))
		# hood latches, indicator on the wing, exposed hinges, the door's
		# shut lines and handle, a black mirror, rock rails
		k._box(m, Vector3(0.05, 0.05, 0.1), Vector3(s * 0.69, 1.14, -1.8), "plain_dark", VmCiv.TRIM)
		VmCiv._lamp(k, m, Vector3(0.1, 0.04, 0.12), Vector3(s * 0.8, 1.065, -1.88), VmCiv.AMBER)
		# (the left door's hinges are the mirror image of the right's)
		for y: float in [0.75, 1.06]:
			VehicleDoors.hinge(k, m, Vector3(s * hw, y, -0.78), Vector3(s, 0, 0), Vector3.UP, 0.014, "plain_dark", VmCiv.TRIM, s < 0.0)
		# (each shut line as (z, its foot): the front one stops on the arch)
		for e: Vector2 in [Vector2(-0.82, 0.7), Vector2(0.3, 0.58)]:
			VehicleBody.seam(k, m, [Vector3(s * (hw + 0.006), 1.18, e.x), Vector3(s * (hw + 0.006), e.y, e.x)])
		VehicleBody.seam(k, m, [Vector3(s * (hw + 0.006), 1.175, -0.81), Vector3(s * (hw + 0.006), 1.175, 0.29)])
		VehicleDoors.pull(k, m, Vector3(s * (hw + 0.004), 1.08, 0.18), Vector3(s, 0, 0), Vector3.BACK, 0.12, 0.006, "plain_dark", VmCiv.TRIM)
		VmCiv._mirror(k, m, s, Vector3(s * 0.85, 1.12, -0.72), 0.12, Vector3(0.05, 0.16, 0.14), "plain_dark", VmCiv.TRIM)
		VmCiv._rod(k, m, Vector3(s * 0.8, 0.5, -0.75), Vector3(s * 0.8, 0.5, 0.65), 0.04, "plain_dark", VmCiv.TRIM, 8)
		# square tail lights on the rear corners
		VmCiv._lamp(k, m, Vector3(0.12, 0.26, 0.04), Vector3(s * 0.74, 0.98, 1.99), VmCiv.TAIL)
		VmCiv._lamp(k, m, Vector3(0.12, 0.06, 0.04), Vector3(s * 0.74, 0.82, 1.99), VmCiv.AMBER)
	# the face: seven slots between round headlights, bumper with tow hooks.
	# The slots are the gaps between eight body-coloured bars of a grille set
	# 3 cm proud of the leaning panel, inside the headlights' bezels; it fills
	# the opening below the bonnet's nose, which covers the panel above 0.9 m.
	var slope := 0.06 / 0.48
	var gp := VehicleModels._v2([-0.68, 0.62, 0.68, 0.62, 0.7, 0.68, 0.7, 1.08, -0.7, 1.08, -0.7, 0.68])
	k._add(m, VehicleModels.solid([VmCiv._zring(gp, -1.92, slope, 0.62), VmCiv._zring(gp, -1.97, slope, 0.62)], "civ_mb_grille"), fin, col, Vector3.ZERO)
	var lean := Vector3(-slope, PI, 0)
	VehicleFittings.grille(k, m, Vector3(0, 0.78, -1.97 + 0.16 * slope) + Basis.from_euler(lean).z * 0.03, Vector2(0.7, 0.24), lean, fin, col, 8, true)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.5, 0.88, -1.975 + 0.26 * slope), Vector3(0.25, 0.25, 0.04), -1.0, [0.1], Rect2(), "", Vector3.ZERO, "round", Vector3(slope, 0, 0), "plain_dark", VmCiv.TRIM)
		VmCiv._lamp(k, m, Vector3(0.1, 0.05, 0.03), Vector3(s * 0.5, 0.69, -1.97), VmCiv.AMBER)
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.5, 0.56, -2.07), -1.0, Vector3(0.06, 0.08, 0.1), 0.03, "paint", Color(0.45, 0.08, 0.06))
	VehicleMounts.bumper(k, m, Vector3(1.86, 0.18, 0.16), Vector3(0, 0.6, -1.99), "plain_dark", bar)
	VmCiv._plate(k, m, Vector3(0, 0.6, -2.075), false)
	# windscreen: an upright frame folding on the cowl, wipers
	var wlo := Vector3(0, 1.17, -0.8)
	var whi := Vector3(0, 1.72, -0.53)
	for s: float in [-1.0, 1.0]:
		VmCiv._strut(k, m, wlo + Vector3(s * 0.73, 0, 0), whi + Vector3(s * 0.73, 0, 0), 0.07, 0.06, fin, col)
		k._box(m, Vector3(0.05, 0.06, 0.08), wlo + Vector3(s * 0.66, 0.0, 0.06), "plain_dark", VmCiv.TRIM)
	VmCiv._strut(k, m, wlo + Vector3(-0.76, 0.02, 0), wlo + Vector3(0.76, 0.02, 0), 0.07, 0.06, fin, col)
	VmCiv._strut(k, m, whi + Vector3(-0.76, 0, 0), whi + Vector3(0.76, 0, 0), 0.08, 0.06, fin, col)
	var wc := [wlo + Vector3(-0.7, 0.03, 0), wlo + Vector3(0.7, 0.03, 0), whi + Vector3(0.7, -0.03, 0), whi + Vector3(-0.7, -0.03, 0)]
	VmCiv._pane(k, m, "civ_mb_ws", wc, Vector3(0, 1.4, 0.0), 0.0, 1.0, 0.0, 1.0, -0.01, 0.012, "glass")
	for x: float in [-0.36, 0.2]:
		VehicleFittings.parked_wiper(k, m, Vector3(x, 1.24, -0.84), 0.45, Vector3(-0.6, 0, 0.1))
	VehicleFittings.antenna(k, m, Vector3(0.8, 1.06, -1.0), 0.0, Vector3(0, 0.89, 0.15), 0.006, "gunmetal_w", null, "whip")
	# inside: dash, the wheel (left-hand drive), two buckets and a bench
	VehicleCab.dashboard(k, m, Vector3(1.5, 0.16, 0.24), Vector3(0, 1.2, -0.62), "plain_dark", VmCiv.TRIM)
	VehicleCab.steering_wheel(k, m, Vector3(-0.38, 1.33, -0.42), 0.19, Vector3(1.1, 0, 0), "plain_dark", VmCiv.TRIM)
	VmCiv._rod(k, m, Vector3(-0.38, 1.33, -0.42), Vector3(-0.38, 1.22, -0.6), 0.025, "plain_dark", VmCiv.TRIM, 6)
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
		VmCiv._bent(k, m, [Vector3(-0.72, 1.3, 0.405), Vector3(-0.72, bt - 0.12, 0.385), Vector3(-0.6, bt, 0.38), Vector3(0.6, bt, 0.38), Vector3(0.72, bt - 0.12, 0.385), Vector3(0.72, 1.3, 0.405)], pad, "coated", bar.lightened(0.02), 8)
		for s: float in [-1.0, 1.0]:
			VmCiv._rod(k, m, Vector3(s * 0.72, bt, 0.24), Vector3(s * 0.72, bt, -0.38), pad, "coated", bar.lightened(0.02), 8)
			VmCiv._rod(k, m, Vector3(s * 0.72, bt, 0.52), Vector3(s * 0.72, bt, 1.0), pad, "coated", bar.lightened(0.02), 8)
	# rear: spare wheel on the tailgate, bumper, plate; the fuel filler on the
	# left quarter, its cap seated on the tub's side
	VmCiv._spare(k, m, Vector3(0, 1.08, 2.11), wr, 0.27, Vector3(PI / 2, 0, 0), "gunmetal_w", Color(0.25, 0.25, 0.24))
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
	VmCiv._plate(k, m, Vector3(-0.55, 0.85, 1.985), true)
	k._box(m, Vector3(0.04, 0.06, 0.1), Vector3(0.0, 0.48, 2.08), "gunmetal_w")
	VehicleFittings.filler(k, m, Vector3(-hw - 0.005, 0.9, 1.6), 0.06, Vector3.LEFT, "plain_dark", VmCiv.TRIM)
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
	var lo := VmCiv._ring([-0.83, -0.52, 0.83, -0.52, 0.83, 1.97, -0.83, 1.97], 1.12)
	var hi := VmCiv._ring([-0.78, -0.5, 0.78, -0.5, 0.78, 1.9, -0.78, 1.9], 1.82)
	# Two owners in three keep the factory hardtop: a GRP shell in the body's
	# colour (white on some, as the dealers sold it), its top pressed with a
	# crown and a drip rail along each side over the door glass. Only a soft
	# top is black, and its bows show through it. (A black slab of a roof on
	# a white car read as a plastic lid; a wreck keeps the hood it had.)
	var ph := absi(hash([paint, 59])) if paint is Color else 0
	if paint is Color and not k.wreck and rng_seed != 0 and ph % 3 != 0:
		var shell: Color = paint if (ph >> 3) % 3 != 0 else Color(0.76, 0.75, 0.71)
		VmCiv._yloft(k, m, "civ_mb_hard", [[-0.83, -0.52, 0.83, -0.52, 0.83, 1.97, -0.83, 1.97], [-0.78, -0.5, 0.78, -0.5, 0.78, 1.9, -0.78, 1.9]], [1.12, 1.82], 0.05, fin, shell, Vector3.ZERO, 0.4)
		var cabin := Vector3(0, 1.4, 0.7)
		# (the shell's glass is fixed: one rear pane, two along each side)
		VmCiv._pane(k, m, "civ_mb_hardr", VmCiv._face(lo, hi, 2), cabin, 0.1, 0.9, 0.3, 0.86, 0.0, 0.01, "glass")
		VmCiv._pane(k, m, "civ_mb_hardsr", VmCiv._face(lo, hi, 1), cabin, 0.05, 0.4, 0.24, 0.86, 0.0, 0.01, "glass")
		VmCiv._pane(k, m, "civ_mb_hardsr2", VmCiv._face(lo, hi, 1), cabin, 0.46, 0.92, 0.24, 0.86, 0.0, 0.01, "glass")
		VmCiv._pane(k, m, "civ_mb_hardsl", VmCiv._face(lo, hi, 3), cabin, 0.6, 0.95, 0.24, 0.86, 0.0, 0.01, "glass")
		VmCiv._pane(k, m, "civ_mb_hardsl2", VmCiv._face(lo, hi, 3), cabin, 0.08, 0.54, 0.24, 0.86, 0.0, 0.01, "glass")
		for s: float in [-1.0, 1.0]:
			# the drip rail: a lip rolled out of the shell's edge just under
			# the roof's turn, from the windscreen header to the back
			VmCiv._rolled(k, m, "civ_mb_drip", Vector3(s * 0.795, 1.765, 0.7), Vector3(0.025, 0.018, 2.44), fin, shell.darkened(0.08))
			# the door frames the shell's front edge closes on
			k._box(m, Vector3(0.02, 0.62, 0.03), Vector3(s * 0.815, 1.47, 0.3), "plain_dark", VmCiv.TRIM, Vector3(0, 0, -s * 0.07), false)
		# (the shell's joint to the tub, a dark line round its foot)
		VmCiv._gap(k, m, [Vector3(-0.835, 1.125, -0.5), Vector3(-0.835, 1.125, 1.975), Vector3(0.835, 1.125, 1.975), Vector3(0.835, 1.125, -0.5)], 0.005)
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
	VmCiv._yloft(k, m, "civ_mb_top", [[-0.83, -0.52, 0.83, -0.52, 0.83, 1.97, -0.83, 1.97], [-0.78, -0.5, 0.78, -0.5, 0.78, 1.9, -0.78, 1.9]], [1.12, 1.82], 0.05, hood, top)
	var inside := Vector3(0, 1.4, 0.7)
	VmCiv._pane(k, m, "civ_mb_topr", VmCiv._face(lo, hi, 2), inside, 0.12, 0.88, 0.28, 0.85, 0.0, 0.01, "glass")
	VmCiv._pane(k, m, "civ_mb_topsr", VmCiv._face(lo, hi, 1), inside, 0.05, 0.4, 0.22, 0.85, 0.0, 0.01, "glass")
	VmCiv._pane(k, m, "civ_mb_topsr2", VmCiv._face(lo, hi, 1), inside, 0.48, 0.92, 0.22, 0.85, 0.0, 0.01, "glass")
	VmCiv._pane(k, m, "civ_mb_topsl", VmCiv._face(lo, hi, 3), inside, 0.6, 0.95, 0.22, 0.85, 0.0, 0.01, "glass")
	VmCiv._pane(k, m, "civ_mb_topsl2", VmCiv._face(lo, hi, 3), inside, 0.08, 0.52, 0.22, 0.85, 0.0, 0.01, "glass")
	# the door frames the curtains zip into, the bows under the roof
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.02, 0.62, 0.03), Vector3(s * 0.815, 1.47, 0.3), "plain_dark", VmCiv.TRIM, Vector3(0, 0, -s * 0.07), false)
	for z: float in [0.35, 1.15]:
		k._box(m, Vector3(1.5, 0.025, 0.06), Vector3(0, 1.826, z), hood, Color(0.11, 0.11, 0.1) if rng_seed == 0 else top.darkened(0.15), Vector3.ZERO, false)


## The technical's pintle on a bar across the sport bar, with the gun.
static func _mb_gun(k: VehicleModels, team: int, at: bool) -> void:
	var m := k.root
	VmCiv._rod(k, m, Vector3(-0.72, 1.76, 1.15), Vector3(0.72, 1.76, 1.15), 0.035, "gunmetal_w", null, 8)
	# ammunition stowed in the back corners, clear of the gunner's feet
	for s: float in [-1.0, 1.0]:
		VehicleFittings.ammo_can(k, m, Vector3(s * 0.58, 0.715, 1.84), VmCiv.OD, Vector3(0, PI / 2, 0), Vector3(0.14, 0.19, 0.3))
	k.turret = k._pivot(m, Vector3(0, 1.94, 1.15))
	var t := k.turret
	# the post clamped to the bar; the recoilless rifle's cradle is the
	# broader one, its cheeks reaching up to the gun's saddle
	VehicleMounts.pedestal(k, m, Vector3(0, 1.76, 1.15), Vector3(0, 1.94, 1.15), t, "gunmetal_w", null, 0.0, Vector2(0.045, 0.05), 0, Vector3(0.063, 0.12, 0.12) if at else Vector3(0.04, 0.1, 0.08), 0.035)
	if at:
		var tip := VmCiv._spg9(k, t, 0.27)
		k.gun_tip = k._tip(t, tip)
		k.mg_tip = k.gun_tip
	else:
		var tip := VmCiv._lmg(k, t, 0.17)
		k.mg_tip = k._tip(t, tip)
		# the gunner on the tub floor behind the bench, the gun at his chest
		k.gunner_floor = {"on": m, "y": 0.62, "area": Rect2(Vector2(-0.5, 1.3), Vector2(1.0, 0.55))}
	VmCiv._team_side(k, team, 0.85, 0.82, -0.3)
