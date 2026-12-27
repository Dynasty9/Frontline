class_name VmSurc
extends RefCounted
## SURC speedboat: one of VmBoat's models (VmBoat.build picks it by key).
## Conventions and shared parts as in VmBoat.


## The Speedboat: a futuristic Small Unit Riverine Craft. A long hard-chined
## hull with a knuckle and tumblehome sides, an armoured cabin amidships with
## slanted glass, a remote weapon station with a 40 mm GMG on the bow, an open
## troop deck aft with a ring-mounted gun (a minigun, or a 12.7 mm HMG on the
## CSAT boat), waterjets at the transom.
static func build(k: VehicleModels, team: int, csat: bool) -> void:
	var m := k.root
	var p := VmBoat.SURC
	var hm := "camo_tank_rebel" if csat else "plain"
	var hc: Variant = (null as Variant) if csat else Color(0.4, 0.42, 0.43)
	var dc := Color(0.33, 0.3, 0.23) if csat else Color(0.27, 0.28, 0.29)
	var zt: float = p["z0"]
	var all := VmBoat._hull(p)
	k._add(m, VmBoat._band_mesh(all, -9.0, 9.0, 0.0), hm, hc, Vector3.ZERO)
	# the fendering strake along the knuckle, spray rails on the bottom
	for s: float in [-1.0, 1.0]:
		var kn := []
		var sp1 := []
		var sp2 := []
		for st: Variant in all:
			var side: Array = st[1]
			var z: float = st[0]
			if float(side[4]) > 0.05:
				kn.append(Vector3(s * (float(side[4]) + 0.03), side[5], z))
			if z > -4.4:
				var kp := Vector2(side[0], side[1])
				var cp := Vector2(side[2], side[3])
				var q1 := kp.lerp(cp, 0.36)
				var q2 := kp.lerp(cp, 0.7)
				sp1.append(Vector3(s * q1.x, q1.y - 0.01, z))
				sp2.append(Vector3(s * q2.x, q2.y - 0.01, z))
		k._add(m, VmBoat._strip("boat_surc_fender%d" % int(s), kn, 0.045, 0.07), "rubber", Color(0.11, 0.11, 0.11), Vector3.ZERO)
		k._add(m, VmBoat._strip("boat_surc_sp1%d" % int(s), sp1, 0.03, 0.018), hm, hc, Vector3.ZERO)
		k._add(m, VmBoat._strip("boat_surc_sp2%d" % int(s), sp2, 0.03, 0.018), hm, hc, Vector3.ZERO)
	# non-skid decks: the open troop deck aft and the foredeck
	var uc := VmBoat._u(p, 1.2)
	k._add(m, VmBoat._deck_mesh("boat_surc_deck_a", VmBoat._hull(p, 0.005, uc), 0.17, 0.012), "nonslip", dc, Vector3.ZERO)
	k._add(m, VmBoat._deck_mesh("boat_surc_deck_f", VmBoat._hull(p, VmBoat._u(p, -2.3), 0.9), 0.14, 0.012), "nonslip", dc, Vector3.ZERO)
	# armoured bulwarks round the troop deck, capped
	var aft := VmBoat._hull(p, 0.0, uc)
	for s: float in [-1.0, 1.0]:
		var wr := []
		var cap := []
		for st: Variant in aft:
			var ys := VmBoat._top(st)
			var x := VmBoat._beam(st)
			wr.append(VmCore.ring_z([s * x, ys - 0.03, s * (x - 0.09), ys + 0.6, s * (x - 0.16), ys + 0.6, s * (x - 0.07), ys - 0.03], st[0]))
			cap.append(Vector3(s * (x - 0.125), ys + 0.61, st[0]))
		k._add(m, VmBoat._faired(wr), hm, hc, Vector3.ZERO)
		k._add(m, VmBoat._strip("boat_surc_cap%d" % int(s), cap, 0.06, 0.015), "gunmetal_w", null, Vector3.ZERO)
	# the bulwarks' ballistic panels: seams down their sloped faces
	for s: float in [-1.0, 1.0]:
		for z: float in [1.75, 2.85, 3.95, 5.05]:
			var st := VmBoat._station(p, VmBoat._u(p, z))
			k._box(m, Vector3(0.012, 0.58, 0.025), Vector3(s * (VmBoat._beam(st) - 0.04), VmBoat._top(st) + 0.29, z), "gunmetal_w", null, Vector3(0, 0, s * 0.148), false)
	# the transom's bulwark, with a gate in the middle
	var ys0 := VmBoat._sheer(p, 0.0)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.95, 0.6, 0.07), Vector3(s * 0.85, ys0 + 0.28, zt - 0.05), hm, hc)
	# the cabin: near-vertical armoured walls, a band of steeply slanted glass
	var base := [-1.22, 1.2, 1.22, 1.2, 1.12, -1.6, 0.6, -2.5, -0.6, -2.5, -1.12, -1.6]
	var sill := [-1.19, 1.16, 1.19, 1.16, 1.09, -1.52, 0.57, -2.38, -0.57, -2.38, -1.09, -1.52]
	var roof := [-0.96, 0.95, 0.96, 0.95, 0.9, -0.78, 0.42, -1.32, -0.42, -1.32, -0.9, -0.78]
	var y0 := 1.25
	var y1 := 2.0
	var y2 := 2.66
	k._add(m, VehicleModels.solid([VmBoat._ry(base, y0), VmBoat._ry(sill, y1), VmBoat._ry(roof, y2)], "boat_surc_cab", false, 0.04), hm, hc, Vector3.ZERO)
	# The cabin roof is a working deck (the mast, the radar and the dome are
	# tended from it): non-skid in the deck's colour inside a margin of the
	# cabin's paint, as on the patrol ship, so from above it reads as deck,
	# not as a pale slab in the sun.
	if not k.wreck and not k.burnt:
		var rm := VmBoat._scale_xz(roof, 0.93, -0.15)
		k._add(m, VehicleModels.solid([VmBoat._ry(rm, y2), VmBoat._ry(rm, y2 + 0.012)], "boat_surc_roofmat"), "nonslip", dc, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	k._add(m, VehicleModels.solid([VmBoat._ry(VmBoat._scale_xz(sill, 1.012, -0.4), y1 - 0.035), VmBoat._ry(VmBoat._scale_xz(sill, 1.012, -0.4), y1 + 0.01)], "boat_surc_sill"), "gunmetal_w", null, Vector3.ZERO)
	var inside := Vector3(0, 1.9, -0.5)
	for f: Variant in [[2, 3], [3, 4], [4, 5]]:
		VmBoat._panel(k, m, VmBoat._pt(sill, f[0], y1), VmBoat._pt(sill, f[1], y1), VmBoat._pt(roof, f[1], y2), VmBoat._pt(roof, f[0], y2), inside, 0.13, 0.03, "glass", null, 0.0)
	for f: Variant in [[1, 2], [5, 0]]:
		for tt: Variant in [[0.06, 0.46], [0.52, 0.94]]:
			var a0 := VmBoat._pt(sill, f[0], y1).lerp(VmBoat._pt(sill, f[1], y1), tt[0])
			var a1 := VmBoat._pt(sill, f[0], y1).lerp(VmBoat._pt(sill, f[1], y1), tt[1])
			var b1 := VmBoat._pt(roof, f[0], y2).lerp(VmBoat._pt(roof, f[1], y2), tt[1])
			var b0 := VmBoat._pt(roof, f[0], y2).lerp(VmBoat._pt(roof, f[1], y2), tt[0])
			VmBoat._panel(k, m, a0, a1, b1, b0, inside, 0.11, 0.03, "glass", null, 0.0)
	# the rear: a door below, a window above it
	VmBoat._leaf(k, m, VmBoat._pt(base, 0, y0 + 0.08).lerp(VmBoat._pt(base, 1, y0 + 0.08), 0.35), VmBoat._pt(base, 0, y0 + 0.08).lerp(VmBoat._pt(base, 1, y0 + 0.08), 0.65),
		VmBoat._pt(sill, 0, y1).lerp(VmBoat._pt(sill, 1, y1), 0.65), VmBoat._pt(sill, 0, y1).lerp(VmBoat._pt(sill, 1, y1), 0.35), inside, 0.02, 0.04, hm, hc, 0.01)
	VmBoat._panel(k, m, VmBoat._pt(sill, 0, y1).lerp(VmBoat._pt(sill, 1, y1), 0.3), VmBoat._pt(sill, 0, y1).lerp(VmBoat._pt(sill, 1, y1), 0.7),
		VmBoat._pt(roof, 0, y2).lerp(VmBoat._pt(roof, 1, y2), 0.7), VmBoat._pt(roof, 0, y2).lerp(VmBoat._pt(roof, 1, y2), 0.3), inside, 0.12, 0.03, "glass", null, 0.0)
	VehicleDoors.pull(k, m, Vector3(0.28, 1.65, 1.21), Vector3.BACK, Vector3.UP, 0.12, 0.008, "gunmetal_w")
	# wipers on the windscreen, armour seams on the lower walls
	for s: float in [-1.0, 1.0]:
		VehicleFittings.wiper(k, m, Vector3(s * 0.2, 2.06, -2.34), Vector3(s * 0.12, 2.42, -1.78), Vector3.RIGHT, Vector3(0, 0.56, -0.36), 0.44)
		for z: float in [-0.9, 0.2]:
			k._box(m, Vector3(0.012, 0.7, 0.02), Vector3(s * 1.205, 1.62, z), "gunmetal_w", null, Vector3(0, 0, s * 0.04), false)
		# the boat's number on the cabin's armoured sides between the plate
		# seams (the hull's topsides are too low and tucked under the fender
		# to carry it), white on the navy's grey, black on CSAT's sand: its
		# own from the seed, a fixed one on scenery, burnt off a wreck (the
		# wall leans in 0.04 rad, the number with it)
		var hull_no := VehicleMarkings.tactical_number(k.kit_seed if k.kit_seed >= 0 else 7, ["123456789", "0123456789"], 5)
		VehicleMarkings.face_text(k, m, hull_no, 0.3, Vector3(s * 1.205, 1.6, -0.35), Vector3(0, 0, -s), Vector3(s, 0.04, 0), Color(0.12, 0.12, 0.11) if csat else Color(0.84, 0.84, 0.8), "hull", 0.85, 0.008)
		# side lights on the cabin's shoulders, the team panel aft of them
		VehicleFittings.nav_light(k, m, Vector3(s * 1.13, 1.9, -1.45), Vector3(0.05, 0.08, 0.14), s)
		k._team_mark(m, team, Vector3(s * 1.21, 1.62, 0.75), Vector3(0.012, 0.24, 0.5))
	# the roof: a raked mast with the radar, a satcom dome, whips, searchlight,
	# smoke dischargers at the front corners, grab rails
	k._add(m, VehicleModels.loft("boat_surc_mast", [-0.28, -0.3, 0.28, -0.3, 0.28, 0.72, -0.28, 0.72], [-0.15, 0.28, 0.15, 0.28, 0.15, 0.66, -0.15, 0.66], y2 - 0.02, y2 + 0.72, 0.025), hm, hc, Vector3.ZERO)
	k._cyl(m, 0.07, 0.08, 0.12, Vector3(0, y2 + 0.78, 0.48), Vector3.ZERO, "gunmetal_w", null, 10)
	VehicleMounts.radar_array(k, m, Vector3(1.3, 0.12, 0.16), Vector3(0, y2 + 0.88, 0.48), "plain", Color(0.75, 0.76, 0.75))
	VmBoat._rod(k, m, Vector3(0, y2 + 0.7, 0.34), Vector3(0, y2 + 1.25, 0.34), 0.015, "gunmetal_w")
	VehicleFittings.dome_light(k, m, Vector3(0, y2 + 1.28, 0.34), 0.04, Color(0.9, 0.9, 0.86))
	VehicleMounts.radome(k, m, Vector3(0.55, y2 + 0.04, 0.55), Vector3(1, 0.85, 1) * 0.44, "plain", Color(0.72, 0.73, 0.72) if not csat else Color(0.55, 0.52, 0.44))
	for s: float in [-1.0, 1.0]:
		VehicleFittings.antenna(k, m, Vector3(s * 0.82, y2, 0.82), 0.0, Vector3(s * 0.06, 2.6, 0.53), 0.012, "gunmetal_w", null, "whip", Vector3(0.035, 0.04, 0.12))
		VehicleFrames.railing(k, m, [Vector3(s * 0.78, y2, -0.5), Vector3(s * 0.78, y2, 0.65)], 0.12, 0.016, "gunmetal_w")
		for i in 3:
			VmBoat._rod(k, m, Vector3(s * (0.7 + i * 0.07), y2 + 0.05, -0.62 + i * 0.04), Vector3(s * (0.78 + i * 0.07), y2 + 0.24, -0.82 + i * 0.04), 0.04, "gunmetal_w", null, 8, true)
	VehicleFittings.searchlight(k, m, Vector3(-0.45, y2 + 0.1, -0.6), Vector3.FORWARD, 0.11, 0.16, "", Vector3.ZERO, "gunmetal_w", null, 0.1)
	k._box(m, Vector3(0.5, 0.06, 0.45), Vector3(0, y2 + 0.02, -0.25), hm, hc)
	# side-deck handrails along the cabin
	for s: float in [-1.0, 1.0]:
		var rp := []
		for z: float in [-2.0, -0.9, 0.2, 1.15]:
			var st := VmBoat._station(p, VmBoat._u(p, z))
			rp.append(Vector3(s * (VmBoat._beam(st) - 0.05), VmBoat._top(st), z))
		VehicleFrames.railing(k, m, rp, 0.55, 0.018)
	# the troop deck: benches with backrests along both bulwarks, facing inboard
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.46, 0.4, 3.5), Vector3(s * 1.02, 1.52, 3.45), hm, hc)
		for i in 4:
			var z := 1.95 + i * 0.95
			# (troop seats in coated marine vinyl, a wreck's as they were)
			VehicleCab.bench(k, m, Vector3(s * 1.02, 1.76, z), Vector3(0.44, 0.08, 0.86), Vector3(-s, 0, 0), Vector3(0.03, 0.38, 0.08), "plain_dark" if k.wreck else "coated", Color(0.14, 0.14, 0.13), 0.0, true, 0.14, 0.06)
	# the rear gun on its pedestal ring mount, looking aft over the quarter
	# (the post up from the deck into the race ring the gun's head turns on)
	var gy := VmBoat._sheer(p, VmBoat._u(p, 3.65))
	VehicleMounts.turret_ring(k, m, Vector3(0, gy + 0.78, 3.65), 0.24, 0.24, 0.08, "gunmetal_w", null, 16)
	var rg := k._pivot(m, Vector3(0, gy + 0.82, 3.65))
	rg.rotation.y = PI - 0.55
	# the head on the post: the swivel and the yoke the gun's cradle rides
	# in, its trunnion pin through the cheeks under the gun
	VehicleMounts.pedestal(k, m, Vector3(0, gy, 3.65), Vector3(0, gy + 0.82, 3.65), rg, hm, hc, 0.0, Vector2(0.13, 0.17), 0, Vector3(0.11, 0.21, 0.18))
	# the armoured gun shield the mount carries (a riverine boat's guns are
	# fought from an open deck at a few hundred metres): the front plate with
	# the barrel's tall slot and a ballistic window over it, a wing hinged to
	# each edge and swept back round the gunner, two struts back to the head.
	# Bare steel on the grey boat, the camouflage on CSAT's
	var sm := hm if csat else "gunmetal_w"
	VmCore._shield_face(k, rg, 0.0, 0.52, 0.8, 0.08, 0.68, [Rect2(-0.07, 0.19, 0.14, 0.22), Rect2(-0.22, 0.47, 0.44, 0.13)], [false, true], sm, 0.025)
	for sx: float in [-1.0, 1.0]:
		var wing := k._pivot(rg, Vector3(sx * (0.4 + 0.15 * sin(0.55)), 0.0, -0.52 + 0.15 * cos(0.55)))
		wing.rotation.y = -sx * (PI / 2.0 - 0.55)
		VmCore._shield_face(k, wing, 0.0, 0.0, 0.3, 0.1, 0.64, [], [], sm, 0.025)
		k._fold(wing)
		VmBoat._rod(k, rg, Vector3(sx * 0.13, 0.05, -0.06), Vector3(sx * 0.3, 0.16, -0.5), 0.016, "gunmetal_w", null, 6, true)
	if csat:
		# 12.7 mm HMG: a long receiver, a heavy barrel with its flash hider,
		# the spade grips, the ammunition can on the left; its trunnion block
		# sits in the yoke over the post
		VehicleWeapons.hmg(k, rg, Vector3(0, 0.3, 0.24), Vector3(0, 0.3, -1.12), 1.0, -1.0, true, "gunmetal_w", Color(0.3, 0.32, 0.22))
	else:
		# M134 minigun: the door gun's housing, feeder, motor and spade grips;
		# its chute curls down from the feeder into the ammunition box hung
		# on the mount's left, so the gun swings with its ammunition
		var box := Vector3(-0.34, 0.12, 0.12)
		var chute: Array[Vector3] = [Vector3(-0.1, -0.07, 0.1), Vector3(-0.19, -0.05, 0.1), Vector3(-0.3, -0.03, 0.12)]
		VmHeli._minigun(k, rg, Vector3(0, 0.3, -0.1), 0.62, true, -1.0, chute)
		VehicleFittings.ammo_can(k, rg, box, Color(0.3, 0.32, 0.22), Vector3.ZERO, Vector3(0.18, 0.26, 0.34))
		k._box(rg, Vector3(0.2, 0.02, 0.36), box + Vector3(0, -0.14, 0), "gunmetal_w")
		VmBoat._rod(k, rg, box + Vector3(0.1, -0.14, -0.12), Vector3(-0.12, 0.04, -0.04), 0.012, "gunmetal_w", null, 6, false)
	# bow remote weapon station: 40 mm GMG, sight on the right, ammo on the left
	var bu := VmBoat._u(p, -4.1)
	var bdy := VmBoat._sheer(p, bu)
	k._add(m, VehicleModels.loft("boat_surc_rws_base", VmBoat._rr(0.82, 0.82, 0.0, 0.18, 0.18), VmBoat._rr(0.7, 0.7, 0.0, 0.15, 0.15), -0.25, 0.22, 0.02), hm, hc, Vector3(0, bdy, -4.1))
	k.turret = k._pivot(m, Vector3(0, bdy + 0.22, -4.1))
	var tu := k.turret
	VehicleMounts.turret_ring(k, tu, Vector3(0, 0.05, 0), 0.34, 0.36, 0.1, "gunmetal_w", null, 16)
	k._add(tu, VehicleModels.loft("boat_surc_rws", [-0.34, -0.2, 0.34, -0.2, 0.34, 0.32, -0.34, 0.32], [-0.3, -0.08, 0.3, -0.08, 0.3, 0.28, -0.3, 0.28], 0.1, 0.36, 0.025), hm, hc, Vector3.ZERO)
	# the cradle's side plates, cut back at the top corners, a trunnion boss
	# on each over the elevation shaft between them
	for sx: float in [-1.0, 1.0]:
		k._add(tu, VehicleModels.extrude_x("boat_surc_rws_cheek", [-0.21, 0.33, 0.21, 0.33, 0.21, 0.58, 0.12, 0.68, -0.14, 0.68, -0.21, 0.6], -0.03, 0.03), hm, hc, Vector3(sx * 0.22, 0, 0))
		k._cyl(tu, 0.075, 0.075, 0.024, Vector3(sx * 0.262, 0.52, 0.0), Vector3(0, 0, PI / 2), hm, hc, 14)
		k._cyl(tu, 0.03, 0.03, 0.012, Vector3(sx * 0.28, 0.52, 0.0), Vector3(0, 0, PI / 2), "metal_dark", null, 8, false)
	k._cyl(tu, 0.05, 0.05, 0.5, Vector3(0, 0.52, 0.0), Vector3(0, 0, PI / 2), "gunmetal_w", null, 10, false)
	# the GMG feeds from the station's own box, not a container of its own
	VehicleWeapons.gmg(k, tu, Vector3(0, 0.55, -0.08), Vector3(0, 0.55, -1.08), 0.9, 0.0)
	k.mg_tip = k._tip(tu, Vector3(0, 0.55, -1.1))
	# the sight head: the day camera's window over the thermal imager's
	VehicleMounts.sight(k, tu, Vector3(0.38, 0.56, -0.08), Vector3(0.2, 0.24, 0.34), [Rect2(Vector2(0, 0.04), Vector2(0.08, 0.06)), Rect2(Vector2(0, -0.06), Vector2(0.08, 0.06))], hm, hc)
	# the ammunition container on its tray off the station's left side, a
	# strut under it, and the flexible chute (ribbed where its links hinge)
	# arching over the side plate into the launcher's feed
	var ammo := Vector3(-0.42, 0.53, 0.0)
	VehicleFittings.ammo_can(k, tu, ammo, Color(0.3, 0.32, 0.22), Vector3.ZERO, Vector3(0.24, 0.3, 0.4))
	k._box(tu, Vector3(0.3, 0.02, 0.42), Vector3(-0.42, 0.37, 0.0), "gunmetal_w")
	VmBoat._rod(k, tu, Vector3(-0.54, 0.36, 0.0), Vector3(-0.3, 0.2, 0.0), 0.014, "gunmetal_w", null, 6, false)
	var feed: Array[Vector3] = [Vector3(-0.32, 0.67, -0.02), Vector3(-0.23, 0.73, -0.04), Vector3(-0.13, 0.67, -0.07)]
	VehicleFrames.path(k, tu, feed, 0.026, "metal_dark", null, 8)
	for i in feed.size() - 1:
		k._add(tu, Res.torus(0.022, 0.032), "metal_dark", null, feed[i].lerp(feed[i + 1], 0.5), VehicleFrames.aim(feed[i + 1] - feed[i]).get_euler(), Vector3.ONE, false)
	# foredeck: twin bitts, a cleat each side, the towing eye on the stem
	# (the bitts' posts 0.24 m apart, 6 cm round and 0.24 m tall)
	var fst := VmBoat._station(p, 0.9)
	VehicleMarine.mooring(k, m, Vector3(0, VmBoat._top(fst), float(fst[0])), Vector3(0.375, 0.24, 0.19), 0.0, "bitts", "gunmetal_w", null)
	# the bow line turned up on the bitts, its tail coiled down beside them
	VehicleMarine.line_coil(k, m, Vector3(0.1, VmBoat._top(fst) + 0.16, float(fst[0])), Vector3(0.46, VmBoat._top(fst), float(fst[0]) + 0.16), 0.15, 0.011, Color(0.2, 0.2, 0.19))
	VehicleMarine.bow_eye(k, m, Vector3(0, 1.05, zt - float(p["len"]) * 0.905), 0.04, 0.075, Vector3.FORWARD, Vector3.RIGHT, "gunmetal_w", null)
	for s: float in [-1.0, 1.0]:
		var cst := VmBoat._station(p, 0.78)
		VmBoat._cleat(k, m, Vector3(s * (VmBoat._beam(cst) - 0.15), VmBoat._top(cst), cst[0]), 0.0, 1.3)
		VmBoat._cleat(k, m, Vector3(s * 1.15, ys0 + 0.6, zt - 0.3), 0.0, 1.3)
	# transom: twin waterjets with their steering nozzles and raised reversing
	# buckets, tucked under a stern step; the stern light
	k._add(m, VehicleModels.loft("boat_surc_step", [-1.25, zt - 0.02, 1.25, zt - 0.02, 1.15, zt + 0.5, -1.15, zt + 0.5], [-1.3, zt - 0.02, 1.3, zt - 0.02, 1.2, zt + 0.55, -1.2, zt + 0.55], 0.78, 0.96, 0.02), hm, hc, Vector3.ZERO)
	k._box(m, Vector3(2.2, 0.012, 0.45), Vector3(0, 0.966, zt + 0.27), "plain", dc)
	for s: float in [-1.0, 1.0]:
		var x: float = s * 0.72
		k._cyl(m, 0.17, 0.21, 0.36, Vector3(x, 0.5, zt + 0.18), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 14)
		k._cyl(m, 0.13, 0.16, 0.18, Vector3(x, 0.5, zt + 0.44), Vector3(PI / 2, 0, 0), "metal_dark", null, 14)
		k._box(m, Vector3(0.36, 0.26, 0.04), Vector3(x, 0.66, zt + 0.6), "gunmetal_w", null, Vector3(-0.3, 0, 0))
		for dx: float in [-0.19, 0.19]:
			k._box(m, Vector3(0.035, 0.05, 0.36), Vector3(x + dx, 0.66, zt + 0.42), "gunmetal_w", null, Vector3(0.15, 0, 0), false)
		VmBoat._rod(k, m, Vector3(x + s * 0.24, 0.74, zt + 0.06), Vector3(x + s * 0.19, 0.58, zt + 0.4), 0.022, "steel", null, 6)
	# the towing eye standing out of the transom
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.66, zt + 0.05), 0.035, 0.065, Vector3.BACK, Vector3.RIGHT, "gunmetal_w", null)
	VmBoat._rod(k, m, Vector3(1.1, ys0 + 0.6, zt - 0.1), Vector3(1.1, ys0 + 1.2, zt - 0.1), 0.014, "gunmetal_w")
	VehicleFittings.dome_light(k, m, Vector3(1.1, ys0 + 1.22, zt - 0.1), 0.035, Color(0.9, 0.9, 0.86))
	# the ensign on the stern light's pole, its fly hanging out over the step
	VehicleMarine.ensign(k, m, Vector3(1.1, ys0 + 1.16, zt - 0.08), team, 0.6, 0.36)
