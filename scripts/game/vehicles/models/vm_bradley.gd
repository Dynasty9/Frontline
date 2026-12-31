class_name VmBradley
extends RefCounted
## The M2A3 Bradley, the "ifv" key (VmCore's core roster).
## Conventions and shared parts as in VmCore, which picks the builder by key.


## M2A3 Bradley (0.9 scale): the tall slab-sided hull with its steep lower
## nose and long upper glacis (the driver front left, the engine's grilles
## and exhaust front right), the big bolted appliqué armour tiles over the
## sides and the heavy skirts below them, six road wheels a side with the
## sprocket forward, the big ramp at the back with its door; the two-man
## turret with the 25 mm Bushmaster and its coax, the TOW launcher box on the
## left, the IBAS sight and the commander's independent viewer, smoke
## dischargers, the stowage basket round the back.
## `paint`: another coat than the side's own (VmGulf's desert sand); `civ`: false
## for the older vehicles, before the commander had a viewer of his own.
static func build(k: VehicleModels, team: int, rng_seed := 0, paint := "", civ := true) -> void:
	var cam := paint if paint != "" else VmCore._cam(team)
	var m := k.root
	var roof := 1.8
	# running gear: front sprocket, six road wheels, rear idler
	var tx := 1.18
	var tw := 0.48
	var rw := []
	for i in 6:
		rw.append(-1.9 + i * 0.76)
	for s: float in [-1.0, 1.0]:
		var circles := []
		for z: Variant in rw:
			VmCore._road_wheel(k, m, Vector3(s * tx, 0.34, z), 0.27, tw * 0.86, cam)
			circles.append(Vector3(z, 0.34, 0.27))
		VmCore._sprocket(k, m, Vector3(s * tx, 0.64, -2.62), 0.27, tw * 0.8, cam)
		VmCore._idler(k, m, Vector3(s * tx, 0.56, 2.6), 0.25, tw * 0.8, cam)
		circles.append(Vector3(-2.62, 0.64, 0.27))
		circles.append(Vector3(2.6, 0.56, 0.25))
		for z: float in [-1.15, 0.4, 1.95]:
			VehicleWheels.roller(k, m, Vector3(s * tx, 0.84, z), 0.07, tw * 0.5)
			circles.append(Vector3(z, 0.84, 0.07))
		VmCore._belt(k, m, s * tx, tw, circles, 0.07)
	# the hull: the belly with the steep lower nose, the upper hull out over
	# the tracks with the long upper glacis
	k._add(m, VehicleModels.loft("core_m2_low", VmCore._oct(-0.9, 0.9, -2.55, 2.75, 0.06), VmCore._oct(-0.92, 0.92, -2.95, 2.95, 0.06), 0.4, 0.98), cam, null, Vector3.ZERO)
	var u0 := VmCore._oct(-1.42, 1.42, -2.97, 2.95, 0.05)
	var u1 := VmCore._oct(-1.42, 1.42, -2.95, 2.95, 0.05)
	var u2 := VmCore._oct(-1.38, 1.38, -1.78, 2.92, 0.05)
	k._add(m, VehicleModels.solid(VmCore._rings([u0, u1, u2], [0.96, 1.12, roof]), "core_m2_up"), cam, null, Vector3.ZERO)
	# the weld round the roof's edge, the glacis's top with it, down in the
	# joint
	VmCore._weld(k, m, VmCore._seated(u2, roof), cam)
	var ga := Vector2(-2.95, 1.12)
	var gb := Vector2(-1.78, roof)
	var gu := Vector3(0, gb.y - ga.y, gb.x - ga.x).normalized()
	# The glacis normal points up and forward, out of the plate.
	var gn := Vector3(0, gu.z, -gu.y)
	# the glacis: its armour plate with the bolt rows, the driver's hatch and
	# periscopes front left, the engine access and grilles front right
	VmCore._zy(k, m, 0.0, 2.7, ga.lerp(gb, 0.04), ga.lerp(gb, 0.7), 0.05, 0.0, cam)
	for f: float in [0.08, 0.66]:
		for i in 7:
			var c := ga.lerp(gb, f)
			VehicleBody.fastener(k, m, Vector3(-1.2 + i * 0.4, c.y + 0.06, c.x), gn, 0.022)
	VehicleFittings.panel_hatch(k, m, Vector3(-0.78, roof + 0.025, -1.45), Vector3(0.62, 0.05, 0.6), cam)
	for i in 4:
		VmCore._periscope(k, m, Vector3(-1.05 + i * 0.19, roof + 0.05, -1.72), (1.5 - i) * 0.22)
	var gr := ga.lerp(gb, 0.82)
	VehicleFittings.grille(k, m, Vector3(0.5, gr.y, gr.x) + gn * 0.03, Vector2(1.0, 0.5), Basis(Vector3.RIGHT, -gu, gn).get_euler(), cam, null, 5)
	# the exhaust on the right of the nose: its louvred outlet let into the
	# first armour tile, the louvres raked down and back to throw the gas
	# clear of the hull. (It was a steel box buried in the tile, only its
	# flat black face showing on it like a patch.) Lights in guards, tow hooks.
	VehicleFittings.grille(k, m, Vector3(1.54, 1.42, -2.3), Vector2(0.4, 0.28), Vector3(0, PI / 2, 0), "gunmetal_w", null, 4)
	# its soot streaked back along the first armour tile
	VmCore._soot(k, m, Vector3(1.51, 1.42, -2.1), Vector3.BACK, Vector3.UP, Vector3.RIGHT, 0.75, 0.24)
	for s: float in [-1.0, 1.0]:
		VmCore._lamp(k, m, Vector3(s * 1.15, 1.28, -2.9), 0.07)
		VmCore._shackle(k, m, Vector3(s * 0.62, 0.72, -2.78))
	# the sides: the appliqué armour tiles with their bolts, the skirts under
	# them, the grab rail
	for s: float in [-1.0, 1.0]:
		var sx: float = s * 1.47
		for i in 4:
			var z0 := -2.55 + i * 1.32
			# (now and then a replacement tile in its plain factory paint)
			var tile := Vector3(sx, 1.46, z0 + 0.64)
			var pm := VmNato._module_paint(k, m, tile, cam)
			VehicleMounts.applique(k, m, tile, Vector3(1.28, 0.6, 0.08), Vector3(0, s * PI / 2, 0), pm[0], pm[1], Vector2i(3, 2))
		for i in 5:
			var z0 := -2.55 + i * 1.06
			VehicleEquipment.skirt(k, m, Vector3(s * 1.46, 0.88, z0 + 0.52), Vector3(0.07, 0.5, 1.03), s, cam)
			if i == 2 and not k.wreck and team >= 0:
				# the same recognition chevron as the Abrams', flush on the skirt
				for end: float in [-1.0, 1.0]:
					VmCore._bar(k, m, Vector3(s * 1.499, 0.74, z0 + 0.52), Vector3(s * 1.499, 1.0, z0 + 0.52 + end * 0.21), 0.007, 0.045, "paint", Color(0.67, 0.64, 0.5), false)
			VmCore._bx(k, m, Vector3(0.02, 0.03, 0.9), Vector3(s * 1.5, 1.08, z0 + 0.52), "gunmetal_w", null, Vector3.ZERO, false)
		VehicleEquipment.skirt_bow(k, m, Vector3(s * 1.44, 0.95, -2.85), Vector3(0.07, 0.42, 0.5), s, cam, null, Vector3(-0.45, 0, 0))
		k._team_mark(m, team, Vector3(s * 1.515, 1.46, 1.42), Vector3(0.02, 0.24, 0.7))
	# the roof: the troop compartment's long cargo hatch hinged at its back
	# edge, vision blocks
	VehicleFittings.panel_hatch(k, m, Vector3(0, roof + 0.03, 2.05), Vector3(1.3, 0.06, 1.2), cam)
	# an air-recognition panel, folded, tied down on the cargo hatch
	VehicleEquipment.recognition_panel(k, m, Vector3(0, roof + 0.06, 2.1), Vector3.ZERO, true)
	for s: float in [-1.0, 1.0]:
		for z: float in [0.9, 1.5]:
			VmCore._periscope(k, m, Vector3(s * 1.22, roof + 0.05, z), s * -PI / 2)
	# the rear: the big ramp with its door, hinges, stowage boxes either side,
	# tail lights, a water can and kit
	VehicleDoors.leaf(k, m, Vector3(2.0, 1.2, 0.08), Vector3(0, 1.18, 2.96), cam, null, Vector3.ZERO, 2)
	VehicleDoors.leaf(k, m, Vector3(0.62, 0.95, 0.04), Vector3(-0.42, 1.3, 3.01), cam, null, Vector3.ZERO, 2)
	if not k.burnt:
		VmCore._bx(k, m, Vector3(0.18, 0.12, 0.02), Vector3(-0.42, 1.62, 3.035), "glass" if k.wreck else "armor_glass", null, Vector3.ZERO, false)
	VehicleDoors.pull(k, m, Vector3(-0.18, 1.28, 3.03), Vector3.BACK, Vector3.UP, 0.16, 0.012, "gunmetal_w")
	for x: float in [-0.7, 0.7]:
		k._cyl(m, 0.06, 0.06, 0.3, Vector3(x, 0.62, 2.96), VmCore.Z90, "gunmetal_w", null, 8)
	for s: float in [-1.0, 1.0]:
		# (turned about Y so the lid's latches face out the back)
		VehicleEquipment.storage(k, m, Vector3(s * 1.2, 1.315, 3.02), Vector3(0.4, 0.89, 0.3), cam, null, Vector3(0, PI, 0))
		VmCore._taillight(k, m, Vector3(s * 1.2, 0.82, 3.0))
		VmCore._antenna(k, m, Vector3(s * 1.15, roof, 2.7), 2.0 if s < 0.0 else 1.5)
	VmCore._jerry(k, m, Vector3(0.45, 1.25, 3.1), VmCore.OD, PI / 2)
	# --- the turret
	var t := k._pivot(m, Vector3(0.12, roof, -0.55))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.03, 0.1), 0.92, 0.95, 0.06, "gunmetal_w", null, 20)
	var tr_v := 0.84
	var tb := [-0.5, -1.1, 0.5, -1.1, 1.0, -0.62, 1.02, 0.95, 0.82, 1.22, -0.82, 1.22, -1.02, 0.95, -1.0, -0.62]
	var tt := [-0.38, -0.8, 0.38, -0.8, 0.86, -0.42, 0.9, 0.9, 0.72, 1.12, -0.72, 1.12, -0.9, 0.9, -0.86, -0.42]
	k._add(t, VehicleModels.loft("core_m2_tur", tb, tt, 0.04, tr_v), cam, null, Vector3.ZERO)
	VmCore._weld(k, t, VmCore._seated(tt, tr_v), cam)
	# its bumper code: the battalion and the company and vehicle, as US Army
	# vehicles carry them across the front and back
	var code := VehicleMarkings.bumper_code(rng_seed, VehicleMarkings.US_INFANTRY + VehicleMarkings.US_CAVALRY)
	if team >= 0:
		# the vehicle half repeated big on the turret's right side, and on the
		# TOW launcher's flank (it covers the turret's left), between its bands
		VehicleMarkings.side_number(k, t, code[1], 0.2, Vector3(1.02, 0.04, 0.95), Vector3(1.0, 0.04, -0.62), Vector3(0.86, 0.84, -0.42), Vector3(0.9, 0.84, 0.9), Vector2(0.48, 0.5), VehicleMarkings.STENCIL_SAND, "tactical", false)
		VmCore._stencil(k, t, code[1], 0.22, Vector3(-1.54, 0.42, -0.06), Vector3.BACK, Vector3.LEFT)
	# the spaced armour on the turret's front faces
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 0.52, 0.1, -1.16)
		var b := Vector3(s * 1.05, 0.1, -0.66)
		VmCore._on_face(k, t, (a + b) * 0.5 + Vector3(0, 0.26, 0), b - a, Vector3.UP, Vector3(s * 0.65, 0, -0.76), Vector3(a.distance_to(b) + 0.04, 0.48, 0.06), cam)
		for f: float in [0.2, 0.8]:
			VehicleBody.fastener(k, t, a.lerp(b, f) + Vector3(0, 0.42, 0) + Vector3(s * 0.65, 0, -0.76) * 0.063, Vector3(s * 0.65, 0, -0.76), 0.025)
	# the 25 mm in its mantlet, the coax to its right
	var gy := 0.4
	VehicleMounts.mantlet(k, t, Vector3(0.44, 0.4, 0.4), Vector3(-0.05, gy, -1.1), cam)
	# (the M242 carries no muzzle brake: its barrel ends plain)
	VehicleWeapons.autocannon(k, t, Vector3(-0.05, gy, -1.23), Vector3(-0.05, gy, -3.54), Vector2(0.11, 0.3), Vector2(0.045, 0.04), Vector2(0.041, 0.001))
	k.mg_tip = k._tip(t, Vector3(-0.05, gy, -3.56))
	VehicleWeapons.coax(k, t, Vector3(0.28, gy - 0.05, -1.25), 0.32, 0.022)
	# the TOW launcher box on its arm on the left
	VmCore._bx(k, t, Vector3(0.18, 0.24, 0.34), Vector3(-1.02, 0.36, 0.0), "gunmetal_w")
	VehicleWeapons.missile_box(k, t, Vector3(-1.32, 0.42, -0.1), Vector3(0.44, 0.5, 1.38), 2, 1, 0.1, cam, null, Vector3.ZERO, false, Vector3.RIGHT)
	# the IBAS sight head front left under its raised armoured door, the CIV
	# on its column on the right, the hatches
	VehicleMounts.sight(k, t, Vector3(-0.45, tr_v + 0.18, -0.42), Vector3(0.5, 0.36, 0.5), [Rect2(Vector2.ZERO, Vector2(0.34, 0.16))], cam)
	VehicleDoors.leaf(k, t, Vector3(0.44, 0.06, 0.2), Vector3(-0.45, tr_v + 0.38, -0.59), cam, null, Vector3(0.6, 0, 0), 1)
	if civ:
		VehicleMounts.sight(k, t, Vector3(0.55, tr_v + 0.36, 0.55), Vector3(0.34, 0.28, 0.34), [Rect2(Vector2(0, 0.02), Vector2(0.22, 0.12))], cam, null, Vector3(0.14, 0.16, 0.36))
	VmCore._hatch(k, t, Vector3(0.42, tr_v, 0.0), 0.3, cam)
	VmCore._hatch(k, t, Vector3(-0.4, tr_v, 0.42), 0.28, cam)
	for s: float in [-1.0, 1.0]:
		VmCore._smoke(k, t, Vector3(s * 0.92, 0.66, -0.64), -s * 0.85, 2, 2, 0.5, 0.045)
		VmCore._eye(k, t, Vector3(s * 0.7, tr_v, 0.85))
	# the stowage basket round the back, bags and a bedroll in it
	VehicleMounts.basket(k, t, Vector3(0, 0.3, 1.42), Vector3(1.8, 0.4, 0.44))
	k._bag(t, Vector3(0.6, 0.34, 0.36), Vector3(-0.45, 0.5, 1.42), "canvas", VmCore.BAG)
	VehicleCloth.roll(k, t, Vector3(0.38, 0.47, 1.42), 0.15, 0.7, VmCore.Z90, VmCore.TAN_BAG_WRECK if k.wreck else VmCore.TAN_BAG)
	VmCore._antenna(k, t, Vector3(0.75, tr_v, 1.0), 1.6)
	if team >= 0:
		# the bumper code on the band across the nose and low on the ramp
		VehicleMarkings.bumper(k, m, code, 0.08, 0.55, 1.04, -2.96, Vector3(0, 0.124, -0.992), 0.7)
		VehicleMarkings.bumper(k, m, code, 0.075, 0.3, 0.72, 3.0, Vector3.BACK, 0.36)
