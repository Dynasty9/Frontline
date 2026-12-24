class_name VmEd1
extends RefCounted
## ED-1: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## ED-1: a small tracked EOD robot, PackBot / Talon-like - a low hull between
## two rubber tracks with flippers at the front, a folding two-link arm on a
## turntable carrying the sensor head and its gripper, whip antennas.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var col := Color(0.33, 0.35, 0.27) if team == 0 else (Color(0.5, 0.46, 0.36) if team == 1 else Color(0.42, 0.43, 0.42))
	var dark := Color(0.12, 0.12, 0.12)
	VmCiv._xbody(k, m, "civ_ed1_hull", [-0.36, 0.06, 0.32, 0.06, 0.38, 0.12, 0.36, 0.23, -0.32, 0.23, -0.38, 0.15], -0.19, 0.19, 0.015, [], "paint", col)
	k._box(m, Vector3(0.3, 0.012, 0.4), Vector3(0, 0.236, 0.02), "plain", dark, Vector3.ZERO, false)
	var tp := PackedVector2Array([Vector2(-0.43, 0.11), Vector2(-0.37, 0.008), Vector2(0.37, 0.008), Vector2(0.43, 0.11), Vector2(0.38, 0.2), Vector2(-0.38, 0.2)])
	for s: float in [-1.0, 1.0]:
		VehicleTracks.shoes(k, m, s * 0.25, 0.11, tp, 0.012, 0.035)
		for z: float in [-0.33, 0.33]:
			k._wheel(m, Vector3(s * 0.31, 0.1, z), 0.085, 0.02, "paint", col.darkened(0.2))
		for z: float in [-0.15, 0.0, 0.15]:
			k._wheel(m, Vector3(s * 0.31, 0.07, z), 0.05, 0.016, "gunmetal_w")
		# the flippers, swung forward and up off the front sprockets
		var fp := k._pivot(m, Vector3(s * 0.34, 0.1, -0.33))
		fp.rotation.x = 0.35
		VehicleTracks.shoes(k, fp, 0.0, 0.06, PackedVector2Array([Vector2(0, -0.085), Vector2(-0.2, -0.05), Vector2(-0.24, 0), Vector2(-0.2, 0.05), Vector2(0, 0.085), Vector2(0.07, 0)]), 0.012, 0.035)
		k._cyl(fp, 0.04, 0.04, 0.07, Vector3.ZERO, Vector3(0, 0, PI / 2), "paint", col.darkened(0.2), 10)
		# carry handles on the hull sides
		VmCiv._bent(k, m, [Vector3(s * 0.19, 0.18, -0.1), Vector3(s * 0.2, 0.26, -0.08), Vector3(s * 0.2, 0.26, 0.08), Vector3(s * 0.19, 0.18, 0.1)], 0.01, "plain", dark, 6)
		VmCiv._lamp(k, m, Vector3(0.05, 0.03, 0.02), Vector3(s * 0.12, 0.2, -0.375), VmCiv.HEAD, Vector3(0.6, 0, 0))
		VmCiv._rod(k, m, Vector3(s * 0.14, 0.24, 0.3), Vector3(s * 0.15, 0.62, 0.32), 0.004, "plain", dark, 4, false)
		k._cyl(m, 0.012, 0.014, 0.05, Vector3(s * 0.14, 0.26, 0.3), Vector3.ZERO, "plain", dark, 6)
	# the payload box at the back
	k._box(m, Vector3(0.26, 0.08, 0.16), Vector3(0, 0.27, 0.22), "paint", col.darkened(0.1))
	k._box(m, Vector3(0.1, 0.02, 0.04), Vector3(0, 0.32, 0.22), "plain", dark, Vector3.ZERO, false)
	# the arm, folded: turntable, shoulder, upper arm back, forearm forward
	k._cyl(m, 0.07, 0.075, 0.04, Vector3(0, 0.255, -0.06), Vector3.ZERO, "plain", dark, 14)
	k._box(m, Vector3(0.1, 0.08, 0.1), Vector3(0, 0.3, -0.06), "paint", col)
	var sh := Vector3(0, 0.32, -0.06)
	var el := Vector3(0, 0.38, 0.24)
	var wr := Vector3(0, 0.44, -0.12)
	VmCiv._strut(k, m, sh, el, 0.06, 0.05, "paint", col)
	k._cyl(m, 0.035, 0.035, 0.1, el, Vector3(0, 0, PI / 2), "plain", dark, 10)
	k._cyl(m, 0.035, 0.035, 0.1, sh, Vector3(0, 0, PI / 2), "plain", dark, 10)
	VmCiv._strut(k, m, el + Vector3(0.0, 0.02, 0), wr, 0.05, 0.04, "paint", col)
	VmCiv._rod(k, m, sh + Vector3(0.04, 0.02, 0), el + Vector3(0.04, 0.03, 0), 0.008, "plain", dark, 4, false)
	# the sensor head: cameras and a light, the gripper's jaws under it
	k._box(m, Vector3(0.14, 0.08, 0.12), wr + Vector3(0, 0.04, -0.03), "paint", col.darkened(0.15))
	for x: float in [-0.035, 0.035]:
		k._cyl(m, 0.022, 0.022, 0.03, wr + Vector3(x, 0.05, -0.095), Vector3(PI / 2, 0, 0), "glass", null, 10, false)
	VmCiv._lamp(k, m, Vector3(0.04, 0.02, 0.02), wr + Vector3(0, 0.02, -0.095), VmCiv.HEAD)
	k._box(m, Vector3(0.04, 0.03, 0.06), wr + Vector3(0, 0.1, -0.02), "plain", dark)
	for x: float in [-0.025, 0.025]:
		k._box(m, Vector3(0.012, 0.07, 0.03), wr + Vector3(x, -0.03, -0.06), "gunmetal_w", null, Vector3(0.3, 0, 0), false)
	k._team_mark(m, team, Vector3(0.0, 0.237, -0.22), Vector3(0.14, 0.01, 0.08))
