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
##
## `coat`: another colour than the side's own; `tilt` false: the canvas and its
## bows left at base, sandbags along the bed instead (VmMogadishu).
static func build(k: VehicleModels, team: int, coat: Variant = null, tilt := true) -> void:
	var m := k.root
	var col := Color(0.32, 0.35, 0.25) if team != 1 else Color(0.45, 0.39, 0.29)
	if coat is Color:
		col = coat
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
	# The nose, the flat wings with their caged headlights, the brush guard and
	# bumper and the hard-top cab with its seats and wheel are modelled whole
	# (VehiclePhotoBody); the mirrors stand out from its doors on their arms.
	VehiclePhotoBody.add(k, "supply_truck", col)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.mirror(k, m, Vector3(s * 1.34, 2.08, -1.82), Vector2(0.20, 0.38), -s * 0.3, [Vector3(s * 1.06, 2.2, -1.8)])
		k._team_mark(m, team, Vector3(s * 1.1, 1.55, -1.35), Vector3(0.02, 0.24, 0.5))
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
	VehicleMounts.hitch(k, m, Vector3(0, 0.84, 3.15), Vector3(0.18, 0.16, 0.2))
	VmCore._antenna(k, m, Vector3(-1.0, 2.55, -0.8), 1.8)
	if not tilt:
		_sandbagged(k, m)
		return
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


## Two rows of sandbags down each side of the bed and across behind the cab,
## for the men sitting on its floor.
static func _sandbagged(k: VehicleModels, m: Node3D) -> void:
	for row: int in 2:
		for i: int in 5 - row:
			for s: float in [-1.0, 1.0]:
				k._bag(m, Vector3(0.3, 0.19, 0.62), Vector3(s * 0.98, 1.5 + row * 0.17, 0.05 + i * 0.63 + row * 0.3), "canvas", SANDBAG.darkened(0.05 * ((i + row) % 3)), Vector3(0, 0.08 * ((i % 3) - 1), 0))
		for i: int in 3:
			k._bag(m, Vector3(0.6, 0.19, 0.3), Vector3((i - 1) * 0.62, 1.5 + row * 0.17, -0.14), "canvas", SANDBAG, Vector3(0, 0.06 * (i - 1), 0))


const SANDBAG := Color(0.5, 0.45, 0.34)
