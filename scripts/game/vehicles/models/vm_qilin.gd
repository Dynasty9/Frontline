class_name VmQilin
extends RefCounted
## Qilin: ST Kinetics LSV Mk II: one of VmCsat's models (VmCsat.build picks it by key).
## Conventions and shared parts as in VmCsat.


## LSV Mk II: a low flat open body on big tyres, the short sloping nose with its
## grille and round lamps, a tubular roll cage over the crew carrying the
## weapon ring, the passengers' bench over the rear engine, the spare wheel and
## jerrycans on the tail. `arm`: "" (unarmed), "mg" (6.5 mm minigun) or "at"
## (Vorona missile launcher).
static func build(k: VehicleModels, team: int, arm: String) -> void:
	var m := k.root
	var c := VmCsat.CAM
	# the belly pan and chassis rails
	k._box(m, Vector3(1.0, 0.14, 4.2), Vector3(0, 0.46, 0.1), "gunmetal_w")
	# the nose over the radiator: a sloping bonnet
	var nose := [
		VmCsat._sec(-2.45, 0.42, 0.5, 0.54, 0.56, 0.57, 0.76, 0.5, 0.84),
		VmCsat._sec(-2.36, 0.46, 0.46, 0.59, 0.52, 0.62, 0.8, 0.55, 0.92),
		VmCsat._sec(-0.95, 0.6, 0.46, 0.7, 0.52, 0.74, 0.88, 0.7, 1.06)]
	k._add(m, VmCsat._hull(nose, "csat_qil_nose", 0.025, -1.0, 0.0), c, null, Vector3.ZERO)
	# a vent in the bonnet before the screen
	var bn := Vector3(0, 1.41, -0.14)
	var bu := Vector3(0, 0.14, 1.41)
	VehicleFittings.grille(k, m, Vector3(0, 1.015, -1.45) + bn.normalized() * 0.025, Vector2(0.7, 0.36), VmCsat._face_rot(bn, bu), c, null, 4)
	# the open crew tub: floor and low side walls, the rear engine deck
	k._box(m, Vector3(1.38, 0.1, 3.3), Vector3(0, 0.55, 0.75), c)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.06, 0.42, 1.6), Vector3(s * 0.69, 0.76, -0.15), c)
	k._add(m, VehicleModels.loft("csat_qil_deck", [-0.72, 0.8, 0.72, 0.8, 0.72, 2.42, -0.72, 2.42], [-0.7, 0.85, 0.7, 0.85, 0.7, 2.36, -0.7, 2.36], 0.5, 0.96, 0.03), c, null, Vector3.ZERO)
	# the dash under the screen frame, the steering wheel, the seats
	VehicleCab.dashboard(k, m, Vector3(1.3, 0.22, 0.3), Vector3(0, 0.98, -0.82), "plain_dark")
	VmCsat._tube(k, m, Vector3(-0.36, 0.85, -0.72), Vector3(-0.36, 1.02, -0.58), 0.025, "gunmetal_w", null, 6, false)
	VehicleCab.steering_wheel(k, m, Vector3(-0.36, 1.04, -0.56), 0.17, Vector3(-1.0, 0, 0), "plain_dark")
	# (crew seats in a light vehicle's Cordura nylon covers, each with its
	# four-point harness; a wreck's stay the canvas that burns away)
	for sx: float in [-0.36, 0.36]:
		VehicleCab.seat(k, m, Vector3(sx, 0.7, -0.15), Vector3(0.44, 0.52, 0.44), Vector3.ZERO, Color(0.24, 0.24, 0.2), "canvas" if k.wreck else "nylon")
		VehicleCloth.harness(k, m, Vector3(sx, 0.7, -0.15), Vector3(0.44, 0.52, 0.44), Vector3.ZERO)
	# the passengers' benches over the engine, back to back, facing out, their
	# backs meeting on the centre line
	for s: float in [-1.0, 1.0]:
		VehicleCab.bench(k, m, Vector3(s * 0.25, 1.0, 1.6), Vector3(0.4, 0.08, 1.2), Vector3(s, 0, 0), Vector3(-0.06, 0.36, 0.05), "canvas", Color(0.24, 0.24, 0.2))
	# fenders: faceted mudguards over the wheels, steps between them
	for s: float in [-1.0, 1.0]:
		for wz: float in [-1.55, 1.5]:
			VmCsat._arch(k, m, s * 0.87, wz, 0.43, 0.38, 0.98, VmCsat.CAM, 0.67)
			k._wheel(m, Vector3(s * 0.86, 0.42, wz), 0.42, 0.3)
		VehicleFrames.step(k, m, Vector3(s * 0.85, 0.62, 0.0), Vector2(1.7, 0.3), Vector3(0, PI / 2, 0), "gunmetal_w")
		k._box(m, Vector3(0.06, 0.2, 1.7), Vector3(s * 0.72, 0.62, 0.0), c)
		# round headlamps behind their guard straps, the tail lights
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.48, 0.74, -2.46), Vector3(0.17, 0.18, 0.08), -1.0, [0.065], Rect2(), "bar", Vector3(0.015, 0.2, 0.1), "round")
		VmCsat._taillight(k, m, Vector3(s * 0.55, 0.85, 2.43))
		# mirrors on the screen frame
		VehicleFittings.mirror(k, m, Vector3(s * 0.82, 1.18, -0.92), Vector2(0.12, 0.14), -s * 0.3, [Vector3(s * 0.72, 1.18, -0.92)])
	# the exhaust's tail pipe out of the right rear, an open end
	VehicleFittings.exhaust_run(k, m, [Vector3(0.62, 0.62, 2.3), Vector3(0.62, 0.62, 2.6)], 0.045)
	# the grille, the bull bar's hoop over it and the bumper tube below
	VehicleFittings.grille(k, m, Vector3(0, 0.7, -2.48), Vector2(0.6, 0.22), Vector3(0, PI, 0), c, null, 4)
	var hoop := [Vector3(-0.32, 0.5, -2.45), Vector3(-0.32, 0.86, -2.6), Vector3(0.32, 0.86, -2.6), Vector3(0.32, 0.5, -2.45)]
	VehicleFrames.bull_bar(k, m, [hoop, [Vector3(-0.66, 0.55, -2.58), Vector3(0.66, 0.55, -2.58), 0.04]], 0.03)
	for s: float in [-1.0, 1.0]:
		VmCsat._tow(k, m, Vector3(s * 0.4, 0.45, -2.42), -1.0)
	# the spare wheel upright on the tail, jerrycans beside it
	VehicleWheels.spare(k, m, Vector3(0, 0.98, 2.56), 0.4, 0.28, Vector3(PI / 2, 0, 0), "gunmetal_w", null, "offroad", Vector3(0, 0.84, 2.376))
	# its carrier bolted to the tail below the hub, rising from the deck's edge
	VehicleWheels.carrier(k, m, Vector3(0, 0.98, 2.56), 0.4, 0.28, Vector3(PI / 2, 0, 0), "hub", Vector3(0, 0.84, 2.376))
	for s: float in [-1.0, 1.0]:
		VmCsat._jerrycan(k, m, Vector3(s * 0.56, 1.2, 2.3), VmCsat.OLIVE, Vector3(0, PI / 2, 0))
	# the roll cage: each side's A-pillar, roof rail and rear stay bent from one
	# tube, the B and C hoops' legs and the cross bars welded to it, the dash
	# bar across the front and a diagonal across the B hoop
	var r := 0.036
	var cage := []
	for s: float in [-1.0, 1.0]:
		cage.append([Vector3(s * 0.68, 1.0, -0.95), Vector3(s * 0.6, 1.66, -0.3), Vector3(s * 0.6, 1.72, 0.55), Vector3(s * 0.6, 1.4, 1.85), Vector3(s * 0.62, 0.96, 2.4)])
		cage.append([Vector3(s * 0.69, 0.96, 0.55), Vector3(s * 0.6, 1.72, 0.55)])
		cage.append([Vector3(s * 0.66, 0.96, 1.85), Vector3(s * 0.6, 1.4, 1.85)])
	cage.append([Vector3(-0.6, 1.66, -0.3), Vector3(0.6, 1.66, -0.3)])
	cage.append([Vector3(-0.6, 1.72, 0.55), Vector3(0.6, 1.72, 0.55)])
	cage.append([Vector3(-0.6, 1.4, 1.85), Vector3(0.6, 1.4, 1.85)])
	cage.append([Vector3(-0.68, 1.04, -0.95), Vector3(0.68, 1.04, -0.95)])
	cage.append([Vector3(-0.6, 1.72, 0.55), Vector3(0.6, 0.96, 0.55), r * 0.8])
	VehicleFrames.roll_bar(k, m, cage, r, c)
	# braces from the B hoop's feet up toward the rear rails
	for s: float in [-1.0, 1.0]:
		VmCsat._tube(k, m, Vector3(s * 0.69, 0.96, 0.55), Vector3(s * 0.62, 1.42, 1.1), r * 0.8, c)
	# the weapon ring on the cage over the gunner's station, braced out to the
	# cage's sides; an armed Qilin's gun rides it on a carriage
	var rc := Vector3(0, 1.72, 0.12)
	var t: Node3D = k._pivot(m, rc + Vector3(0, 0.02, 0)) if arm != "" else null
	VehicleMounts.ring_mount(k, m, rc, 0.36, 0.03, "gunmetal_w", null, [Vector3(-0.6, 1.7, 0.12), Vector3(0.6, 1.7, 0.12)], t)
	VmCsat._antenna(k, m, Vector3(-0.6, 1.4, 1.85), 1.8)
	k._team_mark(m, team, Vector3(0.725, 0.82, -0.5), Vector3(0.03, 0.16, 0.5))
	k._team_mark(m, team, Vector3(-0.725, 0.82, -0.5), Vector3(0.03, 0.16, 0.5))
	if arm == "":
		return
	k.turret = t
	# the gun's post on the carriage, its cradle on top
	VehicleMounts.pedestal(k, t, Vector3.ZERO, Vector3(0, 0.365, 0), null, "gunmetal_w", null, 0.0, Vector2(0.05, 0.06), 0)
	VehicleMounts.mantlet(k, t, Vector3(0.12, 0.1, 0.2), Vector3(0, 0.34, 0), "gunmetal_w")
	if arm == "mg":
		# the minigun on its cradle; its box open on a shelf off the post's
		# left, under the feeder, the chute dropping into it
		var gy := 0.42
		# (laid about the barrels' rear, where the gun always pivoted)
		var g := k._pivot(t, Vector3(0, gy, -0.25))
		var h := k._pivot(g, Vector3(0, 0, 0.12))
		VmCsat._minigun(k, h, 0.65)
		k._fold(h)
		k.gun_assembly(g, Vector3(0, 0, -0.65))
		VmCsat._plate(k, t, Vector3(-0.04, -0.02, 0.2), Vector3(-0.5, -0.02, 0.2), 0.1, 0.025, "gunmetal_w", null, Vector3.BACK)
		VehicleFittings.ammo_can(k, t, Vector3(-0.4, 0.12, 0.2), VmCsat.OLIVE, Vector3.ZERO, Vector3(0.2, 0.26, 0.34), true)
		k.mg_tip = k._tip(t, Vector3(0, gy, -0.9))
	else:
		# the Vorona: a fat launch tube on a cradle, the thermal sight beside it
		var gy := 0.48
		VehicleMounts.mantlet(k, t, Vector3(0.1, 0.16, 0.3), Vector3(0, gy - 0.08, 0.0), "gunmetal_w")
		VehicleWeapons.launch_tube(k, t, Vector3(0, gy + 0.04, -0.15), 0.1, 1.3, "paint", VmCsat.OLIVE)
		# the thermal sight looks out through one big objective, 11 cm across
		VehicleEquipment.sensor(k, t, Vector3(0.22, gy + 0.02, -0.1), Vector3(0.2, 0.2, 0.3), "paint", VmCsat.OLIVE.darkened(0.1), "box", Vector3.ZERO, 1, Vector3.ZERO, 0.055)
		k._box(t, Vector3(0.05, 0.12, 0.12), Vector3(0.12, gy - 0.1, 0.25), "gunmetal_w")
		k.gun_tip = k._tip(t, Vector3(0, gy + 0.04, -0.85))
		k.mg_tip = k.gun_tip
