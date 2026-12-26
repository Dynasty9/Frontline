class_name VmAbrams
extends RefCounted
## The M1A2 SEP Abrams, the "tank" key (VmCore's core roster).
## Conventions and shared parts as in VmCore, which picks the builder by key.


## M1A2 SEP Abrams (built at 0.9 scale to the Battle Tank's footprint): the
## long hull with its very shallow upper glacis and the driver in the middle
## under the gun, seven road wheels a side under the big bolted skirts (the
## front two heavy armoured panels, the first raked over the idler), the rear
## sprocket, the engine deck grilles and the turbine's exhaust grille across
## the back plate. The welded turret: wide flat slab with the cheek armour
## swept back either side of the recessed gun shield and undercut beneath,
## the gunner's sight doghouse and the CITV on the roof, the commander's .50
## and the loader's M240 behind its shield, M250 smoke dischargers, stowage
## boxes along the sides and the bustle rack round the back; the 120 mm in
## its thermal sleeve with the bore evacuator and the muzzle reference sensor.
## `paint`: another coat than the side's own (VmGulf's desert sand); `citv`: false
## for the older M1A1, which has only the plated-over seat of the commander's viewer.
static func build(k: VehicleModels, team: int, rng_seed: int, paint := "", citv := true) -> void:
	var cam := paint if paint != "" else ("abrams_sand" if team == 1 else "abrams_olive")
	var m := k.root
	var roof := 1.42
	# --- running gear: front idler, seven road wheels, rear sprocket
	var tx := 1.3
	var tw := 0.56
	var rw := []
	for i in 7:
		rw.append(-2.2 + i * 0.72)
	for s: float in [-1.0, 1.0]:
		var circles := []
		for z: Variant in rw:
			VmCore._road_wheel(k, m, Vector3(s * tx, 0.39, z), 0.32, tw * 0.86, cam, null, VmCore.DISHED_PRESSING)
			circles.append(Vector3(z, 0.39, 0.32))
		VmCore._idler(k, m, Vector3(s * tx, 0.6, -2.96), 0.27, tw * 0.8, cam)
		VmCore._sprocket(k, m, Vector3(s * tx, 0.64, 2.98), 0.3, tw * 0.8, cam)
		circles.append(Vector3(-2.96, 0.6, 0.27))
		circles.append(Vector3(2.98, 0.64, 0.3))
		for z: float in [-0.95, 0.85]:
			VehicleWheels.roller(k, m, Vector3(s * tx, 0.86, z), 0.075, tw * 0.5)
			circles.append(Vector3(z, 0.86, 0.075))
		VmCore._belt(k, m, s * tx, tw, circles, 0.08)
	# --- the hull: the belly between the tracks with the lower glacis at its
	# front, the upper hull out over the tracks with the long upper glacis
	k._add(m, VehicleModels.loft("core_m1_low", VmCore._oct(-0.98, 0.98, -2.95, 3.22, 0.08), VmCore._oct(-1.0, 1.0, -3.5, 3.48, 0.08), 0.42, 1.0), cam, null, Vector3.ZERO)
	var u0 := VmCore._oct(-1.62, 1.62, -3.52, 3.5, 0.06)
	var u1 := VmCore._oct(-1.62, 1.62, -3.46, 3.5, 0.06)
	var u2 := VmCore._oct(-1.6, 1.6, -1.78, 3.48, 0.05)
	# (the roof's edge ground off 22 mm all round: no more, so the welds
	# across its ends still sit in the cut)
	k._add(m, VehicleModels.solid(VmCore._rings([u0, u1, u2], [0.98, 1.08, roof]), "core_m1_up", false, 0.022), cam, null, Vector3.ZERO)
	# the welds where the glacis and the back plate meet the deck, each down
	# in its joint: on the ground-off edge's face, a bead's depth in (centred
	# on the old sharp corner they lay on the chamfer like rods)
	# (the glacis meets the deck at 11 degrees, so its cut is nearly flat)
	for e: Vector2 in [Vector2(-1.78, roof - 0.012), Vector2(3.462, roof - 0.018)]:
		VmCore._weld(k, m, [Vector3(-1.55, e.y, e.x), Vector3(1.55, e.y, e.x)], cam)
	var ga := Vector2(-3.46, 1.08)
	var gb := Vector2(-1.78, roof)
	# the glacis: the driver's hatch in the middle at its top, his three
	# periscopes; a seam across the nose, lifting eyes
	VmCore._zy(k, m, 0.0, 3.1, ga.lerp(gb, 0.02), ga.lerp(gb, 0.05), 0.02, 0.0, "gunmetal_w", null, false)
	var dh := ga.lerp(gb, 0.82)
	# (the lid turned to lie on the glacis, hinged toward its top, its centre
	# half its thickness out of the plate; the pivot boss on its back edge)
	var up := (gb - ga).normalized()
	VehicleFittings.panel_hatch(k, m, Vector3(0, dh.y + up.x * 0.025, dh.x - up.y * 0.025), Vector3(0.72, 0.05, 0.6), cam, null, 1.0, true, Vector3(-atan2(gb.y - ga.y, gb.x - ga.x), 0, 0))
	VmCore._zy(k, m, 0.0, 0.1, dh + (gb - ga).normalized() * 0.18, dh + (gb - ga).normalized() * 0.3, 0.05, 0.05, "gunmetal_w", null, false)
	for i in 3:
		var pz := ga.lerp(gb, 0.62)
		VmCore._periscope(k, m, Vector3(-0.22 + i * 0.22, pz.y + 0.06, pz.x), (1 - i) * 0.3, -0.2)
	for s: float in [-1.0, 1.0]:
		var e := ga.lerp(gb, 0.3)
		VmCore._eye(k, m, Vector3(s * 1.05, e.y + 0.01, e.x))
	# the front: headlight clusters in their guards on the fender tops, tow
	# shackles on the lower glacis, the front fenders' rubber flaps
	for s: float in [-1.0, 1.0]:
		VmCore._bx(k, m, Vector3(0.42, 0.24, 0.3), Vector3(s * 1.36, 1.22, -3.38), cam)
		VmCore._lamp(k, m, Vector3(s * 1.36, 1.24, -3.56), 0.065)
		VmCore._bx(k, m, Vector3(0.12, 0.05, 0.05), Vector3(s * 1.2, 1.24, -3.58), "paint", Color(0.55, 0.38, 0.1), Vector3.ZERO, false)
		VmCore._shackle(k, m, Vector3(s * 0.62, 0.72, -3.28))
		# Rolled fenders wrap the top of the front idlers and hold the rubber flaps.
		var cover := [-3.34,1.37, -3.54,1.36, -3.68,1.31, -3.76,1.22, -3.79,1.04, -3.75,1.04, -3.72,1.20, -3.65,1.28, -3.53,1.32, -3.34,1.33]
		k._add(m, VehicleModels.extrude_x("core_m1_fender_curve", cover, -0.28, 0.28), cam, null, Vector3(s * 1.34, 0, 0))
		# (turned about Y so its clamp bar and bolts face forward)
		VehicleFittings.mudflap(k, m, Vector3(s * 1.34, 0.90, -3.77), Vector2(0.53, 0.34), Vector3(0.09, PI, 0))
	# skirts: seven bolted panels a side, the first two heavy armoured ones,
	# the front panel raked over the idler; a bolt line along their tops
	var panel := _breakaway_skirt()
	for s: float in [-1.0, 1.0]:
		var sx: float = s * 1.68
		var skirt := k._pivot(m, Vector3(sx, 1.38, -2.25))
		k.front_skirts.append(skirt)
		k._add(skirt, panel[0], cam, null, Vector3.ZERO)
		var plug := k._pivot(skirt, Vector3.ZERO)
		k.skirt_plugs.append(plug)
		k._add(plug, panel[1], cam, null, Vector3.ZERO)
		if k.burnt and s > 0:
			skirt.rotation = Vector3(0.29, 0.04, 0.43)
			plug.visible = false
		for i in 6:
			var z0 := -2.22 + i * 0.84
			var z1 := z0 + 0.82
			var heavy := i == 0
			VehicleEquipment.skirt(k, m, Vector3(sx + (0.0 if heavy else -0.02 * s), 0.94, (z0 + z1) * 0.5), Vector3(0.11 if heavy else 0.06, 0.88, z1 - z0), s, cam)
			for j in 3:
				var bolt := Vector3(sx + s * (0.06 if heavy else 0.035), 1.3, z0 + 0.12 + j * 0.29)
				_skirt_bolt(k, m, bolt, s, cam)
		for j in 4:
			var bolt := Vector3(s * 0.06, -0.08, -1.15 + j * 0.34)
			_skirt_bolt(k, skirt, bolt, s, cam)
		for hinge_z: float in [-1.06, -0.32]:
			k._cyl(skirt, 0.023, 0.023, 0.11, Vector3(s * 0.043, -0.024, hinge_z), VmCore.X90, cam, null, 12, false)
		# the handrail-like lip of the fender over the skirts, a rear mudguard
		# over the sprocket with its rubber flap
		VehicleBody.track_guard(k, m, Vector3(s * 1.64, roof - 0.02, 0.0), Vector3(0.12, 0.05, 7.0), s, cam, null, 0, 0.0, Vector2.ZERO, Vector2.ZERO, false)
		VehicleBody.fender(k, m, Vector3(s * 1.33, 1.08, 3.25), Vector3(0.62, 0.05, 0.5), s, cam)
		VehicleFittings.mudflap(k, m, Vector3(s * 1.33, 0.84, 3.48), Vector2(0.5, 0.42))
		# fuel filler caps on the deck over the sponsons
		VehicleFittings.filler(k, m, Vector3(s * 1.28, roof + 0.02, 1.1), 0.09)
		if not k.wreck and team >= 0:
			# The recognition chevron lies flush on the skirt.
			for end: float in [-1.0, 1.0]:
				VmCore._bar(k, m, Vector3(s * 1.694, 0.84, 0.69), Vector3(s * 1.694, 1.1, 0.69 + end * 0.21), 0.007, 0.045, "paint", Color(0.67, 0.64, 0.5), false)
	k.engine_deck = Vector3(-0.74, roof + 0.06, 3.02)
	k.engine_vent = Vector3(0.24, 1.52, 3.48)
	# --- the engine deck: the big grille doors over the turbine and the
	# transmission, the centre access plate, lifting eyes
	for s: float in [-1.0, 1.0]:
		VehicleFittings.grille(k, m, Vector3(s * 0.74, roof + 0.03, 2.55), Vector2(1.22, 1.5), Vector3(-PI / 2, 0, 0), cam, null, 7)
		VmCore._bx(k, m, Vector3(1.0, 0.03, 0.62), Vector3(s * 0.74, roof + 0.012, 1.25), cam)
		VehicleDoors.pull(k, m, Vector3(s * 0.74, roof + 0.027, 1.1), Vector3.UP, Vector3.RIGHT, 0.12, 0.006, "gunmetal_w")
		VmCore._eye(k, m, Vector3(s * 1.35, roof, 3.3))
	VmCore._bx(k, m, Vector3(0.22, 0.04, 2.2), Vector3(0, roof + 0.015, 2.3), cam)
	# --- the rear plate: the turbine exhaust grille across the middle, the
	# tail light clusters, tow pintle and shackles, the infantry phone box
	VehicleFittings.grille(k, m, Vector3(0, 1.08, 3.56), Vector2(2.0, 0.58), Vector3.ZERO, cam, null, 6)
	for s: float in [-1.0, 1.0]:
		# (each cluster sits in a deep armoured housing)
		VehicleFittings.tail_cluster(k, m, Vector3(s * 1.3, 1.3, 3.5), Vector3(0.3, 0.2, 0.1))
		VmCore._shackle(k, m, Vector3(s * 0.7, 0.62, 3.42), 1.0)
	VehicleMounts.hitch(k, m, Vector3(0, 0.6, 3.5), Vector3(0.18, 0.16, 0.2))
	VmCore._bx(k, m, Vector3(0.24, 0.28, 0.14), Vector3(1.0, 1.24, 3.56), cam)
	if team >= 0:
		# the bumper code on the band across the nose under the glacis and on
		# the back plate under the tail lights: the battalion on the left,
		# the company and vehicle on the right, its number the turret boxes' own
		var code := VehicleMarkings.bumper_code(rng_seed, VehicleMarkings.US_ARMOR, "31" if posmod(rng_seed, 2) == 0 else "24")
		VehicleMarkings.bumper(k, m, code, 0.065, 0.5, 1.03, -3.49, Vector3(0, 0.51, -0.86), 0.42)
		VehicleMarkings.bumper(k, m, code, 0.06, 1.32, 1.155, 3.496, Vector3(0, 0.06, 1), 0.46)
	# --- the turret
	var t := k._pivot(m, Vector3(0, roof, -0.3))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.03, 0.1), 1.1, 1.14, 0.06, "gunmetal_w", null, 22)
	var tr_v := 0.7  # the turret roof
	# the main body: the crew compartment and the long bustle over the deck
	var b0 := [-1.36, -1.3, 1.36, -1.3, 1.46, -1.05, 1.46, 2.32, 1.26, 2.58, -1.26, 2.58, -1.46, 2.32, -1.46, -1.05]
	var b1 := [-1.3, -1.2, 1.3, -1.2, 1.4, -0.98, 1.4, 2.28, 1.2, 2.52, -1.2, 2.52, -1.4, 2.28, -1.4, -0.98]
	k._add(t, VehicleModels.loft("core_m1_tur", b0, b1, 0.04, tr_v), cam, null, Vector3.ZERO)
	# the cheeks: armour blocks either side of the gun shield, swept back in
	# plan, their faces near vertical over a deep undercut
	for s: float in [-1.0, 1.0]:
		var c0 := [0.42, -1.72, 1.46, -1.45, 1.46, -0.7, 0.42, -0.7]
		var c1 := [0.42, -2.36, 1.52, -1.98, 1.52, -0.7, 0.42, -0.7]
		var c2 := [0.42, -2.26, 1.44, -1.9, 1.44, -0.7, 0.42, -0.7]
		var key := "core_m1_cheek_r" if s > 0.0 else "core_m1_cheek_l"
		if s < 0.0:
			c0 = VmCore._mirror(c0)
			c1 = VmCore._mirror(c1)
			c2 = VmCore._mirror(c2)
		k._add(t, VehicleModels.solid(VmCore._rings([c0, c1, c2], [0.06, 0.3, tr_v + 0.012]), key), cam, null, Vector3.ZERO)
		# the seam where the cheek block meets the turret side
		VmCore._bx(k, t, Vector3(0.03, 0.5, 0.03), Vector3(s * 1.5, 0.52, -1.0), "gunmetal_w", null, Vector3.ZERO, false)
		# the roof plate welded over the armour cavity in the cheek (the sight
		# doghouse and the CITV stand on it), and the welds along the cheek's
		# top edges, its face and its flank
		var cover := [0.5, -2.17, 1.36, -1.87, 1.36, -0.78, 0.5, -0.78]
		VmCore._cover(k, t, "core_m1_cav_r" if s > 0.0 else "core_m1_cav_l", cover if s > 0.0 else VmCore._mirror(cover), tr_v + 0.012, 0.02, cam)
		var cheek_weld := VmCore._seated([0.42, -2.26, 1.44, -1.9, 1.44, -0.7, 0.42, -0.7], tr_v + 0.012, 0.008, 0.01, 0, 3)
		for i in cheek_weld.size():
			cheek_weld[i] = (cheek_weld[i] as Vector3) * Vector3(s, 1, 1)
		VmCore._weld(k, t, cheek_weld, cam)
	# the weld round the roof's edge from the cheeks back round the bustle,
	# seated in the joint
	var roof_weld := VmCore._seated(b1, tr_v, 0.008, 0.01, 3, 4)
	roof_weld.push_front(Vector3((roof_weld[0] as Vector3).x, tr_v - 0.01, -0.7))
	roof_weld.append(Vector3((roof_weld[roof_weld.size() - 1] as Vector3).x, tr_v - 0.01, -0.7))
	VmCore._weld(k, t, roof_weld, cam)
	# the gun shield, recessed between the cheeks; the gunner's auxiliary sight
	# port on it, the coax M240 to its right
	var gy := 0.4
	VmCore._bx(k, t, Vector3(0.82, 0.54, 0.5), Vector3(0, gy, -1.82), cam)
	VmCore._bx(k, t, Vector3(0.6, 0.42, 0.06), Vector3(0, gy, -2.08), cam)
	VehicleMounts.sight(k, t, Vector3(0.28, gy + 0.12, -2.12), Vector3(0.12, 0.1, 0.06), [Rect2(Vector2.ZERO, Vector2(0.08, 0.06))], "gunmetal_w")
	VehicleWeapons.coax(k, t, Vector3(0.3, gy - 0.1, -2.18), 0.2, 0.024)
	k.mg_tip = k._tip(t, Vector3(0.3, gy - 0.1, -2.29))
	# the 120 mm: the sleeve in sections with their clamp bands, the bore
	# evacuator, the muzzle and its reference sensor
	var trunnion := Vector3(0, gy, -2.08)
	k.gun_mount = k._pivot(t, trunnion)
	var slide := k._pivot(k.gun_mount, -trunnion)
	# the gun's pleated canvas mantlet cover, from the shield's face to its
	# tie round the sleeve: with the gun, so it lays as the gun elevates
	var boot := k._pivot(slide, Vector3(0, gy, 0))
	VehicleMounts.gun_boot(k, boot, -2.11, 0.2, 0.095, 0.26)
	k._fold(boot)
	VehicleFittings.barrel(k, slide, Vector3(0, gy, -2.3), Vector3(0, gy, -5.32), 0.095, cam, null)
	VehicleFittings.evacuator(k, slide, Vector3(0, gy, -3.82), 0.135, 0.56, cam)
	VehicleWeapons.muzzle_sensor(k, slide, Vector3(0, gy + 0.13, -5.14), Vector3(0.09, 0.07, 0.14), Vector3(0, gy, -5.14), 0.095)
	k.gun_tip = k._tip(slide, Vector3(0, gy, -5.34))
	# --- the roof: the gunner's primary sight doghouse front right with its
	# armoured doors, the commander's independent thermal viewer front left
	k.periscope = Vector3(0.81, tr_v + 0.22, -1.65)
	k._add(t, VehicleModels.loft("core_m1_gps", VmCore._oct(0.5, 1.12, -1.62, -0.8, 0.05), VmCore._oct(0.54, 1.08, -1.48, -0.84, 0.05), tr_v, tr_v + 0.42, 0.025), cam, null, Vector3.ZERO)
	for sx: float in [0.63, 0.99]:
		# (turned about Y so the leaf's finished face looks forward)
		VehicleDoors.leaf(k, t, Vector3(0.24, 0.26, 0.04), Vector3(sx, tr_v + 0.24, -1.56), cam, null, Vector3(-0.3, PI, 0), 2)
	if not k.burnt:
		VmCore._bx(k, t, Vector3(0.4, 0.14, 0.02), Vector3(0.81, tr_v + 0.22, -1.6), "glass" if k.wreck else "armor_glass", (null as Variant) if k.wreck else VehicleMounts.OPTIC, Vector3(0.3, 0, 0), false)
	if citv:
		k._cyl(t, 0.2, 0.22, 0.24, Vector3(-0.78, tr_v + 0.12, -0.95), Vector3.ZERO, "gunmetal_w", null, 14)
	else:
		k._cyl(t, 0.23, 0.24, 0.05, Vector3(-0.78, tr_v + 0.035, -0.95), Vector3.ZERO, cam, null, 18)
	if citv:
		k._add(t, VehicleModels.loft("core_m1_citv", VmCore._oct(-0.98, -0.58, -1.18, -0.74, 0.06), VmCore._oct(-0.95, -0.61, -1.12, -0.77, 0.05), tr_v + 0.24, tr_v + 0.58, 0.02), cam, null, Vector3.ZERO)
	if citv and not k.burnt:
		VmCore._bx(k, t, Vector3(0.26, 0.16, 0.02), Vector3(-0.78, tr_v + 0.42, -1.16), "glass" if k.wreck else "armor_glass", (null as Variant) if k.wreck else VehicleMounts.OPTIC, Vector3.ZERO, false)
	# the commander's station on the right: the cupola ring with its vision
	# blocks, the hatch, the .50 on its mount ahead of it
	var cp := Vector3(0.62, tr_v, 0.3)
	VehicleMounts.cupola(k, t, cp + Vector3(0, 0.08, 0), 0.44, 0.47, 0.16, 6, -1.2, 0.48, cam, null, Vector3(0.13, 0.07, 0.05))
	VmCore._hatch(k, t, cp + Vector3(0, 0.12, 0.04), 0.33, cam)
	k.roof_gun = cp + Vector3(0.0, 0.48, -0.5)
	# (the pintle's cradle goes under the .50's receiver, 10 cm behind roof_gun)
	VehicleMounts.pintle(k, t, cp + Vector3(0, 0.17, -0.44), k.roof_gun + Vector3(0, 0, 0.1), "gunmetal_w", null, Vector2(0.04, 0.05))
	VmCore._m2(k, t, k.roof_gun)
	# the loader's hatch on the left and his M240 on its pintle behind the gun
	# shield kit, the pintle's socket on the roof just ahead of the hatch ring
	var lp := Vector3(-0.66, tr_v, 0.35)
	VmCore._hatch(k, t, lp, 0.34, cam, null, 1.0)
	k._cyl(t, 0.42, 0.42, 0.04, lp + Vector3(0, 0.02, 0), Vector3.ZERO, "gunmetal_w", null, 18, false)
	VehicleMounts.pintle(k, t, lp + Vector3(0, 0.0, -0.5), lp + Vector3(0, 0.42, -0.62), "gunmetal_w", null, Vector2(0.03, 0.04), Vector2(0.08, 0.13))
	VmCore._mmg(k, t, lp + Vector3(0, 0.42, -0.62))
	# the loader's armoured gun shield: the front plate with the gun's slot
	# and a ballistic window over it, and a wing either side splayed out to
	# the front, each with its window, built as the Humvee turret's faces
	var lags := k._pivot(t, lp)
	# (the plate stands clear of the gun's receiver: only the barrel goes
	# through; the wings are hinged on to its edges)
	VmCore._shield_face(k, lags, 0.0, 0.86, 0.74, 0.2, 0.68, [Rect2(-0.05, 0.36, 0.1, 0.13), Rect2(-0.2, 0.545, 0.4, 0.115)], [false, true], cam)
	for s: float in [-1.0, 1.0]:
		var wing := k._pivot(lags, Vector3(s * (0.37 + 0.21 * sin(0.35)), 0.0, -0.86 + 0.21 * cos(0.35)))
		wing.rotation.y = -s * (PI / 2.0 - 0.35)
		VmCore._shield_face(k, wing, 0.0, 0.0, 0.42, 0.21, 0.63, [Rect2(-0.13, 0.4, 0.26, 0.16)], [true], cam)
		k._fold(wing)
	k._fold(lags)
	# the crosswind sensor mast at the back of the roof, the blow-off panels
	# over the ammunition in the bustle, lifting eyes, antennas
	VehicleMounts.mast_segment(k, t, Vector3(0, tr_v + 0.25, 1.85), 0.5, 0.025, "gunmetal_w", null)
	VmCore._bx(k, t, Vector3(0.18, 0.04, 0.04), Vector3(0, tr_v + 0.5, 1.85), "gunmetal_w", null, Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		VmCore._bx(k, t, Vector3(0.9, 0.025, 0.9), Vector3(s * 0.55, tr_v + 0.012, 1.6), cam)
		VmCore._bx(k, t, Vector3(0.92, 0.012, 0.03), Vector3(s * 0.55, tr_v + 0.028, 1.15), "gunmetal_w", null, Vector3.ZERO, false)
		VmCore._eye(k, t, Vector3(s * 1.2, tr_v, -0.75))
		VmCore._eye(k, t, Vector3(s * 1.15, tr_v, 2.2))
		VmCore._antenna(k, t, Vector3(s * 1.08, tr_v, 2.22), 2.1 if s < 0.0 else 1.6)
		# M250 smoke dischargers on the flanks behind the cheeks
		VmCore._smoke(k, t, Vector3(s * 1.54, 0.6, -1.12), -s * 1.05, 3, 2, 0.5, 0.043)
		# stowage boxes along the turret sides, their lids and latches
		VehicleEquipment.storage(k, t, Vector3(s * 1.58, 0.42, 1.3), Vector3(0.24, 0.46, 1.5), cam, null, Vector3.ZERO)
		for height: float in [0.26, 0.48]:
			VmCore._bx(k, t, Vector3(0.026, 0.030, 1.47), Vector3(s * 1.702, height, 1.3), cam, null, Vector3.ZERO, false)
		for z: float in [0.57, 1.30, 2.03]:
			VmCore._bx(k, t, Vector3(0.028, 0.37, 0.031), Vector3(s * 1.701, 0.44, z), cam, null, Vector3.ZERO, false)
		for z: float in [0.9, 1.7]:
			VmCore._bx(k, t, Vector3(0.02, 0.08, 0.05), Vector3(s * 1.71, 0.57, z), "gunmetal_w", null, Vector3.ZERO, false)
		if not k.wreck and team >= 0:
			var stencil := QuadMesh.new()
			stencil.size = Vector2(0.44, 0.18)
			var ink := StandardMaterial3D.new()
			ink.albedo_texture = Pictures.of("res://assets/vehicles/abrams-numbers.png")
			ink.uv1_scale.x = 0.5
			ink.uv1_offset.x = 0.5 * posmod(rng_seed, 2)
			ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			ink.alpha_scissor_threshold = 0.45
			ink.roughness = 0.96
			Res.mi(t, stencil, ink, Vector3(s * 1.704, 0.37, 1.66), Vector3(0, s * PI / 2, 0), false)
	# the bustle rack: a basket round the back of the bustle, packed with kit
	VehicleMounts.basket(k, t, Vector3(0, 0.26, 2.85), Vector3(2.9, 0.42, 0.62))
	# A packed roll flattens where it rests and pinches under each webbing strap.
	_bedroll(k, t, Vector3(-0.57, 0.57, 2.83), 1.17, 0.29, VmCore.BAG)
	_bedroll(k, t, Vector3(0.65, 0.51, 2.87), 0.97, 0.22, VmCore.TAN_BAG)
	if rng_seed % 2 == 0:
		_bedroll(k, t, Vector3(-0.50, 0.91, 2.82), 0.90, 0.18, VmCore.TAN_BAG)
	VmCore._jerry(k, t, Vector3(-1.29, 0.53, 2.84), VmCore.OD, PI / 2)


static var _skirt_meshes: Array[ArrayMesh] = []


## The two flush faces fill the opening in an intact skirt. When the panel
## tears, removing them reveals the steel edge and running gear behind it.
static func _breakaway_skirt() -> Array[ArrayMesh]:
	if not _skirt_meshes.is_empty():
		return _skirt_meshes
	var profile := PackedVector2Array([Vector2(0,-0.88), Vector2.ZERO, Vector2(-1.35,0),
		Vector2(-1.35,-0.16), Vector2(-0.85,-0.88)])
	var center := Vector2(-0.40,-0.395)
	var shell := SurfaceTool.new()
	var fill := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	fill.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	var outline := PackedVector3Array()
	for edge in profile.size():
		for step in 8:
			var point := profile[edge].lerp(profile[(edge + 1) % profile.size()], step / 8.0)
			var ray := (point - center).normalized()
			var rough := 1.0 + 0.12 * sin(ray.angle() * 7.0) + 0.06 * cos(ray.angle() * 11.0)
			var cut := center + ray * rough / (ray / Vector2(0.125,0.078)).length()
			rim.append(Vector3(0,cut.y,cut.x))
			outline.append(Vector3(0,point.y,point.x))
	var middle := Vector3(0,center.y,center.x)
	var half_width := Vector3.RIGHT * 0.055
	for i in rim.size():
		var j := (i + 1) % rim.size()
		for side: float in [-1.0,1.0]:
			var dx := side * half_width
			VehicleModels._tri(shell,outline[i]+dx,outline[j]+dx,rim[j]+dx,middle)
			VehicleModels._tri(shell,outline[i]+dx,rim[j]+dx,rim[i]+dx,middle)
			VehicleModels._tri(fill,middle+dx,rim[i]+dx,rim[j]+dx,middle)
		# The outer edge faces away from the center. The fracture faces into it.
		VehicleModels._tri(shell,outline[i]-half_width,outline[j]-half_width,outline[j]+half_width,middle)
		VehicleModels._tri(shell,outline[i]-half_width,outline[j]+half_width,outline[i]+half_width,middle)
		var steel := (outline[i] + outline[j]) * 0.5
		VehicleModels._tri(shell,rim[i]-half_width,rim[j]-half_width,rim[j]+half_width,steel)
		VehicleModels._tri(shell,rim[i]-half_width,rim[j]+half_width,rim[i]+half_width,steel)
	_skirt_meshes.assign([MeshArrays.commit(shell),MeshArrays.commit(fill)])
	return _skirt_meshes


static func _skirt_bolt(k: VehicleModels, parent: Node3D, at: Vector3, side: float, paint: String) -> void:
	k._cyl(parent, 0.025, 0.023, 0.014, at, VmCore.Z90, paint, null, 10, false)
	k._cyl(parent, 0.014, 0.016, 0.019, at + Vector3.RIGHT * side * 0.009, VmCore.Z90, "gunmetal_w", null, 6, false)


static var _roll_mesh: ArrayMesh


static func _bedroll(k: VehicleModels, parent: Node3D, center: Vector3, length: float, radius: float, cloth: Color) -> void:
	# Whose bedroll it is: each crew's are their own issue and colour.
	var rng := VehicleCargo.kit(k, parent, center, 2)
	if rng != null:
		cloth = VehicleCargo.kit_colour(rng, cloth, VehicleCargo.KIT_CLOTH, 0.4)
	# Coyote and sand shells are dull, greyish tans: at the kit palette's
	# brown the game's sun turned a roll terracotta, the warmest thing on the
	# hull, so a live roll's colour keeps a dull tan's saturation at most.
	if not k.wreck:
		cloth = Color.from_hsv(cloth.h, minf(cloth.s, 0.26), cloth.v)
	if _roll_mesh == null:
		var fabric := SurfaceTool.new()
		fabric.begin(Mesh.PRIMITIVE_TRIANGLES)
		var slices := 36
		var sides := 24
		for i in range(slices + 1):
			var x := -1.0 + 2.0 * i / slices
			var pinch := 0.19 * exp(-pow((absf(x) - 0.55) / 0.095, 2.0))
			for j in sides:
				var a := TAU * j / sides
				var folds := 0.047 * sin(6.0 * a + x * 3.1) + 0.027 * sin(11.0 * a + 2.6 * x)
				var r := 1.0 + folds - pinch - 0.11 * pow(absf(x), 7.0)
				if i == 0 or i == slices:
					r *= 0.88
				fabric.add_vertex(Vector3(x, clampf(r * sin(a), -0.85, 1.0), r * cos(a)))
		for i in slices:
			for j in sides:
				var a := i * sides + j
				var b := i * sides + (j + 1) % sides
				for index: int in [a, b, a + sides, b, b + sides, a + sides]:
					fabric.add_index(index)
		for j in range(1, sides - 1):
			for index: int in [0, j + 1, j, slices * sides, slices * sides + j, slices * sides + j + 1]:
				fabric.add_index(index)
		fabric.generate_normals()
		_roll_mesh = MeshArrays.commit(fabric)
	# A crew's bedroll is a sleeping bag in a nylon shell, not cotton duck:
	# in the canvas finish's warm tone the game's sun turned a tan roll the
	# orange of a terracotta pot, the warmest thing on a tank. (A wreck's
	# stays canvas, which a burnt hulk burns away.)
	var shell := "canvas" if k.wreck else "nylon"
	k._add(parent, _roll_mesh, shell, cloth, center, Vector3.ZERO, Vector3(length * 0.5, radius, radius * 1.12))
	# The wound layers show on its ends as a darker spiral, the rolled
	# cloth's edge winding in to the core.
	k._add(parent, _bedroll_spiral(), shell, cloth.darkened(0.25), center, Vector3.ZERO, Vector3(length * 0.5, radius, radius * 1.12), false)
	for s: float in [-1.0, 1.0]:
		var strap := center + Vector3.RIGHT * s * length * 0.275
		# (webbing, a strap's own weave; a wreck's burnt away with the roll)
		k._add(parent, Res.cyl(1, 1, 0.045, 24), "canvas" if k.wreck else "webbing", cloth.darkened(0.42), strap, VmCore.Z90, Vector3(radius * 0.85, 1, radius * 0.96))
		VmCore._bx(k, parent, Vector3(0.061, 0.036, 0.025), strap + Vector3(0, radius * 0.35, radius * 0.87), "gunmetal_w")


static var _spiral_mesh: ArrayMesh

## Two and a half turns of a rolled cloth's edge on each end of _bedroll's
## mesh (its ends at x = ±1, a little proud of them), within its flattened
## underside.
static func _bedroll_spiral() -> ArrayMesh:
	if _spiral_mesh != null:
		return _spiral_mesh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for side: float in [-1.0, 1.0]:
		for t in 25:
			var f := float(t) / 24.0
			var a := f * TAU * 2.5 * side
			var r := lerpf(0.1, 0.62, f)
			for w: float in [-0.035, 0.035]:
				verts.append(Vector3(side * 1.006, sin(a) * (r + w), cos(a) * (r + w)))
				norms.append(Vector3(side, 0, 0))
			if t > 0:
				var b := verts.size() - 4
				VehicleWheels._tri(idx, verts, Vector3(side, 0, 0), b, b + 1, b + 2)
				VehicleWheels._tri(idx, verts, Vector3(side, 0, 0), b + 1, b + 3, b + 2)
	_spiral_mesh = VehicleWheels._mesh(verts, norms, idx)
	return _spiral_mesh
