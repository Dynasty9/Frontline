class_name VmStrider
extends RefCounted
## Strider: KMW Fennek LGS scout car: one of VmIndep's models (VmIndep.build picks it by key).
## Conventions and shared parts as in VmIndep.


## KMW Fennek: low and wide on four big wheels, the steep armoured nose and
## sloped twin windscreen, the cabin sides leaning in, the engine deck at the
## back with its grilles; the sensor mast behind the cabin (the scout's is
## telescopic and tall), an RCWS on the roof of the armed ones (variant 1:
## 12.7 mm HMG, 2: 40 mm GMG).
static func build(k: VehicleModels, team: int, variant: int) -> void:
	var pc := VmIndep._paint(team)
	var cam: String = pc[0]
	var col: Variant = pc[1]
	var m := k.root
	var wr := 0.54
	var wx := 1.06
	var wz := [-1.62, 1.62]
	# the belly between the wheels (its front sloping under the nose)
	k._add(m, VehicleModels.loft("indep_str_core", VmIndep._oct(-0.7, 0.7, -2.2, 2.3, 0.15), VmIndep._oct(-0.84, 0.84, -2.7, 2.72, 0.1), 0.42, 1.18), cam, col, Vector3.ZERO)
	# the nose and tail blocks ahead of and behind the wheel arches, the sills between
	k._add(m, VmIndep._block("indep_str_nose", VmIndep._oct(-1.15, 1.15, -2.62, -2.3, 0.05), VmIndep._oct(-1.26, 1.26, -2.79, -2.3, 0.08), 0.62, 1.18, 0.03), cam, col, Vector3.ZERO)
	k._add(m, VmIndep._block("indep_str_tail", VmIndep._oct(-1.17, 1.17, 2.3, 2.66, 0.05), VmIndep._oct(-1.26, 1.26, 2.3, 2.79, 0.08), 0.62, 1.18, 0.03), cam, col, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.42, 0.56, 1.88), Vector3(s * 1.04, 0.9, 0.0), cam, col)
	# the upper hull: a chine all round, then the armoured nose and windscreen
	# in one steep slope, the cabin's sides leaning in, the engine deck a step
	# lower at the back
	k._add(m, VmIndep._block("indep_str_hull", VmIndep._oct(-1.275, 1.275, -2.79, 2.79, 0.1), VmIndep._oct(-1.25, 1.25, -2.52, 2.77, 0.12), 1.18, 1.36, 0.03), cam, col, Vector3.ZERO)
	k._add(m, VmIndep._armour([VmIndep._ring(VmIndep._oct(-1.25, 1.25, -2.52, 1.05, 0.12), 1.36), VmIndep._ring(VmIndep._oct(-1.02, 1.02, -1.88, 1.0, 0.1), 1.79)], "indep_str_cab", 0.04), cam, col, Vector3.ZERO)
	k._add(m, VmIndep._armour([VmIndep._ring(VmIndep._oct(-1.25, 1.25, 0.95, 2.77, 0.12), 1.36), VmIndep._ring(VmIndep._oct(-1.07, 1.07, 1.0, 2.5, 0.1), 1.7)], "indep_str_deck", 0.035), cam, col, Vector3.ZERO)
	# wheels in their dark wells, mud flaps behind the rear ones
	for s: float in [-1.0, 1.0]:
		for z: Variant in wz:
			k._box(m, Vector3(0.03, 0.5, 1.25), Vector3(s * 0.855, 0.92, z), "plain_dark", null, Vector3.ZERO, false)
			k._wheel(m, Vector3(s * wx, wr, z), wr, 0.38, cam, col)
			# the arch's lip
			VehicleBody.fender(k, m, Vector3(s * 1.24, 1.16, z), Vector3(0.1, 0.06, 1.42), s, cam, col)
		VehicleFittings.mudflap(k, m, Vector3(s * 1.04, 0.8, 2.3), Vector2(0.32, 0.36))
	# windscreen: two armoured panes in heavy frames on the slope, the pillar between
	var ws_a := Vector2(-2.52, 1.36)
	var ws_b := Vector2(-1.88, 1.79)
	# (armoured glass's green-black, VmCsat.ARMOR_GLASS; a wreck's stays as it was)
	var glass: Variant = (null as Variant) if k.wreck else VmCsat.ARMOR_GLASS
	for s: float in [-1.0, 1.0]:
		VehicleMaterials.glaze(k, VmIndep._plate(k, m, s * 0.45, 0.7, ws_a.lerp(ws_b, 0.2), ws_a.lerp(ws_b, 0.86), 0.03, "glass", glass, -0.008, false), "armor_glass", glass)
		VmIndep._plate(k, m, s * 0.45, 0.8, ws_a.lerp(ws_b, 0.13), ws_a.lerp(ws_b, 0.2), 0.035, cam, col, 0.0)
	VmIndep._plate(k, m, 0.0, 0.12, ws_a.lerp(ws_b, 0.13), ws_b, 0.04, cam, col, 0.0)
	# a wiper over each pane, parked along its foot with the spindle in the
	# frame under its outer corner, the blade toward the pillar (stood up the
	# middle of the pane, the arm and blade read as a T drawn on the glass)
	for s: float in [-1.0, 1.0]:
		var a := ws_a.lerp(ws_b, 0.22 if k.wreck else 0.165)
		var b := ws_a.lerp(ws_b, 0.6 if k.wreck else 0.27)
		VehicleFittings.wiper(k, m, Vector3(s * (0.5 if k.wreck else 0.7), a.y, a.x - 0.025), Vector3(s * (0.5 if k.wreck else 0.44), b.y, b.x - 0.025), Vector3.RIGHT, Vector3(0, ws_b.x - ws_a.x, ws_a.y - ws_b.y), 0.36)
	# the nose: headlight clusters in guards, tow shackles, a plate
	for s: float in [-1.0, 1.0]:
		VmIndep._light(k, m, Vector3(s * 0.92, 1.02, -2.8), 0.3, 0.13)
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.55, 0.72, -2.62), -1.0, Vector3(0.1, 0.14, 0.16), 0.05)
	VehicleMarkings.plate(k, m, Vector3(0, 0.98, -2.8), Vector2(0.44, 0.12), Vector3.FORWARD, 0.0, "", 0.02, Color(0.82, 0.8, 0.72), VehicleMarkings.PLATE_INK, false)
	for s: float in [-1.0, 1.0]:
		# mirrors on their arms by the windscreen
		VehicleFittings.mirror(k, m, Vector3(s * 1.46, 1.52, -2.2), Vector2(0.15, 0.24), -s * 0.3, [Vector3(s * 1.14, 1.48, -2.2)])
		# the side door: seams, an armoured window, the handle, a step below
		var sl: float = s * 0.49
		var face := (Basis.from_euler(Vector3(0, 0, sl)) * Basis(Vector3.UP, PI / 2))
		if k.wreck:
			VehicleGlazing.rectangle(k, m, Vector2(0.58, 0.26), Vector3(s * 1.15, 1.57, -0.52), face.get_euler(), false, null, 0.03)
		else:
			# A block of armoured glass several centimetres thick, seated on a
			# steel frame bolted over the opening (a thin pane flush with the
			# plate read as a painted-on window).
			var out := Vector3(s * cos(sl), absf(sin(sl)), 0)
			var at := Vector3(s * 1.15, 1.57, -0.52)
			k._box(m, Vector3(0.68, 0.36, 0.06), at, cam, col, face.get_euler())
			VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.58, 0.26), at + out * 0.04, face.get_euler(), false, glass, 0.03), "armor_glass", glass)
			for corner: Vector2 in [Vector2(-0.328, -0.166), Vector2(0.328, -0.166), Vector2(-0.328, 0.166), Vector2(0.328, 0.166)]:
				VehicleBody.fastener(k, m, at + face.x * corner.x + face.y * corner.y + out * 0.03, out, 0.01, cam, col)
		# the shut lines up the sill and on up the cabin's leaning side
		var lean := Basis.from_euler(Vector3(0, 0, sl)) * Vector3.UP * 0.3
		for dz: float in [-0.92, -0.04]:
			VehicleBody.seam(k, m, [Vector3(s * 1.255, 1.17, dz), Vector3(s * 1.255, 0.63, dz)], 0.01)
			VehicleBody.seam(k, m, [Vector3(s * 1.16, 1.5, dz) + lean, Vector3(s * 1.16, 1.5, dz) - lean], 0.01)
		VehicleDoors.lever(k, m, Vector3(s * 1.25, 1.06, -0.305), Vector3(s, 0, 0), Vector3.BACK, 0.125, 0.04)
		VehicleFrames.step(k, m, Vector3(s * 1.18, 0.6, -0.48), Vector2(0.18, 0.5), Vector3.ZERO, "gunmetal_w")
		# a small rear-quarter window, the stowage bin over the rear wheel
		VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.26, 0.18), Vector3(s * 1.15, 1.57, 0.55), face.get_euler(), false, glass, 0.03), "armor_glass", glass)
		VehicleEquipment.storage(k, m, Vector3(s * 1.33, 1.3, 1.85), Vector3(0.16, 0.3, 0.9), cam, col, Vector3.ZERO)
		k._box(m, Vector3(0.02, 0.04, 0.9), Vector3(s * 1.415, 1.38, 1.85), "gunmetal_w", null, Vector3.ZERO, false)
		# smoke dischargers on the deck corners, a whip antenna at each back corner
		VmIndep._smoke(k, m, Vector3(s * 0.88, 1.72, 1.15), 3, s * -0.6)
		VmIndep._antenna(k, m, Vector3(s * 0.95, 1.7, 2.4), 2.1)
		# rear: tail light clusters, the jerrycan rack on the left, a box on the right
		VmIndep._light(k, m, Vector3(s * 1.0, 1.25, 2.8), 0.22, 0.1, 1.0, false, true)
	VmIndep._jerrycan(k, m, Vector3(-0.55, 0.62, 2.98), Color(0.3, 0.33, 0.23), PI / 2)
	VmIndep._jerrycan(k, m, Vector3(-0.32, 0.62, 2.98), Color(0.3, 0.33, 0.23), PI / 2)
	k._box(m, Vector3(0.55, 0.06, 0.4), Vector3(-0.44, 0.6, 2.98), "gunmetal_w")
	# the box's catches face out the back, its lid hinged on the hull side
	VehicleEquipment.storage(k, m, Vector3(0.5, 0.86, 2.95), Vector3(0.6, 0.38, 0.3), cam, col, Vector3(0, PI, 0))
	# the towing jaw between the tow eyes
	VehicleMounts.hitch(k, m, Vector3(0, 0.66, 2.895), Vector3(0.16, 0.14, 0.25))
	# exhaust out of the right flank behind the rear wheel, under a heat shield
	# (the shield painted with the hull, as the army's heat-proof paint takes
	# it; bare, it read from above as a black slab on the flank. A wreck
	# keeps the bare one)
	k._box(m, Vector3(0.12, 0.2, 0.4), Vector3(1.3, 1.0, 2.5), "gunmetal_w" if k.wreck else cam, null if k.wreck else col)
	VehicleFittings.exhaust(k, m, Vector3(1.27, 0.9, 2.62), Vector3.RIGHT, 0.18, 0.06, false)
	# roof: the driver's and commander's hatches with periscopes, the
	# observer's hatch behind
	for s: float in [-1.0, 1.0]:
		# hinged at the front, by the periscopes, the handle at the back
		VehicleFittings.panel_hatch(k, m, Vector3(s * 0.48, 1.81, -1.3), Vector3(0.6, 0.06, 0.6), cam, col, -1.0)
		for i in 3:
			VehicleFittings.periscope(k, m, Vector3(s * 0.48 + (i - 1) * 0.18, 1.83, -1.7), Vector3(0.14, 0.08, 0.06), Vector3(-0.3, 0, 0))
	VehicleFittings.panel_hatch(k, m, Vector3(-0.45, 1.81, 0.55), Vector3(0.55, 0.05, 0.5), cam, col)
	# an air-recognition panel folded on the cabin roof behind the front
	# hatches, clear of the mast's or the weapon station's foot
	VehicleEquipment.recognition_panel(k, m, Vector3(0, 1.792, -0.6), Vector3.ZERO, true)
	# engine deck: two grilles with their slats, standing just proud of the
	# deck so the radiator core shows below them
	for s: float in [-1.0, 1.0]:
		VehicleFittings.grille(k, m, Vector3(s * 0.5, 1.73, 1.75), Vector2(0.8, 1.2), Vector3(-PI / 2, 0, 0), cam, col, 4)
	_tow_eyes(k, m, 2.84, 0.72)
	k._team_mark(m, team, Vector3(1.275, 0.9, 0.5), Vector3(0.03, 0.22, 0.6))
	k._team_mark(m, team, Vector3(-1.275, 0.9, 0.5), Vector3(0.03, 0.22, 0.6))
	if variant == 0:
		# the scout: the BAA sensor head (camera, thermal imager, rangefinder)
		# high on a telescopic mast behind the cabin; the head pans
		k._box(m, Vector3(0.36, 0.14, 0.36), Vector3(0.0, 1.86, 0.72), "gunmetal_w")
		VehicleMounts.mast_segment(k, m, Vector3(0, 2.1, 0.72), 0.55, 0.11, cam, col)
		VehicleMounts.mast_segment(k, m, Vector3(0, 2.62, 0.72), 0.55, 0.075, "gunmetal_w", null)
		VehicleMounts.mast_segment(k, m, Vector3(0, 3.1, 0.72), 0.5, 0.055, "gunmetal_w", null)
		for i in 3:
			k._cyl(m, 0.09 - i * 0.02, 0.09 - i * 0.02, 0.04, Vector3(0, 2.38 + i * 0.52, 0.72), Vector3.ZERO, "gunmetal_w", null, 10, false)
		k.turret = k._pivot(m, Vector3(0, 3.35, 0.72))
		VmIndep._sensor_head(k, k.turret, Vector3(0, 0.12, 0), cam, col, 1.0)
	else:
		# the commander's periscope mast, folded low at the cabin's back corner
		VehicleMounts.mast_segment(k, m, Vector3(0.72, 1.95, 0.75), 0.32, 0.06, "gunmetal_w", null)
		VmIndep._sensor_head(k, m, Vector3(0.72, 2.16, 0.75), cam, col, 0.7)
		VmIndep._rcws(k, m, Vector3(0, 1.79, 0.1), variant == 2, cam, col, 0.9)


## Tow eyes and a pintle under the back.
static func _tow_eyes(k: VehicleModels, p: Node3D, z: float, y: float) -> void:
	for s: float in [-1.0, 1.0]:
		VehicleFittings.tow_shackle(k, p, Vector3(s * 0.6, y, z), 1.0, Vector3(0.08, 0.12, 0.12), 0.045)
