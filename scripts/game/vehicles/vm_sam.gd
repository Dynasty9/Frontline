class_name VmSam
extends RefCounted
## The missile battery the area air defence trucks carry on their decks (the
## MIM-145 Defender's HEMTT, the S-750 Rhea's Typhoon-K): a pack of sealed
## canisters on a turntable that swings onto the target and rises to fire,
## and behind the cab the radar that finds it - a flat array on a mast - with
## the generator and the cable drum that run it.

const Z90 := Vector3(0, 0, PI / 2)  # a cylinder lying along X


## Builds the battery on the truck's deck. `deck_y`: the deck's top;
## `turn_z`: where the turntable stands along it; `mast_z`: where the radar
## mast does, behind the cab. `rows` x `cols` canisters in a pack `pack`
## (width, height, length). `dome`: the radar is a search set under a radome
## with its tracking array in front (the Rhea's), not one flat array (the
## Defender's). Sets the model's turret, its elevating pack and its muzzle.
static func battery(k: VehicleModels, m: Node3D, deck_y: float, turn_z: float, mast_z: float, cam: String, col: Variant, rows: int, cols: int, pack: Vector3, dome: bool) -> void:
	# the turntable on its ring, the trunnion cheeks either side of the pack
	var t := k._pivot(m, Vector3(0, deck_y, turn_z))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 0.86, 0.88, 0.1, "gunmetal_w", null, 20)
	k._cyl(t, 0.78, 0.82, 0.22, Vector3(0, 0.21, 0), Vector3.ZERO, cam, col, 20)
	var hw := pack.x * 0.5 + 0.09
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.13, 0.6, 0.7), Vector3(s * hw, 0.58, 0.55), cam, col)
		k._cyl(t, 0.1, 0.1, 0.2, Vector3(s * hw, 0.74, 0.7), Z90, "gunmetal_w", null, 10)
	# the elevating ram's foot
	k._box(t, Vector3(0.3, 0.2, 0.42), Vector3(0, 0.4, -0.5), "gunmetal_w")
	# the pack: the canisters in their frame, hinged at its back end, their
	# frangible covers at the front and the blow-out panel behind
	var e := k._pivot(t, Vector3(0, 0.74, 0.7))
	k.elev = e
	var cy := pack.y * 0.5 - 0.06
	var cz := -pack.z * 0.5 + 0.35
	k._box(e, Vector3(pack.x, pack.y, pack.z), Vector3(0, cy, cz), cam, col)
	for bz: float in [-0.12, -0.5, -0.88]:
		k._box(e, Vector3(pack.x + 0.05, pack.y + 0.05, 0.07), Vector3(0, cy, cz + pack.z * (bz + 0.5)), "gunmetal_w")
	# (the seams between the canisters, along the pack's top and sides)
	for i in range(1, cols):
		var x := lerpf(-pack.x * 0.5, pack.x * 0.5, float(i) / cols)
		k._box(e, Vector3(0.025, 0.012, pack.z - 0.1), Vector3(x, cy + pack.y * 0.5 + 0.004, cz), "plain_dark", null, Vector3.ZERO, false)
	for i in range(1, rows):
		var y := lerpf(-pack.y * 0.5, pack.y * 0.5, float(i) / rows)
		for s: float in [-1.0, 1.0]:
			k._box(e, Vector3(0.012, 0.025, pack.z - 0.1), Vector3(s * (pack.x * 0.5 + 0.004), cy + y, cz), "plain_dark", null, Vector3.ZERO, false)
	var front := cz - pack.z * 0.5
	VehicleWeapons.missile_face(k, e, Vector3(0, cy, front), Vector2(pack.x, pack.y), rows, cols, minf(pack.x / cols, pack.y / rows) * 0.36, "gunmetal_w", null, Vector3.ZERO, true, Vector2.ZERO, 0.05)
	k._box(e, Vector3(pack.x - 0.06, pack.y - 0.06, 0.04), Vector3(0, cy, cz + pack.z * 0.5 + 0.02), "plain_dark")
	k._box(e, Vector3(0.2, 0.28, 0.2), Vector3(0, -0.06, front + 0.7), "gunmetal_w")
	k.gun_tip = k._tip(e, Vector3(0, cy, front - 0.05))
	# the pack's rest on the deck, forward of the turntable, where it lies travelling
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.1, 0.5, 0.1), Vector3(s * (pack.x * 0.5 - 0.15), deck_y + 0.25, turn_z + 0.7 + front + 0.5), "gunmetal_w")
	k._box(m, Vector3(pack.x - 0.1, 0.08, 0.14), Vector3(0, deck_y + 0.52, turn_z + 0.7 + front + 0.5), "gunmetal_w")
	# the radar behind the cab: its pedestal and mast, the array tilted back to
	# look up over the cab, the generator and the cable drum beside it
	k._box(m, Vector3(0.7, 0.5, 0.7), Vector3(0.55, deck_y + 0.25, mast_z), cam, col)
	VehicleMounts.mast_segment(k, m, Vector3(0.55, deck_y + 1.15, mast_z), 1.3, 0.07)
	if dome:
		k._cyl(m, 0.5, 0.56, 0.3, Vector3(0.55, deck_y + 1.95, mast_z), Vector3.ZERO, cam, col, 18)
		k._cyl(m, 0.3, 0.5, 0.18, Vector3(0.55, deck_y + 2.19, mast_z), Vector3.ZERO, cam, col, 18)
		VehicleMounts.radar_array(k, m, Vector3(1.0, 0.7, 0.1), Vector3(0.55, deck_y + 1.5, mast_z - 0.42), cam, col, Vector3(0.25, 0, 0))
	else:
		VehicleMounts.radar_array(k, m, Vector3(1.5, 1.05, 0.12), Vector3(0.55, deck_y + 1.95, mast_z - 0.08), cam, col, Vector3(0.3, 0, 0))
		k._box(m, Vector3(0.5, 0.16, 0.3), Vector3(0.55, deck_y + 1.4, mast_z + 0.12), "gunmetal_w")
	k._box(m, Vector3(0.95, 0.75, 0.9), Vector3(-0.6, deck_y + 0.375, mast_z + 0.05), cam, col)
	k._box(m, Vector3(0.8, 0.02, 0.6), Vector3(-0.6, deck_y + 0.76, mast_z + 0.05), "plain_dark", null, Vector3.ZERO, false)
	k._cyl(m, 0.3, 0.3, 0.5, Vector3(-0.6, deck_y + 0.32, mast_z + 0.95), Z90, "rubber", null, 14)
	for s: float in [-1.0, 1.0]:
		k._cyl(m, 0.36, 0.36, 0.03, Vector3(-0.6 + s * 0.27, deck_y + 0.36, mast_z + 0.95), Z90, "gunmetal_w", null, 14)
