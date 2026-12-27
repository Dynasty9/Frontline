class_name VmArmata
extends RefCounted
## Angara: T-14 Armata: one of VmCsat's models (VmCsat.build picks it by key).
## Conventions and shared parts as in VmCsat.





## T-14 hull: long and tall, the glacis faced with reactive armour, the crew
## capsule in the front with its three hatches side by side, tall skirts with
## reactive armour on their front sections, slat cages round the engine bay at
## the back; seven road wheels a side, the sprocket at the rear. Returns the
## turret ring's centre.
static func _t14(k: VehicleModels, team: int) -> Vector3:
	var m := k.root
	var c := VmCsat.CAM
	var hull := [
		VmCsat._sec(-4.35, 1.0, 0.98, 1.08, 1.02, 1.6, 1.06, 1.56, 1.1),
		VmCsat._sec(-3.9, 1.04, 0.45, 1.1, 1.0, 1.68, 1.1, 1.64, 1.3),
		VmCsat._sec(-2.75, 1.04, 0.45, 1.1, 1.0, 1.68, 1.1, 1.64, 1.85),
		VmCsat._sec(4.1, 1.04, 0.45, 1.1, 1.0, 1.68, 1.1, 1.64, 1.85),
		VmCsat._sec(4.35, 1.0, 0.7, 1.06, 1.0, 1.62, 1.1, 1.58, 1.65)]
	k._add(m, VmCsat._hull(hull, "csat_t14_hull", 0.06), c, null, Vector3.ZERO)
	VmCsat._running_gear(k, m, 1.38, 0.6, Vector3(-3.9, 0.6, 0.28), Vector3(3.92, 0.6, 0.29), [-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0], 0.36, false, [-2.5, -0.5, 1.5])
	# the glacis: a grid of reactive armour blocks, the lights, tow hooks; the
	# track guards on their gussets, the front mudguards raked over the idlers
	var gu := Vector3(0, 0.75, 1.6).normalized()
	var gn := Vector3(0, 1.6, -0.75).normalized()
	var g0 := Vector3(0, 1.1, -4.35)
	VmCsat._era(k, m, g0 + gu * 0.79, gn, gu, 3, 6, Vector3(0.48, 0.44, 0.12), 0.0, c, Vector2(0.03, 0.03))
	for s: float in [-1.0, 1.0]:
		VmCsat._headlight(k, m, Vector3(s * 1.45, 1.25, -3.95))
		VmCsat._tow(k, m, Vector3(s * 0.8, 0.88, -4.36), -1.0)
		VehicleBody.track_guard(k, m, Vector3(s * 1.72, 1.12, 0.05), Vector3(0.24, 0.05, 8.3), s, c, null, 7, 0.0, Vector2(0.4, 0.3))
		# the tow cable along each guard, ahead of the slat cages
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.76, 1.165, -3.3), Vector3(s * 1.76, 1.165, 1.0)], 0.02, 0.0, -1, Vector3.UP)
		# spare track links on the hull's flank above the guard, behind the
		# crew capsule (the plate leans in 4 cm up its height)
		VehicleTracks.spare_links(k, m, Vector3(s * 1.659, 1.5, -1.0), Vector3.BACK, Vector3(s, 0.053, 0), 4, Vector3(0.17, 0.5, 0.045), 0.19)
	# the crew capsule: three hatches abreast, periscopes ahead of each
	for i in 3:
		var hx := (i - 1) * 0.82
		VmCsat._hatch(k, m, Vector3(hx, 1.85, -2.3), 0.27)
		for j in 2:
			VmCsat._periscope(k, m, Vector3(hx + (j - 0.5) * 0.24, 1.87, -2.66), (j - 0.5) * 0.4)
	# tall skirts: reactive armour forward, plain plates aft; slat cages round
	# the engine bay
	for s: float in [-1.0, 1.0]:
		for i in 7:
			var z := -3.55 + i * 1.08
			VehicleEquipment.skirt(k, m, Vector3(s * 1.8, 0.8, z), Vector3(0.06, 0.66, 1.04), s, c)
			if i < 4:
				VmCsat._era(k, m, Vector3(s * 1.83, 0.8, z), Vector3(s, 0, 0), Vector3.UP, 1, 3, Vector3(0.31, 0.58, 0.12))
			else:
				k._box(m, Vector3(0.07, 0.04, 1.04), Vector3(s * 1.81, 1.08, z), "gunmetal_w", null, Vector3.ZERO, false)
		VmCsat._slats(k, m, Vector3(s * 1.84, 1.15, 1.25), Vector3(s * 1.84, 1.15, 4.3), 0.72, Vector3(s, 0, 0), c)
	VmCsat._slats(k, m, Vector3(-1.84, 0.95, 4.5), Vector3(1.84, 0.95, 4.5), 0.92, Vector3(0, 0, 1), c)
	# engine deck: grilles, the exhaust on the left, stowage boxes on the deck
	VehicleFittings.grille(k, m, Vector3(0, 1.885, 3.1), Vector2(2.4, 1.6), Vector3(-PI / 2, 0, 0), c, null, 6)
	# (the outlet: a housing in the hull's paint with its louvres raked down,
	# as the T-14's long exhaust on the left flank has; a bare steel slab
	# there read as a black hole behind the cage, and a wreck keeps it)
	if k.wreck:
		k._box(m, Vector3(0.12, 0.4, 1.0), Vector3(-1.68, 1.5, 2.2), "gunmetal_w")
	else:
		k._box(m, Vector3(0.12, 0.4, 1.0), Vector3(-1.68, 1.5, 2.2), c)
		VehicleFittings.grille(k, m, Vector3(-1.77, 1.5, 2.2), Vector2(0.92, 0.32), VmCsat._face_rot(Vector3.LEFT, Vector3.UP), c, null, 5)
	# the diesel's soot streaked back along the flank behind the cages from
	# the outlet's after end
	VehicleBody.soot(k, m, Vector3(-1.659, 1.5, 2.7), Vector3.BACK, Vector3(0.053, 0.9986, 0), Vector3(-0.9986, 0.053, 0), 1.0, 0.3)
	for s: float in [-1.0, 1.0]:
		VehicleEquipment.storage(k, m, Vector3(s * 1.3, 2.03, 3.45), Vector3(0.5, 0.36, 1.2), c)
		VmCsat._taillight(k, m, Vector3(s * 1.35, 1.45, 4.36))
		VmCsat._tow(k, m, Vector3(s * 0.75, 0.9, 4.36), 1.0)
	k._team_mark(m, team, Vector3(1.645, 1.5, 0.6), Vector3(0.03, 0.26, 0.8))
	k._team_mark(m, team, Vector3(-1.645, 1.5, 0.6), Vector3(0.03, 0.26, 0.8))
	return Vector3(0, 1.85, 0.55)


## T-140 Angara: the T-14's unmanned turret - a faceted casing with steeply
## sloped faces and a narrow gun slot, the 125 mm without a fume extractor,
## Afghanit launch tubes round its base and smoke launchers on its roof, the
## gunner's and commander's sights, radar panels on its corners and a remote
## 12.7 mm (or, for the command tank, a remote 30 mm turret) on top.
static func build(k: VehicleModels, team: int, command: bool, rng_seed := 0) -> void:
	var c := VmCsat.CAM
	var t := k._pivot(k.root, _t14(k, team))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.2, 1.25, 0.1, c, null, 22)
	k._add(t, VmCsat._chamfer_loft("csat_ang_tur", [-0.55, -1.85, 0.55, -1.85, 1.35, -1.15, 1.45, 1.4, 1.15, 2.1, -1.15, 2.1, -1.45, 1.4, -1.35, -1.15],
		[-0.42, -1.55, 0.42, -1.55, 1.12, -1.0, 1.2, 1.3, 0.95, 1.9, -0.95, 1.9, -1.2, 1.3, -1.12, -1.0], 0.06, 0.74, 0.05), c, null, Vector3.ZERO)
	k._add(t, VmCsat._chamfer_loft("csat_ang_top", [-0.9, -0.6, 0.9, -0.6, 0.95, 1.6, -0.95, 1.6], [-0.8, -0.4, 0.8, -0.4, 0.85, 1.5, -0.85, 1.5], 0.74, 0.86, 0.04), c, null, Vector3.ZERO)
	# the gun slot and its mask, the 125 mm, the coax: the slot's dark mouth
	# closed by the gun's canvas boot, strapped round the mask and tied round
	# the barrel (the slot a little narrower than the boot, so no corner of it
	# shows past the cloth)
	VehicleMounts.mantlet(k, t, Vector3(0.5, 0.42, 0.3), Vector3(0, 0.42, -1.82), c, null, Vector3.ZERO, Vector2(0.1, 0.24))
	k._box(t, Vector3(0.26, 0.26, 0.04), Vector3(0, 0.42, -1.98), "plain_dark", null, Vector3.ZERO, false)
	k.gun_tip = VmCsat._gun125(k, t, 0.42, -1.98, 5.1, false)
	VehicleWeapons.coax(k, t, Vector3(0.32, 0.3, -1.85), 0.3, 0.022)
	k.mg_tip = k._tip(t, Vector3(0.32, 0.3, -2.0))
	# Afghanit: five launch tubes in a housing low on each flank, firing out
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.36, 0.3, 1.5), Vector3(s * 1.45, 0.2, -0.35), c, null, Vector3(0, s * -0.16, 0))
		# each tube's mouth angled out of the housing and a little forward
		for i in 5:
			var z := -0.95 + i * 0.3
			var a := Vector3(s * 1.5, 0.2, z)
			var out := Vector3(s * 0.32, 0, -0.14)
			VehicleWeapons.launch_tube(k, t, a + out * 0.5, 0.075, out.length(), "paint", VmCsat.OLIVE, null, out)
		# radar panels on the corners, each aperture facing out
		var fn := Vector3(s * 0.659, 0.18, -0.753).normalized()
		var bn := Vector3(s * 0.92, 0.15, 0.39).normalized()
		VehicleMounts.radar_array(k, t, Vector3(0.26, 0.24, 0.03), Vector3(s * 0.86, 0.46, -1.38) + fn * 0.015, "gunmetal_w", null, VmCsat._face_rot(fn, Vector3.UP, true))
		VehicleMounts.radar_array(k, t, Vector3(0.26, 0.24, 0.03), Vector3(s * 1.18, 0.46, 1.67) + bn * 0.015, "gunmetal_w", null, VmCsat._face_rot(bn, Vector3.UP, true))
		# the soft-kill smoke launchers on the roof
		var tubes := []
		for i in 3:
			tubes.append(Transform3D(Basis.from_euler(Vector3(-0.8, s * -0.3, 0)), Vector3(s * (0.7 + i * 0.13), 0.95, -0.62 + i * 0.05 * s)))
		VehicleFittings.smoke_bank(k, t, Vector3(s * 0.85, 0.84, -0.55), Vector3(0.5, 0.18, 0.34), Vector3(0, s * -0.3, 0), tubes, 0.045, 0.2)
		VmCsat._antenna(k, t, Vector3(s * 0.85, 0.74, 1.75), 2.0 if s < 0 else 1.5)
	# the tactical number high on the casing's flanks, behind the Afghanit housings
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, VmCsat.TAC), 0.4, Vector3(1.45, 0.06, 1.4), Vector3(1.35, 0.06, -1.15), Vector3(1.12, 0.74, -1.0), Vector3(1.2, 0.74, 1.3), Vector2(0.21, 0.6))
	# the gunner's sight (front left) and the commander's panoramic sight
	VehicleMounts.sight(k, t, Vector3(-0.5, 1.0, -0.2), Vector3(0.44, 0.34, 0.5), [Rect2(Vector2(0, 0.03), Vector2(0.3, 0.16))], c)
	VehicleMounts.sight(k, t, Vector3(0.55, 1.4, 0.5), Vector3(0.4, 0.3, 0.4), [Rect2(Vector2(0, 0.02), Vector2(0.26, 0.14))], c, null, Vector3(0.12, 0.14, 0.54))
	# the remote weapon on top: a 12.7 mm, or the command tank's 30 mm turret
	if command:
		# the remote 30 mm module (the Epoch pattern): its armoured casing,
		# the gun's mask out of its face carrying the cannon and the coaxial
		# PKT beside it, laid with them; the optical unit on its roof, the
		# dual-feed box on its left with a chute into the casing's flank
		var rw := k._pivot(t, Vector3(-0.1, 0.86, 0.95))
		k._add(rw, VmCsat._chamfer_loft("csat_ang_k30", [-0.4, -0.45, 0.4, -0.45, 0.45, 0.45, -0.45, 0.45], [-0.32, -0.32, 0.32, -0.32, 0.38, 0.38, -0.38, 0.38], 0.04, 0.42, 0.04), c, null, Vector3.ZERO)
		VehicleMounts.applique(k, rw, Vector3(0.0, 0.43, 0.12), Vector3(0.5, 0.36, 0.02), Vector3(-PI / 2, 0, 0), c, null, Vector2i(3, 2))
		var g := k._pivot(rw, Vector3(0, 0.26, -0.65))
		VehicleMounts.mantlet(k, g, Vector3(0.34, 0.24, 0.2), Vector3(0.04, 0.0, 0.12), c)
		VehicleWeapons.autocannon(k, g, Vector3.ZERO, Vector3(0, 0, -1.975), Vector2(0.06, 0.4), Vector2(0.04, 0.035), Vector2(0.055, 0.15))
		VehicleWeapons.coax(k, g, Vector3(0.14, -0.04, -0.06), 0.16, 0.018)
		k.gun_assembly(g, Vector3(0, 0, -1.975))
		VehicleMounts.sight(k, rw, Vector3(0.28, 0.56, -0.12), Vector3(0.22, 0.22, 0.28), [Rect2(Vector2(-0.035, 0.03), Vector2(0.08, 0.08)), Rect2(Vector2(0.06, 0.035), Vector2(0.05, 0.05)), Rect2(Vector2(0.04, -0.055), Vector2(0.06, 0.035))], c)
		k._add(rw, BevelMesh.make(Vector3(0.24, 0.025, 0.32), 0.008), c, null, Vector3(0.28, 0.685, -0.13))
		VehicleFittings.ammo_can(k, rw, Vector3(-0.52, 0.22, 0.05), VmCsat.OLIVE, Vector3.ZERO, Vector3(0.2, 0.28, 0.42))
		VmCsat._plate(k, rw, Vector3(-0.45, 0.37, -0.06), Vector3(-0.37, 0.33, -0.06), 0.1, 0.03, "metal_dark", Color(0.12, 0.12, 0.11), Vector3.BACK, false)
		k.mg_tip = k._tip(rw, Vector3(0, 0.26, -2.65))
	else:
		VmCsat._rcws(k, t, Vector3(-0.1, 0.86, 0.95), "hmg")
	k._team_mark(t, team, Vector3(0.0, 0.865, -0.1), Vector3(0.6, 0.02, 0.4))
