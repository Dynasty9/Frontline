class_name VmHemtt
extends RefCounted
## HEMTT: Oshkosh M977 family: one of VmNato's models (VmNato.build picks it by key).
## Conventions and shared parts as in VmNato.


## A cross-section (x, y pairs, convex) extruded along z from z0 to z1;
## `bevel` chamfers the edges round both end faces (as VehicleModels.solid
## does a roof's), so a pressed or cut end doesn't meet its sides at a
## dead-sharp CG edge. Without it the mesh is what it always was.
static func _extrude_z(key: String, sec: Array, z0: float, z1: float, bevel := 0.0) -> ArrayMesh:
	return VehicleModels.solid([VmCore.ring_z(sec, z0), VmCore.ring_z(sec, z1)], key, false, bevel, bevel)


## The HEMTT's cab and chassis: the wide flat-fronted cab over the front
## axles with its short blunt nose and big grille, four axles (two steering
## pairs forward, the tandem aft) on huge tyres, the exhaust stack and air
## cleaner behind the cab, fuel tank and boxes along the frame rails. The
## bodies start at z -2.45 with their deck at y 1.36.
static func _hemtt_chassis(k: VehicleModels, team: int, paint: Color, detailed := false) -> void:
	var m := k.root
	var cab := "camo_tank" if team != 1 else "camo_tank_rebel"
	var wr := 0.63
	var axles := [-3.8, -2.3, 2.15, 3.65]
	for s: float in [-1.0, 1.0]:
		for z: Variant in axles:
			if detailed:
				_hemtt_wheel(k, Vector3(s * 0.98, wr, z))
			else:
				k._wheel(m, Vector3(s * 0.98, wr, z), wr, 0.46)
			k._box(m, Vector3(0.36, 0.14, 0.2), Vector3(s * 0.6, wr, z), "gunmetal_w")
	# frame rails, the axles' beams and springs
	VehicleRunningGear.frame(k, m, Vector3(0, 1.0, 0.1), 0.45, 9.9, Vector2(0.14, 0.3), axles)
	for z: float in axles:
		VehicleRunningGear.axle(k, m, Vector3(0, wr, z), 1.5, 0.08, 0.45, 0.9)
	# the cab: a slightly raked windscreen, flat sides, the nose out in front
	var cb := [-1.2, -4.5, 1.2, -4.5, 1.2, -2.85, -1.2, -2.85]
	if detailed:
		# Open upper cab: the windows must reveal seats, dash and the far side,
		# not a solid painted box immediately behind transparent glass.
		k._add(m, VehicleModels.solid([VehicleModels.ring_y(VehicleModels._v2(cb), 1.36), VehicleModels.ring_y(VehicleModels._v2(cb), 1.95)], "nato_hemtt_open_cab"), cab, null, Vector3.ZERO)
		VehicleCab.upper(k, Vector2(1.20, 1.14), Vector2(1.95, 2.86), Vector2(-4.50, -4.34), -2.91, "paint", paint)
	else:
		k._add(m, VehicleModels.solid([VehicleModels.ring_y(VehicleModels._v2(cb), 1.36), VehicleModels.ring_y(VehicleModels._v2(cb), 1.95), VehicleModels.ring_y(VehicleModels._v2([-1.14, -4.34, 1.14, -4.34, 1.14, -2.88, -1.14, -2.88]), 2.86)], "nato_hemtt_cab"), cab, null, Vector3.ZERO)
	var nose := [-5.12, 0.96, -4.45, 0.96, -4.45, 1.98, -4.88, 1.92, -5.12, 1.74]
	k._add(m, VehicleModels.extrude_x("nato_hemtt_nose", nose, -1.1, 1.1, 0.03), cab, null, Vector3.ZERO)
	# the big grille, the bumper with the headlights in its ends, tow eyes,
	# the towing pintle
	VehicleFittings.grille(k, m, Vector3(0, 1.4, -5.19), Vector2(1.86, 0.66), Vector3(0, PI, 0), cab, null, 12)
	k._box(m, Vector3(2.0, 0.06, 0.08), Vector3(0, 1.76, -5.13), cab)
	VehicleMounts.bumper(k, m, Vector3(2.44, 0.32, 0.24), Vector3(0, 0.9, -5.14), "paint" if detailed else "paint", paint.darkened(0.15))
	for s: float in [-1.0, 1.0]:
		# each lamp housing: the headlight outboard, the amber indicator inboard
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.96, 0.94, -5.27), Vector3(0.3, 0.2, 0.06), -1.0, [Rect2(Vector2(s * 0.06, 0), Vector2(0.12, 0.12))], Rect2(Vector2(s * -0.08, 0), Vector2(0.08, 0.08)))
		VmNato._shackle(k, m, Vector3(s * 0.55, 0.8, -5.2))
		VehicleFittings.signal_lens(k, m, Vector3(s * 1.1, 1.82, -5.0), Vector2(0.12, 0.06), Color(0.55, 0.36, 0.08), -1.0)
	VehicleMounts.hitch(k, m, Vector3(0, 0.84, -5.3), Vector3(0.3, 0.22, 0.16), Vector3(0, PI, 0))
	# the sun visor over the windscreen
	k._box(m, Vector3(2.24, 0.04, 0.32), Vector3(0, 2.84, -4.44), cab, null, Vector3(0.12, 0, 0))
	# windscreen panes, door windows, door seams, handles, mirrors, steps
	var wa := Vector2(-4.5, 1.95)
	var wb := Vector2(-4.34, 2.86)
	for s: float in [-1.0, 1.0]:
		if detailed:
			VehicleFittings.wiper(k, m, Vector3(s * 0.57, 2.10, -4.54), Vector3(s * 0.44, 2.49, -4.48), Vector3(s * 0.52, 0.12, 0.02), Vector3(0, 0.16, -1), 0.53)
		else:
			VmNato._zy(k, m, s * 0.56, 0.98, wa.lerp(wb, 0.12), wa.lerp(wb, 0.82), 0.04, 0.0, "glass", null, false)
			VehicleGlazing.rectangle(k, m, Vector2(0.85, 0.6), Vector3(s * 1.2, 2.26, -3.72), (Basis.from_euler(Vector3(0, 0, s * 0.03)) * Basis(Vector3.UP, PI / 2)).get_euler(), false, null, 0.04)
		VehicleBody.seam(k, m, [Vector3(s * 1.205, 1.92, -4.275), Vector3(s * 1.205, 1.92, -3.025)])
		for dz: float in [-4.3, -3.05]:
			VehicleBody.seam(k, m, [Vector3(s * 1.205, 1.4, dz), Vector3(s * 1.205, 2.7, dz)])
		VehicleFittings.mirror(k, m, Vector3(s * 1.52, 2.28, -4.52), Vector2(0.24, 0.42), -s * 0.3, [Vector3(s * 1.2, 2.5, -4.35), Vector3(s * 1.2, 2.0, -4.35)])
		# the ladder steps up to the door
		VehicleFrames.ladder(k, m, Vector3(s * 1.12, 0.55, -3.05), 0.42, 0.36, 2, 0.3, Vector3(0, -s * PI / 2, 0))
		# the long black fender over both front axles, raked at its front
		VehicleBody.fender(k, m, Vector3(s * 0.98, 1.34, -3.08), Vector3(0.54, 0.06, 2.55), s, "rubber")
		VehicleBody.fender(k, m, Vector3(s * 0.98, 1.24, -4.55), Vector3(0.54, 0.06, 0.5), s, "rubber", null, Vector3(0.45, 0, 0))
		VehicleFittings.mudflap(k, m, Vector3(s * 0.98, 1.12, -1.8), Vector2(0.54, 0.45))
	# the roof hatch, marker lights, antenna
	# (on the detailed cab it sits on VehicleCab.upper's roof, 2.905 m up)
	VehicleFittings.panel_hatch(k, m, Vector3(0.35, 2.935 if detailed else 2.87, -3.5), Vector3(0.7, 0.06, 0.7), cab)
	for i in 3:
		# facing two quarter turns from the marker's +Z: forward
		VehicleFittings.marker(k, m, Vector3(-0.15 + i * 0.15, 2.86, -4.32), Vector3(0.05, 0.05, 0.08), 2.0, Color(0.55, 0.36, 0.08))
	VmNato._antenna(k, m, Vector3(-1.05, 2.84, -2.95), 1.4)
	# behind the cab: the engine's air cleaner (left) strapped to the cab's
	# back, the exhaust stack (right), the spare wheel between
	VehicleFittings.air_cleaner(k, m, Vector3(-0.85, 2.0, -2.68), 0.24, 1.3, cab, null, Vector2(0.2, 0.1), Vector3.FORWARD)
	VehicleFittings.exhaust(k, m, Vector3(0.92, 1.20, -2.7), Vector3.UP, 1.98, 0.08)
	# (its face against the cab's back plain, as nobody sees it)
	VehicleWheels.spare(k, m, Vector3(0.0, 2.0, -2.65), 0.6, 0.42, Vector3(PI / 2, 0, 0), "gunmetal_w", null, "offroad", Vector3(0.0, 2.0, -2.91))
	VehicleWheels.carrier(k, m, Vector3(0.0, 2.0, -2.65), 0.6, 0.42, Vector3(PI / 2, 0, 0), "hub", Vector3(0.0, 2.0, -2.91))
	# the round fuel tank on the left frame rail, the battery box on the
	# right, air tanks
	VehicleRunningGear.fuel_tank(k, m, Vector3(-0.95, 1.0, -1.0), Vector3(0.6, 0.6, 1.1), -1.0, "paint", paint.darkened(0.2))
	# the battery box: a lidded steel bin, its lid's catches facing outboard
	# where the mechanic on the step reaches them (a plain block read as a
	# painted crate under the cab)
	VehicleEquipment.storage(k, m, Vector3(0.95, 1.0, -1.1), Vector3(0.7, 0.5, 0.5), cab, null, Vector3(0, -PI / 2, 0))
	for s: float in [-1.0, 1.0]:
		VehicleEquipment.vessel(k, m, Vector3(s * 0.75, 0.72, 0.4), Vector3(0.24, 0.24, 0.8), [-0.22, 0.22], "gunmetal_w", null, false)
		VmNato._tube(k, m, Vector3(s * 1.15, 0.7, -1.7), Vector3(s * 1.15, 0.7, 1.5), 0.04, "gunmetal_w", null, 6)
	VmNato._team_mark(k, m, team, Vector3(1.205, 1.6, -3.7), Vector3(0.02, 0.24, 0.6))
	VmNato._team_mark(k, m, team, Vector3(-1.205, 1.6, -3.7), Vector3(0.02, 0.24, 0.6))


## Pressed cab panels shared by every mission body.
static func _hemtt_cab_detail(k: VehicleModels, paint: Color) -> void:
	var m := k.root
	var dirt := Color(0.24, 0.21, 0.16)
	# The cab's roof is VehicleCab.upper's one pressing, its edge rolled over
	# into the sides and its top crowned, so the sun slides across it. (A flat
	# cap laid over it here hid that roll under a slab with a sloped rim.)
	# (no air-recognition panel on the cab roof: even folded and faded it was
	# the loudest patch on the truck from the battle camera, a pink or orange
	# tile; a truck's crew keeps its panel in the cab)
	# the crew's own kit along the roof's right edge beside the hatch, where
	# the man in it can reach down for it (a cab roof with one hatch on it
	# read as a bare plate from the battle camera)
	VmCore.roof_kit(k, m, Vector3(0.88, 2.9, -3.55), 0.0, Vector2(0.3, 0.9), 3, paint.lerp(VmNato.BAG, 0.6))
	k._box(m, Vector3(1.88, 0.035, 0.30), Vector3(0, 1.98, -4.67), "paint", paint.darkened(0.15), Vector3(0.12, 0, 0))
	for s: float in [-1.0, 1.0]:
		# Door recess, raised inner pressing, hinges and a grab handle.
		VehicleDoors.rectangle(k, m, Vector3(s * 1.25, 1.65, -3.71), Vector2(1.02, 0.51), Vector3(0, s * PI / 2, 0), "paint", paint)
		# Worn step lips and lower door sill, where boots contact the paint.
		k._box(m, Vector3(0.04, 0.05, 1.13), Vector3(s * 1.25, 1.39, -3.70), "paint", dirt)
		for y: float in [0.57, 0.93]:
			k._box(m, Vector3(0.27, 0.015, 0.06), Vector3(s * 1.13, y, -3.24), "steel", Color(0.35, 0.34, 0.30))


static func _hemtt_wheel(k: VehicleModels, pos: Vector3) -> void:
	VehicleWheels.pneumatic(k, k.root, pos, 0.63, 0.46, "paint", Color(0.18, 0.20, 0.16))


## The flat deck on its frame under the box and tank bodies, and the rear end
## behind it (_hemtt_tail); the drop-side bodies lay their deck with its sides.
static func _hemtt_deck(k: VehicleModels, paint: Color, z0 := -2.4, z1 := 5.05) -> void:
	VehicleCargo.flatbed(k, k.root, z0, z1, 2.44, 1.38, "paint", paint.darkened(0.1), 0.0, 0, 0.0, 0.0, 0.16, "", null, Vector3(1.1, 0.18, 0.2), 0.06)
	_hemtt_tail(k, paint, z1)


## The rear end behind a deck ending at z1: fenders over the tandem, tail
## lights, mud flaps, the rear bumper and its hitch.
static func _hemtt_tail(k: VehicleModels, paint: Color, z1: float) -> void:
	var m := k.root
	for s: float in [-1.0, 1.0]:
		VehicleBody.fender(k, m, Vector3(s * 0.98, 1.36 - 0.06, 2.9), Vector3(0.5, 0.05, 3.1), s, "rubber")
		VehicleFittings.mudflap(k, m, Vector3(s * 0.98, 0.8, 4.4), Vector2(0.46, 0.5))
		VmNato._taillight(k, m, Vector3(s * 0.95, 1.12, z1 + 0.04))
		VmNato._shackle(k, m, Vector3(s * 0.5, 0.95, z1 + 0.02), 1.0)
	VehicleMounts.bumper(k, m, Vector3(2.3, 0.16, 0.16), Vector3(0, 0.9, z1 + 0.06), "paint", paint.darkened(0.15))
	VehicleMounts.hitch(k, m, Vector3(0, 0.95, z1 + 0.1), Vector3(0.3, 0.3, 0.3))


## HEMTT variants by body: "troop" (benches under a canvas tilt), "cargo"
## (crates and pallets), "ammo" (ammunition pallets and a loading crane),
## "repair" (a workshop box), "medical" (an ambulance box with red crosses),
## "fuel" (a tanker), "sam" (the Defender's missile battery and radar: VmSam).
static func build(k: VehicleModels, team: int, body: String, rng_seed := 0) -> void:
	var m := k.root
	var paint := Color(0.3, 0.32, 0.23) if team != 1 else Color(0.46, 0.42, 0.32)
	var cam := "camo_tank" if team != 1 else "camo_tank_rebel"
	_hemtt_chassis(k, team, paint, true)
	_hemtt_cab_detail(k, paint)
	if team >= 0:
		# the bumper code on the front bumper either side of the pintle, and on
		# the back one's (but where the ambulance's wide step covers it)
		var code := VehicleMarkings.bumper_code(rng_seed, VehicleMarkings.US_ARMOR + VehicleMarkings.US_INFANTRY)
		VehicleMarkings.bumper(k, m, code, 0.08, 0.33, 0.97, -5.26, Vector3.FORWARD, 0.28)
		if body != "medical":
			VehicleMarkings.bumper(k, m, code, 0.07, 0.32, 0.9, 5.19, Vector3.BACK, 0.26)
	match body:
		"troop", "cargo", "ammo":
			# the deck on its frame with its drop sides, six stake posts a side,
			# the tailgate and the tall headboard, then the rear end
			var sh := 0.62 if body != "ammo" else 0.36
			# (under the troop body's tilt the deck is in the cover's shade, the
			# sky's light shut out as well as the sun's, which the renderer
			# doesn't know: lit like an open deck it read bright through the
			# rolled back, so it's taken down as the tilt's liner is, toward the
			# brown of the dirt boots carry in, and in a dead-matt finish: any
			# paint's sheen took the sky's grey and lifted the floor back to a
			# pale open deck under the cover, whatever its tint. A wreck's stays
			# as it was.)
			var shaded := body == "troop" and not k.wreck
			VehicleCargo.flatbed(k, m, -2.4, 5.05, 2.44, 1.38, cam, null, sh, 6, 1.1, 0.0, 0.16, "canvas" if shaded else "paint", paint.darkened(0.55).lerp(Color(0.16, 0.14, 0.09), 0.35) if shaded else paint.darkened(0.1), Vector3(1.1, 0.18, 0.2), 0.06)
			_hemtt_tail(k, paint, 5.05)
			if body == "troop":
				# the canvas tilt over its bows, the back rolled up over the benches
				var tilt := VehicleCargo.tilt_colour(k, m, paint.lightened(0.08))
				# (the cover's sag between its bows shows them: no bands over
				# them.) The back flap is rolled up over the benches, or on
				# some trucks in a column let down and laced shut.
				var flap := VehicleCargo.kit(k, m, Vector3(0, 2.7, 4.95), 18)
				var shut := flap != null and not k.wreck and flap.randf() < 0.3
				VehicleCloth.canopy(k, m, [Vector2(-1.22, 1.98), Vector2(-1.22, 2.55), Vector2(-0.98, 2.86), Vector2(0.98, 2.86), Vector2(1.22, 2.55), Vector2(1.22, 1.98)], [-2.35, -2.2, -0.78, 0.64, 2.06, 3.48, 4.9, 4.95], tilt, shut)
				if k.wreck:
					# (a wreck's tilt keeps its old fitted panels, and so the
					# bands over its bows)
					for i in 6:
						k._add(m, _extrude_z("nato_hemtt_bow", [-1.24, 1.98, 1.24, 1.98, 1.24, 2.56, 0.99, 2.88, -0.99, 2.88, -1.24, 2.56], -0.04, 0.04, 0.02), "canvas_white", paint.darkened(0.12), Vector3(0, 0, -2.2 + i * 1.42))
				# (past the rolled flap the tilt's own dim inside shows, and the
				# benches under it; a wreck keeps its dark board)
				if k.wreck:
					k._box(m, Vector3(2.3, 0.82, 0.02), Vector3(0, 2.38, 4.965 if not shut else 4.9), "plain_dark", null, Vector3.ZERO, false)
				if shut:
					for x: float in [-0.75, 0.0, 0.75]:
						k._box(m, Vector3(0.025, 0.84, 0.02), Vector3(x, 2.42, 4.958), "canvas_white", tilt.darkened(0.25), Vector3.ZERO, false)
				else:
					VehicleCloth.roll(k, m, Vector3(0, 2.7, 5.0), 0.12, 2.4, Vector3(0, 0, PI / 2), tilt.darkened(0.04), "canvas_white")
				for s: float in [-1.0, 1.0]:
					# the troop benches facing in, on folding legs, hinged to the sides
					VehicleCab.bench(k, m, Vector3(s * 0.88, 1.85, 1.3), Vector3(0.38, 0.08, 6.6), Vector3(-s, 0, 0), Vector3(0.06, 0.3, 0.06), "wood_dark", null, 0.43, true)
					# (the fittings on the bows inside, clear of the curtain where it
					# sags in between them)
					for i in 8:
						if k.wreck:
							k._box(m, Vector3(0.05, 0.03, 0.03), Vector3(s * 1.2, 2.2 + (i % 2) * 0.25, -1.8 + i * 0.85), "gunmetal_w", null, Vector3.ZERO, false)
						else:
							k._box(m, Vector3(0.03, 0.03, 0.03), Vector3(s * 1.17, 2.2 + (i % 2) * 0.25, -1.8 + i * 0.85), "gunmetal_w", null, Vector3.ZERO, false)
				# the boarding step under the tailgate
				VehicleFrames.step(k, m, Vector3(0, 0.8, 5.2), Vector2(0.6, 0.4), Vector3.ZERO, "gunmetal_w")
			elif body == "cargo":
				# palletised crates and boxes lashed down, a tarp over one load
				var loads := [[-0.55, -1.7, 1.0, 0.9, 1.0, 0], [0.55, -1.7, 1.0, 0.7, 1.0, 1], [-0.55, -0.55, 1.0, 1.0, 1.1, 2], [0.55, -0.55, 1.0, 0.8, 1.0, 0],
						[-0.55, 0.65, 1.0, 0.75, 1.1, 1], [0.55, 0.65, 1.0, 1.05, 1.1, 3], [-0.55, 1.95, 1.0, 0.9, 1.2, 0], [0.55, 1.95, 1.0, 0.6, 1.2, 2],
						[-0.55, 3.3, 1.0, 1.0, 1.2, 3], [0.55, 3.3, 1.0, 0.8, 1.2, 1], [0.0, 4.45, 2.0, 0.55, 0.8, 2]]
				for l: Variant in loads:
					if int(l[5]) == 2:
						VehicleCloth.load_cover(k, Vector3(l[0], 1.38, l[1]), Vector3(l[2], l[3], l[4]))
					else:
						_cargo(k, m, Vector3(l[0], 1.38, l[1]), Vector3(l[2], l[3], l[4]), int(l[5]))
			else:
				# ammunition: pallets of boxes, four to a pallet and strapped down
				# (plain pallet boards: slatted ones under ten stacks cost too many
				# vertices), then the knuckle-boom crane at the back, folded
				# forward over the load
				for i in 5:
					for s: float in [-1.0, 1.0]:
						var pz := -1.7 + i * 1.25
						# Pallets forklifted on by hand never sit square: each a
						# degree or two off the bed's line (as far as the gaps
						# between them allow), its stack turned with it, so the
						# bed isn't one block cast ten times.
						var py := 0.0
						var prng := VehicleCargo.kit(k, m, Vector3(s * 0.56, 1.44, pz), 73)
						if prng != null and not k.wreck:
							py = prng.randf_range(-0.035, 0.035)
						k._box(m, Vector3(1.05, 0.12, 1.1), Vector3(s * 0.56, 1.44, pz), "wood", null, Vector3(0, py, 0))
						var hh := 0.62 if (i + int(s > 0.0)) % 3 != 0 else 0.32
						VehicleCargo.crate_stack(k, m, Vector3(s * 0.56, 1.5, pz), Vector3(1.05, hh, 1.1), Vector3i(2, 1, 2), "paint", VmNato.STOW, 0.0, [0.0], 0.15, Color(0.28, 0.26, 0.2), py)
				# the crane on its slewing ring and column with the main boom's
				# luffing ram; the knuckle boom folded back under it, the hook at
				# its end
				var cb := Vector3(0.75, 1.38, 4.55)
				VehicleMounts.crane(k, m, cb, cb + Vector3(0, 1.1, 0), cb + Vector3(0, 1.32, -2.6), Vector2(0.24, 0.26), cam, null, Vector3(0.3, 0.34, 0.3), Vector3.ZERO, Vector3(0.36, 0.9, 0.36), [cb + Vector3(0, 0.6, -0.1), cb + Vector3(0, 1.15, -1.2), 0.07], cb + Vector3(0, 0.82, -1.0), cb + Vector3(0, 1.0, -1.0), Vector3(0.1, 0.25, 0.1))
				VehicleMounts.boom(k, m, cb + Vector3(0, 1.32, -2.6), cb + Vector3(0, 1.0, -1.0), 0.18, 0.2, "paint", paint)
				for s: float in [-1.0, 1.0]:
					k._box(m, Vector3(0.5, 0.14, 0.14), Vector3(s * 1.0, 1.14, 4.7), "gunmetal_w")
					k._box(m, Vector3(0.14, 0.42, 0.14), Vector3(s * 1.25, 0.95, 4.7), "gunmetal_w")
					k._box(m, Vector3(0.22, 0.05, 0.22), Vector3(s * 1.25, 0.72, 4.7), "gunmetal_w")
		"repair", "medical":
			_hemtt_deck(k, paint)
			# the shelter: a tall square box body with plain sides, its rails
			# and markers; the workshop has a ladder up the back and roof vents
			var repair := body == "repair"
			# (a shelter's bonded panels meet on extruded corner rails: its
			# upright corners and the roof's edge rounded off, not cut square)
			VehicleCargo.shelter(k, m, -2.32, 4.98, 2.44, 1.39, 3.01, cam, null, Rect2(), 0, 0, 0.04, 0.06, -0.6 if repair else 0.0, 2 if repair else 0)
			_shelter_roof(k, m, -2.32, 4.98, 2.44, 3.01, 0.06)
			if repair:
				for s: float in [-1.0, 1.0]:
					# roll-up shutters; the tool lockers hang under the deck
					# between the axles, behind the fuel tank and battery box
					# and clear of the tandem's wheels
					for j in 3:
						VehicleCargo.roller_shutter(k, m, Vector3(s * 1.22, 2.2, -1.2 + j * 2.2), Vector2(1.9, 1.3), Vector3(s, 0, 0), "paint", paint.darkened(0.08))
					k._box(m, Vector3(0.28, 0.4, 1.8), Vector3(s * 1.09, 1.04, 0.52), "gunmetal_w")
				# the light mast, AC unit, the rear door
				_roof_unit(k, m, Vector3(0, 3.18, -1.6), Vector3(1.0, 0.34, 0.7), paint)
				k._cyl(m, 0.06, 0.06, 1.6, Vector3(-0.9, 3.08, 3.8), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 8)
				k._box(m, Vector3(0.5, 0.14, 0.14), Vector3(-0.9, 3.08, 3.0), "gunmetal_w")
				k._box(m, Vector3(0.14, 0.14, 0.1), Vector3(-0.9, 3.06, 4.6), "gunmetal_w")
				VehicleCargo.body_door(k, m, Vector3(0.45, 2.15, 4.98), Vector2(0.9, 1.4), Vector3.BACK, 1, "paint", paint.darkened(0.08))
			else:
				# windows, the rear doors with a step, roof vents, red crosses
				for s: float in [-1.0, 1.0]:
					for z: float in [0.0, 2.2]:
						VehicleGlazing.rectangle(k, m, Vector2(0.6, 0.4), Vector3(s * 1.225, 2.45, z), (Basis.from_euler(Vector3.ZERO) * Basis(Vector3.UP, PI / 2)).get_euler(), false, null, 0.03)
					_cross(k, m, Vector3(s * 1.23, 2.2, 3.6), Vector3(0, s * PI / 2, 0), 1.0)
					_cross(k, m, Vector3(s * 1.23, 2.2, -1.25), Vector3(0, s * PI / 2, 0), 1.0)
				_cross(k, m, Vector3(0, 3.02, 1.3), Vector3(-PI / 2, 0, 0), 1.3)
				for s: float in [-1.0, 1.0]:
					VehicleDoors.leaf(k, m, Vector3(1.15, 1.45, 0.04), Vector3(s * 0.6, 2.15, 5.0), "paint", paint.darkened(0.05))
				_cross(k, m, Vector3(0.6, 2.4, 5.03), Vector3.ZERO, 0.6)
				VehicleFrames.step(k, m, Vector3(0, 0.95, 5.3), Vector2(1.6, 0.5), Vector3.ZERO, "gunmetal_w")
				# (the fold-down platform held level by a stay at each end, back
				# to the bumper's foot: on its own it stuck out like a shelf)
				for s: float in [-1.0, 1.0]:
					VmNato._beam(k, m, Vector3(s * 0.72, 0.935, 5.5), Vector3(s * 0.72, 0.83, 5.13), 0.03, 0.012, "gunmetal_w")
				_roof_unit(k, m, Vector3(0.6, 3.15, -0.8), Vector3(0.5, 0.28, 0.5), paint)
				_roof_unit(k, m, Vector3(-0.3, 3.15, 3.6), Vector3(0.8, 0.28, 0.7), paint)
		"sam":
			# six canisters in two rows on their turntable over the tandem, the
			# radar on its mast behind the cab
			_hemtt_deck(k, paint)
			VmSam.battery(k, m, 1.39, 2.75, -1.75, cam, null, 2, 3, Vector3(1.62, 1.08, 3.7), false)
		"fuel":
			_hemtt_deck(k, paint, -2.4, 5.05)
			# the tank: an oval barrel on cradles with its end caps, the walkway
			# along its crown between folding rails over the three manholes, the
			# pump cabinet and hose reels at the back
			VehicleEquipment.vessel(k, m, Vector3(0, 2.08, 0.75), Vector3(2.24, 1.36, 5.9), [-2.15, 0.0, 2.15], cam)
			VehicleEquipment.tanker_top(k, m, Vector3(0, 2.08, 0.75), Vector3(2.24, 1.36, 5.9), cam, null, Vector3(0.6, 5.6, 0.0), [-1.2, 0.75, 2.7], Vector2(0.3, 0.44), 0.24)
			VehicleEquipment.pump_cabinet(k, m, Vector3(0, 2.0, 4.42), Vector3(2.4, 1.3, 1.2), Vector3.BACK, cam)
			for s: float in [-1.0, 1.0]:
				VehicleFrames.hose_reel(k, m, Vector3(s * 1.05, 1.95, 4.4), 0.3, 0.32)
			# the hazard placard
			if not k.burnt:
				k._box(m, Vector3(0.36, 0.26, 0.02), Vector3(0, 1.62, 5.06), "paint", Color(0.62, 0.48, 0.12), Vector3.ZERO, false)
		"cram":
			# the bare deck with the gun mount bolted down over the tandem (the
			# Centurion: a ship's Phalanx on a trailer bed, here on the truck's own)
			_hemtt_deck(k, paint, -2.4, 5.05)
			VmCsat.cram_mount(k, Vector3(0, 1.4, 1.5), cam, false)


## The roof of a shelter body (VehicleCargo.shelter) from z0 to z1, `width`
## across, at `roof_y`, its edge rounded off by `rc`: a shelter is bonded
## sandwich panels, so its roof shows their joints across it, and a lifting
## eye bolted down at each corner for the crane that swaps it between trucks.
## From above it's the biggest face on the truck; those are what keep it from
## reading as one blank slab.
static func _shelter_roof(k: VehicleModels, p: Node3D, z0: float, z1: float, width: float, roof_y: float, rc: float) -> void:
	var hw := width * 0.5 - rc
	var panels := maxi(2, roundi((z1 - z0) / 1.25))
	for i in range(1, panels):
		var z := lerpf(z0, z1, float(i) / panels)
		VehicleBody.seam(k, p, [Vector3(-hw, roof_y, z), Vector3(hw, roof_y, z)], 0.007)
	for s: float in [-1.0, 1.0]:
		for z: float in [z0 + rc + 0.12, z1 - rc - 0.12]:
			var eye := Vector3(s * (hw - 0.1), roof_y, z)
			k._box(p, Vector3(0.14, 0.03, 0.14), eye + Vector3(0, 0.015, 0), "gunmetal_w")
			k._add(p, Res.torus(0.032, 0.056), "gunmetal_w", null, eye + Vector3(0, 0.07, 0), Vector3(PI / 2, 0, 0), Vector3.ONE, false)


## A shelter's air conditioner on its roof: a painted box with its edges
## broken, the condenser fan's grille on its top.
static func _roof_unit(k: VehicleModels, p: Node3D, center: Vector3, size: Vector3, paint: Color) -> void:
	k._add(p, VehicleMounts._bevel(size, 0.025), "paint", paint, center)
	VehicleFittings.grille(k, p, center + Vector3(0, size.y * 0.5 + 0.02, 0), Vector2(size.x * 0.75, size.z * 0.7), Vector3(-PI / 2, 0, 0), "paint", paint.darkened(0.25), 5)


## One crate / pallet load on the cargo bed: kind 0 wooden crate, 1 olive
## boxes on a pallet, 2 a tarp-covered load, 3 drums.
static func _cargo(k: VehicleModels, m: Node3D, base: Vector3, s: Vector3, kind: int) -> void:
	match kind:
		0:
			# the crate, two straps wrapped over it and down its sides to the bed
			VehicleCargo.crate_stack(k, m, base, Vector3(s.x - 0.04, s.y, s.z - 0.02), Vector3i.ONE, "wood", null, 0.0, [-s.z * 0.27, s.z * 0.27], 0.12, Color(0.17, 0.18, 0.13))
		1:
			VehicleCargo.crate_stack(k, m, base, Vector3(s.x - 0.06, s.y, s.z - 0.06), Vector3i(2, 1, 2), "paint", VmNato.STOW, 0.12, [-s.z * 0.25, s.z * 0.25])
		2:
			VehicleCargo.pallet(k, m, base, Vector2(s.x - 0.06, s.z - 0.06), 0.12)
			k._box(m, Vector3(s.x - 0.1, s.y - 0.12, s.z - 0.1), base + Vector3(0, 0.12 + (s.y - 0.12) * 0.5, 0), "canvas", VmNato.BAG)
			VehicleCargo.restraints(k, m, base, Vector3(s.x - 0.06, s.y, s.z - 0.06), [-s.z * 0.25, s.z * 0.25])
		_:
			k._box(m, Vector3(s.x - 0.06, 0.1, s.z - 0.06), base + Vector3(0, 0.05, 0), "wood")
			for i in 2:
				for j in 2:
					VehicleEquipment.drum(k, m, base + Vector3((i - 0.5) * 0.46, 0.1 + (s.y - 0.1) * 0.5, (j - 0.5) * 0.48), 0.21, s.y - 0.1, Vector3.UP, "paint", Color(0.28, 0.32, 0.22) if (i + j) % 2 == 0 else Color(0.36, 0.3, 0.2), Vector3(0.1, 0, 0.05))


## A red cross on a white board screwed to the body, facing along the
## board's local +z (VehicleMarkings.cross; gone on a wreck).
static func _cross(k: VehicleModels, p: Node3D, pos: Vector3, rot: Vector3, size: float) -> void:
	VehicleMarkings.cross(k, p, pos, Vector2(size, size), rot, VehicleMarkings.CROSS_GROUND, VehicleMarkings.CROSS_RED, 0.7, 0.22, 0.02, "plain", true)
