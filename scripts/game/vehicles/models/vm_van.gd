class_name VmVan
extends RefCounted
## Van: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## A long high-roofed van. "transport" a minibus, glazed all along;
## "ambulance" and "services" the panel van, its sides closed.
static func build(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var amb := v == "ambulance"
	var srv := v == "services"
	var col := Color(0.8, 0.79, 0.76) if amb else (Color(0.72, 0.44, 0.15) if srv else VmCiv._paint(rng_seed, 41, false))
	var wr := 0.35
	var livery := {}
	if amb:
		livery = {"band": Color(0.62, 0.1, 0.08), "band_at": Vector3(1.0, 1.18, -1.95)}
	elif srv:
		livery = {"band": Color(0.82, 0.82, 0.78), "band_at": Vector3(1.03, 1.15, -1.95)}
	VehiclePhotoBody.add(k, "van", col, livery, 0.0, amb or srv)
	k._box(m, Vector3(1.1, 0.2, 5.3), Vector3(0, 0.42, 0.0), "gunmetal_w")
	k._cyl(m, 0.06, 0.06, 1.4, Vector3(0, wr, 1.69), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	k._add(m, Res.sphere(0.14, 10), "gunmetal_w", null, Vector3(0.0, wr, 1.69), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	# the exhaust under the floor, its end open behind the rear axle
	VehicleFittings.exhaust_run(k, m, [Vector3(-0.5, 0.3, 0.9), Vector3(-0.5, 0.3, 2.9)], 0.035)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.98, 1.69]:
			k._wheel(m, Vector3(s * 0.85, wr, z), wr, 0.235, "steel", Color(0.5, 0.51, 0.5))
	VmCiv._plate(k, m, Vector3(0, 0.62, -3.05), false)
	VmCiv._plate(k, m, Vector3(0, 0.75, 2.995), true)
	match v:
		"ambulance":
			_van_ambulance(k)
		"services":
			_van_services(k)
		_:
			k._team_mark(m, team, Vector3(1.0, 1.0, 1.2), Vector3(0.02, 0.2, 0.5))
			k._team_mark(m, team, Vector3(-1.0, 1.0, 1.2), Vector3(0.02, 0.2, 0.5))


## Red crosses, a light bar over the cab and beacons at the back (the red band
## is painted on the body).
static func _van_ambulance(k: VehicleModels) -> void:
	var m := k.root
	var red := Color(0.62, 0.1, 0.08)
	for s: float in [-1.0, 1.0]:
		VehicleMarkings.cross(k, m, Vector3(s * 0.985, 1.72, 0.55), Vector2(0.42, 0.42), Vector3(0, s * PI / 2, 0), null, red, 1.0, 0.31, 0.012, "paint", false, false)
		# a red beacon on each back corner of the roof
		VehicleFittings.light_bar(k, m, Vector3(s * 0.8, 2.5, 2.8), Vector3.ZERO, [red], "beacon", Vector3(0.07, 0.1, 0.065))
	# the big cross on the roof
	VehicleMarkings.cross(k, m, Vector3(0, 2.535, 0.8), Vector2(0.84, 0.84), Vector3(-PI / 2, 0, 0), null, red, 1.0, 0.3, 0.012, "paint", false, false)
	# light bar: red lenses either side of white
	VehicleFittings.light_bar(k, m, Vector3(0, 2.57, -0.75), Vector3(1.5, 0.1, 0.28), [red, red, Color(0.9, 0.9, 0.86), red, red], "emergency", Vector3(0.26, 0.09, 0.24), -1.0, "plain", Color(0.22, 0.22, 0.22))


## A ladder on the roof rack, a beacon, chevrons on the rear doors (the white
## band is painted on the body).
static func _van_services(k: VehicleModels) -> void:
	var m := k.root
	var al := Color(0.55, 0.56, 0.55)
	# the roof rack: rails on four feet a side, five cross bars clamped on them
	VehicleCargo.roof_rack(k, m, Vector3(0, 2.51, 1.0), Vector3(1.56, 0.2, 3.5), 4, 5, "paint", al)
	# the ladder
	for x: float in [-0.2, 0.2]:
		k._box(m, Vector3(0.05, 0.06, 3.2), Vector3(x, 2.775, 1.05), "steel", Color(0.7, 0.7, 0.68))
	for i in 10:
		k._box(m, Vector3(0.4, 0.025, 0.03), Vector3(0, 2.775, -0.4 + i * 0.32), "steel", Color(0.7, 0.7, 0.68), Vector3.ZERO, false)
	# amber beacon on its bar over the cab
	VehicleFittings.light_bar(k, m, Vector3(0, 2.55, -0.85), Vector3(0.6, 0.06, 0.2), [VmCiv.AMBER], "beacon", Vector3(0.09, 0.12, 0.08), -1.0, "plain_dark", VmCiv.TRIM)
	# red and white chevrons on the lower rear doors
	for i in 6:
		var x := -0.75 + i * 0.3
		var cc := Color(0.62, 0.1, 0.08) if i % 2 == 0 else Color(0.85, 0.85, 0.8)
		k._box(m, Vector3(0.16, 0.5, 0.012), Vector3(x, 1.12, 2.985), "paint", cc, Vector3(0, 0, 0.7 if x < 0.0 else -0.7), false)
