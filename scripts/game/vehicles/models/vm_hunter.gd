class_name VmHunter
extends RefCounted
## Hunter: Oshkosh M-ATV: one of VmNato's models (VmNato.build picks it by key).
## Conventions and shared parts as in VmNato.


## M-ATV: the V-shaped hull under a tall slab-sided crew capsule with four
## heavy doors and small thick windows, a short bonnet with a big grille, the
## open cargo bed behind and the spare wheel on the back. arm: "", "hmg",
## "gmg" (a CROWS remote weapon station on the roof).
static func build(k: VehicleModels, team: int, arm: String, rng_seed := 0) -> void:
	var cam := VmNato._cam(team)
	var m := k.root
	var fz := -1.9
	var rz := 1.9
	var wr := 0.59
	var roof := 2.6
	# Its armoured glass is green-black through the laminate's depth (the
	# blue-green tint read as opaque navy panes from the battle camera); a
	# wreck's stays as it was.
	var glass: Color = VmNato.ARMOR_GLASS if k.wreck else VmCsat.ARMOR_GLASS
	# --- V-hull, engine block, suspension and the wheels
	k._add(m, VehicleModels.loft("nato_matv_v", [-0.22, -1.0, 0.22, -1.0, 0.22, 2.3, -0.22, 2.3], [-0.74, -1.2, 0.74, -1.2, 0.74, 2.55, -0.74, 2.55], 0.41, 1.13), cam, null, Vector3.ZERO)
	k._box(m, Vector3(1.2, 0.5, 1.95), Vector3(0, 0.95, -2.0), "gunmetal_w")
	k._box(m, Vector3(1.3, 0.2, 5.6), Vector3(0, 1.0, -0.1), "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		for z: Variant in [fz, rz]:
			k._wheel(m, Vector3(s * 0.98, wr, z), wr, 0.44)
			# the double wishbones, the coil-over leaning in behind them
			VehicleRunningGear.wishbone(k, m, Vector3(s * 0.302, 0.485, z), Vector3(s * 0.798, 0.555, z), Vector3(s * 0.322, 0.868, z - 0.04), Vector3(s * 0.778, 0.813, z - 0.04), Vector2(0.16, 0.07), Vector2(0.14, 0.07), Vector3(s * 0.453, 1.133, z + 0.24), Vector3(s * 0.667, 0.627, z + 0.24), 0.075)
	# --- bonnet over the engine, fenders over the front wheels, the grille
	var bon := [-2.95, 1.24, -0.94, 1.24, -0.94, 1.8, -2.45, 1.71, -2.97, 1.5]
	k._add(m, VehicleModels.extrude_x("nato_matv_bonnet", bon, -0.84, 0.84, 0.035), cam, null, Vector3.ZERO)
	var fen := [-2.94, 1.22, -0.94, 1.22, -0.94, 1.66, -2.4, 1.6, -2.95, 1.44]
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("nato_matv_fender", fen, -0.2, 0.2, 0.03), cam, null, Vector3(s * 1.04, 0, 0))
		# the wheel arch lip and mud flap behind the front wheel
		VehicleBody.fender(k, m, Vector3(s * 1.04, 1.22, fz), Vector3(0.42, 0.05, 1.36), s, "gunmetal_w")
		VehicleFittings.mudflap(k, m, Vector3(s * 1.0, 0.98, -1.22), Vector2(0.36, 0.5))
		VmNato._lamp(k, m, Vector3(s * 1.02, 1.4, -2.95), 0.078)
		VehicleFittings.signal_lens(k, m, Vector3(s * 1.15, 1.54, -2.93), Vector2(0.1, 0.05), Color(0.55, 0.36, 0.08), -1.0)
	VehicleFittings.grille(k, m, Vector3(0, 1.4, -3.04), Vector2(1.3, 0.38), Vector3(0, PI, 0), cam, null, 9, true)
	k._box(m, Vector3(1.36, 0.05, 0.06), Vector3(0, 1.6, -2.97), cam)
	# the hood's centre bulge and its latches
	k._add(m, VehicleModels.loft("nato_matv_bulge", [-0.44, -2.4, 0.44, -2.4, 0.44, -1.0, -0.44, -1.0], [-0.34, -2.3, 0.34, -2.3, 0.34, -1.0, -0.34, -1.0], 0.0, 0.07, 0.015), cam, null, Vector3(0, 1.73,0), Vector3(-0.062, 0, 0))
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.05, 0.1, 0.06), Vector3(s * 0.74, 1.56, -2.62), "gunmetal_w", null, Vector3.ZERO, false)
	# bumper with tow shackles and a recovery winch
	VehicleMounts.bumper(k, m, Vector3(2.3, 0.3, 0.26), Vector3(0, 1.0, -3.02), "paint", Color(0.28, 0.3, 0.22))
	VehicleEquipment.winch(k, m, Vector3(0, 1.0, -3.15), Vector3(0.6, 0.2, 0.14))
	for s: float in [-1.0, 1.0]:
		VmNato._shackle(k, m, Vector3(s * 0.62, 0.94, -3.08))
	if team >= 0:
		# the bumper code on the bumper's ends, outboard of the shackles (the
		# spare wheel hides the back of the bed)
		VehicleMarkings.bumper(k, m, VehicleMarkings.bumper_code(rng_seed, VehicleMarkings.US_INFANTRY + VehicleMarkings.US_CAVALRY), 0.08, 0.89, 1.0, -3.15, Vector3.FORWARD, 0.29)
	# --- the crew capsule: vertical lower sides, the upper sides leaning in,
	# a lightly raked windscreen
	var lo := [-1.2, -0.98, 1.2, -0.98, 1.2, 1.62, -1.2, 1.62]
	var mid := [-1.24, -0.98, 1.24, -0.98, 1.24, 1.62, -1.24, 1.62]
	var top := [-1.04, -0.68, 1.04, -0.68, 1.04, 1.5, -1.04, 1.5]
	# the capsule is welded armour plate: its roof's edge ground back to a
	# narrow chamfer (kept inside the flush rails), the weld along it
	var capsule := VmNato._rings([lo, 1.12, mid, 1.68, top, roof])
	k._add(m, VehicleModels.solid(capsule, "nato_matv_cab", false, 0.03), cam, null, Vector3.ZERO)
	VmNato._weld(k, m, VmNato._seated(capsule, 0.03), cam)
	# windscreen: two small thick panes in a heavy frame
	for s: float in [-1.0, 1.0]:
		VehicleMaterials.glaze(k, VmNato._zy(k, m, s * 0.47, 0.72, Vector2(-0.905, 1.92), Vector2(-0.745, 2.4), 0.05, 0.0, "glass", glass, false), "armor_glass", glass)
		VmNato._zy(k, m, s * 0.47, 0.84, Vector2(-0.92, 1.87), Vector2(-0.73, 2.45), 0.03, -0.01, "gunmetal_w", null, false)
	# doors: seams, small thick windows on the upper sides, handles, hinges
	for s: float in [-1.0, 1.0]:
		for dz: float in [-0.88, 0.32, 1.48]:
			VehicleBody.seam(k, m, [Vector3(s * 1.245, 1.681, dz), Vector3(s * 1.085, 2.451, dz)])
		for wz: float in [-0.28, 0.9]:
			VmNato._xy(k, m, s, wz, 0.5, Vector2(1.2, 1.88), Vector2(1.11, 2.32), 0.07, 0.0, cam)
			VehicleMaterials.glaze(k, VmNato._xy(k, m, s, wz, 0.4, Vector2(1.2, 1.93), Vector2(1.12, 2.28), 0.03, 0.045, "glass", glass, false), "armor_glass", glass)
		for ends: Vector2 in [Vector2(-0.88, 0.32), Vector2(0.32, 1.48)]:
			var z0: float = ends.x + 0.018
			var z1: float = ends.y - 0.018
			var surface := VehicleSurface.quad([Vector3(s * 1.205, 1.12, z0), Vector3(s * 1.205, 1.12, z1), Vector3(s * 1.245, 1.68, z1), Vector3(s * 1.245, 1.68, z0)], Vector3(0, 1.4, 0))
			VehicleDoors.closed(k, m, surface, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), [Vector2(0.07, 0.2), Vector2(0.07, 0.8)], Vector2(0.82, 0.75), cam, null, "armored")
		# the steps under the doors, the mirror on its arm
		VehicleFrames.step(k, m, Vector3(s * 1.2, 0.98, -0.3), Vector2(0.24, 0.5))
		VehicleFrames.step(k, m, Vector3(s * 1.2, 0.98, 0.9), Vector2(0.24, 0.4))
		# (each hung from the capsule's floor on two flat brackets: alone the
		# treads floated a hand's width under the doors)
		for e: Vector2 in [Vector2(-0.3, 0.235), Vector2(0.9, 0.185)]:
			for dz: float in [-e.y, e.y]:
				VmNato._beam(k, m, Vector3(s * 1.17, 0.97, e.x + dz), Vector3(s * 1.17, 1.15, e.x + dz), 0.05, 0.012, "gunmetal_w")
		VehicleFittings.mirror(k, m, Vector3(s * 1.46, 2.16, -0.94), Vector2(0.2, 0.32), -s * 0.3, [Vector3(s * 1.17, 2.2, -0.74)])
		# stowage box low on the capsule side by the rear door
		VehicleEquipment.storage(k, m, Vector3(s * 1.3, 1.26, 1.15), Vector3(0.14, 0.26, 0.5), cam)
	# the engine air intake up the right A-pillar
	VmNato._zy(k, m, 1.27, 0.18, Vector2(-0.95, 1.8), Vector2(-0.72, 2.5), 0.2, 0.06, cam)
	k._box(m, Vector3(0.22, 0.12, 0.28), Vector3(1.27, 2.52, -0.72), "gunmetal_w")
	# roof: the flush rails, antennas, the lights over the windscreen
	VehicleCargo.roof_rack(k, m, Vector3(0, roof, 0.42), Vector3(1.92, 0.045, 2.1))
	for s: float in [-1.0, 1.0]:
		VmNato._antenna(k, m, Vector3(s * 0.86, roof, 1.36), 1.3)
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.35, roof + 0.05, -0.62), Vector3(0.16, 0.1, 0.1), -1.0, [Rect2(Vector2.ZERO, Vector2(0.13, 0.07))])
	# an air-recognition panel, folded, on the roof behind the weapon station
	VehicleEquipment.recognition_panel(k, m, Vector3(0, roof, 1.19), Vector3.ZERO, true)
	# --- the cargo bed behind the capsule, fenders over the rear wheels
	k._add(m, VehicleModels.loft("nato_matv_bed", [-1.2, 1.5, 1.2, 1.5, 1.2, 2.75, -1.2, 2.75], [-1.2, 1.5, 1.2, 1.5, 1.2, 2.78, -1.2, 2.78], 1.22, 1.46), cam, null, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.5, 1.24), Vector3(s * 1.18, 1.7, 2.15), cam)
		VehicleBody.fender(k, m, Vector3(s * 1.02, 1.22, rz), Vector3(0.44, 0.05, 1.36), s, "gunmetal_w")
		VehicleFittings.mudflap(k, m, Vector3(s * 1.0, 1.0, 2.76), Vector2(0.36, 0.42))
		VmNato._jerry(k, m, Vector3(s * 0.88, 1.7, 2.0))
		VmNato._taillight(k, m, Vector3(s * 0.95, 1.32, 2.8))
		VmNato._shackle(k, m, Vector3(s * 0.55, 1.12, 2.82), 1.0)
	k._box(m, Vector3(2.3, 0.1, 0.08), Vector3(0, 1.92, 2.74), cam)
	VmNato._zy(k, m, -0.45, 0.5, Vector2(1.537, 2.32), Vector2(1.581, 1.98), 0.06, 0.0, cam)
	VehicleMaterials.glaze(k, VmNato._zy(k, m, -0.45, 0.4, Vector2(1.54, 2.29), Vector2(1.578, 2.01), 0.03, 0.035, "glass", glass, false), "armor_glass", glass)
	# the step up into the bed, on two brackets up to the bed's floor
	VehicleFrames.step(k, m, Vector3(-0.6, 1.05, 2.86), Vector2(0.5, 0.2))
	for x: float in [-0.8, -0.4]:
		VmNato._beam(k, m, Vector3(x, 1.04, 2.8), Vector3(x, 1.16, 2.8), 0.04, 0.012, "gunmetal_w")
	k._bag(m, Vector3(1.1, 0.36, 0.5), Vector3(-0.15, 1.64, 2.1), "canvas", VmNato.BAG, Vector3(0, 0.1, 0))
	# the spare wheel on its swing-out carrier
	VmNato._spare(k, m, Vector3(0.22, 1.66, 3.0), 0.56, 0.38, Vector3(PI / 2, 0, 0), Vector3(-0.5, 1.36, 2.77))
	VehicleWheels.carrier(k, m, Vector3(0.22, 1.66, 3.0), 0.56, 0.38, Vector3(PI / 2, 0, 0), "swing", Vector3(-0.5, 1.36, 2.77))
	VmNato._team_mark(k, m, team, Vector3(1.228, 1.36, -0.3), Vector3(0.02, 0.2, 0.5))
	VmNato._team_mark(k, m, team, Vector3(-1.228, 1.36, -0.3), Vector3(0.02, 0.2, 0.5))
	# --- the roof: a remote weapon station, or the gunner's hatch closed
	if arm == "":
		VehicleMounts.turret_ring(k, m, Vector3(0, roof + 0.04, 0.4), 0.42, 0.44, 0.08, cam, null, 16)
		VehicleFittings.hatch(k, m, Vector3(0, roof + 0.1, 0.4), 0.36, cam, null, 1.0, 0.05)
		k._box(m, Vector3(0.1, 0.06, 0.2), Vector3(0.3, roof + 0.13, 0.4), "gunmetal_w")
		return
	VmNato._rcws(k, m, Vector3(0, roof, 0.35), arm, cam, 1.15)
