class_name VmHatchback
extends RefCounted
## Hatchback: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## The small family cars, one body each on the same running gear: a five-door
## hatchback, a saloon and an estate, each with where its plates go (which one
## goes by the paint, since the stock keys a parked car by its paint alone).
const HATCH_BODIES := [
	["hatchback", Vector3(0, 0.5, -2.235), Vector3(0, 0.82, 2.13)],
	["saloon", Vector3(0, 0.45, -2.05), Vector3(0, 0.7, 2.035)],
	["estate", Vector3(0, 0.44, -2.035), Vector3(0, 0.7, 1.985)],
]


## A small family car, or `sport`, the hatchback lowered on dark wheels in a
## rally livery.
static func build(k: VehicleModels, rng_seed: int, sport: bool, team := -1) -> void:
	var m := k.root
	var col := VmCiv._paint(rng_seed, 53, false)
	var acc := Color(0.82, 0.81, 0.77)
	var livery := {}
	if sport:
		var liv := [[Color(0.12, 0.2, 0.42), Color(0.82, 0.81, 0.77)], [Color(0.6, 0.12, 0.09), Color(0.82, 0.81, 0.77)],
			[Color(0.78, 0.77, 0.73), Color(0.14, 0.14, 0.15)], [Color(0.13, 0.13, 0.14), Color(0.75, 0.55, 0.12)],
			[Color(0.7, 0.55, 0.14), Color(0.13, 0.13, 0.14)]]
		var lv: Array = liv[absi(hash(rng_seed * 13 + 3)) % liv.size()]
		col = lv[0]
		acc = lv[1]
		livery = {"stripes": acc}
	var dy := -0.045 if sport else 0.0
	var wr := 0.31
	var body: Array = HATCH_BODIES[0] if sport else _hatch_body(col)
	VehiclePhotoBody.add(k, body[0], col, livery, dy)
	k._box(m, Vector3(1.2, 0.16, 3.4), Vector3(0, 0.3 + dy, 0.0), "gunmetal_w")
	k._cyl(m, 0.05, 0.05, 1.3, Vector3(0, 0.31 + dy, 1.34), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	VehicleFittings.exhaust_run(k, m, [Vector3(-0.35, 0.22 + dy, 0.0), Vector3(-0.35, 0.22 + dy, 1.6)], 0.03)
	# (a shade is put up only in a parked car: see _suv)
	if team < 0 and absi(hash([col, 43])) % 4 == 0:
		VehicleEquipment.sunshade(k, m, [Vector3(-0.73, 1.0, -0.74), Vector3(0.73, 1.0, -0.74), Vector3(0.61, 1.38, -0.22), Vector3(-0.61, 1.38, -0.22)], Vector3(0, 1.2, 0.6), VehicleEquipment.SHADES[absi(hash([col, 44])) % VehicleEquipment.SHADES.size()])
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.31, 1.34]:
			if sport:
				k._wheel(m, Vector3(s * 0.765, wr, z), wr, 0.215, "gunmetal_w", Color(0.18, 0.18, 0.18))
			else:
				k._wheel(m, Vector3(s * 0.765, wr, z), wr, 0.205, "steel", Color(0.6, 0.61, 0.6))
	VmCiv._plate(k, m, (body[1] as Vector3) + Vector3(0, dy, 0), false, 0.46)
	VmCiv._plate(k, m, (body[2] as Vector3) + Vector3(0, dy, 0), true, 0.46)
	if sport:
		_hatch_sport(k, acc, dy)


## The roof spoiler, a splitter, side skirts and twin tailpipes (its stripes
## are painted on the body).
static func _hatch_sport(k: VehicleModels, acc: Color, dy: float) -> void:
	var m := k.root
	# spoiler over the hatch on two stays, its end plates
	var sp := Vector3(0, 1.47 + dy, 1.42)
	k._add(m, VehicleModels.loft("civ_hbs_wing", [-0.62, -0.06, 0.62, -0.06, 0.62, 0.16, -0.62, 0.16], [-0.62, -0.06, 0.62, -0.06, 0.62, 0.12, -0.62, 0.12], 0.0, 0.035, 0.012), "car_paint", acc, sp)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.025, 0.08, 0.24), sp + Vector3(s * 0.62, 0.0, 0.05), "car_paint", acc)
		k._box(m, Vector3(0.02, 0.06, 0.04), sp + Vector3(s * 0.3, -0.03, 0.02), "plain_dark", VmCiv.TRIM)
		k._box(m, Vector3(0.05, 0.07, 1.9), Vector3(s * 0.84, 0.27 + dy, 0.0), "plain_dark", VmCiv.TRIM)
	k._box(m, Vector3(1.6, 0.03, 0.12), Vector3(0, 0.27 + dy, -2.08), "plain_dark", VmCiv.TRIM)
	for x: float in [0.35, 0.47]:
		VehicleFittings.exhaust(k, m, Vector3(x, 0.3 + dy, 2.11), Vector3.BACK, 0.1, 0.035, false)


static func _hatch_body(paint: Color) -> Array:
	return HATCH_BODIES[absi(hash([paint, 57])) % HATCH_BODIES.size()]
