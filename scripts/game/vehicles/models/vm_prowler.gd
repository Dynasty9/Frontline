class_name VmProwler
extends RefCounted
## Prowler: Polaris DAGOR: one of VmNato's models (VmNato.build picks it by key).
## Conventions and shared parts as in VmNato.


## DAGOR: a low open chassis on big off-road tyres, a flat bonnet, the tube
## roll cage over two rows of seats and the rear cargo deck with outward
## benches. arm: "" (none), "hmg" (an M2 on a ring mount on the cage, a
## pintle MG for the passenger), "at" (a Titan launcher on the cage mount).
static func build(k: VehicleModels, team: int, arm: String) -> void:
	var cam := VmNato._cam(team)
	var m := k.root
	var wr := 0.46
	var fz := -1.6
	var rz := 1.5
	# --- the chassis tub, belly plate and suspension
	k._add(m, VehicleModels.loft("nato_dagor_tub", [-0.5, -1.95, 0.5, -1.95, 0.5, 2.1, -0.5, 2.1], [-0.6, -2.05, 0.6, -2.05, 0.6, 2.2, -0.6, 2.2], 0.42, 0.78), cam, null, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		for z: Variant in [fz, rz]:
			k._wheel(m, Vector3(s * 0.79, wr, z), wr, 0.32)
			# the long-travel wishbones, each coil-over on the axle's outer side
			var dz: float = 0.18 if z > 0 else -0.18
			VehicleRunningGear.wishbone(k, m, Vector3(s * 0.321, 0.402, z), Vector3(s * 0.679, 0.438, z), Vector3(s * 0.321, 0.678, z), Vector3(s * 0.679, 0.642, z), Vector2(0.12, 0.06), Vector2(0.12, 0.06), Vector3(s * 0.391, 1.025, z + dz), Vector3(s * 0.609, 0.575, z + dz), 0.05)
	# --- the flat bonnet, its fenders and the nose
	var bon := [-2.24, 0.62, -0.92, 0.62, -0.92, 1.1, -2.1, 1.06, -2.26, 0.94]
	k._add(m, VehicleModels.extrude_x("nato_dagor_bonnet", bon, -0.66, 0.66, 0.035), cam, null, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		# each fender sloping down outboard, the front one with a raked lip
		VehicleBody.fender(k, m, Vector3(s * 0.8, 0.98, fz), Vector3(0.36, 0.035, 1.1), s, cam, null, Vector3(0, 0, -s * 0.06))
		VehicleBody.fender(k, m, Vector3(s * 0.8, 0.91, fz - 0.66), Vector3(0.36, 0.035, 0.3), s, cam, null, Vector3(-0.45, 0, -s * 0.06))
		VehicleBody.fender(k, m, Vector3(s * 0.8, 0.98, rz), Vector3(0.36, 0.035, 0.9), s, cam, null, Vector3(0, 0, -s * 0.06))
	VehicleFittings.grille(k, m, Vector3(0, 0.82, -2.3), Vector2(1.0, 0.28), Vector3(0, PI, 0), cam, null, 6, true)
	# tube bumper with the winch, lights each side and on the cage
	VehicleFrames.bull_bar(k, m, [[Vector3(-0.72, 0.6, -2.08), Vector3(-0.85, 0.66, -2.32), Vector3(0.85, 0.66, -2.32), Vector3(0.72, 0.6, -2.08)]], 0.045)
	VehicleEquipment.winch(k, m, Vector3(0, 0.6, -2.3), Vector3(0.42, 0.18, 0.14))
	for s: float in [-1.0, 1.0]:
		VmNato._lamp(k, m, Vector3(s * 0.52, 0.9, -2.3), 0.065, -1.0, false)
		VmNato._shackle(k, m, Vector3(s * 0.35, 0.56, -2.24))
	# --- the cockpit: dash, the cowl, seats, steering wheel
	VehicleCab.dashboard(k, m, Vector3(1.3, 0.24, 0.2), Vector3(0, 1.06, -0.86), cam)
	# the floor the crew stand and climb on, its non-skid coat dark against
	# the paint as an open vehicle's is, the first thing seen from above
	k._box(m, Vector3(1.4, 0.1, 3.0), Vector3(0, 0.82, 0.62), "nonslip", VmNato.NONSKID)
	for x: float in [-0.36, 0.36]:
		VmNato._seat(k, m, Vector3(x, 0.94, -0.3))
		VmNato._seat(k, m, Vector3(x, 0.98, 0.62))
	VmNato._tube(k, m, Vector3(-0.36, 1.05, -0.8), Vector3(-0.36, 1.2, -0.62), 0.025, "gunmetal_w")
	VehicleCab.steering_wheel(k, m, Vector3(-0.36, 1.22, -0.6), 0.17, Vector3(-0.9, 0, 0), "rubber")
	# rear deck: outward-facing benches either side, kit stowed between
	for s: float in [-1.0, 1.0]:
		VehicleCab.bench(k, m, Vector3(s * 0.45, 1.0, 1.62), Vector3(0.4, 0.1, 0.9), Vector3(s, 0, 0), Vector3(-0.03, 0.36, 0.08), "canvas", Color(0.2, 0.21, 0.17))
		k._box(m, Vector3(0.34, 0.32, 0.28), Vector3(s * 0.62, 0.62, 1.95), "gunmetal_w")
	k._bag(m, Vector3(0.36, 0.3, 0.6), Vector3(0, 1.05, 1.4), "canvas", VmNato.BAG)
	VmNato._ammo_can(k, m, Vector3(-0.08, 1.01, 2.0))
	VmNato._ammo_can(k, m, Vector3(0.1, 1.01, 2.0))
	VmNato._jerry(k, m, Vector3(0.82, 0.95, 0.4), Color(0.3, 0.33, 0.22))
	VmNato._jerry(k, m, Vector3(-0.82, 0.95, 0.4), Color(0.3, 0.33, 0.22))
	# the spare wheel upright on the tailgate
	VmNato._spare(k, m, Vector3(0, 1.16, 2.25), 0.44, 0.28, Vector3(PI / 2, 0, 0))
	VehicleWheels.carrier(k, m, Vector3(0, 1.16, 2.25), 0.44, 0.28, Vector3(PI / 2, 0, 0), "cradle", Vector3(0, 0.78, 2.25))
	for s: float in [-1.0, 1.0]:
		VmNato._taillight(k, m, Vector3(s * 0.62, 0.72, 2.24))
	# --- the roll cage: each side's A-pillar bent into the roof rail and on
	# down over the deck to the tail, the B and C posts, side bar and diagonal,
	# then the roof hoops across
	var cr := 0.035
	var ry := 1.8
	var cage := []
	for s: float in [-1.0, 1.0]:
		var x0: float = s * 0.7
		var x1: float = s * 0.68
		cage.append([Vector3(x0, 1.08, -0.92), Vector3(x1, ry, -0.28), Vector3(x1, ry, 1.05), Vector3(x1 * 0.98, 1.32, 2.15), Vector3(x1 * 0.98, 0.8, 2.15)])
		cage.append([Vector3(x1, 0.8, 0.12), Vector3(x1, ry, 0.12)])
		cage.append([Vector3(x1, 0.8, 1.05), Vector3(x1, ry, 1.05)])
		cage.append([Vector3(x1, 1.3, 0.12), Vector3(x1, 1.3, 1.05), cr * 0.8])
		cage.append([Vector3(x1, 0.8, 0.12), Vector3(x1, 1.6, 1.05), cr * 0.7])
	for z: float in [-0.28, 0.12, 1.05]:
		cage.append([Vector3(-0.68, ry, z), Vector3(0.68, ry, z)])
	cage.append([Vector3(-0.67, 1.32, 2.15), Vector3(0.67, 1.32, 2.15)])
	cage.append([Vector3(-0.68, ry, 0.12), Vector3(0.68, ry, 1.05), cr * 0.8])
	VehicleFrames.roll_bar(k, m, cage, cr, cam)
	# the work light bar on the front roof bar, antennas at the back
	var lamp := Color(0.72, 0.72, 0.66)
	VehicleFittings.light_bar(k, m, Vector3(0, ry + 0.05, -0.3), Vector3(0.9, 0.09, 0.08), [lamp, lamp, lamp, lamp], "work", Vector3(0.14, 0.06, 0), -1.0, "gunmetal_w", null)
	VmNato._antenna(k, m, Vector3(-0.66, 1.3, 2.12), 1.8)
	VmNato._team_mark(k, m, team, Vector3(0.67, 0.98, -1.4), Vector3(0.02, 0.06, 0.6))
	VmNato._team_mark(k, m, team, Vector3(-0.67, 0.98, -1.4), Vector3(0.02, 0.06, 0.6))
	if arm == "":
		return
	# the passenger's pintle MG (an M240-class .338) on a swing arm, its can
	# on the left, the side the M240 family feeds from
	var pz := -0.78
	VehicleMounts.pintle(k, m, Vector3(0.6, 1.08, pz), Vector3(0.6, 1.45, pz - 0.1), "gunmetal_w", null, Vector2(0.025, 0.03), Vector2(0.08, 0.13))
	var ptip := VehicleWeapons.mmg(k, m, Vector3(0.6, 1.45, pz - 0.1), Vector3(0.6, 1.46, pz - 1.12), 1.0, -1.0, true, "gunmetal_w", VmNato.STOW)
	# the ring mount on the cage roof, turning whole with the gun: the ring,
	# the carriage bar across its front under the post, the post clamped to
	# the bar; the gunner stands in the ring behind the gun, on the rear seats'
	# floor, turning with it
	var t := k._pivot(m, Vector3(0, ry + 0.02, 0.58))
	k.turret = t
	var bar := -0.34
	VehicleMounts.ring_mount(k, t, Vector3.ZERO, 0.48, 0.03, "gunmetal_w", null, [], t, bar)
	VehicleMounts.pedestal(k, t, Vector3(0, 0, bar), Vector3(0, 0.365, bar), null, "gunmetal_w", null, 0.0, Vector2(0.05, 0.06), 0, Vector3(0.1, 0.3, 0.16), 0.0255)
	if arm == "hmg":
		# the M2 in its cradle on the post's yoke, elevating with its ammo can:
		# the can on its tray bolted out from the cradle on the gun's left, the
		# lid off and the belt rising out of it into the feed, as a gunner
		# rides it on a ring
		var cradle := k._pivot(t, Vector3(0, 0.42, bar))
		k._box(cradle, Vector3(0.15, 0.012, 0.31), Vector3(-0.18, -0.171, 0.08), VehicleWeapons.STEEL, null, Vector3.ZERO, false)
		VehicleFrames.beam(k, cradle, Vector3(-0.05, -0.12, -0.12), Vector3(-0.12, -0.168, 0.02), 0.03, 0.012, VehicleWeapons.STEEL)
		VehicleFrames.beam(k, cradle, Vector3(-0.05, -0.12, 0.2), Vector3(-0.12, -0.168, 0.16), 0.03, 0.012, VehicleWeapons.STEEL)
		var tip := VehicleWeapons.hmg(k, cradle, Vector3.ZERO, Vector3(0, 0, -1.69), 1.0, -1.0, true, "gunmetal_w", VmNato.STOW)
		k.gun_assembly(cradle, tip, [Vector3(0.075, 0.03, 0.4), Vector3(-0.075, 0.03, 0.4)])
		k.mg_tip = k._tip(t, Vector3(0, 0.42, bar) + tip)
		k.gunner_floor = {"on": t, "y": 0.45 - 1.3, "area": Rect2(Vector2(0, bar + 0.4 + 0.3), Vector2.ZERO)}
		# the pintle gun is the second gun, decoration here
	else:
		# Titan launcher: the tube, the sight/command unit, the grip
		var ly := 0.48
		VehicleWeapons.launch_tube(k, t, Vector3(0, ly, -0.25), 0.085, 1.25, "paint", Color(0.33, 0.35, 0.27))
		VehicleMounts.sight(k, t, Vector3(-0.2, ly - 0.02, -0.1), Vector3(0.22, 0.24, 0.42), [Rect2(Vector2(0, 0.02), Vector2(0.14, 0.12))], "gunmetal_w")
		k._box(t, Vector3(0.12, 0.2, 0.12), Vector3(0, ly - 0.2, -0.1), "gunmetal_w")
		k.gun_tip = k._tip(t, Vector3(0, ly, -0.92))
		# two reloads, each in its own launch tube, in a rack on the deck
		for x: float in [-0.12, 0.12]:
			VehicleWeapons.launch_tube(k, m, Vector3(x, 1.12, 1.85), 0.08, 1.2, "paint", Color(0.33, 0.35, 0.27))
	if k.mg_tip == null:
		k.mg_tip = k._tip(m, ptip)
		# the front passenger works it from his seat
		k.gunner_seated = true
