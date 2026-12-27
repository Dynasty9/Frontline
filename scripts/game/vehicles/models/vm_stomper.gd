class_name VmStomper
extends RefCounted
## Stomper: NREC Crusher UGCV: one of VmNato's models (VmNato.build picks it by key).
## Conventions and shared parts as in VmNato.


## Crusher: a low angular robot on six big wheels on long swing arms, an
## open space-frame over its armoured tub, the sensor mast forward, and a
## remote weapon station with a 12.7 mm and a 40 mm GMG on top.
static func build(k: VehicleModels, team: int) -> void:
	var cam := VmNato._cam(team)
	var m := k.root
	var wr := 0.57
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.85, 0.0, 1.85]:
			k._wheel(m, Vector3(s * 1.06, wr, z), wr, 0.48)
			# the swing arm from the hull to the hub, its motor housing
			VmNato._beam(k, m, Vector3(s * 0.62, 0.86, z + 0.45 * signf(z + 0.01)), Vector3(s * 0.8, wr, z), 0.14, 0.2, "gunmetal_w")
			k._cyl(m, 0.2, 0.2, 0.16, Vector3(s * 0.74, wr, z), Vector3(0, 0, PI / 2), "metal_dark", null, 12)
	# the armoured tub: a wedge nose, the flanks leaning in
	var b0 := [-0.42, -2.2, 0.42, -2.2, 0.62, -1.85, 0.62, 2.15, 0.42, 2.4, -0.42, 2.4, -0.62, 2.15, -0.62, -1.85]
	var b1 := [-0.5, -2.5, 0.5, -2.5, 0.72, -2.15, 0.72, 2.3, 0.5, 2.55, -0.5, 2.55, -0.72, 2.3, -0.72, -2.15]
	var b2 := [-0.4, -1.75, 0.4, -1.75, 0.58, -1.5, 0.58, 2.1, 0.42, 2.32, -0.42, 2.32, -0.58, 2.1, -0.58, -1.5]
	var tub := VmNato._rings([b0, 0.42, b1, 0.9, b2, 1.32])
	k._add(m, VehicleModels.solid(tub, "nato_crusher_tub", false, 0.03), cam, null, Vector3.ZERO)
	VmNato._weld(k, m, VmNato._seated(tub, 0.03), cam)
	VmNato._weld(k, m, VmCore.loop_y(b1, 0.9), cam)
	# side pods over the wheels (batteries / engine), angular, low
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.loft("nato_crusher_pod", [-0.14, -1.3, 0.14, -1.3, 0.14, 1.4, -0.14, 1.4], [-0.1, -1.1, 0.1, -1.1, 0.1, 1.25, -0.1, 1.25], 0.0, 0.34), cam, null, Vector3(s * 0.7, 0.98, 0))
	# the space frame over the tub: rails, hoops and diagonals
	for s: float in [-1.0, 1.0]:
		VmNato._tube(k, m, Vector3(s * 0.62, 1.3, -1.8), Vector3(s * 0.55, 1.62, -0.9), 0.04, "gunmetal_w")
		VmNato._tube(k, m, Vector3(s * 0.55, 1.62, -0.9), Vector3(s * 0.55, 1.62, 1.6), 0.04, "gunmetal_w")
		VmNato._tube(k, m, Vector3(s * 0.55, 1.62, 1.6), Vector3(s * 0.6, 1.3, 2.25), 0.04, "gunmetal_w")
		for z: float in [-0.9, 0.35, 1.6]:
			VmNato._tube(k, m, Vector3(s * 0.58, 1.3, z), Vector3(s * 0.55, 1.62, z), 0.035, "gunmetal_w")
		VmNato._tube(k, m, Vector3(s * 0.58, 1.3, 0.35), Vector3(s * 0.55, 1.62, 1.6), 0.03, "gunmetal_w")
	for z: float in [-0.9, 1.6]:
		VmNato._tube(k, m, Vector3(-0.55, 1.62, z), Vector3(0.55, 1.62, z), 0.04, "gunmetal_w")
	# the sensor mast at the nose, raked forward over it: stereo cameras,
	# laser scanners, a GPS dome
	VehicleMounts.mast_segment(k, m, Vector3(0, 1.575, -1.675), 0.55, 0.05, "gunmetal_w", null, Vector3(0, 0, -0.15))
	k._box(m, Vector3(0.7, 0.16, 0.2), Vector3(0, 1.9, -1.78), "gunmetal_w")
	if not k.burnt:
		for x: float in [-0.25, 0.25]:
			k._cyl(m, 0.05, 0.05, 0.04, Vector3(x, 1.9, -1.9), Vector3(PI / 2, 0, 0), "glass", null, 10, false)
	for s: float in [-1.0, 1.0]:
		k._cyl(m, 0.08, 0.08, 0.12, Vector3(s * 0.45, 1.36, -2.0), Vector3.ZERO, "plain_dark", null, 10)
		k._cyl(m, 0.08, 0.08, 0.12, Vector3(s * 0.45, 1.36, 2.15), Vector3.ZERO, "plain_dark", null, 10)
		VmNato._lamp(k, m, Vector3(s * 0.4, 0.95, -2.5), 0.05, -1.0, false)
		VmNato._taillight(k, m, Vector3(s * 0.38, 0.95, 2.56))
	VehicleMounts.radome(k, m, Vector3(0, 2.02, -1.75), Vector3(0.2, 0.12, 0.2), "plain", Color(0.7, 0.7, 0.66))
	VmNato._antenna(k, m, Vector3(-0.45, 1.62, 1.9), 1.2)
	VmNato._antenna(k, m, Vector3(0.45, 1.62, 1.9), 0.8)
	k._box(m, Vector3(0.8, 0.12, 0.5), Vector3(0, 1.38, 1.95), "gunmetal_w")
	VmNato._team_mark(k, m, team, Vector3(0.66, 1.1, 1.0), Vector3(0.02, 0.18, 0.6))
	VmNato._team_mark(k, m, team, Vector3(-0.66, 1.1, 1.0), Vector3(0.02, 0.18, 0.6))
	# the RCWS on the frame
	k._box(m, Vector3(1.0, 0.06, 0.9), Vector3(0, 1.64, 0.35), "gunmetal_w")
	VmNato._rcws(k, m, Vector3(0, 1.67, 0.35), "both", cam, 0.9)
