class_name VmMarid
extends RefCounted
## Marid: Otokar Arma 6x6: one of VmCsat's models (VmCsat.build picks it by key).
## Conventions and shared parts as in VmCsat.


## Otokar Arma 6x6: a tall boxy hull with a sharp wedge nose, a long glacis
## with the driver's windows at its top, upper sides leaning in over a crease
## that runs the length of the hull, the lower hull narrowing into a V between
## six evenly spaced wheels, the rear ramp with its door and the water jets,
## and twin remote weapon stations (12.7 mm and 40 mm) side by side on the roof.
static func build(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var m := k.root
	var c := VmCsat.CAM
	var hull := [
		VmCsat._sec(-3.5, 0.82, 1.04, 1.18, 1.1, 1.3, 1.24, 1.08, 1.32),
		VmCsat._sec(-2.85, 0.8, 0.5, 0.98, 1.18, 1.45, 1.42, 1.15, 1.7),
		VmCsat._sec(-2.0, 0.8, 0.5, 0.98, 1.2, 1.45, 1.42, 1.15, 2.2),
		VmCsat._sec(3.3, 0.8, 0.5, 0.98, 1.2, 1.45, 1.42, 1.15, 2.2),
		VmCsat._sec(3.5, 0.76, 0.58, 0.94, 1.22, 1.4, 1.42, 1.1, 2.14)]
	k._add(m, VmCsat._hull(hull, "csat_marid_hull", 0.05), c, null, Vector3.ZERO)
	# the glacis plane (for things mounted on it)
	var gu := Vector3(0, 0.5, 0.85).normalized()
	var gn := Vector3(0, 0.85, -0.5).normalized()
	# the driver's windows at the top of the glacis, front left, and his hatch
	for wx: float in [-0.88, -0.4]:
		VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.4, 0.3), Vector3(wx, 1.97, -2.4) + gn * 0.015, VmCsat._face_rot(gn, gu), false, null, 0.03), "armor_glass", VmCsat.ARMOR_GLASS)
	VmCsat._onface(k, m, Vector3(-0.64, 2.0, -2.35), gn, gu, Vector3(1.0, 0.42, 0.02), "gunmetal_w", null, 0.0, false)
	VmCsat._hatch(k, m, Vector3(-0.62, 2.2, -1.55), 0.3)
	VmCsat._hatch(k, m, Vector3(0.62, 2.2, -1.55), 0.3)
	VmCsat._periscope(k, m, Vector3(0.62, 2.25, -1.95))
	# the engine's louvres on the right of the glacis, exhaust on the right side
	VehicleFittings.grille(k, m, Vector3(0.62, 1.72, -2.84) + gn * 0.02, Vector2(0.82, 0.66), VmCsat._face_rot(gn, gu), c, null, 5)
	# headlight clusters and tow hooks on the nose, smoke dischargers
	for s: float in [-1.0, 1.0]:
		VmCsat._headlight(k, m, Vector3(s * 1.0, 1.42, -3.36))
		VmCsat._tow(k, m, Vector3(s * 0.55, 1.0, -3.5), -1.0)
		VmCsat._smoke(k, m, Vector3(s * 1.0, 2.28, -1.85), s, 4, 0.5)
	# the wheels on three evenly spaced axles, mud flaps
	for s: float in [-1.0, 1.0]:
		for wz: float in [-2.0, -0.2, 1.6]:
			k._wheel(m, Vector3(s * 1.15, 0.6, wz), 0.6, 0.46)
		VehicleFittings.mudflap(k, m, Vector3(s * 1.15, 0.5, 2.3), Vector2(0.44, 0.4))
	# the lower side plates down from the belt line between the wheels, an
	# arch over each: the hull's underside leans in over the tyres, so the
	# plate carries the side's line down and each wheel turns in its well
	VmCore.wheel_wells(k, m, "csat_marid_wells", 1.39, 1.44, 0.8, 1.4, -2.8, 3.25, [-2.0, -0.2, 1.6], 0.6, 0.72, 0.9, c)
	# the crease's side: vision blocks and firing ports along the troop
	# compartment, stowage boxes, the exhaust
	var su := Vector3(-0.3, 0.78, 0)
	for s: float in [-1.0, 1.0]:
		var sn := Vector3(s * 0.933, 0.359, 0)
		var sup := Vector3(s * su.x, su.y, 0)
		for vz: float in [0.35, 1.25, 2.15]:
			VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.24, 0.2), Vector3(s * 1.285, 1.86, vz) + sn.normalized() * 0.015, VmCsat._face_rot(sn, sup), false, null, 0.03), "armor_glass", VehicleMounts.BLOCK)
			# each block's frame cast with the side and painted with it, an
			# armoured brow over it against splinters and the rain (a bare
			# steel frame round it read as a pale outline drawn on the side)
			VmCsat._onface(k, m, Vector3(s * 1.285, 1.86, vz), sn, sup, Vector3(0.34, 0.3, 0.015), "gunmetal_w" if k.wreck else c, null, 0.0, false)
			if not k.wreck:
				VmCsat._onface(k, m, Vector3(s * 1.285, 1.86, vz) + sup.normalized() * 0.175, sn, sup, Vector3(0.38, 0.05, 0.08), c)
			k._cyl(m, 0.05, 0.06, 0.06, Vector3(s * 1.41, 1.5, vz + 0.35), Vector3(0, 0, s * (PI / 2 - 0.37)), "gunmetal_w", null, 8, false)
		VehicleEquipment.storage(k, m, Vector3(s * 1.3, 1.82, -1.2) + sn.normalized() * 0.08, Vector3(0.9, 0.5, 0.16), c, null, VmCsat._face_rot(sn, sup, true))
		# grab rails along the roof edge
		VehicleDoors.pull(k, m, Vector3(s * 1.1, 2.20, 1.6), Vector3.UP, Vector3.BACK, 2.6, 0.016)
	# the engine's exhaust outlet on the right side ahead of the vision blocks:
	# a housing welded flat on the leaning plate in the hull's paint, its
	# louvres raked down (a bare steel box tilted out against the lean read as
	# a black slab standing off the side); a wreck keeps the old box
	if k.wreck:
		k._box(m, Vector3(0.12, 0.36, 0.6), Vector3(1.38, 1.66, -0.5), "gunmetal_w", null, Vector3(0, 0, -0.37))
	else:
		var en := Vector3(0.933, 0.359, 0).normalized()
		var eu := Vector3(-0.359, 0.933, 0)
		# (between the bin ahead and the tactical number behind)
		VmCsat._onface(k, m, Vector3(1.358, 1.66, -0.52), en, eu, Vector3(0.44, 0.34, 0.05), c)
		VehicleFittings.grille(k, m, Vector3(1.358, 1.66, -0.52) + en * 0.075, Vector2(0.36, 0.26), VmCsat._face_rot(en, eu), c, null, 4)
	# rear: the ramp with its door, hinges, water jets, lights, stowage
	VehicleDoors.leaf(k, m, Vector3(1.7, 1.45, 0.05), Vector3(0, 1.38, 3.5), c, null, Vector3.ZERO, 2)
	VehicleDoors.leaf(k, m, Vector3(0.62, 1.15, 0.03), Vector3(0.38, 1.5, 3.535), c, null, Vector3.ZERO, 2)
	if not k.burnt:
		VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.22, 0.18), Vector3(0.38, 1.82, 3.555), Vector3.ZERO), "armor_glass", VehicleMounts.BLOCK)
	VehicleDoors.pull(k, m, Vector3(0.12, 1.5, 3.55), Vector3.BACK, Vector3.UP, 0.16)
	for hx: float in [-0.6, 0.6]:
		VehicleDoors.hinge(k, m, Vector3(hx, 0.7, 3.525), Vector3.BACK, Vector3.RIGHT, 0.05, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		k._cyl(m, 0.17, 0.2, 0.18, Vector3(s * 1.08, 0.86, 3.44), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 12)
		k._cyl(m, 0.12, 0.12, 0.2, Vector3(s * 1.08, 0.86, 3.46), Vector3(PI / 2, 0, 0), "rubber", null, 10, false)
		VmCsat._taillight(k, m, Vector3(s * 1.08, 1.9, 3.48))
		VmCsat._tow(k, m, Vector3(s * 0.55, 0.62, 3.45), 1.0)
		VmCsat._antenna(k, m, Vector3(s * 0.95, 2.2, 3.0), 2.2 if s < 0 else 1.7)
		VmCsat._jerrycan(k, m, Vector3(s * 1.08, 1.35, 3.62), VmCsat.OLIVE, Vector3(0, PI / 2, 0))
	# roof: the troop compartment's hatches, a stowage basket
	for s: float in [-1.0, 1.0]:
		VehicleFittings.panel_hatch(k, m, Vector3(s * 0.48, 2.23, 1.9), Vector3(0.62, 0.06, 0.8), c)
	VehicleMounts.basket(k, m, Vector3(0, 2.23, 2.95), Vector3(1.4, .27, 0.7))
	k._bag(m, Vector3(0.7, 0.26, 0.5), Vector3(-0.3, 2.37, 2.95), "canvas", Color(0.33, 0.33, 0.24), Vector3(0, 0.1, 0))
	k._box(m, Vector3(0.45, 0.22, 0.4), Vector3(0.35, 2.35, 3.0), "paint", VmCsat.OLIVE)
	k._team_mark(m, team, Vector3(0, 2.235, 0.85), Vector3(0.7, 0.02, 0.5))
	var kit_side := -1.0 if posmod(rng_seed, 2) == 0 else 1.0
	# the section's kit on the roof aft of the weapon stations' sweep, left or
	# right as the crew stowed it: a strapped kit bag in the crew's dull canvas,
	# or two ammunition cans (a patch too narrow for the cans turned every
	# bundle into a duffel, a pale smooth pill on the roof once sun-faded)
	VmCore.roof_kit(k, m, Vector3(-kit_side * 0.76, 2.2, 0.8), 0.0, Vector2(0.5, 0.78), 2, Color(0.27, 0.28, 0.2))
	# the tactical number low on each upper side, between the exhaust and the
	# first firing port
	VehicleMarkings.side_number(k, m, VehicleMarkings.tactical_number(rng_seed, VmCsat.TAC), 0.18, Vector3(1.45, 1.42, 3.3), Vector3(1.45, 1.42, -2.0), Vector3(1.15, 2.2, -2.0), Vector3(1.15, 2.2, 3.3), Vector2(0.585, 0.23))
	# twin remote weapon stations on one ring: the 12.7 mm on the left, the
	# 40 mm on the right, the sight head between them
	var t := k._pivot(m, Vector3(0, 2.2, -0.45))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 0.52, 0.56, 0.1, "gunmetal_w", null, 18)
	k._add(t, VmCsat._chamfer_loft("csat_marid_rws", [-0.42, -0.36, 0.42, -0.36, 0.46, 0.3, -0.46, 0.3], [-0.36, -0.28, 0.36, -0.28, 0.4, 0.24, -0.4, 0.24], 0.1, 0.34, 0.04), c, null, Vector3.ZERO)
	var y := 0.52
	VehicleMounts.sight(k, t, Vector3(0, y + 0.02, -0.08), Vector3(0.26, 0.3, 0.36), [Rect2(Vector2(-0.06, 0.03), Vector2(0.09, 0.09)), Rect2(Vector2(0.07, 0.03), Vector2(0.07, 0.07))], c)
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.05, 0.24, 0.3), Vector3(s * 0.15, y - 0.06, 0.0), c)
	# the Kord on the left and the grenade launcher on the right, each on a
	# cradle of its own on a stub shaft out of the arm beside it, its box hung
	# on the cradle's outboard side and chuted over into its feedway
	for side: float in [-1.0, 1.0]:
		var gz := 0.02 if side > 0.0 else 0.0
		var g := k._pivot(t, Vector3(side * 0.3, y, gz))
		var port := 0.075 if side > 0.0 else 0.0525
		if side > 0.0:
			VmCsat._ags(k, g, 0.77, side)
		else:
			VmCsat._kord(k, g, 1.66, 1.0, side)
		k._cyl(g, 0.026, 0.026, 0.15 - port, Vector3(-side * (0.15 + port) * 0.5, 0, 0), VmCsat.Z90, "gunmetal_w", null, 10, false)
		k._add(g, BevelMesh.make(Vector3(0.12, 0.04, 0.22), 0.006), "gunmetal_w", null, Vector3(side * 0.12, -0.08, 0.03))
		VehicleFittings.ammo_can(k, g, Vector3(side * 0.21, -0.04, 0.04), VmCsat.OLIVE, Vector3.ZERO, Vector3(0.15, 0.24, 0.38))
		VmCsat._chute(k, g, Vector3(side * 0.155, 0.095, -0.1), Vector3(side * (port + 0.05), 0.135, -0.08), Vector3(side * (port + 0.01), 0.05, -0.06), 0.08)
		k.gun_assembly(g, Vector3(0, 0, -0.77 if side > 0.0 else -1.66))
	k.mg_tip = k._tip(t, Vector3(0.3, y, -0.75))
	k.gun_tip = k._tip(t, Vector3(-0.3, y, -1.66))
