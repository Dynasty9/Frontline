class_name VmTempest
extends RefCounted
## Tempest: KamAZ-63968 Typhoon-K: one of VmCsat's models (VmCsat.build picks it by key).
## Conventions and shared parts as in VmCsat.


const CANVAS_TAN := Color(0.47, 0.42, 0.31)  # on canvas_white: tints above the preset's base would clip


## Typhoon-K cab and chassis: the armoured cab-over with its two big flat
## windscreen panes, thick side windows and doors, the massive bumper with the
## headlights, a ladder of steps, mirrors on long arms; the frame, the fuel
## tank and the exhaust stack behind the cab, six wheels (one axle at the
## front, two at the back). The mission module goes on from z = -2.1.
static func _typhoon(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := VmCsat.CAM
	k._box(m, Vector3(0.95, 0.28, 8.4), Vector3(0, 0.96, 0.05), "gunmetal_w")
	var cab := [
		VmCsat._sec(-4.45, 0.86, 1.32, 1.04, 1.38, 1.08, 2.0, 1.03, 2.05),
		VmCsat._sec(-4.15, 1.04, 1.3, 1.24, 1.36, 1.27, 2.1, 1.27, 2.1),
		VmCsat._sec(-2.32, 1.04, 1.3, 1.24, 1.36, 1.27, 2.1, 1.27, 2.1),
		VmCsat._sec(-2.24, 1.0, 1.34, 1.2, 1.4, 1.23, 2.1, 1.23, 2.1)]
	k._add(m, VmCsat._hull(cab, "csat_typh_open_cab", 0.04, 0.03, 0.0), c, null, Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		VehicleDoors.rectangle(k, m, Vector3(side * 1.275, 1.75, -3.24), Vector2(1.30, 0.44), Vector3(0, side * PI / 2, 0), c)
	VehicleCab.upper(k, Vector2(1.27, 1.14), Vector2(2.1, 3.12), Vector2(-4.44, -4.15), -2.27, c)
	# the bumper block under the cab's nose
	k._add(m, VehicleModels.loft("csat_typh_bump", [-1.18, -4.6, 1.18, -4.6, 1.18, -3.75, -1.18, -3.75], [-1.22, -4.66, 1.22, -4.66, 1.22, -3.72, -1.22, -3.72], 0.72, 1.34, 0.03), c, null, Vector3.ZERO)
	# the windscreen: two big flat panes, a pillar between them
	var wu := Vector3(0, 1.07, 0.3).normalized()
	var wn := Vector3(0, 0.3, -1.07).normalized()
	VmCsat._onface(k, m, Vector3(0, 2.6, -4.3), wn, wu, Vector3(0.12, 1.0, 0.04), c)
	VmCsat._onface(k, m, Vector3(0, 3.06, -4.18), wn, wu, Vector3(2.1, 0.1, 0.06), c)
	# a wiper parked along the foot of each pane, its spindle by the outer
	# pillar (the panes lie in the cab's front face, 2.1 m up at -4.44 to
	# 3.12 m at -4.15)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.wiper(k, m, Vector3(s * 1.01, 2.161, -4.423) + wn * 0.004, Vector3(s * 0.622, 2.304, -4.382) + wn * 0.014, Vector3.RIGHT, wn, 0.62)
	# the grille on the cab front, headlights and tow hooks in the bumper
	VehicleFittings.grille(k, m, Vector3(0, 1.7, -4.51), Vector2(1.5, 0.48), Vector3(0, PI, 0), c, null, 5)
	for s: float in [-1.0, 1.0]:
		VmCsat._headlight(k, m, Vector3(s * 0.88, 1.18, -4.68))
		VmCsat._tow(k, m, Vector3(s * 0.45, 0.8, -4.65), -1.0)
		# the step ladder under the door, behind the front wheel
		VehicleFrames.ladder(k, m, Vector3(s * 1.1, 0.62, -2.32), 0.3, 0.33, 2, 0.3, Vector3(0, -s * PI / 2, 0))
		# mirrors on long arms
		VehicleFittings.mirror(k, m, Vector3(s * 1.55, 2.5, -4.2), Vector2(0.22, 0.42), -s * 0.3, [Vector3(s * 1.2, 2.5, -4.25)])
		# the front wheel under its faceted arch, the rear tandem
		VmCsat._arch(k, m, s * 1.13, -3.05, 0.64, 0.26, 1.34, VmCsat.CAM, 0.85)
		k._wheel(m, Vector3(s * 1.0, 0.62, -3.05), 0.62, 0.48)
		k._wheel(m, Vector3(s * 1.0, 0.62, 1.55), 0.62, 0.48)
		k._wheel(m, Vector3(s * 1.0, 0.62, 3.0), 0.62, 0.48)
		VehicleFittings.mudflap(k, m, Vector3(s * 1.0, 0.5, 3.75), Vector2(0.5, 0.42))
		# the rear tandem's mudguard
		VehicleBody.fender(k, m, Vector3(s * 1.0, 1.35, 2.28), Vector3(0.56, 0.05, 2.4), s, "gunmetal_w")
		VmCsat._taillight(k, m, Vector3(s * 0.95, 0.98, 4.48))
	# fuel tank and battery box on the frame, the exhaust stack behind the cab
	VehicleRunningGear.fuel_tank(k, m, Vector3(0.95, 0.95, -1.2), Vector3(0.5, 0.52, 1.4), 1.0, "paint", Color(0.32, 0.31, 0.25), false)
	VehicleEquipment.storage(k, m, Vector3(-0.95, 0.95, -1.5), Vector3(0.5, 0.45, 0.8), "gunmetal_w")
	VehicleFittings.exhaust(k, m, Vector3(1.05, 1.3, -2.18), Vector3.UP, 1.95, 0.06)
	# the rear underrun bar
	VehicleMounts.bumper(k, m, Vector3(2.2, 0.14, 0.14), Vector3(0, 0.75, 4.45), "paint", Color(0.3, 0.29, 0.25))
	# roof: hatch, antennas, a twin work light facing forward
	VmCsat._hatch(k, m, Vector3(0.3, 3.13, -3.0), 0.3)
	VmCsat._antenna(k, m, Vector3(-0.85, 3.12, -2.5), 2.0)
	VehicleFittings.light_bar(k, m, Vector3(-0.6, 3.18, -3.95), Vector3(0.3, 0.12, 0.12), [Color.WHITE, Color.WHITE], "work", Vector3.ZERO, -1.0, "gunmetal_w", null)
	k._team_mark(m, team, Vector3(0.0, 3.145, -3.7), Vector3(0.6, 0.02, 0.4))
	# (no air-recognition panel on the cab roof: even folded and faded it was
	# the loudest patch on the truck from the battle camera, a pink or orange
	# tile; a truck's crew keeps its panel in the cab)
	# the crew's own kit beside the hatch on the roof's right, where the man
	# in it can reach down for it (one hatch on a bare plate read as nothing
	# from above)
	VmCore.roof_kit(k, m, Vector3(0.88, 3.12, -3.15), 0.0, Vector2(0.3, 0.8), 3, Color(0.4, 0.38, 0.29))


## Tempest: the Typhoon-K with its mission module. `kind`: "" (troops under a
## canvas cover over armoured sides), "ammo" (crates and a loading crane),
## "repair" (a workshop body and a crane), "medical" (an armoured ambulance
## body) or "fuel" (a tank).
static func build(k: VehicleModels, team: int, kind: String) -> void:
	var m := k.root
	var c := VmCsat.CAM
	_typhoon(k, team)
	match kind:
		"cram":
			# the bare bed, the gun mount bolted down over the tandem
			_tempest_flatbed(k, 0.0, false)
			VmCsat.cram_mount(k, Vector3(0, 1.52, 1.3), c, true)
		"ammo":
			_tempest_flatbed(k, 0.4)
			# long missile crates stacked three high forward, rows of ammunition
			# boxes behind them, each stack on its pallet and strapped down, cans
			# at the tail. Shorter stacked cases preserve the clearance below the
			# folded boom. The last row, under the boom's head and its hook
			# block, is a layer of shorter cases, so a tarp lashed over it
			# clears the hook (at the full height the boom's end ran into it).
			for x: float in [-0.54, 0.54]:
				VehicleCargo.crate_stack(k, m, Vector3(x, 1.51, -0.55), Vector3(1.0, 0.93, 1.9), Vector3i(1, 3, 1), "paint", VmCsat.OLIVE, 0.1, [-0.55, 0.55], -0.08)
			for z: float in [0.95, 1.83, 2.71]:
				var high := 0.92 if z < 2.5 or k.wreck else 0.8
				VehicleCargo.crate_stack(k, m, Vector3(0, 1.51, z), Vector3(2.1, high, 0.8), Vector3i(3, 2, 1), "paint", VmCsat.OLIVE.darkened(0.06), 0.1, [0.0], -0.12)
			for j in 4:
				k._box(m, Vector3(0.4, 0.3, 0.55), Vector3((j - 1.5) * 0.5, 1.66, 3.8), "paint", Color(0.27, 0.29, 0.21))
			# the loading crane behind the cab on its king post, its boom folded
			# back over the load, the extension run out to the hook at its end
			var cc := Color(0.5, 0.45, 0.32)
			VehicleMounts.crane(k, m, Vector3(0.75, 1.495, -1.78), Vector3(0.75, 2.6, -1.65), Vector3(0.75, 2.6, 1.65), Vector2(0.2, 0.2), "paint", cc, Vector3.ZERO, Vector3(0.17, 0.21, 0.95), Vector3(0.36, 0.26, 0.42), [], Vector3(0.75, 2.46, 2.8), Vector3(0.75, 2.6, 2.8))
			VehicleMounts.boom_box(k, m, Vector3(0.14, 0.14, 1.2), Vector3(0.75, 2.6, 2.2), "paint", cc.darkened(0.15))
		"repair":
			_tempest_flatbed(k, 0.0)
			_tempest_box(k, -2.05, 2.15, 3.05, "csat_typh_shop")
			for s: float in [-1.0, 1.0]:
				# roller shutters on the sides, toolboxes under the body
				VehicleCargo.roller_shutter(k, m, Vector3(s * 1.25, 2.25, -0.95), Vector2(1.6, 1.15), Vector3(s, 0, 0), VmCsat.CAM, null, 8)
				VehicleCargo.roller_shutter(k, m, Vector3(s * 1.25, 2.25, 1.05), Vector2(1.4, 1.15), Vector3(s, 0, 0), VmCsat.CAM)
				VehicleEquipment.storage(k, m, Vector3(s * 1.05, 1.1, 0.0), Vector3(1.1, 0.36, 0.42), "steel", Color(0.32, 0.31, 0.25), _locker(s))
			# the workshop's back door onto the platform, hinged on its right; its
			# sill clears the body's bottom rail
			VehicleCargo.body_door(k, m, Vector3(-0.3, 2.215, 2.15), Vector2(0.9, 1.27), Vector3.BACK, 1, c)
			# the crane on the open platform behind on its king post, its boom
			# luffed down along the roof onto its rest, the hook block at its head
			VehicleMounts.crane(k, m, Vector3(0.6, 1.495, 3.3), Vector3(0.6, 3.26, 3.45), Vector3(0.6, 3.26, 0.25), Vector2(0.22, 0.24), "paint", Color(0.5, 0.45, 0.32), Vector3.ZERO, Vector3(0.22, 0.26, 1.45), Vector3(0.4, 0.3, 0.5), [Vector3(0.6, 2.6, 3.15), Vector3(0.6, 3.18, 2.2), 0.06], Vector3(0.6, 3.3, 0.18), Vector3.INF, Vector3(0.12, 0.2, 0.12))
			k._box(m, Vector3(0.1, 0.12, 0.1), Vector3(0.6, 3.1, 0.6), "gunmetal_w")
			# a spare wheel standing on the platform, the welding set's oxygen and
			# acetylene bottles in their rack against the bed side
			VehicleWheels.spare(k, m, Vector3(-0.55, 2.14, 3.6), 0.6, 0.45, Vector3(PI / 2, 0, 0))
			VehicleWheels.carrier(k, m, Vector3(-0.55, 2.14, 3.6), 0.6, 0.45, Vector3(PI / 2, 0, 0), "cradle", Vector3(-0.55, 1.5, 3.6))
			VehicleEquipment.gas_bottle(k, m, [Vector3(-0.95, 1.95, 2.55), Vector3(-0.95, 1.95, 2.8)], 0.1, 0.9, [Color(0.25, 0.32, 0.3), Color(0.5, 0.42, 0.2)], Vector3.LEFT)
		"medical":
			_tempest_flatbed(k, 0.0, false)
			_tempest_box(k, -2.05, 4.42, 3.22, "csat_typh_med")
			for s: float in [-1.0, 1.0]:
				for wz: float in [-0.6, 0.5]:
					VehicleGlazing.rectangle(k, m, Vector2(0.5, 0.34), Vector3(s * 1.255, 2.55, wz), Vector3(0, PI / 2, 0), false, null, 0.03)
				_cross(k, m, Vector3(s * 1.26, 2.4, 2.2), Vector3(s, 0, 0))
				VehicleEquipment.storage(k, m, Vector3(s * 1.05, 1.15, 0.2), Vector3(1.2, 0.36, 0.3), "steel", Color(0.32, 0.31, 0.25), _locker(s))
			# the rear door with its window and steps (its sill clear of the
			# body's bottom rail), the cross beside it, the roof's air units
			VehicleCargo.body_door(k, m, Vector3(-0.2, 2.29, 4.42), Vector2(1.0, 1.42), Vector3.BACK, 1, c)
			if not k.burnt:
				VehicleGlazing.rectangle(k, m, Vector2(0.36, 0.3), Vector3(-0.2, 2.7, 4.445), Vector3.ZERO)
			_cross(k, m, Vector3(0.75, 2.6, 4.45), Vector3(0, 0, 1))
			for sy: float in [0.95, 1.25]:
				VehicleFrames.step(k, m, Vector3(-0.2, sy, 4.62), Vector2(0.9, 0.3), Vector3.ZERO, "gunmetal_w", null)
			# (the treads carried by a stringer at each end, hung from the body's
			# bottom rail and leaning out: alone they floated behind the bumper)
			for x: float in ([] if k.wreck else [-0.66, 0.26]):
				VehicleFrames.beam(k, m, Vector3(x, 0.9, 4.73), Vector3(x, 1.52, 4.44), 0.014, 0.05, "gunmetal_w")
			k._box(m, Vector3(1.0, 0.3, 0.9), Vector3(0, 3.38, -1.2), "gunmetal_w")
			k._box(m, Vector3(0.6, 0.2, 0.6), Vector3(0.4, 3.32, 2.6), c)
			_cross(k, m, Vector3(0, 3.235, 1.0), Vector3.UP)
		"sam":
			# the Rhea: four fat canisters, two over two, and a search radar
			# under its radome with the tracking array in front of it (VmSam)
			_tempest_flatbed(k, 0.0, false)
			VmSam.battery(k, m, 1.5, 2.45, -1.5, c, null, 2, 2, Vector3(1.5, 1.3, 3.4), true)
		"fuel":
			_tempest_flatbed(k, 0.0, false)
			VehicleEquipment.vessel(k, m, Vector3(0, 2.38, 0.9), Vector3(2.36, 1.72, 5.72), [-2.1, 0.0, 2.1], c)
			# the walkway along the crown over three manholes between folding
			# handrails, the ladder up the barrel's back
			VehicleEquipment.tanker_top(k, m, Vector3(0, 2.38, 0.9), Vector3(2.36, 1.72, 5.72), c, null, Vector3(0.7, 5.0, 0.0), [-0.8, 0.8, 2.4], Vector2(0.38, 0.31), 0.25, Vector3(0.62, 1.35, 3.78), 0.5)
			for s: float in [-1.0, 1.0]:
				VehicleEquipment.storage(k, m, Vector3(s * 1.05, 1.15, 0.0), Vector3(1.4, 0.36, 0.3), "steel", Color(0.32, 0.31, 0.25), _locker(s))
			# the pump cabinet with its outlet and the hose reel at the back
			VehicleEquipment.pump_cabinet(k, m, Vector3(-0.6, 1.85, 4.1), Vector3(1.0, 0.7, 0.6), Vector3.BACK, "gunmetal_w", null, 1)
			VehicleFrames.hose_reel(k, m, Vector3(-0.6, 1.9, 4.42), 0.24, 0.5)
			if not k.burnt:
				k._box(m, Vector3(0.4, 0.3, 0.02), Vector3(0, 2.75, 3.77), "paint", Color(0.55, 0.36, 0.1), Vector3.ZERO, false)
		_:
			# troops: armoured sides, the canvas cover on its bows
			_tempest_flatbed(k, 0.62, true, true)
			var tilt := VehicleCargo.tilt_colour(k, m, CANVAS_TAN)
			VehicleCloth.canopy(k, m, [Vector2(-1.25, 2.1), Vector2(-1.12, 3.2), Vector2(-0.95, 3.3), Vector2(0.95, 3.3), Vector2(1.12, 3.2), Vector2(1.25, 2.1)], [-2.0, -1.6, -0.42, 0.76, 1.94, 3.12, 4.30, 4.38], tilt)
			var strap := tilt.darkened(0.25)
			# Over each bow the roof is cinched down by a webbing strap from
			# eave to eave, lying on the cloth as it rounds the roof's edges and
			# buckled to the eave rails, so a side curtain rolls up under it (a
			# wreck's keep the old canvas battens).
			var over: Array = []
			var section: Array[Vector2] = [Vector2(-1.25, 2.1), Vector2(-1.12, 3.2), Vector2(-0.95, 3.3), Vector2(0.95, 3.3), Vector2(1.12, 3.2), Vector2(1.25, 2.1)]
			for j in range(1, section.size() - 1):
				var d0 := section[j - 1]
				var d1 := section[j + 1]
				var d := (d1 - d0).normalized()
				over.append(section[j] + Vector2(-d.y, d.x) * 0.004)
			for i in 6:
				var z := -1.6 + i * 1.18
				if not k.wreck:
					var path: Array = []
					for q: Vector2 in over:
						path.append(Vector3(q.x, q.y, z))
					VehicleCloth.strap(k, m, path, 0.06, strap, Vector3.BACK)
					continue
				k._box(m, Vector3(1.92, 0.03, 0.08), Vector3(0, 3.31, z), "canvas_white", strap, Vector3.ZERO, false)
				for s: float in [-1.0, 1.0]:
					VmCsat._plate(k, m, Vector3(s * 1.262, 2.1, z), Vector3(s * 1.132, 3.2, z), 0.08, 0.03, "canvas_white", strap, Vector3.BACK, false)
					VmCsat._plate(k, m, Vector3(s * 1.135, 3.2, z), Vector3(s * 0.95, 3.31, z), 0.08, 0.03, "canvas_white", strap, Vector3.BACK, false)
			# the back flap let half down from the rear bow, hung from the
			# bow's own section and rolled up at its foot, the dim inside under
			# it (a wreck's keeps its old sheet)
			if k.wreck:
				k._box(m, Vector3(2.1, 0.9, 0.04), Vector3(0, 2.62, 4.4), "canvas_white", tilt.darkened(0.12))
			else:
				VehicleCloth.back_flap(k, m, section, 4.38, 2.7, tilt.darkened(0.06))
			for s: float in [-1.0, 1.0]:
				k._box(m, Vector3(0.06, 0.08, 0.02), Vector3(s * 0.7, 2.15, 4.43), "gunmetal_w", null, Vector3.ZERO, false)
			# the boarding ladder hung on the tailgate, its stiles toward the truck
			VehicleFrames.ladder(k, m, Vector3(0, 0.9, 4.55), 0.5, 0.3, 3, 0.05, Vector3(0, PI, 0), "gunmetal_w")




## The Tempest's load bed from behind the cab to the tail on its subframe,
## with low armoured sides `h` tall and four stake posts a side (none when 0)
## and the headboard. `tilted`: the bed is under the troop body's canvas
## cover, its deck in the cover's shade: the sky's light is shut out as well as
## the sun's, which the renderer doesn't know, so lit like an open deck it read
## bright past the half-let-down flap; it's taken down as the tilt's liner is
## (a wreck's stays as it was).
static func _tempest_flatbed(k: VehicleModels, h: float, head := true, tilted := false) -> void:
	var deck: Variant = Color(0.46, 0.42, 0.32).darkened(0.45) if tilted and not k.wreck else (null as Variant)
	VehicleCargo.flatbed(k, k.root, -2.105, 4.445, 2.5, 1.5, VmCsat.CAM, null, h, 4 if h > 0.0 else 0, 1.1 if head else 0.0, 0.0, 0.14, VmCsat.CAM if deck != null else "", deck, Vector3(1.1, 0.08, 0.2), 0.07)


## A closed armoured box body on the bed from z0 to z1, its roof at `top`, the
## roof's edges chamfered. Its sides are left plain for the shutters, windows
## and crosses each body carries, and its doors are each body's own (the
## shelter names its own mesh, so `_key` is no longer needed).
static func _tempest_box(k: VehicleModels, z0: float, z1: float, top: float, _key: String) -> void:
	VehicleCargo.shelter(k, k.root, z0, z1, 2.5, 1.5, top, VmCsat.CAM, null, Rect2(), 0, 0, 0.0, 0.15, 0.0, 0)


## The rotation of an underbody locker on the side `s`: the lid of a
## VehicleEquipment.storage box becomes the door on its outer face, hinged
## along its top edge, the box's length along the truck.
static func _locker(s: float) -> Vector3:
	return Basis(Vector3(0, 0, s), Vector3(s, 0, 0), Vector3.UP).get_euler()


## A muted medical cross on a pale square laid on the face at pos, facing
## along n (gone on a wreck).
static func _cross(k: VehicleModels, p: Node3D, pos: Vector3, n: Vector3) -> void:
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3(0, 0, -1)
	VehicleMarkings.cross(k, p, pos + n * 0.006, Vector2(0.62, 0.62), VmCsat._face_rot(n, up), Color(0.72, 0.7, 0.64), Color(0.48, 0.09, 0.07), 0.742, 0.226, 0.012)
