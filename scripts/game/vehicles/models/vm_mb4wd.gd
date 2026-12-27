class_name VmMb4wd
extends RefCounted
## MB 4WD: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## MB 4WD: a boxy three-door off-roader - flat panels with rolled edges, round
## headlights either side of a slotted grille, black arches and bumpers, the
## spare on the tailgate. The plain one has its hard top; the technicals ride
## open with a gun on a pintle over the rear: "lmg" an LIM-85, "at" an SPG-9.
static func build(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var col := VmCiv._paint(rng_seed, 23 + v.length(), v != "")
	var wr := 0.39
	var bar := Color(0.1, 0.1, 0.1)
	VehiclePhotoBody.add(k, "jeep" if v == "" else "jeep_open", col)
	# frame, solid beam axles front and rear, the skid plate, the exhaust along
	# its edge, hung from the frame rail above
	k._box(m, Vector3(0.86, 0.18, 3.7), Vector3(0, 0.5, 0.0), "gunmetal_w")
	for z: float in [-1.22, 1.2]:
		k._cyl(m, 0.06, 0.06, 1.3, Vector3(0, wr, z), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
		k._add(m, Res.sphere(0.13, 10), "gunmetal_w", null, Vector3(0.1, wr, z), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
		for s: float in [-1.0, 1.0]:
			k._wheel(m, Vector3(s * 0.79, wr, z), wr, 0.27, "gunmetal_w", Color(0.25, 0.25, 0.24))
	k._box(m, Vector3(0.7, 0.05, 0.9), Vector3(0, 0.36, -0.5), "gunmetal_w")
	VehicleFittings.exhaust_run(k, m, [Vector3(-0.35, 0.36, -0.6), Vector3(-0.35, 0.36, 1.8)], 0.035, Vector3.ZERO, Vector3.ZERO, Vector2.ZERO, 0.05)
	VehicleFittings.antenna(k, m, Vector3(0.8, 1.06, -1.0), 0.0, Vector3(0, 0.89, 0.15), 0.006, "gunmetal_w", null, "whip")
	VmCiv._plate(k, m, Vector3(0, 0.56, -2.085), false)
	VmCiv._plate(k, m, Vector3(-0.5, 0.85, 2.105), true)
	# the spare wheel on the tailgate
	var spare := Vector3(0.12, 1.02, 2.24)
	VmCiv._spare(k, m, spare, wr, 0.27, Vector3(PI / 2, 0, 0), "gunmetal_w", Color(0.25, 0.25, 0.24))
	VehicleWheels.carrier(k, m, spare, wr, 0.27, Vector3(PI / 2, 0, 0), "hub", Vector3(0.12, 1.02, 2.09))
	# Most owners fit a vinyl cover over the tailgate spare: black, grey, tan
	# or colour-matched, some with a printed band. (The paint picks it, since
	# the stock keys a parked car by its paint alone.)
	var cover := absi(hash([col, 31]))
	if cover % 5 < 3:
		var vinyl: Array[Color] = [Color(0.07, 0.07, 0.07), Color(0.07, 0.07, 0.07), Color(0.28, 0.28, 0.27), Color(0.4, 0.36, 0.28), col.darkened(0.12)]
		var vc := vinyl[(cover >> 3) % vinyl.size()]
		VehicleEquipment.wheel_cover(k, m, spare, wr, 0.27, Vector3(PI / 2, 0, 0), vc, Color(0.78, 0.78, 0.74) if (cover >> 6) % 2 == 0 and vc.v < 0.3 else (null as Variant))
	if v == "":
		return
	# the sport bar the technical's gun is clamped to: a hoop behind the front
	# seats, rails forward to the windscreen frame and back down to the rear
	# corners, a diagonal clamped between the hoop and each rear rail
	var bt := 1.76
	var sport: Array = [[Vector3(-0.72, 1.0, 0.42), Vector3(-0.72, bt, 0.38), Vector3(0.72, bt, 0.38), Vector3(0.72, 1.0, 0.42)]]
	for s: float in [-1.0, 1.0]:
		sport.append([Vector3(s * 0.72, bt, 0.38), Vector3(s * 0.72, bt, -0.44)])
		sport.append([Vector3(s * 0.72, bt, 0.38), Vector3(s * 0.72, bt, 1.4), Vector3(s * 0.72, 1.0, 1.84), 0.035])
		sport.append([Vector3(s * 0.72, 1.45, 0.4), Vector3(s * 0.72, 1.2, 1.7), 0.03])
	VehicleFrames.roll_bar(k, m, sport, 0.04, "plain", bar)
	# The bar is padded where heads and shoulders meet it: thick foam sleeves
	# in black vinyl zipped round the hoop and the rails over the seats (the
	# rear rails' stop short of the gun's cross bar). A wreck's burnt off.
	if not k.wreck:
		var pad := 0.062
		VmCiv._bent(k, m, [Vector3(-0.72, 1.3, 0.405), Vector3(-0.72, bt - 0.12, 0.385), Vector3(-0.6, bt, 0.38), Vector3(0.6, bt, 0.38), Vector3(0.72, bt - 0.12, 0.385), Vector3(0.72, 1.3, 0.405)], pad, "coated", bar.lightened(0.02), 8)
		for s: float in [-1.0, 1.0]:
			VmCiv._rod(k, m, Vector3(s * 0.72, bt, 0.24), Vector3(s * 0.72, bt, -0.36), pad, "coated", bar.lightened(0.02), 8)
			VmCiv._rod(k, m, Vector3(s * 0.72, bt, 0.52), Vector3(s * 0.72, bt, 1.0), pad, "coated", bar.lightened(0.02), 8)
	_mb_gun(k, team, v == "at")


## The technical's pintle on a bar across the sport bar, with the gun.
static func _mb_gun(k: VehicleModels, team: int, at: bool) -> void:
	var m := k.root
	VmCiv._rod(k, m, Vector3(-0.72, 1.76, 1.15), Vector3(0.72, 1.76, 1.15), 0.035, "gunmetal_w", null, 8)
	# ammunition stowed in the back corners, clear of the gunner's feet
	for s: float in [-1.0, 1.0]:
		VehicleFittings.ammo_can(k, m, Vector3(s * 0.58, 0.715, 1.84), VmCiv.OD, Vector3(0, PI / 2, 0), Vector3(0.14, 0.19, 0.3))
	k.turret = k._pivot(m, Vector3(0, 1.94, 1.15))
	var t := k.turret
	# the post clamped to the bar; the recoilless rifle's cradle is the
	# broader one, its cheeks reaching up to the gun's saddle
	VehicleMounts.pedestal(k, m, Vector3(0, 1.76, 1.15), Vector3(0, 1.94, 1.15), t, "gunmetal_w", null, 0.0, Vector2(0.045, 0.05), 0, Vector3(0.063, 0.12, 0.12) if at else Vector3(0.04, 0.1, 0.08), 0.035)
	if at:
		var tip := VmCiv._spg9(k, t, 0.27)
		k.gun_tip = k._tip(t, tip)
		k.mg_tip = k.gun_tip
	else:
		var tip := VmCiv._lmg(k, t, 0.17)
		k.mg_tip = k._tip(t, tip)
		# the gunner on the tub floor behind the bench, the gun at his chest
		k.gunner_floor = {"on": m, "y": 0.62, "area": Rect2(Vector2(-0.5, 1.3), Vector2(1.0, 0.55))}
	VmCiv._team_side(k, team, 0.885, 0.82, -0.1)
