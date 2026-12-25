class_name VmSdv
extends RefCounted
## SDV: one of VmBoat's models (VmBoat.build picks it by key).
## Conventions and shared parts as in VmBoat.


## SEAL Delivery Vehicle Mk 8 Mod 1: a free-flooding torpedo of a hull with a
## squarish section, four canopy hatches over the crew compartment, a mast
## with the periscope, a ducted propeller with cruciform control fins aft,
## and skids under it to sit on.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var bm := "plain_dark"
	var bc := Color(0.1, 0.1, 0.105)
	var yc := 0.78
	# the hull whole, with its hatches, canopy, skids, fins and duct
	VehiclePhotoBody.add(k, "sdv", Color.WHITE)
	# the mast with the periscope head and a comms antenna beside it
	k._add(m, VehicleModels.solid([VmBoat._ry(VmBoat._foil(0.22, 0.5, -2.55), 1.32), VmBoat._ry(VmBoat._foil(0.16, 0.36, -2.47), 1.62)], "boat_sdv_mast"), bm, bc, Vector3.ZERO)
	k._cyl(m, 0.04, 0.04, 0.5, Vector3(0, 1.85, -2.38), Vector3.ZERO, "gunmetal_w", null, 10)
	k._box(m, Vector3(0.09, 0.13, 0.14), Vector3(0, 2.15, -2.39), "gunmetal_w")
	k._box(m, Vector3(0.06, 0.06, 0.012), Vector3(0, 2.17, -2.465), "glass", null, Vector3.ZERO, false)
	VmBoat._rod(k, m, Vector3(0.0, 1.62, -2.18), Vector3(0.0, 2.02, -2.12), 0.012, "gunmetal_w")
	k._cyl(m, 0.03, 0.03, 0.05, Vector3(0.0, 2.04, -2.12), Vector3.ZERO, "gunmetal_w", null, 8, false)
	VmBoat._prop(k, m, Vector3(0, yc, 3.1), 0.55, 5, "metal_dark")
	k._team_mark(m, team, Vector3(0.62, 1.37, -0.5), Vector3(0.012, 0.08, 0.5))
