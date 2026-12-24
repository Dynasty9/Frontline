class_name VmGreyhawk
extends RefCounted
## MQ-4A Greyhawk: one of VmPlane's models (VmPlane.build picks it by key).
## Conventions and shared parts as in VmPlane.


## MQ-4A Greyhawk (MQ-9 Reaper with canards): a slender fuselage with the
## bulbous satellite-dish nose, the sensor ball under it, small canards, a
## long straight high-aspect wing, the Y tail (a V-tail over a ventral fin
## guarding the propeller), the rear pusher turboprop with its intakes and
## exhaust stubs. A Paveway on each of its two pylons. NATO.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := VmPlane.NATO.lightened(0.1)
	var ac_mat := "aircraft"
	var st := [
		[-5.45, 0.95, 0.0, 0.0, 0.0],
		[-5.32, 0.95, 0.2, 0.22, 0.2],
		[-5.0, 0.97, 0.34, 0.38, 0.32],
		[-4.4, 1.0, 0.43, 0.55, 0.4],
		[-3.6, 1.0, 0.46, 0.6, 0.42],
		[-2.6, 1.0, 0.46, 0.53, 0.43, 2.2, 2.2],
		[-1.2, 1.0, 0.45, 0.47, 0.44, 2.3, 2.3],
		[0.5, 1.0, 0.44, 0.45, 0.44, 2.3, 2.3],
		[2.0, 1.02, 0.4, 0.42, 0.4],
		[3.4, 1.05, 0.32, 0.33, 0.3],
		[4.5, 1.08, 0.21, 0.22, 0.19],
		[5.0, 1.08, 0.15, 0.15, 0.14],
	]
	VmPlane.body(k, m, "gh_fus", st, ac_mat, c)
	# the dish housing a shade lighter, its joint line
	VmPlane.stripe(k, m, "gh_dome", st, -5.45, -2.9, -0.35, PI + 0.35, ac_mat, c.lightened(0.08), 0.004, 14)
	VmPlane.joints(k, m, "gh", st, [-1.7, 0.4, 2.3, 3.7], ac_mat, c)
	# the sensor ball hanging on its neck under the nose, its windows looking forward
	VehicleEquipment.sensor(k, m, Vector3(0, 0.3, -4.3), Vector3.ONE * 0.54, "paint", Color(0.55, 0.56, 0.55), "ball", Vector3(0.14, 0.12, 0.36))
	# canards, the wing with flaps and ailerons
	VmPlane.surf(k, m, "gh_canard", [[Vector3(0.36, 0.95, -3.4), 0.5, 0.06], [Vector3(1.25, 0.97, -3.2), 0.28, 0.03]], ac_mat, c, [0.65])
	var ws := [[Vector3(0.35, 1.28, -0.75), 1.35, 0.2], [Vector3(4.6, 1.38, -0.55), 0.95, 0.12], [Vector3(10.0, 1.52, -0.3), 0.5, 0.06]]
	VmPlane.surf(k, m, "gh_wing", ws, ac_mat, c, [0.72, 0.72])
	# its joints from above: the spar line, the hinge of the flaps and
	# ailerons, and the breaks between them and between the wing's panels
	VmPlane.wing_lines(k, m, ws, [2.2, 4.6, 7.4], [0.14, 0.7], 0.5, 9.8, 0.97, c.darkened(0.26), 0.02)
	VmPlane.nav_lights(k, m, Vector3(10.0, 1.52, -0.1), 0.05)
	# the Y tail: ruddervators up, the ventral fin down
	VmPlane.surf(k, m, "gh_vtail", [[Vector3(0.12, 1.25, 3.2), 1.05, 0.09], [Vector3(1.8, 2.75, 3.8), 0.55, 0.04]], ac_mat, c, [0.68])
	VmPlane.surf(k, m, "gh_ventral", [[Vector3(0, 0.85, 3.3), 1.0, 0.09], [Vector3(0, -0.25, 3.8), 0.6, 0.04]], ac_mat, c, [0.68], false)
	# the turboprop: dorsal NACA inlet, ventral scoop, exhaust stubs; the prop
	k._box(m, Vector3(0.22, 0.03, 0.5), Vector3(0, 1.46, 1.4), "plain_dark", null, Vector3(0.08, 0, 0), false)
	var sst := [[1.5, 0.6, 0.15, 0.1, 0.12, 2.5, 2.5, 0, 0.5], [2.1, 0.6, 0.17, 0.11, 0.13, 2.5, 2.5], [3.1, 0.66, 0.1, 0.08, 0.08]]
	VmPlane.body(k, m, "gh_scoop", sst, ac_mat, c, 14)
	VmPlane.mouth(k, m, "gh_scoopm", sst[0], 0.7)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.turbine_exhaust(k, m, Vector3(s * 0.25, 1.02, 3.5), Vector3(s * 0.36, 1.0, 3.9), 0.06, 0.06)
	VmPlane.prop(k, m, "gh_prop", Vector3(0, 1.08, 5.2), 1.08, 3, 0.2, 0.15, Vector3.ZERO, true, Color(0.3, 0.31, 0.32))
	# antennas: the satcom blades, the belly whips
	VmPlane.antenna(k, m, Vector3(0, 1.45, -1.0), 0.22, false, c.darkened(0.4))
	VmPlane.antenna(k, m, Vector3(0, 1.44, 0.6), 0.18, false, c.darkened(0.4))
	VmPlane.antenna(k, m, Vector3(0, 0.56, -1.8), 0.2, true, c.darkened(0.4))
	# two pylons, a Paveway on each
	for sd: float in [-1.0, 1.0]:
		var w := VmPlane.surf_at(ws, 2.9)
		var le: Vector3 = w[0]
		var at := Vector3(sd * 2.9, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.42)
		VmPlane.bomb(k, m, VmPlane.pylon(k, m, at, 0.9, 0.18, c, 0.16), 2.4, 0.16, true)
	k.gun_tip = k._tip(m, Vector3(0, 0.3, -4.6))
	VmPlane.wing_marks(k, m, team, ws, 7.6, 0.45)
	# an MQ-9's few markings: the wing's tail code on the V-tail, the serial
	# small on the rear fuselage, the turboprop's exhaust sooting the flanks
	VmPlane.fin_paint(k, m, [[Vector3(0.12, 1.25, 3.2), 1.05, 0.09], [Vector3(1.8, 2.75, 3.8), 0.55, 0.04]], [[VehicleAircraft.lettering("CH", 0.2, "tail"), c.darkened(0.55)]], 3.62, 1.95, true)
	VmPlane.side_text(k, m, st, "40" + VmPlane.number(k, "11", 2, 1, 5), 2.6, 1.0, 0.12, c.darkened(0.55))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(s * 0.3, 1.0, 3.95), Vector3(s, 0, 0), Vector3.BACK, VmPlane.side_skin(st, s)), VehicleAircraft.soot(0.9, 0.16, ac_mat, c), ac_mat)
