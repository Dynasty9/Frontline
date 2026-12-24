class_name VmBlackfoot
extends RefCounted
## AH-99 Blackfoot: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## AH-99 Blackfoot, the RAH-66 Comanche: a chined, faceted stealth fuselage
## with the stepped tandem canopy, the 20 mm three-barrel gun in a chin
## turret, weapon bay doors opened out like stub wings with three Hellfires
## on each, short gear legs out of their stubs and a tailwheel, a five-blade
## rotor with swept tips, the fantail in its shroud under a T-tail.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var pc := VmHeli._air(team, Color(0.33, 0.35, 0.33))
	var mat: String = pc[0]
	var col: Variant = pc[1]
	var dark := Color(0.06, 0.06, 0.06)
	var h := VmHeli.Hull.new([
		[-6.55, 1.02, 0.05, 0.05, 0.05],
		[-6.1, 1.05, 0.42, 0.36, 0.34],
		[-5.3, 1.1, 0.66, 0.62, 0.46],
		[-4.3, 1.15, 0.78, 0.98, 0.52],
		[-3.5, 1.18, 0.83, 1.08, 0.55],
		[-3.25, 1.19, 0.85, 1.3, 0.56],
		[-2.3, 1.2, 0.9, 1.34, 0.57],
		[-1.4, 1.22, 0.95, 1.28, 0.6],
		[0.6, 1.28, 0.92, 1.12, 0.6],
		[1.8, 1.38, 0.62, 0.8, 0.42],
		[3.8, 1.52, 0.36, 0.46, 0.28],
		[5.3, 1.58, 0.3, 0.38, 0.24],
	], 6, 2.0, 0.0)
	# The stepped tandem canopy, framed, and the night-pilotage window. The
	# Comanche's two crew sit in a cockpit sunk under its faceted glass: the
	# hull's roof drops to their sills under the panes, and the panes are
	# clear over the pilot and gunner in their seats (opaque tiles read as a
	# blue box). Wrecks keep the solid hull and the old glass.
	var crew := not (k.wreck or k.burnt)
	VmHeli._hull(k, m, VmHeli._sunk(h, -5.25, -2.05, 0.3) if crew else h, "heli_bf_body" + ("_pit" if crew else ""), mat, col)
	var can1: Variant = VmHeli._pane(k, m, h, "heli_bf_can1", -5.25, -3.55, 0.22, 2.78, null, 0.012, 0.05)
	var can2: Variant = VmHeli._pane(k, m, h, "heli_bf_can2", -3.2, -2.05, 0.22, 2.78, null, 0.012, 0.05)
	# (the gunner in front, the pilot behind and higher; olive suits, grey
	# helmets, as the Kajman's)
	VmPlane.cockpit(k, m, "heli_bf1", [[-5.2, 1.3, 0.5, 0.36, 0.02], [-4.6, 1.37, 0.58, 0.5, 0.02], [-3.6, 1.45, 0.64, 0.56, 0.02]], can1, [-4.3], VmHeli.PIT_GLASS, 0.4, Color(0.48, 0.49, 0.47), Color(0.4, 0.42, 0.33), false, false)
	VmPlane.cockpit(k, m, "heli_bf2", [[-3.15, 1.52, 0.66, 0.62, 0.02], [-2.6, 1.54, 0.68, 0.74, 0.02], [-2.1, 1.55, 0.68, 0.72, 0.02]], can2, [-2.62], VmHeli.PIT_GLASS, 0.4, Color(0.48, 0.49, 0.47), Color(0.4, 0.42, 0.33), false, false)
	VmHeli._patch(k, m, h, "heli_bf_bow", -3.56, -3.2, 0.1, 2.9, mat, col, 0.026, 0.03, 1.0)
	for t: float in [1.0, 2.0]:
		VmHeli._patch(k, m, h, "heli_bf_rail%d" % int(t), -5.25, -2.05, t - 0.05, t + 0.05, mat, col, 0.022, 0.02, 1.0)
	VmHeli._patch(k, m, h, "heli_bf_nvps", -6.5, -6.0, 0.2, 2.8, "glass", null, 0.01, 0.04, 1.0)
	# the bays, open; engine inlets; exhaust slots down the tail
	VmHeli._patch(k, m, h, "heli_bf_bay", -1.85, 0.55, -0.88, -0.1, "plain", dark, 0.006)
	VmHeli._patch(k, m, h, "heli_bf_inlet", -1.95, -1.05, 0.25, 0.72, "plain", dark, 0.008)
	VmHeli._patch(k, m, h, "heli_bf_exh", 1.9, 3.4, -0.72, -0.25, "plain", dark, 0.008)
	# the cooled exhaust still stains the boom aft of its slots
	VmHeli._flank_soot(k, m, h, 3.35, 1.38, 2.2, 0.3, mat, col, 0.006)
	VmHeli._patch(k, m, h, "heli_bf_seam", -4.35, -4.3, -0.95, 0.2, "gunmetal_w", null, 0.008)
	# The composite skin is laid up in bays, and its joints show: frame
	# joints round the airframe aft of the weapon bays and down the tail
	# cone, and an access panel over each engine bay a shade darker (one
	# flat grey read as a CG box). Wrecks as they were.
	if not k.wreck:
		for z: float in [0.62, 1.86, 3.7]:
			VmHeli._patch(k, m, h, "heli_bf_joint%d" % int(z * 100), z - 0.012, z + 0.012, -3.0, 3.0, "gunmetal_w", Color(0.2, 0.21, 0.2), 0.005, 0.02, 1.0)
		VmHeli._patch(k, m, h, "heli_bf_panel", -0.85, 0.4, 0.3, 0.9, mat, (col as Color).darkened(0.07) if col is Color else (null as Variant), 0.004, 0.02)
	# the mast fairing and mast
	k._add(m, VehicleModels.loft("heli_bf_mast", [-0.5, -2.1, 0.5, -2.1, 0.62, -1.2, 0.55, 1.2, -0.55, 1.2, -0.62, -1.2],
		[-0.24, -1.62, 0.24, -1.62, 0.34, -1.05, 0.28, 0.35, -0.28, 0.35, -0.34, -1.05], 2.2, 2.78, 0.06), mat, col, Vector3.ZERO)
	VmHeli._cowl_top(k, m, [-0.24, -1.62, 0.24, -1.62, 0.34, -1.05, 0.28, 0.35, -0.28, 0.35, -0.34, -1.05], 2.78, 0.06, [-0.65, -0.1], VmHeli._patchwork(k, 3, 3), mat, col)
	VehicleRotors.mast(k, m, Vector3(0, 2.92, -1.1), 0.12, 0.16, 0.35)
	# the fantail: a shroud with an open duct, a fin over it, the T-tail
	VmHeli._ducted_fin(k, m, "heli_bf_duct", [5.05, 1.25, 5.45, 0.95, 6.6, 0.95, 6.98, 1.4, 6.98, 2.15, 6.6, 2.52, 5.45, 2.52, 5.05, 2.15],
		Vector2(6.0, 1.72), 0.62, -0.19, 0.19, mat, col, 16)
	VmHeli._fan(k, m, Vector3(0, 1.72, 6.0), 8, 0.6, 0.13)
	for a: float in [0.4, 2.2, 4.0]:
		k._box(m, Vector3(0.03, 0.56, 0.08), Vector3(-0.1, 1.72 + sin(a) * 0.32, 6.0 + cos(a) * 0.32), "gunmetal_w", null, Vector3(-a + PI / 2, 0, 0), false)
	k._add(m, VehicleModels.extrude_x("heli_bf_fin", [5.95, 2.45, 6.95, 2.45, 7.22, 3.35, 6.78, 3.38], -0.07, 0.07, 0.025), mat, col, Vector3.ZERO)
	VmHeli._tailplane(k, m, Vector3(0, 3.375, 6.6), 0.7, 0.45, 1.08, 0.07, mat, col, 0.25)
	VehicleFittings.dome_light(k, m, Vector3(0, 3.44, 7.1), 0.05, VmHeli._beacon(k))
	# tailwheel under the boom
	VehicleAircraft.tailwheel(k, m, Vector3(0, 1.34, 4.5), Vector3(0, 0.2, 4.88), Vector2(0.2, 0.12), 0.045)
	k._wheel(m, Vector3(0, 0.2, 4.88), 0.2, 0.12)
	for s: float in [-1.0, 1.0]:
		# main gear legs out of their stubs: trailing beams and struts,
		# six-sided hub covers
		k._box(m, Vector3(0.24, 0.24, 0.62), Vector3(s * 0.78, 0.8, -2.95), mat, col, Vector3(0, 0, s * 0.5))
		var wp := k._wheel(m, Vector3(s * 1.04, 0.3, -2.85), 0.3, 0.16)
		VehicleAircraft.trailing_gear(k, m, Vector3(s * 0.82, 0.8, -3.1), Vector3(s * 0.8, 0.86, -2.7), Vector3(s * 1.04, 0.3, -2.85), Vector2(0.3, 0.16), 0.06, 0.04, "gunmetal_w", null, Vector3.ZERO, mat, col, wp, 0.22, 6)
		# the bay doors opened out: three Hellfires on rails under each
		VehicleDoors.leaf(k, m, Vector3(0.82, 0.05, 2.3), Vector3(s * 1.33, 1.2, -0.65), mat, col, Vector3(0, 0, -s * 0.06), 1)
		k._box(m, Vector3(0.06, 0.12, 2.2), Vector3(s * 0.94, 1.22, -0.65), "gunmetal_w")
		for j in 3:
			var mx: float = s * (1.08 + j * 0.25)
			k._box(m, Vector3(0.06, 0.1, 1.2), Vector3(mx, 1.12, -0.6), "gunmetal_w", null, Vector3.ZERO, false)
			VmHeli._missile(k, m, Vector3(mx, 0.97, -0.6), 0.085, 1.62, Color(0.3, 0.33, 0.26))
		k._team_mark(m, team, Vector3(s * 0.43, 1.58, 3.0), Vector3(0.02, 0.18, 0.7))
		VmPlane.nav_light(k, m, Vector3(s * 1.74, 1.18, -0.2), Vector3(0.05, 0.05, 0.06), s)
	# the chin turret: XM301 three-barrel 20 mm, its faceted drum and the
	# gun's cradle tucked under it
	k.turret = k._pivot(m, Vector3(0, 0.68, -4.75))
	VehicleAircraft.chin_turret(k, k.turret, Vector3(0, -0.02, 0), Vector2(0.2, 0.24), 0.2, Vector3(0, -0.18, -0.18), Vector3(0.22, 0.2, 0.55), mat, col, 0.0, Vector3.ZERO, false, 8)
	# the barrels out of the receiver, one on top, clamped near the breech and
	# at the muzzles
	VehicleWeapons.rotary(k, k.turret, Vector3(0, -0.18, -0.4), Vector3(0, -0.18, -1.7), 3, 0.045, 0.022, [0.154, 0.938], "gunmetal_w", PI / 2)
	k.mg_tip = k._tip(k.turret, Vector3(0, -0.18, -1.72))
	# pitots and an antenna
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.25, 1.35, -5.8), Vector3(s * 0.25, 1.33, -6.35), 0.012, "steel", null)
	k._box(m, Vector3(0.03, 0.16, 0.25), Vector3(0, 2.0, 1.5), "gunmetal_w")
	# the rotor: five blades with swept tips, a faceted hub shroud
	VmHeli._rotor(k, m, Vector3(0, 3.12, -1.1), 5, 5.95, 0.36, true, 0.0, 0.015, 0.3, 1)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.18, 0), 0.3, 0.6, 0.2, 5, mat, col, false)
