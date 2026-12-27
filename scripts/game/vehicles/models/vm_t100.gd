class_name VmT100
extends RefCounted
## Varsuk, Futura, Sochor: the T-100 hull: one of VmCsat's models (VmCsat.build picks it by key).
## Conventions and shared parts as in VmCsat.




## T-100 hull (Object 640 / T-80 lineage): the long shallow upper glacis faced
## with a chevron of reactive armour, the lower glacis under the nose, the low
## hull between fender shelves, side skirts with ERA on their front half, the
## engine deck with its grilles and the turbine's wide exhaust at the back;
## seven road wheels a side, the sprocket at the rear. Returns the turret
## ring's centre. `lock`: a gun's travel lock folds down the glacis's middle,
## so the chevron's arms stand apart to leave it room.
static func _t100(k: VehicleModels, _team: int, lock := false) -> Vector3:
	var m := k.root
	var c := VmCsat.CAM
	var hull := [
		VmCsat._sec(-3.75, 1.0, 0.9, 1.08, 0.95, 1.56, 0.99, 1.52, 1.02),
		VmCsat._sec(-3.3, 1.04, 0.42, 1.08, 0.95, 1.62, 1.02, 1.58, 1.16),
		VmCsat._sec(-2.2, 1.04, 0.42, 1.08, 0.95, 1.62, 1.02, 1.58, 1.5),
		VmCsat._sec(3.55, 1.04, 0.42, 1.08, 0.95, 1.62, 1.02, 1.58, 1.5),
		VmCsat._sec(3.75, 1.0, 0.6, 1.06, 0.95, 1.6, 1.02, 1.55, 1.36)]
	k._add(m, VmCsat._hull(hull, "csat_t100_hull", 0.05), c, null, Vector3.ZERO)
	VmCsat._running_gear(k, m, 1.33, 0.58, Vector3(-3.3, 0.55, 0.27), Vector3(3.36, 0.56, 0.29), [-2.55, -1.7, -0.85, 0.0, 0.85, 1.7, 2.55], 0.33, false, [-2.1, -0.42, 1.27])
	# the glacis: a chevron of reactive armour plates, the driver's hatch and
	# periscope at its top, headlights at its corners, tow hooks on the nose
	var gu := Vector3(0, 0.48, 1.55).normalized()
	var gn := Vector3(0, 1.55, -0.48).normalized()
	var g0 := Vector3(0, 1.02, -3.75)
	for s: float in [-1.0, 1.0]:
		if k.wreck:
			for i in 3:
				var d := 0.28 + i * 0.44
				VmCsat._era(k, m, g0 + gu * d + Vector3(s * 0.56, 0, 0), gn, gu, 1, 1, Vector3(0.92, 0.4, 0.1), s * 0.24)
		else:
			# Kontakt-5 style: each arm of the V two rows of three heavy
			# boxes packed edge to edge, rising outward 17 degrees from the
			# apex low on the centreline, so the arms close in under the
			# driver and leave him the notch between them, their outer ends
			# clear of the headlights (three loose slabs a side, turned the
			# other way and spread apart, read as tiles dropped on the plate)
			# (with a travel lock, two boxes to an arm, set out past its arms)
			var tilt2 := 0.3
			var reach := 0.64 if lock else 0.625
			VmCsat._era(k, m, g0 + gu * (0.42 + reach * sin(tilt2)) + Vector3(s * reach * cos(tilt2), 0, 0), gn, gu, 2, 2 if lock else 3, Vector3(0.33, 0.3, 0.13), -s * tilt2, VmCsat.CAM, Vector2(0.02, 0.02))
		VmCsat._headlight(k, m, Vector3(s * 1.36, 1.2, -3.2))
		VmCsat._tow(k, m, Vector3(s * 0.75, 0.84, -3.76), -1.0)
		# the track guards on their gussets, the front mudguards raked down
		# over the idlers
		VehicleBody.track_guard(k, m, Vector3(s * 1.7, 1.03, 0.05), Vector3(0.24, 0.05, 7.4), s, c, null, 6, 0.0, Vector2(0.3, 0.23))
		# a tow cable stowed along each guard beside the hull, its eyes flat on
		# the guard over their pegs: Soviet-lineage tanks carry one a side
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.71, 1.077, -2.6), Vector3(s * 1.71, 1.077, 1.15)], 0.022, 0.0, -1, Vector3.UP)
	VmCsat._onface(k, m, g0 + gu * 1.45, gn, gu, Vector3(0.7, 0.24, 0.05), c)
	VmCsat._hatch(k, m, Vector3(0, 1.5, -2.02), 0.27)
	VmCsat._periscope(k, m, Vector3(0, 1.5, -2.36))
	# side skirts: reactive armour on the front three sections, rubber behind
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var z := -2.95 + i * 1.12
			if i < 3:
				VehicleEquipment.skirt(k, m, Vector3(s * 1.79, 0.8, z), Vector3(0.06, 0.5, 1.08), s, c)
				VmCsat._era(k, m, Vector3(s * 1.82, 0.8, z), Vector3(s, 0, 0), Vector3.UP, 1, 3, Vector3(0.32, 0.44, 0.1))
			else:
				# the rubber sections are painted over with the hull's
				# camouflage, as Russian crews' are (left bare black they
				# read from above as a hole in the hull's side); a wreck
				# keeps its bare rubber
				VehicleEquipment.skirt(k, m, Vector3(s * 1.79, 0.79, z), Vector3(0.05, 0.52, 1.08), s, "rubber" if k.wreck else c)
				k._box(m, Vector3(0.07, 0.04, 1.08), Vector3(s * 1.8, 1.0, z), "gunmetal_w", null, Vector3.ZERO, false)
		# stowage along the fenders behind the turret: bins left, fuel tanks right
		if s < 0.0:
			for i in 3:
				VehicleEquipment.storage(k, m, Vector3(s * 1.66, 1.23, 1.6 + i * 0.68), Vector3(0.26, 0.36, 0.62), c)
		else:
			# the external tanks are drained first and dumped or shot away, so
			# about a crew in four has lost the rearmost and one in ten the
			# middle one too, their brackets bare (from the kit seed, so
			# neighbours differ; scenery and wrecks carry all three)
			var rng := VehicleCargo.kit(k, m, Vector3(s * 1.66, 1.25, 1.6), 0x7100)
			var roll := rng.randf() if rng != null else 1.0
			var tanks := 1 if roll < 0.1 else (2 if roll < 0.25 else 3)
			for i in 3:
				if i < tanks:
					# (painted with the hull as a T-72's or T-90's fender tanks
					# are: bare steel, the row read from above as three cream
					# drums on a camouflaged hull; a wreck keeps its bare ones)
					VehicleRunningGear.fuel_tank(k, m, Vector3(s * 1.66, 1.25, 1.6 + i * 0.68), Vector3(0.4, 0.4, 0.6), s, "steel" if k.wreck else c, Color(0.33, 0.32, 0.25) if k.wreck else (null as Variant))
				else:
					# the empty cradle: its two strap brackets on the guard
					for dz: float in [-0.18, 0.18]:
						k._box(m, Vector3(0.36, 0.05, 0.04), Vector3(s * 1.66, 1.075, 1.6 + i * 0.68 + dz), "gunmetal_w", null, Vector3.ZERO, false)
	# engine deck: grilles and the access panels
	VehicleFittings.grille(k, m, Vector3(0, 1.535, 2.6), Vector2(2.3, 1.4), Vector3(-PI / 2, 0, 0), c, null, 6)
	k._box(m, Vector3(1.0, 0.04, 0.8), Vector3(0, 1.51, 1.45), c)
	# the rear: the turbine's exhaust grille leaning back off the plate, the
	# unditching beam, lights, hooks
	var tilt := Basis.from_euler(Vector3(-0.3, 0, 0))
	VehicleFittings.grille(k, m, Vector3(0, 1.16, 3.76) + tilt.z * 0.03, Vector2(1.5, 0.3), Vector3(-0.3, 0, 0), "gunmetal_w", null, 4)
	# the turbine's soot blackening the rear plate under its exhaust
	VehicleBody.soot(k, m, Vector3(0, 1.0, 3.75), Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, 0.3, 1.5)
	k._cyl(m, 0.13, 0.13, 2.8, Vector3(0, 1.62, 3.5), Vector3(0, 0, PI / 2), "bark")
	VmCore._beam_fittings(k, m, Vector3(0, 1.62, 3.5), 1.4, 0.13, 0.13, [-1.15, 1.15])
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.2, 0.2), Vector3(s * 1.45, 1.6, 3.5), "gunmetal_w")
		VmCsat._taillight(k, m, Vector3(s * 1.38, 1.12, 3.74))
		VmCsat._tow(k, m, Vector3(s * 0.75, 0.78, 3.76), 1.0)
	return Vector3(0, 1.5, -0.2)






## T-100 Varsuk: the Black Eagle's wide welded turret with reactive armour on
## its cheeks, the enormous box bustle of the autoloader behind it, Drozd
## launchers on its flanks, the commander's cupola with its 12.7 mm, the long
## 125 mm with its fume extractor.
static func varsuk(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := VmCsat.CAM
	var t := k._pivot(k.root, _t100(k, team))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.12, 1.16, 0.1, c, null, 22)
	k._add(t, VmCsat._chamfer_loft("csat_var_tur", [-0.7, -1.55, 0.7, -1.55, 1.38, -0.95, 1.42, 0.95, 1.2, 1.2, -1.2, 1.2, -1.42, 0.95, -1.38, -0.95],
		[-0.58, -1.38, 0.58, -1.38, 1.22, -0.82, 1.27, 0.88, 1.08, 1.1, -1.08, 1.1, -1.27, 0.88, -1.22, -0.82], 0.06, 0.78, 0.07), c, null, Vector3.ZERO)
	# the bustle: a long box hung off the turret's back
	k._add(t, VmCsat._chamfer_loft("csat_var_bus", [-1.1, 1.0, 1.1, 1.0, 1.05, 2.9, -1.05, 2.9], [-1.05, 1.0, 1.05, 1.0, 1.0, 2.82, -1.0, 2.82], 0.14, 0.74, 0.05), c, null, Vector3.ZERO)
	# its roof: the autoloader's access covers forward, the ammunition
	# compartment's blow-off panels aft, each a chamfered plate bolted down
	# round its edge in the turret's paint (bare dark plates read from above
	# as holes in the roof)
	for s: float in [-1.0, 1.0]:
		VehicleMounts.applique(k, t, Vector3(s * 0.5, 0.755, 2.4), Vector3(0.56, 0.4, 0.03), Vector3(-PI / 2, 0, 0), c, null, Vector2i(3, 2))
		VehicleMounts.applique(k, t, Vector3(s * 0.45, 0.76, 1.55), Vector3(0.7, 0.5, 0.05), Vector3(-PI / 2, 0, 0), c, null, Vector2i(3, 2))
	k._box(t, Vector3(0.6, 0.22, 0.04), Vector3(0.5, 0.45, 2.88), c)
	# reactive armour on the cheeks either side of the mantlet, and on the roof
	# behind them: the roof bricks lie along each cheek's top edge, square to
	# it and inside its chamfer (bricks hung over the edge would stand on
	# nothing), two on the right and one on the left, where the gunner's sight
	# takes the roof behind it
	for s: float in [-1.0, 1.0]:
		var n := Vector3(s * 0.662, 0.2, -0.75).normalized()
		VmCsat._era(k, t, Vector3(s * 0.97, 0.42, -1.18), n, Vector3.UP, 2, 3, Vector3(0.26, 0.3, 0.14))
		var along := Vector3(s * 0.753, 0, 0.659)
		var roof := Vector3(s * 0.677, 0.78, -0.936) if s > 0.0 else Vector3(-0.553, 0.78, -1.045)
		VmCsat._era(k, t, roof, Vector3.UP, Vector3(along.z, 0, -along.x), 1, 2 if s > 0.0 else 1, Vector3(0.3, 0.3, 0.1), 0.0, VmCsat.CAM, Vector2(0.03, 0.03))
	# mantlet, gun, coax; the gun's pleated canvas boot strapped round the
	# mantlet's face and tied round the barrel, as on every T-72 and T-90
	VehicleMounts.mantlet(k, t, Vector3(0.72, 0.5, 0.3), Vector3(0, 0.42, -1.58), c, null, Vector3.ZERO, Vector2(0.1, 0.26))
	k.gun_tip = VmCsat._gun125(k, t, 0.42, -1.9, 5.4)
	VehicleWeapons.coax(k, t, Vector3(0.3, 0.33, -1.85), 0.3, 0.022)
	k.mg_tip = k._tip(t, Vector3(0.3, 0.33, -2.0))
	# commander's cupola (right) with the 12.7 mm, gunner's sight (left front)
	VmCsat._cupola_mg(k, t, Vector3(0.6, 0.78, 0.25))
	VehicleMounts.sight(k, t, Vector3(-0.66, 0.95, -0.58), Vector3(0.4, 0.34, 0.46), [Rect2(Vector2(0, 0.03), Vector2(0.28, 0.16))], c)
	VmCsat._hatch(k, t, Vector3(-0.55, 0.78, 0.35), 0.26)
	# Drozd launchers on the flanks, forward by the cheeks where the real
	# system's tubes cover the frontal arc, their radar heads on the cheeks, smoke
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.12, 0.16, 0.5), Vector3(s * 1.415, 0.4, -0.5), "gunmetal_w")
		for i in 2:
			VehicleWeapons.missile_box(k, t, Vector3(s * (1.555 + i * 0.03), 0.3 + i * 0.22, -0.57 - i * 0.04), Vector3(0.22, 0.2, 0.46), 1, 2, 0.065, "paint", VmCsat.OLIVE if k.wreck else VmCsat.GUN_PAINT, Vector3(-0.12, s * 0.25, 0), false, Vector3(-s, 0, 0))
		VehicleMounts.radar_array(k, t, Vector3(0.22, 0.14, 0.16), Vector3(s * 1.1, 0.86, -0.82), "gunmetal_w", null, Vector3(0, s * -0.7, 0))
		VmCsat._smoke(k, t, Vector3(s * 1.3, 0.7, 0.35), s, 4, 0.9)
		# antennas at the bustle's back corners
		VmCsat._antenna(k, t, Vector3(s * 0.8, 0.76, 2.6), 2.0 if s < 0 else 1.5)
	# the tactical number on the turret's flanks, under the smoke dischargers
	# (36 cm figures, the size a crew paints them to be read across a field,
	# on the flank's rear half, clear of the launchers' shadow even from a low
	# front quarter)
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, VmCsat.TAC), 0.36, Vector3(1.42, 0.06, 0.95), Vector3(1.38, 0.06, -0.95), Vector3(1.22, 0.78, -0.82), Vector3(1.27, 0.78, 0.88), Vector2(0.22, 0.33))
	# stowage on the bustle's back, a wind sensor mast
	k._bag(t, Vector3(1.6, 0.36, 0.3), Vector3(0, 0.5, 3.02), "canvas", Color(0.33, 0.33, 0.24))
	# the crew's tarpaulin rolled and strapped across the back of the bustle roof
	VehicleCloth.roll(k, t, Vector3(0, 0.91, 2.62), 0.14, 1.3, Vector3(0, 0, PI / 2), Color(0.36, 0.35, 0.26))
	VehicleMounts.mast_segment(k, t, Vector3(0.2, 0.95, 1.2), 0.35, 0.015, "gunmetal_w", null)
	k._team_mark(t, team, Vector3(1.09, 0.45, 1.55), Vector3(0.03, 0.24, 0.7))
	k._team_mark(t, team, Vector3(-1.09, 0.45, 1.55), Vector3(0.03, 0.24, 0.7))
	# spare track links hung on the bustle's flanks behind the panels, on the
	# side plate (which leans in 5 cm up its height and narrows 5 cm aft)
	for s: float in [-1.0, 1.0]:
		VehicleTracks.spare_links(k, t, Vector3(s * 1.036, 0.44, 2.5), Vector3.BACK, Vector3(s, 0.083, 0.026), 4, Vector3(0.17, 0.5, 0.045), 0.19)


## T-100X Futura: the Varsuk's hull under an experimental turret - two faceted
## wedge tiers, low and sharp-nosed, the railgun's twin flat rails in a boxy
## shroud with spacer bands, a capacitor bank at the back.
static func futura(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := VmCsat.CAM
	var t := k._pivot(k.root, _t100(k, team))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.12, 1.16, 0.1, c, null, 22)
	k._add(t, VmCsat._chamfer_loft("csat_fut_tur", [-0.45, -1.95, 0.45, -1.95, 1.42, -0.75, 1.48, 1.4, 1.15, 2.35, -1.15, 2.35, -1.48, 1.4, -1.42, -0.75],
		[-0.32, -1.62, 0.32, -1.62, 1.14, -0.55, 1.2, 1.3, 0.92, 2.15, -0.92, 2.15, -1.2, 1.3, -1.14, -0.55], 0.06, 0.6, 0.04), c, null, Vector3.ZERO)
	k._add(t, VmCsat._chamfer_loft("csat_fut_top", [-0.3, -1.55, 0.3, -1.55, 1.06, -0.5, 1.12, 1.25, 0.86, 2.05, -0.86, 2.05, -1.12, 1.25, -1.06, -0.5],
		[-0.16, -0.95, 0.16, -0.95, 0.68, -0.25, 0.74, 1.0, 0.56, 1.7, -0.56, 1.7, -0.74, 1.0, -0.68, -0.25], 0.6, 0.86, 0.04), c, null, Vector3.ZERO)
	# seams of the panels on the faceted roof
	for s: float in [-1.0, 1.0]:
		VmCsat._plate(k, t, Vector3(s * 0.46, 0.75, -1.2), Vector3(s * 0.9, 0.74, -0.3), 0.025, 0.02, "gunmetal_w", null, Vector3.UP, false)
	# the railgun: a boxy shroud round the breech end, two flat rails ahead
	# held by spacer bands, an open frame at the muzzle
	var gy := 0.42
	k._box(t, Vector3(0.5, 0.46, 2.4), Vector3(0, gy, -2.6), c)
	for i in 4:
		k._box(t, Vector3(0.52, 0.03, 0.12), Vector3(0, gy + 0.24, -1.9 - i * 0.45), "gunmetal_w", null, Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.07, 0.26, 4.0), Vector3(s * 0.085, gy, -5.75), "gunmetal_w")
		k._box(t, Vector3(0.02, 0.2, 4.0), Vector3(s * 0.045, gy, -5.75), "steel", Color(0.45, 0.4, 0.33), Vector3.ZERO, false)
	for i in 4:
		k._box(t, Vector3(0.34, 0.34, 0.1), Vector3(0, gy, -4.3 - i * 0.95), c)
	k._box(t, Vector3(0.36, 0.06, 0.22), Vector3(0, gy + 0.16, -7.68), "gunmetal_w")
	k._box(t, Vector3(0.36, 0.06, 0.22), Vector3(0, gy - 0.16, -7.68), "gunmetal_w")
	k.gun_tip = k._tip(t, Vector3(0, gy, -7.8))
	# the capacitor bank and its cooling vents at the back
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.6, 0.36, 0.7), Vector3(s * 0.48, 0.42, 2.5), c)
		VehicleFittings.grille(k, t, Vector3(s * 0.48, 0.45, 2.86), Vector2(0.5, 0.2), Vector3.ZERO, "gunmetal_w", null, 4)
		VmCsat._smoke(k, t, Vector3(s * 1.18, 0.55, 0.6), s, 4, 1.0)
		VmCsat._antenna(k, t, Vector3(s * 0.7, 0.75, 1.9), 1.8 if s < 0 else 1.3)
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, VmCsat.TAC), 0.34, Vector3(1.48, 0.06, 1.4), Vector3(1.42, 0.06, -0.75), Vector3(1.14, 0.6, -0.55), Vector3(1.2, 0.6, 1.3), Vector2(0.43, 0.4))
	# sights: the gunner's block, the commander's panoramic head, a remote MG
	VehicleMounts.sight(k, t, Vector3(-0.42, 0.98, -0.25), Vector3(0.36, 0.26, 0.4), [Rect2(Vector2(0, 0.02), Vector2(0.26, 0.12))], c)
	VehicleMounts.sight(k, t, Vector3(0.45, 1.25, 0.6), Vector3(0.3, 0.22, 0.3), [Rect2(Vector2(0, 0.01), Vector2(0.18, 0.1))], c, null, Vector3(0.08, 0.1, 0.41))
	VmCsat._rcws(k, t, Vector3(-0.3, 0.86, 1.0), "hmg")
	# the side's mark on the roof's clear right half behind the commander's
	# sight (centred, the remote gun's base hid half of it)
	k._team_mark(t, team, Vector3(0.3, 0.865, 1.36), Vector3(0.5, 0.02, 0.34))


## 2S9 Sochor: the T-100 hull under a big flat-sided howitzer turret (2S35
## Koalitsiya-like) with the long 152 mm overhanging the nose, its muzzle brake
## and fume extractor, a remote 12.7 mm on the roof, a travel lock folded on
## the glacis. The barrel rides k.elev (pivot at the trunnions).
static func sochor(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var c := VmCsat.CAM
	var m := k.root
	var ring := _t100(k, team, true)
	var t := k._pivot(m, ring + Vector3(0, 0, 0.5))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.2, 1.25, 0.1, c, null, 22)
	k._add(t, VmCsat._chamfer_loft("csat_sch_tur", [-1.5, -2.0, 1.5, -2.0, 1.62, -1.5, 1.62, 2.75, -1.62, 2.75, -1.62, -1.5],
		[-1.3, -1.45, 1.3, -1.45, 1.46, -1.1, 1.48, 2.62, -1.48, 2.62, -1.46, -1.1], 0.06, 1.28, 0.08), c, null, Vector3.ZERO)
	# flat sides: a crew door, stowage boxes, vents; the ammunition door at the back
	for s: float in [-1.0, 1.0]:
		# each crew door's sealed face looks out of its own side
		VehicleDoors.leaf(k, t, Vector3(0.03, 0.85, 0.7), Vector3(s * 1.565, 0.62, 0.4), c, null, Vector3(0, 0, s * 0.11), 0, s)
		VehicleDoors.pull(k, t, Vector3(s * 1.58, 0.62, 0.15), Vector3(s * cos(0.11), sin(0.11), 0), Vector3.BACK, 0.14)
		VehicleEquipment.storage(k, t, Vector3(s * 1.72, 0.45, 1.75), Vector3(0.3, 0.42, 1.0), c, null, Vector3.ZERO)
		# a louvred vent on the side plate, which has leaned in to 1.5 m out at
		# the vent's height
		var lean := (Basis.from_euler(Vector3(0, 0, s * 0.11)) * Basis.from_euler(Vector3(0, s * PI / 2, 0))).get_euler()
		VehicleFittings.grille(k, t, Vector3(s * 1.505, 0.95, -0.6), Vector2(0.5, 0.3), lean, "gunmetal_w", null, 4)
		VmCsat._smoke(k, t, Vector3(s * 1.42, 1.02, -1.25), s, 4, 0.6)
		VmCsat._antenna(k, t, Vector3(s * 1.2, 1.28, 2.4), 2.0 if s < 0 else 1.5)
	# grab handles along each flank's top, which the crew climb by and hold
	# when riding on the roof, and the tarpaulin rolled across the roof's back
	for s: float in [-1.0, 1.0]:
		for hz: float in [-0.25, 0.9, 1.7, 2.35]:
			VehicleDoors.pull(k, t, Vector3(s * 1.497, 1.15, hz), Vector3(s * cos(0.11), sin(0.11), 0), Vector3.BACK, 0.3, 0.014)
	VehicleCloth.roll(k, t, Vector3(-0.72, 1.41, 2.36), 0.13, 1.0, Vector3(0, 0, PI / 2), Color(0.36, 0.35, 0.26))
	# the tactical number on the turret's flanks ahead of the crew doors
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, VmCsat.TAC), 0.45, Vector3(1.62, 0.06, 2.75), Vector3(1.62, 0.06, -1.5), Vector3(1.46, 1.28, -1.1), Vector3(1.48, 1.28, 2.62), Vector2(0.776, 0.36))
	VehicleDoors.leaf(k, t, Vector3(1.0, 0.7, 0.04), Vector3(0.45, 0.6, 2.69), c, null, Vector3.ZERO, 2)
	VehicleDoors.pull(k, t, Vector3(0.0, 0.6, 2.71), Vector3.BACK, Vector3.UP, 0.16)
	# roof: hatches, the commander's panoramic sight, the remote 12.7 mm
	VmCsat._hatch(k, t, Vector3(0.65, 1.28, 0.5), 0.3)
	VmCsat._hatch(k, t, Vector3(-0.2, 1.28, 1.6), 0.28)
	VehicleMounts.sight(k, t, Vector3(0.75, 1.68, -0.6), Vector3(0.34, 0.26, 0.34), [Rect2(Vector2(0, 0.02), Vector2(0.2, 0.12))], c, null, Vector3(0.1, 0.12, 0.41))
	VehicleMounts.sight(k, t, Vector3(-0.85, 1.42, -0.85), Vector3(0.36, 0.3, 0.44), [Rect2(Vector2(0, 0.03), Vector2(0.24, 0.14))], c)
	VmCsat._rcws(k, t, Vector3(-0.65, 1.28, 0.6), "hmg")
	k._team_mark(t, team, Vector3(0.5, 1.285, 2.0), Vector3(0.7, 0.02, 0.5))
	# the crew's kit on the roof's free plate aft of the hatches, each side,
	# clear of the mark, the rolled tarpaulin and the remote gun's base (a
	# howitzer's crew lives on its turret roof: from above, 7 m² of bare plate
	# read as a box lid)
	VmCore.roof_kit(k, t, Vector3(1.0, 1.28, 1.3), 0.0, Vector2(0.44, 0.55), 0, Color(0.36, 0.35, 0.26))
	VmCore.roof_kit(k, t, Vector3(-1.0, 1.28, 1.45), 0.0, Vector2(0.42, 0.5), 1, Color(0.36, 0.35, 0.26))
	# the barrel on its trunnions: mantlet, recoil cylinders, fume extractor,
	# the long tube ending inside the double-baffle muzzle brake's sleeve
	var e := k._pivot(t, Vector3(0, 0.72, -1.5))
	k.elev = e
	VehicleMounts.mantlet(k, e, Vector3(0.82, 0.66, 0.6), Vector3(0, 0.0, -0.38), c)
	for s: float in [-1.0, 1.0]:
		VehicleFrames.ram(k, e, Vector3(s * 0.2, 0.22, -1.35), Vector3(s * 0.2, 0.22, -0.45), 0.07, "gunmetal_w", null, 0.35, Vector3.RIGHT, false, false)
	k._cyl(e, 0.22, 0.2, 0.6, Vector3(0, 0, -0.95), Vector3(PI / 2, 0, 0), "paint", VmCsat.GUN_PAINT, 14)
	VehicleFittings.barrel(k, e, Vector3(0, 0, -1.1), Vector3(0, 0, -6.8), 0.115, "paint", VmCsat.GUN_PAINT)
	VehicleFittings.evacuator(k, e, Vector3(0, 0, -3.2), 0.2, 0.7, "paint", VmCsat.GUN_PAINT)
	VehicleWeapons.muzzle_brake(k, e, Vector3(0, 0, -6.66), Vector3(0, 0, -7.15), Vector2(0.42, 0.36), "double", "gunmetal_w", null, 0.115)
	k.gun_tip = k._tip(e, Vector3(0, 0, -7.2))
	# the travel lock, folded down on the glacis: two arms converging from
	# their hinges on the nose to the cradle
	var gu := Vector3(0, 0.48, 1.55).normalized()
	VehicleMounts.travel_lock(k, m, Vector3(0, 1.2, -3.6), Vector3(0, 1.5, -2.64), Vector3(0, gu.z, -gu.y))
