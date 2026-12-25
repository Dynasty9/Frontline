class_name VmStalker
extends RefCounted
## Kamysh and Tigris: BM-2T Stalker: one of VmCsat's models (VmCsat.build picks it by key).
## Conventions and shared parts as in VmCsat.


## BM-2T Stalker: a long, low, faceted hull - the sharp nose, a long shallow
## glacis over the front engine, upper sides leaning in hard over the side
## skirts, the rear door - on six road wheels a side, the sprocket at the
## front. Returns the turret ring's centre.
static func _stalker(k: VehicleModels, team: int, rng_seed := 0) -> Vector3:
	var m := k.root
	var c := VmCsat.CAM
	var hull := [
		VmCsat._sec(-3.88, 0.9, 0.88, 1.0, 0.94, 1.5, 1.02, 1.18, 1.07),
		VmCsat._sec(-3.42, 1.02, 0.42, 1.08, 0.95, 1.7, 1.1, 1.3, 1.3),
		VmCsat._sec(-2.3, 1.02, 0.42, 1.08, 0.95, 1.7, 1.1, 1.24, 1.72),
		VmCsat._sec(3.5, 1.02, 0.42, 1.08, 0.95, 1.7, 1.1, 1.24, 1.72),
		VmCsat._sec(3.86, 0.98, 0.58, 1.06, 0.95, 1.62, 1.1, 1.16, 1.6)]
	k._add(m, VmCsat._hull(hull, "csat_stalker_hull", 0.05), c, null, Vector3.ZERO)
	VmCsat._running_gear(k, m, 1.36, 0.56, Vector3(-3.32, 0.58, 0.27), Vector3(3.3, 0.56, 0.27), [-2.45, -1.45, -0.45, 0.55, 1.55, 2.55], 0.33, true, [-1.95, 0.05, 2.05])
	# side skirts in bolted sections, the front one angled up toward the sprocket
	for s: float in [-1.0, 1.0]:
		for i in 5:
			VehicleEquipment.skirt(k, m, Vector3(s * 1.69, 0.84, -2.15 + i * 1.33), Vector3(0.06, 0.54, 1.3), s, c, null, Vector3(0, 0, s * -0.1))
		VehicleEquipment.skirt_bow(k, m, Vector3(s * 1.66, 0.9, -3.15), Vector3(0.06, 0.4, 0.75), s, c, null, Vector3(-0.45, 0, s * -0.1))
	# the glacis: driver's hatch and periscopes front left, engine louvres
	# front right, headlights in guards at the corners, tow hooks on the nose
	var gu := Vector3(0, 0.42, 1.12).normalized()
	var gn := Vector3(0, 1.12, -0.42).normalized()
	VmCsat._hatch(k, m, Vector3(-0.62, 1.72, -2.0), 0.3)
	for i in 3:
		VmCsat._periscope(k, m, Vector3(-0.92 + i * 0.3, 1.73, -2.38), (i - 1) * 0.35)
	# spare track links bolted across the glacis ahead of the driver, where a
	# tracked carrier's crew keeps them to hand (on the plate, 45 cm up it
	# from the nose's knuckle)
	VehicleTracks.spare_links(k, m, Vector3(-0.6, 1.469, -2.97), Vector3.RIGHT, gn, 4, Vector3(0.17, 0.5, 0.045), 0.19)
	VehicleFittings.grille(k, m, Vector3(0.55, 1.4575, -3.0) + gn * 0.03, Vector2(1.0, 0.9), VmCsat._face_rot(gn, gu), c, null, 6)
	for s: float in [-1.0, 1.0]:
		VmCsat._headlight(k, m, Vector3(s * 1.28, 1.22, -3.42))
		VmCsat._tow(k, m, Vector3(s * 0.6, 0.86, -3.84), -1.0)
	VmCsat._onface(k, m, Vector3(0, 1.2, -3.55), gn, gu, Vector3(1.6, 0.16, 0.06), "gunmetal_w")
	# upper sides: stowage boxes and vision blocks, the exhaust on the right
	var su := Vector3(-0.46, 0.62, 0)
	for s: float in [-1.0, 1.0]:
		var sn := Vector3(s * 0.62, 0.46, 0).normalized()
		var sup := Vector3(s * su.x, su.y, 0)
		var bin := VmCsat._face_rot(sn, sup, true)
		VehicleEquipment.storage(k, m, Vector3(s * 1.47, 1.41, 1.8) + sn * 0.09, Vector3(1.6, 0.42, 0.18), c, null, bin)
		VehicleEquipment.storage(k, m, Vector3(s * 1.47, 1.41, -0.9) + sn * 0.07, Vector3(0.7, 0.36, 0.14), c, null, bin)
		for vz: float in [0.6, 1.2]:
			VehicleGlazing.rectangle(k, m, Vector2(0.18, 0.14), Vector3(s * 1.43, 1.46, vz) + sn * 0.015, VmCsat._face_rot(sn, sup), false, null, 0.03)
			# the armoured brow welded over each block, its shadow on the glass
			# (wrecks keep their old look)
			if not k.wreck:
				VmCsat._onface(k, m, Vector3(s * 1.43, 1.46, vz) + sup.normalized() * 0.115, sn, sup, Vector3(0.28, 0.045, 0.07), c)
	# the engine's exhaust outlet on the right side: a housing welded to the
	# plate in the hull's paint with its louvres raked down to throw the gas
	# clear (a bare steel box there read from above as a black hole in the
	# side); a wreck keeps the old box
	var en := Vector3(0.62, 0.46, 0).normalized()
	var eu := Vector3(-0.46, 0.62, 0)
	if k.wreck:
		VmCsat._onface(k, m, Vector3(1.45, 1.43, -1.85), en, eu, Vector3(0.6, 0.3, 0.08), "gunmetal_w")
	else:
		VmCsat._onface(k, m, Vector3(1.45, 1.43, -1.85), en, eu, Vector3(0.64, 0.34, 0.05), c)
		VehicleFittings.grille(k, m, Vector3(1.45, 1.43, -1.85) + en * 0.075, Vector2(0.56, 0.26), VmCsat._face_rot(en, eu), c, null, 4)
	# the exhaust's soot, streaked back along the side to the forward bin
	VehicleBody.soot(k, m, Vector3(1.455, 1.43, -1.55), Vector3.BACK, Vector3(-0.46, 0.62, 0), Vector3(0.62, 0.46, 0), 0.45, 0.3)
	# the rear: the troop door, its hinges and vision block, lights, stowage
	VehicleDoors.leaf(k, m, Vector3(0.9, 0.95, 0.05), Vector3(0, 1.08, 3.84), c, null, Vector3.ZERO, 2)
	if not k.burnt:
		VehicleGlazing.rectangle(k, m, Vector2(0.2, 0.12), Vector3(0, 1.38, 3.87), Vector3.ZERO)
	for hy: float in [0.78, 1.36]:
		VehicleDoors.hinge(k, m, Vector3(-0.47, hy, 3.865), Vector3.BACK, Vector3.UP, 0.017, "gunmetal_w")
	VehicleDoors.pull(k, m, Vector3(0.36, 1.1, 3.865), Vector3.BACK, Vector3.UP, 0.14)
	for s: float in [-1.0, 1.0]:
		VmCsat._taillight(k, m, Vector3(s * 1.25, 1.35, 3.76))
		VmCsat._tow(k, m, Vector3(s * 0.75, 0.75, 3.86), 1.0)
		# a stowage bin either side of the door, its catches on the outside,
		# sprayed with the hull's camouflage as the factory fits it (bare
		# steel, the pair read from the battle camera as two cream tiles on
		# the tail); a wreck keeps its old bins
		if k.wreck:
			VehicleEquipment.storage(k, m, Vector3(s * 1.0, 1.25, 3.95), Vector3(0.55, 0.5, 0.3), "steel", Color(0.32, 0.31, 0.25), Vector3(0, PI, 0))
		else:
			VehicleEquipment.storage(k, m, Vector3(s * 1.0, 1.25, 3.95), Vector3(0.55, 0.5, 0.3), c, null, Vector3(0, PI, 0))
		VmCsat._antenna(k, m, Vector3(s * 0.95, 1.72, 3.3), 2.2 if s < 0 else 1.6)
	# roof: the troop compartment's hatches behind the turret
	for s: float in [-1.0, 1.0]:
		VehicleFittings.panel_hatch(k, m, Vector3(s * 0.48, 1.74, 2.4), Vector3(0.6, 0.05, 0.75), c)
	# the section's camouflage net rolled and strapped across the roof behind them
	VehicleCloth.roll(k, m, Vector3(0, 1.84, 2.95), 0.12, 1.3, Vector3(0, 0, PI / 2), Color(0.36, 0.35, 0.26))
	# the side's mark on the clear roof between the turret's rear and the
	# troop hatches, where the turret's sweep passes over it (behind the roll
	# it lay half under it, its tips poking out either side)
	k._team_mark(m, team, Vector3(0, 1.735, 1.78), Vector3(0.7, 0.02, 0.38))
	# the tactical number on each upper side, between the bins and the vision
	# blocks, as big as the side takes (40 cm figures, read from the battle
	# camera; the sloped side faces up at it)
	VehicleMarkings.side_number(k, m, VehicleMarkings.tactical_number(rng_seed, VmCsat.TAC), 0.38, Vector3(1.7, 1.1, 3.5), Vector3(1.7, 1.1, -2.3), Vector3(1.24, 1.72, -2.3), Vector3(1.24, 1.72, 3.5), Vector2(0.61, 0.5))
	return Vector3(0, 1.72, -0.35)


## BTR-K Kamysh: the Stalker with a Samson RCWS-30 style unmanned turret - a
## low faceted box with the 30 mm cannon, the sight heads on its roof and a
## twin Titan launcher on each side.
static func kamysh(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := VmCsat.CAM
	var t := k._pivot(k.root, _stalker(k, team, rng_seed))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 0.95, 1.0, 0.1, c, null, 20)
	k._add(t, VmCsat._chamfer_loft("csat_kam_tur", [-0.62, -1.15, 0.62, -1.15, 0.95, -0.6, 0.95, 1.05, -0.95, 1.05, -0.95, -0.6],
		[-0.5, -0.88, 0.5, -0.88, 0.8, -0.45, 0.8, 0.92, -0.8, 0.92, -0.8, -0.45], 0.08, 0.62, 0.06), c, null, Vector3.ZERO)
	# the bustle box at the back
	k._box(t, Vector3(1.5, 0.42, 0.42), Vector3(0, 0.33, 1.15), c)
	# mantlet, the 30 mm with its barrel jacket and muzzle brake, the coax
	# one gun mask carries the cannon and, on its left, the PKT, whose barrel
	# leaves the mask's face through an armoured port
	VehicleMounts.mantlet(k, t, Vector3(0.62, 0.38, 0.3), Vector3(-0.02, 0.35, -1.18), c)
	VehicleWeapons.autocannon(k, t, Vector3(0.08, 0.36, -1.3), Vector3(0.08, 0.36, -3.78), Vector2(0.075, 0.5), Vector2(0.048, 0.042), Vector2(0.065, 0.2))
	k.mg_tip = k._tip(t, Vector3(0.08, 0.36, -3.8))
	VehicleWeapons.coax(k, t, Vector3(-0.2, 0.3, -1.4), 0.35, 0.022)
	k._cyl(t, 0.057, 0.053, 0.04, Vector3(-0.2, 0.3, -1.35), VmCsat.X90, "gunmetal_w", null, 12)
	k._cyl(t, 0.033, 0.033, 0.012, Vector3(-0.2, 0.3, -1.374), VmCsat.X90, "metal_dark", null, 10, false)
	# the gunner's sight head (front left) and the commander's panoramic sight
	VehicleMounts.sight(k, t, Vector3(-0.42, 0.77, -0.45), Vector3(0.34, 0.3, 0.42), [Rect2(Vector2(-0.06, 0.02), Vector2(0.12, 0.12)), Rect2(Vector2(0.09, 0.02), Vector2(0.08, 0.08))], c)
	VehicleMounts.sight(k, t, Vector3(0.45, 1.02, 0.3), Vector3(0.3, 0.24, 0.3), [Rect2(Vector2(0, 0.01), Vector2(0.18, 0.1))], c, null, Vector3(0.1, 0.12, 0.4))
	# the twin Titan launchers on arms either side, smoke dischargers behind
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.25, 0.14, 0.3), Vector3(s * 0.98, 0.42, 0.05), "gunmetal_w")
		# (the launchers come painted in the turret's sand, as the turret's
		# other fittings: olive boxes were the darkest thing on a sand hull;
		# a wreck keeps its old ones)
		VehicleWeapons.missile_box(k, t, Vector3(s * 1.2, 0.5, -0.15), Vector3(0.32, 0.6, 1.35), 2, 1, 0.1, "paint", VmCsat.OLIVE if k.wreck else VmCsat.GUN_PAINT, Vector3.ZERO, false, Vector3(-s, 0, 0), Vector2(0, 0.28))
		VmCsat._smoke(k, t, Vector3(s * 0.85, 0.55, 0.65), s, 3, 1.2)
	VmCsat._antenna(k, t, Vector3(-0.6, 0.62, 0.9), 1.6)


## ZSU-39 Tigris: the Stalker with a Marconi Marksman turret - a big boxy
## turret with a 35 mm cannon on each side, the tracking radar between them at
## the front, the search radar on its mast at the back, missile boxes on top.
static func tigris(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := VmCsat.CAM
	var t := k._pivot(k.root, _stalker(k, team, rng_seed))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.0, 1.05, 0.1, c, null, 20)
	k._add(t, VmCsat._chamfer_loft("csat_tig_tur", [-0.95, -1.35, 0.95, -1.35, 1.2, -0.95, 1.2, 1.35, -1.2, 1.35, -1.2, -0.95],
		[-0.8, -0.95, 0.8, -0.95, 1.05, -0.7, 1.05, 1.2, -1.05, 1.2, -1.05, -0.7], 0.08, 1.05, 0.07), c, null, Vector3.ZERO)
	# the guns: a 35 mm on each side in its armoured gun house - the front
	# plate raked back over the barrel's collar, the sides leaning in a
	# little, a bolted access door on the outer face - on the trunnion block
	# out of the turret's flank, the ammunition feed's fairing behind it; on
	# each barrel, behind the brake, the muzzle velocity sensor's coil, which
	# times every round leaving so the fire control knows the barrel's wear
	for s: float in [-1.0, 1.0]:
		var gx: float = s * 1.42
		VehicleMounts.mantlet(k, t, Vector3(0.16, 0.3, 0.5), Vector3(s * 1.22, 0.6, -0.3), "gunmetal_w")
		k._add(t, VmCsat._chamfer_loft("csat_tig_house", [-0.15, -0.75, 0.15, -0.75, 0.15, 0.75, -0.15, 0.75], [-0.13, -0.57, 0.13, -0.57, 0.13, 0.73, -0.13, 0.73], -0.21, 0.22, 0.03), c, null, Vector3(gx, 0.6, -0.35))
		VehicleMounts.applique(k, t, Vector3(gx + s * 0.15, 0.58, -0.2), Vector3(0.62, 0.26, 0.02), Vector3(0, s * PI / 2, 0), c, null, Vector2i(3, 2))
		k._add(t, BevelMesh.make(Vector3(0.26, 0.2, 0.6), 0.03), c, null, Vector3(gx, 0.6, 0.6))
		k._cyl(t, 0.1, 0.1, 0.12, Vector3(gx, 0.62, -1.04), VmCsat.X90, "gunmetal_w", null, 14)
		var g := k._pivot(t, Vector3(gx, 0.62, -1.08))
		VehicleWeapons.autocannon(k, g, Vector3.ZERO, Vector3(0, 0, -2.91), Vector2(0.07, 0.4), Vector2(0.046, 0.04), Vector2(0.06, 0.26))
		k._cyl(g, 0.068, 0.068, 0.26, Vector3(0, 0, -2.52), VmCsat.X90, "gunmetal_w", null, 14)
		for z: float in [-2.39, -2.65]:
			k._cyl(g, 0.074, 0.074, 0.02, Vector3(0, 0, z), VmCsat.X90, "metal_dark", null, 14, false)
		k._add(g, BevelMesh.make(Vector3(0.06, 0.05, 0.14), 0.006), "gunmetal_w", null, Vector3(0, 0.085, -2.52))
		k.gun_assembly(g, Vector3(0, 0, -2.91))
		VmCsat._smoke(k, t, Vector3(s * 1.0, 0.95, 0.9), s, 3, 1.3)
	k.mg_tip = k._tip(t, Vector3(1.42, 0.62, -4.0))
	k.gun_tip = k._tip(t, Vector3(-1.42, 0.62, -4.0))
	# the tracking radar in its housing on the front of the roof
	k._box(t, Vector3(0.7, 0.45, 0.5), Vector3(0, 1.25, -0.55), c)
	# (its face the radome over the dish: a pale grey fibreglass cover, as
	# the Marksman's is, where a bare dark disc read as a hole; a wreck keeps
	# the dark disc)
	k._cyl(t, 0.3, 0.3, 0.06, Vector3(0, 1.27, -0.83), Vector3(PI / 2, 0, 0), "plain_dark" if k.wreck else "plastic", (null as Variant) if k.wreck else VmCsat.RADOME, 16)
	# the optical sight beside it
	VehicleMounts.sight(k, t, Vector3(-0.6, 1.2, -0.4), Vector3(0.3, 0.3, 0.36), [Rect2(Vector2(0, 0.02), Vector2(0.18, 0.14))], c)
	# the search radar: a flat antenna on a mast at the back
	k._cyl(t, 0.12, 0.15, 0.5, Vector3(0, 1.3, 0.75), Vector3.ZERO, "gunmetal_w", null, 10)
	k._box(t, Vector3(0.3, 0.12, 0.3), Vector3(0, 1.58, 0.75), "gunmetal_w")
	VehicleMounts.radar_array(k, t, Vector3(1.5, 0.55, 0.1), Vector3(0, 1.85, 0.78), "paint", Color(0.36, 0.35, 0.3), Vector3(-0.25, 0, 0))
	# twin missile boxes either side of the mast
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.12, 0.2, 0.3), Vector3(s * 0.72, 1.15, 0.5), "gunmetal_w")
		VehicleWeapons.missile_box(k, t, Vector3(s * 0.72, 1.4, 0.35), Vector3(0.36, 0.34, 1.15), 1, 2, 0.065, "paint", VmCsat.OLIVE if k.wreck else VmCsat.GUN_PAINT, Vector3.ZERO, false, Vector3.DOWN, Vector2(0.17, 0))
	VmCsat._hatch(k, t, Vector3(0.55, 1.05, 0.2), 0.25)
