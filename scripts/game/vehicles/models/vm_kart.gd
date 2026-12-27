class_name VmKart
extends RefCounted
## Kart: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## Kart: a racing go-kart - a bare tube frame on four small slicks, the nose
## fairing, a front panel with its number in front of the wheel, side pods,
## a moulded seat, the two-stroke beside it and a rear bumper.
static func build(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	var liv := [[Color(0.7, 0.14, 0.1), Color(0.85, 0.84, 0.8)], [Color(0.14, 0.3, 0.6), Color(0.85, 0.7, 0.15)],
		[Color(0.85, 0.6, 0.12), Color(0.12, 0.12, 0.13)], [Color(0.16, 0.48, 0.26), Color(0.85, 0.84, 0.8)],
		[Color(0.84, 0.83, 0.79), Color(0.7, 0.14, 0.1)], [Color(0.85, 0.4, 0.1), Color(0.14, 0.3, 0.6)]]
	var lv: Array = liv[absi(hash(rng_seed * 17 + 9)) % liv.size()]
	var col: Color = lv[0]
	var acc: Color = lv[1]
	var tube := Color(0.55, 0.56, 0.57)
	var zf := -0.52
	var zr := 0.5
	# the frame: two main rails, cross members, the front stubs
	for s: float in [-1.0, 1.0]:
		VmCiv._bent(k, m, [Vector3(s * 0.15, 0.09, -0.72), Vector3(s * 0.24, 0.07, -0.35), Vector3(s * 0.26, 0.07, 0.35), Vector3(s * 0.2, 0.09, 0.62)], 0.016, "steel", tube, 6)
		VmCiv._rod(k, m, Vector3(s * 0.15, 0.09, zf), Vector3(s * 0.48, 0.12, zf), 0.014, "steel", tube, 6)
		VmCiv._rod(k, m, Vector3(s * 0.26, 0.07, -0.2), Vector3(s * 0.55, 0.08, -0.2), 0.012, "steel", tube, 6)
		VmCiv._rod(k, m, Vector3(s * 0.26, 0.07, 0.25), Vector3(s * 0.62, 0.08, 0.25), 0.012, "steel", tube, 6)
		k._wheel(m, Vector3(s * 0.56, 0.13, zf), 0.13, 0.13, "steel", Color(0.7, 0.7, 0.7))
		k._wheel(m, Vector3(s * 0.6, 0.14, zr), 0.14, 0.2, "steel", Color(0.7, 0.7, 0.7))
	for z: float in [-0.6, -0.1, 0.35]:
		VmCiv._rod(k, m, Vector3(-0.24, 0.07, z), Vector3(0.24, 0.07, z), 0.014, "steel", tube, 6)
	k._box(m, Vector3(0.44, 0.012, 0.9), Vector3(0, 0.06, -0.25), "gunmetal_w")
	k._cyl(m, 0.022, 0.022, 1.3, Vector3(0, 0.14, zr), Vector3(0, 0, PI / 2), "steel", tube, 8)
	k._cyl(m, 0.09, 0.09, 0.012, Vector3(-0.32, 0.14, zr), Vector3(0, 0, PI / 2), "gunmetal_w", null, 14)
	k._cyl(m, 0.08, 0.08, 0.012, Vector3(0.2, 0.14, zr), Vector3(0, 0, PI / 2), "steel", Color(0.6, 0.6, 0.6), 14)
	# nose fairing, front panel, pods in the livery
	if k.wreck:
		k._add(m, VehicleModels.loft("civ_kart_nose", [-0.38, -0.92, 0.38, -0.92, 0.5, -0.66, -0.5, -0.66], [-0.28, -0.88, 0.28, -0.88, 0.42, -0.68, -0.42, -0.68], 0.05, 0.15, 0.02), "car_paint", col, Vector3.ZERO)
		k._add(m, VehicleModels.loft("civ_kart_nose_tip", [-0.28, -0.88, 0.28, -0.88, 0.42, -0.68, -0.42, -0.68], [-0.2, -0.82, 0.2, -0.82, 0.3, -0.72, -0.3, -0.72], 0.15, 0.18), "paint", acc, Vector3.ZERO)
	else:
		# The nose cone is blow-moulded like the pods: its top rolled over
		# into its walls and crowned, the livery's panel moulded into its
		# crown inside that roll (cut as a faceted wedge it read as a toy's
		# with dead-sharp edges, the panel overhanging it).
		# (Kart bodywork is rotomoulded polyethylene, its colour in the
		# plastic: a satin, faintly waxy finish. In a car's clear-coated
		# paint the white pods caught the sun as a hot round blob.)
		VmCiv._yloft(k, m, "civ_kart_nose_r", [[-0.38, -0.92, 0.38, -0.92, 0.5, -0.66, -0.5, -0.66], [-0.28, -0.88, 0.28, -0.88, 0.42, -0.68, -0.42, -0.68]], [0.05, 0.15], 0.04, "plastic", col, Vector3.ZERO, 0.4)
		VmCiv._yloft(k, m, "civ_kart_nose_tip_r", [[-0.24, -0.845, 0.24, -0.845, 0.375, -0.71, -0.375, -0.71], [-0.19, -0.82, 0.19, -0.82, 0.29, -0.725, -0.29, -0.725]], [0.145, 0.172], 0.012, "paint", acc, Vector3.ZERO, 0.3)
	k._add(m, VehicleModels.loft("civ_kart_panel", [-0.2, -0.47, 0.2, -0.47, 0.2, -0.43, -0.2, -0.43], [-0.16, -0.4, 0.16, -0.4, 0.16, -0.36, -0.16, -0.36], 0.1, 0.42), "car_paint" if k.wreck else "plastic", col, Vector3.ZERO)
	k._box(m, Vector3(0.24, 0.17, 0.012), Vector3(0, 0.3, -0.425), "paint", Color(0.88, 0.87, 0.83), Vector3(-0.22, 0, 0), false)
	# The driver's race number painted on the panel and the pods' plates (two
	# black blocks per plate read as holes cut in the white). A wreck keeps
	# its blocks.
	var number := str(2 + absi(hash(rng_seed * 5 + 1)) % 97)
	var ink := Color(0.08, 0.08, 0.08)
	if k.wreck:
		k._box(m, Vector3(0.06, 0.12, 0.014), Vector3(-0.04, 0.3, -0.43), "paint", ink, Vector3(-0.22, 0, 0), false)
		k._box(m, Vector3(0.06, 0.12, 0.014), Vector3(0.05, 0.3, -0.43), "paint", ink, Vector3(-0.22, 0, 0), false)
	else:
		var face := Basis.from_euler(Vector3(-0.22, 0, 0)).z * -1.0
		VehicleMarkings.face_text(k, m, number, 0.11, Vector3(0, 0.3, -0.425) + face * 0.006, Vector3.LEFT, face, ink, "tail", 0.2, 0.002)
	for s: float in [-1.0, 1.0]:
		var pb := [0.27, -0.34, 0.66, -0.26, 0.66, 0.3, 0.27, 0.3]
		var pt := [0.3, -0.28, 0.62, -0.22, 0.62, 0.26, 0.3, 0.26]
		if s < 0.0:
			pb = [-0.66, -0.26, -0.27, -0.34, -0.27, 0.3, -0.66, 0.3]
			pt = [-0.62, -0.22, -0.3, -0.28, -0.3, 0.26, -0.62, 0.26]
		if k.wreck:
			k._add(m, VehicleModels.loft("civ_kart_pod%d" % int(s), pb, pt, 0.06, 0.2, 0.02), "car_paint", col, Vector3.ZERO)
		else:
			# (a pod is a blow-moulded shell, its top rolled over into its
			# walls and crowned, not a box with a cut chamfer; its corners
			# are moulded round in plan too, the front one swept back where
			# it meets the wheel, so from above it reads as a moulding, not a
			# white slab with four dead-sharp corners)
			var rb := [0.3, -0.34, 0.6, -0.275, 0.66, -0.21, 0.66, 0.25, 0.61, 0.3, 0.31, 0.3, 0.27, 0.26, 0.27, -0.3]
			var rt := [0.31, -0.29, 0.57, -0.235, 0.62, -0.18, 0.62, 0.22, 0.585, 0.26, 0.315, 0.26, 0.29, 0.235, 0.29, -0.26]
			if s < 0.0:
				# (mirrored, and walked the other way round so it still winds
				# as the right pod does)
				var lb := []
				var lt := []
				for i in range(rb.size() - 2, -1, -2):
					lb.append_array([-float(rb[i]), rb[i + 1]])
					lt.append_array([-float(rt[i]), rt[i + 1]])
				rb = lb
				rt = lt
			VmCiv._yloft(k, m, "civ_kart_pod_r%d" % int(s), [rb, rt], [0.06, 0.2], 0.035, "plastic", col, Vector3.ZERO, 0.4)
		k._box(m, Vector3(0.012, 0.1, 0.22), Vector3(s * 0.645, 0.13, 0.05), "paint", Color(0.88, 0.87, 0.83), Vector3.ZERO, false)
		if k.wreck:
			k._box(m, Vector3(0.014, 0.07, 0.04), Vector3(s * 0.65, 0.13, 0.02), "paint", ink, Vector3.ZERO, false)
			k._box(m, Vector3(0.014, 0.07, 0.04), Vector3(s * 0.65, 0.13, 0.08), "paint", ink, Vector3.ZERO, false)
		else:
			VehicleMarkings.face_text(k, m, number, 0.07, Vector3(s * 0.651, 0.13, 0.05), Vector3(0, 0, -s), Vector3(s, 0, 0), ink, "tail", 0.18, 0.002)
		k._box(m, Vector3(0.26, 0.012, 0.04), Vector3(s * 0.46, 0.205, -0.1), "paint", acc, Vector3.ZERO, false)
	# seat, steering wheel and column, pedals
	if k.wreck:
		VehicleCab.seat(k, m, Vector3(0, 0.1, 0.18), Vector3(0.36, 0.38, 0.32), Vector3.ZERO, Color(0.1, 0.1, 0.1), "plain")
	else:
		# A kart's seat is one glass-fibre shell, unpadded: a pan the driver
		# sits low in, its back leaning well back and its sides rising round
		# his hips, flared out at their tops and sloping down toward his knees
		# (a cushion and a backrest read as an office chair bolted to the
		# frame).
		var shell := Color(0.08, 0.08, 0.085)
		# (the pan tilted back toward the backrest, as a kart driver sits)
		k._add(m, BevelMesh.make(Vector3(0.3, 0.045, 0.27), 0.015), "plain", shell, Vector3(0, 0.115, 0.17), Vector3(0.18, 0, 0))
		k._add(m, BevelMesh.make(Vector3(0.34, 0.4, 0.03), 0.012), "plain", shell, Vector3(0, 0.31, 0.33), Vector3(0.3, 0, 0))
		# (the sides are moulded in one with the pan: their feet sit down in
		# the pan's edge along its length and their backs against the
		# backrest, where steeper and higher they stood off it as two loose
		# plates with daylight under them)
		for s: float in [-1.0, 1.0]:
			k._add(m, BevelMesh.make(Vector3(0.025, 0.2, 0.22), 0.01), "plain", shell, Vector3(s * 0.16, 0.19, 0.22), Vector3(-0.15, 0, -0.2 * s), Vector3.ONE, false)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.05, 0.08, 0.02), Vector3(s * 0.08, 0.12, -0.6), "gunmetal_w", null, Vector3(0.4, 0, 0), false)
	VmCiv._rod(k, m, Vector3(0, 0.1, -0.55), Vector3(0, 0.42, -0.2), 0.012, "steel", tube, 6)
	VehicleCab.steering_wheel(k, m, Vector3(0, 0.43, -0.19), 0.145, Vector3(1.05, 0, 0), "plain", Color(0.1, 0.1, 0.1))
	k._box(m, Vector3(0.1, 0.06, 0.03), Vector3(0, 0.44, -0.2), "gunmetal_w", null, Vector3(1.05 - PI / 2, 0, 0), false)
	# the two-stroke to the right of the seat, its airbox and silencer
	k._box(m, Vector3(0.18, 0.16, 0.2), Vector3(0.38, 0.17, 0.28), "metal_dark")
	k._cyl(m, 0.06, 0.06, 0.12, Vector3(0.38, 0.3, 0.26), Vector3(0, 0, 0.3), "metal_dark", null, 10)
	for i in 4:
		k._cyl(m, 0.08, 0.08, 0.01, Vector3(0.38 + 0.01 * i, 0.26 + 0.03 * i, 0.26), Vector3(0, 0, 0.3), "metal_dark", null, 10, false)
	k._cyl(m, 0.06, 0.06, 0.18, Vector3(0.38, 0.2, 0.08), Vector3(PI / 2, 0, 0), "plain", Color(0.15, 0.15, 0.15), 10)
	VehicleFittings.exhaust_run(k, m, [Vector3(0.38, 0.2, 0.38), Vector3(0.42, 0.24, 0.48), Vector3(0.33, 0.28, 0.6), Vector3(0.3, 0.28, 0.83)], 0.022, Vector3(0.3, 0.28, 0.72), Vector3(0.09, 0.09, 0.22), Vector2.ZERO, 0.0, "steel", Color(0.55, 0.55, 0.53))
	# rear bumper and its plate
	if k.wreck:
		k._add(m, VehicleModels.loft("civ_kart_rb", [-0.62, 0.7, 0.62, 0.7, 0.58, 0.84, -0.58, 0.84], [-0.6, 0.72, 0.6, 0.72, 0.56, 0.8, -0.56, 0.8], 0.06, 0.15, 0.015), "plain", Color(0.1, 0.1, 0.1), Vector3.ZERO)
	else:
		# (the rear bumper's moulding rolled over as the nose's is)
		VmCiv._yloft(k, m, "civ_kart_rb_r", [[-0.62, 0.7, 0.62, 0.7, 0.58, 0.84, -0.58, 0.84], [-0.6, 0.72, 0.6, 0.72, 0.56, 0.8, -0.56, 0.8]], [0.06, 0.15], 0.03, "plain", Color(0.1, 0.1, 0.1), Vector3.ZERO, 0.3)
	for s: float in [-1.0, 1.0]:
		VmCiv._rod(k, m, Vector3(s * 0.2, 0.09, 0.6), Vector3(s * 0.3, 0.12, 0.72), 0.014, "steel", tube, 6)
	k._box(m, Vector3(0.2, 0.13, 0.012), Vector3(0, 0.22, 0.52), "paint", Color(0.88, 0.87, 0.83), Vector3(0.35, 0, 0), false)
