class_name VmQuadbike
extends RefCounted
## Quadbike: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## Quadbike: a Yamaha Grizzly 450 ATV - balloon tyres, the moulded front and
## rear fender bodies with tubular racks on top, a saddle, handlebars with
## the headlight pod, floorboards, a brush guard and the exhaust out back.
static func build(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	var pal := [Color(0.24, 0.32, 0.2), Color(0.45, 0.12, 0.1), Color(0.15, 0.22, 0.36), Color(0.5, 0.45, 0.33), Color(0.13, 0.13, 0.13)]
	var col: Color = pal[absi(hash(rng_seed * 31 + 5)) % pal.size()]
	var dark := Color(0.12, 0.12, 0.12)
	var zf := -0.6
	var zr := 0.62
	# frame, engine, swingarm
	for s: float in [-1.0, 1.0]:
		VmCiv._bent(k, m, [Vector3(s * 0.15, 0.32, -0.85), Vector3(s * 0.15, 0.28, -0.3), Vector3(s * 0.15, 0.28, 0.6), Vector3(s * 0.15, 0.45, 0.85)], 0.025, "gunmetal_w", null, 6)
		# double wishbones, the knuckle between them and a red coil-over to
		# each front wheel
		VehicleRunningGear.wishbone(k, m, Vector3(s * 0.15, 0.3, zf - 0.08), Vector3(s * 0.38, 0.27, zf), Vector3(s * 0.15, 0.42, zf + 0.06), Vector3(s * 0.36, 0.36, zf),
			Vector2(0.06, 0.036), Vector2(0.06, 0.036), Vector3(s * 0.15, 0.62, zf + 0.12), Vector3(s * 0.33, 0.32, zf + 0.02), 0.025, true, "gunmetal_w", null, Color(0.55, 0.12, 0.08))
		VmCiv._rod(k, m, Vector3(s * 0.15, 0.32, 0.05), Vector3(s * 0.2, 0.3, zr), 0.03, "gunmetal_w", null, 6)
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
		VmCiv._xbody(k, m, "civ_quad_front", [-0.98, 0.56, -0.24, 0.56, -0.2, 0.7, -0.34, 0.84, -0.9, 0.85, -1.0, 0.72], -0.57, 0.57, 0.04, [[zf, 0.29, 0.35]], body, col, 7, [0.22, 0.08, 0.0, 0.0], VmCiv.ROLL)
		VmCiv._xbody(k, m, "civ_quad_rear", [0.24, 0.56, 0.98, 0.56, 1.0, 0.7, 0.92, 0.84, 0.3, 0.85, 0.2, 0.7], -0.58, 0.58, 0.04, [[zr, 0.3, 0.36]], body, col, 7, [0.0, 0.0, 0.2, 0.07], VmCiv.ROLL)
	else:
		# The flat-topped middle of each body carries its rack; outboard of
		# it the fenders are moulded wings that rise over each wheel in a
		# crowned hump and fall away fore and aft, as an ATV's do (one slab
		# with the arch cut out of it read as a box on truck wheels).
		VmCiv._xbody(k, m, "civ_quad_front_mid", [-0.98, 0.56, -0.24, 0.56, -0.2, 0.7, -0.34, 0.84, -0.9, 0.85, -1.0, 0.72], -0.33, 0.33, 0.04, [], body, col, 7, [0.22, 0.04, 0.0, 0.0], VmCiv.ROLL)
		VmCiv._xbody(k, m, "civ_quad_rear_mid", [0.24, 0.56, 0.98, 0.56, 1.0, 0.7, 0.92, 0.84, 0.3, 0.85, 0.2, 0.7], -0.33, 0.33, 0.04, [], body, col, 7, [0.0, 0.0, 0.2, 0.04], VmCiv.ROLL)
		for s: float in [-1.0, 1.0]:
			var x0 := 0.3 if s > 0.0 else -0.58
			# (each wing's edges roll over 6 cm into its sides, as a moulded
			# fender's do, where a 3.5 cm turn left a slab with a cut chamfer)
			VmCiv._xbody(k, m, "civ_quad_ffw%d" % int(s), [-1.0, 0.56, -0.2, 0.56, -0.2, 0.66, -0.29, 0.78, -0.43, 0.855, -0.6, 0.88, -0.77, 0.86, -0.91, 0.79, -1.0, 0.67],
				x0, x0 + 0.28, 0.06, [[zf, 0.29, 0.35]], body, col, 7, [], VmCiv.ROLL)
			VmCiv._xbody(k, m, "civ_quad_rfw%d" % int(s), [0.2, 0.56, 1.0, 0.56, 1.0, 0.67, 0.92, 0.79, 0.79, 0.865, 0.62, 0.895, 0.45, 0.87, 0.31, 0.8, 0.22, 0.68],
				x0, x0 + 0.28, 0.06, [[zr, 0.3, 0.36]], body, col, 7, [], VmCiv.ROLL)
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
		VmCiv._yloft(k, m, "civ_quad_saddle", [[-0.11, -0.07, 0.11, -0.07, 0.19, 0.17, 0.19, 0.62, -0.19, 0.62, -0.19, 0.17],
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
			VmCiv._rod(k, m, Vector3(x, y, z0), Vector3(x, y, z1), 0.016, tube, dark, 6)
		for i in 5:
			var z := lerpf(z0, z1, i / 4.0)
			VmCiv._rod(k, m, Vector3(-0.44, y, z), Vector3(0.44, y, z), 0.014, tube, dark, 6)
		for x: float in [-0.3, 0.3]:
			for z: Variant in [z0 + 0.05, z1 - 0.05]:
				VmCiv._rod(k, m, Vector3(x, 0.84, z), Vector3(x, y, z), 0.014, tube, dark, 6)
	# handlebars and the pod with its headlight, grips, levers
	VmCiv._rod(k, m, Vector3(0, 0.7, -0.32), Vector3(0, 1.0, -0.4), 0.025, "gunmetal_w", null, 6)
	VmCiv._bent(k, m, [Vector3(-0.42, 1.06, -0.32), Vector3(-0.2, 1.02, -0.4), Vector3(0.2, 1.02, -0.4), Vector3(0.42, 1.06, -0.32)], 0.014, "gunmetal_w", null, 6)
	for s: float in [-1.0, 1.0]:
		VmCiv._rod(k, m, Vector3(s * 0.33, 1.05, -0.34), Vector3(s * 0.44, 1.065, -0.31), 0.022, "rubber", null, 8)
		k._box(m, Vector3(0.1, 0.02, 0.02), Vector3(s * 0.28, 1.06, -0.38), "gunmetal_w", null, Vector3(0, s * 0.3, 0), false)
		VmCiv._lamp(k, m, Vector3(0.12, 0.06, 0.03), Vector3(s * 0.2, 0.74, -0.995), VmCiv.LENS)
		VmCiv._lamp(k, m, Vector3(0.05, 0.04, 0.03), Vector3(s * 0.2, 0.74, -1.005), VmCiv.HEAD)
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
	VmCiv._lamp(k, m, Vector3(0.14, 0.06, 0.03), Vector3(0, 0.72, 1.0), VmCiv.TAIL)
	VehicleFittings.exhaust_run(k, m, [Vector3(0.14, 0.5, 0.1), Vector3(0.25, 0.56, 0.65), Vector3(0.25, 0.56, 0.94)], 0.025, Vector3(0.25, 0.56, 0.8), Vector3(0.11, 0.11, 0.3), Vector2(0.06, 0.025), 0.0, "steel")
	VehicleMounts.hitch(k, m, Vector3(0, 0.36, 0.92), Vector3(0.06, 0.06, 0.16))
	VmCiv._plate(k, m, Vector3(-0.22, 0.66, 1.005), true, 0.2)
