class_name VmCoreHelis
extends RefCounted
## The AH-64D Apache and the UH-60 Black Hawk, the "gunship" and "heli"
## keys (VmCore's core roster).
## Conventions and shared parts as in VmCore, which picks the builder by key.


## The helicopters are built at full scale inside a node scaled down to the
## size the originals had (the rotors and the gun turret are inside it too).
const HELI_SCALE := 0.65
## US Army helicopter drab, and the sand they wear for the other side.
const HELO_DRAB := Color(0.25, 0.27, 0.22)
const HELO_SAND := Color(0.47, 0.44, 0.38)


## The scaled airframe node the helicopter is built in.
static func _airframe(k: VehicleModels) -> Node3D:
	var b := k._pivot(k.root, Vector3.ZERO)
	b.scale = Vector3.ONE * HELI_SCALE
	return b


## AH-64D Apache Longbow: the narrow fuselage with the stepped tandem
## cockpit of flat panes (the gunner low in front, the pilot high behind),
## the avionics bays bulging along its lower flanks, the TADS/PNVS sensor
## turrets on the nose and the M230 chain gun in its turret under the chin;
## the two engines slung either side of the gearbox fairing with their
## exhaust suppressors, stub wings with a Hellfire rack outboard and a
## 19-tube rocket pod inboard each side, the four-blade rotor under the
## Longbow radar dome, the tail rotor on the left of the swept fin, the
## stabilator low at the back, fixed main gear and the tailwheel.
static func apache(k: VehicleModels, team: int) -> void:
	var b := _airframe(k)
	var mat := "aircraft"
	var col: Color = HELO_DRAB if team != 1 else HELO_SAND
	var h := VmHeli.Hull.new([
		[-6.05, 1.28, 0.16, 0.16, 0.16],
		[-5.8, 1.32, 0.4, 0.38, 0.4],
		[-5.25, 1.4, 0.48, 0.55, 0.5, 0.9, 1.0],
		[-4.2, 1.5, 0.5, 0.52, 0.58, 0.9, 1.0],
		[-3.0, 1.56, 0.52, 0.62, 0.62, 0.88, 1.0],
		[-1.6, 1.66, 0.58, 0.82, 0.68, 0.8, 1.0],
		[0.4, 1.78, 0.56, 0.86, 0.64, 0.75, 1.0],
		[1.7, 1.98, 0.42, 0.6, 0.44],
		[3.2, 2.12, 0.3, 0.4, 0.3],
		[6.9, 2.3, 0.2, 0.27, 0.2],
		[8.05, 2.36, 0.15, 0.22, 0.15],
	], 12, 2.4)
	VmHeli._hull(k, b, h, "core_ah_body", mat, col)
	# the stepped canopy: the gunner's low in front, the pilot's high behind,
	# the blast shield between them; the fairing over the gearbox behind
	VmHeli._canopy(k, b, "core_ah_can1", [-0.42, -5.32, 0.42, -5.32, 0.5, -3.92, -0.5, -3.92], [-0.25, -4.92, 0.25, -4.92, 0.33, -3.96, -0.33, -3.96], 1.97, 2.5, mat, col, 0.03)
	VmHeli._canopy(k, b, "core_ah_can2", [-0.5, -3.96, 0.5, -3.96, 0.56, -2.56, -0.56, -2.56], [-0.29, -3.66, 0.29, -3.66, 0.35, -2.62, -0.35, -2.62], 2.08, 2.92, mat, col, 0.03)
	k._add(b, VehicleModels.loft("core_ah_spine", [-0.56, -2.62, 0.56, -2.62, 0.62, 1.3, -0.62, 1.3], [-0.36, -2.6, 0.36, -2.6, 0.4, 0.85, -0.4, 0.85], 2.2, 2.94), mat, col, Vector3.ZERO)
	# the avionics bays along the lower flanks, their access panel seams
	for s: float in [-1.0, 1.0]:
		k._add(b, VehicleModels.loft("core_ah_bay%d" % int(s), VmHeli._mx([0.38, -3.85, 0.78, -3.55, 0.9, -0.7, 0.38, -0.7], s),
			VmHeli._mx([0.38, -4.45, 0.74, -4.15, 0.8, -0.9, 0.38, -0.9], s), 1.0, 1.92), mat, col, Vector3.ZERO)
		for z: float in [-3.0, -2.0]:
			VmCore._bx(k, b, Vector3(0.015, 0.8, 0.025), Vector3(s * 0.86, 1.45, z), "gunmetal_w", null, Vector3(0, 0, -s * 0.07), false)
		# the radar warning receivers on the nose
		VmCore._bx(k, b, Vector3(0.08, 0.12, 0.16), Vector3(s * 0.42, 1.55, -5.55), "gunmetal_w", null, Vector3(0, s * 0.5, 0))
	# --- the nose: the TADS drum with its two sensor heads, the PNVS above
	k._cyl(b, 0.3, 0.3, 0.44, Vector3(0, 1.1, -6.3), Vector3.ZERO, mat, col, 16)
	k._add(b, Res.sphere(0.3, 14), mat, col, Vector3(0, 1.32, -6.3), Vector3.ZERO, Vector3(1.0, 0.35, 1.0))
	for s: float in [-1.0, 1.0]:
		VmCore._bx(k, b, Vector3(0.18, 0.34, 0.46), Vector3(s * 0.38, 1.1, -6.28), mat, col)
		if not k.burnt:
			VmCore._bx(k, b, Vector3(0.12, 0.22, 0.02), Vector3(s * 0.38, 1.1, -6.52), "glass", null, Vector3.ZERO, false)
	if not k.burnt:
		VmCore._bx(k, b, Vector3(0.22, 0.14, 0.02), Vector3(0, 1.08, -6.6), "glass", null, Vector3.ZERO, false)
	k._cyl(b, 0.15, 0.17, 0.26, Vector3(0, 1.7, -6.0), Vector3.ZERO, mat, col, 12)
	if not k.burnt:
		VmCore._bx(k, b, Vector3(0.14, 0.12, 0.02), Vector3(0, 1.7, -6.16), "glass", null, Vector3.ZERO, false)
	# wire cutters over the canopy and under the chin
	VehicleAircraft.wire_cutter(k, b, Vector3(0.025 * 1.6, (Vector3(0, 2.75, -5.25) - Vector3(0, 2.48, -4.95)).length(), 0.025 * 3), (Vector3(0, 2.48, -4.95) + Vector3(0, 2.75, -5.25)) * 0.5, VehicleFrames.aim(Vector3(0, 2.75, -5.25) - Vector3(0, 2.48, -4.95)).get_euler())
	VehicleAircraft.wire_cutter(k, b, Vector3(0.025 * 1.6, (Vector3(0, 0.66, -5.62) - Vector3(0, 0.84, -5.3)).length(), 0.025 * 3), (Vector3(0, 0.84, -5.3) + Vector3(0, 0.66, -5.62)) * 0.5, VehicleFrames.aim(Vector3(0, 0.66, -5.62) - Vector3(0, 0.84, -5.3)).get_euler())
	# --- the engines either side of the gearbox fairing: the nacelles on
	# their pylons, the dark intakes, the exhaust suppressors turned out
	var eng := VmHeli.Hull.new([[-1.45, 2.58, 0.24, 0.24, 0.24], [-1.25, 2.58, 0.36, 0.36, 0.36], [0.9, 2.58, 0.38, 0.38, 0.36], [1.5, 2.58, 0.3, 0.3, 0.28]], 12, 2.2)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.cowling(k, b, eng.sections(), Vector3(s * 0.98, 0, 0), mat, col)
		VehicleAircraft.intake_face(k, b, Vector3(s * 0.98, 2.58, -1.47), 0.25, Vector3.FORWARD, 0.08)
		VmCore._bx(k, b, Vector3(0.5, 0.26, 2.0), Vector3(s * 0.68, 2.42, -0.15), mat, col)
		VehicleAircraft.turbine_exhaust(k, b, Vector3(s * 0.98, 2.56, 1.4), Vector3(s * 1.3, 2.38, 2.05), 0.28, 0.22, mat, col)
	# --- stub wings: Hellfires outboard, rocket pods inboard, rails at the tips
	for s: float in [-1.0, 1.0]:
		k._add(b, VehicleModels.loft("core_ah_wing%d" % int(s), VmHeli._mx([0.0, -0.95, 2.05, -0.72, 2.05, 0.2, 0.0, 0.36], s),
			VmHeli._mx([0.0, -0.93, 2.05, -0.7, 2.05, 0.18, 0.0, 0.34], s), -0.08, 0.08), mat, col, Vector3(s * 0.55, 1.88, 0), Vector3(0, 0, -s * 0.05))
		for px: float in [1.48, 2.28]:
			VehicleAircraft.hardpoint(k, b, Vector3(s * px, 1.83 - (px - 0.55) * 0.05, -0.3), 0.74, 0.26, null, 0.0, 0.1, "gunmetal_w", 0.04)
		VmHeli._rocket_pod(k, b, Vector3(s * 1.48, 1.32, -0.42), 0.21, 1.62, "paint", Color(0.3, 0.32, 0.27), 19)
		VmHeli._hellfires(k, b, Vector3(s * 2.28, 1.62, -0.3), 4)
		VmCore._bx(k, b, Vector3(0.14, 0.14, 0.86), Vector3(s * 2.66, 1.76, -0.3), "gunmetal_w")
		VehicleFittings.nav_light(k, b, Vector3(s * 2.66, 1.85, -0.75), Vector3(0.05, 0.05, 0.06), s)
		k._team_mark(b, team, Vector3(s * 0.31, 2.2, 4.6), Vector3(0.02, 0.22, 0.9))
	# --- the tail: the swept fin, the tail rotor on its left, the stabilator
	# low at the back, the tailwheel under the fin
	k._add(b, VehicleModels.extrude_x("core_ah_fin", [6.7, 2.36, 7.95, 2.3, 8.55, 4.25, 7.95, 4.3], -0.09, 0.09), mat, col, Vector3.ZERO)
	VmCore._bx(k, b, Vector3(0.24, 0.3, 0.42), Vector3(-0.12, 3.96, 8.12), mat, col)
	VmHeli._tail_rotor(k, b, Vector3(-0.3, 3.96, 8.12), 4, 1.4, 0.24, -1.0, 0.3)
	VmCore._bx(k, b, Vector3(3.3, 0.07, 0.78), Vector3(0, 2.42, 8.02), mat, col)
	VehicleFittings.dome_light(k, b, Vector3(0, 4.32, 8.0), 0.06, Color(0.55, 0.08, 0.06))
	VehicleAircraft.tailwheel(k, b, Vector3(0, 2.12, 7.45), Vector3(0, 0.25, 7.98), Vector2(0.25, 0.15), 0.06)
	k._wheel(b, Vector3(0, 0.25, 7.98), 0.25, 0.15)
	# --- main gear: trailing arms off the bays, the shock struts
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.trailing_gear(k, b, Vector3(s * 0.8, 1.02, -3.55), Vector3(s * 0.84, 1.5, -3.2), Vector3(s * 1.12, 0.34, -3.05), Vector2(0.34, 0.22), 0.07, 0.055, "gunmetal_w", null, Vector3.ZERO, "paint", null, null, 0.0, 8, Vector2(0.26, 0.21))
		k._wheel(b, Vector3(s * 1.12, 0.34, -3.05), 0.34, 0.22)
	# --- the M230 chain gun in its turret under the chin, its feeder and
	# ammunition chute on the right
	var t := k._pivot(b, Vector3(0, 0.92, -3.85))
	k.turret = t
	VehicleAircraft.chin_turret(k, t, Vector3(0, 0.02, 0), Vector2(0.24, 0.28), 0.16, Vector3(0, -0.2, -0.05), Vector3(0.24, 0.26, 0.56), mat, col, 1.0)
	VehicleWeapons.autocannon(k, t, Vector3(0, -0.22, -0.31), Vector3(0, -0.22, -1.99), Vector2(0.062, 0.42), Vector2(0.036, 0.036), Vector2(0.058, 0.18))
	k.mg_tip = k._tip(t, Vector3(0, -0.22, -2.01))
	# --- the mast, the rotor and the Longbow radar dome over it
	VehicleRotors.mast(k, b, Vector3(0, 3.33, -1.2), 0.16, 0.22, 0.9)
	VmHeli._rotor(k, b, Vector3(0, 3.82, -1.2), 4, 7.3, 0.53, true, PI / 4, 0.02, 0.36, 1)
	k._cyl(b, 0.09, 0.11, 0.42, Vector3(0, 4.17, -1.2), Vector3.ZERO, "gunmetal_w", null, 8)
	k._cyl(b, 0.56, 0.56, 0.16, Vector3(0, 4.45, -1.2), Vector3.ZERO, mat, col, 18)
	k._add(b, Res.sphere(0.56, 16), mat, col, Vector3(0, 4.52, -1.2), Vector3.ZERO, Vector3(1.0, 0.32, 1.0))
	k._add(b, Res.sphere(0.56, 16), mat, col, Vector3(0, 4.38, -1.2), Vector3.ZERO, Vector3(1.0, 0.18, 1.0))
	# antennas along the boom
	VehicleFittings.antenna(k, b, Vector3(0, 2.5, 3.4), 0.0, Vector3(0, 0.28, 0.3), 0.014, "gunmetal_w", null, "whip")
	VmCore._bx(k, b, Vector3(0.03, 0.18, 0.26), Vector3(0, 1.0, 1.2), "gunmetal_w")


## A 230-gallon external fuel tank along z, centred at pos: the barrel with
## its rounded ends, the filler cap, the adapter it hangs from.
static func _fuel_tank(k: VehicleModels, p: Node3D, pos: Vector3, r: float, ln: float, mat: String, col: Variant) -> void:
	VehicleAircraft.pod(k, p, pos, VehicleAircraft.tank_stations(-ln * 0.35, ln * 0.35, r, r * 1.68, r * 1.47), mat, col, [-ln * 0.35, ln * 0.35], VehicleAircraft.POD_TANK, 0, [], Vector3(0.06, 0.13, ln * 0.4))


## UH-60 Black Hawk: the rounded nose and the big two-pane windscreen with
## the eyebrow windows over it, the cockpit doors, the gunners' windows, the
## wide cabin with its big sliding doors; the engines either side of the
## gearbox on the roof with their exhaust suppressors, the four-blade rotor
## with swept tips and the bifilar absorber on its hub, the long tapering
## boom with the swept pylon, the canted tail rotor high on its right and
## the big stabilator low across it; fixed main gear on drag beams, the
## tailwheel; the stores wings with a fuel tank each side.
static func blackhawk(k: VehicleModels, team: int) -> void:
	var b := _airframe(k)
	var mat := "aircraft"
	var col: Color = HELO_DRAB if team != 1 else HELO_SAND
	var dark := Color(0.06, 0.06, 0.06)
	var h := VmHeli.Hull.new([
		[-7.0, 1.28, 0.12, 0.12, 0.14],
		[-6.8, 1.3, 0.55, 0.42, 0.5],
		[-6.35, 1.38, 0.88, 0.7, 0.72],
		[-5.7, 1.48, 1.06, 0.92, 0.84],
		[-4.8, 1.55, 1.14, 1.0, 0.9],
		[-2.2, 1.58, 1.18, 1.02, 0.92],
		[0.3, 1.62, 1.15, 0.98, 0.92],
		[1.3, 1.78, 0.92, 0.8, 0.68],
		[2.7, 2.0, 0.5, 0.48, 0.38],
		[6.3, 2.14, 0.32, 0.34, 0.27],
		[7.6, 2.22, 0.22, 0.28, 0.2],
	], 16, 2.8)
	VmHeli._hull(k, b, h, "core_uh_body", mat, col)
	# glazing: the two-pane windscreen, the eyebrow windows over it, the
	# cockpit doors' windows, the gunners' windows, the cabin doors' windows
	VmHeli._patch(k, b, h, "core_uh_ws", -6.72, -5.62, 1.15, 3.85, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, b, h, "core_uh_eye", -5.55, -4.95, 3.1, 3.88, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, b, h, "core_uh_cw", -5.3, -4.25, -0.2, 1.75, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, b, h, "core_uh_gw", -4.05, -3.55, 0.05, 1.4, "glass", null, 0.012, 0.05)
	for z0: float in [-3.12, -2.3]:
		VmHeli._patch(k, b, h, "core_uh_dw%d" % int(-z0 * 10), z0, z0 + 0.62, 0.3, 1.35, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, b, h, "core_uh_rw", -1.2, -0.75, 0.4, 1.2, "glass", null, 0.012, 0.05)
	# the frame between the windscreen panes, the door seams and the cabin
	# door's rail, the steps
	VmHeli._patch(k, b, h, "core_uh_post", -6.72, -5.62, 3.92, 4.08, mat, col, 0.024, 0.02, 1.0)
	for z: float in [-5.35, -4.15, -3.4, -1.5]:
		VmHeli._patch(k, b, h, "core_uh_seam%d" % int(-z * 100), z - 0.014, z + 0.014, -2.6, 1.9, "gunmetal_w", null, 0.008)
	# (the rail laid on the hull's skin either side, as VmHeli._patch lays a pane)
	var rail_mid := h.pt(-1.5, 1.98)
	var rail_out := h.pt(-1.5, 1.98, 0.01) - rail_mid
	for s: float in [1.0, -1.0]:
		var rail := VehicleSurface.new(func(q: Vector2) -> Vector3:
			var v := h.pt(lerpf(-3.4, 0.4, q.x), lerpf(1.92, 2.04, q.y))
			return Vector3(v.x * s, v.y, v.z), Vector3(rail_out.x * s, rail_out.y, rail_out.z))
		VehicleDoors.slide_rail(k, b, rail, 3.8, 0.02, 0.03)
	VmHeli._patch(k, b, h, "core_uh_sill", -3.4, -1.5, -2.65, -2.5, "gunmetal_w", null, 0.02)
	# the nose: the radome's seam, pitots on the roof, the wire cutters
	VmHeli._patch(k, b, h, "core_uh_nose", -6.6, -6.56, -4.0, 0.9, "gunmetal_w", null, 0.008)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, b, Vector3(s * 0.35, 2.32, -5.4), Vector3(s * 0.35, 2.3, -6.0), 0.02, "steel", null)
		VehicleFrames.step(k, b, Vector3(s * 1.2, 0.68, -4.7), Vector2(0.12, 0.3))
		VehicleFittings.nav_light(k, b, Vector3(s * 1.14, 2.36, -4.3), Vector3(0.05, 0.05, 0.06), s)
	VehicleAircraft.wire_cutter(k, b, Vector3(0.03 * 1.6, (Vector3(0, 2.78, -5.35) - Vector3(0, 2.45, -5.0)).length(), 0.03 * 3), (Vector3(0, 2.45, -5.0) + Vector3(0, 2.78, -5.35)) * 0.5, VehicleFrames.aim(Vector3(0, 2.78, -5.35) - Vector3(0, 2.45, -5.0)).get_euler())
	VehicleAircraft.wire_cutter(k, b, Vector3(0.03 * 1.6, (Vector3(0, 0.5, -6.25) - Vector3(0, 0.66, -5.9)).length(), 0.03 * 3), (Vector3(0, 0.66, -5.9) + Vector3(0, 0.5, -6.25)) * 0.5, VehicleFrames.aim(Vector3(0, 0.5, -6.25) - Vector3(0, 0.66, -5.9)).get_euler())
	# --- the roof: the gearbox fairing, the engines either side with their
	# dark intakes and the exhaust suppressors turned out, the IR jammer
	k._add(b, VehicleModels.loft("core_uh_top", [-0.8, -3.7, 0.8, -3.7, 1.0, -3.0, 1.0, 0.8, 0.62, 1.7, -0.62, 1.7, -1.0, 0.8, -1.0, -3.0],
		[-0.42, -3.2, 0.42, -3.2, 0.58, -2.7, 0.58, 0.5, 0.34, 1.3, -0.34, 1.3, -0.58, 0.5, -0.58, -2.7], 2.45, 3.1), mat, col, Vector3.ZERO)
	var eng := VmHeli.Hull.new([[-2.85, 2.82, 0.22, 0.22, 0.22], [-2.65, 2.82, 0.36, 0.34, 0.32], [0.2, 2.82, 0.38, 0.36, 0.32], [0.7, 2.82, 0.3, 0.28, 0.26]], 12, 2.4)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.cowling(k, b, eng.sections(), Vector3(s * 0.9, 0, 0), mat, col)
		VehicleAircraft.intake_face(k, b, Vector3(s * 0.9, 2.82, -2.87), 0.25, Vector3.FORWARD, 0.08)
		k._add(b, VehicleModels.loft("core_uh_hirss", [-0.22, 0.0, 0.22, 0.0, 0.2, 1.1, -0.2, 1.1], [-0.16, 0.06, 0.16, 0.06, 0.13, 1.0, -0.13, 1.0], 0.0, 0.42), mat, col, Vector3(s * 0.95, 2.6, 0.62), Vector3(0, s * 0.42, 0))
		VmCore._bx(k, b, Vector3(0.28, 0.03, 0.7), Vector3(s * 1.2, 3.03, 1.25), "plain", dark, Vector3(0, s * 0.42, 0), false)
	k._cyl(b, 0.16, 0.18, 0.32, Vector3(0, 3.22, 1.1), Vector3.ZERO, "gunmetal_w", null, 10)
	k._add(b, Res.sphere(0.16, 10), "glass", null, Vector3(0, 3.42, 1.1))
	# --- the mast and the rotor: swept tips, the bifilar absorber on the hub
	VehicleRotors.mast(k, b, Vector3(0, 3.3, -2.0), 0.18, 0.22, 0.55, [Vector2(3.28, 0.36)])
	VmHeli._rotor(k, b, Vector3(0, 3.62, -2.0), 4, 8.18, 0.53, true, PI / 4, 0.02, 0.42, 1)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.3, 0), 0.16, 0.2, 0.3, 10, "gunmetal_w", null, false, Vector3.ZERO, 4, 0.5, PI / 4)
	# --- the stores wings over the cabin's rear, braced to the floor, a fuel
	# tank on each
	for s: float in [-1.0, 1.0]:
		VmCore._bx(k, b, Vector3(1.9, 0.12, 0.8), Vector3(s * 1.95, 2.18, -0.5), mat, col, Vector3(0, 0, -s * 0.12))
		VmHeli._tube(k, b, Vector3(s * 2.3, 2.1, -0.5), Vector3(s * 1.1, 0.95, -0.5), 0.045, "gunmetal_w", null, 6)
		VehicleAircraft.hardpoint(k, b, Vector3(s * 2.15, 2.1, -0.5), 0.8, 0.3, null, 0.34, 0.1, "gunmetal_w", 0.04)
		_fuel_tank(k, b, Vector3(s * 2.15, 1.42, -0.6), 0.34, 3.0, mat, col)
	# --- the tail: the swept pylon, the canted tail rotor on its right, the
	# stabilator, the antenna along the boom, the tailwheel
	k._add(b, VehicleModels.extrude_x("core_uh_pylon", [6.25, 2.25, 7.8, 2.2, 8.3, 4.28, 7.6, 4.4], -0.13, 0.13), mat, col, Vector3.ZERO)
	VmCore._bx(k, b, Vector3(0.28, 0.36, 0.5), Vector3(0.16, 3.5, 7.93), mat, col)
	var cant := k._pivot(b, Vector3(0.38, 3.5, 7.93))
	cant.rotation.z = 0.35
	VmHeli._tail_rotor(k, cant, Vector3.ZERO, 4, 1.68, 0.25, 1.0, 0.3)
	k._add(b, VehicleModels.loft("core_uh_stab", [-0.3, 7.32, 0.3, 7.32, 2.2, 7.6, 2.2, 8.3, -2.2, 8.3, -2.2, 7.6],
		[-0.3, 7.36, 0.3, 7.36, 2.2, 7.63, 2.2, 8.26, -2.2, 8.26, -2.2, 7.63], 2.12, 2.22), mat, col, Vector3.ZERO)
	VehicleFittings.dome_light(k, b, Vector3(0, 4.42, 7.65), 0.06, Color(0.55, 0.08, 0.06))
	VmHeli._tube(k, b, Vector3(0, 2.52, 3.0), Vector3(0, 2.6, 5.6), 0.02, "gunmetal_w", null, 4)
	for z: float in [3.0, 5.6]:
		VmHeli._tube(k, b, Vector3(0, 2.42, z), Vector3(0, 2.6, z), 0.015, "gunmetal_w", null, 4)
	VehicleAircraft.tailwheel(k, b, Vector3(0, 1.92, 6.05), Vector3(0, 0.24, 6.48), Vector2(0.24, 0.16), 0.06, Vector3(0, 1.86, 5.55), 0.04)
	k._wheel(b, Vector3(0, 0.24, 6.48), 0.24, 0.16)
	for s: float in [-1.0, 1.0]:
		k._team_mark(b, team, Vector3(s * 0.37, 2.12, 4.6), Vector3(0.02, 0.24, 0.9))
	# --- main gear: the drag beam and the shock strut to each wheel
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.trailing_gear(k, b, Vector3(s * 0.8, 0.66, -4.35), Vector3(s * 1.12, 1.35, -3.8), Vector3(s * 1.5, 0.38, -3.95), Vector2(0.38, 0.26), 0.07, 0.1, "gunmetal_w", null, Vector3.ZERO, "paint", null, null, 0.0, 8, Vector2(0.376, 0.506))
		k._wheel(b, Vector3(s * 1.5, 0.38, -3.95), 0.38, 0.26)
