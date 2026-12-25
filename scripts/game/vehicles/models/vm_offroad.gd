class_name VmOffroad
extends RefCounted
## Offroad: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## Offroad: a Mitsubishi L200-style two-door pickup with an Audi Q7-ish face -
## the tall single-frame grille, swept headlights, flared arches - a single cab
## and a long open bed. Variants: "" plain, "hmg" an M2 on a pedestal with a
## gunner's shield, "at" an SPG-9 on a tripod, "repair" a workshop bed.
static func build(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var col := VmCiv._paint(rng_seed, 11 + v.length(), v != "")
	var zf := -1.58
	var zr := 1.42
	var wr := 0.38
	# the wheels: the trim's silver alloys, but about one pickup in three (and
	# more of the fighters') on the base model's black-painted steel wheels,
	# so a row of them isn't stamped from one mould; a wreck's stay silver
	# (a parked one's chosen by its paint, its look, so each look is one model)
	var rim_mat := "steel"
	var rim := Color(0.6, 0.61, 0.6)
	var rim_pick := absi(hash(rng_seed * 23 + 9)) if v != "" else absi(hash(VmCiv._paint(rng_seed, 11, false)))
	if not k.wreck and rim_pick % (2 if v != "" else 3) == 0:
		rim_mat = "gunmetal_w"
		rim = Color(0.12, 0.12, 0.12)
	# the body with its cab, bed and bumpers, modelled whole
	VehiclePhotoBody.add(k, "ranch_pickup", col)
	# ladder frame, axle and diff, the exhaust tucked up under the frame rail,
	# out past the rear bumper
	k._box(m, Vector3(0.9, 0.2, 4.5), Vector3(0, 0.46, 0.05), "gunmetal_w")
	k._cyl(m, 0.06, 0.06, 1.3, Vector3(0, wr, zr), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	k._add(m, Res.sphere(0.14, 10), "gunmetal_w", null, Vector3(0.08, wr, zr), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	k._box(m, Vector3(0.7, 0.12, 0.5), Vector3(0, 0.32, zf), "gunmetal_w")
	VehicleFittings.exhaust_run(k, m, [Vector3(0.38, 0.33, 0.15), Vector3(0.38, 0.33, 2.34)], 0.035, Vector3.ZERO, Vector3.ZERO, Vector2(0.12, 0.045))
	for s: float in [-1.0, 1.0]:
		for z: float in [zf, zr]:
			k._wheel(m, Vector3(s * 0.765, wr, z), wr, 0.27, rim_mat, rim)
	# a parked one's sun shade up behind the windscreen, on some (by paint;
	# a pickup being driven has none up)
	if v == "" and team < 0 and absi(hash([col, 43])) % 4 == 0:
		VehicleEquipment.sunshade(k, m, [Vector3(-0.76, 1.26, -0.95), Vector3(0.76, 1.26, -0.95), Vector3(0.68, 1.72, -0.38), Vector3(-0.68, 1.72, -0.38)], Vector3(0, 1.5, -0.2), VehicleEquipment.SHADES[absi(hash([col, 44])) % VehicleEquipment.SHADES.size()])
	VmCiv._plate(k, m, Vector3(0, 0.56, -2.61), false, 0.46)
	VmCiv._plate(k, m, Vector3(0, 0.6, 2.53), true, 0.42)
	VehicleFittings.antenna(k, m, Vector3(0.84, 1.2, -0.88), 0.0, Vector3(0, 0.9, 0.13), 0.006, "gunmetal_w", null, "whip")
	# Some owners snap a soft tonneau over the empty bed, on the rails and two
	# bows (the paint picks it, as the stock keys a parked pickup): black
	# vinyl when new, a few summers on a charcoal the sun has dulled. It is
	# matt, a rubbery leather-grain vinyl with only a soft sheen (in the
	# glossy coating, a mid grey, it mirrored the sky as a blank pale card
	# over half the truck from above).
	if v == "" and absi(hash([col, 37])) % 5 < 2:
		VehicleEquipment.bed_cover(k, m, Vector3(0, 1.262, 1.42), Vector2(1.8, 2.14), 2, Color(0.07, 0.07, 0.068) if absi(hash([col, 37])) % 5 == 0 else Color(0.13, 0.13, 0.125), "rubber")
	elif v == "" and not k.wreck and absi(hash([col, 37])) % 5 == 2:
		# or a load roped down in the bed under a tarp: a blue polythene one
		# from the hardware shop, glossy and smooth, or an old army drab in
		# cotton duck
		var poly := absi(hash([col, 38])) % 3 != 0
		VehicleCloth.load_cover(k, Vector3(0, 0.94, 1.72), Vector3(1.3, 0.42, 1.2), Color(0.15, 0.29, 0.52) if poly else Color(0.3, 0.32, 0.23), false, "coated" if poly else "canvas_white")
	match v:
		"hmg":
			_off_hmg(k, team)
		"at":
			_off_at(k, team)
		"repair":
			_off_repair(k, team)


## An M2 on a tall pedestal in the bed, its bore half a metre over the cab
## roof so it fires forward over the cab, behind a gunner's shield; the
## gunner on the bed floor behind it, the grips at his chest. The kit is in
## the bed's back corners, clear of where he stands.
static func _off_hmg(k: VehicleModels, team: int) -> void:
	var m := k.root
	var floor_y := 0.945
	var base := Vector3(0, floor_y, 1.35)
	var pivot := Vector3(0, 1.94, 1.35)
	for i in 2:
		VehicleFittings.ammo_can(k, m, Vector3(-0.6, floor_y + 0.095 + i * 0.19, 2.25), VmCiv.OD, Vector3(0, PI / 2, 0), Vector3(0.14, 0.19, 0.3))
	VehicleCargo.crate_stack(k, m, Vector3(0.58, floor_y, 2.24), Vector3(0.38, 0.25, 0.3), Vector3i.ONE, "wood")
	_bed_guard(k, 0.6, 2.06)
	k.turret = k._pivot(m, pivot)
	var t := k.turret
	# the pintle post braced on its bolted plate, the swivel and cradle on top
	VehicleMounts.pedestal(k, m, base, pivot, t, "gunmetal_w", null, 0.46, Vector2(0.048, 0.056))
	var tip := VmCiv._m2(k, t, 0.36)
	k.mg_tip = k._tip(t, tip)
	# the shield: a plate with the barrel's slot, wings wrapped back, a vision slit
	VehicleMounts.gun_shield(k, t, Vector3(0, 0.388, -0.42), Vector2(0.62, 0.46), "paint", Color(0.2, 0.21, 0.19), 0.1, Vector2(0.2, -0.45), Vector2(0.11, 0.17), 0.02)
	k.gunner_floor = {"on": m, "y": floor_y, "area": Rect2(Vector2(-0.6, 0.62), Vector2(1.2, 1.68))}
	VmCiv._team_side(k, team)


## An SPG-9 on its tripod in the bed.
static func _off_at(k: VehicleModels, team: int) -> void:
	var m := k.root
	var top := Vector3(0, 1.7, 1.45)
	for a: float in [0.0, 2.2, -2.2]:
		var foot := Vector3(sin(a) * 0.62, 0.945, 1.45 + cos(a) * 0.55)
		VmCiv._rod(k, m, top + Vector3(0, -0.08, 0), foot, 0.028, "paint", VmCiv.OD)
		k._box(m, Vector3(0.1, 0.02, 0.1), foot, "gunmetal_w")
	k._cyl(m, 0.06, 0.07, 0.14, top + Vector3(0, -0.06, 0), Vector3.ZERO, "paint", VmCiv.OD, 10)
	# crates of rounds in the bed, the one by the tailgate strapped down
	VehicleCargo.crate_stack(k, m, Vector3(-0.35, 0.945, 2.25), Vector3(0.7, 0.24, 0.3), Vector3i.ONE, "wood_dark", null, 0.0, [0.0])
	VehicleCargo.crate_stack(k, m, Vector3(-0.35, 0.945, 0.7), Vector3(0.7, 0.24, 0.3), Vector3i.ONE, "wood_dark")
	_bed_guard(k, 0.72, 2.2)
	k.turret = k._pivot(m, top)
	var t := k.turret
	k._cyl(t, 0.07, 0.07, 0.1, Vector3(0, 0.05, 0), Vector3.ZERO, "paint", VmCiv.OD, 10)
	var tip := VmCiv._spg9(k, t, 0.33)
	k.gun_tip = k._tip(t, tip)
	k.mg_tip = k.gun_tip
	VmCiv._team_side(k, team)


## The workshop pickup: tool chests, a spare wheel, jerrycans, gas bottles and
## a little davit crane over the tailgate; an amber beacon on the cab.
static func _off_repair(k: VehicleModels, team: int) -> void:
	var m := k.root
	var tc := Color(0.55, 0.16, 0.12)
	for s: float in [-1.0, 1.0]:
		# a tool chest along each side, its lid hinged outboard and latched inboard
		VehicleEquipment.storage(k, m, Vector3(s * 0.56, 1.19, 0.98), Vector3(1.0, 0.42, 0.42), "paint", tc if s < 0 else Color(0.3, 0.32, 0.33), Vector3(0, s * PI / 2, 0))
	VmCiv._spare(k, m, Vector3(0.0, 1.36, 0.6), 0.36, 0.25, Vector3(PI / 2, 0, 0), "steel", Color(0.55, 0.56, 0.55))
	VehicleWheels.carrier(k, m, Vector3(0.0, 1.36, 0.6), 0.36, 0.25, Vector3(PI / 2, 0, 0), "cradle", Vector3(0.0, 0.945, 0.6))
	for i in 3:
		VmCiv._jerrycan(k, m, Vector3(-0.6 + i * 0.19, 0.945, 2.2), [Color(0.3, 0.33, 0.22), Color(0.5, 0.1, 0.08), Color(0.3, 0.33, 0.22)][i])
	# a welding set's two bottles racked across the bed, capped
	VehicleEquipment.gas_bottle(k, m, [Vector3(0.62, 1.43, 1.85), Vector3(0.4, 1.43, 1.85)], 0.1, 0.9, [Color(0.2, 0.3, 0.22), Color(0.6, 0.5, 0.18)], Vector3.BACK)
	# the davit: a post in the corner, a boom swung out over the tailgate,
	# its hook on the wire from the boom's end; the brace and winch drum on the post
	var post := Vector3(0.7, 0.945, 2.32)
	var yc := Color(0.55, 0.45, 0.16)
	VehicleMounts.crane(k, m, post, post + Vector3(0, 0.78, 0), post + Vector3(-0.35, 0.86, 0.5), Vector2(0.07, 0.08), "paint", yc, Vector3.ZERO, Vector3(0.05, 0.06, 0.82), Vector3.ZERO, [], post + Vector3(-0.35, 0.46, 0.5), Vector3.INF, Vector3(0.04, 0.08, 0.03))
	VmCiv._strut(k, m, post + Vector3(0, 0.45, 0), post + Vector3(-0.2, 0.8, 0.28), 0.04, 0.04, "paint", yc)
	k._cyl(m, 0.05, 0.05, 0.08, post + Vector3(0.0, 0.55, 0.07), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 10)
	# the amber beacon on its bar on the cab roof
	VehicleFittings.light_bar(k, m, Vector3(0, 1.815, 0.0), Vector3(0.5, 0.05, 0.16), [VmCiv.AMBER], "beacon", Vector3(0.08, 0.1, 0.07))
	VmCiv._team_side(k, team)


## What the fighters have put up round an armed Offroad's bed, z0..z1 along
## it (clear of the kit in the back corners), from its kit seed: on a quarter,
## steel plates bolted up inside the bed's walls to chest height, cut from
## whatever they found, their bolt heads inside the bed; on the rest nothing.
## Never on a wreck or scenery.
static func _bed_guard(k: VehicleModels, z0: float, z1: float) -> void:
	var m := k.root
	var rng := VehicleCargo.kit(k, m, Vector3(0, 1.28, (z0 + z1) * 0.5), 43)
	if rng == null or k.wreck:
		return
	var pick := rng.randf()
	if pick >= 0.55 and pick < 0.8:
		var steel: Color = [Color(0.3, 0.29, 0.26), Color(0.4, 0.4, 0.38), Color(0.36, 0.27, 0.19)][rng.randi_range(0, 2)]
		var length := minf(z1 - z0, 1.4)
		for s: float in [-1.0, 1.0]:
			VehicleMounts.applique(k, m, Vector3(s * 0.77, 1.225, z0 + length * 0.5), Vector3(length, 0.57, 0.012), Vector3(0, -s * PI / 2, 0), "rust_steel" if steel.b < 0.2 else "gunmetal_w", steel, Vector2i(4, 2))
