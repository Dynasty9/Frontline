class_name VmIfrit
extends RefCounted
## Ifrit: ZiL Karatel: one of VmCsat's models (VmCsat.build picks it by key).
## Conventions and shared parts as in VmCsat.



## ZiL-4327 Karatel ("Punisher"): a faceted armoured body like a stealth
## fighter's - the long tapered bonnet between angular wheel arches, the
## steeply raked windscreen with its two small panes, upper sides leaning in
## hard over a near-vertical belt, small slit windows, the door seams, the rear
## door with the spare wheel beside it. `arm`: "" (unarmed: a roof hatch),
## "hmg" (RCWS 12.7 mm) or "gmg" (RCWS 40 mm).
static func build(k: VehicleModels, team: int, arm: String) -> void:
	var m := k.root
	var c := VmCsat.CAM
	# the V-shaped belly between the wheels
	k._add(m, VehicleModels.loft("csat_ifr_belly", [-0.3, -2.3, 0.3, -2.3, 0.3, 2.5, -0.3, 2.5], [-0.84, -2.55, 0.84, -2.55, 0.84, 2.8, -0.84, 2.8], 0.42, 1.02), c, null, Vector3.ZERO)
	# the faceted body: nose, bonnet, windscreen, cabin, rear face
	var body := [
		VmCsat._sec(-3.17, 0.56, 1.02, 0.66, 1.06, 0.84, 1.24, 0.56, 1.3),
		VmCsat._sec(-3.08, 0.62, 0.98, 0.72, 1.03, 0.94, 1.28, 0.64, 1.38),
		VmCsat._sec(-1.3, 0.88, 0.98, 1.0, 1.03, 1.22, 1.5, 0.95, 1.75),
		VmCsat._sec(-0.45, 0.88, 0.98, 1.0, 1.03, 1.22, 1.5, 0.8, 2.5),
		VmCsat._sec(2.98, 0.88, 0.98, 1.0, 1.03, 1.22, 1.5, 0.8, 2.5),
		VmCsat._sec(3.16, 0.84, 1.02, 0.96, 1.06, 1.15, 1.5, 0.75, 2.44)]
	k._add(m, VmCsat._hull(body, "csat_ifr_body", 0.035), c, null, Vector3.ZERO)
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
	k._add(m, VmCsat._block("csat_ifr_nose", [-0.78, -3.04, 0.78, -3.04, 0.78, -2.45, -0.78, -2.45], [-0.84, -3.19, 0.84, -3.19, 0.84, -2.42, -0.84, -2.42], 0.55, 1.03, 0.03), c, null, Vector3.ZERO)
	k._add(m, VmCsat._block("csat_ifr_tail", [-0.86, 2.5, 0.86, 2.5, 0.86, 3.05, -0.86, 3.05], [-1.0, 2.45, 1.0, 2.45, 1.0, 3.15, -1.0, 3.15], 0.6, 1.03, 0.03), c, null, Vector3.ZERO)
	# the door sills between the wheels, their ends cut to the arches
	var sill := [0.8, -0.98, 0.92, -0.98, 0.92, 1.05, 0.8, 1.05]
	var sill_t := [0.8, -1.26, 1.01, -1.26, 1.01, 1.32, 0.8, 1.32]
	k._add(m, VehicleModels.loft("csat_ifr_sill_r", sill, sill_t, 0.6, 1.02), c, null, Vector3.ZERO)
	k._add(m, VehicleModels.loft("csat_ifr_sill_l", VmCsat._mx(sill), VmCsat._mx(sill_t), 0.6, 1.02), c, null, Vector3.ZERO)
	# a raised panel down the bonnet and the air intake grille before the screen
	VmCsat._plate(k, m, Vector3(0, 1.415, -2.95), Vector3(0, 1.735, -1.45), 0.62, 0.05, c)
	var bn := Vector3(0, 1.78, -0.37).normalized()
	VehicleFittings.grille(k, m, Vector3(0, 1.73, -1.62) + bn * 0.025, Vector2(1.05, 0.26), VmCsat._face_rot(bn, Vector3(0, 0.37, 1.78)), c, null, 6, true)
	# the windscreen: two small panes in the raked front of the cabin, each a
	# block of armoured glass several centimetres thick seated on a steel frame
	# that stands proud of the plate round it (a wreck's panes and fittings
	# stay as they were)
	var wu := Vector3(0, 0.75, 0.85)
	var wn := Vector3(0, 0.85, -0.75).normalized() * 0.016
	var live := not k.wreck
	for s: float in [-1.0, 1.0]:
		if live:
			VmCsat._pane(k, m, Vector3(s * 0.38, 2.14, -0.86) + wn * 1.4, wu, Vector2(0.66, 0.54), c, null, 0.07)
			VehicleMaterials.glaze(k, VmCsat._pane(k, m, Vector3(s * 0.38, 2.14, -0.86) + wn * 4.3, wu, Vector2(0.56, 0.44), "glass", VmCsat.ARMOR_GLASS), "armor_glass", VmCsat.ARMOR_GLASS)
		else:
			VmCsat._pane(k, m, Vector3(s * 0.38, 2.14, -0.86) + wn, wu, Vector2(0.56, 0.44), "glass")
		# its wiper parked along the pane's foot, the spindle below its outer
		# corner (on the frame, the blade on the glass)
		var wa := wu.normalized()
		VehicleFittings.wiper(k, m, Vector3(s * 0.6, 2.14, -0.86) - wa * 0.25 + wn * (3.7 if live else 0.5), Vector3(s * 0.38, 2.14, -0.86) - wa * 0.17 + wn * (5.8 if live else 2.4), Vector3.RIGHT, wn, 0.4)
		# A-pillar cover strips on the screen's facets
		VmCsat._pane(k, m, Vector3(s * 0.84, 1.98, -0.92), Vector3(s * -0.15, 0.75, 0.85), Vector2(0.06, 0.95), c, null, 0.04)
	# (the post between the panes standing just proud of their frames)
	if live:
		VmCsat._pane(k, m, Vector3(0, 2.14, -0.86) + wn * 1.4, wu, Vector2(0.12, 0.62), c, null, 0.13)
	else:
		VmCsat._pane(k, m, Vector3(0, 2.14, -0.86) + wn, wu, Vector2(0.12, 0.62), c, null, 0.05)
	# side windows, door seams and lever handles, the doors' steps
	for s: float in [-1.0, 1.0]:
		var up := Vector3(s * -0.4, 1.0, 0)
		var on := Vector3(s * 0.928, 0.371, 0) * 0.014
		for wz: float in [0.15, 1.3]:
			if not live:
				VmCsat._pane(k, m, Vector3(s * 0.99, 2.02, wz) + on, up, Vector2(0.62, 0.36), "glass", null, 0.03, Vector3.BACK)
				continue
			# thick armoured glass on a frame bolted over the opening
			VmCsat._pane(k, m, Vector3(s * 0.99, 2.02, wz) + on * 1.6, up, Vector2(0.76, 0.5), c, null, 0.07, Vector3.BACK)
			VehicleMaterials.glaze(k, VmCsat._pane(k, m, Vector3(s * 0.99, 2.02, wz) + on * 4.9, up, Vector2(0.62, 0.36), "glass", VmCsat.ARMOR_GLASS, 0.03, Vector3.BACK), "armor_glass", VmCsat.ARMOR_GLASS)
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
			VmCsat._arch(k, m, s * 1.14, wz, 0.56, 0.2, 1.16, VmCsat.CAM, 0.95)
			k._wheel(m, Vector3(s * 0.97, 0.55, wz), 0.55, 0.42)
		VehicleFittings.mudflap(k, m, Vector3(s * 0.97, 0.42, 2.58), Vector2(0.4, 0.36))
		# headlight clusters in the wings, rear lights, tow hooks
		VmCsat._headlight(k, m, Vector3(s * 0.66, 1.0, -3.2))
		VmCsat._taillight(k, m, Vector3(s * 0.95, 1.22, 3.15))
		VmCsat._tow(k, m, Vector3(s * 0.5, 0.62, -3.12), -1.0)
		# whip antennas at the rear roof corners
		VmCsat._antenna(k, m, Vector3(s * 0.62, 2.5, 2.78), 2.1 if s > 0 else 1.6)
	# the grille in the nose, which leans forward toward its top, the bumper
	var fn := Vector3(0, -0.15, -0.47).normalized()
	VehicleFittings.grille(k, m, Vector3(0, 0.84, -3.12) + fn * 0.04, Vector2(0.8, 0.36), VmCsat._face_rot(fn, Vector3(0, 0.47, -0.15)), c, null, 5)
	VehicleMounts.bumper(k, m, Vector3(1.9, 0.18, 0.2), Vector3(0, 0.58, -3.08), "steel", Color(0.3, 0.29, 0.25))
	# the rear: the door with its window and hinges, the spare wheel, the step
	VehicleDoors.leaf(k, m, Vector3(0.8, 1.2, 0.04), Vector3(0.38, 1.66, 3.17), c, null, Vector3.ZERO, 2)
	if not k.burnt:
		VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.36, 0.26), Vector3(0.38, 1.98, 3.195), Vector3.ZERO, false, (null as Variant) if k.wreck else VmCsat.ARMOR_GLASS), "armor_glass", VmCsat.ARMOR_GLASS)
	for hy: float in [1.25, 2.05]:
		VehicleDoors.hinge(k, m, Vector3(0.78, hy, 3.19), Vector3.BACK, Vector3.UP, 0.02, "gunmetal_w")
	VehicleDoors.pull(k, m, Vector3(0.05, 1.6, 3.19), Vector3.BACK, Vector3.UP, 0.16)
	VehicleWheels.spare(k, m, Vector3(-0.5, 1.62, 3.38), 0.52, 0.36, Vector3(PI / 2, 0, 0), "gunmetal_w", null, "offroad", Vector3(-0.5, 1.62, 3.16))
	VehicleWheels.carrier(k, m, Vector3(-0.5, 1.62, 3.38), 0.52, 0.36, Vector3(PI / 2, 0, 0), "hub", Vector3(-0.5, 1.62, 3.16))
	VehicleFrames.step(k, m, Vector3(0, 0.66, 3.2), Vector2(1.7, 0.3), Vector3.ZERO, "steel", Color(0.3, 0.29, 0.25))
	VmCsat._tow(k, m, Vector3(0, 0.75, 3.18), 1.0)
	# roof: rails on a foot at each end, the hatch or the weapon station
	VehicleCargo.roof_rack(k, m, Vector3(0, 2.49, 1.95), Vector3(1.36, 0.075, 1.6), 2, 0, "gunmetal_w", null, Vector2(0.04, 0.05))
	k._bag(m, Vector3(0.6, 0.18, 0.4), Vector3(0.3, 2.59, 1.95), "canvas", Color(0.34, 0.33, 0.25), Vector3(0, 0.1, 0))
	VmCsat._hatch(k, m, Vector3(0, 2.5, 1.1), 0.32)
	if arm == "":
		VmCsat._hatch(k, m, Vector3(0, 2.5, -0.05), 0.36)
		VmCsat._periscope(k, m, Vector3(-0.45, 2.55, -0.35))
		VmCsat._periscope(k, m, Vector3(0.45, 2.55, -0.35))
	else:
		VmCsat._periscope(k, m, Vector3(-0.5, 2.55, -0.35))
		VmCsat._periscope(k, m, Vector3(0.5, 2.55, -0.35))
		k.turret = VmCsat._rcws(k, m, Vector3(0, 2.5, 0.05), arm)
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
