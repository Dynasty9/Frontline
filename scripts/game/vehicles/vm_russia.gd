class_name VmRussia
extends RefCounted
## Procedural models: the Russian Army's ground vehicles (T-72B3M, T-90M,
## BMP-3, BTR-82A, Tigr-M), fielded by the Rebels once their backers commit
## regular formations. Built to the real vehicles' proportions and layout, but
## with no national insignia or unit badges: only the white tactical numbers
## every Russian crew paints on its turret or hull.
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys unique, "ru_" prefixed).
##
## Hulls are shared where the real vehicles share them: the T-72's (T-72B3M,
## T-90M) and the BTR-80's (VmCore's, under the BTR-82A's turret). The paint
## is the Russian Army's plain protective green (camo_ru), weathered and dusty.

## Every model key this file builds (the Field Manual's model pages list them).
const KEYS: Array[String] = ["t72b3", "t90m", "bmp3", "btr82a", "tigr"]

const CAM := "camo_ru"
const WHEEL_PAINT := Color(0.25, 0.28, 0.19)  # road wheels: the same green, a shade darker
const OLIVE := Color(0.27, 0.3, 0.2)  # ammunition boxes, launchers, kit
const BAG := Color(0.35, 0.35, 0.26)  # tarpaulins and canvas covers
const GUN := Color(0.27, 0.3, 0.2)  # gun barrels and thermal sleeves, painted with the tank
const X90 := Vector3(PI / 2, 0, 0)  # a cylinder lying along Z (barrels)
const Z90 := Vector3(0, 0, PI / 2)  # a cylinder lying along X (shafts, drums)


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"t72b3":
			_t72b3(k, team, rng_seed)
		"t90m":
			_t90m(k, team, rng_seed)
		"bmp3":
			_bmp3(k, team, rng_seed)
		"btr82a":
			_btr82a(k, team, rng_seed)
		"tigr":
			_tigr(k, team, rng_seed)
		_:
			return false
	return true


# --- shared ---------------------------------------------------------------------------

## A road wheel painted with the hull.
static func _rwheel(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float) -> Node3D:
	return VehicleWheels.road(k, p, pos, r, w, "paint", WHEEL_PAINT, 6)


## The tactical number, white on the turret's or hull's flank (three figures:
## battalion, company, vehicle), drawn from the vehicle's seed so two of a
## kind differ and every peer paints the same.
static func _number(rng_seed: int) -> String:
	return VehicleMarkings.tactical_number(rng_seed, VmCsat.TAC)


# --- T-72 hull (T-72B3M, T-90M) ---------------------------------------------------------

## The T-72's hull: the long upper glacis at 68 degrees under its chevron of
## Kontakt-5 (era) or Relikt bricks, the self-entrenching blade folded under
## the nose, six big road wheels a side with three return rollers, the drive
## sprocket at the back, the fenders with their stowage bins (left) and
## external fuel tanks (right), rubber side skirts with armoured panels over
## the front half, the engine deck's grilles, the unditching log and the two
## 200-litre drums on the back. relikt: the T-90M's newer bricks and skirts,
## and a slat cage round the engine compartment. Returns the turret ring's
## centre.
static func _t72_hull(k: VehicleModels, team: int, relikt: bool) -> Vector3:
	var m := k.root
	var c := CAM
	var roof := 1.46
	var hull := [
		VmCsat._sec(-3.48, 1.0, 0.86, 1.06, 0.9, 1.55, 0.95, 1.5, 0.98),
		VmCsat._sec(-3.05, 1.04, 0.42, 1.08, 0.9, 1.6, 1.03, 1.56, 1.12),
		VmCsat._sec(-1.98, 1.04, 0.42, 1.08, 0.9, 1.6, 1.03, 1.56, roof),
		VmCsat._sec(3.3, 1.04, 0.42, 1.08, 0.9, 1.6, 1.03, 1.56, roof),
		VmCsat._sec(3.46, 1.0, 0.58, 1.06, 0.9, 1.58, 1.03, 1.53, 1.34)]
	k._add(m, VmCsat._hull(hull, "ru_t72_hull", 0.045), c, null, Vector3.ZERO)
	# six large road wheels, the idler forward, the sprocket aft, the track's
	# top run on three return rollers (the T-72's own: the T-80's has five)
	VmCsat._running_gear(k, m, 1.37, 0.58, Vector3(-3.16, 0.55, 0.26), Vector3(3.2, 0.58, 0.29),
		[-2.38, -1.48, -0.58, 0.32, 1.22, 2.12], 0.34, false, [-1.93, -0.13, 1.67])
	# the glacis: a chevron of reactive armour boxes, the driver's hatch and
	# periscope at its top behind the splash board, headlight clusters on
	# the corners, tow hooks under the nose
	var gu := Vector3(0, roof - 1.12, 3.05 - 1.98).normalized()
	var gn := Vector3(0, gu.z, -gu.y)
	var g0 := Vector3(0, 1.12, -3.05)
	for s: float in [-1.0, 1.0]:
		if k.wreck:
			for i in 2:
				VmCsat._era(k, m, g0 + gu * (0.32 + i * 0.42) + Vector3(s * 0.58, 0, 0), gn, gu, 1, 1, Vector3(0.9, 0.38, 0.1), s * 0.24, c)
		elif relikt:
			# Relikt: flatter, wider cassettes laid in two even rows across
			# the plate, the notch for the driver's view left open
			VmCsat._era(k, m, g0 + gu * 0.5 + Vector3(s * 0.74, 0, 0), gn, gu, 2, 3, Vector3(0.36, 0.34, 0.09), 0.0, c, Vector2(0.015, 0.02))
		else:
			# Kontakt-5: each arm of the V two rows of three heavy boxes,
			# rising outward from the apex low on the centreline
			var tilt := 0.3
			VmCsat._era(k, m, g0 + gu * (0.34 + 0.62 * sin(tilt)) + Vector3(s * 0.62 * cos(tilt), 0, 0), gn, gu, 2, 3, Vector3(0.32, 0.29, 0.13), -s * tilt, c, Vector2(0.02, 0.02))
		VmCsat._headlight(k, m, Vector3(s * 1.36, 1.2, -3.15))
		VmCsat._tow(k, m, Vector3(s * 0.72, 0.8, -3.42), -1.0)
		# the track guards on their gussets, the front mudguards raked down
		# over the idlers
		VehicleBody.track_guard(k, m, Vector3(s * 1.7, 1.05, 0.0), Vector3(0.24, 0.05, 7.0), s, c, null, 6, 0.0, Vector2(0.3, 0.23))
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.71, 1.097, -2.5), Vector3(s * 1.71, 1.097, 0.9)], 0.022, 0.0, -1, Vector3.UP)
	# the splash board across the glacis under the driver, his hatch and
	# periscope, the dozer blade folded flat under the nose
	VmCsat._onface(k, m, g0 + gu * 1.0, gn, gu, Vector3(0.68, 0.09, 0.07), c)
	VmCsat._hatch(k, m, Vector3(0, roof - 0.04, -1.72), 0.27, c)
	VmCsat._periscope(k, m, Vector3(0, roof + 0.02, -2.02))
	var bu := Vector3(0, 0.86 - 0.42, -3.48 + 3.05).normalized()
	VmCsat._onface(k, m, Vector3(0, 0.62, -3.27), Vector3(0, -bu.z, bu.y), bu, Vector3(2.1, 0.36, 0.06), c)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.12, 0.3), Vector3(s * 0.95, 0.62, -3.22), "gunmetal_w")
	# the side skirts: the front sections armoured (Relikt boxes on the
	# T-90M, plain steel panels with the ERA row on the B3M), rubber behind
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var z := -2.75 + i * 1.08
			if i < (5 if relikt else 3):
				VehicleEquipment.skirt(k, m, Vector3(s * 1.78, 0.82, z), Vector3(0.06, 0.48, 1.04), s, c)
				if not k.wreck:
					VmCsat._era(k, m, Vector3(s * 1.81, 0.8, z), Vector3(s, 0, 0), Vector3.UP, 1, 3 if relikt else 2, Vector3(0.32 if relikt else 0.46, 0.42, 0.08), 0.0, c)
			else:
				VehicleEquipment.skirt(k, m, Vector3(s * 1.78, 0.8, z), Vector3(0.05, 0.5, 1.04), s, "rubber" if k.wreck else c)
				k._box(m, Vector3(0.07, 0.04, 1.04), Vector3(s * 1.79, 1.02, z), "gunmetal_w", null, Vector3.ZERO, false)
		# stowage along the fenders behind the turret: bins left, the
		# external fuel tanks right (crews drain and dump the rearmost first)
		if s < 0.0:
			for i in 3:
				VehicleEquipment.storage(k, m, Vector3(s * 1.66, 1.25, 1.2 + i * 0.66), Vector3(0.26, 0.36, 0.6), c)
		else:
			var rng := VehicleCargo.kit(k, m, Vector3(s * 1.66, 1.27, 1.2), 0x7272)
			var tanks := 3 if rng == null or rng.randf() > 0.25 else 2
			for i in 3:
				if i < tanks:
					VehicleRunningGear.fuel_tank(k, m, Vector3(s * 1.66, 1.27, 1.2 + i * 0.66), Vector3(0.4, 0.4, 0.58), s, "steel" if k.wreck else c, Color(0.33, 0.32, 0.25) if k.wreck else (null as Variant))
				else:
					for dz: float in [-0.18, 0.18]:
						k._box(m, Vector3(0.36, 0.05, 0.04), Vector3(s * 1.66, 1.095, 1.2 + i * 0.66 + dz), "gunmetal_w", null, Vector3.ZERO, false)
		k._team_mark(m, team, Vector3(s * 1.84, 0.82, 1.6), Vector3(0.02, 0.22, 0.7))
	# the engine deck: the radiator grilles across the back, the engine
	# access plates ahead of them, the snorkel's tube stowed across the deck
	k.engine_deck = Vector3(0, roof + 0.05, 2.4)
	VehicleFittings.grille(k, m, Vector3(0, roof + 0.03, 2.75), Vector2(2.4, 0.9), Vector3(-PI / 2, 0, 0), c, null, 7)
	k._box(m, Vector3(1.9, 0.03, 0.85), Vector3(0, roof + 0.012, 1.75), c)
	VehicleDoors.pull(k, m, Vector3(0.6, roof + 0.03, 1.6), Vector3.UP, Vector3.RIGHT, 0.12, 0.006, "gunmetal_w")
	k._cyl(m, 0.1, 0.1, 1.7, Vector3(-0.2, roof + 0.12, 2.18), Z90, c, null, 12)
	# the exhaust on the left flank over the fender, its soot down the hull
	k._box(m, Vector3(0.08, 0.16, 0.5), Vector3(-1.59, 1.2, 1.0), "gunmetal_w")
	VmCore._soot(k, m, Vector3(-1.62, 1.2, 1.0), Vector3.BACK, Vector3.UP, Vector3.LEFT, 1.2, 0.3)
	k.exhaust_at(m, Vector3(-1.64, 1.2, 1.0), Vector3(-1, 0.2, 0.3))
	# the back: the unditching log on its brackets, the two fuel drums on
	# their racks under it, tail lights, tow hooks
	k._cyl(m, 0.13, 0.13, 2.8, Vector3(0, 1.66, 3.36), Z90, "bark")
	VmCore._beam_fittings(k, m, Vector3(0, 1.66, 3.36), 1.4, 0.13, 0.13, [-1.15, 1.15])
	for s: float in [-1.0, 1.0]:
		var drum := Vector3(s * 0.62, 1.18, 3.72)
		# (a crew in five has already lost one: shot through or dumped)
		var rng := VehicleCargo.kit(k, m, drum, 0x200 + int(s))
		if k.wreck or rng == null or rng.randf() > 0.2:
			k._cyl(m, 0.29, 0.29, 0.86, drum, Z90, "paint", OLIVE.darkened(0.08), 16)
			for dx: float in [-0.3, 0.0, 0.3]:
				k._cyl(m, 0.3, 0.3, 0.025, drum + Vector3(dx, 0, 0), Z90, "paint", OLIVE.darkened(0.15), 16, false)
		for dx: float in [-0.32, 0.32]:
			k._box(m, Vector3(0.05, 0.36, 0.42), Vector3(drum.x + dx, 0.98, 3.62), "gunmetal_w")
		VmCsat._taillight(k, m, Vector3(s * 1.38, 1.12, 3.48))
		VmCsat._tow(k, m, Vector3(s * 0.75, 0.78, 3.48), 1.0)
	if relikt and not k.wreck:
		# the slat cage round the engine compartment and the hull's back,
		# against the drones' and the RPGs' shaped charges
		for s: float in [-1.0, 1.0]:
			VmCsat._slats(k, m, Vector3(s * 1.84, 0.62, 2.3), Vector3(s * 1.84, 0.62, 3.55), 0.62, Vector3(s, 0, 0))
		VmCsat._slats(k, m, Vector3(-1.8, 0.62, 3.9), Vector3(1.8, 0.62, 3.9), 0.5, Vector3.BACK)
	return Vector3(0, roof, -0.35)


## The 2A46M-5 125 mm along -z from z0 at height y on the gun cradle p: the
## barrel in its thermal sleeve, the fume extractor two-thirds out, the
## muzzle reference sensor. Returns the muzzle marker.
static func _gun(k: VehicleModels, p: Node3D, y: float, z0: float, length: float) -> Node3D:
	VehicleFittings.barrel(k, p, Vector3(0, y, z0), Vector3(0, y, z0 - length), 0.1, "paint", GUN)
	VehicleFittings.evacuator(k, p, Vector3(0, y, z0 - length * 0.6), 0.15, 0.6, "paint", GUN)
	var mrs := z0 - length + 0.2
	VehicleWeapons.muzzle_sensor(k, p, Vector3(0, y + 0.12, mrs), Vector3(0.06, 0.05, 0.1), Vector3(0, y, mrs), 0.1, "gunmetal_w")
	return k._tip(p, Vector3(0, y, z0 - length - 0.05))


## The gun on its trunnion in the turret t: the mantlet with its canvas
## boot, the cradle that elevates with the barrel, the coax PKT to its right.
static func _main_gun(k: VehicleModels, t: Node3D, y: float, face: float, length: float, mantlet: Vector3) -> void:
	VehicleMounts.mantlet(k, t, mantlet, Vector3(0, y, face + mantlet.z * 0.5), CAM, null, Vector3.ZERO, Vector2(0.1, 0.26))
	var trunnion := Vector3(0, y, face)
	k.gun_mount = k._pivot(t, trunnion)
	var slide := k._pivot(k.gun_mount, -trunnion)
	k.gun_tip = _gun(k, slide, y, face - 0.1, length)
	VehicleWeapons.coax(k, t, Vector3(0.3, y - 0.08, face - 0.05), 0.3, 0.022)
	k.mg_tip = k._tip(t, Vector3(0.3, y - 0.08, face - 0.2))


# --- T-72B3M ---------------------------------------------------------------------------

## T-72B3M (the 2016 upgrade): the T-72B's cast dome turret, its front arc
## under the Kontakt-5 wedges - two big boxes either side of the gun, laid
## back like a horseshoe, and a row of bricks on the roof over them - the
## Sosna-U gunner's sight in its armoured box on the roof forward of the
## gunner's hatch, the commander's cupola with his 12.7 mm, smoke dischargers
## round the front, the spare track links and the stowage boxes round the
## back, the crew's tarpaulin rolled on the turret's back.
static func _t72b3(k: VehicleModels, team: int, rng_seed: int) -> void:
	var c := CAM
	var t := k._pivot(k.root, _t72_hull(k, team, false))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.08, 1.12, 0.1, c, null, 22)
	# the cast dome: rings from the ring's skirt up to the roof plate, wider
	# forward (the armour's cavity) than aft, the roof flattened
	# (the real dome is nearly a flattened hemisphere: full shoulders up to
	# a small flat roof 2.23 m off the ground, not a cone)
	var dome := [[1.24, 1.42, 1.18, 0.04], [1.3, 1.52, 1.26, 0.2], [1.29, 1.5, 1.26, 0.42], [1.2, 1.38, 1.18, 0.6], [1.0, 1.14, 1.04, 0.73], [0.72, 0.8, 0.84, 0.8]]
	var rings: Array = []
	for r: Array in dome:
		rings.append(VmCore._round_ring(r[0], r[1], r[2], r[3], 28, 2.4))
	k._add(t, VehicleModels.solid(rings, "ru_t72_dome", true, 0.0), "cast_" + c, null, Vector3.ZERO)
	_main_gun(k, t, 0.38, -1.44, 5.1, Vector3(0.66, 0.46, 0.3))
	if not k.wreck:
		# Kontakt-5: each cheek a big wedge box laid back off the turret's
		# front, its face sloping up and out, the gun between them
		for s: float in [-1.0, 1.0]:
			var n := Vector3(s * 0.55, 0.42, -0.72).normalized()
			VmCsat._era(k, t, Vector3(s * 0.82, 0.36, -1.32), n, Vector3.UP, 1, 2, Vector3(0.44, 0.44, 0.22), 0.0, c, Vector2(0.03, 0.0))
			# the boxes round the cheek's flank to the smoke dischargers
			var f := Vector3(s * 0.92, 0.12, -0.38).normalized()
			VmCsat._era(k, t, Vector3(s * 1.24, 0.36, -0.88), f, Vector3.UP, 1, 2, Vector3(0.34, 0.42, 0.18), 0.0, c, Vector2(0.03, 0.0))
			# and over the roof's front, square to the cheek
			VmCsat._era(k, t, Vector3(s * 0.66, 0.74, -0.92), Vector3.UP, Vector3(0, 0, -1), 1, 2, Vector3(0.3, 0.34, 0.1), s * 0.5, c, Vector2(0.03, 0.03))
	# the Sosna-U sight's armoured box on the roof, left of the gun, its
	# window doors; the old 1A40 sight's stub beside it
	VehicleMounts.sight(k, t, Vector3(-0.56, 0.98, -0.62), Vector3(0.48, 0.38, 0.52), [Rect2(Vector2(-0.06, 0.04), Vector2(0.16, 0.14)), Rect2(Vector2(0.1, 0.04), Vector2(0.1, 0.1))], c)
	k.periscope = Vector3(-0.56, 1.1, -0.9)
	VehicleMounts.sight(k, t, Vector3(-0.3, 0.86, -0.46), Vector3(0.18, 0.18, 0.2), [Rect2(Vector2(0, 0.02), Vector2(0.1, 0.06))], "gunmetal_w")
	# the gunner's hatch behind the sight, the commander's cupola right
	VmCsat._hatch(k, t, Vector3(-0.5, 0.74, 0.12), 0.27, c)
	VmCsat._cupola_mg(k, t, Vector3(0.52, 0.74, 0.08), c)
	# smoke dischargers: two banks of four on each side of the front, firing
	# forward and out; spare track links and stowage round the back
	for s: float in [-1.0, 1.0]:
		VmCsat._smoke(k, t, Vector3(s * 1.04, 0.56, -0.36), s, 4, 0.75)
		VehicleTracks.spare_links(k, t, Vector3(s * 1.12, 0.34, 0.78), Vector3.BACK, Vector3(s, 0.15, 0.25).normalized(), 3, Vector3(0.17, 0.46, 0.045), 0.19)
		VmCsat._antenna(k, t, Vector3(s * 0.5, 0.78, 0.9), 2.1 if s < 0.0 else 1.6)
	# the stowage box across the turret's back and the snorkel tube beside
	# it, the crew's tarpaulin rolled on top
	VehicleEquipment.storage(k, t, Vector3(0, 0.38, 1.32), Vector3(1.4, 0.42, 0.3), c)
	k._cyl(t, 0.11, 0.11, 1.1, Vector3(0, 0.66, 1.3), Z90, c, null, 12)
	VehicleCloth.roll(k, t, Vector3(0, 0.66, 1.08), 0.13, 1.2, Vector3(0, 0, PI / 2), BAG)
	# the white tactical number on the stowage box at the back and on the
	# dome's flanks (the turret's curve takes it along the stowage box line)
	if team >= 0 and not k.wreck:
		var num := _number(rng_seed)
		for s: float in [-1.0, 1.0]:
			VehicleMarkings.side_number(k, t, num, 0.3, Vector3(s * 1.27, 0.2, 0.75), Vector3(s * 1.3, 0.2, -0.3), Vector3(s * 1.2, 0.55, -0.3), Vector3(s * 1.18, 0.55, 0.75), Vector2(0.5, 0.45), VehicleMarkings.STENCIL_WHITE, "tactical", false)


# --- T-90M -----------------------------------------------------------------------------

## T-90M Proryv-3: the T-90A's welded turret grown a long box bustle that
## holds the ammunition outside the crew compartment, the front arc wrapped in
## Relikt cassettes that meet in a shallow arrowhead over the gun, the
## commander's Kalina panoramic sight on its post at the back right, the
## remote 12.7 mm on his cupola, the gunner's sight box forward left, the
## smoke dischargers along the front, slat armour hung round the bustle.
static func _t90m(k: VehicleModels, team: int, rng_seed: int) -> void:
	var c := CAM
	var t := k._pivot(k.root, _t72_hull(k, team, true))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.08, 1.12, 0.1, c, null, 22)
	# the welded body: a wide flat-sided box over the ring, its front cut
	# back to the mantlet in a blunt wedge
	k._add(t, VmCsat._chamfer_loft("ru_t90_body", [-0.62, -1.5, 0.62, -1.5, 1.32, -1.0, 1.36, 0.9, 1.18, 1.1, -1.18, 1.1, -1.36, 0.9, -1.32, -1.0],
		[-0.54, -1.36, 0.54, -1.36, 1.2, -0.9, 1.24, 0.84, 1.08, 1.02, -1.08, 1.02, -1.24, 0.84, -1.2, -0.9], 0.05, 0.74, 0.05), c, null, Vector3.ZERO)
	# the bustle: the ammunition box hung off the back, a little narrower
	# and lower than the turret, its blow-off panels on the roof
	k._add(t, VmCsat._chamfer_loft("ru_t90_bustle", [-1.08, 0.95, 1.08, 0.95, 1.04, 2.45, -1.04, 2.45], [-1.04, 0.95, 1.04, 0.95, 1.0, 2.4, -1.0, 2.4], 0.16, 0.68, 0.04), c, null, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		VehicleMounts.applique(k, t, Vector3(s * 0.48, 0.695, 1.72), Vector3(0.7, 0.9, 0.03), Vector3(-PI / 2, 0, 0), c, null, Vector2i(3, 3))
	_main_gun(k, t, 0.38, -1.42, 5.2, Vector3(0.7, 0.48, 0.3))
	if not k.wreck:
		# Relikt over the front: a wall of cassettes either side of the
		# mantlet, angled back in plan into a shallow arrowhead, and a row
		# over the roof's front edge
		for s: float in [-1.0, 1.0]:
			var n := Vector3(s * 0.42, 0.12, -0.9).normalized()
			VmCsat._era(k, t, Vector3(s * 0.9, 0.38, -1.38), n, Vector3.UP, 2, 3, Vector3(0.24, 0.26, 0.16), 0.0, c, Vector2(0.015, 0.02))
			VmCsat._era(k, t, Vector3(s * 0.82, 0.76, -1.08), Vector3.UP, Vector3(0, 0, -1), 1, 2, Vector3(0.3, 0.36, 0.09), 0.0, c, Vector2(0.02, 0.02))
			# and down the flanks ahead of the bustle
			VmCsat._era(k, t, Vector3(s * 1.4, 0.38, -0.4), Vector3(s, 0, 0), Vector3.UP, 2, 3, Vector3(0.3, 0.26, 0.12), 0.0, c, Vector2(0.02, 0.02))
	# the gunner's sight box forward left, the commander's cupola and
	# remote 12.7 mm right, the Kalina panoramic sight on its post behind him
	VehicleMounts.sight(k, t, Vector3(-0.62, 0.98, -0.6), Vector3(0.46, 0.36, 0.5), [Rect2(Vector2(-0.05, 0.03), Vector2(0.16, 0.14)), Rect2(Vector2(0.1, 0.03), Vector2(0.1, 0.1))], c)
	k.periscope = Vector3(-0.62, 1.1, -0.86)
	VmCsat._hatch(k, t, Vector3(-0.52, 0.74, 0.25), 0.27, c)
	VmCsat._cupola_mg(k, t, Vector3(0.55, 0.74, 0.0), c)
	k._cyl(t, 0.09, 0.11, 0.34, Vector3(0.95, 0.9, 0.55), Vector3.ZERO, "gunmetal_w", null, 12)
	VehicleMounts.sight(k, t, Vector3(0.95, 1.22, 0.55), Vector3(0.36, 0.32, 0.36), [Rect2(Vector2(-0.06, 0.02), Vector2(0.12, 0.12)), Rect2(Vector2(0.09, 0.02), Vector2(0.08, 0.08))], c)
	# smoke dischargers along the front corners, antennas and the wind
	# sensor at the back of the bustle, slat armour round it
	for s: float in [-1.0, 1.0]:
		VmCsat._smoke(k, t, Vector3(s * 1.14, 0.84, -0.7), s, 4, 0.9)
		VmCsat._antenna(k, t, Vector3(s * 0.85, 0.68, 2.25), 2.1 if s < 0.0 else 1.5)
		if not k.wreck:
			VmCsat._slats(k, t, Vector3(s * 1.2, 0.08, 1.0), Vector3(s * 1.2, 0.08, 2.5), 0.62, Vector3(s, 0, 0))
	if not k.wreck:
		VmCsat._slats(k, t, Vector3(-1.16, 0.08, 2.62), Vector3(1.16, 0.08, 2.62), 0.62, Vector3.BACK)
	VehicleMounts.mast_segment(k, t, Vector3(0.0, 0.85, 2.15), 0.3, 0.015, "gunmetal_w", null)
	VehicleCloth.roll(k, t, Vector3(0, 0.82, 1.15), 0.13, 1.3, Vector3(0, 0, PI / 2), BAG)
	if team >= 0 and not k.wreck:
		var num := _number(rng_seed)
		VehicleMarkings.side_number(k, t, num, 0.32, Vector3(1.04, 0.2, 2.4), Vector3(1.08, 0.2, 0.95), Vector3(1.04, 0.66, 0.95), Vector3(1.0, 0.66, 2.4), Vector2(0.5, 0.5))


# --- BMP-3 -----------------------------------------------------------------------------

## BMP-3: the long, low, wide hull with the engine at the back under the
## troop compartment's roof, the flat upper glacis with the folded trim vane
## and the bow machine guns' ball mounts in its corners, six small road
## wheels a side under rubber skirts, the troops' doors in the back with the
## roof hatches over them; the compact two-man turret with its three guns on
## one mount - the 100 mm 2A70 that also fires guided missiles, the 30 mm
## 2A72 to its right and the coax PKT - and the gunner's sight box.
static func _bmp3(k: VehicleModels, team: int, rng_seed: int) -> void:
	var m := k.root
	var c := CAM
	var roof := 1.68
	var hull := [
		VmCsat._sec(-3.58, 1.02, 0.8, 1.1, 0.86, 1.5, 0.88, 1.42, 0.92),
		VmCsat._sec(-3.12, 1.06, 0.42, 1.12, 0.86, 1.56, 0.98, 1.48, 1.24),
		VmCsat._sec(-1.9, 1.06, 0.42, 1.12, 0.86, 1.56, 0.98, 1.5, roof),
		VmCsat._sec(3.4, 1.06, 0.42, 1.12, 0.86, 1.56, 0.98, 1.5, roof),
		VmCsat._sec(3.56, 1.02, 0.55, 1.1, 0.86, 1.54, 0.98, 1.46, roof - 0.04)]
	k._add(m, VmCsat._hull(hull, "ru_bmp3_hull", 0.04), c, null, Vector3.ZERO)
	# six small road wheels with the idler forward and the sprocket aft,
	# four return rollers
	VmCsat._running_gear(k, m, 1.3, 0.38, Vector3(-3.12, 0.5, 0.24), Vector3(3.15, 0.55, 0.27),
		[-2.35, -1.45, -0.55, 0.35, 1.25, 2.15], 0.3, false, [-2.0, -0.6, 0.8, 2.0])
	# the glacis: the trim vane folded flat on it, the bow guns' ball mounts
	# in its corners, the driver's hatch and periscopes on the centreline
	var gu := Vector3(0, roof - 1.24, 3.12 - 1.9).normalized()
	var gn := Vector3(0, gu.z, -gu.y)
	var g0 := Vector3(0, 1.24, -3.12)
	VehicleMounts.trim_vane(k, m, g0 + gu * 0.12 + gn * 0.02, g0 + gu * 0.72 + gn * 0.02, 2.2, 0.05, gn, c)
	for s: float in [-1.0, 1.0]:
		var ball := g0 + gu * 0.95 + Vector3(s * 1.15, 0, 0)
		k._add(m, Res.sphere(0.12, 10), c, null, ball)
		k._cyl(m, 0.022, 0.022, 0.32, ball + gn * 0.05 + Vector3(0, 0, -0.14), X90, "gunmetal_w", null, 8, false)
		VmCsat._headlight(k, m, Vector3(s * 1.3, 1.08, -3.4))
		VmCsat._tow(k, m, Vector3(s * 0.7, 0.72, -3.5), -1.0)
		VehicleBody.track_guard(k, m, Vector3(s * 1.52, 0.99, 0.0), Vector3(0.12, 0.04, 6.9), s, c)
	VmCsat._hatch(k, m, Vector3(0, roof - 0.05, -1.62), 0.26, c)
	for i in 3:
		VmCsat._periscope(k, m, Vector3(-0.28 + i * 0.28, roof + 0.01, -1.92), (i - 1) * 0.35)
	# the rubber side skirts painted with the hull, a seam between sections
	for s: float in [-1.0, 1.0]:
		for i in 5:
			var z := -2.45 + i * 1.2
			VehicleEquipment.skirt(k, m, Vector3(s * 1.57, 0.72, z), Vector3(0.04, 0.48, 1.18), s, "rubber" if k.wreck else c)
		# firing ports along the hull side, the stowage box over the exhaust
		for z: float in [0.2, 1.0, 1.8]:
			k._cyl(m, 0.04, 0.06, 0.05, Vector3(s * 1.5, 1.32, z), Vector3(0, 0, s * PI / 2), "gunmetal_w", null, 8, false)
		VehicleEquipment.storage(k, m, Vector3(s * 1.44, 1.12, 2.6), Vector3(0.18, 0.26, 0.9), c)
		k._team_mark(m, team, Vector3(s * 1.52, 1.2, -1.6), Vector3(0.02, 0.2, 0.6))
		if team >= 0 and not k.wreck:
			VehicleMarkings.side_number(k, m, _number(rng_seed), 0.26, Vector3(s * 1.49, 1.04, -0.2), Vector3(s * 1.49, 1.04, -1.2), Vector3(s * 1.5, 1.5, -1.2), Vector3(s * 1.5, 1.5, -0.2), Vector2(0.5, 0.45), VehicleMarkings.STENCIL_WHITE, "tactical", false)
	# the roof aft: the engine's access covers between the troops' long roof
	# hatches, the air intakes on each side, the troops' rear doors
	for s: float in [-1.0, 1.0]:
		VehicleFittings.panel_hatch(k, m, Vector3(s * 0.62, roof + 0.025, 2.35), Vector3(0.62, 0.05, 1.3), c, null, s)
		VehicleFittings.grille(k, m, Vector3(s * 1.2, roof + 0.03, 1.2), Vector2(0.36, 0.9), Vector3(-PI / 2, 0, 0), c, null, 5)
		VehicleDoors.leaf(k, m, Vector3(0.62, 0.86, 0.06), Vector3(s * 0.4, 1.12, 3.58), c, null, Vector3.ZERO, 2)
		VmCsat._taillight(k, m, Vector3(s * 1.3, 1.38, 3.58))
		VmCsat._tow(k, m, Vector3(s * 0.95, 0.72, 3.58), 1.0)
	k._box(m, Vector3(0.24, 0.03, 1.3), Vector3(0, roof + 0.015, 2.35), c)
	k.engine_deck = Vector3(0, roof + 0.05, 2.3)
	VmCore._soot(k, m, Vector3(1.5, 1.0, 3.3), Vector3.BACK, Vector3.UP, Vector3.RIGHT, 0.5, 0.25)
	k.exhaust_at(m, Vector3(1.53, 1.0, 3.3), Vector3(1, 0, 0.3))
	VmCore.roof_kit(k, m, Vector3(0, roof, 0.95), PI / 2, Vector2(0.4, 1.0), 0, BAG)
	VmCsat._antenna(k, m, Vector3(-1.1, roof, 0.3), 2.0)
	# --- the turret: low and compact, the front plates folded into a wedge
	# round the three guns
	var t := k._pivot(m, Vector3(0, roof, -0.6))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0), 0.92, 0.95, 0.08, c, null, 22)
	k._add(t, VmCsat._chamfer_loft("ru_bmp3_tur", [-0.7, -1.02, 0.7, -1.02, 1.08, -0.5, 1.08, 0.72, 0.82, 0.95, -0.82, 0.95, -1.08, 0.72, -1.08, -0.5],
		[-0.48, -0.78, 0.48, -0.78, 0.84, -0.36, 0.86, 0.62, 0.64, 0.82, -0.64, 0.82, -0.86, 0.62, -0.84, -0.36], 0.04, 0.6, 0.04), c, null, Vector3.ZERO)
	# the three guns on one cradle: the 100 mm in the middle, the 30 mm
	# right of it, the PKT further right
	var gy := 0.34
	VehicleMounts.mantlet(k, t, Vector3(0.9, 0.36, 0.24), Vector3(0.12, gy, -0.98), c, null, Vector3.ZERO, Vector2(0.08, 0.2))
	k.gun_mount = k._pivot(t, Vector3(0, gy, -1.0))
	var slide := k._pivot(k.gun_mount, Vector3(0, -gy, 1.0))
	# the 100 mm's tube runs out of a thick armoured sleeve that covers its
	# first metre past the mantlet, and swells to the bore evacuator's
	# collar near the muzzle
	VehicleFittings.barrel(k, slide, Vector3(0, gy, -1.08), Vector3(0, gy, -3.12), 0.09, "paint", GUN)
	k._cyl(slide, 0.13, 0.14, 0.9, Vector3(0, gy, -1.5), X90, "paint", GUN, 18)
	k._cyl(slide, 0.115, 0.115, 0.34, Vector3(0, gy, -2.9), X90, "paint", GUN, 16)
	k.gun_tip = k._tip(slide, Vector3(0, gy, -3.14))
	var ac := VehicleWeapons.autocannon(k, t, Vector3(0.36, gy, -1.08), Vector3(0.36, gy, -3.3), Vector2(0.085, 0.8), Vector2(0.04, 0.035), Vector2(0.055, 0.12), "paint", GUN, 1)
	k.mg_tip = k._tip(t, ac)
	VehicleWeapons.coax(k, t, Vector3(0.6, gy - 0.04, -1.08), 0.3, 0.022)
	# the gunner's sight box on the left of the roof, the commander's sight
	# right, two hatches, smoke dischargers either side
	VehicleMounts.sight(k, t, Vector3(-0.42, 0.78, -0.42), Vector3(0.36, 0.3, 0.42), [Rect2(Vector2(0, 0.03), Vector2(0.2, 0.12))], c)
	VehicleMounts.sight(k, t, Vector3(0.48, 0.72, -0.2), Vector3(0.26, 0.22, 0.3), [Rect2(Vector2(0, 0.02), Vector2(0.14, 0.09))], c)
	VmCsat._hatch(k, t, Vector3(-0.38, 0.54, 0.32), 0.24, c)
	VmCsat._hatch(k, t, Vector3(0.4, 0.54, 0.3), 0.24, c)
	for s: float in [-1.0, 1.0]:
		VmCsat._smoke(k, t, Vector3(s * 0.96, 0.42, 0.25), s, 3, 1.2)
		VmCsat._antenna(k, t, Vector3(s * 0.55, 0.6, 0.72), 1.8)


# --- BTR-82A ---------------------------------------------------------------------------

## BTR-82A: the BTR-80's eight-wheeled hull (VmCore builds it) under the
## BPPU turret - wider and taller than the old cone, its front a flat plate
## with the 30 mm 2A72 and the coax PKT, the gunner's day/night sight box on
## the left of the roof, the stabiliser's box on the back - and the spall
## liner's extra bolts round the troop compartment's sides.
static func _btr82a(k: VehicleModels, team: int, rng_seed: int) -> void:
	VmCore._btr80(k, team, rng_seed, false, CAM)
	var c := CAM
	var t := k._pivot(k.root, Vector3(0, 2.05, -1.15))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0), 0.72, 0.75, 0.08, "gunmetal_w", null, 20)
	k._add(t, VmCsat._chamfer_loft("ru_btr82_tur", [-0.5, -0.66, 0.5, -0.66, 0.72, -0.4, 0.72, 0.5, 0.54, 0.72, -0.54, 0.72, -0.72, 0.5, -0.72, -0.4],
		[-0.4, -0.52, 0.4, -0.52, 0.6, -0.3, 0.6, 0.44, 0.44, 0.62, -0.44, 0.62, -0.6, 0.44, -0.6, -0.3], 0.04, 0.56, 0.03), c, null, Vector3.ZERO)
	var gy := 0.32
	VehicleMounts.mantlet(k, t, Vector3(0.46, 0.3, 0.22), Vector3(0, gy, -0.7), c, null, Vector3.ZERO, Vector2(0.06, 0.16))
	var ac := VehicleWeapons.autocannon(k, t, Vector3(0, gy, -0.78), Vector3(0, gy, -2.95), Vector2(0.07, 0.62), Vector2(0.04, 0.035), Vector2(0.055, 0.12), "paint", GUN, 1)
	k.mg_tip = k._tip(t, ac)
	VehicleWeapons.coax(k, t, Vector3(0.22, gy - 0.04, -0.74), 0.3, 0.02)
	# the gunner's TKN-4GA-style sight in its box on the left, his hatch, the
	# commander's periscope on the right
	VehicleMounts.sight(k, t, Vector3(-0.32, 0.72, -0.3), Vector3(0.28, 0.26, 0.34), [Rect2(Vector2(-0.04, 0.03), Vector2(0.1, 0.09)), Rect2(Vector2(0.07, 0.03), Vector2(0.07, 0.07))], c)
	VmCsat._periscope(k, t, Vector3(0.28, 0.58, -0.2))
	VehicleFittings.hatch(k, t, Vector3(0.1, 0.58, 0.22), 0.22, c, null, 1.0, 0.04)
	# smoke dischargers in a row across the back, the stabiliser box behind
	var tubes := []
	for i in 6:
		var a := (i - 2.5) * 0.3
		tubes.append(Transform3D(Basis.from_euler(Vector3(-0.6, a, 0)), Vector3(sin(a) * 0.62, 0.46, cos(a) * 0.62)))
	VehicleFittings.smoke_bank(k, t, Vector3(0, 0.34, 0.64), Vector3(1.0, 0.06, 0.14), Vector3.ZERO, tubes, 0.045, 0.24)
	k._box(t, Vector3(0.5, 0.22, 0.16), Vector3(0, 0.22, 0.78), c)


# --- Tigr-M ----------------------------------------------------------------------------

## GAZ Tigr-M: the armoured 4x4 - a tall, square, slab-sided body on a
## truck chassis, the long sloping bonnet over the engine with its vertical
## grille bars between the headlights, the flat two-pane windscreen, small
## thick side windows with firing ports, the rear door with the spare wheel
## beside it, and on the roof the gunner's hatch with a 12.7 mm Kord behind a
## shield (or a remote station on the newer ones).
static func _tigr(k: VehicleModels, team: int, rng_seed: int) -> void:
	var m := k.root
	var c := CAM
	var wr := 0.57
	var fz := -1.62
	var rz := 1.98
	var roof := 2.38
	var glass := VmCsat.ARMOR_GLASS
	# --- the chassis: frame rails, the axles, the wheels
	k._box(m, Vector3(1.1, 0.22, 5.2), Vector3(0, 0.78, 0.1), "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		for z: float in [fz, rz]:
			k._wheel(m, Vector3(s * 0.98, wr, z), wr, 0.42)
			VehicleRunningGear.wishbone(k, m, Vector3(s * 0.3, 0.46, z), Vector3(s * 0.8, 0.52, z), Vector3(s * 0.32, 0.84, z - 0.04), Vector3(s * 0.78, 0.8, z - 0.04), Vector2(0.15, 0.07), Vector2(0.13, 0.07), Vector3(s * 0.45, 1.1, z + 0.22), Vector3(s * 0.66, 0.6, z + 0.22), 0.07)
	# --- the body: a square box lofted from the sills to the roof, the
	# upper sides leaning in a little, the bonnet stepping down in front
	var lo := [-1.18, -1.0, 1.18, -1.0, 1.2, 2.72, -1.2, 2.72]
	var mid := [-1.2, -0.98, 1.2, -0.98, 1.22, 2.72, -1.22, 2.72]
	var top := [-1.08, -0.72, 1.08, -0.72, 1.1, 2.64, -1.1, 2.64]
	var body := VmCore._rings([lo, mid, top], [0.98, 1.62, roof])
	k._add(m, VehicleModels.solid(body, "ru_tigr_body", false, 0.03), c, null, Vector3.ZERO)
	# the bonnet: sloping down to the grille, the wings over the front wheels
	var bon := [-2.86, 0.98, -1.0, 0.98, -1.0, 1.72, -2.3, 1.58, -2.88, 1.36]
	k._add(m, VehicleModels.extrude_x("ru_tigr_bonnet", bon, -1.0, 1.0, 0.04), c, null, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("ru_tigr_wing", [-2.82, 1.1, -1.0, 1.1, -1.0, 1.66, -2.3, 1.52, -2.84, 1.32], -0.16, 0.16, 0.025), c, null, Vector3(s * 1.08, 0, 0))
		VehicleBody.fender(k, m, Vector3(s * 1.08, 1.12, fz), Vector3(0.36, 0.05, 1.3), s, "gunmetal_w")
		VehicleBody.fender(k, m, Vector3(s * 1.08, 1.12, rz), Vector3(0.36, 0.05, 1.3), s, "gunmetal_w")
		VehicleFittings.mudflap(k, m, Vector3(s * 1.0, 0.9, -0.92), Vector2(0.36, 0.44))
		VehicleFittings.mudflap(k, m, Vector3(s * 1.0, 0.9, 2.72), Vector2(0.36, 0.44))
		# the headlights in the grille's ends, the indicators over them
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.8, 1.3, -2.9), Vector3(0.28, 0.16, 0.08), -1.0, [Rect2(Vector2(0, 0), Vector2(0.18, 0.11))])
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.8, 1.44, -2.86), Vector2(0.12, 0.04), Color(0.55, 0.36, 0.08), -1.0)
		VmCsat._tow(k, m, Vector3(s * 0.6, 0.9, -3.0), -1.0)
	# the grille's vertical bars between the lights, the bumper and winch
	for i in 9:
		k._box(m, Vector3(0.05, 0.34, 0.06), Vector3(-0.44 + i * 0.11, 1.24, -2.91), c, null, Vector3.ZERO, false)
	k._box(m, Vector3(1.0, 0.36, 0.03), Vector3(0, 1.24, -2.88), "plain_dark")
	VehicleMounts.bumper(k, m, Vector3(2.2, 0.26, 0.22), Vector3(0, 0.95, -2.98), c)
	VehicleEquipment.winch(k, m, Vector3(0, 0.95, -3.1), Vector3(0.56, 0.18, 0.12))
	# --- the cab: the flat two-pane windscreen in its frame, the side windows
	# with their firing ports, the doors' seams, handles and hinges
	for s: float in [-1.0, 1.0]:
		VehicleMaterials.glaze(k, VmNato._zy(k, m, s * 0.5, 0.82, Vector2(-0.98, 1.74), Vector2(-0.76, 2.22), 0.05, 0.0, "glass", glass, false), "armor_glass", glass)
		VmNato._zy(k, m, s * 0.5, 0.94, Vector2(-1.0, 1.7), Vector2(-0.74, 2.27), 0.03, -0.01, c, null, false)
		for wz: float in [-0.25, 0.85, 1.9]:
			VmNato._xy(k, m, s, wz, 0.66, Vector2(1.22, 1.72), Vector2(1.13, 2.18), 0.06, 0.0, c)
			VehicleMaterials.glaze(k, VmNato._xy(k, m, s, wz, 0.54, Vector2(1.22, 1.76), Vector2(1.14, 2.14), 0.03, 0.04, "glass", glass, false), "armor_glass", glass)
			k._cyl(m, 0.035, 0.045, 0.04, Vector3(s * 1.225, 1.62, wz + 0.22), Vector3(0, 0, s * PI / 2), "gunmetal_w", null, 8, false)
		for dz: float in [-0.88, 0.32, 1.4]:
			VehicleBody.seam(k, m, [Vector3(s * 1.205, 1.0, dz), Vector3(s * 1.222, 1.62, dz), Vector3(s * 1.105, roof - 0.02, dz)])
		VehicleFrames.step(k, m, Vector3(s * 1.2, 0.92, -0.25), Vector2(0.24, 0.5))
		VehicleFittings.mirror(k, m, Vector3(s * 1.46, 2.0, -0.94), Vector2(0.2, 0.3), -s * 0.3, [Vector3(s * 1.2, 2.04, -0.76)])
		k._team_mark(m, team, Vector3(s * 1.225, 1.3, 1.3), Vector3(0.02, 0.2, 0.5))
		if team >= 0 and not k.wreck:
			VehicleMarkings.side_number(k, m, _number(rng_seed), 0.22, Vector3(s * 1.205, 1.1, 0.25), Vector3(s * 1.205, 1.1, -0.75), Vector3(s * 1.215, 1.5, -0.75), Vector3(s * 1.215, 1.5, 0.25), Vector2(0.5, 0.5), VehicleMarkings.STENCIL_WHITE, "tactical", false)
	# the back: the door with its window, the spare wheel on its carrier,
	# lights and the tow pintle
	VehicleDoors.leaf(k, m, Vector3(0.9, 1.1, 0.05), Vector3(0.25, 1.65, 2.74), c, null, Vector3.ZERO, 2)
	VehicleMaterials.glaze(k, VehicleGlazing.rectangle(k, m, Vector2(0.4, 0.3), Vector3(0.25, 2.0, 2.77), Vector3.ZERO, false, glass, 0.03), "armor_glass", glass)
	VmNato._spare(k, m, Vector3(-0.72, 1.6, 2.98), 0.55, 0.38, Vector3(PI / 2, 0, 0), Vector3(-0.72, 1.6, 2.74))
	for s: float in [-1.0, 1.0]:
		VmCsat._taillight(k, m, Vector3(s * 1.02, 1.2, 2.74))
	VehicleMounts.hitch(k, m, Vector3(0, 0.85, 2.82), Vector3(0.16, 0.14, 0.18))
	# --- the roof: the rack and antennas, and the gunner's station: a ring
	# with the Kord on its pivot behind a three-sided shield
	VehicleCargo.roof_rack(k, m, Vector3(0, roof, 1.6), Vector3(1.8, 0.045, 1.6))
	VmCsat._antenna(k, m, Vector3(-0.9, roof, 2.3), 1.6)
	VmCsat._antenna(k, m, Vector3(0.9, roof, 2.3), 1.2)
	var t := k._pivot(m, Vector3(0, roof, 0.25))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 0.5, 0.54, 0.1, c, null, 18)
	for s: float in [-1.0, 0.0, 1.0]:
		var a := s * 0.85
		var n := Vector3(sin(a), 0, -cos(a))
		var at := n * 0.52 + Vector3(0, 0.42, 0)
		VmCsat._onface(k, t, at, n, Vector3.UP, Vector3(0.62 if s == 0.0 else 0.46, 0.56, 0.03), c, null, 0.0)
	var g := k._pivot(t, Vector3(0, 0.62, -0.2))
	VmCsat._kord(k, g, 1.4, 1.0, 1.0)
	VehicleFittings.ammo_can(k, g, Vector3(0.2, -0.04, 0.04), OLIVE, Vector3.ZERO, Vector3(0.14, 0.22, 0.36))
	k.gun_assembly(g, Vector3(0, 0, -1.4))
	k.mg_tip = k._tip(t, Vector3(0, 0.62, -1.62))
	k.roof_gun = Vector3(0, 0.62, -0.2)
