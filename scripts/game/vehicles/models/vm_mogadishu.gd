class_name VmMogadishu
extends RefCounted
## Procedural models: what was in the streets of Mogadishu and over them on
## 3 October 1993, for the Battles campaign (MogadishuMission). The task
## force's MH-60L is the core roster's Black Hawk (VmCoreHelis) in the night
## fliers' near-black, with miniguns in the gunners' windows and the bar its
## ropes hang from; its Humvees and five-ton lorries are those of VmHumvee and
## VmM35 in sand, without armour, tilt or shields. The relief column that came
## for them was lent by two other armies under the UN: Pakistan's M48A5 tanks and
## Malaysia's Condor carriers, all painted white.
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; cache keys unique, "mog_" prefixed.

## Every model key this file builds.
const KEYS: Array[String] = ["mh60l", "ranger_hmmwv", "m923", "condor", "m48a5"]

const NIGHT := Color(0.115, 0.12, 0.115)  # the 160th's paint
const SAND := Color(0.56, 0.49, 0.36)
const UN_WHITE := Color(0.74, 0.74, 0.7)
const UN_BLACK := Color(0.07, 0.07, 0.07)
const TYRE_RIM := Color(0.6, 0.6, 0.56)
const GUN_STEEL := Color(0.2, 0.2, 0.19)
const X90 := Vector3(PI / 2, 0, 0)  # a cylinder lying along Z (barrels)
const Z90 := Vector3(0, 0, PI / 2)  # a cylinder lying along X (axles)


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"mh60l":
			_mh60l(k, team)
		"ranger_hmmwv":
			VmHumvee.build(k, team, rng_seed, VmGulf.US_SAND, false)
		"m923":
			VmM35.build(k, team, SAND, false)
		"condor":
			_condor(k, rng_seed)
		"m48a5":
			_m48a5(k, rng_seed)
		_:
			return false
	return true


# --- MH-60L ------------------------------------------------------------------------------

## The door guns stand on swing-out mounts in the two windows behind the
## pilots, as on the Ghost Hawk (VmGhostHawk).
static func _mh60l(k: VehicleModels, team: int) -> void:
	var b := VmCoreHelis.blackhawk(k, team, NIGHT)
	for s: float in [-1.0, 1.0]:
		var gp := Vector3(s * 1.38, 1.72, -3.3)
		var hinge := Vector3(s * 1.1, 1.46, -3.66)
		var socket := gp + Vector3(0, -0.215, 0)
		VmHeli._tube(k, b, hinge, socket + Vector3(0, -0.05, 0), 0.026, "gunmetal_w", null, 8)
		VmHeli._tube(k, b, socket + Vector3(0, -0.07, 0), Vector3(s * 1.14, 1.12, -3.25), 0.018, "gunmetal_w", null, 6)
		k._cyl(b, 0.03, 0.028, 0.12, socket + Vector3(0, -0.04, 0), Vector3.ZERO, "gunmetal_w", null, 10)
		var chute: Array[Vector3] = [Vector3(-s * 0.1, -0.07, 0.1), Vector3(-s * 0.17, -0.14, 0.06), Vector3(-s * 0.27, -0.2, 0.0)]
		var tip := VmHeli._minigun(k, b, gp, 0.7, true, -s, chute)
		if s > 0.0:
			k.mg_tip = k._tip(b, tip)
		# the bar over the cabin door that the fast ropes hang from
		VmHeli._tube(k, b, Vector3(s * 0.9, 2.62, -1.3), Vector3(s * 1.72, 2.66, -1.3), 0.045, "gunmetal_w", null, 8)
		VmHeli._tube(k, b, Vector3(s * 1.66, 2.64, -1.3), Vector3(s * 1.12, 2.3, -1.3), 0.026, "gunmetal_w", null, 6)
		k._add(b, BevelMesh.make(Vector3(0.12, 0.16, 0.12), 0.02), "gunmetal_w", null, Vector3(s * 1.66, 2.56, -1.3))


# --- Condor --------------------------------------------------------------------------------

## The Thyssen Henschel Condor: a high, slab-sided armoured box on a Unimog's
## running gear, four big wheels under square arches, the driver alone up front
## in his own glazed step, sloped nose plates down to the bumper, a one-man
## turret with its machine gun on the roof behind him, doors in both flanks and
## the back. White, with the two letters on every side.
static func _condor(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	const PAINT := "paint"
	var wr := 0.58
	var roof := 2.12
	var axles := [-1.72, 1.55]
	var hull := [
		VmCsat._sec(-3.0, 0.7, 0.86, 0.86, 0.98, 1.0, 1.14, 0.94, 1.3),
		VmCsat._sec(-2.55, 0.72, 0.62, 0.92, 0.96, 1.2, 1.24, 1.08, 1.62),
		VmCsat._sec(-1.2, 0.72, 0.58, 0.92, 0.96, 1.22, 1.3, 1.06, roof),
		VmCsat._sec(2.6, 0.72, 0.58, 0.92, 0.96, 1.22, 1.3, 1.06, roof),
		VmCsat._sec(3.02, 0.72, 0.74, 0.92, 0.98, 1.18, 1.3, 1.0, roof - 0.1)]
	k._add(m, VmCsat._hull(hull, "mog_condor_hull", 0.03), PAINT, UN_WHITE, Vector3.ZERO)
	VmCore._bx(k, m, Vector3(0.9, 0.26, 4.9), Vector3(0, 0.62, 0), "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		for z: float in axles:
			k._wheel(m, Vector3(s * 1.02, wr, z), wr, 0.38, PAINT, TYRE_RIM)
			k._box(m, Vector3(0.42, 0.03, 1.3), Vector3(s * 1.0, 1.24, z), "plain_dark", null, Vector3.ZERO, false)
			# the square lip over each wheel
			VmCore._bx(k, m, Vector3(0.1, 0.05, 1.42), Vector3(s * 1.24, 1.27, z), PAINT, UN_WHITE.darkened(0.08))
			for e: float in [-0.7, 0.7]:
				VmCore._bx(k, m, Vector3(0.1, 0.3, 0.05), Vector3(s * 1.22, 1.13, z + e), PAINT, UN_WHITE.darkened(0.08), Vector3(signf(e) * -0.4, 0, 0))
		# the side door between the wheels, its step; vision blocks over firing ports
		VehicleBody.fastener(k, m, Vector3(s * 1.21, 1.5, 0.34), Vector3(s, 0, 0), 0.02)
		k._box(m, Vector3(0.02, 1.02, 0.02), Vector3(s * 1.18, 1.52, -0.52), "plain_dark", null, Vector3(0, 0, s * 0.19), false)
		k._box(m, Vector3(0.02, 1.02, 0.02), Vector3(s * 1.18, 1.52, 0.3), "plain_dark", null, Vector3(0, 0, s * 0.19), false)
		VehicleFrames.step(k, m, Vector3(s * 1.05, 0.55, -0.1), Vector2(0.2, 0.6), Vector3.ZERO, "gunmetal_w")
		for z: float in [-0.12, 0.85, 1.55, 2.2]:
			k._add(m, BevelMesh.make(Vector3(0.06, 0.16, 0.3), 0.012), PAINT, UN_WHITE.darkened(0.1), Vector3(s * 1.135, 1.86, z), Vector3(0, 0, s * 0.19))
			k._box(m, Vector3(0.02, 0.09, 0.22), Vector3(s * 1.168, 1.865, z), "armor_glass" if not k.wreck else "plain_dark", null, Vector3(0, 0, s * 0.19), false)
			k._cyl(m, 0.05, 0.055, 0.05, Vector3(s * 1.2, 1.6, z), Vector3(0, 0, s * PI / 2), "gunmetal_w", null, 10, false)
		VmCsat._headlight(k, m, Vector3(s * 0.78, 1.12, -2.98))
		VmCsat._taillight(k, m, Vector3(s * 0.95, 1.2, 3.02))
		VmCsat._tow(k, m, Vector3(s * 0.5, 0.78, -2.98), -1.0)
		VehicleFittings.mudflap(k, m, Vector3(s * 1.02, 0.6, 2.3), Vector2(0.38, 0.4))
		VmCore._jerry(k, m, Vector3(s * 0.62, 1.5, 3.08), UN_WHITE.darkened(0.2))
		if not k.wreck:
			VehicleMarkings.side_number(k, m, "UN", 0.5, Vector3(s * 1.225, 1.32, 1.5), Vector3(s * 1.225, 1.32, 0.45), Vector3(s * 1.075, 2.1, 0.45), Vector3(s * 1.075, 2.1, 1.5), Vector2(0.5, 0.36), UN_BLACK, "hull", false)
	if not k.wreck:
		VehicleMarkings.face_text(k, m, "UN", 0.4, Vector3(0, 1.62, 3.05), Vector3.RIGHT, Vector3.BACK, UN_BLACK, "hull", INF, 0.03)
	# the driver's step: a glazed box standing up out of the nose, left of the middle
	k._add(m, BevelMesh.make(Vector3(1.0, 0.56, 0.72), 0.05), PAINT, UN_WHITE, Vector3(-0.38, 1.86, -1.62))
	var glass := "armor_glass" if not k.wreck else "plain_dark"
	k._box(m, Vector3(0.76, 0.27, 0.03), Vector3(-0.38, 1.94, -1.985), glass, null, Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.03, 0.25, 0.42), Vector3(-0.38 + s * 0.505, 1.94, -1.62), glass, null, Vector3.ZERO, false)
		k._add(m, BevelMesh.make(Vector3(0.05, 0.34, 0.05), 0.01), PAINT, UN_WHITE.darkened(0.08), Vector3(-0.38 + s * 0.42, 1.94, -1.99))
	VmCsat._hatch(k, m, Vector3(-0.38, 2.15, -1.6), 0.27, PAINT, UN_WHITE.darkened(0.05))
	VehicleFittings.grille(k, m, Vector3(0.58, roof - 0.2, -1.62), Vector2(0.7, 0.6), Vector3(-PI / 2 + 0.36, 0, 0), PAINT, UN_WHITE.darkened(0.15), 6)
	VehicleFittings.mirror(k, m, Vector3(-1.2, 2.0, -1.95), Vector2(0.18, 0.28), 0.3, [Vector3(-0.95, 1.8, -1.8)])
	VehicleFittings.mirror(k, m, Vector3(1.2, 1.95, -1.95), Vector2(0.18, 0.28), -0.3, [Vector3(1.05, 1.75, -1.75)])
	VehicleFittings.exhaust_run(k, m, [Vector3(1.1, 1.3, -1.0), Vector3(1.24, 1.5, -0.9), Vector3(1.24, 2.4, -0.9)], 0.05)
	# spare wheel and rolled nets on the roof, aerials
	VehicleWheels.spare(k, m, Vector3(0.0, roof + 0.18, 1.9), 0.54, 0.32, Vector3.ZERO, PAINT, TYRE_RIM)
	VehicleCloth.roll(k, m, Vector3(-0.72, roof + 0.13, 0.9), 0.12, 1.3, Vector3(PI / 2, 0, 0), Color(0.36, 0.36, 0.27))
	VmCore._antenna(k, m, Vector3(-0.85, roof, 2.4), 2.4)
	VmCore._antenna(k, m, Vector3(0.85, roof, 2.4), 1.7)
	# the one-man turret
	var t := k._pivot(m, Vector3(0.0, roof, -0.45))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.03, 0), 0.6, 0.64, 0.06, PAINT, UN_WHITE.darkened(0.06), 20)
	var cone := [[0.55, 0.56, 0.6, 0.05], [0.55, 0.56, 0.6, 0.24], [0.4, 0.4, 0.46, 0.5]]
	var rings: Array = []
	for r: Array in cone:
		rings.append(VmCore._round_ring(r[0], r[1], r[2], r[3], 12, 2.6))
	k._add(t, VehicleModels.solid(rings, "mog_condor_turret", true, 0.0), PAINT, UN_WHITE, Vector3.ZERO)
	VmCsat._hatch(k, t, Vector3(0, 0.5, 0.05), 0.24, PAINT, UN_WHITE.darkened(0.05))
	VehicleMounts.sight(k, t, Vector3(-0.22, 0.42, -0.34), Vector3(0.18, 0.16, 0.18), [Rect2(Vector2(0, 0.01), Vector2(0.11, 0.07))], PAINT, UN_WHITE.darkened(0.08))
	k.periscope = Vector3(-0.22, 0.5, -0.48)
	var g := k._pivot(t, Vector3(0.12, 0.28, -0.5))
	k.gun_mount = g
	k._cyl(g, 0.11, 0.11, 0.3, Vector3(0, 0, 0), Z90, PAINT, UN_WHITE.darkened(0.1), 14)
	var tip := VehicleWeapons.mmg(k, g, Vector3(0, 0, 0.02), Vector3(0, 0, -0.82), 1.15, 0.0, false)
	k.mg_tip = k._tip(g, tip)
	VmCsat._smoke(k, t, Vector3(-0.5, 0.3, -0.2), -1.0, 3, 0.5)
	VmCsat._smoke(k, t, Vector3(0.5, 0.3, -0.2), 1.0, 3, 0.5)
	if not k.wreck:
		VehicleMarkings.side_number(k, m, VmRussia._number(rng_seed), 0.17, Vector3(-1.22, 1.32, -1.0), Vector3(-1.22, 1.32, -1.7), Vector3(-1.1, 1.8, -1.7), Vector3(-1.1, 1.8, -1.0), Vector2(0.5, 0.4), UN_BLACK, "tactical", true)


# --- M48A5 ---------------------------------------------------------------------------------

## The M48A5 Patton: the boat-bowed cast hull, six road wheels a side under
## long fenders loaded with stowage, a big smooth turtleback of a turret with
## its bustle rack, the 105 mm with the evacuator half way down it, and the
## commander's low cupola with a machine gun either side of the loader's.
static func _m48a5(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	const PAINT := "paint"
	var roof := 1.62
	var hull := [
		VmCsat._sec(-3.42, 0.5, 0.92, 0.7, 1.02, 0.78, 1.16, 0.56, 1.24),
		VmCsat._sec(-2.95, 0.72, 0.6, 0.98, 0.86, 1.18, 1.12, 0.96, 1.44),
		VmCsat._sec(-1.7, 0.78, 0.46, 1.05, 0.8, 1.26, 1.12, 1.1, roof),
		VmCsat._sec(1.0, 0.78, 0.46, 1.05, 0.8, 1.26, 1.12, 1.1, roof),
		VmCsat._sec(2.9, 0.78, 0.5, 1.05, 0.8, 1.22, 1.12, 1.06, roof - 0.1),
		VmCsat._sec(3.3, 0.72, 0.7, 0.98, 0.86, 1.12, 1.12, 0.98, roof - 0.16)]
	k._add(m, VmCsat._hull(hull, "mog_m48_hull", 0.08), PAINT, UN_WHITE, Vector3.ZERO)
	VmCsat._running_gear(k, m, 1.42, 0.6, Vector3(-2.72, 0.7, 0.32), Vector3(2.78, 0.7, 0.32), [-1.95, -1.18, -0.42, 0.36, 1.13, 1.9], 0.33, false, [-1.7, -0.75, 0.2, 1.15, 2.05])
	for s: float in [-1.0, 1.0]:
		# the fender and the boxes along it
		VehicleBody.track_guard(k, m, Vector3(s * 1.44, 1.2, 0.0), Vector3(0.66, 0.04, 6.5), s, PAINT, UN_WHITE)
		for i: int in 3:
			VehicleEquipment.storage(k, m, Vector3(s * 1.5, 1.38, -1.2 + i * 1.25), Vector3(0.42, 0.3, 1.05), PAINT, UN_WHITE.darkened(0.04 + 0.03 * i))
		VmCsat._headlight(k, m, Vector3(s * 0.98, 1.42, -2.86))
		VmCsat._tow(k, m, Vector3(s * 0.62, 0.86, -3.36), -1.0)
		VmCsat._tow(k, m, Vector3(s * 0.62, 0.78, 3.34), 1.0)
		VmCsat._taillight(k, m, Vector3(s * 1.0, 1.24, 3.32))
	VmCsat._hatch(k, m, Vector3(0, roof - 0.04, -1.78), 0.28, PAINT, UN_WHITE.darkened(0.05))
	for i: int in 3:
		VmCsat._periscope(k, m, Vector3((i - 1) * 0.24, roof - 0.04, -2.1), (i - 1) * 0.3)
	# the engine deck's grilles, the exhaust louvres across the back
	k.engine_deck = Vector3(0, roof, 2.0)
	for s: float in [-1.0, 1.0]:
		for z: float in [1.55, 2.35]:
			VehicleFittings.grille(k, m, Vector3(s * 0.5, roof - 0.02, z), Vector2(0.85, 0.68), Vector3(-PI / 2, 0, 0), PAINT, UN_WHITE.darkened(0.12), 7)
	VehicleFittings.grille(k, m, Vector3(0, 1.15, 3.34), Vector2(1.5, 0.42), Vector3.ZERO, "gunmetal_w", null, 6)
	k.exhaust_at(m, Vector3(0.5, 1.2, 3.4), Vector3(0, 0.3, 1))
	# --- the turret
	var t := k._pivot(m, Vector3(0, roof, -0.35))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.03, 0), 1.08, 1.12, 0.08, PAINT, UN_WHITE.darkened(0.06), 24)
	var dome := [[1.12, 1.3, 1.5, 0.04], [1.3, 1.62, 1.85, 0.22], [1.3, 1.62, 1.95, 0.42], [1.14, 1.4, 1.8, 0.66], [0.86, 1.0, 1.4, 0.84], [0.56, 0.62, 1.0, 0.92]]
	var rings: Array = []
	for r: Array in dome:
		rings.append(VmCore._round_ring(r[0], r[1], r[2], r[3], 28, 2.3))
	k._add(t, VehicleModels.solid(rings, "mog_m48_dome", true, 0.0), PAINT, UN_WHITE, Vector3.ZERO)
	VehicleMounts.mantlet(k, t, Vector3(0.96, 0.56, 0.36), Vector3(0, 0.44, -1.6), PAINT, UN_WHITE.darkened(0.05), Vector3.ZERO, Vector2(0.11, 0.24))
	var trunnion := Vector3(0, 0.44, -1.5)
	k.gun_mount = k._pivot(t, trunnion)
	VehicleFittings.barrel(k, k.gun_mount, Vector3(0, 0, -0.1), Vector3(0, 0, -4.7), 0.095, PAINT, UN_WHITE.darkened(0.1), false)
	VehicleFittings.evacuator(k, k.gun_mount, Vector3(0, 0, -2.75), 0.16, 0.7, PAINT, UN_WHITE.darkened(0.06))
	k.gun_tip = k._tip(k.gun_mount, Vector3(0, 0, -4.75))
	VehicleWeapons.coax(k, t, Vector3(0.34, 0.42, -1.6), 0.3, 0.022)
	k.mg_tip = k._tip(t, Vector3(0.34, 0.42, -1.85))
	# the commander's cupola right, the loader's hatch left, a machine gun at each
	VehicleMounts.cupola(k, t, Vector3(0.5, 0.98, 0.1), 0.36, 0.42, 0.2, 5, -1.1, 0.55, PAINT, UN_WHITE.darkened(0.04))
	VmCsat._hatch(k, t, Vector3(0.5, 1.06, 0.14), 0.28, PAINT, UN_WHITE.darkened(0.08))
	VmCsat._hatch(k, t, Vector3(-0.45, 0.9, 0.12), 0.28, PAINT, UN_WHITE.darkened(0.08))
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * 0.48, 1.08 if s > 0.0 else 0.92, -0.3)
		k._cyl(t, 0.025, 0.035, 0.24, foot + Vector3(0, 0.1, 0), Vector3.ZERO, "gunmetal_w", null, 8)
		VmCore._mmg(k, t, foot + Vector3(0, 0.26, 0.06))
	VehicleMounts.sight(k, t, Vector3(0.42, 0.88, -0.78), Vector3(0.24, 0.2, 0.26), [Rect2(Vector2(0, 0.02), Vector2(0.15, 0.09))], PAINT, UN_WHITE.darkened(0.06))
	k.periscope = Vector3(0.42, 0.98, -0.95)
	VehicleMounts.basket(k, t, Vector3(0, 0.34, 2.2), Vector3(1.9, 0.4, 0.55))
	VehicleCloth.roll(k, t, Vector3(0.1, 0.52, 2.18), 0.16, 1.5, Z90, Color(0.4, 0.38, 0.28))
	VmCsat._antenna(k, t, Vector3(-0.7, 0.72, 1.3), 2.4)
	if not k.wreck:
		for s: float in [-1.0, 1.0]:
			VehicleMarkings.side_number(k, t, "UN", 0.42, Vector3(s * 1.315, 0.2, 0.9), Vector3(s * 1.33, 0.2, -0.1), Vector3(s * 1.16, 0.66, -0.1), Vector3(s * 1.14, 0.66, 0.9), Vector2(0.5, 0.5), UN_BLACK, "hull", false)
		VehicleMarkings.face_text(k, m, VmRussia._number(rng_seed), 0.2, Vector3(0.7, 1.28, -3.05), Vector3.LEFT, Vector3(0, 0.6, -0.8).normalized(), UN_BLACK)
