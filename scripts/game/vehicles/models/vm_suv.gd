class_name VmSuv
extends RefCounted
## SUV: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## A five-door SUV: a tall body with roof rails, a sunroof over the front
## seats and black cladding round its sills.
static func build(k: VehicleModels, rng_seed: int, team := -1) -> void:
	var m := k.root
	var col := VmCiv._paint(rng_seed, 61, false)
	var wr := 0.37
	VehiclePhotoBody.add(k, "suv", col)
	k._box(m, Vector3(1.3, 0.16, 4.0), Vector3(0, 0.4, 0.0), "gunmetal_w")
	k._cyl(m, 0.05, 0.05, 1.3, Vector3(0, 0.36, 1.43), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	# (a shade is put up only in a parked car: one being driven shows its
	# dash through the glass, where a shade turned the windscreen to a pale
	# opaque card)
	if team < 0 and absi(hash([col, 43])) % 4 == 0:
		VehicleEquipment.sunshade(k, m, [Vector3(-0.79, 1.22, -0.74), Vector3(0.79, 1.22, -0.74), Vector3(0.68, 1.66, -0.16), Vector3(-0.68, 1.66, -0.16)], Vector3(0, 1.4, 0.5), VehicleEquipment.SHADES[absi(hash([col, 44])) % VehicleEquipment.SHADES.size()])
	# the alloys: silver, but one owner in three ordered them in anthracite (a
	# street of these on one wheel read as stamped from one mould; chosen by
	# the paint, which is the parked car's look, so every SUV of a paint is
	# the same model)
	var rim := Color(0.55, 0.56, 0.56)
	if not k.wreck and absi(hash(VmCiv._paint(rng_seed, 61, false))) % 3 == 0:
		rim = Color(0.17, 0.17, 0.18)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.5, 1.43]:
			k._wheel(m, Vector3(s * 0.835, wr, z), wr, 0.25, "steel", rim)
		VehicleFittings.exhaust(k, m, Vector3(s * 0.56, 0.4, 2.33), Vector3.BACK, 0.1, 0.04, false)
	VmCiv._plate(k, m, Vector3(0, 0.6, -2.565), false, 0.5)
	VmCiv._plate(k, m, Vector3(0, 0.98, 2.345), true, 0.5)
