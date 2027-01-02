class_name VmHumvee
extends RefCounted
## The M1151 HMMWV, the "humvee" key (VmCore's core roster).
## Conventions and shared parts as in VmCore, which picks the builder by key.


## M1151 up-armoured HMMWV (full scale): wide and low on its big tyres, the
## one-piece bonnet over the wheels with its rubber latches sloping down to
## the slotted grille, the headlights in the wing corners, the bumper with
## the winch and the lifting shackles; the boxy armoured cab with the split
## near-vertical windscreen and four heavy doors with their thick little
## windows; the rear deck behind it; the O-GPK gunner's turret on the roof -
## faceted shields with ballistic windows round an M2.
##
## `paint`: another coat than the side's own; `shielded` false: the open ring
## of 1993, the gunner with nothing round him (VmMogadishu).
static func build(k: VehicleModels, team: int, rng_seed := 0, paint := "", shielded := true) -> void:
	var cam := paint if paint != "" else VmCore._cam(team)
	var m := k.root
	var zf := -1.66
	var zr := 1.66
	var wr := 0.47
	# the chassis under the body: frame, the wheel wells over each axle, the
	# portal hub housings and the double wishbones out to them (each housing
	# is its wheel's knuckle)
	VmCore._bx(k, m, Vector3(1.0, 0.3, 4.4), Vector3(0, 0.58, 0.0), "gunmetal_w")
	for z: float in [zf, zr]:
		for s: float in [-1.0, 1.0]:
			VmCore._bx(k, m, Vector3(0.16, 0.3, 0.24), Vector3(s * 0.72, wr, z), "gunmetal_w")
			VehicleRunningGear.wishbone(k, m, Vector3(s * 0.3, 0.45, z), Vector3(s * 0.66, wr - 0.06, z), Vector3(s * 0.3, 0.72, z - 0.05), Vector3(s * 0.66, wr + 0.12, z - 0.05), Vector2(0.08, 0.06), Vector2(0.07, 0.05), Vector3.ZERO, Vector3.ZERO, 0.06, false)
	# the body, its doors, bonnet, face and open bed modelled whole
	VehiclePhotoBody.add(k, "humvee", Color.WHITE, {"camo": cam})
	# the wheels, their mud flaps
	for s: float in [-1.0, 1.0]:
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.9, wr, z), wr, 0.36, cam)
		VehicleFittings.mudflap(k, m, Vector3(s * 0.9, 0.42, zf + 0.68), Vector2(0.36, 0.42))
		VehicleFittings.mudflap(k, m, Vector3(s * 0.9, 0.42, zr + 0.66), Vector2(0.36, 0.42))
	for s: float in [-1.0, 1.0]:
		# the wing mirrors on their arms
		VehicleFittings.mirror(k, m, Vector3(s * 1.32, 1.56, -0.74), Vector2(0.20, 0.26), -s * 0.3, [Vector3(s * 1.08, 1.42, -0.72)])
		k._team_mark(m, team, Vector3(s * 1.1, 1.0, -0.38), Vector3(0.02, 0.18, 0.5))
	# the kit in the bed, the antennas, the pintle
	for s: float in [-1.0, 1.0]:
		VmCore._jerry(k, m, Vector3(s * 0.62, 1.58, 2.25), VmCore.OD, PI / 2)
		VmCore._antenna(k, m, Vector3(s * 0.95, 1.35, 2.3), 2.6 if s < 0.0 else 2.0)
	VehicleMounts.hitch(k, m, Vector3(0, 0.66, 2.6), Vector3(0.16, 0.14, 0.2))
	if team >= 0:
		# the bumper code on the front bumper either side of the winch, and
		# on the back wall over the rear bumper
		var code := VehicleMarkings.bumper_code(rng_seed, VehicleMarkings.US_INFANTRY + VehicleMarkings.US_ARMOR + VehicleMarkings.US_CAVALRY)
		VehicleMarkings.bumper(k, m, code, 0.075, 0.41, 0.66, -2.6, Vector3.FORWARD, 0.27)
		VehicleMarkings.bumper(k, m, code, 0.08, 0.42, 0.93, 2.6, Vector3.BACK, 0.5)
	k._bag(m, Vector3(0.6, 0.32, 0.5), Vector3(0.0, 1.51, 1.85), "canvas", VmCore.BAG, Vector3(0, 0.15, 0))
	# --- the gunner's turret: an O-GPK on the roof ring, turning whole with
	# its gun. The ring on its race over the open hatch, the steel shields
	# round it in faces, each with a thick ballistic window at the gunner's
	# eye level (open at the back, where he climbs in); the M2 on its cradle
	# at the ring's front, its barrel out through the front shield's slot.
	# He stands in the hatch on his platform, chest and head inside the
	# shields.
	var roof := 1.92
	var t := k._pivot(m, Vector3(0, roof, 0.15))
	k.turret = t
	_hatch_ring(k, t, 0.56, 0.68, 0.1, 0.78, cam)
	var ap := 0.72
	var face_w := ap * 2.0 * tan(PI / 8.0)
	var top := 1.05
	for i in range(-3, 4 if shielded else -3):
		if i == 0:
			# the gun's slot, a small window over it for laying
			VmCore._shield_face(k, t, 0.0, ap, face_w, 0.13, top, [Rect2(-0.065, 0.3, 0.13, 0.38), Rect2(-0.17, 0.74, 0.34, 0.24)], [false, true], cam)
		else:
			VmCore._shield_face(k, t, float(i) * PI / 4.0, ap, face_w, 0.13, top, [Rect2(-face_w * 0.34, 0.64, face_w * 0.68, 0.34)], [true], cam)
	# the posts where the faces meet, bolted to the deck at their feet
	var corner := ap / cos(PI / 8.0) - 0.015
	for i in range(-3, 3 if shielded else -3):
		var a := (float(i) + 0.5) * PI / 4.0
		var c := Basis(Vector3.UP, a) * Vector3(0, 0, -corner)
		k._add(t, BevelMesh.make(Vector3(0.055, top - 0.13, 0.055), 0.01), cam, null, c + Vector3(0, (top + 0.13) * 0.5, 0), Vector3(0, a, 0))
		k._add(t, BevelMesh.make(Vector3(0.09, 0.02, 0.09), 0.004), "gunmetal_w", null, c + Vector3(0, 0.14, 0), Vector3(0, a, 0))
	# the open back's edge posts, a grab handle on each
	for s: float in ([-1.0, 1.0] if shielded else []):
		var a := s * 3.5 * PI / 4.0
		var c := Basis(Vector3.UP, a) * Vector3(0, 0, -corner)
		k._add(t, BevelMesh.make(Vector3(0.055, top - 0.13, 0.055), 0.01), cam, null, c + Vector3(0, (top + 0.13) * 0.5, 0), Vector3(0, a, 0))
		VehicleDoors.pull(k, t, c * 0.93 + Vector3(0, 0.75, 0), Vector3(c.x, 0, c.z).normalized() * -1.0, Vector3.UP, 0.16, 0.012, "gunmetal_w")
	# the M2 on its cradle at the ring's front: the bracket off the ring, the
	# post, the cradle elevating on its trunnions with the gun, the ammo can
	# on its tray on the gun's left, the belt rising into the feed
	var cradle := Vector3(0, 0.39, -0.46)
	VmCore._bx(k, t, Vector3(0.14, 0.03, 0.3), Vector3(0, 0.12, -0.6), "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		VehicleFrames.beam(k, t, Vector3(s * 0.05, 0.13, -0.66), Vector3(s * 0.04, 0.3, -0.5), 0.02, 0.05, "gunmetal_w")
	VehicleEquipment._cyl(k, t, 0.032, 0.036, 0.2, Vector3(0, 0.23, -0.46), Vector3.ZERO, "gunmetal_w", null, 12, true, 2)
	k._cyl(t, 0.05, 0.05, 0.04, Vector3(0, 0.33, -0.46), Vector3.ZERO, "metal_dark", null, 12)
	var cr := k._pivot(t, cradle)
	var rx := Vector3(0, 0.115, 0.22)
	k._add(cr, BevelMesh.make(Vector3(0.2, 0.025, 0.36), 0.006), VehicleWeapons.STEEL, null, Vector3(0, -0.035, 0.1))
	for s: float in [-1.0, 1.0]:
		k._add(cr, BevelMesh.make(Vector3(0.018, 0.13, 0.15), 0.004), VehicleWeapons.STEEL, null, Vector3(s * 0.1, 0.03, 0.0))
		k._cyl(cr, 0.026, 0.026, 0.012, Vector3(s * 0.112, 0.0, 0.0), VmCore.Z90, "metal_dark", null, 10, false)
	VmCore._tube(k, cr, Vector3(-0.115, 0, 0), Vector3(0.115, 0, 0), 0.012, "steel", null, 8, false)
	VmCore._tube(k, cr, Vector3(0, -0.05, 0.24), Vector3(0, -0.09, 0.25), 0.007, "steel", null, 6, false)
	VmCore._tube(k, cr, Vector3(-0.03, -0.09, 0.25), Vector3(0.03, -0.09, 0.25), 0.007, "steel", null, 6, false)
	# the can's tray, bolted out from the cradle's left cheek
	k._add(cr, BevelMesh.make(Vector3(0.16, 0.012, 0.32), 0.003), VehicleWeapons.STEEL, null, rx + Vector3(-0.165, -0.172, 0.08))
	VehicleFrames.beam(k, cr, Vector3(-0.1, -0.03, 0.05), rx + Vector3(-0.125, -0.168, 0.06), 0.03, 0.012, VehicleWeapons.STEEL)
	var tip_local := VehicleWeapons.hmg(k, cr, rx, rx + Vector3(0, 0, -1.5), 1.0, -1.0, true, "gunmetal_w", VmCore.OD)
	k.gun_assembly(cr, tip_local, [rx + Vector3(0.075, 0.03, 0.4), rx + Vector3(-0.075, 0.03, 0.4)])
	k.mg_tip = k._tip(t, cradle + tip_local)
	# the gunner in the hatch, on his platform behind the gun
	k.gunner_floor = {"on": t, "y": rx.y + cradle.y + 0.03 - 1.3, "area": Rect2(Vector2(0, 0.5), Vector2.ZERO)}



## A gunner's hatch ring on a roof, in the turret's space (its origin on the
## roof at the ring's centre): the race `height` tall from `inner` to `outer`
## radius, the deck plate on it out to `deck` that the shields stand on, its
## bolt circle, and the hatch open and dark inside it.
static func _hatch_ring(k: VehicleModels, t: Node3D, inner: float, outer: float, height: float, deck: float, cam: String) -> void:
	k._add(t, VmCore._annulus(inner, outer, height), "gunmetal_w", null, Vector3.ZERO)
	k._add(t, VmCore._annulus(inner, deck, 0.03), cam, null, Vector3(0, height, 0))
	k._cyl(t, inner + 0.005, inner + 0.005, 0.004, Vector3(0, 0.003, 0), Vector3.ZERO, "plain_dark", null, 24, false)
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		VehicleBody.fastener(k, t, Vector3(cos(a), 0, sin(a)) * (inner + 0.04) + Vector3(0, height + 0.03, 0), Vector3.UP, 0.01)
