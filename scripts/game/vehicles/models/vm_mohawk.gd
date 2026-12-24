class_name VmMohawk
extends RefCounted
## CH-49 Mohawk: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## CH-49 Mohawk, the AW101 Merlin: a long, slab-sided cabin with the rear
## ramp under its upswept tail, three engines on the roof (two either side of
## the gearbox, one behind it), sponsons holding the twin-wheel main gear, a
## twin nosewheel, the five-blade rotor with BERP paddle tips, the four-blade
## tail rotor on the left of the pylon and the tailplane on its right. AAF
## two-tone: olive over grey-green.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var lo := ["aircraft", Color(0.42, 0.44, 0.39)]
	var hi := ["aircraft", Color(0.3, 0.33, 0.24)]
	if team == 1:
		lo = ["aircraft", VmHeli.CSAT_SAND]
		hi = ["aircraft", VmHeli.CSAT_SAND.darkened(0.12)]
	var dark := Color(0.06, 0.06, 0.06)
	var h := VmHeli.Hull.new([
		[-9.8, 1.65, 0.3, 0.3, 0.4],
		[-9.4, 1.68, 0.95, 0.78, 0.92],
		[-8.8, 1.72, 1.25, 1.02, 1.08],
		[-7.9, 1.75, 1.38, 1.15, 1.13],
		[1.6, 1.75, 1.38, 1.15, 1.13],
		[2.6, 1.95, 1.36, 0.95, 0.95],
		[4.6, 2.35, 1.0, 0.62, 0.48],
		[8.4, 2.6, 0.42, 0.36, 0.3],
		[9.73, 2.7, 0.3, 0.3, 0.25],
	], 12, 3.0)
	# A Merlin's two pilots sit side by side right behind the windscreen,
	# their helmets up under its top edge: the hull's roof comes down under
	# it and it is clear (an opaque one read as a navy box, nobody flying);
	# the side and chin windows stay tinted. Wrecks keep the solid hull and
	# the old glass. (The sunk hull's panel joints are the solid hull's, less
	# the one under the windscreen.)
	var crew := not (k.wreck or k.burnt)
	if crew:
		VmHeli._hull(k, m, VmHeli._sunk(h, -9.5, -8.55, 0.35, true), "heli_mo_pit_body", lo[0], lo[1], 0.0, [1.6, 4.6])
	else:
		VmHeli._hull(k, m, h, "heli_mo_body", lo[0], lo[1])
	# the olive upper half of the scheme
	VmHeli._patch(k, m, h, "heli_mo_top", -8.6, 9.73, 0.55, 5.45, hi[0], hi[1], 0.005, 0.03, 1.0)
	# the cockpit: windscreen, chin windows, side windows
	if crew:
		var ws: Variant = VmHeli._pane(k, m, h, "heli_mo_wind", -9.6, -8.55, 0.65, 5.35, null, 0.012, 0.05, 1.0)
		VmHeli._pilots(k, m, "heli_mo_pit", ws, [[-9.4, 1.75, 0.22, 0.55, 0.4, 2.0, 2.0, 0.3], [-9.0, 1.78, 0.32, 0.72, 0.45, 2.0, 2.0, 0.5],
			[-8.55, 1.78, 0.34, 0.8, 0.45, 2.0, 2.0, 0.55]], -8.65)
	else:
		VmHeli._patch(k, m, h, "heli_mo_wind", -9.6, -8.55, 0.65, 5.35, "glass", null, 0.012, 0.05, 1.0)
	VmHeli._wipers(k, m, h, -9.6, -8.55, 0.65, 5.35)
	for t: float in [1.6, 3.0, 4.4]:
		VmHeli._patch(k, m, h, "heli_mo_post%d" % int(t * 10), -9.6, -8.55, t - 0.05, t + 0.05, hi[0], hi[1], 0.022, 0.02, 1.0)
	VmHeli._patch(k, m, h, "heli_mo_chin", -9.55, -8.75, -2.2, -1.25, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, m, h, "heli_mo_side", -8.45, -7.45, -0.35, 1.5, "glass", null, 0.012, 0.05)
	# the cabin door (right, forward), windows down both sides
	for z: float in [-6.85, -5.25]:
		VmHeli._patch(k, m, h, "heli_mo_dseam%d" % int(-z * 10), z - 0.015, z + 0.015, -2.0, 1.7, "gunmetal_w", null, 0.01, 0.03, 1.0)
	var slid := 0.0 if k.wreck or k.burnt else 1.6
	var mrng := VehicleCargo.kit(k, m, Vector3(1.3, 1.6, -6.0), 72)
	if mrng != null and mrng.randf() < 0.25:
		slid = 0.0
	if slid > 0.0:
		# the cabin door slid back along its sill rail, as the Merlin flies
		# with it open: the dark cabin, its floor and three troop seats facing
		# out of it, the door outboard over the cabin's next window
		VmHeli._cabin(k, m, h, "heli_mo_cab", -6.82, -5.28, -1.98, 1.68, -1.35, Vector3(-0.75, -0.45, 0.7), 3, Color(0.43, 0.41, 0.32), 1.0)
		VmHeli._patch(k, m, h, "heli_mo_door", -6.85 + slid, -5.25 + slid, -2.0, 0.55, lo[0], lo[1], 0.03, 0.01, 1.0)
		VmHeli._patch(k, m, h, "heli_mo_doorhi", -6.85 + slid, -5.25 + slid, 0.55, 1.7, hi[0], hi[1], 0.03, 0.01, 1.0)
		VmHeli._patch(k, m, h, "heli_mo_dwin", -6.35 + slid, -5.75 + slid, 0.15, 0.9, "glass", null, 0.042, 0.05, 1.0)
	VmHeli._door_rail(k, m, h, -6.9, -3.8 + slid * 0.14, -2.05, -1.95, 0.014, 0.03, 1.0)
	for i in 6:
		var zc := -6.05 + i * 1.32
		VmHeli._patch(k, m, h, "heli_mo_cw%d" % i, zc - 0.3, zc + 0.3, 0.15, 0.9, "glass", null, 0.012, 0.03, -1.0 if slid > 0.0 and i == 0 else 0.0)
	# the ramp: hinge line, its edges
	VmHeli._patch(k, m, h, "heli_mo_hinge", 1.55, 1.65, 7.6, 10.4, "gunmetal_w", null, 0.012, 0.03, 1.0)
	for t: float in [7.7, 10.3]:
		VmHeli._patch(k, m, h, "heli_mo_redge%d" % int(t * 10), 1.6, 4.6, t - 0.05, t + 0.05, "gunmetal_w", null, 0.01, 0.03, 1.0)
	# sponsons with the twin-wheel main gear, the twin nosewheel. Each is a
	# moulded fairing, its section rounded over the bilge and the shoulder
	# and shaded round: in six flat facets it read from above as a pale
	# hexagonal drop tank hung on the flank.
	for s: float in [-1.0, 1.0]:
		var base := [1.25, 0.66, 1.62, 0.665, 1.88, 0.7, 2.04, 0.8, 2.13, 0.96, 2.15, 1.14, 2.13, 1.3, 2.05, 1.42, 1.9, 1.52, 1.6, 1.57, 1.25, 1.58]
		if k.wreck:
			# (a wreck's keep their old facets)
			base = [1.25, 0.66, 1.9, 0.7, 2.14, 0.95, 2.14, 1.3, 1.92, 1.52, 1.25, 1.58]
		var rings := []
		for zf: Array in [[-1.95, 0.25], [-1.25, 0.88], [-0.8, 1.0], [1.0, 1.0], [1.6, 0.82], [2.35, 0.28]]:
			var pts := []
			for i in range(0, base.size(), 2):
				pts.append(s * (1.25 + (float(base[i]) - 1.25) * float(zf[1])))
				pts.append(1.12 + (float(base[i + 1]) - 1.12) * float(zf[1]))
			rings.append(VmCore.ring_z(pts, float(zf[0])))
		if k.wreck:
			k._add(m, VehicleModels.solid(rings, "heli_mo_spon%s" % ("r" if s > 0.0 else "l")), lo[0], lo[1], Vector3.ZERO)
		else:
			# (in the scheme's upper colour, as the Merlin's green runs down
			# over its sponsons: in the pale belly colour they stood out from
			# above as a pair of drop tanks)
			k._add(m, VehicleModels.solid(rings, "heli_mo_sponson%s" % ("r" if s > 0.0 else "l"), true), hi[0], hi[1], Vector3.ZERO)
		VmHeli._gear(k, m, Vector3(s * 1.78, 0.72, 0.0), Vector3(s * 1.8, 0.38, 0.12), 0.38, 0.22, true)
		VmPlane.nav_light(k, m, Vector3(s * 2.15, 1.3, -0.5), Vector3(0.05, 0.06, 0.06), s)
		VehicleFrames.step(k, m, Vector3(s * 1.4, 0.66, -6.0), Vector2(0.14, 0.32))
		k._team_mark(m, team, Vector3(s * 0.4, 2.6, 7.4), Vector3(0.02, 0.26, 0.9))
	VmHeli._gear(k, m, Vector3(0, 0.72, -8.3), Vector3(0, 0.32, -8.45), 0.32, 0.18, true)
	# the hoist over the door, the radome, pitots
	k._box(m, Vector3(0.55, 0.2, 0.32), Vector3(1.35, 3.0, -6.1), "gunmetal_w", null, Vector3(0, 0, -0.45))
	# the cable hanging from the hoist's arm, its hook block at the bottom
	VehicleFrames.tube(k, m, Vector3(1.62, 2.95, -6.1), Vector3(1.62, 2.61, -6.1), 0.008, "metal_dark", null, 6, false)
	k._box(m, Vector3(0.06, 0.08, 0.045), Vector3(1.62, 2.58, -6.1), "gunmetal_w", null, Vector3.ZERO, false)
	VehicleMounts.radome(k, m, Vector3(0, 0.88, -8.95), Vector3(1.3, 0.55, 1.3) * 0.9, lo[0], (lo[1] as Color).darkened(0.1))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.55, 2.35, -9.45), Vector3(s * 0.55, 2.32, -10.0), 0.02, "steel", null)
	# the roof: gearbox fairing, three engines, their intakes and exhausts
	# (the AW101's gearbox and engine cowlings are moulded, rounded over
	# their shoulders, and come down to the cabin roof all round)
	k._add(m, VehicleModels.loft("heli_mo_roof", [-0.95, -5.5, 0.95, -5.5, 1.15, -4.7, 1.15, 1.2, 0.8, 2.3, -0.8, 2.3, -1.15, 1.2, -1.15, -4.7],
		[-0.6, -5.05, 0.6, -5.05, 0.82, -4.35, 0.82, 0.9, 0.5, 1.8, -0.5, 1.8, -0.82, 0.9, -0.82, -4.35], 2.8, 3.6, 0.22, 0.0, true), hi[0], hi[1], Vector3.ZERO)
	VmHeli._skirt(k, m, h, "heli_mo_rskirt", [-0.95, -5.5, 0.95, -5.5, 1.15, -4.7, 1.15, 1.2, 0.8, 2.3, -0.8, 2.3, -1.15, 1.2, -1.15, -4.7], 2.8, 0.3, hi[0], hi[1])
	VmHeli._cowl_top(k, m, [-0.6, -5.05, 0.6, -5.05, 0.82, -4.35, 0.82, 0.9, 0.5, 1.8, -0.5, 1.8, -0.82, 0.9, -0.82, -4.35], 3.6, 0.22, [-4.0, -3.1, -1.9, -0.9], VmHeli._patchwork(k, 5, 1), hi[0], hi[1])
	var eng := VmHeli.Hull.new([[-4.75, 3.25, 0.3, 0.3, 0.3], [-4.55, 3.25, 0.38, 0.4, 0.36], [-1.9, 3.25, 0.38, 0.4, 0.36], [-1.3, 3.25, 0.3, 0.32, 0.28]], 10, 2.4)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.cowling(k, m, eng.sections(), Vector3(s * 0.98, 0, 0), hi[0], hi[1])
		VehicleAircraft.intake_face(k, m, Vector3(s * 0.98, 3.25, -4.76), 0.27, Vector3.FORWARD, 0.1)
		VehicleAircraft.turbine_exhaust(k, m, Vector3(s * 1.0, 3.25, -1.45), Vector3(s * 1.42, 3.3, -1.0), 0.2, 0.18)
	k._add(m, VehicleModels.loft("heli_mo_eng2", [-0.45, -0.9, 0.45, -0.9, 0.5, 1.9, -0.5, 1.9], [-0.3, -0.75, 0.3, -0.75, 0.34, 1.6, -0.34, 1.6], 3.5, 4.0, 0.14, 0.0, true), hi[0], hi[1], Vector3.ZERO)
	VmHeli._cowl_top(k, m, [-0.3, -0.75, 0.3, -0.75, 0.34, 1.6, -0.34, 1.6], 4.0, 0.14, [0.4], VmHeli._patchwork(k, 2, 2), hi[0], hi[1])
	k._box(m, Vector3(0.5, 0.3, 0.04), Vector3(0, 3.78, -0.92), "plain", dark, Vector3(-0.3, 0, 0), false)
	VehicleAircraft.turbine_exhaust(k, m, Vector3(-0.3, 3.7, 1.7), Vector3(-0.6, 3.75, 2.3), 0.18, 0.16)
	# mast, the IR jammer, antennas
	VehicleRotors.mast(k, m, Vector3(0, 4.1, -2.5), 0.2, 0.26, 0.6, [Vector2(3.95, 0.42)])
	VehicleFittings.antenna(k, m, Vector3(0, 2.95, 4.0), 0, Vector3(0, 0.4, 0.3), 0.014, "gunmetal_w", null, "whip")
	k._box(m, Vector3(0.03, 0.22, 0.32), Vector3(0, 3.05, 6.0), "gunmetal_w")
	VehicleFittings.antenna(k, m, Vector3(0, 0.64, -3.0), 0, Vector3(0, -0.32, 0.3), 0.012, "gunmetal_w", null, "whip")
	# the tail pylon, the tail rotor on its left, the tailplane on its right
	k._add(m, VehicleModels.extrude_x("heli_mo_pylon", [7.95, 2.6, 9.75, 2.5, 10.15, 5.3, 9.3, 5.45], -0.16, 0.16, 0.05), hi[0], hi[1], Vector3.ZERO)
	# the national insignia on the cabin's flanks aft, the serial on the
	# pylon, the side engines' soot streaking back down the roof's flanks
	var style := VmHeli._insignia_style(team, true)
	VmHeli._flank_paint(k, m, h, 2.1, 1.95, VehicleAircraft.insignia(style, 0.4, Color(0.17, 0.22, 0.15), Color(0.62, 0.63, 0.55)), 0.0, 0 if style == VehicleAircraft.INSIGNIA_ROUNDEL else 2)
	VmHeli._fin_paint(k, m, 0.16, 9.25, 3.55, [[VehicleAircraft.lettering(VmHeli._number(k, "1042", ["1", "0", "0123456789", "0123456789"], 13), 0.3, "tail"), Color(0.14, 0.16, 0.12)]])
	VmHeli._flank_soot(k, m, h, -0.85, 2.5, 3.4, 0.5, hi[0], hi[1], 0.008)
	# (from under the olive top, in the grey-green they run down over)
	VmHeli._weep(k, m, h, -5.0, 0.8, 2.2, 4, 1.1, lo[0], lo[1])
	VmHeli._tailplane(k, m, Vector3(0.1, 4.97, 9.15), 0.9, 0.6, 2.25, 0.1, hi[0], hi[1], 0.2, false, false)
	k._add(m, VehicleModels.extrude_x("heli_mo_tendp", [9.3, 4.75, 9.95, 4.75, 10.05, 5.25, 9.55, 5.25], -0.025, 0.025), hi[0], hi[1], Vector3(2.35, 0, 0))
	VehicleFittings.dome_light(k, m, Vector3(0, 5.5, 9.45), 0.07, VmHeli._beacon(k))
	VmHeli._tail_rotor(k, m, Vector3(-0.22, 4.68, 9.55), 4, 2.0, 0.3, -1.0, 0.2)
	k._cyl(k.tail_rotor, 0.14, 0.22, 0.14, Vector3(-0.12, 0, 0), Vector3(0, 0, PI / 2), "gunmetal_w", null, 10)
	# the rotor: five BERP blades under a domed hub cap
	VmHeli._rotor(k, m, Vector3(0, 4.45, -2.5), 5, 9.3, 0.62, true, 0.25, 0.026, 0.5, 2)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.2, 0), 0.36, 0.5, 0.18, 10)
