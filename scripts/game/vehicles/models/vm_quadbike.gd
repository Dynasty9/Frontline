class_name VmQuadbike
extends RefCounted
## Quadbike: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## Quadbike: a Yamaha Grizzly 450 ATV - balloon tyres, the moulded front and
## rear fender bodies with tubular racks on top, a saddle, handlebars with
## the headlight pod, floorboards, a brush guard and the exhaust out back.
static func build(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	var pal := [Color(0.24, 0.32, 0.2), Color(0.45, 0.12, 0.1), Color(0.15, 0.22, 0.36), Color(0.5, 0.45, 0.33), Color(0.13, 0.13, 0.13)]
	var col: Color = pal[absi(hash(rng_seed * 31 + 5)) % pal.size()]
	VehiclePhotoBody.add(k, "quadbike", col)
	# (the body has the pipe in it: its mouth, for the heat over it)
	k.exhaust_at(k.root, Vector3(0.25, 0.56, 1.0), Vector3.BACK)
	for s: float in [-1.0, 1.0]:
		# (an ATV runs on knobbly low-pressure tyres, deep lugs across their
		# crowns, not a road car's fine tread)
		var tread := "road" if k.wreck else "offroad"
		if k.wreck:
			VehicleWheels.pneumatic(k, m, Vector3(s * 0.47, 0.29, -0.62), 0.29, 0.2, "steel", Color(0.45, 0.46, 0.45), tread)
			VehicleWheels.pneumatic(k, m, Vector3(s * 0.455, 0.3, 0.62), 0.3, 0.25, "steel", Color(0.45, 0.46, 0.45), tread)
		else:
			# (an ATV's own rim: see VehicleWheels._atv_wheel)
			VehicleWheels.pneumatic(k, m, Vector3(s * 0.47, 0.29, -0.62), 0.29, 0.2, "steel", Color(0.45, 0.46, 0.45), "atv")
			VehicleWheels.pneumatic(k, m, Vector3(s * 0.455, 0.3, 0.62), 0.3, 0.25, "steel", Color(0.45, 0.46, 0.45), "atv")
	VmCiv._plate(k, m, Vector3(-0.22, 0.66, 1.005), true, 0.2)
