class_name VmRotaryDrones
extends RefCounted
## rotary drones: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## A drone's propeller at pos (radius r, nb blades) on k.rotors: the spinner
## stays, the blades sit in "Blades" (shown slow), a "Blur" disc (fast).
static func _prop(k: VehicleModels, p: Node3D, pos: Vector3, r: float, nb := 2, phase := 0.0, col := Color(0.11, 0.11, 0.11)) -> Node3D:
	var rp := k._pivot(p, pos)
	var bl := k._pivot(rp, Vector3.ZERO)
	bl.name = "Blades"
	k._cyl(rp, r * 0.1, r * 0.14, r * 0.14, Vector3(0, r * 0.05, 0), Vector3.ZERO, "gunmetal_w", null, 8)
	# Moulded composite blades, as a small multirotor's are: steep and narrow
	# at the hub, widest a third of the way out, twisting flatter to a slim
	# rounded-off tip (flat boards read as planks). One cached aerofoil per
	# prop size, a coarse section at this scale, turned round the hub for
	# each blade; it pulls up the rotor's y. (Wrecks keep the old blades.)
	var prof := [0.0, r * 0.13, 0.35, r * 0.21, 0.75, r * 0.16, 1.0, r * 0.07]
	var foil := [0.0, 0.0, 0.3, 1.0, 1.0, 0.12]
	var blade := VehiclePropellers.blade("", Vector3(0, -1, 0), r * 0.1, r, prof, 0.62, 0.2, 0.12, 1.0, foil)
	for i in nb:
		if k.wreck:
			var bs := Basis.from_euler(Vector3(0, phase + TAU * float(i) / float(nb), 0))
			VmHeli._rbox(k, bl, bs, Vector3(r * 0.17, r * 0.045, r * 0.55), Vector3(0, r * 0.07, r * 0.36), "plain", col, Vector3(0, 0, 0.3))
			VmHeli._rbox(k, bl, bs, Vector3(r * 0.13, r * 0.04, r * 0.36), Vector3(r * 0.015, r * 0.07, r * 0.8), "plain", col, Vector3(0, 0.08, 0.22))
			continue
		k._add(bl, blade, "plain", col, Vector3(0, r * 0.07, 0), Vector3(-PI / 2, phase + TAU * float(i) / float(nb), 0))
	if not k.burnt:
		# (a propeller's disc, in the blades' own plastic: broad blades on a
		# small circle fill more of it than a rotor's, and one shared material
		# per count and colour needs no per-object values)
		VehiclePropellers.blur_disc(rp, Vector2(r, r) * 2.0, VehiclePropellers.disc_material(nb, 0.12, col), PlaneMesh.FACE_Y, Vector3(0, r * 0.08, 0))
	k.rotors.append(rp)
	return rp


## AR-2 Darter: a palm-sized quadcopter, 0.9 m across - a small fuselage on
## an X of arms, each rotor inside its guard ring, a camera on a gimbal under
## the nose, two little skids.
static func darter(k: VehicleModels, team: int) -> void:
	var m := k.root
	var mat := "aircraft"
	var col: Color = Color(0.36, 0.37, 0.32) if team != 1 else VmHeli.CSAT_SAND
	var dark := Color(0.08, 0.08, 0.08)
	var h := VmHeli.Hull.new([
		[-0.19, 0.2, 0.05, 0.025, 0.03],
		[-0.13, 0.2, 0.1, 0.055, 0.05],
		[0.1, 0.205, 0.11, 0.06, 0.05],
		[0.18, 0.21, 0.07, 0.04, 0.035],
	], 10, 2.4)
	VmHeli._hull(k, m, h, "heli_da_body", mat, col)
	VmHeli._patch(k, m, h, "heli_da_stripe", -0.19, -0.13, 1.2, 3.8, "plain", dark, 0.003, 0.01, 1.0)
	k._box(m, Vector3(0.1, 0.028, 0.15), Vector3(0, 0.27, 0.03), "plain", Color(0.15, 0.15, 0.15))
	VmHeli._tube(k, m, Vector3(0.03, 0.28, 0.12), Vector3(0.03, 0.36, 0.15), 0.004, "gunmetal_w", null, 4)
	# the X of arms, a motor and guard ring at each end
	var order := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in 4:
		var d: Vector2 = order[i]
		var mp := Vector3(d.x * 0.29, 0.22, d.y * 0.29)
		var ab := Vector3(d.x * 0.06, 0.215, d.y * 0.06)
		VmHeli._tube(k, m, ab, mp, 0.016, mat, col, 6)
		k._box(m, Vector3(0.05, 0.02, 0.24), (ab + mp) * 0.5 + Vector3(0, -0.012, 0), mat, col, Vector3(0, atan2(d.x, d.y), 0))
		k._cyl(m, 0.03, 0.03, 0.05, mp + Vector3(0, 0.015, 0), Vector3.ZERO, "gunmetal_w", null, 10)
		k._add(m, Res.torus(0.17, 0.19), mat, col, mp + Vector3(0, 0.05, 0))
		for j in 3:
			var a := atan2(d.y, d.x) + PI + (float(j) - 1.0) * 0.9
			var e := mp + Vector3(cos(a) * 0.17, 0.045, sin(a) * 0.17)
			VmHeli._tube(k, m, mp + Vector3(0, 0.02, 0), e, 0.006, mat, col, 4)
		# lights under the motors: red on the left and green on the right up
		# front, white aft
		if d.y > 0.0:
			VehicleFittings.marker(k, m, mp + Vector3(0, -0.018, 0), Vector3(0.02, 0.012, 0.02), 0.0, Color(0.8, 0.8, 0.75))
		else:
			VehicleFittings.nav_light(k, m, mp + Vector3(0, -0.018, 0), Vector3(0.02, 0.012, 0.02), d.x)
		_prop(k, m, mp + Vector3(0, 0.05, 0), 0.155, 2, float(i) * 0.7)
	# the camera on its gimbal under the nose
	k._box(m, Vector3(0.05, 0.03, 0.04), Vector3(0, 0.15, -0.12), "gunmetal_w")
	k._add(m, Res.sphere(0.036, 10), "plain", Color(0.15, 0.15, 0.15), Vector3(0, 0.12, -0.13))
	k._cyl(m, 0.018, 0.018, 0.01, Vector3(0, 0.12, -0.165), Vector3(PI / 2, 0, 0), "glass", null, 10, false)
	# skids
	for s: float in [-1.0, 1.0]:
		VmHeli._tube(k, m, Vector3(s * 0.06, 0.16, -0.06), Vector3(s * 0.12, 0.012, -0.08), 0.006, "gunmetal_w", null, 4)
		VmHeli._tube(k, m, Vector3(s * 0.06, 0.16, 0.08), Vector3(s * 0.12, 0.012, 0.1), 0.006, "gunmetal_w", null, 4)
		VehicleAircraft.skid_runner(k, m, [Vector3(s * 0.12, 0.012, -0.16), Vector3(s * 0.12, 0.012, 0.16)], [], 0.008, "rubber")


## A hexacopter, about 1.5 m across: a round hub with a dome over the
## electronics, six carbon arms with a motor and two-blade prop at each end,
## two skids. demining: white, with a rack of demolition charges and a
## ground-scanning sensor under it; else (utility) a cargo box slung under.
static func hexa(k: VehicleModels, team: int, demining: bool) -> void:
	var m := k.root
	var mat := "aircraft"
	var col: Color = Color(0.26, 0.27, 0.27) if team != 1 else VmHeli.CSAT_SAND
	if demining:
		col = Color(0.8, 0.8, 0.76)
	var dark := Color(0.08, 0.08, 0.08)
	var carbon := Color(0.12, 0.12, 0.12)
	# the hub: a hexagonal frame, the dome, the battery under it
	k._cyl(m, 0.2, 0.2, 0.025, Vector3(0, 0.3, 0), Vector3.ZERO, "plain", carbon, 6)
	k._cyl(m, 0.2, 0.2, 0.025, Vector3(0, 0.38, 0), Vector3.ZERO, "plain", carbon, 6)
	k._cyl(m, 0.15, 0.17, 0.06, Vector3(0, 0.34, 0), Vector3.ZERO, mat, col, 12)
	k._add(m, Res.dome(0.16, 14), mat, col, Vector3(0, 0.39, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
	k._box(m, Vector3(0.14, 0.06, 0.24), Vector3(0, 0.26, 0), "plain", Color(0.18, 0.18, 0.18))
	VmHeli._tube(k, m, Vector3(0, 0.49, 0.03), Vector3(0, 0.58, 0.03), 0.006, "gunmetal_w", null, 4)
	k._cyl(m, 0.04, 0.04, 0.015, Vector3(0, 0.585, 0.03), Vector3.ZERO, "plain", Color(0.2, 0.2, 0.2), 10)
	# six arms, alternately turning props, orientation colours on the front pair
	for i in 6:
		var a := PI / 6 + float(i) * PI / 3
		var d := Vector3(sin(a), 0, -cos(a))
		var mp := d * 0.56 + Vector3(0, 0.34, 0)
		VmHeli._tube(k, m, d * 0.15 + Vector3(0, 0.34, 0), mp, 0.016, "plain", carbon, 8)
		k._box(m, Vector3(0.05, 0.035, 0.06), d * 0.17 + Vector3(0, 0.34, 0), "plain", carbon, Vector3(0, atan2(d.x, d.z), 0))
		var front := i == 0 or i == 5
		k._cyl(m, 0.04, 0.042, 0.06, mp + Vector3(0, 0.03, 0), Vector3.ZERO, "plain", Color(0.62, 0.2, 0.1) if front else Color(0.16, 0.16, 0.16), 12)
		k._box(m, Vector3(0.06, 0.02, 0.06), mp + Vector3(0, -0.005, 0), mat, col)
		_prop(k, m, mp + Vector3(0, 0.065, 0), 0.21, 2, float(i) * 0.9)
	# skids on two legs each
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.1, 0.1]:
			VmHeli._tube(k, m, Vector3(s * 0.09, 0.29, z), Vector3(s * 0.22, 0.015, z * 1.6), 0.008, "plain", carbon, 6)
		VehicleAircraft.skid_runner(k, m, [Vector3(s * 0.22, 0.015, -0.24), Vector3(s * 0.22, 0.015, 0.24)], [], 0.011, "plain", carbon)
	if demining:
		# a rack of four demolition charges and the ground-scanning sensor
		k._box(m, Vector3(0.3, 0.02, 0.3), Vector3(0, 0.215, 0), "gunmetal_w")
		for i in 4:
			var cx := -0.08 if i % 2 == 0 else 0.08
			var cz := -0.08 if i < 2 else 0.08
			k._cyl(m, 0.045, 0.045, 0.13, Vector3(cx, 0.14, cz), Vector3.ZERO, "paint", Color(0.72, 0.38, 0.1), 10)
			k._cyl(m, 0.025, 0.025, 0.03, Vector3(cx, 0.06, cz), Vector3.ZERO, "plain", dark, 8)
		k._box(m, Vector3(0.05, 0.05, 0.2), Vector3(0, 0.27, -0.19), "gunmetal_w")
		k._box(m, Vector3(0.12, 0.03, 0.12), Vector3(0, 0.235, -0.33), mat, col)
		k._add(m, Res.sphere(0.035, 10), "plain", Color(0.15, 0.15, 0.15), Vector3(0, 0.2, -0.33))
		k._cyl(m, 0.016, 0.016, 0.01, Vector3(0, 0.2, -0.366), Vector3(PI / 2, 0, 0), "glass", null, 8, false)
		k._box(m, Vector3(0.05, 0.022, 0.08), Vector3(0.1, 0.4, 0.1), "plain", Color(0.15, 0.3, 0.55))
	else:
		# the cargo box on its release hook
		k._box(m, Vector3(0.05, 0.06, 0.05), Vector3(0, 0.205, 0), "gunmetal_w")
		k._box(m, Vector3(0.3, 0.17, 0.34), Vector3(0, 0.1, 0), "canvas", Color(0.36, 0.36, 0.26))
		for x: float in [-0.08, 0.08]:
			k._box(m, Vector3(0.03, 0.175, 0.345), Vector3(x, 0.1, 0), "plain", Color(0.15, 0.15, 0.13))
		k._box(m, Vector3(0.1, 0.06, 0.005), Vector3(0, 0.12, -0.172), "plain", Color(0.8, 0.78, 0.7), Vector3.ZERO, false)
		k._add(m, Res.sphere(0.03, 8), "plain", Color(0.15, 0.15, 0.15), Vector3(0, 0.29, -0.15))
