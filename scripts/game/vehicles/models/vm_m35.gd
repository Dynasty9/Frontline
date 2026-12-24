class_name VmM35
extends RefCounted
## The M35A2 cargo truck, the "truck" and "m35" keys: the supply convoy's
## lorry (VmCore's core roster).
## Conventions and shared parts as in VmCore, which picks the builder by key.


## A generic 6x6 cargo truck, an M35A2 "deuce and a half" (full scale): the
## narrow bonnet between flat-topped wings with the headlights on them and the
## brush guard across its nose, the boxy cab with its flat two-pane
## windscreen, the spare wheel behind it, the cargo bed on the tandem axles
## under its canvas tilt and bows. (The convoy is the HEMTT or the Zamak; this
## stands in only if those can't be built.)
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var col := Color(0.32, 0.35, 0.25) if team != 1 else Color(0.45, 0.39, 0.29)
	var wr := 0.5
	var axles := [-2.15, 1.05, 2.4]
	# the chassis: the ladder frame's two channel rails and their cross
	# members (one slab here read as a grey beam under the bed from a
	# quarter), the axles and their diffs, the wheels. The deuce's pressed
	# steel wheels are painted with the truck, a shade darker for the road's
	# dirt on them (bare gunmetal read as alloy rims on a 1960s lorry); a
	# wreck's stay as they were.
	var rim := "gunmetal_w" if k.wreck else "paint"
	var rim_col: Variant = (null as Variant) if k.wreck else col.darkened(0.15)
	VehicleRunningGear.frame(k, m, Vector3(0, 0.84, 0.15), 0.43, 6.2, Vector2(0.1, 0.24), [-2.85, -0.9, 0.35, 1.72, 3.15])
	for z: float in axles:
		VehicleRunningGear.axle(k, m, Vector3(0, wr, z), 1.7, 0.07)
		for s: float in [-1.0, 1.0]:
			k._wheel(m, Vector3(s * 0.95, wr, z), wr, 0.38, rim, rim_col)
	# the bonnet with the radiator grille in its nose, the flat wings over the
	# front wheels with the headlights on them, the brush guard, the bumper
	# and its tow hooks (the grilles lean with the bonnet's faces)
	k._add(m, VehicleModels.loft("core_trk_hood", [-0.56, -3.22, 0.56, -3.22, 0.56, -1.85, -0.56, -1.85], [-0.5, -3.16, 0.5, -3.16, 0.52, -1.85, -0.52, -1.85], 0.95, 1.66, 0.025), "paint", col, Vector3.ZERO)
	VehicleFittings.grille(k, m, Vector3(0, 1.35, -3.215), Vector2(0.4, 0.6), Vector3(-0.084, PI, 0), "paint", col, 4, true)
	# The deuce's bonnet opens in two halves, each folding up from its side on
	# the piano hinge down the top's centre: the hinge's knuckle and the two
	# halves' shut lines either side of it break the bonnet's long flat top,
	# the face the battle camera sees most of on the truck's nose.
	VmCore._tube(k, m, Vector3(0, 1.665, -3.14), Vector3(0, 1.665, -1.87), 0.011, "paint", col.darkened(0.12), 6, false)
	for s: float in [-1.0, 1.0]:
		VehicleBody.seam(k, m, [Vector3(s * 0.025, 1.662, -3.14), Vector3(s * 0.025, 1.662, -1.87)])
	for s: float in [-1.0, 1.0]:
		VehicleBody.fender(k, m, Vector3(s * 0.86, 1.24, -2.42), Vector3(0.6, 0.04, 1.6), s, "paint", col)
		VmCore._bx(k, m, Vector3(0.04, 0.3, 1.6), Vector3(s * 0.58, 1.1, -2.42), "paint", col)
		VehicleBody.fender(k, m, Vector3(s * 0.86, 1.12, -3.3), Vector3(0.58, 0.04, 0.4), s, "paint", col, Vector3(-0.6, 0, 0))
		VmCore._lamp(k, m, Vector3(s * 0.86, 1.38, -3.05), 0.08)
		VmCore._shackle(k, m, Vector3(s * 0.6, 0.86, -3.45))
		# the louvres down the bonnet's sides
		VehicleFittings.grille(k, m, Vector3(s * 0.555, 1.425, -2.5), Vector2(0.4, 0.28), Vector3(-0.07, s * PI / 2, 0), "paint", col, 4)
	# the brush guard: its hoop and three uprights standing on the bumper
	var guard := [[Vector3(-0.62, 0.95, -3.4), Vector3(-0.62, 1.62, -3.36), Vector3(0.62, 1.62, -3.36), Vector3(0.62, 0.95, -3.4)]]
	for x: float in [-0.3, 0.0, 0.3]:
		guard.append([Vector3(x, 0.95, -3.39), Vector3(x, 1.62, -3.36), 0.02])
	VehicleFrames.bull_bar(k, m, guard, 0.025, "gunmetal_w", null, 0, 6)
	VehicleMounts.bumper(k, m, Vector3(2.3, 0.22, 0.2), Vector3(0, 0.84, -3.38), "paint", col.darkened(0.25))
	# the cab: its lower walls up to the waist, then the hard-top glasshouse
	# (VehicleCab.upper): the flat windscreen in two panes, the door windows
	# and the rear quarter lights, the rolled roof, and the seats, dash and
	# wheel seen through the glass, as the battle camera sees into a truck's
	# cab; a painted box behind dark panes read as a crate. Then the doors'
	# seams and handles, mirrors on their arms.
	var lo := [-1.08, -1.88, 1.08, -1.88, 1.08, -0.62, -1.08, -0.62]
	var waist := [-1.06, -1.85, 1.06, -1.85, 1.06, -0.64, -1.06, -0.64]
	k._add(m, VehicleModels.solid([VehicleModels.ring_y(VehicleModels._v2(lo), 1.1), VehicleModels.ring_y(VehicleModels._v2(waist), 1.85)], "core_trk_open_cab"), "paint", col, Vector3.ZERO)
	VehicleCab.upper(k, Vector2(1.06, 1.04), Vector2(1.85, 2.55), Vector2(-1.85, -1.82), -0.67, "paint", col)
	for s: float in [-1.0, 1.0]:
		# (lying on the wall as it leans in toward the waist)
		VehicleBody.seam(k, m, [Vector3(s * 1.065, 1.83, -0.7), Vector3(s * 1.082, 1.15, -0.7)])
		VehicleDoors.pull(k, m, Vector3(s * 1.068, 1.72, -0.95), Vector3(s, 0, 0), Vector3.BACK, 0.14, 0.008, "gunmetal_w")
		VehicleFittings.mirror(k, m, Vector3(s * 1.34, 2.08, -1.82), Vector2(0.20, 0.38), -s * 0.3, [Vector3(s * 1.06, 2.2, -1.8)])
		VehicleFrames.step(k, m, Vector3(s * 0.98, 0.72, -1.25), Vector2(0.3, 0.22), Vector3.ZERO, "gunmetal_w", null)
		# (hung from the cab's floor on two flat straps at its inboard end: a
		# tread on its own floated under the door)
		for z: float in [-1.33, -1.17]:
			VmCore._bar(k, m, Vector3(s * 0.86, 0.71, z), Vector3(s * 0.86, 1.12, z), 0.04, 0.012, "gunmetal_w", null, false)
		k._team_mark(m, team, Vector3(s * 1.09, 1.55, -1.35), Vector3(0.02, 0.24, 0.5))
	# behind the cab: the spare wheel standing up, the fuel tank, a tool box
	# bolted through its hub to a carrier on the cab's back (its face against
	# the cab plain, as nobody sees it)
	VehicleWheels.spare(k, m, Vector3(0.45, 1.75, -0.45), 0.48, 0.3, Vector3(PI / 2, 0, 0), rim, rim_col, "offroad", Vector3(0.45, 1.75, -0.638))
	VehicleWheels.carrier(k, m, Vector3(0.45, 1.75, -0.45), 0.48, 0.3, Vector3(PI / 2, 0, 0), "hub", Vector3(0.45, 1.75, -0.638))
	VehicleRunningGear.fuel_tank(k, m, Vector3(-1.0, 0.92, 0.1), Vector3(0.44, 0.44, 0.9), -1.0, "paint", col.darkened(0.1))
	VehicleEquipment.storage(k, m, Vector3(1.0, 0.95, 0.1), Vector3(0.36, 0.34, 0.6), "paint", col.darkened(0.1))
	# the M35A2's exhaust: out from under the cab and straight up the right
	# back corner of the cab, open above the roof line, the stack that marks
	# the deuce-and-a-half's silhouette (a run, so no smoke point moves)
	VehicleFittings.exhaust_run(k, m, [Vector3(0.5, 0.86, -0.95), Vector3(1.14, 0.9, -0.56), Vector3(1.14, 2.72, -0.56)], 0.045)
	# the cargo bed: the floor, the dropsides and the tailgate, the canvas
	# tilt on its bows, the rope lashing, tail lights, mudflaps and the
	# pintle. The M35's cargo body is all steel, its floor plate welded in
	# sections and painted with the rest, scuffed darker by boots and loads
	# (only the troop seats are wooden slats); in planks of dark wood under
	# the tilt it read as a tiled floor. Under the tilt it is in the cover's
	# shade, the sky's light shut out as well as the sun's, which the renderer
	# doesn't know: lit like an open deck it read bright past the rolled
	# flap, so it's taken down as the tilt's liner is, toward the brown of the
	# dirt boots carry in (darkened alone, the paint went the slate of the sky
	# it reflects). (A wreck's floor stays as it was.) Even so a paint finish
	# keeps a sheen of the open sky the renderer can't shut out under the
	# cover (about a third of the light on it, whatever its colour), and with
	# a side curtain rolled up the floor read a pale flat grey, brighter than
	# the sunlit body. So it takes the dead-matt finish of the cloth over it,
	# the one that holds least of the sky: worn paint gone dark with trodden
	# dirt, in the shade the tilt casts.
	VehicleCargo.flatbed(k, m, -0.35, 3.05, 2.3, 1.37, "paint", col, 0.48, 0, 0.0, 0.0, 0.14, "wood_dark" if k.wreck else "canvas", (null as Variant) if k.wreck else col.darkened(0.55).lerp(Color(0.16, 0.14, 0.09), 0.35), Vector3.ZERO, 0.06)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.mudflap(k, m, Vector3(s * 0.95, 0.5, 3.15), Vector2(0.36, 0.4))
		VmCore._taillight(k, m, Vector3(s * 0.9, 1.1, 3.08))
	var tarp := VehicleCargo.tilt_colour(k, m, col.lightened(0.08))
	# The tilt's section: straight walls 0.9 m high, then a half-ellipse roof
	# 1.16 m to each side and 0.49 m high; the cloth hangs between the bows.
	var section := [Vector2(-1.16, 1.8)]
	for i in 7:
		var a := PI * (1.0 - i / 6.0)
		section.append(Vector2(1.16 * cos(a), 2.7 + 0.487 * sin(a)))
	section.append(Vector2(1.16, 1.8))
	# (the back flap laced shut across the tail, inside the last bow, or on
	# some trucks rolled up to the roof and tied there over the dark inside)
	# (its bows show only as the ridges the cover sags from, as on the real
	# truck: no plates standing proud of the walls)
	var flap := VehicleCargo.kit(k, m, Vector3(0, 2.7, 3.03), 18)
	var open := flap != null and not k.wreck and flap.randf() < 0.3
	VehicleCloth.canopy(k, m, section, [-0.33, -0.28, 0.82, 1.92, 3.03], tarp, not open)
	if k.wreck:
		# (a wreck's tilt keeps its old fitted panels, and so its bow plates)
		for i in 4:
			VmCore._bx(k, m, Vector3(2.36, 0.9, 0.05), Vector3(0, 2.25, -0.28 + i * 1.1), "canvas_white", tarp.darkened(0.15))
	for x: float in [-0.7, 0.0, 0.7]:
		if not open:
			VmCore._bx(k, m, Vector3(0.025, 1.0, 0.02), Vector3(x, 2.25, 3.04), "canvas_white", tarp.darkened(0.25), Vector3.ZERO, false)
	if open:
		# (under the rolled flap the tilt's own dim inside shows, and the bed
		# under it: no board across the opening)
		VehicleCloth.roll(k, m, Vector3(0, 2.86, 3.1), 0.1, 2.2, Vector3(0, 0, PI / 2), tarp.darkened(0.06), "canvas_white")
	VehicleMounts.hitch(k, m, Vector3(0, 0.84, 3.15), Vector3(0.18, 0.16, 0.2))
	VmCore._antenna(k, m, Vector3(-1.0, 2.55, -0.8), 1.8)
