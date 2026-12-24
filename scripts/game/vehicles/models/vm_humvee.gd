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
static func build(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var cam := VmCore._cam(team)
	var m := k.root
	var hw := 1.09
	var zf := -1.66
	var zr := 1.66
	var wr := 0.47
	var ar := 0.6
	# the chassis under the body: frame, the wheel wells over each axle, the
	# portal hub housings and the double wishbones out to them (each housing
	# is its wheel's knuckle)
	VmCore._bx(k, m, Vector3(1.0, 0.3, 4.4), Vector3(0, 0.58, 0.0), "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.82, z), Vector3(1.5, 0.5, 1.15))
		for s: float in [-1.0, 1.0]:
			VmCore._bx(k, m, Vector3(0.16, 0.3, 0.24), Vector3(s * 0.72, wr, z), "gunmetal_w")
			VehicleRunningGear.wishbone(k, m, Vector3(s * 0.3, 0.45, z), Vector3(s * 0.66, wr - 0.06, z), Vector3(s * 0.3, 0.72, z - 0.05), Vector3(s * 0.66, wr + 0.12, z - 0.05), Vector2(0.08, 0.06), Vector2(0.07, 0.05), Vector3.ZERO, Vector3.ZERO, 0.06, false)
	# the body: bonnet over the wings, the cab's lower half and the rear deck
	# in one panel, the arches cut round the wheels
	# (the bonnet's bend down into the grille shaded round and its top
	# crowned, its chamfers crisp; a wreck keeps the cut look)
	VmCiv._xbody(k, m, "core_hmv_body", [-2.42, 0.62, 2.46, 0.62, 2.47, 1.3, 0.92, 1.33, -0.8, 1.33, -2.32, 1.14, -2.46, 1.02],
		-hw, hw, 0.04, [[zf, wr, ar], [zr, wr, ar]], cam, null, 8, [], 0.0 if k.wreck else VmCiv.ROLL_BOXY)
	VmCore._bx(k, m, Vector3(1.9, 0.5, 4.0), Vector3(0, 0.92, 0.0), "plain_dark")
	# the wheels, their mud flaps
	for s: float in [-1.0, 1.0]:
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.9, wr, z), wr, 0.36, cam)
		VehicleFittings.mudflap(k, m, Vector3(s * 0.9, 0.42, zf + 0.68), Vector2(0.36, 0.42))
		VehicleFittings.mudflap(k, m, Vector3(s * 0.9, 0.42, zr + 0.66), Vector2(0.36, 0.42))
	# the bonnet: its seam and the raised middle, the rubber T-latches either
	# side, the intake grille on the right
	VmCore._bx(k, m, Vector3(1.3, 0.04, 1.3), Vector3(0, 1.26, -1.5), cam, null, Vector3(-0.115, 0, 0))
	for s: float in [-1.0, 1.0]:
		VmCore._bx(k, m, Vector3(0.012, 0.03, 1.55), Vector3(s * 0.66, 1.25, -1.55), "plain_dark", null, Vector3(-0.115, 0, 0), false)
		for z: float in [-2.2, -1.0]:
			VmCore._bx(k, m, Vector3(0.04, 0.12, 0.06), Vector3(s * (hw + 0.012), 1.08 + (z + 2.2) * 0.12, z), "rubber", null, Vector3.ZERO, false)
	# (laid on the bonnet's slope, its face 3 cm proud so the recessed core
	# clears the panel, as the deck grilles stand; its slats across the car)
	VehicleFittings.grille(k, m, Vector3(0.84, 1.316, -1.153), Vector2(0.36, 0.42), Vector3(-PI / 2 - 0.115, 0, 0), "gunmetal_w", null, 5)
	# an air-recognition panel, folded, tied across the bonnet's raised middle
	VehicleEquipment.recognition_panel(k, m, Vector3(0, 1.2512, -1.7506), Vector3(-0.115, 0, 0), true)
	# the face: the slotted grille, headlights in the wing corners, the
	# indicators, the bumper with its winch and lifting shackles
	var nz := -2.46
	VehicleFittings.grille(k, m, Vector3(0, 0.88, nz - 0.025), Vector2(1.16, 0.4), Vector3(0, PI, 0), cam, null, 9, true)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.84, 0.98, nz - 0.01), Vector3(0.28, 0.2, 0.06), -1.0, [Vector3(s * 0.04, 0, 0.075)], Rect2(Vector2(-s * 0.1, 0), Vector2(0.06, 0.06)), "bar", Vector3(0.28, 0.24, 0.07))
		VmCore._shackle(k, m, Vector3(s * 0.62, 0.66, nz - 0.18))
	VehicleMounts.bumper(k, m, Vector3(2.08, 0.22, 0.2), Vector3(0, 0.66, nz - 0.06), "gunmetal_w")
	VehicleEquipment.winch(k, m, Vector3(0, 0.66, nz - 0.18), Vector3(0.5, 0.2, 0.2))
	# the cab: armoured walls lofted from the belt to the roof
	var lo := [-1.06, -0.8, 1.06, -0.8, 1.06, 0.92, -1.06, 0.92]
	var hi := [-1.0, -0.68, 1.0, -0.68, 1.0, 0.88, -1.0, 0.88]
	var roof := 1.92
	# (its armoured roof is a welded plate, barely crowned)
	VmCiv._yloft(k, m, "core_hmv_cab", [lo, hi], [1.32, roof], 0.03, cam, null, Vector3.ZERO, 0.1)
	var r0 := VehicleModels.ring_y(VehicleModels._v2(lo), 1.32)
	var r1 := VehicleModels.ring_y(VehicleModels._v2(hi), roof)
	var inside := Vector3(0, 1.6, 0.1)
	if not k.burnt:
		# the split windscreen, thick armoured glass in heavy frames
		for e: Variant in [[0.05, 0.47], [0.53, 0.95]]:
			VehicleMaterials.glaze(k, VmCiv._pane(k, m, "core_hmv_ws%d" % int(float(e[0]) * 100), VmCiv._face(r0, r1, 0), inside, float(e[0]), float(e[1]), 0.12, 0.88, 0.0, 0.02, "glass", VmCore.ARMOR_GLASS), "armor_glass", VmCore.ARMOR_GLASS)
		# the door windows, small and square; the cab's back window
		for f: int in [1, 3]:
			for e: Variant in [[0.12, 0.36], [0.6, 0.84]]:
				var u0 := float(e[0]) if f == 1 else 1.0 - float(e[1])
				VehicleMaterials.glaze(k, VmCiv._pane(k, m, "core_hmv_sw%d_%d" % [f, int(u0 * 100)], VmCiv._face(r0, r1, f), inside, u0, u0 + 0.24, 0.2, 0.78, 0.0, 0.02, "glass", VmCore.ARMOR_GLASS), "armor_glass", VmCore.ARMOR_GLASS)
		VehicleMaterials.glaze(k, VmCiv._pane(k, m, "core_hmv_bw", VmCiv._face(r0, r1, 2), inside, 0.32, 0.68, 0.35, 0.8, 0.0, 0.02, "glass", VmCore.ARMOR_GLASS), "armor_glass", VmCore.ARMOR_GLASS)
	# the doors: heavy armoured slabs proud of the body, their seams, hinges
	# and the big latch handles
	for s: float in [-1.0, 1.0]:
		for e: Variant in [[-0.78, 0.04], [0.06, 0.88]]:
			var z0 := float(e[0])
			var z1 := float(e[1])
			var surface := VehicleSurface.quad([Vector3(s * (hw + 0.005), 0.69, z0 + 0.02), Vector3(s * (hw + 0.005), 0.69, z1 - 0.02), Vector3(s * (hw + 0.005), 1.31, z1 - 0.02), Vector3(s * (hw + 0.005), 1.31, z0 + 0.02)], Vector3(0, 1.0, (z0 + z1) * 0.5))
			VehicleDoors.closed(k, m, surface, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), [Vector2(0.07, 0.18), Vector2(0.07, 0.82)], Vector2(0.82, 0.78), cam, null, "armored")
		# the wing mirrors on their arms
		VehicleFittings.mirror(k, m, Vector3(s * 1.32, 1.56, -0.74), Vector2(0.20, 0.26), -s * 0.3, [Vector3(s * 1.08, 1.42, -0.72)])
		# armour over the rear deck's sides
		VmCore._bx(k, m, Vector3(0.05, 0.12, 1.5), Vector3(s * (hw - 0.02), 1.39, 1.68), cam)
		k._team_mark(m, team, Vector3(s * (hw + 0.052), 1.0, -0.38), Vector3(0.02, 0.18, 0.5))
	# the rear: the deck lid, tail lights in the corners, the pintle, jerrycans
	VmCore._bx(k, m, Vector3(2.1, 0.04, 1.5), Vector3(0, 1.33, 1.68), cam)
	VmCore._bx(k, m, Vector3(2.12, 0.62, 0.05), Vector3(0, 1.0, 2.47), cam)
	for s: float in [-1.0, 1.0]:
		VmCore._taillight(k, m, Vector3(s * 0.88, 1.1, 2.49))
		VmCore._jerry(k, m, Vector3(s * 0.62, 1.58, 2.25), VmCore.OD, PI / 2)
		VmCore._antenna(k, m, Vector3(s * 0.95, 1.35, 2.3), 2.6 if s < 0.0 else 2.0)
	VehicleMounts.bumper(k, m, Vector3(1.9, 0.16, 0.16), Vector3(0, 0.68, 2.5), "gunmetal_w")
	VehicleMounts.hitch(k, m, Vector3(0, 0.66, 2.6), Vector3(0.16, 0.14, 0.2))
	if team >= 0:
		# the bumper code on the front bumper either side of the winch, and
		# on the back wall over the rear bumper
		var code := VehicleMarkings.bumper_code(rng_seed, VehicleMarkings.US_INFANTRY + VehicleMarkings.US_ARMOR + VehicleMarkings.US_CAVALRY)
		VehicleMarkings.bumper(k, m, code, 0.075, 0.41, 0.66, nz - 0.16, Vector3.FORWARD, 0.27)
		VehicleMarkings.bumper(k, m, code, 0.08, 0.42, 0.93, 2.495, Vector3.BACK, 0.5)
	k._bag(m, Vector3(0.6, 0.32, 0.5), Vector3(0.0, 1.51, 1.85), "canvas", VmCore.BAG, Vector3(0, 0.15, 0))
	# --- the gunner's turret: an O-GPK on the roof ring, turning whole with
	# its gun. The ring on its race over the open hatch, the steel shields
	# round it in faces, each with a thick ballistic window at the gunner's
	# eye level (open at the back, where he climbs in); the M2 on its cradle
	# at the ring's front, its barrel out through the front shield's slot.
	# He stands in the hatch on his platform, chest and head inside the
	# shields.
	var t := k._pivot(m, Vector3(0, roof, 0.15))
	k.turret = t
	_hatch_ring(k, t, 0.56, 0.68, 0.1, 0.78, cam)
	var ap := 0.72
	var face_w := ap * 2.0 * tan(PI / 8.0)
	var top := 1.05
	for i in range(-3, 4):
		if i == 0:
			# the gun's slot, a small window over it for laying
			VmCore._shield_face(k, t, 0.0, ap, face_w, 0.13, top, [Rect2(-0.065, 0.3, 0.13, 0.38), Rect2(-0.17, 0.74, 0.34, 0.24)], [false, true], cam)
		else:
			VmCore._shield_face(k, t, float(i) * PI / 4.0, ap, face_w, 0.13, top, [Rect2(-face_w * 0.34, 0.64, face_w * 0.68, 0.34)], [true], cam)
	# the posts where the faces meet, bolted to the deck at their feet
	var corner := ap / cos(PI / 8.0) - 0.015
	for i in range(-3, 3):
		var a := (float(i) + 0.5) * PI / 4.0
		var c := Basis(Vector3.UP, a) * Vector3(0, 0, -corner)
		k._add(t, BevelMesh.make(Vector3(0.055, top - 0.13, 0.055), 0.01), cam, null, c + Vector3(0, (top + 0.13) * 0.5, 0), Vector3(0, a, 0))
		k._add(t, BevelMesh.make(Vector3(0.09, 0.02, 0.09), 0.004), "gunmetal_w", null, c + Vector3(0, 0.14, 0), Vector3(0, a, 0))
	# the open back's edge posts, a grab handle on each
	for s: float in [-1.0, 1.0]:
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
