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
	VehiclePhotoBody.add(k, "gunship", col, {}, 0.0, false, b)
	# (the body has the pipes in it: their mouths, for the heat over them)
	for s: float in [-1.0, 1.0]:
		k.exhaust_at(k.root, Vector3(s * 0.84, 1.55, 1.33), Vector3(s * 0.4, -0.2, 0.9))
	VmHeli._aircrew(k, b, [Vector3(0, 1.95, -4.15), Vector3(0, 2.4, -2.75)] as Array[Vector3])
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
	VmHeli._tail_rotor(k, b, Vector3(-0.3, 3.96, 8.12), 4, 1.4, 0.24, -1.0, 0.3)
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


## UH-60 Black Hawk: the rounded nose and the big two-pane windscreen with
## the eyebrow windows over it, the cockpit doors, the gunners' windows, the
## wide cabin with its big sliding doors; the engines either side of the
## gearbox on the roof with their exhaust suppressors, the four-blade rotor
## with swept tips and the bifilar absorber on its hub, the long tapering
## boom with the swept pylon, the canted tail rotor high on its right and
## the big stabilator low across it; fixed main gear on drag beams, the
## tailwheel.
##
## `coat`: another colour than the side's own. Returns the scaled airframe, for
## what a variant hangs on it (VmMogadishu).
static func blackhawk(k: VehicleModels, team: int, coat: Variant = null) -> Node3D:
	var b := _airframe(k)
	var col: Color = HELO_DRAB if team != 1 else HELO_SAND
	if coat is Color:
		col = coat
	VehiclePhotoBody.add(k, "heli", col, {}, 0.0, false, b)
	VmHeli._aircrew(k, b, [Vector3(0.5, 2.05, -4.75), Vector3(-0.5, 2.05, -4.75)] as Array[Vector3])
	# --- the mast and the rotor: swept tips, the bifilar absorber on the hub
	VehicleRotors.mast(k, b, Vector3(0, 3.3, -2.0), 0.18, 0.22, 0.55, [Vector2(3.28, 0.36)])
	VmHeli._rotor(k, b, Vector3(0, 3.62, -2.0), 4, 8.18, 0.53, true, PI / 4, 0.02, 0.42, 1)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.3, 0), 0.16, 0.2, 0.3, 10, "gunmetal_w", null, false, Vector3.ZERO, 4, 0.5, PI / 4)
	# --- the tail: the swept pylon, the canted tail rotor on its right, the
	# stabilator, the antenna along the boom, the tailwheel
	var cant := k._pivot(b, Vector3(0.45, 3.95, 7.7))
	cant.rotation.z = 0.35
	VmHeli._tail_rotor(k, cant, Vector3.ZERO, 4, 1.68, 0.25, 1.0, 0.3)
	VehicleFittings.dome_light(k, b, Vector3(0, 4.4, 7.65), 0.06, Color(0.55, 0.08, 0.06))
	VehicleAircraft.tailwheel(k, b, Vector3(0, 1.92, 6.05), Vector3(0, 0.24, 6.48), Vector2(0.24, 0.16), 0.06, Vector3(0, 1.86, 5.55), 0.04)
	k._wheel(b, Vector3(0, 0.24, 6.48), 0.24, 0.16)
	for s: float in [-1.0, 1.0]:
		k._team_mark(b, team, Vector3(s * 0.37, 2.12, 4.6), Vector3(0.02, 0.24, 0.9))
	# --- main gear: the drag beam and the shock strut to each wheel
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.trailing_gear(k, b, Vector3(s * 0.8, 0.66, -4.35), Vector3(s * 1.12, 1.35, -3.8), Vector3(s * 1.5, 0.38, -3.95), Vector2(0.38, 0.26), 0.07, 0.1, "gunmetal_w", null, Vector3.ZERO, "paint", null, null, 0.0, 8, Vector2(0.376, 0.506))
		k._wheel(b, Vector3(s * 1.5, 0.38, -3.95), 0.38, 0.26)
	return b
