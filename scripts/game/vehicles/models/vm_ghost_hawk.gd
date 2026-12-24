class_name VmGhostHawk
extends RefCounted
## UH-80 Ghost Hawk: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## UH-80 Ghost Hawk, the stealth Black Hawk: faceted panels over a UH-60's
## lines - the angular nose and windscreens, a tumblehome cabin with its
## sliding doors, engines under a faceted top fairing, a hub cap on the
## four-blade rotor, the canted tail rotor high on the pylon over a
## stabilator, fixed main gear and a tailwheel, miniguns in the gunners'
## windows. stub: the ESSS stub wings with four rocket pods.
static func build(k: VehicleModels, team: int, stub: bool) -> void:
	var m := k.root
	var pc := VmHeli._air(team, VmHeli.NATO_BLACK)
	var mat: String = pc[0]
	var col: Variant = pc[1]
	var dark := Color(0.06, 0.06, 0.06)
	var h := VmHeli.Hull.new([
		[-7.0, 1.22, 0.1, 0.1, 0.12],
		[-6.6, 1.27, 0.62, 0.42, 0.52],
		[-5.9, 1.4, 0.95, 0.66, 0.76],
		[-5.2, 1.52, 1.07, 0.98, 0.92],
		[-4.4, 1.56, 1.13, 1.0, 1.0],
		[-2.0, 1.56, 1.18, 1.0, 1.0],
		[0.6, 1.6, 1.14, 0.95, 0.98],
		[1.9, 1.78, 0.84, 0.74, 0.6],
		[3.3, 1.98, 0.46, 0.44, 0.36],
		[6.6, 2.08, 0.3, 0.32, 0.27],
		[7.7, 2.18, 0.2, 0.26, 0.2],
	], 8, 2.6, PI / 8)
	# Windscreens: the front panes over the nose, the cockpit door windows,
	# the eyebrow windows in the roof. A Black Hawk's two pilots sit side by
	# side under the eyebrows, and from above a player sees their helmets
	# through the windscreen and the roof panes over the glareshield (opaque
	# panes read as a navy box, nobody flying): the hull's roof comes down
	# under those panes and they are clear; the door windows stay tinted.
	# Wrecks keep the solid hull and the old glass.
	var crew := not (k.wreck or k.burnt)
	var pit: VmHeli.Hull = VmHeli._sunk(h, -6.45, -4.5, 0.3, true) if crew else h
	VmHeli._hull(k, m, pit, "heli_gh_body" + ("_pit" if crew else ""), mat, col)
	if crew:
		# (the sunk sill under the windscreen in the cockpit's dark, not a
		# pale ledge of hull paint)
		VmHeli._patch(k, m, pit, "heli_gh_floor", -6.44, -4.51, 0.06, 2.94, "plain_dark", Color(0.12, 0.125, 0.13), 0.004, 0.02, 1.0)
		var ws: Variant = VmHeli._pane(k, m, h, "heli_gh_wind", -6.5, -5.28, 0.06, 2.94, null, 0.012, 0.05, 1.0)
		var brow: Variant = VmHeli._pane(k, m, h, "heli_gh_eyeb", -5.25, -4.55, 1.08, 1.92, null, 0.012, 0.05, 1.0)
		k._restyle(brow, VmPlane.clear_glass(VmHeli.PIT_GLASS))
		k._unshadow(brow)
		for s: float in [1.0, -1.0]:
			VmPlane.cockpit(k, m, "heli_gh_pit%s" % ("r" if s > 0.0 else "l"), [[-6.4, 1.3, 0.18, 0.5, 0.3, 2.0, 2.0, s * 0.22],
				[-5.6, 1.48, 0.3, 0.75, 0.4, 2.0, 2.0, s * 0.4], [-4.55, 1.55, 0.32, 0.76, 0.4, 2.0, 2.0, s * 0.45]],
				ws, [-4.85], VmHeli.PIT_GLASS, 0.4, Color(0.3, 0.31, 0.28), Color(0.4, 0.42, 0.33), false, false)
		VmHeli._pedestal(k, m, [[-6.4, 1.3, 0.18, 0.5, 0.3, 2.0, 2.0, 0.22], [-5.6, 1.48, 0.3, 0.75, 0.4, 2.0, 2.0, 0.4],
			[-4.55, 1.55, 0.32, 0.76, 0.4, 2.0, 2.0, 0.45]], -4.85)
	else:
		VmHeli._patch(k, m, h, "heli_gh_wind", -6.5, -5.28, 0.06, 2.94, "glass", null, 0.012, 0.05, 1.0)
	VmHeli._wipers(k, m, h, -6.5, -5.28, 0.06, 2.94)
	VmHeli._patch(k, m, h, "heli_gh_post", -6.5, -5.28, 1.45, 1.55, mat, col, 0.022, 0.02, 1.0)
	VmHeli._patch(k, m, h, "heli_gh_side", -5.1, -3.82, -0.55, 0.84, "glass", null, 0.012, 0.05)
	if not crew:
		VmHeli._patch(k, m, h, "heli_gh_eyeb", -5.25, -4.55, 1.08, 1.92, "glass", null, 0.012, 0.05, 1.0)
	VmHeli._patch(k, m, h, "heli_gh_eyep", -5.25, -4.55, 1.47, 1.53, mat, col, 0.02, 0.02, 1.0)
	# door seams, the gunners' windows (open), the sliding cabin doors
	for z: float in [-5.2, -3.7, -2.8, -0.8]:
		VmHeli._patch(k, m, h, "heli_gh_seam%d" % int(z * 10), z - 0.014, z + 0.014, -1.7, 0.96, "gunmetal_w", null, 0.008)
	VmHeli._patch(k, m, h, "heli_gh_seamb", -2.8, -0.8, -1.72, -1.66, "gunmetal_w", null, 0.008)
	# (the gunners' open windows dark like the cabin behind the doors; a
	# wreck's as it was)
	VmHeli._patch(k, m, h, "heli_gh_gunwin", -3.5, -2.92, -0.3, 0.8, "plain" if k.wreck or k.burnt else "plain_dark", dark if k.wreck or k.burnt else Color(0.05, 0.05, 0.055), 0.006)
	# the Ghost Hawk flies with its cabin doors slid back, the troops sat in
	# the doorways on outward-facing seats: the dark cabin, its floor and two
	# seats a side show where the door was; the door rides outboard on its
	# rail over the cabin's rear, its window with it, the rail run on to it.
	# A crew shuts a door for the transit leg, about one side in four (from
	# the kit seed), so a flight of them isn't one mould. Wrecks stay shut.
	var slid: Array[float] = [0.0, 0.0]
	for si in 2:
		var s := 1.0 if si == 0 else -1.0
		if k.wreck or k.burnt:
			continue
		var rng := VehicleCargo.kit(k, m, Vector3(s, 1.5, -2.0), 71)
		slid[si] = 0.0 if rng != null and rng.randf() < 0.25 else 1.35
		if slid[si] > 0.0:
			VmHeli._cabin(k, m, h, "heli_gh_cab", -2.78, -1.47, -1.64, 0.92, -1.3, Vector3(-0.8, -0.62, 0.02), 2, Color(0.36, 0.34, 0.26), s)
			VmHeli._patch(k, m, h, "heli_gh_door", -2.8 + slid[si], -0.8 + slid[si], -1.66, 0.93, mat, col, 0.03, 0.01, s)
			VmHeli._patch(k, m, h, "heli_gh_dwino", -2.45 + slid[si], -1.2 + slid[si], -0.05, 0.76, "glass", null, 0.042, 0.03, s)
			VmHeli._door_rail(k, m, h, -2.85, 0.6, 0.9, 0.98, 0.02, 0.03, s)
	for si in 2:
		if slid[si] == 0.0:
			VmHeli._patch(k, m, h, "heli_gh_dwin", -2.45, -1.2, -0.05, 0.76, "glass", null, 0.012, 0.03, 1.0 if si == 0 else -1.0)
			VmHeli._door_rail(k, m, h, -2.85, 0.3, 0.9, 0.98, 0.02, 0.03, 1.0 if si == 0 else -1.0)
	# the top fairing over the gearbox, the engines either side of it; their
	# top edges are broken, as the cowlings' formed panels are, not knife-sharp
	k._add(m, VehicleModels.loft("heli_gh_top", [-0.75, -3.7, 0.75, -3.7, 0.98, -2.9, 0.98, 0.9, 0.6, 1.8, -0.6, 1.8, -0.98, 0.9, -0.98, -2.9],
		[-0.42, -3.15, 0.42, -3.15, 0.6, -2.55, 0.6, 0.55, 0.32, 1.25, -0.32, 1.25, -0.6, 0.55, -0.6, -2.55], 2.45, 3.12, 0.2, 0.0, true), mat, col, Vector3.ZERO)
	VmHeli._skirt(k, m, h, "heli_gh_tskirt", [-0.75, -3.7, 0.75, -3.7, 0.98, -2.9, 0.98, 0.9, 0.6, 1.8, -0.6, 1.8, -0.98, 0.9, -0.98, -2.9], 2.45, 0.4, mat, col)
	VmHeli._cowl_top(k, m, [-0.42, -3.15, 0.42, -3.15, 0.6, -2.55, 0.6, 0.55, 0.32, 1.25, -0.32, 1.25, -0.6, 0.55, -0.6, -2.55], 3.12, 0.2, [-2.55, -1.45, 0.0], VmHeli._patchwork(k, 4, 1), mat, col)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.loft("heli_gh_eng", [-0.36, -2.3, 0.36, -2.3, 0.4, 0.75, -0.4, 0.75], [-0.24, -2.1, 0.24, -2.1, 0.26, 0.6, -0.26, 0.6], 2.48, 3.08, 0.15, 0.0, true), mat, col, Vector3(s * 0.78, 0, 0))
		VmHeli._skirt(k, m, h, "heli_gh_eskirt%s" % ("r" if s > 0.0 else "l"), [-0.36, -2.3, 0.36, -2.3, 0.4, 0.75, -0.4, 0.75], 2.48, 0.45, mat, col, s * 0.78)
		VmHeli._cowl_top(k, m, [-0.24, -2.1, 0.24, -2.1, 0.26, 0.6, -0.26, 0.6], 3.08, 0.15, [-0.85], VmHeli._patchwork(k, 2, 4 + int(s)), mat, col, s * 0.78)
		# the engine inlet in the cowling's raked face, behind a louvred screen
		# (the stealth airframe's inlets are screened against radar and grit),
		# not a black plate standing off it
		VehicleFittings.grille(k, m, Vector3(s * 0.78, 2.77, -2.235), Vector2(0.36, 0.34), Vector3(-2.82, 0, 0), mat, col, 6)
		# the shrouded exhausts, turned out and up
		k._add(m, VehicleModels.loft("heli_gh_exh", [-0.24, 0.0, 0.24, 0.0, 0.2, 0.8, -0.2, 0.8], [-0.18, 0.05, 0.18, 0.05, 0.14, 0.7, -0.14, 0.7], 0.0, 0.34), "gunmetal_w", null, Vector3(s * 0.82, 2.66, 0.7), Vector3(0, s * 0.35, 0))
		k._box(m, Vector3(0.24, 0.03, 0.5), Vector3(s * 0.95, 3.01, 1.12), "plain", dark, Vector3(0, s * 0.35, 0), false)
	# mast, swashplate, the IR jammer behind, wire cutters, pitots
	VehicleRotors.mast(k, m, Vector3(0, 3.3, -2.0), 0.16, 0.2, 0.55, [Vector2(3.28, 0.34)])
	k._cyl(m, 0.13, 0.15, 0.3, Vector3(0, 3.24, 1.05), Vector3.ZERO, "gunmetal_w", null, 8)
	VehicleAircraft.wire_cutter(k, m, Vector3(0.04, 0.42, 0.08), Vector3(0, 2.75, -4.62), Vector3(0.5, 0, 0))
	VehicleAircraft.wire_cutter(k, m, Vector3(0.04, 0.3, 0.08), Vector3(0, 0.9, -6.2), Vector3(-0.6, 0, 0))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.32, 1.72, -6.2), Vector3(s * 0.32, 1.7, -6.95), 0.018, "steel", null)
		# steps, the cabin door's grab handle, the navigation lights
		VehicleFrames.step(k, m, Vector3(s * 1.2, 0.7, -4.6), Vector2(0.12, 0.3))
		VmPlane.nav_light(k, m, Vector3(s * 1.12, 2.3, -4.2), Vector3(0.05, 0.05, 0.06), s)
		var ds: float = slid[0 if s > 0.0 else 1]
		VehicleDoors.pull(k, m, Vector3(s * (1.1 + ds * 0.022), 1.4, -2.65 + ds), Vector3(s, 0, 0), Vector3.BACK, 0.3)
	# the tail pylon, the canted tail rotor high on its right, the stabilator
	k._add(m, VehicleModels.extrude_x("heli_gh_pylon", [6.3, 2.25, 7.85, 2.2, 8.32, 4.3, 7.62, 4.42], -0.14, 0.14, 0.04), mat, col, Vector3.ZERO)
	# the Army serial on the pylon, low-visibility grey on the black; the
	# engines' soot streaking back over the boom from the turned-out exhausts
	var ink: Color = (col as Color).lightened(0.22) if col is Color else Color(0.36, 0.34, 0.28)
	VmHeli._fin_paint(k, m, 0.14, 7.2, 3.1, [[VehicleAircraft.lettering(VmHeli._number(k, "20316", ["12", "0123456789", "0123456789", "0123456789", "0123456789"], 12), 0.2, "tail"), ink]])
	VmHeli._flank_soot(k, m, h, 1.3, 2.22, 2.6, 0.42, mat, col)
	VmHeli._weep(k, m, h, -3.4, 0.4, 2.2, 3, 1.0, mat, col)
	k._add(m, VehicleModels.loft("heli_gh_tgb", [-0.12, -0.35, 0.12, -0.35, 0.12, 0.35, -0.12, 0.35], [-0.06, -0.25, 0.06, -0.25, 0.06, 0.25, -0.06, 0.25], 0.0, 0.18), mat, col, Vector3(0.12, 3.48, 7.95), Vector3(0, 0, -PI / 2))
	var cant := k._pivot(m, Vector3(0.36, 3.48, 7.95))
	cant.rotation.z = 0.35
	VmHeli._tail_rotor(k, cant, Vector3.ZERO, 4, 1.68, 0.25, 1.0, 0.3)
	k._cyl(k.tail_rotor, 0.16, 0.24, 0.12, Vector3(0.14, 0, 0), Vector3(0, 0, -PI / 2), mat, col, 8)
	VmHeli._tailplane(k, m, Vector3(0, 2.265, 7.3), 1.02, 0.6, 2.1, 0.09, mat, col, 0.4)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("heli_gh_endp", [7.68, 0.0, 8.32, 0.0, 8.5, 0.62, 8.08, 0.62], -0.03, 0.03), mat, col, Vector3(s * 2.1, 2.27, 0), Vector3(0, 0, -s * 0.38))
		k._team_mark(m, team, Vector3(s * 0.4, 2.06, 4.6), Vector3(0.02, 0.24, 0.8))
	VehicleFittings.antenna(k, m, Vector3(0, 2.4, 3.6), 0, Vector3(0, 0.32, 0.3), 0.014, "gunmetal_w", null, "whip")
	k._box(m, Vector3(0.03, 0.2, 0.3), Vector3(0, 2.48, 5.6), "gunmetal_w", null, Vector3(0, 0, 0))
	VehicleFittings.dome_light(k, m, Vector3(0, 4.45, 7.65), 0.06, VmHeli._beacon(k))
	# the tailwheel on its leg and drag brace
	VehicleAircraft.tailwheel(k, m, Vector3(0, 1.88, 6.05), Vector3(0, 0.24, 6.48), Vector2(0.24, 0.16), 0.06, Vector3(0, 1.84, 5.55), 0.04)
	k._wheel(m, Vector3(0, 0.24, 6.48), 0.24, 0.16)
	# main gear: drag beams and shock struts under faceted fairings, faceted
	# hub covers
	for s: float in [-1.0, 1.0]:
		var wp := k._wheel(m, Vector3(s * 1.48, 0.38, -3.95), 0.38, 0.26)
		VehicleAircraft.trailing_gear(k, m, Vector3(s * 0.78, 0.68, -4.35), Vector3(s * 1.08, 1.3, -3.8), Vector3(s * 1.48, 0.38, -3.95), Vector2(0.38, 0.26), 0.07, 0.08, "gunmetal_w", null, Vector3(0.22, 0.62, 0.3), mat, col, wp, 0.3, 8, Vector2(0.61, 0.977))
	# door guns: miniguns on swing-out mounts in the gunners' windows. The
	# mount's arm is hinged on the window's forward frame and swung out, its
	# pintle socket at the end under the gun, a strut down to the skin taking
	# the recoil; each gun feeds from inboard (the feeder turned to the
	# cabin's side), its chute running back in through the window to the
	# ammunition box on the floor
	for s: float in [-1.0, 1.0]:
		var gp := Vector3(s * 1.34, 1.62, -3.05)
		var hinge := Vector3(s * 1.1, 1.36, -3.42)
		var socket := gp + Vector3(0, -0.215, 0)
		k._cyl(m, 0.026, 0.026, 0.16, hinge, Vector3.ZERO, "gunmetal_w", null, 8)
		VmHeli._tube(k, m, hinge, socket + Vector3(0, -0.05, 0), 0.024, "gunmetal_w", null, 8)
		VmHeli._tube(k, m, socket + Vector3(0, -0.07, 0), Vector3(s * 1.17, 1.08, -3.0), 0.016, "gunmetal_w", null, 6)
		k._cyl(m, 0.03, 0.028, 0.12, socket + Vector3(0, -0.04, 0), Vector3.ZERO, "gunmetal_w", null, 10)
		k._cyl(m, 0.034, 0.034, 0.016, socket + Vector3(0, 0.028, 0), Vector3.ZERO, "metal_dark", null, 10, false)
		var chute: Array[Vector3] = [Vector3(-s * 0.1, -0.07, 0.1), Vector3(-s * 0.17, -0.14, 0.06), Vector3(-s * 0.27, -0.2, 0.0)]
		var tip := VmHeli._minigun(k, m, gp, 0.7, true, -s, chute)
		if s > 0.0:
			k.mg_tip = k._tip(m, tip)
	if stub:
		# the External Stores Support System: anhedral stub wings over the
		# cabin's rear, braced to the floor, two pylons and two pods a side;
		# each wing a thick aerofoil drooping 6 degrees, its tip rounded off
		VehicleAirfoils.surface(k, m, [[Vector3(0.93, 2.275, -0.54), 0.88, 0.18], [Vector3(3.07, 2.06, -0.54), 0.88, 0.18], [Vector3(3.11, 2.056, -0.48), 0.76, 0.11]], mat, col)
		for s: float in [-1.0, 1.0]:
			k._box(m, Vector3(0.3, 0.24, 1.0), Vector3(s * 1.05, 2.3, -0.1), mat, col)
			VmHeli._tube(k, m, Vector3(s * 2.3, 2.08, -0.1), Vector3(s * 1.1, 0.95, -0.1), 0.045, "gunmetal_w", null, 6)
			for j in 2:
				var px: float = s * (1.7 + j * 0.95)
				var py: float = 2.16 - (absf(px) - 2.0) * 0.1
				VehicleAircraft.hardpoint(k, m, Vector3(px, py - 0.06, -0.1), 0.62, 0.24, null, 0.2, 0.1, "gunmetal_w", 0.04)
				VmHeli._rocket_pod(k, m, Vector3(px, py - 0.5, -0.2), 0.2, 1.7, "paint", Color(0.3, 0.32, 0.27), 7 if j == 0 else 19)
	# the rotor: four blades with swept tips under a faceted hub cap
	VmHeli._rotor(k, m, Vector3(0, 3.62, -2.0), 4, 8.18, 0.53, true, PI / 4, 0.02, 0.42, 1)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.22, 0), 0.5, 0.84, 0.2, 8, mat, col, false, Vector3(0.2, 0.5, 0.1))
