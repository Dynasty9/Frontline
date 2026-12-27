class_name VmNato8x8
extends RefCounted
## 8x8s: Marshall (Patria AMV), Rhino (Rooikat MTTD): one of VmNato's models (VmNato.build picks it by key).
## Conventions and shared parts as in VmNato.


## Road wheels on independent suspension either side at +-x: the tyres, the
## lower and upper wishbones going in to the hull, a mud flap behind the last.
static func _axles(k: VehicleModels, m: Node3D, x: float, zs: Array, r: float, w: float) -> void:
	for s: float in [-1.0, 1.0]:
		for z: Variant in zs:
			k._wheel(m, Vector3(s * x, r, z), r, w)
			VehicleRunningGear.wishbone(k, m, Vector3(s * (x - 0.608), r - 0.109, z), Vector3(s * (x - 0.192), r - 0.051, z), Vector3(s * (x - 0.589), r + 0.263, z - 0.05), Vector3(s * (x - 0.211), r + 0.217, z - 0.05), Vector2(0.16, 0.08), Vector2(0.14, 0.07))
		var zl: float = zs[zs.size() - 1]
		VehicleFittings.mudflap(k, m, Vector3(s * x, r * 0.85, zl + r + 0.12), Vector2(w + 0.04, 0.42))


## Patria AMV with the Denel 40 mm turret: the long flat-sided hull over eight
## big wheels, the long raked glacis with the trim vane folded on it, the
## driver forward left beside the engine, the troop compartment and its ramp
## at the back, the two-man turret mid-hull.
static func marshall(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var cam := VmNato._cam(team)
	var m := k.root
	var wr := 0.6
	var roof := 2.14
	_axles(k, m, 1.08, [-2.55, -1.05, 0.8, 2.3], wr, 0.44)
	# lower hull between the wheels; the nose and tail blocks full width
	k._add(m, VehicleModels.loft("nato_amv_low", [-0.6, -3.1, 0.6, -3.1, 0.6, 3.5, -0.6, 3.5], [-0.86, -3.6, 0.86, -3.6, 0.86, 3.85, -0.86, 3.85], 0.46, 1.27), cam, null, Vector3.ZERO)
	k._add(m, VehicleModels.loft("nato_amv_nose", [-1.1, -3.45, 1.1, -3.45, 1.25, -3.25, -1.25, -3.25], [-1.15, -3.85, 1.15, -3.85, 1.38, -3.25, -1.38, -3.25], 0.78, 1.27), cam, null, Vector3.ZERO)
	k._add(m, VehicleModels.loft("nato_amv_tail", [-1.3, 2.98, 1.3, 2.98, 1.3, 3.8, -1.3, 3.8], [-1.38, 2.98, 1.38, 2.98, 1.38, 3.85, -1.38, 3.85], 0.74, 1.27), cam, null, Vector3.ZERO)
	# the upper hull: a vertical band over the wheels, then the sides leaning in
	var r0 := [-1.15, -3.85, 1.15, -3.85, 1.4, -3.45, 1.4, 3.85, -1.4, 3.85, -1.4, -3.45]
	var r1 := [-1.1, -3.72, 1.1, -3.72, 1.4, -3.3, 1.4, 3.85, -1.4, 3.85, -1.4, -3.3]
	var r2 := [-0.92, -2.42, 0.92, -2.42, 1.16, -2.18, 1.16, 3.78, -1.16, 3.78, -1.16, -2.18]
	var hull := VmNato._rings([r0, 1.26, r1, 1.56, r2, roof])
	k._add(m, VehicleModels.solid(hull, "nato_amv_hull", false, 0.05), cam, null, Vector3.ZERO)
	# the welds along the roof's chamfered edge and along the crease where
	# the sides start leaning in
	VmNato._weld(k, m, VmNato._seated(hull, 0.05), cam)
	VmNato._weld(k, m, [Vector3(-1.4, 1.56, 3.85), Vector3(-1.4, 1.56, -3.3), Vector3(-1.1, 1.56, -3.72), Vector3(1.1, 1.56, -3.72), Vector3(1.4, 1.56, -3.3), Vector3(1.4, 1.56, 3.85)], cam)
	# wheel wells: dark liners under the overhang over each wheel
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.55, -1.05, 0.8, 2.3]:
			k._box(m, Vector3(0.5, 0.03, 1.3), Vector3(s * 1.12, 1.245, z), "gunmetal_w", null, Vector3.ZERO, false)
	# the lower side plates down between the wheels, an arch over each (the
	# AMV's paired wheels leave only a narrow web between their arches)
	VmCore.wheel_wells(k, m, "nato_amv_wells", 1.315, 1.395, 0.8, 1.27, -3.3, 2.99, [-2.55, -1.05, 0.8, 2.3], wr, wr + 0.12, 0.84, cam)
	# glacis: the trim vane folded flat, the driver's hatch and periscopes,
	# the engine deck grilles on the right, lights and tow eyes on the nose
	var ga := Vector2(-3.72, 1.56)
	var gb := Vector2(-2.42, roof)
	var vane_foot := ga.lerp(gb, 0.12)
	var vane_top := ga.lerp(gb, 0.62)
	var glacis := (gb - ga).normalized()
	VehicleMounts.trim_vane(k, m, Vector3(0, vane_foot.y, vane_foot.x), Vector3(0, vane_top.y, vane_top.x), 2.3, 0.06, Vector3(0, glacis.x, -glacis.y), cam, null, 2, 3)
	VehicleFittings.hatch(k, m, Vector3(-0.6, roof + 0.03, -2.0), 0.3, cam, null, 1.0, 0.06)
	for i in 3:
		VehicleFittings.periscope(k, m, Vector3(-0.78 + i * 0.18, roof + 0.05, -2.36), Vector3(0.16, 0.1, 0.07), Vector3(0, (i - 1) * 0.3, 0))
	VehicleFittings.grille(k, m, Vector3(0.42, roof + 0.035, -1.55), Vector2(1.0, 1.1), Vector3(-PI / 2, 0, 0), cam, null, 6)
	# non-skid walkways: the driver's way back along the deck beside the
	# engine grille, and the roof behind the troop hatches
	VmNato._walkway(k, m, Vector3(-0.62, roof, -1.26), Vector2(0.62, 0.72))
	VmNato._walkway(k, m, Vector3(0, roof, 3.38), Vector2(1.36, 0.5))
	for s: float in [-1.0, 1.0]:
		VmNato._lamp(k, m, Vector3(s * 1.0, 1.14, -3.6), 0.07)
		VmNato._lamp(k, m, Vector3(s * 0.72, 1.14, -3.68), 0.06, -1.0, false)
		VmNato._shackle(k, m, Vector3(s * 0.5, 0.9, -3.62))
	# exhaust grille on the right side, forward, and the diesel's soot
	# streaked back from it along the band over the wheels
	VehicleFittings.grille(k, m, Vector3(1.43, 1.42, -2.2), Vector2(0.6, 0.32), Vector3(0, PI / 2, 0), cam, null, 4)
	VehicleBody.soot(k, m, Vector3(1.4, 1.42, -1.94), Vector3.BACK, Vector3.UP, Vector3.RIGHT, 0.8, 0.2)
	# side details: stowage bins on the sloping sides, vision blocks, a tow
	# cable clipped along the hull
	for s: float in [-1.0, 1.0]:
		VmNato._xy_bin(k, m, s, 0.2, 1.3, Vector2(1.4, 1.56), Vector2(1.16, roof), 0.14, cam)
		# a bolted appliqué module over the driver's and engine bay's flank
		VmNato._xy_module(k, m, s, -1.48, 0.95, Vector2(1.4, 1.56), Vector2(1.16, roof), 0.06, cam, Vector2i(3, 2), 0.05)
		VmNato._xy_bin(k, m, s, 2.6, 1.1, Vector2(1.4, 1.56), Vector2(1.16, roof), 0.14, cam)
		# the butt weld where the flank's two side plates meet, up the side
		# and over the crease between the forward vision block and the bin,
		# so the 7 m side reads as welded plate, not one moulded slab (a
		# wreck stays as it was)
		if not k.wreck:
			VmNato._weld(k, m, [Vector3(s * 1.4, 1.27, -0.62), Vector3(s * 1.4, 1.56, -0.62), Vector3(s * 1.177, 2.1, -0.62)], cam, 0.014)
		for z: float in [-0.9, 1.5]:
			VehicleMaterials.glaze(k, VmNato._xy(k, m, s, z, 0.22, Vector2(1.36, 1.64), Vector2(1.26, 1.86), 0.05, 0.02, "glass", null, false), "armor_glass", VehicleMounts.BLOCK)
			# the armoured brow welded over the block, so it sits in the side
			# under its own shadow rather than as a dark tile on the paint
			if not k.wreck:
				VmNato._xy(k, m, s, z, 0.25, Vector2(1.268, 1.88), Vector2(1.251, 1.92), 0.07, 0.035, cam)
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.42, 1.38, -2.9), Vector3(s * 1.42, 1.38, 3.3)], 0.025, 0.04)
		k._box(m, Vector3(0.05, 0.12, 0.3), Vector3(s * 1.42, 1.4, 3.5), "gunmetal_w")
		VmNato._antenna(k, m, Vector3(s * 0.95, roof, 3.45), 1.6)
	# roof over the troop compartment: two hatches, periscopes
	for s: float in [-1.0, 1.0]:
		VehicleFittings.panel_hatch(k, m, Vector3(s * 0.48, roof + 0.03, 2.55), Vector3(0.72, 0.06, 0.95), cam)
		for z: float in [1.75, 3.4]:
			VehicleFittings.periscope(k, m, Vector3(s * 0.95, roof + 0.05, z), Vector3(0.14, 0.1, 0.12), Vector3(0, -s * PI / 2, 0))
	# the section's kit on the roof's left edge outboard of the troop hatch,
	# between its periscopes, where it doesn't foul the hatch's swing (a
	# 6 m roof with kit only on the turret read as bare plate from above)
	VmCore.roof_kit(k, m, Vector3(-0.99, roof, 2.55), 0.0, Vector2(0.26, 0.9), 2, VmNato.BAG)
	# an air-recognition panel, folded, on the rear walkway
	VehicleEquipment.recognition_panel(k, m, Vector3(0, roof + 0.006, 3.38), Vector3.ZERO, true)
	# the rear: ramp with its door and the door's lever handle, hinges, lights
	VehicleDoors.leaf(k, m, Vector3(1.75, 1.15, 0.08), Vector3(0, 1.4, 3.86), cam)
	VehicleDoors.leaf(k, m, Vector3(0.6, 0.95, 0.04), Vector3(0.42, 1.48, 3.91), cam)
	VehicleDoors.lever(k, m, Vector3(0.18, 1.45, 3.93), Vector3.BACK, Vector3.DOWN, 0.12, 0.1)
	for s: float in [-1.0, 1.0]:
		# the ramp's heavy hinges along its foot
		VehicleDoors.hinge(k, m, Vector3(s * 0.62, 0.86, 3.82), Vector3.BACK, Vector3.RIGHT, 0.06, "gunmetal_w")
		VmNato._taillight(k, m, Vector3(s * 1.15, 1.72, 3.82))
		VmNato._shackle(k, m, Vector3(s * 1.05, 0.92, 3.86), 1.0)
		VmNato._jerry(k, m, Vector3(s * 1.15, 1.25, 3.95), Color(0.3, 0.33, 0.22), Vector3(0, PI / 2, 0))
	VmNato._team_mark(k, m, team, Vector3(1.405, 1.42, 1.5), Vector3(0.02, 0.2, 0.7))
	VmNato._team_mark(k, m, team, Vector3(-1.405, 1.42, 1.5), Vector3(0.02, 0.2, 0.7))
	# --- the turret: low and faceted, the 40 mm, smoke dischargers, the
	# commander's panoramic sight on its mast
	var t := k._pivot(m, Vector3(0, roof, 0.2))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0.1), 0.9, 0.95, 0.08, cam, null, 20)
	var tb := [-0.42, -1.05, 0.42, -1.05, 0.94, -0.55, 0.97, 1.12, 0.74, 1.4, -0.74, 1.4, -0.97, 1.12, -0.94, -0.55]
	var tt := [-0.34, -0.76, 0.34, -0.76, 0.76, -0.4, 0.79, 1.02, 0.6, 1.24, -0.6, 1.24, -0.79, 1.02, -0.76, -0.4]
	k._add(t, VehicleModels.loft("nato_amv_tur", tb, tt, 0.06, 0.74, 0.04), cam, null, Vector3.ZERO)
	VmNato._weld(k, t, VmNato._seated(VmNato._rings([tb, 0.06, tt, 0.74]), 0.04), cam)
	# gun: the trunnion casting in the turret's face; on the cradle, pivoting
	# in it at the breech, the mantlet's face plate with its canvas boot round
	# the recoil sleeve, the barrel and its muzzle brake, and the coaxial MG
	# beside it, so all of them rise together when the gun is laid high
	VehicleMounts.mantlet(k, t, Vector3(0.44, 0.36, 0.4), Vector3(0, 0.34, -1.18), cam)
	var g := k._pivot(t, Vector3(0, 0.34, -1.32))
	VehicleMounts.mantlet(k, g, Vector3(0.4, 0.32, 0.12), Vector3(0, 0, -0.08), cam, null, Vector3.ZERO, Vector2(0.1, 0.16))
	var tip := VehicleWeapons.autocannon(k, g, Vector3.ZERO, Vector3(0, 0, -3.27), Vector2(0.1, 0.6), Vector2(0.052, 0.058), Vector2(0.08, 0.36), "paint", VmNato.GUN)
	VehicleWeapons.coax(k, g, Vector3(0.32, -0.04, 0.02), 0.3, 0.025)
	k.gun_assembly(g, tip)
	k.mg_tip = k._tip(t, Vector3(0, 0.34, -4.6))
	# sights: gunner's forward left, the commander's panoramic sight on a mast
	VehicleMounts.sight(k, t, Vector3(-0.42, 0.78, -0.5), Vector3(0.3, 0.26, 0.34), [Rect2(Vector2(0, 0.02), Vector2(0.22, 0.16))], cam)
	VehicleMounts.sight(k, t, Vector3(0.45, 1.05, 0.55), Vector3(0.36, 0.3, 0.36), [Rect2(Vector2(0, 0.02), Vector2(0.24, 0.16))], cam, null, Vector3(0.08, 0.1, 0.33))
	# hatches, smoke dischargers, bustle stowage, antenna
	VehicleFittings.hatch(k, t, Vector3(-0.42, 0.69, 0.6), 0.3, cam, null, 1.0, 0.06)
	k._box(t, Vector3(0.12, 0.08, 0.2), Vector3(-0.2, 0.74, 0.6), "gunmetal_w")
	# the crew's kit on the roof's bare front right, ahead of the commander's
	# sight mast (the hull's roof is all hatches and the turret's sweep)
	VmCore.roof_kit(k, t, Vector3(0.4, 0.74, -0.2), 0.0, Vector2(0.45, 0.5), 0, VmNato.BAG)
	for s: float in [-1.0, 1.0]:
		VmNato._smoke(k, t, Vector3(s * 0.92, 0.5, -0.55), s, 4, s * -0.55)
		k._box(t, Vector3(0.06, 0.3, 0.9), Vector3(s * 1.0, 0.36, 0.55), cam, null, Vector3(0, 0, s * 0.18))
		if team >= 0:
			# the tactical code on the turret's side plates
			VmNato._stencil(k, t, VmNato._tac(rng_seed), 0.18, Vector3(s * 1.0295, 0.3654, 0.55), Vector3(0, 0, -s), Vector3(s * 0.984, 0.179, 0))
	# the bustle basket: an open wire basket on brackets off the turret's
	# back, the crew's kit stowed in it
	VmNato._bustle_basket(k, t, Vector3(0, 0.2, 1.68), Vector3(1.5, 0.3, 0.5), 1.36, cam)
	k._bag(t, Vector3(0.7, 0.32, 0.36), Vector3(-0.35, 0.37, 1.7), "canvas", VmNato.BAG, Vector3(0, 0.08, 0))
	VmNato._ammo_can(k, t, Vector3(0.3, 0.33, 1.7), Vector3(0, PI / 2, 0))
	VmNato._antenna(k, t, Vector3(-0.6, 0.66, 1.25), 1.5)


## Rooikat with the 120 mm MTTD turret: a long low hull with a pointed nose
## and a ridge up the glacis, the sides leaning in over eight big wheels, the
## big turret set mid-rear with its long bustle and the long 120 mm with a
## fume extractor. up: reactive armour on the nose and turret, slat cages
## along the sides and over the back, and a remote .50 on the turret roof.
static func rhino(k: VehicleModels, team: int, up: bool, rng_seed := 0) -> void:
	var cam := VmNato._cam(team)
	var m := k.root
	var wr := 0.6
	var roof := 1.96
	_axles(k, m, 1.1, [-2.45, -0.95, 1.05, 2.5], wr, 0.44)
	# the lower hull: a pointed nose under the glacis, sides inboard of the wheels
	var lb := [-0.1, -3.0, 0.1, -3.0, 0.62, -2.7, 0.62, 3.3, -0.62, 3.3, -0.62, -2.7]
	var lt := [-0.16, -3.58, 0.16, -3.58, 0.88, -3.05, 0.88, 3.55, -0.88, 3.55, -0.88, -3.05]
	k._add(m, VehicleModels.loft("nato_rk_low", lb, lt, 0.5, 1.22), cam, null, Vector3.ZERO)
	k._add(m, VehicleModels.loft("nato_rk_tail", [-1.3, 3.08, 1.3, 3.08, 1.3, 3.5, -1.3, 3.5], [-1.4, 3.08, 1.4, 3.08, 1.4, 3.55, -1.4, 3.55], 0.75, 1.22), cam, null, Vector3.ZERO)
	# the upper hull: the arrowhead nose climbing to a narrow front of the roof
	var u0 := [-0.16, -3.58, 0.16, -3.58, 1.42, -2.78, 1.42, 3.55, -1.42, 3.55, -1.42, -2.78]
	var u1 := [-0.15, -3.42, 0.15, -3.42, 1.42, -2.62, 1.42, 3.55, -1.42, 3.55, -1.42, -2.62]
	var u2 := [-0.36, -2.3, 0.36, -2.3, 1.12, -1.82, 1.12, 3.48, -1.12, 3.48, -1.12, -1.82]
	# (the roof's chamfer kept narrow: the driver's periscopes stand at its
	# front edge)
	var hull := VmNato._rings([u0, 1.21, u1, 1.45, u2, roof])
	k._add(m, VehicleModels.solid(hull, "nato_rk_hull", false, 0.04), cam, null, Vector3.ZERO)
	VmNato._weld(k, m, VmNato._seated(hull, 0.04), cam)
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.45, -0.95, 1.05, 2.5]:
			k._box(m, Vector3(0.52, 0.03, 1.3), Vector3(s * 1.12, 1.195, z), "gunmetal_w", null, Vector3.ZERO, false)
	# the lower side plates between the wheels, an arch over each, from the
	# foot of the arrowhead nose back to the tail block
	VmCore.wheel_wells(k, m, "nato_rk_wells", 1.335, 1.415, 0.8, 1.22, -2.78, 3.09, [-2.45, -0.95, 1.05, 2.5], wr, wr + 0.12, 0.86, cam)
	# the driver's hatch centred at the top of the glacis, his periscopes,
	# lights in guards on the nose, tow eyes
	VehicleFittings.hatch(k, m, Vector3(0, roof + 0.03, -1.9), 0.28, cam, null, 1.0, 0.06)
	for i in 3:
		VehicleFittings.periscope(k, m, Vector3(-0.18 + i * 0.18, roof + 0.05, -2.24), Vector3(0.16, 0.1, 0.07), Vector3(0, (i - 1) * 0.35, 0))
	VmNato._tube(k, m, Vector3(0, 1.22, -3.56), Vector3(0, roof + 0.01, -2.3), 0.04, cam)
	for s: float in [-1.0, 1.0]:
		# non-skid walkways either side of the driver's hatch, up to the turret
		VmNato._walkway(k, m, Vector3(s * 0.64, roof, -1.38), Vector2(0.44, 0.7))
		VmNato._lamp(k, m, Vector3(s * 0.95, 1.36, -2.88), 0.07)
		VmNato._shackle(k, m, Vector3(s * 0.32, 0.98, -3.32))
		# big stowage bins along the leaning sides, the engine deck louvres
		VmNato._xy_bin(k, m, s, -0.6, 1.5, Vector2(1.42, 1.45), Vector2(1.12, roof), 0.16, cam)
		VmNato._xy_bin(k, m, s, 1.25, 1.2, Vector2(1.42, 1.45), Vector2(1.12, roof), 0.16, cam)
		# the butt weld between the side's two plates, up the gap between
		# the bins (one plate nose to tail read as a moulded slab; a wreck
		# stays as it was)
		if not k.wreck:
			VmNato._weld(k, m, [Vector3(s * 1.42, 1.22, 0.4), Vector3(s * 1.42, 1.45, 0.4), Vector3(s * 1.144, 1.92, 0.4)], cam, 0.014)
		# (the grab rail along the side, painted with the hull it's welded to)
		k._box(m, Vector3(0.06, 0.06, 2.8), Vector3(s * 1.44, 1.32, 0.3), cam)
		# the engine's exhaust outlets on the hull's rear flanks, a louvred
		# guard in the hull's paint over each (bare steel slabs there read
		# from above as black holes in the sides); a wreck keeps the slabs
		if k.wreck:
			k._box(m, Vector3(0.05, 0.3, 0.55), Vector3(s * 1.43, 1.0, 3.1), "gunmetal_w")
		else:
			k._box(m, Vector3(0.05, 0.3, 0.55), Vector3(s * 1.43, 1.0, 3.1), cam)
			VehicleFittings.grille(k, m, Vector3(s * 1.485, 1.0, 3.1), Vector2(0.48, 0.24), VmCsat._face_rot(Vector3(s, 0, 0), Vector3.UP), cam, null, 3)
		VmNato._taillight(k, m, Vector3(s * 1.15, 1.5, 3.57))
		VmNato._shackle(k, m, Vector3(s * 0.7, 0.95, 3.58), 1.0)
		VmNato._antenna(k, m, Vector3(s * 0.95, roof, 3.3), 1.5)
	VehicleFittings.grille(k, m, Vector3(0, roof + 0.035, 2.85), Vector2(1.6, 0.9), Vector3(-PI / 2, 0, 0), cam, null, 5)
	k._box(m, Vector3(1.9, 0.6, 0.06), Vector3(0, 1.5, 3.57), "gunmetal_w")
	VmNato._team_mark(k, m, team, Vector3(1.425, 1.33, -1.6), Vector3(0.02, 0.18, 0.6))
	VmNato._team_mark(k, m, team, Vector3(-1.425, 1.33, -1.6), Vector3(0.02, 0.18, 0.6))
	# --- the turret: wedged front faces round the gun, a long bustle
	var t := k._pivot(m, Vector3(0, roof, 0.5))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0), 1.05, 1.1, 0.08, cam, null, 20)
	var tb := [-0.48, -1.5, 0.48, -1.5, 1.16, -0.85, 1.2, 1.95, 0.98, 2.3, -0.98, 2.3, -1.2, 1.95, -1.16, -0.85]
	var tt := [-0.4, -1.22, 0.4, -1.22, 0.98, -0.68, 1.02, 1.9, 0.84, 2.16, -0.84, 2.16, -1.02, 1.9, -0.98, -0.68]
	k._add(t, VehicleModels.loft("nato_rk_tur", tb, tt, 0.06, 0.8, 0.05), cam, null, Vector3.ZERO)
	VmNato._weld(k, t, VmNato._seated(VmNato._rings([tb, 0.06, tt, 0.8]), 0.05), cam)
	# the gun: mantlet and its canvas boot, barrel with its thermal sleeve and
	# fume extractor, the muzzle reference sensor
	var gy := 0.42
	VehicleMounts.mantlet(k, t, Vector3(0.62, 0.5, 0.42), Vector3(0, gy, -1.55), cam, null, Vector3.ZERO, Vector2(0.13, 0.24))
	k._cyl(t, 0.13, 0.13, 0.7, Vector3(0, gy, -2.05), Vector3(PI / 2, 0, 0), "paint", VmNato.GUN, 14)
	VehicleFittings.barrel(k, t, Vector3(0, gy, -2.1), Vector3(0, gy, -6.5), 0.10, "paint", VmNato.GUN)
	VehicleFittings.evacuator(k, t, Vector3(0, gy, -3.25), 0.165, 0.7, "paint", VmNato.GUN)
	VehicleWeapons.muzzle_sensor(k, t, Vector3(0, gy + 0.15, -6.4), Vector3(0.08, 0.06, 0.12), Vector3(0, gy, -6.4), 0.1)
	k.gun_tip = k._tip(t, Vector3(0, gy, -6.52))
	VehicleWeapons.coax(k, t, Vector3(0.42, gy - 0.08, -1.7), 0.3, 0.025)
	k.mg_tip = k._tip(t, Vector3(0.42, gy - 0.08, -1.86))
	# sights: the gunner's ahead on the left, the commander's cupola and his
	# panoramic sight on the right; the loader's hatch
	VehicleMounts.sight(k, t, Vector3(-0.62, 0.95, -0.5), Vector3(0.36, 0.3, 0.42), [Rect2(Vector2(0, 0.03), Vector2(0.26, 0.18))], cam)
	VehicleMounts.cupola(k, t, Vector3(0.52, 0.9, 0.6), 0.34, 0.36, 0.2, 5, -0.9, 0.45, cam, null, Vector3(0.1, 0.08, 0.05))
	VehicleFittings.hatch(k, t, Vector3(0.52, 1.03, 0.6), 0.3, cam, null, 1.0, 0.06)
	VehicleMounts.sight(k, t, Vector3(0.62, 1.2, -0.4), Vector3(0.32, 0.28, 0.32), [Rect2(Vector2(0, 0.02), Vector2(0.22, 0.14))], cam, null, Vector3(0.07, 0.08, 0.4))
	VehicleFittings.hatch(k, t, Vector3(-0.5, 0.83, 0.75), 0.28, cam, null, 1.0, 0.06)
	if not up:
		# the loader's MG on its pintle ahead of his hatch, at his chest when he
		# stands in it, its box on the left and the belt into the feed (the
		# urban package's remote .50 behind the hatch takes its place)
		k.roof_gun = Vector3(-0.5, 1.28, 0.38)
		VehicleMounts.pintle(k, t, Vector3(-0.5, 0.8, 0.38), k.roof_gun, "gunmetal_w", null, Vector2(0.03, 0.04), Vector2(0.08, 0.13))
		VehicleWeapons.mmg(k, t, k.roof_gun, k.roof_gun + Vector3(0, 0.01, -0.8), 1.0, -1.0, true, "gunmetal_w", VmNato.STOW)
	for s: float in [-1.0, 1.0]:
		VmNato._smoke(k, t, Vector3(s * 1.06, 0.6, -0.72), s, 4, s * -0.5)
		# bins on the bustle sides
		VehicleEquipment.storage(k, t, Vector3(s * 1.18, 0.42, 1.35), Vector3(0.24, 0.42, 1.0), cam, null, Vector3(0, 0, s * 0.1))
		if not up:
			# The MTTD's crew sit behind bolt-on armour modules on the turret's
			# flanks, between the smoke dischargers and the bins: thick
			# chamfered slabs with heavy bolts, so the side reads as armour
			# hung on a hull rather than one blank wall (the urban package
			# hangs reactive bricks there instead), the turret number on it.
			var face := VmNato._xy_module(k, t, s, 0.15, 1.2, Vector2(1.168, 0.06), Vector2(0.986, 0.8), 0.1, cam, Vector2i(4, 2), 0.06)
			if team >= 0:
				VmNato._stencil(k, t, VmNato._tac(rng_seed, false), 0.24, face, Vector3(0, 0, -s), Vector3(s * 0.971, 0.239, 0))
	VmNato._bustle_basket(k, t, Vector3(0, 0.28, 2.5), Vector3(2.0, 0.36, 0.46), 2.26, cam)
	k._bag(t, Vector3(0.8, 0.36, 0.38), Vector3(0.45, 0.47, 2.5), "canvas", VmNato.BAG, Vector3(0, -0.1, 0))
	# the crosswind sensor on its mast
	VehicleMounts.mast_segment(k, t, Vector3(0.1, 1.0, 1.9), 0.45, 0.018)
	# the crew's kit on the bustle's roof behind the cupola, and behind the
	# loader's hatch where the urban package doesn't put its remote .50
	VmCore.roof_kit(k, t, Vector3(0.55, 0.8, 1.55), PI / 2, Vector2(0.45, 0.6), 0, VmNato.BAG)
	if not up:
		VmCore.roof_kit(k, t, Vector3(-0.5, 0.8, 1.5), PI / 2, Vector2(0.45, 0.6), 1, VmNato.BAG)
	k._box(t, Vector3(0.14, 0.05, 0.05), Vector3(0.1, 1.24, 1.9), "gunmetal_w", null, Vector3.ZERO, false)
	# a small sensor head on each front corner of the roof, its window forward
	for s: float in [-1.0, 1.0]:
		VehicleMounts.sight(k, t, Vector3(s * 0.85, 0.85, -0.55), Vector3(0.14, 0.1, 0.14), [Rect2(Vector2(0, 0.01), Vector2(0.1, 0.06))], "gunmetal_w")
	VmNato._jerry(k, t, Vector3(-0.45, 0.525, 2.5), Color(0.3, 0.33, 0.22), Vector3(0, PI / 2, 0))
	VmNato._jerry(k, t, Vector3(-0.85, 0.525, 2.5), Color(0.3, 0.33, 0.22), Vector3(0, PI / 2, 0))
	if not up:
		VmNato._antenna(k, t, Vector3(-0.8, 0.8, 2.2), 1.6)
		return
	# --- urban package: ERA bricks on the turret front and cheeks and along
	# the glacis, slat cages round the hull sides and back, a remote .50
	for s: float in [-1.0, 1.0]:
		# the turret's front cheeks and the forward half of its sides
		VmNato._era(k, t, Vector3(s * 0.48, 0.06, -1.5), Vector3(s * 1.16, 0.06, -0.85), Vector3(s * 0.4, 0.8, -1.22), Vector3(s * 0.98, 0.8, -0.68), 3, 2, Vector3(s, 0.2, -1.0), cam, 0.12)
		VmNato._era(k, t, Vector3(s * 1.16, 0.06, -0.85), Vector3(s * 1.2, 0.06, 1.95), Vector3(s * 0.98, 0.8, -0.68), Vector3(s * 1.02, 0.8, 1.9), 3, 2, Vector3(s, 0.0, 0.0), cam, 0.12, 0.02, 0.56)
		# both plates of the arrowhead glacis
		VmNato._era(k, m, Vector3(s * 0.15, 1.45, -3.42), Vector3(s * 1.42, 1.45, -2.62), Vector3(s * 0.36, 1.96, -2.3), Vector3(s * 1.12, 1.96, -1.82), 4, 2, Vector3(s * 0.4, 0.6, -0.8), cam)
	# slat cages: a frame standing off each side and across the back
	for s: float in [-1.0, 1.0]:
		VehicleMounts.slats(k, m, Vector3(s * 1.62, 1.255, -2.0), Vector3(s * 1.62, 1.255, 2.8), 0.85, 0.19, false, cam, null, cam)
		for z: float in [-2.0, -0.4, 1.2, 2.8]:
			VehicleFrames.beam(k, m, Vector3(s * 1.38, 1.6, z), Vector3(s * 1.62, 1.6, z), 0.04, 0.04, "gunmetal_w" if k.wreck else cam)
	VehicleMounts.slats(k, m, Vector3(-1.62, 1.255, 3.85), Vector3(1.62, 1.255, 3.85), 0.85, 0.19, false, cam, null, cam)
	for s: float in [-1.0, 1.0]:
		VehicleFrames.beam(k, m, Vector3(s * 1.6, 1.9, 3.25), Vector3(s * 1.6, 1.9, 3.85), 0.05, 0.05, "gunmetal_w" if k.wreck else cam)
	# the remote weapon station on the turret roof (it turns with the gun)
	VmNato._rcws(k, t, Vector3(-0.35, 0.8, 1.35), "hmg", cam, 0.9)
	k.turret = t
