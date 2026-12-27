class_name VmSentinel
extends RefCounted
## UCAV Sentinel: one of VmPlane's models (VmPlane.build picks it by key).
## Conventions and shared parts as in VmPlane.


## UCAV Sentinel (Northrop Grumman X-47B): a tailless cranked-kite flying wing.
## A thick lifting body swept back from a sharp nose to a point at the tail,
## the dorsal caret intake behind the nose, the buried exhaust on top at the
## back, cranked outer wings with elevons. Internal bays. Dark grey.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := Color(0.3, 0.32, 0.34)
	var ac_mat := "aircraft"
	var yc := 0.7
	var st := [
		[-5.8, yc, 0.0, 0.0, 0.0],
		[-5.3, yc, 0.27, 0.14, 0.08, 1.4, 1.6],
		[-4.0, yc, 0.96, 0.5, 0.22, 1.4, 1.6],
		[-2.5, yc, 1.76, 0.7, 0.3, 1.4, 1.6],
		[-1.0, yc, 2.55, 0.72, 0.32, 1.4, 1.6],
		[0.4, yc, 3.3, 0.66, 0.3, 1.4, 1.6],
		[2.6, yc, 3.3, 0.5, 0.25, 1.4, 1.6],
		[4.2, yc, 1.65, 0.3, 0.16, 1.5, 1.6],
		[5.8, yc, 0.0, 0.0, 0.0],
	]
	VmPlane.body(k, m, "sen_body", st, ac_mat, c, 28, 34.0)
	# the dorsal intake: a raked hood standing off the hump, its dark mouth
	var ist := [[-3.6, 1.18, 0.5, 0.24, 0.12, 2.6, 2.0, 0.0, -0.6], [-3.2, 1.22, 0.56, 0.26, 0.14, 2.6, 2.0], [-2.0, 1.3, 0.56, 0.24, 0.15, 2.4, 2.0],
		[-0.4, 1.32, 0.32, 0.14, 0.15, 2.2, 2.0], [0.7, 1.3, 0.05, 0.05, 0.1]]
	VmPlane.body(k, m, "sen_hood", ist, ac_mat, c, 18)
	VmPlane.mouth(k, m, "sen_mouth", ist[0], 0.78)
	# the exhaust buried in the upper surface at the back
	var est := [[1.4, 1.12, 0.2, 0.08, 0.1, 2.5, 2.5], [2.4, 1.13, 0.48, 0.13, 0.1, 3.0, 2.5], [3.3, 1.1, 0.55, 0.1, 0.1, 3.5, 2.5]]
	VmPlane.body(k, m, "sen_exh", est, ac_mat, c, 18)
	# (no exhaust glow: the pipe is buried in the upper surface to hide it)
	VmPlane.mouth(k, m, "sen_pipe", est[2], 0.8, 1.0)
	# the cranked outer wings: elevons, the fold line
	var ws := [[Vector3(2.6, yc, 0.0), 2.75, 0.2], [Vector3(6.0, yc + 0.06, 1.72), 1.9, 0.12], [Vector3(9.46, yc + 0.12, 3.4), 1.0, 0.07]]
	VmPlane.surf(k, m, "sen_wing", ws, ac_mat, c, [0.78, 0.74])
	# the outer panels' joints, the elevons' hinge and their split
	VmPlane.wing_lines(k, m, ws, [4.4, 7.4], [0.12, 0.76], 2.75, 9.3, 0.97, c.darkened(0.3), 0.02)
	VmPlane.nav_lights(k, m, Vector3(9.47, yc + 0.12, 3.8), 0.05)
	# body elevons along the inner trailing edges
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 3.1, yc, 2.95)
		var b := Vector3(s * 0.9, yc, 4.95)
		var mid := (a + b) * 0.5
		k._box(m, Vector3(0.012, 0.02, a.distance_to(b)), mid + Vector3(0, 0.12, -0.25), "gunmetal_w", null, Vector3(0, atan2(b.x - a.x, b.z - a.z), 0), false)
	# the sensor window under the nose, belly doors, the hook, antennas
	k._box(m, Vector3(0.3, 0.02, 0.4), Vector3(0, yc - 0.12, -4.4), "glass", null, Vector3(0.1, 0, 0), false)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.012, 0.02, 2.8), Vector3(s * 0.55, yc - 0.31, -0.6), "gunmetal_w", null, Vector3.ZERO, false)
	k._box(m, Vector3(1.1, 0.02, 0.012), Vector3(0, yc - 0.31, -2.0), "gunmetal_w", null, Vector3.ZERO, false)
	k._box(m, Vector3(1.1, 0.02, 0.012), Vector3(0, yc - 0.31, 0.8), "gunmetal_w", null, Vector3.ZERO, false)
	VmPlane.rod(k, m, Vector3(0, yc - 0.15, 3.2), Vector3(0, yc - 0.25, 4.6), 0.04, "gunmetal_w", null, 6)
	VmPlane.antenna(k, m, Vector3(0, yc - 0.32, -3.0), 0.16, true, c.darkened(0.3))
	# flush satcom and GPS patches on the hump, the refuelling probe door
	k._box(m, Vector3(0.7, 0.02, 0.5), Vector3(0, yc + 0.73, -0.9), "paint", c.lightened(0.12), Vector3.ZERO, false)
	k._box(m, Vector3(0.25, 0.02, 0.25), Vector3(0.5, yc + 0.62, 0.6), "paint", c.lightened(0.12), Vector3.ZERO, false)
	k._box(m, Vector3(0.4, 0.02, 0.9), Vector3(1.1, yc + 0.5, -1.9), ac_mat, c.darkened(0.12), Vector3(0, 0, -0.3), false)
	k.gun_tip = k._tip(m, Vector3(0, yc - 0.3, 0.0))
	VmPlane.wing_marks(k, m, team, ws, 7.6, 0.55)
	# the X-47B's low-visibility star-and-bar, dark grey on the grey, on top
	# of the left wing and under the right
	VmPlane.wing_insignia(k, m, ws, 5.0, 0.42, 0.38, VehicleAircraft.INSIGNIA_US, c.darkened(0.4), c.lightened(0.04))
