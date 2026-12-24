class_name VmTaru
extends RefCounted
## Mi-290 Taru: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## Mi-290 Taru: a CH-54 Tarhe's skeletal sky-crane - a glazed cab hung off
## the front of a narrow spine, four long legs splayed out to the wheels -
## under a Ka-226's coaxial rotors (no tail rotor; a twin-finned tailplane),
## two engines on the spine, the transport pod slung underneath on its
## hooks.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var mat := "camo_tank_rebel"
	var col: Variant = null
	if team != 1:
		mat = "aircraft"
		col = VmHeli.NATO_GREY
	# the spine
	var sp := VmHeli.Hull.new([
		[-5.7, 3.45, 0.6, 0.55, 0.58],
		[-4.2, 3.45, 0.66, 0.62, 0.6],
		[1.6, 3.45, 0.66, 0.62, 0.6],
		[4.0, 3.5, 0.5, 0.48, 0.42],
		[7.7, 3.6, 0.28, 0.3, 0.25],
		[8.5, 3.62, 0.2, 0.22, 0.18],
	], 8, 3.0, PI / 8)
	VmHeli._hull(k, m, sp, "heli_ta_spine", mat, col)
	VmHeli._patch(k, m, sp, "heli_ta_keel", -4.0, 4.5, 5.35, 5.65, "gunmetal_w", null, 0.012, 0.03, 1.0)
	# the cab, glazed all round its nose
	var cab := VmHeli.Hull.new([
		[-8.3, 3.0, 0.1, 0.1, 0.1],
		[-8.05, 3.0, 0.68, 0.6, 0.6],
		[-7.45, 3.05, 0.98, 0.86, 0.84],
		[-6.2, 3.12, 1.04, 0.9, 0.88],
		[-5.3, 3.2, 0.95, 0.82, 0.76],
		[-4.7, 3.3, 0.7, 0.68, 0.5],
	], 14, 2.2)
	# (its two pilots sit side by side up in the glazed nose, their helmets
	# under its top: the cab's roof comes down under the glazing and it is
	# clear, where an opaque sheet read as a navy box with nobody flying; the
	# side and chin windows stay tinted; wrecks as they were)
	var crew := not (k.wreck or k.burnt)
	VmHeli._hull(k, m, VmHeli._sunk(cab, -8.1, -6.55, 0.3, true) if crew else cab, "heli_ta_cab" + ("_pit" if crew else ""), mat, col)
	if crew:
		var ws: Variant = VmHeli._pane(k, m, cab, "heli_ta_wind", -8.3, -6.55, -0.7, 7.7, null, 0.012, 0.05, 1.0)
		VmHeli._pilots(k, m, "heli_ta_pit", ws, [[-7.95, 3.05, 0.22, 0.5, 0.4, 2.0, 2.0, 0.25], [-7.4, 3.08, 0.32, 0.7, 0.45, 2.0, 2.0, 0.45],
			[-6.6, 3.12, 0.34, 0.78, 0.45, 2.0, 2.0, 0.5]], -6.9)
	else:
		VmHeli._patch(k, m, cab, "heli_ta_wind", -8.3, -6.55, -0.7, 7.7, "glass", null, 0.012, 0.05, 1.0)
	VmHeli._patch(k, m, cab, "heli_ta_chin", -8.2, -6.6, -2.9, -1.3, "glass", null, 0.012, 0.05)
	for t: float in [1.7, 3.5, 5.3]:
		VmHeli._patch(k, m, cab, "heli_ta_post%d" % int(t * 10), -8.25, -6.55, t - 0.07, t + 0.07, mat, col, 0.022, 0.02, 1.0)
	VmHeli._patch(k, m, cab, "heli_ta_cpost", -8.2, -6.6, -2.15, -2.05, mat, col, 0.022, 0.02)
	VmHeli._patch(k, m, cab, "heli_ta_bow", -6.65, -6.5, -3.2, 10.2, mat, col, 0.026, 0.03, 1.0)
	VmHeli._patch(k, m, cab, "heli_ta_side", -6.3, -5.35, -0.6, 2.4, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, m, cab, "heli_ta_dseam", -6.42, -6.38, -2.4, 2.6, "gunmetal_w", null, 0.01)
	k._box(m, Vector3(0.9, 0.5, 0.04), Vector3(0, 2.75, -4.85), "glass", null, Vector3(0.5, 0, 0), false)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.35, 3.0, -8.1), Vector3(s * 0.35, 2.98, -8.7), 0.018, "steel", null)
		VehicleFrames.step(k, m, Vector3(s * 0.95, 2.28, -5.8), Vector2(0.14, 0.3))
	# the engines and the gearbox fairing on the spine
	k._add(m, VehicleModels.loft("heli_ta_top", [-0.55, -4.4, 0.55, -4.4, 0.62, -3.6, 0.62, 0.8, 0.4, 1.4, -0.4, 1.4, -0.62, 0.8, -0.62, -3.6],
		[-0.3, -3.9, 0.3, -3.9, 0.4, -3.2, 0.4, 0.4, 0.22, 0.95, -0.22, 0.95, -0.4, 0.4, -0.4, -3.2], 3.95, 4.62, 0.07), mat, col, Vector3.ZERO)
	VmHeli._skirt(k, m, sp, "heli_ta_rskirt", [-0.55, -4.4, 0.55, -4.4, 0.62, -3.6, 0.62, 0.8, 0.4, 1.4, -0.4, 1.4, -0.62, 0.8, -0.62, -3.6], 3.95, 0.22, mat, col)
	VmHeli._cowl_top(k, m, [-0.3, -3.9, 0.3, -3.9, 0.4, -3.2, 0.4, 0.4, 0.22, 0.95, -0.22, 0.95, -0.4, 0.4, -0.4, -3.2], 4.62, 0.07, [-3.0, -1.6, -0.4], VmHeli._patchwork(k, 4, 1), mat, col)
	var eng := VmHeli.Hull.new([[-3.7, 4.36, 0.26, 0.26, 0.26], [-3.45, 4.36, 0.36, 0.36, 0.36], [-0.7, 4.36, 0.36, 0.36, 0.36], [-0.2, 4.36, 0.27, 0.27, 0.27]], 10, 2.2)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.cowling(k, m, eng.sections(), Vector3(s * 0.66, 0, 0), mat, col)
		VehicleAircraft.intake_face(k, m, Vector3(s * 0.66, 4.36, -3.71), 0.24, Vector3.FORWARD, 0.1)
		VehicleAircraft.turbine_exhaust(k, m, Vector3(s * 0.66, 4.36, -0.25), Vector3(s * 0.95, 4.42, 0.25), 0.2, 0.17)
		k._team_mark(m, team, Vector3(s * 0.4, 3.62, 5.6), Vector3(0.02, 0.24, 0.9))
		# the engines' soot streaking back along the spine's roof
		VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(s * 0.42, 4.1, 1.45), Vector3.UP, Vector3.BACK, VmHeli._roof_skin(sp)), VehicleAircraft.soot(2.6, 0.34, mat, col), mat)
	# stars on the spine's flanks, the bort number on the cab's
	var style := VmHeli._insignia_style(team)
	VmHeli._flank_paint(k, m, sp, 3.2, 3.47, VehicleAircraft.insignia(style, 0.3, (col as Color).darkened(0.45) if col is Color else Color(0.2, 0.2, 0.18), col if col is Color else VmHeli.CSAT_SAND))
	if team == 1:
		VmHeli._flank_paint(k, m, cab, -5.8, 2.66, VmHeli._bort(VmHeli._number(k, "21", ["123456789", "0123456789"], 17), 0.34), 0.0, 0)
	VehicleRotors.mast(k, m, Vector3(0, 5.3, -1.0), 0.17, 0.2, 1.5, [Vector2(4.66, 0.34)])
	VehicleFittings.dome_light(k, m, Vector3(0, 4.08, 2.6), 0.07, VmHeli._beacon(k))
	VehicleFittings.antenna(k, m, Vector3(0, 4.0, 3.4), 0, Vector3(0, 0.35, 0.3), 0.012, "gunmetal_w", null, "whip")
	# the tailplane with its twin fins, a ventral fin
	VmHeli._tailplane(k, m, Vector3(0, 3.62, 7.58), 0.84, 0.74, 1.55, 0.075, mat, col, 0.06)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("heli_ta_fin", [7.5, 3.15, 8.4, 3.15, 8.62, 4.35, 7.95, 4.35], -0.035, 0.035), mat, col, Vector3(s * 1.55, 0, 0))
	k._add(m, VehicleModels.extrude_x("heli_ta_vent", [7.6, 3.45, 8.45, 3.45, 8.6, 2.95, 8.1, 2.9], -0.04, 0.04), mat, col, Vector3.ZERO)
	# the legs: long oleo struts splayed out from the spine, braced
	for s: float in [-1.0, 1.0]:
		for lz: Array in [[-4.25, -4.55, 2.45], [3.7, 4.3, 2.6]]:
			var top := Vector3(s * 0.55, 3.05, float(lz[0]))
			var axle := Vector3(s * float(lz[2]), 0.42, float(lz[1]))
			# the strut runs down to the axle's fitting over the wheel; one
			# brace meets its barrel, the other its gland nut
			var foot := axle + Vector3(0, 0.25, 0)
			VehicleAircraft.gear_leg(k, m, top, foot, 0.085, Color(0.25, 0.27, 0.24))
			VmHeli._tube(k, m, Vector3(s * 0.3, 2.9, float(lz[0]) + (0.9 if float(lz[0]) < 0.0 else -0.9)), top.lerp(foot, 0.45), 0.05, "gunmetal_w", null, 6)
			VmHeli._tube(k, m, Vector3(s * 0.45, 2.88, float(lz[0])), top.lerp(foot, 0.62), 0.04, "gunmetal_w", null, 6)
			k._box(m, Vector3(0.1, 0.12, 0.38), axle + Vector3(-s * 0.05, 0.28, 0), "gunmetal_w")
			k._wheel(m, axle, 0.42, 0.3)
	# the transport pod on its four hooks
	var pod := VmHeli.Hull.new([
		[-3.45, 1.6, 1.0, 0.8, 0.8],
		[-3.2, 1.6, 1.25, 1.0, 1.0],
		[2.95, 1.6, 1.25, 1.0, 1.0],
		[3.2, 1.6, 1.05, 0.85, 0.85],
	], 8, 6.0, PI / 8)
	VmHeli._hull(k, m, pod, "heli_ta_pod", mat, col)
	# the pod's roof, the face the battle camera sees: riveted sheet panels on
	# the frames under it (a joint over every frame, seams down either side
	# of the lifting beam), a refitted panel or two in another shade, and
	# the ventilation louvres a cabin carrying people needs
	var roof_y := 2.575
	var roof: Array = []
	var bounds: Array = [-3.1]
	for z: float in [-2.0, -0.8, 0.4, 1.6]:
		roof.append([Vector2(z, -0.86), Vector2(z, 0.86)])
		bounds.append(z)
	bounds.append(2.85)
	for x: float in [-0.86, -0.56, 0.56, 0.86]:
		roof.append([Vector2(-3.1, x), Vector2(2.85, x)])
	roof.append([Vector2(-3.1, -0.86), Vector2(-3.1, 0.86)])
	roof.append([Vector2(2.85, -0.86), Vector2(2.85, 0.86)])
	var refit := PackedVector2Array()
	for i: int in VmHeli._patchwork(k, 5, 23):
		var lane: float = [0.56, -0.86][i % 2]
		refit.append_array(VehicleAircraft._fill(PackedVector2Array([Vector2(bounds[i], lane), Vector2(bounds[i + 1], lane), Vector2(bounds[i + 1], lane + 0.3), Vector2(bounds[i], lane + 0.3)])))
	var pbase: Color = col if col is Color else MaterialPresets.of(mat).get("col_a", Color(0.5, 0.5, 0.5))
	var pod_layers: Array = []
	if refit.size() >= 3:
		pod_layers.append([refit, pbase.darkened(0.16), mat])
	pod_layers.append([VehicleAircraft.lines(roof, 0.02), pbase.darkened(0.5), mat])
	VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(0, roof_y, 0), Vector3.UP, Vector3.BACK), pod_layers, mat)
	for g: Vector2 in [Vector2(0.7, -1.4), Vector2(-0.7, 1.0)]:
		VehicleFittings.grille(k, m, Vector3(g.x, roof_y + 0.03, g.y), Vector2(0.22, 0.42), Vector3(-PI / 2, 0, 0), mat, col, 5)
	for i in 4:
		var zc := -2.4 + i * 1.6
		VmHeli._patch(k, m, pod, "heli_ta_pw%d" % i, zc - 0.25, zc + 0.25, -0.33, -0.05, "glass", null, 0.012)
	for z: float in [-0.6, 0.45]:
		VmHeli._patch(k, m, pod, "heli_ta_pdoor%d" % int(z * 10 + 10), z - 0.014, z + 0.014, -0.95, 0.75, "gunmetal_w", null, 0.008, 0.03, -1.0)
	VmHeli._patch(k, m, pod, "heli_ta_pdwin", -0.4, 0.25, -0.35, -0.08, "glass", null, 0.012, 0.03, -1.0)
	# the rear doors: their frame, the leaf, the split between the two halves
	k._box(m, Vector3(2.2, 1.7, 0.03), Vector3(0, 1.6, 3.21), "gunmetal_w", null, Vector3.ZERO, false)
	VehicleDoors.leaf(k, m, Vector3(2.1, 1.6, 0.04), Vector3(0, 1.6, 3.22), mat, col)
	k._box(m, Vector3(0.03, 1.6, 0.05), Vector3(0, 1.6, 3.25), "gunmetal_w", null, Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.05, 0.05, 0.4), Vector3(s * 1.27, 0.95, -0.1), "gunmetal_w", null, Vector3.ZERO, false)
		k._box(m, Vector3(0.24, 0.04, 0.5), Vector3(s * 1.3, 0.62, -0.1), "gunmetal_w")
		for z: float in [-2.6, 2.4]:
			VmHeli._tube(k, m, Vector3(s * 0.4, 2.6, z), Vector3(s * 0.3, 2.95, z), 0.05, "gunmetal_w", null, 6)
			k._box(m, Vector3(0.3, 0.08, 0.3), Vector3(s * 0.4, 2.62, z), "gunmetal_w")
	k.sling_eye = Vector3(0, 2.62, -0.1)
	k._box(m, Vector3(0.9, 0.05, 6.0), k.sling_eye, "gunmetal_w")
	# the coaxial rotors: three blades each, turning against each other
	VmHeli._rotor(k, m, Vector3(0, 4.98, -1.0), 3, 7.5, 0.48, true, 0.0, 0.02, 0.36, 0)
	var up := VmHeli._rotor(k, m, Vector3(0, 6.08, -1.0), 3, 7.5, 0.48, false, PI / 3, 0.012, 0.36, 0)
	VehicleRotors.hub_cap(k, up, Vector3(0, 0.2, 0), 0.16, 0.32, 0.22, 10, mat, col)
