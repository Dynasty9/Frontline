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
	# A pickup the fighters have taken into the field is years from its last
	# polish: chalky, matte paint worn through at the edges, where a parked
	# one keeps its showroom clear coat.
	var fin := "car_paint" if v == "" or k.wreck else "paint"
	var hw := 0.89
	var zf := -1.58
	var zr := 1.42
	var wr := 0.38
	var ar := 0.47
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
	# ladder frame, the wheel tubs behind the wheels, axles and diffs, exhaust
	k._box(m, Vector3(0.9, 0.2, 4.5), Vector3(0, 0.46, 0.05), "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.66, z), Vector3(1.24, 0.48, 0.9))
	k._cyl(m, 0.06, 0.06, 1.3, Vector3(0, wr, zr), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	k._add(m, Res.sphere(0.14, 10), "gunmetal_w", null, Vector3(0.08, wr, zr), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	k._box(m, Vector3(0.7, 0.12, 0.5), Vector3(0, 0.32, zf), "gunmetal_w")
	# the exhaust tucked up under the frame rail, out past the rear bumper
	VehicleFittings.exhaust_run(k, m, [Vector3(0.38, 0.33, 0.15), Vector3(0.38, 0.33, 2.34)], 0.035, Vector3.ZERO, Vector3.ZERO, Vector2(0.12, 0.045))
	# the cab and front wings in one panel, the nose a loft with its corners
	# rounded off for the headlights to wrap round, the bed separate
	VmCiv._xbody(k, m, "civ_off_body", [-2.26, 0.5, 0.33, 0.5, 0.33, 1.21, -0.92, 1.2, -2.26, 1.05],
		-hw, hw, 0.04, [[zf, wr, ar]], fin, col, 8, [], VmCiv.ROLL_BOXY)
	var nlo := [-0.72, -2.53, 0.72, -2.53, 0.89, -2.38, 0.89, -2.24, -0.89, -2.24, -0.89, -2.38]
	var nhi := [-0.68, -2.45, 0.68, -2.45, 0.87, -2.32, 0.87, -2.24, -0.87, -2.24, -0.87, -2.32]
	VmCiv._yloft(k, m, "civ_off_nose", [nlo, nhi], [0.47, 1.05], 0.05, fin, col)
	var lo3 := VmCiv._ring(nlo, 0.47)
	var hi3 := VmCiv._ring(nhi, 1.05)
	var nin := Vector3(0, 0.8, -2.0)
	for f: int in [1, 5]:
		var fc := VmCiv._face(lo3, hi3, f)
		var a := 0.1 if f == 1 else 0.0
		VmCiv._pane(k, m, "civ_off_hlc%d" % f, fc, nin, a, a + 0.9, 0.64, 0.9, 0.0, 0.02, "gunmetal_w")
		VmCiv._pane(k, m, "civ_off_hlcl%d" % f, fc, nin, a + 0.06, a + 0.84, 0.68, 0.87, 0.02, 0.008, "signal_lens", VmCiv.LENS)
	var ff := VmCiv._face(lo3, hi3, 0)
	for s: int in [0, 1]:
		var u0 := 0.0 if s == 0 else 0.76
		VmCiv._pane(k, m, "civ_off_hl%d" % s, ff, nin, u0, u0 + 0.24, 0.62, 0.9, 0.0, 0.02, "gunmetal_w")
		VmCiv._pane(k, m, "civ_off_hll%d" % s, ff, nin, u0 + 0.02, u0 + 0.22, 0.66, 0.87, 0.02, 0.008, "signal_lens", VmCiv.LENS)
		for j in 2:
			var pu := u0 + 0.04 + j * 0.09 + (0.0 if s == 0 else 0.02)
			VmCiv._pane(k, m, "civ_off_prj%d%d" % [s, j], ff, nin, pu, pu + 0.07, 0.7, 0.83, 0.028, 0.01, "signal_lens", VmCiv.HEAD)
		VmCiv._pane(k, m, "civ_off_drl%d" % s, ff, nin, u0 + 0.02, u0 + 0.22, 0.6, 0.625, 0.02, 0.008, "signal_lens", Color(0.95, 0.95, 0.9))
		VmCiv._pane(k, m, "civ_off_fog%d" % s, ff, nin, u0 + 0.06, u0 + 0.16, 0.14, 0.22, 0.0, 0.02, "signal_lens", VmCiv.LENS)
	# the black lower lip and the intake under the grille
	VmCiv._pane(k, m, "civ_off_lip", ff, nin, 0.08, 0.92, 0.0, 0.1, 0.0, 0.04, "plain_dark", VmCiv.TRIM)
	VmCiv._xbody(k, m, "civ_off_bedb", [0.39, 0.5, 2.5, 0.5, 2.5, 0.96, 0.39, 0.96], -hw, hw, 0.03, [[zr, wr, ar]], fin, col, 8, [], VmCiv.ROLL_BOXY)
	k._box(m, Vector3(1.6, 0.6, 0.08), Vector3(0, 0.85, 0.36), "plain_dark")
	# bed: walls on the tub, a ribbed liner, wheel tubs, the tailgate
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.3, 2.11), Vector3(s * (hw - 0.04), 1.1, 1.445), fin, col)
		VmCiv._rolled(k, m, "civ_off_rail", Vector3(s * (hw - 0.05), 1.265, 1.445), Vector3(0.11, 0.035, 2.11), fin, col.darkened(0.08))
		VehicleWheelArches.tub(k, m, Vector3(s * 0.71, 1.06, zr), Vector3(0.2, 0.2, 0.92), s)
	k._box(m, Vector3(hw * 2.0, 0.3, 0.08), Vector3(0, 1.1, 0.43), fin, col)
	VehicleCargo.sideboard(k, m, Vector3(hw * 2.0 - 0.02, 0.32, 0.07), Vector3(0, 1.1, 2.47), fin, col, Vector3.ZERO, 2)
	k._box(m, Vector3(0.36, 0.04, 0.02), Vector3(0, 1.17, 2.51), "plain_dark", VmCiv.TRIM, Vector3.ZERO, false)
	k._box(m, Vector3(1.6, 0.02, 1.98), Vector3(0, 0.97, 1.45), "rubber")
	for i in 7:
		k._box(m, Vector3(0.05, 0.022, 1.96), Vector3(-0.66 + i * 0.22, 0.982, 1.45), "rubber", null, Vector3.ZERO, false)
	# glasshouse: windscreen raked hard back, a short cab with its back window
	var lo := VmCiv._ring([-0.86, -0.92, 0.86, -0.92, 0.86, 0.32, -0.86, 0.32], 1.21)
	var hi := VmCiv._ring([-0.71, -0.3, 0.71, -0.3, 0.73, 0.26, -0.73, 0.26], 1.79)
	VmCiv._glasshouse(k, m, "civ_off", lo, hi, 0.04, col, fin)
	var inside := Vector3(0, 1.5, -0.2)
	VmCiv._pane(k, m, "civ_off_ws", VmCiv._face(lo, hi, 0), inside, 0.03, 0.97, 0.04, 0.95, 0.0, 0.012, "glass")
	# a parked one's sun shade up behind the windscreen, on some (by paint;
	# a pickup being driven has none up)
	if v == "" and team < 0 and absi(hash([col, 43])) % 4 == 0:
		VehicleEquipment.sunshade(k, m, VmCiv._face(lo, hi, 0), inside, VehicleEquipment.SHADES[absi(hash([col, 44])) % VehicleEquipment.SHADES.size()])
	VmCiv._pane(k, m, "civ_off_bw", VmCiv._face(lo, hi, 2), inside, 0.12, 0.88, 0.22, 0.86, 0.0, 0.012, "glass")
	VmCiv._pane(k, m, "civ_off_swr", VmCiv._face(lo, hi, 1), inside, 0.06, 0.94, 0.08, 0.9, 0.0, 0.012, "glass")
	VmCiv._pane(k, m, "civ_off_swl", VmCiv._face(lo, hi, 3), inside, 0.06, 0.94, 0.08, 0.9, 0.0, 0.012, "glass")
	# doors: shut lines, handles, mirrors; side steps under them
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.88, 0.22]:
			VehicleBody.seam(k, m, [Vector3(s * (hw + 0.002), 1.19, z), Vector3(s * (hw + 0.002), 0.53, z)])
		VehicleDoors.pull(k, m, Vector3(s * (hw + 0.001), 1.1, 0.08), Vector3(s, 0, 0), Vector3.BACK, 0.13, 0.006, "plain_dark", VmCiv.TRIM)
		VmCiv._mirror(k, m, s, Vector3(s * 0.86, 1.27, -0.78), 0.1, Vector3(0.1, 0.13, 0.17), "car_paint", col)
		VehicleFrames.step(k, m, Vector3(s * 0.86, 0.42, -0.28), Vector2(0.14, 1.6), Vector3.ZERO, "plain_dark", VmCiv.TRIM)
		k._box(m, Vector3(0.02, 0.09, 1.92), Vector3(s * (hw + 0.004), 0.56, -0.12), "plain_dark", VmCiv.TRIM)
		k._box(m, Vector3(0.012, 0.022, 2.5), Vector3(s * (hw + 0.002), 1.04, -0.97), "car_paint", col.darkened(0.25), Vector3.ZERO, false)
		k._box(m, Vector3(0.012, 0.022, 2.08), Vector3(s * (hw + 0.002), 1.04, 1.45), "car_paint", col.darkened(0.25), Vector3.ZERO, false)
		k._box(m, Vector3(0.04, 0.08, 0.06), Vector3(s * 0.8, 0.46, -0.85), "gunmetal_w", null, Vector3.ZERO, false)
		k._box(m, Vector3(0.04, 0.08, 0.06), Vector3(s * 0.8, 0.46, 0.3), "gunmetal_w", null, Vector3.ZERO, false)
		# flared arches in black plastic
		VmCiv._flare(k, m, "civ_off_ff%d" % int(s), zf, wr, ar - 0.01, ar + 0.07, s * hw - 0.03, s * hw + 0.04, 0.27, PI - 0.27, "plain_dark", VmCiv.TRIM, 7)
		VmCiv._flare(k, m, "civ_off_fr%d" % int(s), zr, wr, ar - 0.01, ar + 0.07, s * hw - 0.03, s * hw + 0.04, 0.27, PI - 0.27, "plain_dark", VmCiv.TRIM, 7)
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.765, wr, z), wr, 0.27, rim_mat, rim)
		# tall tail lights on the bed corners
		VmCiv._lamp(k, m, Vector3(0.1, 0.32, 0.05), Vector3(s * (hw - 0.05), 1.05, 2.505), VmCiv.TAIL)
		VmCiv._lamp(k, m, Vector3(0.1, 0.08, 0.05), Vector3(s * (hw - 0.05), 0.85, 2.505), VmCiv.AMBER)
	# fuel filler on the bed side
	VehicleFittings.filler(k, m, Vector3(-hw - 0.005, 0.84, 1.95), 0.06, Vector3.LEFT, "car_paint", col.darkened(0.1))
	# the bonnet's shut line along the wing tops and across above the grille
	VmCiv._bonnet_line(k, m, [-2.26, 0.5, 0.33, 0.5, 0.33, 1.21, -0.92, 1.2, -2.26, 1.05], 0.74, -0.96, -2.22)
	# the face: the tall single-frame grille in a bright surround, slats, the
	# centre bar on them, plate. The grille's plane leans back with the nose,
	# 3 cm ahead of it (its domain y is height), so its recessed core shows.
	var slope := 0.08 / 0.58
	var gp := VehicleModels._v2([-0.4, 0.52, 0.4, 0.52, 0.44, 0.6, 0.37, 0.97, -0.37, 0.97, -0.44, 0.6])
	var face := VehicleSurface.plane(Vector3(0, 0, -2.53 - 0.47 * slope - 0.03), Vector3.LEFT, Vector3(0, 1, slope))
	VehicleFittings.vent(k, m, face, gp, "steel", Color(0.62, 0.63, 0.62), 5)
	k._box(m, Vector3(0.05, 0.28, 0.02), Vector3(0, 0.82, -2.53 + 0.35 * slope - 0.065), "steel", Color(0.6, 0.61, 0.6), Vector3(slope, 0, 0), false)
	VmCiv._plate(k, m, Vector3(0, 0.62, -2.53 + 0.15 * slope - 0.05), false, 0.52, slope)
	for s: float in [-1.0, 1.0]:
		VmCiv._lamp(k, m, Vector3(0.05, 0.04, 0.12), Vector3(s * 0.9, 0.98, -2.22), VmCiv.AMBER)
	# wipers, the aerial on the wing by the windscreen pillar
	for x: float in [-0.32, 0.22]:
		VehicleFittings.parked_wiper(k, m, Vector3(x, 1.235, -0.86), 0.5, Vector3(-0.8, 0, 0.12))
	VehicleFittings.antenna(k, m, Vector3(0.84, 1.2, -0.88), 0.0, Vector3(0, 0.9, 0.13), 0.006, "gunmetal_w", null, "whip")
	# rear: step bumper with its tread, plate, tow ball (its mount reaching
	# back under the bumper from a plate bolted inside it; the box 20 cm deep
	# for a ball 4 cm in radius, its crown 0.58 m up)
	VehicleMounts.bumper(k, m, Vector3(1.76, 0.16, 0.16), Vector3(0, 0.55, 2.56), "steel", Color(0.5, 0.5, 0.5))
	VehicleFrames.step(k, m, Vector3(0, 0.64, 2.58), Vector2(0.5, 0.12), Vector3.ZERO, "plain_dark", VmCiv.TRIM)
	VmCiv._plate(k, m, Vector3(0, 0.79, 2.515), true)
	VehicleMounts.hitch(k, m, Vector3(0, 0.49, 2.606), Vector3(0.14, 0.18, 0.2), Vector3.ZERO, "ball")
	# Some owners snap a soft tonneau over the empty bed, on the rails and two
	# bows (the paint picks it, as the stock keys a parked pickup): black
	# vinyl when new, a few summers on a charcoal the sun has dulled. It is
	# matt, a rubbery leather-grain vinyl with only a soft sheen (in the
	# glossy coating, a mid grey, it mirrored the sky as a blank pale card
	# over half the truck from above).
	if v == "" and absi(hash([col, 37])) % 5 < 2:
		VehicleEquipment.bed_cover(k, m, Vector3(0, 1.284, 1.45), Vector2(1.8, 2.1), 2, Color(0.07, 0.07, 0.068) if absi(hash([col, 37])) % 5 == 0 else Color(0.13, 0.13, 0.125), "rubber")
	elif v == "" and not k.wreck and absi(hash([col, 37])) % 5 == 2:
		# or a load roped down in the bed under a tarp: a blue polythene one
		# from the hardware shop, glossy and smooth, or an old army drab in
		# cotton duck
		var poly := absi(hash([col, 38])) % 3 != 0
		VehicleCloth.load_cover(k, Vector3(0, 0.99, 1.72), Vector3(1.3, 0.42, 1.2), Color(0.15, 0.29, 0.52) if poly else Color(0.3, 0.32, 0.23), false, "coated" if poly else "canvas_white")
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
	var floor_y := 0.993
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
		var foot := Vector3(sin(a) * 0.62, 0.99, 1.45 + cos(a) * 0.55)
		VmCiv._rod(k, m, top + Vector3(0, -0.08, 0), foot, 0.028, "paint", VmCiv.OD)
		k._box(m, Vector3(0.1, 0.02, 0.1), foot, "gunmetal_w")
	k._cyl(m, 0.06, 0.07, 0.14, top + Vector3(0, -0.06, 0), Vector3.ZERO, "paint", VmCiv.OD, 10)
	# crates of rounds in the bed, the one by the tailgate strapped down
	VehicleCargo.crate_stack(k, m, Vector3(-0.35, 0.98, 2.25), Vector3(0.7, 0.24, 0.3), Vector3i.ONE, "wood_dark", null, 0.0, [0.0])
	VehicleCargo.crate_stack(k, m, Vector3(-0.35, 0.98, 0.7), Vector3(0.7, 0.24, 0.3), Vector3i.ONE, "wood_dark")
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
	VehicleWheels.carrier(k, m, Vector3(0.0, 1.36, 0.6), 0.36, 0.25, Vector3(PI / 2, 0, 0), "cradle", Vector3(0.0, 0.98, 0.6))
	for i in 3:
		VmCiv._jerrycan(k, m, Vector3(-0.6 + i * 0.19, 0.98, 2.2), [Color(0.3, 0.33, 0.22), Color(0.5, 0.1, 0.08), Color(0.3, 0.33, 0.22)][i])
	# a welding set's two bottles racked across the bed, capped
	VehicleEquipment.gas_bottle(k, m, [Vector3(0.62, 1.43, 1.85), Vector3(0.4, 1.43, 1.85)], 0.1, 0.9, [Color(0.2, 0.3, 0.22), Color(0.6, 0.5, 0.18)], Vector3.BACK)
	# the davit: a post in the corner, a boom swung out over the tailgate,
	# its hook on the wire from the boom's end; the brace and winch drum on the post
	var post := Vector3(0.7, 0.98, 2.32)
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
			VehicleMounts.applique(k, m, Vector3(s * 0.804, 1.265, z0 + length * 0.5), Vector3(length, 0.57, 0.012), Vector3(0, -s * PI / 2, 0), "rust_steel" if steel.b < 0.2 else "gunmetal_w", steel, Vector2i(4, 2))
