class_name VmIfrit
extends RefCounted
## Ifrit: ZiL Karatel: one of VmCsat's models (VmCsat.build picks it by key).
## Conventions and shared parts as in VmCsat.



## ZiL-4327 Karatel ("Punisher"): a faceted armoured body like a stealth
## fighter's - the long tapered bonnet between angular wheel arches, the
## steeply raked windscreen with its two small panes, upper sides leaning in
## hard over a near-vertical belt, small slit windows, the door seams, the rear
## door with the spare wheel beside it. `arm`: "" (unarmed: a roof hatch),
## "hmg" (RCWS 12.7 mm) or "gmg" (RCWS 40 mm).
static func build(k: VehicleModels, team: int, arm: String) -> void:
	var m := k.root
	var c := VmCsat.CAM
	# the V-shaped belly, the faceted plates and all that's bolted to them,
	# modelled whole
	VehiclePhotoBody.add(k, "ifrit", Color.WHITE, {"camo": c})
	for s: float in [-1.0, 1.0]:
		# mirrors on stalks at the screen's base
		VehicleFittings.mirror(k, m, Vector3(s * 1.35, 1.88, -1.26), Vector2(0.17, 0.26), -s * 0.3, [Vector3(s * 1.08, 1.62, -1.2)])
		# the wheels, mud flaps behind them
		for wz: float in [-1.85, 1.9]:
			k._wheel(m, Vector3(s * 0.97, 0.55, wz), 0.55, 0.42)
		VehicleFittings.mudflap(k, m, Vector3(s * 0.97, 0.42, 2.58), Vector2(0.4, 0.36))
		# whip antennas at the rear roof corners
		VmCsat._antenna(k, m, Vector3(s * 0.62, 2.5, 2.78), 2.1 if s > 0 else 1.6)
	# the spare wheel on the back
	VehicleWheels.spare(k, m, Vector3(-0.5, 1.62, 3.38), 0.52, 0.36, Vector3(PI / 2, 0, 0), "gunmetal_w", null, "offroad", Vector3(-0.5, 1.62, 3.16))
	VehicleWheels.carrier(k, m, Vector3(-0.5, 1.62, 3.38), 0.52, 0.36, Vector3(PI / 2, 0, 0), "hub", Vector3(-0.5, 1.62, 3.16))
	# a bag tied to the roof, the weapon station over the gunner's hatch
	k._bag(m, Vector3(0.6, 0.18, 0.4), Vector3(0.3, 2.59, 1.95), "canvas", Color(0.34, 0.33, 0.25), Vector3(0, 0.1, 0))
	if arm != "":
		k.turret = VmCsat._rcws(k, m, Vector3(0, 2.5, 0.05), arm)
	k._team_mark(m, team, Vector3(-0.2, 2.53, 2.65), Vector3(0.7, 0.02, 0.45))


## A weld bead along `points` riding a crease of the Ifrit's body (see
## _ifrit): 1.6 cm round, casting no shadow, in a dark sandy brown. A bead
## left in the camouflage's own pattern vanished into it; the field-applied
## paint over a weld's ripples weathers darker than the flat plate round it
## (dirt keeps in them), so each crease reads as a line from range.
static func _weld(k: VehicleModels, p: Node3D, points: Array, r := 0.016) -> void:
	VehicleBody.bead(k, p, points, r, "paint", Color(0.27, 0.25, 0.19), 6, false)
