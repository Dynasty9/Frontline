class_name VmStrider
extends RefCounted
## Strider: KMW Fennek LGS scout car: one of VmIndep's models (VmIndep.build picks it by key).
## Conventions and shared parts as in VmIndep.


## KMW Fennek: low and wide on four big wheels, the steep armoured nose and
## sloped twin windscreen, the cabin sides leaning in, the engine deck at the
## back with its grilles; the sensor mast behind the cabin (the scout's is
## telescopic and tall), an RCWS on the roof of the armed ones (variant 1:
## 12.7 mm HMG, 2: 40 mm GMG).
static func build(k: VehicleModels, team: int, variant: int) -> void:
	var pc := VmIndep._paint(team)
	var cam: String = pc[0]
	var col: Variant = pc[1]
	var m := k.root
	var wr := 0.54
	var wx := 1.06
	var wz := [-1.62, 1.62]
	# the belly, the hull's leaning plates, their hatches and deck grilles,
	# modelled whole
	VehiclePhotoBody.add(k, "strider", Color.WHITE if col == null else col, {"camo": cam})
	# wheels, mud flaps behind the rear ones
	for s: float in [-1.0, 1.0]:
		for z: Variant in wz:
			k._wheel(m, Vector3(s * wx, wr, z), wr, 0.38, cam, col)
		VehicleFittings.mudflap(k, m, Vector3(s * 1.04, 0.8, 2.3), Vector2(0.32, 0.36))
	VehicleMarkings.plate(k, m, Vector3(0, 0.98, -2.8), Vector2(0.44, 0.12), Vector3.FORWARD, 0.0, "", 0.02, Color(0.82, 0.8, 0.72), VehicleMarkings.PLATE_INK, false)
	for s: float in [-1.0, 1.0]:
		# mirrors on their arms by the windscreen
		VehicleFittings.mirror(k, m, Vector3(s * 1.46, 1.52, -2.2), Vector2(0.15, 0.24), -s * 0.3, [Vector3(s * 1.14, 1.48, -2.2)])
		# smoke dischargers on the deck corners, a whip antenna at each back corner
		VmIndep._smoke(k, m, Vector3(s * 0.88, 1.72, 1.15), 3, s * -0.6)
		VmIndep._antenna(k, m, Vector3(s * 0.95, 1.7, 2.4), 2.1)
	# rear: the jerrycan rack on the left, a box on the right
	VmIndep._jerrycan(k, m, Vector3(-0.55, 0.62, 2.98), Color(0.3, 0.33, 0.23), PI / 2)
	VmIndep._jerrycan(k, m, Vector3(-0.32, 0.62, 2.98), Color(0.3, 0.33, 0.23), PI / 2)
	k._box(m, Vector3(0.55, 0.06, 0.4), Vector3(-0.44, 0.6, 2.98), "gunmetal_w")
	# the box's catches face out the back, its lid hinged on the hull side
	VehicleEquipment.storage(k, m, Vector3(0.5, 0.86, 2.95), Vector3(0.6, 0.38, 0.3), cam, col, Vector3(0, PI, 0))
	# the towing jaw between the tow eyes
	VehicleMounts.hitch(k, m, Vector3(0, 0.66, 2.895), Vector3(0.16, 0.14, 0.25))
	# exhaust out of the right flank behind the rear wheel, under a heat shield
	# (the shield painted with the hull, as the army's heat-proof paint takes
	# it; bare, it read from above as a black slab on the flank. A wreck
	# keeps the bare one)
	k._box(m, Vector3(0.12, 0.2, 0.4), Vector3(1.3, 1.0, 2.5), "gunmetal_w" if k.wreck else cam, null if k.wreck else col)
	VehicleFittings.exhaust(k, m, Vector3(1.27, 0.9, 2.62), Vector3.RIGHT, 0.18, 0.06, false)
	# an air-recognition panel folded on the cabin roof behind the front
	# hatches, clear of the mast's or the weapon station's foot
	VehicleEquipment.recognition_panel(k, m, Vector3(0, 1.8, -0.6), Vector3.ZERO, true)
	k._team_mark(m, team, Vector3(1.29, 0.9, 0.5), Vector3(0.03, 0.22, 0.6))
	k._team_mark(m, team, Vector3(-1.29, 0.9, 0.5), Vector3(0.03, 0.22, 0.6))
	if variant == 0:
		# the scout: the BAA sensor head (camera, thermal imager, rangefinder)
		# high on a telescopic mast behind the cabin; the head pans
		k._box(m, Vector3(0.36, 0.14, 0.36), Vector3(0.0, 1.86, 0.72), "gunmetal_w")
		VehicleMounts.mast_segment(k, m, Vector3(0, 2.1, 0.72), 0.55, 0.11, cam, col)
		VehicleMounts.mast_segment(k, m, Vector3(0, 2.62, 0.72), 0.55, 0.075, "gunmetal_w", null)
		VehicleMounts.mast_segment(k, m, Vector3(0, 3.1, 0.72), 0.5, 0.055, "gunmetal_w", null)
		for i in 3:
			k._cyl(m, 0.09 - i * 0.02, 0.09 - i * 0.02, 0.04, Vector3(0, 2.38 + i * 0.52, 0.72), Vector3.ZERO, "gunmetal_w", null, 10, false)
		k.turret = k._pivot(m, Vector3(0, 3.35, 0.72))
		VmIndep._sensor_head(k, k.turret, Vector3(0, 0.12, 0), cam, col, 1.0)
	else:
		# the commander's periscope mast, folded low at the cabin's back corner
		VehicleMounts.mast_segment(k, m, Vector3(0.72, 1.95, 0.75), 0.32, 0.06, "gunmetal_w", null)
		VmIndep._sensor_head(k, m, Vector3(0.72, 2.16, 0.75), cam, col, 0.7)
		VmIndep._rcws(k, m, Vector3(0, 1.79, 0.1), variant == 2, cam, col, 0.9)
