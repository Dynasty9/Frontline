class_name VmKuma
extends RefCounted
## Kuma: Leopard 2 with the Revolution urban upgrade: one of VmIndep's models (VmIndep.build picks it by key).
## Conventions and shared parts as in VmIndep.


## Leopard 2 "Revolution": the long low hull with its shallow upper glacis,
## seven road wheels a side under armoured skirts, the rear engine deck; the
## boxy wedge-free 2A4 turret made boxier still by flat bolt-on armour on its
## cheeks and sides, the EMES sight doghouse and the PERI periscope on the
## roof, a remote .50 over the loader, slat cages round the turret bustle and
## the hull's back, and the long 120 mm with its thermal sleeve.
static func build(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var pc := VmIndep._paint(team)
	var cam: String = pc[0]
	var col: Variant = pc[1]
	var m := k.root
	# running gear: front idler, seven road wheels, rear sprocket, four rollers
	var rw := []
	for i in 7:
		rw.append(-2.58 + i * 0.86)
	for s: float in [-1.0, 1.0]:
		VmIndep._running_gear(k, s, 1.38, 0.62, rw, 0.35, Vector3(3.3, 0.72, 0.32), Vector3(-3.3, 0.68, 0.3), [-1.92, -0.64, 0.64, 1.92], 0.91, 0.1, cam, col)
	# hull: the belly between the tracks (the lower glacis its front), the
	# upper hull out over the tracks with the long shallow upper glacis
	k._add(m, VmIndep._block("indep_kuma_low", VmIndep._oct(-1.02, 1.02, -3.25, 3.5, 0.1), VmIndep._oct(-1.06, 1.06, -3.86, 3.84, 0.1), 0.48, 1.12, 0.04), cam, col, Vector3.ZERO)
	k._add(m, VmIndep._armour([VmIndep._ring(VmIndep._oct(-1.76, 1.76, -3.86, 3.86, 0.05), 1.12), VmIndep._ring(VmIndep._oct(-1.76, 1.76, -3.72, 3.86, 0.05), 1.24), VmIndep._ring(VmIndep._oct(-1.74, 1.74, -2.5, 3.82, 0.05), 1.68)], "indep_kuma_up", 0.05), cam, col, Vector3.ZERO)
	var ga := Vector2(-3.72, 1.24)
	var gb := Vector2(-2.5, 1.68)
	# a bolted add-on plate over the glacis, the driver's hatch front-right: a
	# thick flame-cut slab (its wide chamfer catches the light on the glacis
	# from above) held by a row of heavy bolts along its top and bottom edges
	var gd := (gb - ga).normalized()
	var gm := ga.lerp(gb, 0.46) + Vector2(-gd.y, gd.x) * 0.03
	VehicleMounts.applique(k, m, Vector3(-0.35, gm.y, gm.x), Vector3(2.2, (gb - ga).length() * 0.68, 0.06), Vector3(atan2(gd.x, gd.y) + PI, 0, 0), cam, col, Vector2i(6, 2))
	VehicleFittings.panel_hatch(k, m, Vector3(0.82, 1.7, -2.15), Vector3(0.7, 0.06, 0.62), cam, col)
	for i in 3:
		VehicleFittings.periscope(k, m, Vector3(0.64 + i * 0.18, 1.69, -2.5), Vector3(0.16, 0.08, 0.06), Vector3(-0.5, 0, 0))
	for s: float in [-1.0, 1.0]:
		# headlight clusters with guards on the front corners, tow eyes
		VmIndep._light(k, m, Vector3(s * 1.45, 1.36, -3.6), 0.3, 0.13)
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.72, 1.02, -3.88), -1.0, Vector3(0.14, 0.18, 0.2), 0.055)
		# skirts: three heavy armour modules forward, three light panels aft,
		# the bow panel raked
		for i in 6:
			var heavy := i < 3
			var sz := -2.62 + i * 1.08
			VehicleEquipment.skirt(k, m, Vector3(s * (1.83 if heavy else 1.8), 0.88, sz), Vector3(0.14 if heavy else 0.06, 0.52, 1.06), s, cam, col)
			if heavy:
				k._box(m, Vector3(0.02, 0.03, 0.9), Vector3(s * 1.905, 1.06, sz), "gunmetal_w", null, Vector3.ZERO, false)
		VehicleEquipment.skirt_bow(k, m, Vector3(s * 1.83, 0.96, -3.48), Vector3(0.14, 0.4, 0.56), s, cam, col, Vector3(-0.5, 0, 0))
		# the hull's sides: a stowage box and the tool rack above the skirts
		VehicleEquipment.storage(k, m, Vector3(s * 1.8, 1.4, 2.6), Vector3(0.12, 0.3, 1.2), cam, col, Vector3.ZERO)
		k._cyl(m, 0.03, 0.03, 2.4, Vector3(s * 1.79, 1.5, 0.1), VmIndep.X90, "gunmetal_w", null, 6, false)
		# engine deck grilles either side of the centre access panel
		VehicleFittings.grille(k, m, Vector3(s * 0.85, 1.71, 2.65), Vector2(1.2, 1.5), Vector3(-PI / 2, 0, 0), cam, col, 5)
		# a tow cable along each edge of the engine deck, outboard of the grilles
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.57, 1.702, 1.35), Vector3(s * 1.57, 1.702, 3.55)], 0.022, 0.0, -1, Vector3.UP)
		# rear: tail lights, tow eyes
		VmIndep._light(k, m, Vector3(s * 1.4, 1.4, 3.88), 0.22, 0.1, 1.0, false, true)
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.8, 1.0, 3.88), 1.0, Vector3(0.14, 0.18, 0.2), 0.055)
	k._box(m, Vector3(0.5, 0.05, 1.5), Vector3(0, 1.69, 2.65), cam, col)
	# the exhaust louvres across the top of the rear plate, the slat cage
	# standing off the back on its struts: painted bars a hand's width apart
	# (closer than an RPG's warhead is wide, so its nose is caught between
	# them), not a fence of black railings
	VehicleFittings.grille(k, m, Vector3(0, 1.5, 3.91), Vector2(2.8, 0.26), Vector3.ZERO, cam, col, 3)
	VmIndep._slats(k, m, Vector3(0, 1.22, 4.18), 3.3, 0.8, true, 0.13, cam, col)
	for sx: float in [-1.2, 0.0, 1.2]:
		k._box(m, Vector3(0.05, 0.05, 0.32), Vector3(sx, 1.0, 4.02), "gunmetal_w", null, Vector3.ZERO, false)
	k._team_mark(m, team, Vector3(1.81, 1.4, 1.2), Vector3(0.03, 0.22, 0.7))
	k._team_mark(m, team, Vector3(-1.81, 1.4, 1.2), Vector3(0.03, 0.22, 0.7))
	# the turret, its front cheeks just behind the glacis
	var t := k._pivot(m, Vector3(0, 1.68, 0.15))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.02, 0.0), 1.2, 1.22, 0.08, "gunmetal_w", null, 22)
	var tb := [-1.25, -1.98, 1.25, -1.98, 1.66, -1.5, 1.66, 1.1, 1.42, 2.05, -1.42, 2.05, -1.66, 1.1, -1.66, -1.5]
	var tt := [-1.2, -1.92, 1.2, -1.92, 1.6, -1.45, 1.6, 1.06, 1.36, 1.98, -1.36, 1.98, -1.6, 1.06, -1.6, -1.45]
	k._add(t, VmIndep._armour([VmIndep._ring(tb, 0.0), VmIndep._ring(tt, 0.86)], "indep_kuma_tur", 0.07), cam, col, Vector3.ZERO)
	# the tactical number on the side armour, ahead of the panel's middle strap
	# (42 cm figures, on the front module, clear of its corner bolts)
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, VmIndep.TAC), 0.42, Vector3(1.79, 0.05, 0.975), Vector3(1.79, 0.05, -1.975), Vector3(1.79, 0.81, -1.975), Vector3(1.79, 0.81, 0.975), Vector2(0.834, 0.49), VehicleMarkings.STENCIL_AAF)
	# bolt-on armour: the Revolution's passive modules, flame-cut slabs hung
	# side by side with a finger's gap between them, each held by heavy bolts
	# at its corners and carrying a lifting lug on its top edge for the crane
	# that changes it: two on each cheek either side of the mantlet, three
	# along each side
	# (about one in eight a replacement bolted on after a hit, still in its
	# plain factory paint, drawn from the kit seed so neighbours differ)
	for s: float in [-1.0, 1.0]:
		for cx: float in [0.72, 1.44]:
			var at := Vector3(s * cx, 0.43, -2.1)
			var pm := _module_paint(k, t, at, cam, col)
			VehicleMounts.applique(k, t, at, Vector3(0.7, 0.82, 0.26), Vector3(0, PI, 0), pm[0], pm[1], Vector2i(2, 2), 1)
		for cz: float in [-1.485, -0.5, 0.485]:
			var at := Vector3(s * 1.72, 0.43, cz)
			var pm := _module_paint(k, t, at, cam, col)
			VehicleMounts.applique(k, t, at, Vector3(0.965, 0.76, 0.14), Vector3(0, s * PI / 2, 0), pm[0], pm[1], Vector2i(2, 2), 1)
		k._team_mark(t, team, Vector3(s * 1.8, 0.34, 0.25), Vector3(0.03, 0.22, 0.7))
		# smoke dischargers: a group of four on each side, aft, on the roof's
		# edge and inboard of the side modules' faces
		VmIndep._smoke(k, t, Vector3(s * 1.55, 0.92, 1.12), 4, s * -1.05, 0.5, 0.05)
		VmIndep._antenna(k, t, Vector3(s * 1.1, 0.86, 1.75), 2.2)
	# the gun: mantlet, thermal sleeve, fume extractor, muzzle reference sensor
	var gc := Color(0.31, 0.34, 0.25)
	# (the gun's canvas boot strapped round the mantlet's face, tied round
	# the sleeve where it leaves it)
	VehicleMounts.mantlet(k, t, Vector3(0.62, 0.54, 0.36), Vector3(0, 0.42, -2.06), cam, col, Vector3.ZERO, Vector2(0.105, 0.22))
	VehicleFittings.barrel(k, t, Vector3(0, 0.42, -2.42), Vector3(0, 0.42, -5.98), 0.105, "paint", gc)
	VehicleFittings.evacuator(k, t, Vector3(0, 0.42, -3.87), 0.165, 0.7, "paint", gc)
	VehicleWeapons.muzzle_sensor(k, t, Vector3(0, 0.55, -5.78), Vector3(0.06, 0.07, 0.1), Vector3(0, 0.42, -5.78), 0.105)
	k.gun_tip = k._tip(t, Vector3(0, 0.42, -6.0))
	# the coaxial MG left of the gun
	VehicleWeapons.coax(k, t, Vector3(-0.345, 0.3, -2.3), 0.3)
	var coax := k._tip(t, Vector3(-0.345, 0.3, -2.46))
	# roof: the EMES gunner's sight doghouse front-right, the PERI periscope
	# behind it, the commander's and loader's hatches, the wind sensor
	VehicleMounts.sight(k, t, Vector3(0.92, 1.04, -1.42), Vector3(0.6, 0.4, 0.78), [Rect2(Vector2(0, 0.02), Vector2(0.42, 0.18))], cam, col)
	k._box(t, Vector3(0.64, 0.04, 0.82), Vector3(0.92, 1.25, -1.42), cam, col)
	# (the PERI's head is an armoured drum painted with the turret, its cap
	# a shade darker; bare, it read from above as a black can on the roof)
	k._box(t, Vector3(0.34, 0.1, 0.34), Vector3(0.48, 0.91, -0.55), cam, col)
	k._cyl(t, 0.17, 0.17, 0.3, Vector3(0.48, 1.11, -0.55), Vector3.ZERO, cam, col, 14)
	k._cyl(t, 0.19, 0.19, 0.04, Vector3(0.48, 1.28, -0.55), Vector3.ZERO, "paint", Color(0.24, 0.27, 0.19), 14)
	k._box(t, Vector3(0.2, 0.12, 0.02), Vector3(0.48, 1.14, -0.72), "glass" if k.wreck else "armor_glass", (null as Variant) if k.wreck else VehicleMounts.OPTIC, Vector3.ZERO, false)
	VehicleMounts.cupola(k, t, Vector3(0.62, 0.92, 0.25), 0.36, 0.38, 0.12, 5, -0.9, 0.45, cam, col, Vector3(0.12, 0.08, 0.05))
	VehicleFittings.panel_hatch(k, t, Vector3(-0.62, 0.89, -0.35), Vector3(0.62, 0.06, 0.62), cam, col)
	VehicleMounts.mast_segment(k, t, Vector3(0.0, 1.08, 1.55), 0.45, 0.03)
	# the roof is welded from plates: the seam across behind the sight and
	# the two along its sides, and a lifting eye at each corner for the crane
	# that pulls the turret
	var weld := Color(0.2, 0.22, 0.17)
	VehicleBody.bead(k, t, [Vector3(-1.5, 0.862, -0.95), Vector3(1.5, 0.862, -0.95)], 0.01, "paint", weld, 4, false)
	for s: float in [-1.0, 1.0]:
		VehicleBody.bead(k, t, [Vector3(s * 1.22, 0.862, -1.85), Vector3(s * 1.22, 0.862, 1.88)], 0.01, "paint", weld, 4, false)
		VehicleFittings.lifting_eye(k, t, Vector3(s * 1.38, 0.86, -1.4), 0.0, 0.05)
		VehicleFittings.lifting_eye(k, t, Vector3(s * 1.36, 0.86, 1.5), 0.0, 0.05)
	k._box(t, Vector3(0.1, 0.06, 0.1), Vector3(0.0, 1.32, 1.55), "gunmetal_w", null, Vector3.ZERO, false)
	# (no air-recognition panel: on the turret roof, even folded and dulled,
	# it was the loudest patch on the tank from the battle camera, and the
	# hull has no deck it lies flat on: the bustle's basket and cage sweep
	# the engine deck, the cheek modules overhang the front deck)
	# the crew's kit on the bare plate: aft of the remote station on the
	# left, and ahead of the loader's hatch beside the sight, clear of the
	# roof's seams
	VmCore.roof_kit(k, t, Vector3(-0.75, 0.862, 1.4), PI / 2, Vector2(0.5, 0.7), 0, Color(0.33, 0.35, 0.24))
	VmCore.roof_kit(k, t, Vector3(-0.7, 0.862, -1.35), PI / 2, Vector2(0.5, 0.8), 1, Color(0.33, 0.35, 0.24))
	# the bustle's stowage basket, the slat cage round it on its struts
	VehicleMounts.basket(k, t, Vector3(0, 0.24, 2.3), Vector3(2.6, 0.44, 0.5))
	VehicleCloth.roll(k, t, Vector3(-0.4, 0.44, 2.3), 0.17, 1.6, VmIndep.Z90, Color(0.33, 0.35, 0.24))
	k._bag(t, Vector3(0.6, 0.32, 0.38), Vector3(0.85, 0.44, 2.3), "canvas", Color(0.38, 0.37, 0.27))
	VmIndep._slats(k, t, Vector3(0, 0.46, 2.8), 3.3, 0.78, true, 0.13, cam, col)
	for s: float in [-1.0, 1.0]:
		VmIndep._slats(k, t, Vector3(s * 1.86, 0.46, 1.9), 1.8, 0.78, false, 0.13, cam, col)
		k._box(t, Vector3(0.22, 0.05, 0.05), Vector3(s * 1.74, 0.64, 1.1), "gunmetal_w", null, Vector3.ZERO, false)
		k._box(t, Vector3(0.05, 0.05, 0.3), Vector3(s * 1.4, 0.64, 2.65), "gunmetal_w", null, Vector3.ZERO, false)
	# a remote .50 over the loader's hatch
	VmIndep._rcws(k, t, Vector3(-0.72, 0.86, 0.45), false, cam, col, 0.85)
	k.turret = t
	k.mg_tip = coax


## A bolt-on armour module's paint, [material, colour]: the vehicle's own,
## or for about one module in eight a replacement from depot stock in its
## plain factory paint, not yet camouflaged (from the kit seed at the
## module's place; scenery and wrecks keep the builders' one look).
static func _module_paint(k: VehicleModels, p: Node3D, at: Vector3, cam: String, col: Variant) -> Array:
	var rng := VehicleCargo.kit(k, p, at, 13)
	if rng == null or rng.randf() >= 0.125:
		return [cam, col]
	return ["paint", VehicleCargo.kit_colour(rng, MODULE_SPARE[rng.randi_range(0, MODULE_SPARE.size() - 1)], VehicleCargo.KIT_PAINT, 1.0)]


## Replacement modules' factory paints: a German olive, a darker green and a
## sand.
const MODULE_SPARE: Array[Color] = [Color(0.28, 0.31, 0.21), Color(0.22, 0.25, 0.18), Color(0.5, 0.45, 0.33)]
