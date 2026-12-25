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
	var secs := [[-3.35, 0.06, 0.05, 2.0], [-3.31, 0.26, 0.23, 2.2], [-3.2, 0.43, 0.37, 2.5], [-3.02, 0.57, 0.48, 2.9],
		[-2.78, 0.67, 0.56, 3.0], [-2.48, 0.73, 0.6, 3.2], [-2.15, 0.75, 0.62, 3.3], [1.3, 0.75, 0.62, 3.3],
		[1.75, 0.71, 0.59, 3.1], [2.15, 0.61, 0.51, 2.8], [2.5, 0.46, 0.4, 2.5], [2.8, 0.31, 0.28, 2.3], [3.02, 0.18, 0.17, 2.0]]
	var rings := []
	for q: Variant in secs:
		rings.append(VmBoat._sring(q[1], q[2], yc, q[0], q[3], 24))
	k._add(m, VmBoat._faired(rings), bm, bc, Vector3.ZERO)
	# the raised hatch deck over the crew compartment, and its four hatches
	var hd := VmBoat._rr(1.22, 2.9, -0.5, 0.18, 0.12)
	k._add(m, VehicleModels.solid([VmBoat._ry(hd, 1.3), VmBoat._ry(VmBoat._rr(1.18, 2.86, -0.5, 0.17, 0.11), 1.44)], "boat_sdv_deck", false, 0.03), bm, bc.lightened(0.04), Vector3.ZERO)
	# forward: the pilot's and navigator's canopy, split down the middle, with
	# viewports in its sloped front and sides
	var cb := VmBoat._rr(1.08, 1.22, -1.33, 0.22, 0.08)
	var ct := VmBoat._rr(0.84, 0.84, -1.24, 0.16, 0.06)
	k._add(m, VehicleModels.solid([VmBoat._ry(cb, 1.43), VmBoat._ry(ct, 1.62)], "boat_sdv_canopy", false, 0.03), bm, bc.lightened(0.08), Vector3.ZERO)
	var cin := Vector3(0, 1.45, -1.3)
	for tt: Variant in [[0.08, 0.44], [0.56, 0.92]]:
		VmBoat._panel(k, m, VmBoat._pt(cb, 0, 1.43).lerp(VmBoat._pt(cb, 1, 1.43), tt[0]), VmBoat._pt(cb, 0, 1.43).lerp(VmBoat._pt(cb, 1, 1.43), tt[1]),
			VmBoat._pt(ct, 0, 1.62).lerp(VmBoat._pt(ct, 1, 1.62), tt[1]), VmBoat._pt(ct, 0, 1.62).lerp(VmBoat._pt(ct, 1, 1.62), tt[0]), cin, 0.03, 0.012, "glass", null, 0.0)
	for f: Variant in [[2, 3], [7, 6]]:
		VmBoat._panel(k, m, VmBoat._pt(cb, f[0], 1.43).lerp(VmBoat._pt(cb, f[1], 1.43), 0.08), VmBoat._pt(cb, f[0], 1.43).lerp(VmBoat._pt(cb, f[1], 1.43), 0.45),
			VmBoat._pt(ct, f[0], 1.62).lerp(VmBoat._pt(ct, f[1], 1.62), 0.45), VmBoat._pt(ct, f[0], 1.62).lerp(VmBoat._pt(ct, f[1], 1.62), 0.08), cin, 0.03, 0.012, "glass", null, 0.0)
	VmBoat._rod(k, m, Vector3(0, 1.625, -1.64), Vector3(0, 1.625, -0.84), 0.016, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		VmBoat._rod(k, m, Vector3(s * 0.55, 1.45, -1.8), Vector3(s * 0.55, 1.45, -0.8), 0.018, "gunmetal_w")
		VehicleDoors.pull(k, m, Vector3(s * 0.3, 1.62, -1.0), Vector3.UP, Vector3.BACK, 0.12, 0.01, "gunmetal_w")
	# aft: the passengers' two flat hatches
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.52, 0.04, 1.18), Vector3(s * 0.29, 1.455, 0.33), bm, bc.lightened(0.08))
		k._box(m, Vector3(0.22, 0.012, 0.28), Vector3(s * 0.29, 1.478, 0.08), "glass", null, Vector3.ZERO, false)
		VmBoat._rod(k, m, Vector3(s * 0.56, 1.46, -0.17), Vector3(s * 0.56, 1.46, 0.83), 0.018, "gunmetal_w")
		VehicleDoors.pull(k, m, Vector3(s * 0.12, 1.475, 0.68), Vector3.UP, Vector3.RIGHT, 0.12, 0.008, "gunmetal_w")
	VmBoat._rod(k, m, Vector3(0, 1.45, -0.6), Vector3(0, 1.45, 0.95), 0.02, "gunmetal_w")
	# lifting eyes at the deck's corners
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.05, 1.05]:
			VehicleFittings.lifting_eye(k, m, Vector3(s * 0.48, 1.385, z), PI / 2, 0.05, false)
	# the mast with the periscope head and a comms antenna beside it
	k._add(m, VehicleModels.solid([VmBoat._ry(VmBoat._foil(0.22, 0.5, -2.55), 1.32), VmBoat._ry(VmBoat._foil(0.16, 0.36, -2.47), 1.62)], "boat_sdv_mast"), bm, bc, Vector3.ZERO)
	k._cyl(m, 0.04, 0.04, 0.5, Vector3(0, 1.85, -2.38), Vector3.ZERO, "gunmetal_w", null, 10)
	k._box(m, Vector3(0.09, 0.13, 0.14), Vector3(0, 2.15, -2.39), "gunmetal_w")
	k._box(m, Vector3(0.06, 0.06, 0.012), Vector3(0, 2.17, -2.465), "glass", null, Vector3.ZERO, false)
	VmBoat._rod(k, m, Vector3(0.0, 1.62, -2.18), Vector3(0.0, 2.02, -2.12), 0.012, "gunmetal_w")
	k._cyl(m, 0.03, 0.03, 0.05, Vector3(0.0, 2.04, -2.12), Vector3.ZERO, "gunmetal_w", null, 8, false)
	# nose: the sonar window and two lamps
	k._add(m, Res.sphere(0.5, 16), "glass", null, Vector3(0, yc - 0.08, -3.22), Vector3.ZERO, Vector3(0.62, 0.42, 0.24))
	for s: float in [-1.0, 1.0]:
		VehicleFittings.searchlight(k, m, Vector3(s * 0.36, yc + 0.28, -3.0), Vector3.FORWARD, 0.06, 0.1)
	# the free-flooding hull's vent grilles and panel seams down each side
	for s: float in [-1.0, 1.0]:
		for zc: float in [-1.5, -0.4, 0.7]:
			k._box(m, Vector3(0.012, 0.2, 0.6), Vector3(s * 0.752, yc - 0.12, zc), "plain_dark", Color(0.05, 0.05, 0.05), Vector3.ZERO, false)
			for i in 4:
				k._box(m, Vector3(0.016, 0.018, 0.56), Vector3(s * 0.755, yc - 0.2 + i * 0.055, zc), bm, bc.lightened(0.05), Vector3.ZERO, false)
		k._box(m, Vector3(0.01, 0.012, 3.4), Vector3(s * 0.752, yc + 0.22, -0.4), "gunmetal_w", null, Vector3.ZERO, false)
		for z: float in [-2.05, 1.2]:
			k._box(m, Vector3(0.01, 0.5, 0.012), Vector3(s * 0.752, yc, z), "gunmetal_w", null, Vector3.ZERO, false)
		# the skids it rests on
		k._add(m, VehicleModels.extrude_x("boat_sdv_skid", [-2.5, 0.26, -2.2, 0.0, 1.7, 0.0, 1.95, 0.26], -0.045, 0.045), "metal_dark", null, Vector3(s * 0.42, 0, 0))
	# tail: the cone's end, cruciform fins and the duct round the propeller
	k._cyl(m, 0.04, 0.17, 0.2, Vector3(0, yc, 3.12), Vector3(PI / 2, 0, 0), bm, bc, 12)
	# (the fins carry the duct: their tips end in its wall, not through it)
	var fin := [2.2, 0.3, 3.05, 0.13, 3.24, 0.575, 2.8, 0.6]
	for s: float in [-1.0, 1.0]:
		var vf := []
		for i in range(0, fin.size(), 2):
			vf.append_array([fin[i], s * float(fin[i + 1])])
		k._add(m, VehicleModels.extrude_x("boat_sdv_vfin%d" % int(s), vf, -0.028, 0.028), bm, bc, Vector3(0, yc, 0))
		var hf := []
		for i in range(0, fin.size(), 2):
			hf.append_array([s * float(fin[i + 1]), fin[i]])
		k._add(m, VehicleModels.loft("boat_sdv_hfin%d" % int(s), hf, hf, -0.028, 0.028), bm, bc, Vector3(0, yc, 0))
	# (the duct is a moulded ring of aerofoil section, smooth all round: a
	# six-sided section stretched along the axis read as a faceted hoop)
	k._add(m, VehicleMarine._ring(0.57, 0.04, 28, 10), bm, bc, Vector3(0, yc, 3.1), Vector3(PI / 2, 0, 0), Vector3(1.0, 4.6, 1.0))
	VmBoat._prop(k, m, Vector3(0, yc, 2.98), 0.48, 5, "metal_dark")
	k._team_mark(m, team, Vector3(0.62, 1.37, -0.5), Vector3(0.012, 0.08, 0.5))
