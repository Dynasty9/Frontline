class_name VmGorgon
extends RefCounted
## Gorgon: Pandur II 8x8: one of VmIndep's models (VmIndep.build picks it by key).
## Conventions and shared parts as in VmIndep.


## Pandur II 8x8: a flat-sided box overhanging eight wheels (the gap between
## the second and third axles), the sloped bow with the trim vane folded on
## it, the driver front-left and the engine front-right, the big rear door;
## a low turret aft of centre with the 30 mm cannon and a Titan tube on
## each side.
static func build(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var pc := VmIndep._paint(team)
	var cam: String = pc[0]
	var col: Variant = pc[1]
	var m := k.root
	var wr := 0.56
	var axles := [-2.3, -0.92, 0.98, 2.36]
	# the V-shaped belly between the wheels, the upper hull over them
	k._add(m, VmIndep._block("indep_gorg_low", VmIndep._oct(-0.6, 0.6, -3.1, 3.35, 0.1), VmIndep._oct(-0.88, 0.88, -3.72, 3.7, 0.1), 0.45, 1.2, 0.04), cam, col, Vector3.ZERO)
	k._add(m, VmIndep._armour([VmIndep._ring(VmIndep._oct(-1.335, 1.335, -3.72, 3.72, 0.08), 1.2), VmIndep._ring(VmIndep._oct(-1.335, 1.335, -3.06, 3.72, 0.08), 1.85), VmIndep._ring(VmIndep._oct(-1.17, 1.17, -2.84, 3.66, 0.08), 2.08)], "indep_gorg_up", 0.05), cam, col, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		for z: Variant in axles:
			k._wheel(m, Vector3(s * 1.1, wr, z), wr, 0.42, cam, col)
			# the wheel well's dark liner under the overhang
			k._box(m, Vector3(0.03, 0.4, 1.2), Vector3(s * 0.885, 0.95, z), "plain_dark", null, Vector3.ZERO, false)
		# mud flaps behind the first and last axles
		for z: float in [-1.6, 3.0]:
			VehicleFittings.mudflap(k, m, Vector3(s * 1.1, 0.98, z), Vector2(0.36, 0.3))
	# the lower side plates down between the wheels, under the upper hull's
	# overhang, an arch over each wheel
	VmCore.wheel_wells(k, m, "indep_gorg_wells", 1.315, 1.35, 0.74, 1.21, -3.5, 3.5, axles, wr, wr + 0.12, 0.86, cam, col)
	for s: float in [-1.0, 1.0]:
		# the hull's side: a chine strake at mid height, stowage boxes aft,
		# the side's lifting eyes
		k._box(m, Vector3(0.05, 0.06, 7.2), Vector3(s * 1.345, 1.84, 0.0), cam, col)
		# the side plate's welds: along its foot, where the wheel wells'
		# plates are welded on under it, and a butt joint up its middle
		# between the axles (a 7 m flank is rolled as two plates), so the
		# flank reads as welded armour rather than one moulded slab
		# (a wreck stays as it was)
		if not k.wreck:
			VehicleBody.bead(k, m, [Vector3(s * 1.338, 1.215, -3.5), Vector3(s * 1.338, 1.215, 3.5)], 0.012, cam, col, 4, false)
			VehicleBody.bead(k, m, [Vector3(s * 1.338, 1.23, 0.03), Vector3(s * 1.338, 1.81, 0.03)], 0.012, cam, col, 4, false)
		VehicleEquipment.storage(k, m, Vector3(s * 1.41, 1.5, 1.7), Vector3(0.16, 0.42, 1.0), cam, col, Vector3.ZERO)
		k._box(m, Vector3(0.02, 0.04, 0.95), Vector3(s * 1.495, 1.62, 1.7), "gunmetal_w", null, Vector3.ZERO, false)
		VehicleEquipment.storage(k, m, Vector3(s * 1.41, 1.5, -1.62), Vector3(0.16, 0.42, 0.7), cam, col, Vector3.ZERO)
		# headlight clusters with guards at the bow's corners, tow eyes
		VmIndep._light(k, m, Vector3(s * 1.1, 1.6, -3.32), 0.28, 0.13)
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.62, 1.08, -3.66), -1.0, Vector3(0.12, 0.16, 0.2), 0.05)
		# rear: tail lights, tow eyes, a whip antenna on each corner
		VmIndep._light(k, m, Vector3(s * 1.1, 1.75, 3.74), 0.22, 0.1, 1.0, false, true)
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.75, 1.0, 3.72), 1.0, Vector3(0.12, 0.16, 0.2), 0.05)
		VmIndep._antenna(k, m, Vector3(s * 1.0, 2.08, 3.3), 2.4)
	# the bow: the trim vane folded on the glacis on its hinges, latched at
	# the top; it stands 3.5 cm off the plate, on the old plate's inner face
	var ga := Vector2(-3.72, 1.2)
	var gb := Vector2(-3.06, 1.85)
	var gd := (gb - ga).normalized()
	var off := Vector2(-gd.y, gd.x) * 0.035
	var vh := ga.lerp(gb, 0.12) + off
	var vt := ga.lerp(gb, 0.92) + off
	VehicleMounts.trim_vane(k, m, Vector3(0, vh.y, vh.x), Vector3(0, vt.y, vt.x), 2.2, 0.05, Vector3(0, gd.x, -gd.y), cam, col)
	# roof: the driver's hatch and periscopes front-left, a mirror; the engine
	# grille front-right; the exhaust on the right flank
	VehicleFittings.panel_hatch(k, m, Vector3(-0.62, 2.1, -2.35), Vector3(0.6, 0.06, 0.62), cam, col)
	for i in 3:
		VehicleFittings.periscope(k, m, Vector3(-0.8 + i * 0.18, 2.09, -2.72), Vector3(0.15, 0.08, 0.06), Vector3(-0.4, 0, 0))
	VehicleFittings.mirror(k, m, Vector3(-1.46, 1.96, -2.95), Vector2(0.15, 0.24), 0.3, [Vector3(-1.15, 1.92, -2.95)])
	VehicleFittings.grille(k, m, Vector3(0.62, 2.11, -2.1), Vector2(0.95, 1.15), Vector3(-PI / 2, 0, 0), cam, col, 5)
	# an air-recognition panel folded on the roof behind the driver's hatch,
	# beside the engine grille and clear of the turret's sweep
	VehicleEquipment.recognition_panel(k, m, Vector3(-0.56, 2.082, -1.62), Vector3.ZERO, true)
	# the exhaust's housing on the flank, its louvres on the outer face, the
	# soot streaked back from it as far as the forward bin
	k._box(m, Vector3(0.1, 0.34, 0.55), Vector3(1.38, 1.55, -2.55), "gunmetal_w")
	VehicleFittings.grille(k, m, Vector3(1.46, 1.55, -2.55), Vector2(0.55, 0.34), Vector3(0, PI / 2, 0), cam, col, 3)
	VehicleBody.soot(k, m, Vector3(1.335, 1.55, -2.275), Vector3.BACK, Vector3.UP, Vector3.RIGHT, 0.6, 0.32)
	# the troop compartment's roof hatches, aft, hinged at the back
	for s: float in [-1.0, 1.0]:
		VehicleFittings.panel_hatch(k, m, Vector3(s * 0.5, 2.1, 2.55), Vector3(0.66, 0.06, 0.8), cam, col, 1.0)
	# a camouflage net rolled across the roof behind the hatches
	VehicleCloth.roll(k, m, Vector3(0, 2.2, 3.3), 0.12, 1.5, VmIndep.Z90, Color(0.33, 0.35, 0.24))
	# the section's kit along the roof's right edge, outboard of the troop
	# hatch where it doesn't foul its swing (kit only in the turret's basket
	# left the long roof bare plate from above)
	VmCore.roof_kit(k, m, Vector3(0.99, 2.08, 2.55), 0.0, Vector2(0.26, 0.8), 2, Color(0.33, 0.35, 0.24))
	# the rear door: vision block, handle, hinges; a step under it. (The door
	# is in the upright back plate, its sill where the lower plate starts to
	# slope away under it: run on down, its foot hung 15 cm off that plate.)
	var sill := 0.875 if k.wreck else 1.17
	VehicleDoors.leaf(k, m, Vector3(1.1, 2.125 - sill, 0.08), Vector3(0.1, (2.125 + sill) * 0.5, 3.74), cam, col, Vector3.ZERO, 2)
	VehicleGlazing.rectangle(k, m, Vector2(0.2, 0.12), Vector3(0.1, 1.85, 3.79), Vector3.ZERO, false, null, 0.03)
	VehicleDoors.lever(k, m, Vector3(0.5, 1.45, 3.78), Vector3.BACK, Vector3.DOWN, 0.12, 0.12, 0.025)
	for hy: float in ([1.1, 1.9] if k.wreck else [1.34, 1.9]):
		VehicleDoors.hinge(k, m, Vector3(-0.45, hy, 3.78), Vector3.BACK, Vector3.UP, 0.028, cam, col)
	# (the tread held level by a stay at each end, back under it to the
	# sloping lower plate: 15 cm behind the plate, it hung in the air)
	VehicleFrames.step(k, m, Vector3(0.1, 0.82, 3.8), Vector2(0.9, 0.25), Vector3.ZERO, "gunmetal_w")
	for x: float in ([] if k.wreck else [-0.3, 0.5]):
		VehicleFrames.beam(k, m, Vector3(x, 0.805, 3.89), Vector3(x, 0.58, 3.41), 0.04, 0.012, "gunmetal_w")
	k._team_mark(m, team, Vector3(1.345, 1.45, 0.3), Vector3(0.03, 0.26, 0.7))
	k._team_mark(m, team, Vector3(-1.345, 1.45, 0.3), Vector3(0.03, 0.26, 0.7))
	# the tactical number on each flank, between the forward bin and the panel
	VehicleMarkings.side_number(k, m, VehicleMarkings.tactical_number(rng_seed, VmIndep.TAC), 0.38, Vector3(1.335, 1.2, 3.0), Vector3(1.335, 1.2, -3.0), Vector3(1.335, 1.85, -3.0), Vector3(1.335, 1.85, 3.0), Vector2(0.603, 0.46), VehicleMarkings.STENCIL_AAF)
	# the turret: low and faceted, the 30 mm in its mantlet with the coax
	# beside it, a Titan tube on each side
	var t := k._pivot(m, Vector3(0, 2.08, 0.3))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.03, 0.05), 0.92, 0.94, 0.06, "gunmetal_w", null, 20)
	var tb := [-0.5, -1.12, 0.5, -1.12, 0.96, -0.7, 1.0, 0.78, 0.8, 1.08, -0.8, 1.08, -1.0, 0.78, -0.96, -0.7]
	var tt := [-0.4, -0.86, 0.4, -0.86, 0.8, -0.55, 0.85, 0.7, 0.66, 0.94, -0.66, 0.94, -0.85, 0.7, -0.8, -0.55]
	k._add(t, VmIndep._armour([VmIndep._ring(tb, 0.05), VmIndep._ring(tt, 0.58)], "indep_gorg_tur", 0.05), cam, col, Vector3.ZERO)
	# one gun mask carries the cannon and, on its right, the coax, whose
	# barrel leaves the mask's face through an armoured port
	VehicleMounts.mantlet(k, t, Vector3(0.66, 0.36, 0.32), Vector3(0.12, 0.31, -1.12), cam, col)
	VehicleWeapons.autocannon(k, t, Vector3(0, 0.32, -1.25), Vector3(0, 0.32, -4.4), Vector2(0.085, 0.5), Vector2(0.05, 0.05), Vector2(0.075, 0.2))
	k.mg_tip = k._tip(t, Vector3(0, 0.32, -4.42))
	VehicleWeapons.coax(k, t, Vector3(0.26, 0.24, -1.3), 0.4, 0.02)
	VmIndep._coax_port(k, t, Vector3(0.26, 0.24, -1.28), 0.02)
	for s: float in [-1.0, 1.0]:
		# the Titan tube on its bracket
		k._box(t, Vector3(0.22, 0.12, 0.3), Vector3(s * 0.98, 0.36, -0.15), "gunmetal_w")
		VehicleWeapons.launch_tube(k, t, Vector3(s * 1.1, 0.44, -0.2), 0.09, 1.3, "paint", Color(0.33, 0.35, 0.26), Color(0.3, 0.32, 0.24))
		# smoke dischargers on the front corners
		VmIndep._smoke(k, t, Vector3(s * 0.82, 0.48, -0.66), 3, s * -0.6, 0.5, 0.045)
	k.gun_tip = k._tip(t, Vector3(-1.1, 0.44, -0.9))
	# roof: the gunner's sight front-left, the commander's panoramic sight
	# right, his hatch behind it
	VehicleMounts.sight(k, t, Vector3(-0.4, 0.68, -0.48), Vector3(0.3, 0.24, 0.36), [Rect2(Vector2(0, 0.02), Vector2(0.22, 0.13))], cam, col)
	VehicleMounts.sight(k, t, Vector3(0.5, 0.82, -0.15), Vector3(0.3, 0.18, 0.26), [Rect2(Vector2(0, 0.01), Vector2(0.2, 0.09))], cam, col, Vector3(0.06, 0.07, 0.24))
	VehicleFittings.hatch(k, t, Vector3(0.35, 0.61, 0.5), 0.28, cam, col, 1.0, 0.06)
	VehicleFittings.panel_hatch(k, t, Vector3(-0.35, 0.6, 0.45), Vector3(0.5, 0.05, 0.5), cam, col)
	VmIndep._antenna(k, t, Vector3(-0.6, 0.58, 0.8), 1.9)
	# a stowage basket on the turret's back, a bag in its left half and the
	# crew's kit in the right (half a basket of bare wire read as empty)
	VehicleMounts.basket(k, t, Vector3(0, 0.2, 1.2), Vector3(1.4, 0.3, 0.4))
	VmCore.roof_kit(k, t, Vector3(0.38, 0.215, 1.2), PI / 2, Vector2(0.34, 0.6), 0, Color(0.33, 0.35, 0.24))
	k._bag(t, Vector3(0.7, 0.24, 0.3), Vector3(-0.3, 0.34, 1.2), "canvas", Color(0.36, 0.36, 0.26))
