class_name VmSam
extends RefCounted
## The missile battery the area air defence trucks carry on their decks (the
## MIM-145 Defender's HEMTT, the S-750 Rhea's Typhoon-K): a pack of sealed
## canisters on a turntable that swings onto the target and rises to fire,
## and behind the cab the radar that finds it - a flat array on a mast - with
## the generator and the cable drum that run it.

const Z90 := Vector3(0, 0, PI / 2)  # a cylinder lying along X
const X90 := Vector3(PI / 2, 0, 0)  # one lying along Z, fore and aft
## Where the pack hinges, from the turntable's foot: what it swings up about,
## and so what the missiles' way out of it swings about too (Vehicle.pack_mouth).
const HINGE := Vector3(0, 0.74, 0.7)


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
	# the feet of the two elevating rams
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.2, 0.16, 0.3), Vector3(s * 0.32, 0.38, -0.45), "gunmetal_w")
	# the blast plate behind the pack, canted to throw the motor's flame up and
	# away from the deck, and the junction box the firing cables run to
	k._box(t, Vector3(pack.x * 0.9, 0.62, 0.05), Vector3(0, 0.5, 1.2), "gunmetal_w", null, Vector3(-0.5, 0, 0))
	k._box(t, Vector3(0.34, 0.26, 0.2), Vector3(-0.42, 0.44, -0.62), cam, col)
	# the pack: sealed canisters side by side in an open cradle, hinged at its
	# back end. Each is a missile's shipping box and its launch rail in one, so
	# they are separate boxes with daylight between them, not one slab: banded
	# with stiffening hoops, a pale frangible cover on the mouth the missile
	# breaks through, a dark blow-out panel at the back. The Rhea's are round
	# tubes (`dome`), the Defender's square.
	var e := k._pivot(t, HINGE)
	k.elev = e
	var cy := pack.y * 0.5 - 0.06
	var cz := -pack.z * 0.5 + 0.35
	var front := cz - pack.z * 0.5
	var cw := pack.x / cols
	var ch := pack.y / rows
	var gap := 0.06
	var r := minf(cw, ch) * 0.5 - gap * 0.5
	var cover := Color(0.6, 0.58, 0.48) if not dome else Color(0.5, 0.49, 0.42)
	var hoops: Array[float] = [front + 0.3, cz, cz + pack.z * 0.5 - 0.3]
	for i in cols:
		for j in rows:
			var x := -pack.x * 0.5 + cw * (i + 0.5)
			var y := cy - pack.y * 0.5 + ch * (j + 0.5)
			if dome:
				k._cyl(e, r, r, pack.z, Vector3(x, y, cz), X90, cam, col, 14)
				for hz in hoops:
					k._cyl(e, r + 0.025, r + 0.025, 0.07, Vector3(x, y, hz), X90, "gunmetal_w", null, 14)
				# (the domed cap over the mouth, and the flat one behind)
				k._cyl(e, r * 0.62, r * 0.98, 0.1, Vector3(x, y, front - 0.05), X90, "paint", cover, 14)
				k._cyl(e, r * 0.9, r * 0.9, 0.04, Vector3(x, y, cz + pack.z * 0.5 + 0.02), X90, "plain_dark", null, 14)
			else:
				k._box(e, Vector3(cw - gap, ch - gap, pack.z), Vector3(x, y, cz), cam, col)
				for hz in hoops:
					k._box(e, Vector3(cw - gap + 0.04, ch - gap + 0.04, 0.07), Vector3(x, y, hz), "gunmetal_w")
				k._box(e, Vector3(cw - gap - 0.05, ch - gap - 0.05, 0.03), Vector3(x, y, front - 0.015), "paint", cover)
				k._box(e, Vector3(cw - gap - 0.08, ch - gap - 0.08, 0.03), Vector3(x, y, cz + pack.z * 0.5 + 0.015), "plain_dark")
	# the cradle they are strapped into: two rails underneath, cross-members and
	# uprights at each hoop, a strap over the top, and the lugs it hinges on
	for s: float in [-1.0, 1.0]:
		k._box(e, Vector3(0.09, 0.1, pack.z - 0.15), Vector3(s * (pack.x * 0.5 - 0.14), -0.11, cz), "gunmetal_w")
		k._box(e, Vector3(0.16, 0.24, 0.24), Vector3(s * (pack.x * 0.5 - 0.14), -0.04, 0.0), "gunmetal_w")
	for hz in hoops:
		k._box(e, Vector3(pack.x + 0.12, 0.07, 0.09), Vector3(0, -0.1, hz), "gunmetal_w")
		k._box(e, Vector3(pack.x + 0.12, 0.035, 0.07), Vector3(0, cy + pack.y * 0.5 + 0.02, hz), "gunmetal_w")
		for s: float in [-1.0, 1.0]:
			k._box(e, Vector3(0.045, pack.y + 0.1, 0.07), Vector3(s * (pack.x * 0.5 + 0.04), cy - 0.02, hz), "gunmetal_w")
	# the two rams that lift it: fixed to the pack, they meet their feet on the
	# turntable when it is raised (lying down, their lower ends are out of
	# sight in the turntable under the pack)
	for s: float in [-1.0, 1.0]:
		var top := Vector3(s * 0.32, -0.14, -1.35)
		var foot := Vector3(s * 0.32, -1.08, -0.53)
		VehicleMounts.boom(k, e, top, foot, 0.05, 0.05, "plain_dark")
		VehicleMounts.boom(k, e, top.lerp(foot, 0.45), foot, 0.11, 0.11, "gunmetal_w")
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
