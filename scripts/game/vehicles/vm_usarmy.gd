class_name VmUsArmy
extends RefCounted
## Procedural models: the US Army's newer ground vehicles (M1126 Stryker ICV,
## M1296 Stryker Dragoon, M1278 JLTV, M1A2 SEPv3), fighting with the
## Coalition beside the core roster's Abrams, Bradley and HMMWV (VmCore).
## Built to the real vehicles' proportions and layout, with no national
## insignia or unit badges: only the bumper codes and the side's own mark.
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys unique, "us_" prefixed).

## Every model key this file builds (the Field Manual's model pages list them).
const KEYS: Array[String] = ["stryker", "stryker_dragoon", "jltv", "m1a2_sepv3"]

const STOW := Color(0.33, 0.35, 0.25)  # olive stowage, ammo cans
const BAG := Color(0.38, 0.37, 0.27)  # canvas bags and covers
const GUN := Color(0.3, 0.32, 0.24)  # painted gun barrels
const X90 := Vector3(PI / 2, 0, 0)  # a cylinder lying along Z (barrels)
const Z90 := Vector3(0, 0, PI / 2)  # a cylinder lying along X (axles)


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"stryker":
			_stryker(k, team, rng_seed, false)
		"stryker_dragoon":
			_stryker(k, team, rng_seed, true)
		"jltv":
			_jltv(k, team, rng_seed)
		"m1a2_sepv3":
			_sepv3(k, team, rng_seed)
		_:
			return false
	return true


static func _cam(team: int) -> String:
	return "camo_tank" if team != 1 else "camo_tank_rebel"


# --- Stryker --------------------------------------------------------------------------

## The Stryker's eight-wheeled hull: the lower hull narrow between the
## wheels, the shelf over them, the upper sides leaning in and covered in
## bolted ceramic tiles, the wedge nose with the driver's hatch on the left
## and the engine's grilles on the right, the big ramp at the back, the
## commander's cupola. dragoon: the MCT-30 turret in place of the remote .50.
static func _stryker(k: VehicleModels, team: int, rng_seed: int, dragoon: bool) -> void:
	var m := k.root
	var cam := _cam(team)
	var wr := 0.55
	var roof := 2.08
	var axles := [-2.3, -1.05, 0.7, 1.95]
	var hull := [
		VmCsat._sec(-3.55, 0.74, 0.92, 0.82, 1.0, 1.0, 1.08, 0.92, 1.16),
		VmCsat._sec(-3.2, 0.8, 0.46, 0.92, 0.98, 1.36, 1.16, 1.2, 1.52),
		VmCsat._sec(-2.25, 0.8, 0.44, 0.92, 0.98, 1.38, 1.2, 1.2, roof),
		VmCsat._sec(3.3, 0.8, 0.44, 0.92, 0.98, 1.38, 1.2, 1.2, roof),
		VmCsat._sec(3.46, 0.76, 0.58, 0.9, 0.98, 1.36, 1.2, 1.18, roof - 0.04)]
	k._add(m, VmCsat._hull(hull, "us_stryker_hull", 0.035), cam, null, Vector3.ZERO)
	# the wheels on their struts, the wells' dark liners over them
	for s: float in [-1.0, 1.0]:
		for z: float in axles:
			k._wheel(m, Vector3(s * 1.15, wr, z), wr, 0.4, cam)
			k._box(m, Vector3(0.44, 0.03, 1.12), Vector3(s * 1.15, 1.13, z), "plain_dark", null, Vector3.ZERO, false)
			k._box(m, Vector3(0.22, 0.2, 0.2), Vector3(s * 0.88, wr, z), "gunmetal_w")
		VehicleFittings.mudflap(k, m, Vector3(s * 1.15, 0.7, 2.62), Vector2(0.34, 0.38))
		VehicleFittings.mudflap(k, m, Vector3(s * 1.15, 0.7, -0.15), Vector2(0.34, 0.38))
	# the upper sides: rows of bolted ceramic tiles over the steel, two rows
	# from the shelf to the roof edge, the joints between them (the Stryker's
	# look from any distance)
	var sa := Vector2(1.38, 1.2)
	var sb := Vector2(1.2, roof)
	var sm := sa.lerp(sb, 0.5)
	for s: float in [-1.0, 1.0]:
		var z := -2.05
		while z < 3.0:
			VmNato._xy_module(k, m, s, z, 0.7, sa, sm, 0.06, cam, Vector2i(2, 2), 0.015)
			VmNato._xy_module(k, m, s, z, 0.7, sm, sb, 0.06, cam, Vector2i(2, 2), 0.015)
			z += 0.74
		# the side's step, tow cable and the team's mark on the tiles' foot
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.4, 1.24, -2.4), Vector3(s * 1.4, 1.24, 2.6)], 0.02, 0.0, -1, Vector3(s, 0, 0))
		k._team_mark(m, team, Vector3(s * 1.45, 1.42, -1.6), Vector3(0.02, 0.18, 0.6))
	# the nose: the lower plate, the headlight clusters and the blackout
	# lights in their guards, tow shackles; the driver's hatch and his
	# periscopes front left, the engine's intake and exhaust grilles right
	var ga := Vector2(-3.2, 1.52)
	var gb := Vector2(-2.25, roof)
	for s: float in [-1.0, 1.0]:
		VmNato._lamp(k, m, Vector3(s * 0.95, 1.2, -3.36), 0.07)
		VmNato._shackle(k, m, Vector3(s * 0.55, 0.82, -3.42))
	var dh := ga.lerp(gb, 0.6)
	VehicleFittings.hatch(k, m, Vector3(-0.62, roof + 0.03, -1.95), 0.27, cam, null, 1.0, 0.05)
	for i in 3:
		VehicleFittings.periscope(k, m, Vector3(-0.85 + i * 0.22, dh.y + 0.04, dh.x), Vector3(0.15, 0.1, 0.07), Vector3(-0.4, (i - 1) * 0.3, 0))
	VmNato._zy_grille(k, m, 0.55, 0.8, ga.lerp(gb, 0.15), ga.lerp(gb, 0.85), 0.03, cam, 6)
	VehicleFittings.grille(k, m, Vector3(0.6, roof + 0.03, -1.6), Vector2(0.8, 0.5), Vector3(-PI / 2, 0, 0), cam, null, 5)
	VehicleFittings.grille(k, m, Vector3(1.32, 1.6, -1.5), Vector2(0.6, 0.24), VmCsat._face_rot(Vector3(1, 0.1, 0), Vector3.UP), "gunmetal_w", null, 3)
	VmNato._soot(k, m, Vector3(1.35, 1.6, -1.1), Vector3.BACK, Vector3.UP, Vector3.RIGHT, 0.8, 0.22)
	k.exhaust_at(m, Vector3(1.36, 1.6, -1.5), Vector3(1, 0.2, 0.2))
	if team >= 0:
		var code := VehicleMarkings.bumper_code(rng_seed, VehicleMarkings.US_INFANTRY + VehicleMarkings.US_CAVALRY)
		VehicleMarkings.bumper(k, m, code, 0.07, 0.6, 1.08, -3.5, Vector3(0, 0.3, -1).normalized(), 0.36)
	# the roof: the commander's cupola with its vision blocks behind the
	# driver, the squad leader's and air guards' hatches aft, antennas,
	# the crew's kit
	VehicleMounts.cupola(k, m, Vector3(-0.55, roof + 0.08, -1.2), 0.34, 0.37, 0.16, 6, -1.2, 0.45, cam)
	VehicleFittings.hatch(k, m, Vector3(-0.55, roof + 0.18, -1.2), 0.3, cam, null, 1.0, 0.05)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.panel_hatch(k, m, Vector3(s * 0.55, roof + 0.025, 2.3), Vector3(0.7, 0.05, 0.9), cam, null, s)
		VmNato._antenna(k, m, Vector3(s * 0.95, roof, 3.0), 2.2 if s < 0.0 else 1.6)
	VmCore.roof_kit(k, m, Vector3(0, roof, 1.25), PI / 2, Vector2(0.4, 0.9), 0, BAG)
	# the back: the ramp with its door, tail lights, tow pintle, steps
	VehicleDoors.leaf(k, m, Vector3(1.5, 1.45, 0.06), Vector3(0, 1.28, 3.48), cam, null, Vector3.ZERO, 2)
	VehicleDoors.lever(k, m, Vector3(0.4, 1.3, 3.52), Vector3.BACK, Vector3.DOWN, 0.15, 0.04)
	VehicleGlazing.rectangle(k, m, Vector2(0.2, 0.14), Vector3(0.0, 1.75, 3.52), Vector3.ZERO, false, null, 0.04)
	for s: float in [-1.0, 1.0]:
		VmNato._taillight(k, m, Vector3(s * 1.0, 1.65, 3.47))
		VmNato._shackle(k, m, Vector3(s * 0.6, 0.72, 3.48), 1.0)
		VehicleEquipment.storage(k, m, Vector3(s * 1.08, 1.4, 3.55), Vector3(0.36, 0.5, 0.18), cam)
	VehicleMounts.hitch(k, m, Vector3(0, 0.7, 3.5), Vector3(0.16, 0.14, 0.18))
	if dragoon:
		_mct30(k, m, Vector3(0.2, roof, -0.1), cam)
	else:
		# the M151 Protector remote .50 on the roof's middle
		VmNato._rcws(k, m, Vector3(0.25, roof, -0.3), "hmg", cam, 1.05)
	k.engine_deck = Vector3(0.6, roof + 0.05, -1.6)


## The Kongsberg MCT-30 the Dragoon carries: an unmanned turret, a low
## faceted box round the 30 mm XM813 with its long barrel and muzzle brake
## and the coax beside it, the gunner's sight head on its left, the
## commander's independent viewer on a post at the back right, smoke
## dischargers on the flanks.
static func _mct30(k: VehicleModels, m: Node3D, at: Vector3, cam: String) -> void:
	var t := k._pivot(m, at)
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0), 0.8, 0.84, 0.08, cam, null, 20)
	k._add(t, VmCsat._chamfer_loft("us_mct30", [-0.56, -0.9, 0.56, -0.9, 0.82, -0.6, 0.82, 0.8, 0.7, 0.95, -0.7, 0.95, -0.82, 0.8, -0.82, -0.6],
		[-0.44, -0.76, 0.44, -0.76, 0.7, -0.5, 0.7, 0.72, 0.6, 0.86, -0.6, 0.86, -0.7, 0.72, -0.7, -0.5], 0.04, 0.58, 0.04), cam, null, Vector3.ZERO)
	var gy := 0.32
	VehicleMounts.mantlet(k, t, Vector3(0.42, 0.32, 0.2), Vector3(0, gy, -0.92), cam, null, Vector3.ZERO, Vector2(0.06, 0.15))
	var tip := VehicleWeapons.autocannon(k, t, Vector3(0, gy, -1.0), Vector3(0, gy, -3.15), Vector2(0.07, 0.6), Vector2(0.042, 0.038), Vector2(0.06, 0.2), "paint", GUN, 1)
	k.mg_tip = k._tip(t, tip)
	VehicleWeapons.coax(k, t, Vector3(0.28, gy - 0.02, -0.92), 0.3, 0.022)
	VehicleMounts.sight(k, t, Vector3(-0.48, 0.74, -0.45), Vector3(0.3, 0.28, 0.34), [Rect2(Vector2(-0.05, 0.03), Vector2(0.1, 0.1)), Rect2(Vector2(0.07, 0.03), Vector2(0.07, 0.07))], cam)
	k._cyl(t, 0.06, 0.07, 0.3, Vector3(0.5, 0.72, 0.55), Vector3.ZERO, "gunmetal_w", null, 10)
	VehicleMounts.sight(k, t, Vector3(0.5, 0.98, 0.55), Vector3(0.3, 0.26, 0.3), [Rect2(Vector2(0, 0.02), Vector2(0.14, 0.1))], cam)
	for s: float in [-1.0, 1.0]:
		VmNato._smoke(k, t, Vector3(s * 0.84, 0.36, -0.2), s, 4, s * -0.5)
	VmNato._antenna(k, t, Vector3(-0.55, 0.58, 0.75), 1.4)


# --- JLTV ------------------------------------------------------------------------------

## M1278 JLTV Heavy Guns Carrier: the long, steeply raked bonnet over the
## engine with the grille's slots in its nose, independent suspension under
## the tall armoured crew capsule (four doors, big armoured windows), the
## short cargo bed behind it, and on the roof the gunner's ring under a
## CROWS remote .50.
static func _jltv(k: VehicleModels, team: int, rng_seed: int) -> void:
	var m := k.root
	var cam := _cam(team)
	var wr := 0.55
	var fz := -1.82
	var rz := 1.7
	var roof := 2.42
	var glass := VmCsat.ARMOR_GLASS
	# --- the V-hull under the capsule, the frame, the wheels on wishbones
	k._add(m, VehicleModels.loft("us_jltv_v", [-0.2, -0.9, 0.2, -0.9, 0.2, 1.4, -0.2, 1.4], [-0.72, -1.05, 0.72, -1.05, 0.72, 1.55, -0.72, 1.55], 0.48, 1.1), cam, null, Vector3.ZERO)
	k._box(m, Vector3(1.2, 0.2, 5.4), Vector3(0, 0.98, -0.05), "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		for z: float in [fz, rz]:
			k._wheel(m, Vector3(s * 0.98, wr, z), wr, 0.42)
			VehicleRunningGear.wishbone(k, m, Vector3(s * 0.3, 0.48, z), Vector3(s * 0.8, 0.55, z), Vector3(s * 0.32, 0.86, z - 0.04), Vector3(s * 0.78, 0.82, z - 0.04), Vector2(0.16, 0.07), Vector2(0.14, 0.07), Vector3(s * 0.45, 1.12, z + 0.24), Vector3(s * 0.66, 0.62, z + 0.24), 0.075)
	# --- the bonnet: long and raked down steeply to a narrow nose, wide
	# wings flared out over the front wheels, the grille's slots in the nose
	var bon := [-3.05, 1.12, -1.0, 1.12, -1.0, 1.84, -2.0, 1.76, -3.0, 1.46]
	k._add(m, VehicleModels.extrude_x("us_jltv_bonnet", bon, -0.78, 0.78, 0.04), cam, null, Vector3.ZERO)
	var wing := [-2.6, 1.18, -1.0, 1.18, -1.0, 1.7, -1.9, 1.66, -2.62, 1.44]
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("us_jltv_wing", wing, -0.22, 0.22, 0.03), cam, null, Vector3(s * 1.0, 0, 0))
		VehicleBody.fender(k, m, Vector3(s * 1.02, 1.18, fz), Vector3(0.46, 0.05, 1.3), s, "gunmetal_w")
		VehicleFittings.mudflap(k, m, Vector3(s * 1.0, 0.95, -1.16), Vector2(0.36, 0.48))
		# the headlights low in the wings' fronts, the marker lights over them
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.98, 1.3, -2.63), Vector3(0.3, 0.14, 0.08), -1.0, [Rect2(Vector2(-0.06, 0), Vector2(0.11, 0.09)), Rect2(Vector2(0.07, 0), Vector2(0.08, 0.07))])
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.98, 1.44, -2.6), Vector2(0.12, 0.04), Color(0.55, 0.36, 0.08), -1.0)
		VmNato._shackle(k, m, Vector3(s * 0.5, 1.0, -3.12))
	for i in 5:
		k._box(m, Vector3(0.9, 0.035, 0.05), Vector3(0, 1.22 + i * 0.05, -3.06 + i * 0.012), "plain_dark", null, Vector3(-0.1, 0, 0), false)
	VehicleMounts.bumper(k, m, Vector3(1.9, 0.24, 0.22), Vector3(0, 1.0, -3.1), "paint", Color(0.28, 0.3, 0.22))
	VehicleEquipment.winch(k, m, Vector3(0, 1.0, -3.2), Vector3(0.56, 0.18, 0.12))
	if team >= 0:
		VehicleMarkings.bumper(k, m, VehicleMarkings.bumper_code(rng_seed, VehicleMarkings.US_INFANTRY + VehicleMarkings.US_CAVALRY), 0.075, 0.68, 1.0, -3.22, Vector3.FORWARD, 0.27)
	# --- the crew capsule: near-vertical lower sides, the upper sides and the
	# raked windscreen leaning in, the welded roof
	var lo := [-1.22, -1.0, 1.22, -1.0, 1.22, 1.32, -1.22, 1.32]
	var mid := [-1.25, -1.0, 1.25, -1.0, 1.25, 1.32, -1.25, 1.32]
	var top := [-1.08, -0.62, 1.08, -0.62, 1.08, 1.24, -1.08, 1.24]
	var capsule := VmCore._rings([lo, mid, top], [1.1, 1.72, roof])
	k._add(m, VehicleModels.solid(capsule, "us_jltv_cab", false, 0.03), cam, null, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		VehicleMaterials.glaze(k, VmNato._zy(k, m, s * 0.5, 0.86, Vector2(-0.97, 1.8), Vector2(-0.66, 2.32), 0.05, 0.0, "glass", glass, false), "armor_glass", glass)
		VmNato._zy(k, m, s * 0.5, 0.98, Vector2(-0.99, 1.76), Vector2(-0.64, 2.37), 0.03, -0.01, "gunmetal_w", null, false)
		for wz: float in [-0.3, 0.78]:
			VmNato._xy(k, m, s, wz, 0.74, Vector2(1.25, 1.78), Vector2(1.13, 2.3), 0.06, 0.0, cam)
			VehicleMaterials.glaze(k, VmNato._xy(k, m, s, wz, 0.62, Vector2(1.25, 1.82), Vector2(1.14, 2.26), 0.03, 0.04, "glass", glass, false), "armor_glass", glass)
		for ends: Vector2 in [Vector2(-0.9, 0.24), Vector2(0.24, 1.3)]:
			VehicleBody.seam(k, m, [Vector3(s * 1.225, 1.1, ends.x), Vector3(s * 1.25, 1.72, ends.x), Vector3(s * 1.09, roof - 0.02, ends.x)])
			VehicleDoors.lever(k, m, Vector3(s * 1.27, 1.62, ends.y - 0.16), Vector3(s, 0, 0), Vector3.BACK, 0.12, 0.03, 0.015)
		VehicleFrames.step(k, m, Vector3(s * 1.22, 1.02, -0.35), Vector2(0.24, 0.5))
		VehicleFrames.step(k, m, Vector3(s * 1.22, 1.02, 0.75), Vector2(0.24, 0.4))
		VehicleFittings.mirror(k, m, Vector3(s * 1.48, 2.08, -0.86), Vector2(0.2, 0.32), -s * 0.3, [Vector3(s * 1.2, 2.12, -0.68)])
		k._team_mark(m, team, Vector3(s * 1.255, 1.38, 0.24), Vector3(0.02, 0.2, 0.5))
	# --- the cargo bed: its sides, the tailgate, the rear wheels' fenders,
	# kit and jerrycans in it, lights and the pintle
	k._add(m, VehicleModels.loft("us_jltv_bed", [-1.2, 1.3, 1.2, 1.3, 1.2, 2.95, -1.2, 2.95], [-1.2, 1.3, 1.2, 1.3, 1.2, 2.98, -1.2, 2.98], 1.1, 1.3), cam, null, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.07, 0.5, 1.65), Vector3(s * 1.17, 1.55, 2.13), cam)
		VehicleBody.fender(k, m, Vector3(s * 1.02, 1.18, rz), Vector3(0.46, 0.05, 1.3), s, "gunmetal_w")
		VehicleFittings.mudflap(k, m, Vector3(s * 1.0, 0.95, 2.95), Vector2(0.36, 0.42))
		VmNato._jerry(k, m, Vector3(s * 0.9, 1.5, 2.7))
		VmNato._taillight(k, m, Vector3(s * 0.98, 1.3, 2.99))
		VmNato._shackle(k, m, Vector3(s * 0.55, 1.05, 3.0), 1.0)
	k._box(m, Vector3(2.3, 0.5, 0.06), Vector3(0, 1.55, 2.96), cam)
	k._bag(m, Vector3(1.2, 0.34, 0.5), Vector3(-0.1, 1.48, 1.95), "canvas", BAG, Vector3(0, 0.08, 0))
	VehicleMounts.hitch(k, m, Vector3(0, 0.95, 3.02), Vector3(0.16, 0.14, 0.18))
	# --- the roof: antennas, the lights over the windscreen, the CROWS .50
	for s: float in [-1.0, 1.0]:
		VmNato._antenna(k, m, Vector3(s * 0.9, roof, 1.1), 1.5)
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.4, roof + 0.05, -0.56), Vector3(0.16, 0.1, 0.1), -1.0, [Rect2(Vector2.ZERO, Vector2(0.13, 0.07))])
	VmNato._rcws(k, m, Vector3(0, roof, 0.3), "hmg", cam, 1.1)


# --- M1A2 SEPv3 ------------------------------------------------------------------------

## M1A2 SEPv3: the core roster's Abrams (VmCore) with the v3's Trophy active
## protection system - a launcher on its armoured pod either side of the
## turret, ahead of the stowage boxes, and the flat radar panels looking out
## from the turret's corners - and the ammunition data link's box on the
## bustle.
static func _sepv3(k: VehicleModels, team: int, rng_seed: int) -> void:
	VmCore.build(k, "tank", team, rng_seed)
	var t := k.turret
	var cam := "abrams_sand" if team == 1 else "abrams_olive"
	for s: float in [-1.0, 1.0]:
		# the launcher's armoured pod on its bracket off the turret side,
		# its tray of charges on top pointed out over the side
		k._add(t, VehicleMounts._bevel(Vector3(0.36, 0.3, 0.62), 0.02), cam, null, Vector3(s * 1.66, 0.52, 0.2))
		k._box(t, Vector3(0.18, 0.12, 0.4), Vector3(s * 1.5, 0.4, 0.2), "gunmetal_w")
		VehicleWeapons.launch_tube(k, t, Vector3(s * 1.72, 0.76, 0.2), 0.08, 0.34, "paint", STOW, null, Vector3(s, 0.3, 0).normalized())
		# the radar panels: one looking forward-out off the cheek, one
		# back-out off the bustle's corner
		for fz: float in [-0.6, 2.2]:
			var out := Vector3(s * 0.85, 0.1, -0.5 if fz < 0.0 else 0.5).normalized()
			VehicleMounts.radar_array(k, t, Vector3(0.32, 0.22, 0.04), Vector3(s * 1.5, 0.86, fz) + out * 0.02, "gunmetal_w", null, VmCsat._face_rot(out, Vector3.UP, true))
			k._box(t, Vector3(0.1, 0.16, 0.1), Vector3(s * 1.42, 0.78, fz), cam, null, Vector3.ZERO, false)
	k._add(t, VehicleMounts._bevel(Vector3(0.3, 0.16, 0.24), 0.015), cam, null, Vector3(-0.4, 0.78, 1.95))
