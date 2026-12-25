class_name VmTractor
extends RefCounted
## Tractor: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## Tractor: a Zetor 8011/8811-style farm tractor - the long red bonnet with a
## grille and weights in front, small front wheels on a beam axle, the big
## rear wheels with deep chevron treads under wide mudguards, the glazed
## safety cab with its white roof, the exhaust stack, the three-point hitch.
static func build(k: VehicleModels) -> void:
	var m := k.root
	var red := Color(0.55, 0.13, 0.1)
	var zf := -1.55
	var zr := 0.85
	var rr := 0.75
	var ry := 0.81
	var fr := 0.44
	var fy := 0.46
	VehiclePhotoBody.add(k, "tractor", Color.WHITE)
	# (the body has the pipe in it: its mouth, for the heat over it)
	k.exhaust_at(k.root, Vector3(0.22, 2.83, -0.62), Vector3.UP)
	# wheels: small fronts, big rears with chevron lugs
	for s: float in [-1.0, 1.0]:
		k._wheel(m, Vector3(s * 0.72, fy, zf), fr, 0.2, "paint", red)
		var w := k._wheel(m, Vector3(s * 0.84, ry, zr), rr, 0.44, "paint", red)
		for i in 22:
			var a := TAU * i / 22.0
			for side: float in [-1.0, 1.0]:
				var lug: Variant = k._add(w, Res.box(Vector3(0.24, 0.05, 0.07)), "rubber", null, Vector3(side * 0.11, sin(a) * (rr + 0.01), cos(a) * (rr + 0.01)))
				k._turn(lug, Basis(Vector3.RIGHT, -a) * Basis(Vector3.UP, side * 0.45))
		VmCiv._lamp(k, m, Vector3(0.08, 0.12, 0.05), Vector3(s * 1.0, 1.15, zr + 0.88), VmCiv.TAIL)
	VmCiv._plate(k, m, Vector3(0, 1.3, 1.26), true, 0.34)
