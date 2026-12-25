class_name VmGulf
extends RefCounted
## Procedural models: the armies of the 1991 Gulf War, for the Battles
## campaign (EastingMission). The US Army's M1A1 and M3A2 are the core
## roster's Abrams and Bradley (VmAbrams, VmBradley) in the desert's sand
## paint and without the sights they were given later. The Republican Guard's
## are its T-72M1 (the plain hull of VmRussia's T-72, before reactive armour),
## its BMP-1 and the towed ZU-23-2, all in one flat coat of pale sand.
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; cache keys unique, "gulf_" prefixed.

## Every model key this file builds.
const KEYS: Array[String] = ["m1a1", "m3a2", "t72m1", "bmp1", "zu23_gun"]

const US_SAND := "abrams_sand"
const CAM := "camo_gulf"
const TARP := Color(0.42, 0.38, 0.27)
const X90 := Vector3(PI / 2, 0, 0)  # a cylinder lying along Z (barrels)
const Z90 := Vector3(0, 0, PI / 2)  # a cylinder lying along X (axles)


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"m1a1":
			VmAbrams.build(k, team, rng_seed, US_SAND, false)
		"m3a2":
			VmBradley.build(k, team, rng_seed, US_SAND, false)
		"t72m1":
			_t72m1(k, team, rng_seed)
		"bmp1":
			_bmp1(k, team, rng_seed)
		"zu23_gun":
			_zu23(k)
		_:
			return false
	return true


# --- T-72M1 -----------------------------------------------------------------------------

## T-72M1 (the export T-72A, "Lion of Babylon" to its crews): the plain cast
## dome with its thickened front, no reactive armour, the big infra-red
## searchlight beside the gun, the gunner's day sight and the night sight's
## housing ahead of his hatch, the commander's cupola with the 12.7 mm, a bank
## of smoke dischargers on the left cheek, the stowage boxes round the back.
static func _t72m1(k: VehicleModels, team: int, rng_seed: int) -> void:
	var t := k._pivot(k.root, VmRussia._t72_hull(k, team, false, CAM))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.08, 1.12, 0.1, CAM, null, 22)
	var dome := [[1.26, 1.48, 1.18, 0.04], [1.33, 1.6, 1.26, 0.2], [1.31, 1.58, 1.26, 0.4], [1.2, 1.42, 1.18, 0.59], [1.0, 1.14, 1.04, 0.73], [0.72, 0.8, 0.84, 0.8]]
	var rings: Array = []
	for r: Array in dome:
		rings.append(VmCore._round_ring(r[0], r[1], r[2], r[3], 28, 2.4))
	k._add(t, VehicleModels.solid(rings, "gulf_t72_dome", true, 0.0), "cast_" + CAM, null, Vector3.ZERO)
	VmRussia._main_gun(k, t, 0.38, -1.5, 5.05, Vector3(0.6, 0.44, 0.26), CAM)
	# the searchlight on its bracket right of the gun, turned with it
	k._cyl(t, 0.2, 0.2, 0.24, Vector3(0.66, 0.62, -1.5), X90, CAM, null, 20)
	k._cyl(t, 0.17, 0.17, 0.02, Vector3(0.66, 0.62, -1.63), X90, "gunmetal_w" if k.wreck else "armor_glass", null, 20, false)
	VmCore._bx(k, t, Vector3(0.12, 0.2, 0.16), Vector3(0.66, 0.42, -1.38), CAM)
	# the gunner's sights: the day sight's low hood, the night sight's box
	VehicleMounts.sight(k, t, Vector3(-0.42, 0.86, -0.62), Vector3(0.3, 0.2, 0.34), [Rect2(Vector2(0, 0.02), Vector2(0.18, 0.08))], CAM)
	VehicleMounts.sight(k, t, Vector3(-0.72, 0.8, -0.5), Vector3(0.22, 0.22, 0.26), [Rect2(Vector2(0, 0.02), Vector2(0.13, 0.12))], CAM)
	k.periscope = Vector3(-0.42, 0.98, -0.84)
	VmCsat._hatch(k, t, Vector3(-0.5, 0.74, 0.12), 0.27, CAM)
	VmCsat._cupola_mg(k, t, Vector3(0.52, 0.74, 0.08), CAM)
	VmCsat._smoke(k, t, Vector3(-1.16, 0.52, -0.66), -1.0, 4, 0.55)
	VmCsat._smoke(k, t, Vector3(1.16, 0.52, -0.66), 1.0, 3, 0.55)
	VmCsat._antenna(k, t, Vector3(-0.5, 0.78, 0.9), 2.1)
	# the boxes on the turret's back and flanks, the snorkel, the crew's rolls
	VehicleEquipment.storage(k, t, Vector3(0, 0.38, 1.34), Vector3(1.3, 0.4, 0.3), CAM)
	VehicleEquipment.storage(k, t, Vector3(1.28, 0.36, 0.55), Vector3(0.22, 0.34, 0.8), CAM)
	k._cyl(t, 0.11, 0.11, 1.1, Vector3(0, 0.66, 1.32), Z90, CAM, null, 12)
	VehicleCloth.roll(k, t, Vector3(0, 0.66, 1.08), 0.13, 1.2, Vector3(0, 0, PI / 2), TARP)
	if team >= 0 and not k.wreck:
		VehicleMarkings.side_number(k, t, VmRussia._number(rng_seed), 0.26, Vector3(-1.3, 0.2, 0.75), Vector3(-1.33, 0.2, -0.3), Vector3(-1.22, 0.55, -0.3), Vector3(-1.2, 0.55, 0.75), Vector2(0.5, 0.45), VehicleMarkings.STENCIL_WHITE, "tactical", false)


# --- BMP-1 -------------------------------------------------------------------------------

## BMP-1: the low hull with its long nose, sharp as a boat's, the ribbed
## engine cover across the glacis, the driver front left with the commander
## behind him, six road wheels under a narrow fender, firing ports down the
## sides, the two fuel-filled doors bulging from the back; amidships the small
## cone of a one-man turret with the stubby 73 mm gun and a wire-guided
## missile on the rail over it.
static func _bmp1(k: VehicleModels, team: int, rng_seed: int) -> void:
	var m := k.root
	var roof := 1.46
	var hull := [
		VmCsat._sec(-3.28, 1.0, 0.92, 1.06, 0.96, 1.36, 1.0, 1.3, 1.03),
		VmCsat._sec(-2.7, 1.04, 0.42, 1.1, 0.84, 1.42, 1.02, 1.36, 1.14),
		VmCsat._sec(-0.95, 1.04, 0.42, 1.1, 0.84, 1.44, 1.02, 1.24, roof),
		VmCsat._sec(3.0, 1.04, 0.42, 1.1, 0.84, 1.44, 1.02, 1.2, roof),
		VmCsat._sec(3.12, 1.02, 0.6, 1.08, 0.84, 1.42, 1.02, 1.16, roof - 0.05)]
	k._add(m, VmCsat._hull(hull, "gulf_bmp1_hull", 0.035), CAM, null, Vector3.ZERO)
	VmCsat._running_gear(k, m, 1.24, 0.32, Vector3(-2.72, 0.62, 0.27), Vector3(2.62, 0.52, 0.24),
		[-1.9, -1.12, -0.34, 0.44, 1.22, 1.98], 0.3, true, [-1.5, 0.1, 1.6])
	# the glacis: the engine cover's ribs right across it, the trim vane at the
	# nose, headlamps in their guards, tow hooks
	var gu := Vector3(0, roof - 1.14, 2.7 - 0.95).normalized()
	var gn := Vector3(0, gu.z, -gu.y)
	var g0 := Vector3(0, 1.14, -2.7)
	for i in 6:
		VmCsat._onface(k, m, g0 + gu * (0.22 + i * 0.2) + Vector3(0.22, 0, 0), gn, gu, Vector3(1.7, 0.05, 0.05), CAM)
	VehicleMounts.trim_vane(k, m, g0 - gu * 0.5 + gn * 0.05, g0 + gu * 0.02 + gn * 0.05, 1.9, 0.04, gn, CAM)
	for s: float in [-1.0, 1.0]:
		VmCsat._headlight(k, m, Vector3(s * 1.14, 1.2, -2.6))
		VmCsat._tow(k, m, Vector3(s * 0.68, 0.72, -3.0), -1.0)
		VehicleBody.track_guard(k, m, Vector3(s * 1.42, 1.0, 0.0), Vector3(0.14, 0.04, 6.1), s, CAM)
		for i in 4:
			var z := 0.55 + i * 0.62
			k._cyl(m, 0.045, 0.065, 0.05, Vector3(s * 1.35, 1.25, z), Vector3(0, 0, s * PI / 2), "gunmetal_w", null, 10, false)
			VmCsat._periscope(k, m, Vector3(s * 1.08, roof + 0.01, z), s * PI / 2)
		k._team_mark(m, team, Vector3(s * 1.4, 1.22, -0.5), Vector3(0.02, 0.18, 0.5))
		# the troops' long roof hatches, the rear doors that are fuel tanks
		for z: float in [1.15, 2.2]:
			VehicleFittings.panel_hatch(k, m, Vector3(s * 0.55, roof + 0.025, z), Vector3(0.8, 0.05, 0.9), CAM, null, s)
		k._add(m, VehicleMounts._bevel(Vector3(0.7, 0.78, 0.2), 0.05), CAM, null, Vector3(s * 0.42, 1.0, 3.16))
		VmCsat._taillight(k, m, Vector3(s * 1.2, 1.25, 3.12))
		VmCsat._tow(k, m, Vector3(s * 0.8, 0.6, 3.14), 1.0)
		if team >= 0 and not k.wreck:
			VehicleMarkings.side_number(k, m, VmRussia._number(rng_seed), 0.22, Vector3(s * 1.4, 1.06, 0.4), Vector3(s * 1.4, 1.06, -0.4), Vector3(s * 1.3, 1.4, -0.4), Vector3(s * 1.3, 1.4, 0.4), Vector2(0.5, 0.45), VehicleMarkings.STENCIL_WHITE, "tactical", false)
	# the driver and, behind him, the commander with his searchlight
	VmCsat._hatch(k, m, Vector3(-0.62, roof - 0.02, -0.85), 0.26, CAM)
	VmCsat._hatch(k, m, Vector3(-0.62, roof, -0.12), 0.28, CAM)
	k._cyl(m, 0.1, 0.1, 0.16, Vector3(-0.62, roof + 0.2, -0.42), X90, CAM, null, 16)
	for i in 3:
		VmCsat._periscope(k, m, Vector3(-0.84 + i * 0.22, roof + 0.0, -1.14), (i - 1) * 0.3)
	# the engine beside them: its louvres and the exhaust on the right
	k.engine_deck = Vector3(0.6, roof + 0.05, -0.55)
	VehicleFittings.grille(k, m, Vector3(0.6, roof + 0.03, -0.42), Vector2(0.9, 0.7), Vector3(-PI / 2, 0, 0), CAM, null, 6)
	k._box(m, Vector3(0.12, 0.08, 0.5), Vector3(1.2, roof + 0.03, -0.5), "gunmetal_w")
	k.exhaust_at(m, Vector3(1.26, roof + 0.06, -0.5), Vector3(0.6, 1, 0))
	VmCsat._antenna(k, m, Vector3(-1.05, roof, 0.5), 2.0)
	VmCore.roof_kit(k, m, Vector3(0, roof + 0.05, 2.75), 0.0, Vector2(1.4, 0.3), 0, TARP)
	# --- the turret
	var t := k._pivot(m, Vector3(0, roof, 0.18))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.03, 0), 0.72, 0.75, 0.06, CAM, null, 22)
	var cone := [[0.7, 0.72, 0.7, 0.03], [0.68, 0.7, 0.68, 0.1], [0.5, 0.52, 0.52, 0.34], [0.4, 0.4, 0.44, 0.4]]
	var rings: Array = []
	for r: Array in cone:
		rings.append(VmCore._round_ring(r[0], r[1], r[2], r[3], 24, 2.2))
	k._add(t, VehicleModels.solid(rings, "gulf_bmp1_cone", true, 0.0), "cast_" + CAM, null, Vector3.ZERO)
	var gy := 0.24
	VehicleMounts.mantlet(k, t, Vector3(0.34, 0.26, 0.24), Vector3(0, gy, -0.62), CAM)
	k.gun_mount = k._pivot(t, Vector3(0, gy, -0.62))
	k._cyl(k.gun_mount, 0.07, 0.085, 0.5, Vector3(0, 0, -0.32), X90, CAM, null, 16)
	k._cyl(k.gun_mount, 0.055, 0.06, 1.1, Vector3(0, 0, -1.05), X90, CAM, null, 16)
	k.gun_tip = k._tip(k.gun_mount, Vector3(0, 0, -1.62))
	VehicleWeapons.coax(k, t, Vector3(0.24, gy - 0.02, -0.7), 0.3, 0.02)
	k.mg_tip = k._tip(t, Vector3(0.24, gy - 0.02, -0.9))
	# the missile on its rail over the gun, its fins folded out in a cross
	VmCore._bx(k, t, Vector3(0.06, 0.06, 0.9), Vector3(0, 0.47, -0.55), "gunmetal_w")
	if not k.wreck:
		k._cyl(t, 0.055, 0.055, 0.62, Vector3(0, 0.56, -0.6), X90, "paint", Color(0.32, 0.34, 0.24), 14)
		k._cyl(t, 0.0, 0.055, 0.2, Vector3(0, 0.56, -1.01), Vector3(-PI / 2, 0, 0), "paint", Color(0.24, 0.25, 0.18), 14)
		for i in 2:
			VmCore._bx(k, t, Vector3(0.36, 0.015, 0.16), Vector3(0, 0.56, -0.36), "paint", Color(0.32, 0.34, 0.24), Vector3(0, 0, PI / 4 + i * PI / 2), false)
	VmCsat._hatch(k, t, Vector3(-0.1, 0.4, 0.16), 0.26, CAM)
	VehicleMounts.sight(k, t, Vector3(-0.34, 0.42, -0.24), Vector3(0.18, 0.16, 0.2), [Rect2(Vector2(0, 0.02), Vector2(0.11, 0.07))], CAM)


# --- ZU-23-2 -----------------------------------------------------------------------------

## The towed ZU-23-2 dropped off its wheels into action: the three-legged
## carriage flat on the sand on its levelling pads, the two wheels folded up
## beside it, the same twin guns the technicals carry (VmHilux) on the ring.
static func _zu23(k: VehicleModels) -> void:
	var m := k.root
	VmHilux.zu23_guns(k, Vector3(0, 0.36, 0), CAM)
	VmCore._bx(k, m, Vector3(1.0, 0.14, 1.0), Vector3(0, 0.27, 0), CAM)
	for a: float in [0.0, TAU / 3.0, -TAU / 3.0]:
		var out := Vector3(sin(a), 0, cos(a))
		VmCore._bar(k, m, Vector3(0, 0.26, 0) + out * 0.35, Vector3(0, 0.14, 0) + out * 1.45, 0.14, 0.1, CAM)
		k._cyl(m, 0.17, 0.2, 0.06, out * 1.5 + Vector3(0, 0.03, 0), Vector3.ZERO, "gunmetal_w", null, 16)
		k._cyl(m, 0.035, 0.035, 0.24, out * 1.5 + Vector3(0, 0.16, 0), Vector3.ZERO, "gunmetal_w", null, 10, false)
	for s: float in [-1.0, 1.0]:
		k._cyl(m, 0.33, 0.33, 0.16, Vector3(s * 0.95, 0.36, 0.35), Vector3(0, 0, PI / 2 - s * 0.5), "rubber", null, 20)
		k._cyl(m, 0.18, 0.18, 0.18, Vector3(s * 0.95, 0.36, 0.35), Vector3(0, 0, PI / 2 - s * 0.5), CAM, null, 16, false)
	# spare belts by the gun, half unpacked
	VehicleCargo.crate_stack(k, m, Vector3(1.25, 0.0, 1.35), Vector3(0.24, 0.2, 0.5), Vector3i(1, 2, 1), "wood_dark", null, 0.0, [], 0.12, Color(0.28, 0.26, 0.2), 0.3)
	VehicleFittings.ammo_can(k, m, Vector3(-1.2, 0.1, 1.25), VmCore.OD, Vector3(0, 0.5, 0))
