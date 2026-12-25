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
	# --- the V-hull, engine block, crew capsule and cargo bed, modelled whole,
	# on wheels hung from wishbones
	VehiclePhotoBody.add(k, "hunter", Color.WHITE, {"camo": cam})
	for s: float in [-1.0, 1.0]:
		for z: Variant in [fz, rz]:
			k._wheel(m, Vector3(s * 0.98, wr, z), wr, 0.44)
			# the double wishbones, the coil-over leaning in behind them
			VehicleRunningGear.wishbone(k, m, Vector3(s * 0.302, 0.485, z), Vector3(s * 0.798, 0.555, z), Vector3(s * 0.322, 0.868, z - 0.04), Vector3(s * 0.778, 0.813, z - 0.04), Vector2(0.16, 0.07), Vector2(0.14, 0.07), Vector3(s * 0.453, 1.133, z + 0.24), Vector3(s * 0.667, 0.627, z + 0.24), 0.075)
	if team >= 0:
		# the bumper code on the bumper's ends, outboard of the shackles (the
		# spare wheel hides the back of the bed)
		VehicleMarkings.bumper(k, m, VehicleMarkings.bumper_code(rng_seed, VehicleMarkings.US_INFANTRY + VehicleMarkings.US_CAVALRY), 0.08, 0.89, 1.0, -3.12, Vector3.FORWARD, 0.29)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.mirror(k, m, Vector3(s * 1.46, 2.16, -0.94), Vector2(0.2, 0.32), -s * 0.3, [Vector3(s * 1.17, 2.2, -0.74)])
	# roof: the antennas
	for s: float in [-1.0, 1.0]:
		VmNato._antenna(k, m, Vector3(s * 0.86, roof, 1.36), 1.3)
	# an air-recognition panel, folded, on the roof behind the weapon station
	VehicleEquipment.recognition_panel(k, m, Vector3(0, roof, 1.19), Vector3.ZERO, true)
	# --- kit in the cargo bed behind the capsule, the lights on its back
	for s: float in [-1.0, 1.0]:
		VmNato._jerry(k, m, Vector3(s * 0.88, 1.7, 2.0))
		VmNato._taillight(k, m, Vector3(s * 0.95, 1.32, 2.86))
	k._bag(m, Vector3(1.1, 0.36, 0.5), Vector3(-0.15, 1.64, 2.1), "canvas", VmNato.BAG, Vector3(0, 0.1, 0))
	# the spare wheel on its swing-out carrier
	VmNato._spare(k, m, Vector3(0.22, 1.66, 3.08), 0.56, 0.38, Vector3(PI / 2, 0, 0), Vector3(-0.5, 1.36, 2.85))
	VehicleWheels.carrier(k, m, Vector3(0.22, 1.66, 3.08), 0.56, 0.38, Vector3(PI / 2, 0, 0), "swing", Vector3(-0.5, 1.36, 2.85))
	VmNato._team_mark(k, m, team, Vector3(1.25, 1.36, -0.3), Vector3(0.02, 0.2, 0.5))
	VmNato._team_mark(k, m, team, Vector3(-1.25, 1.36, -0.3), Vector3(0.02, 0.2, 0.5))
	# --- the remote weapon station over the gunner's hatch
	if arm != "":
		VmNato._rcws(k, m, Vector3(0, roof, 0.35), arm, cam, 1.15)
