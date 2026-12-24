class_name VmBtr80
extends RefCounted
## The BTR-80, the "btr" and "apc" keys (VmCore's core roster).
## Conventions and shared parts as in VmCore, which picks the builder by key.


## BTR-80 (full scale): the long boat-shaped hull that swims - the lower bow
## raked forward to a sharp stem, the trim vane folded flat against it, the
## upper glacis climbing to the steep plate with the driver's and the
## commander's windows under their raised armoured shutters; the upper sides
## leaning in over the wheel wells, the lower hull a narrow V between eight
## big tyres, the side doors between the second and third axles; the engine
## deck aft with its louvres, the water-jet's flap in the stern; the small
## conical BPU-1 turret over the second axle with the KPVT and its coaxial
## PKT, six smoke dischargers across its back.
## turret: false leaves the turret ring bare for another turret (the
## BTR-82A's BPPU); paint: the hull's finish in place of the side's own.
static func build(k: VehicleModels, team: int, rng_seed := 0, turret := true, paint := "") -> void:
	var cam := VmCore._cam(team) if paint == "" else paint
	var m := k.root
	var wr := 0.53
	var axles := [-2.36, -1.01, 0.54, 1.89]
	var roof := 2.05
	# the hull: belly, the wheel wells' roof, the crease, the upper sides
	var r0 := [-0.6, -2.95, 0.6, -2.95, 0.78, -2.6, 0.78, 3.3, 0.6, 3.48, -0.6, 3.48, -0.78, 3.3, -0.78, -2.6]
	var r1 := [-0.82, -3.7, 0.82, -3.7, 1.0, -3.3, 1.0, 3.52, 0.85, 3.68, -0.85, 3.68, -1.0, 3.52, -1.0, -3.3]
	var r2 := [-0.92, -3.8, 0.92, -3.8, 1.42, -3.1, 1.44, 3.55, 1.15, 3.74, -1.15, 3.74, -1.44, 3.55, -1.42, -3.1]
	var r3 := [-0.92, -3.68, 0.92, -3.68, 1.46, -2.98, 1.46, 3.58, 1.18, 3.78, -1.18, 3.78, -1.46, 3.58, -1.46, -2.98]
	var r4 := [-0.8, -3.05, 0.8, -3.05, 1.25, -2.6, 1.25, 3.56, 1.02, 3.72, -1.02, 3.72, -1.25, 3.56, -1.25, -2.6]
	var r5 := [-0.66, -2.74, 0.66, -2.74, 1.08, -2.32, 1.08, 3.52, 0.9, 3.64, -0.9, 3.64, -1.08, 3.52, -1.08, -2.32]
	k._add(m, VehicleModels.solid(VmCore._rings([r0, r1, r2, r3, r4, r5], [0.42, 1.05, 1.11, 1.38, 1.75, roof]), "core_btr_hull"), cam, null, Vector3.ZERO)
	# the welds round the roof's edge and along the belt line, where the
	# upper sides start leaning in
	# (each seated in its joint; the belt line's crease is a shallow one, so
	# its bead goes straight in)
	VmCore._weld(k, m, VmCore._seated(r5, roof), cam)
	VmCore._weld(k, m, VmCore._seated(r3, 1.38, 0.01, 0.0), cam)
	# the wheels on their axles, the wells' dark liners, mud flaps
	for s: float in [-1.0, 1.0]:
		for z: Variant in axles:
			k._wheel(m, Vector3(s * 1.2, wr, z), wr, 0.38, cam)
			VmCore._bx(k, m, Vector3(0.5, 0.03, 1.14), Vector3(s * 1.2, 1.09, z), "plain_dark", null, Vector3.ZERO, false)
			VmCore._bx(k, m, Vector3(0.24, 0.22, 0.2), Vector3(s * 0.9, wr, z), "gunmetal_w")
		VehicleFittings.mudflap(k, m, Vector3(s * 1.2, 0.62, 2.48), Vector2(0.36, 0.36))
	# the hull's lower sides down between the wheels, each wheel in its own
	# arch (the BTR's tyres stand almost flush with the side, so the plate is
	# a thin one under the belt's overhang, its arches in three chords, and
	# the wells' liners above already dark the tyres' tops)
	VmCore.wheel_wells(k, m, "core_btr_wells", 1.395, 1.43, 0.72, 1.12, -3.0, 3.4, axles, wr, wr + 0.1, 0.0, cam, null)
	# the bow: the trim vane folded against the lower bow plate, tow hooks,
	# a splash rail across the stem
	var ba := Vector2(-2.95, 0.42)
	var bb := Vector2(-3.8, 1.11)
	var bd := (bb - ba).normalized()
	var vane0 := ba.lerp(bb, 0.25)
	var vane1 := ba.lerp(bb, 0.92)
	VehicleMounts.trim_vane(k, m, Vector3(0, vane0.y, vane0.x), Vector3(0, vane1.y, vane1.x), 1.5, 0.05, Vector3(0, bd.x, -bd.y), cam)
	for s: float in [-1.0, 1.0]:
		VmCore._shackle(k, m, Vector3(s * 0.55, 0.72, -3.2))
	VmCore._bx(k, m, Vector3(1.7, 0.05, 0.06), Vector3(0, 1.12, -3.78), "gunmetal_w")
	# the upper glacis and the window plate: the driver's and commander's
	# windows with their shutters propped open, the lights in guards on the
	# corners, the IR light on the left
	var ga := Vector2(-3.68, 1.38)
	var gb := Vector2(-3.05, 1.75)
	var gc := Vector2(-2.74, roof)
	var wu := Vector3(0, gc.y - gb.y, gc.x - gb.x).normalized()
	var wn := Vector3(0, wu.z, -wu.y)
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * 0.36, (gb.y + gc.y) * 0.5, (gb.x + gc.x) * 0.5)
		VmCore._on_face(k, m, c, Vector3.RIGHT, wu, wn, Vector3(0.52, 0.32, 0.02), "gunmetal_w")
		if not k.burnt:
			VmCore._on_face(k, m, c + wn * 0.02, Vector3.RIGHT, wu, wn, Vector3(0.44, 0.24, 0.015), "glass" if k.wreck else "armor_glass", null, false)
		# the shutter hinged along the roof's front edge over its window and
		# raised forward as a visor, held up by a stay from the window plate
		# beside it, as BTR crews drive with them open. (It lay back against
		# the window plate from a hinge line floating 19 cm over the roof.)
		# Each crew's own: now and then the driver's (left) or the
		# commander's is shut down over its glass, closed up for a fight.
		var hinge := Vector3(s * 0.36, gc.y + 0.006, gc.x - 0.012)
		var shut := (absi(hash(rng_seed * 53 + 17)) >> (2 if s > 0.0 else 0)) % 4 == 0
		for dx: float in [-0.19, 0.19]:
			VehicleDoors.hinge(k, m, hinge + Vector3(dx, 0, 0), Vector3.UP, Vector3.RIGHT, 0.016, cam, null, dx < 0.0)
		if shut:
			# (down the window plate, resting on the glass's frame)
			var lie := -atan2(wu.y, wu.z)
			VehicleDoors.leaf(k, m, Vector3(0.56, 0.04, 0.36), Vector3(s * 0.36, gc.y, gc.x) + wn * 0.036 + Basis(Vector3.RIGHT, lie) * Vector3(0, 0.02, -0.18), cam, null, Vector3(lie, 0, 0), 1)
		else:
			var raise := Basis(Vector3.RIGHT, 0.32)
			VehicleDoors.leaf(k, m, Vector3(0.56, 0.04, 0.36), hinge + raise * Vector3(0, 0.02, -0.18), cam, null, Vector3(0.32, 0, 0), 1)
			var stay_top := hinge + Vector3(s * 0.25, 0, 0) + raise * Vector3(0, -0.004, -0.3)
			var stay_foot := c + Vector3(s * 0.31, 0, 0) - wu * 0.06 + wn * 0.01
			VmCore._tube(k, m, stay_foot, stay_top, 0.011, "gunmetal_w", null, 6, false)
			k._cyl(m, 0.02, 0.02, 0.02, stay_foot, VmCore._aim(wn), "gunmetal_w", null, 8, false)
		var lp := Vector3(s * 1.0, ga.lerp(gb, 0.6).y + 0.12, ga.lerp(gb, 0.6).x + 0.05)
		VmCore._lamp(k, m, lp, 0.065)
	VehicleFittings.searchlight(k, m, Vector3(-0.68, 1.72, -3.12), Vector3.FORWARD, 0.1, 0.16, "", Vector3.ZERO, "gunmetal_w", null, 0.09)
	# the roof: driver's and commander's hatches at the front, the troop
	# hatches behind the turret, periscopes along the edges
	for s: float in [-1.0, 1.0]:
		VmCore._hatch(k, m, Vector3(s * 0.38, roof, -2.25), 0.25, cam)
		VmCore._hatch(k, m, Vector3(s * 0.45, roof, 0.3), 0.27, cam)
		for z: float in [-1.75, -0.6, 0.85]:
			VmCore._periscope(k, m, Vector3(s * 0.95, roof + 0.03, z), s * -PI / 2)
	# the side doors between the second and third axles: the upper half in
	# the sloped side, the lower half below the crease; firing ports, the
	# stowage boxes and the exhausts aft, tow cable
	var su := Vector3(-0.38, 0.67, 0).normalized()
	for s: float in [-1.0, 1.0]:
		var sn := Vector3(s * 0.67, 0.38, 0).normalized()
		var sup := Vector3(s * su.x, su.y, 0)
		var dc := Vector3(s * 1.36, 1.58, -0.24)
		# the upper half hinged on its front edge, its firing port
		VehicleDoors.rectangle(k, m, dc, Vector2(0.6, 0.42), Basis(sup.cross(sn), sup, sn).get_euler(), cam, null, "armored")
		k._cyl(m, 0.05, 0.065, 0.06, dc + sn * 0.04 + Vector3(0, 0, 0.12), Vector3(0, 0, s * (PI / 2 - 0.5)), "gunmetal_w", null, 8, false)
		# the lower half, below the crease, folding down into a step on its
		# long bottom hinge (its sealed face outboard on either side)
		VehicleDoors.leaf(k, m, Vector3(0.04, 0.32, 0.56), Vector3(s * 1.23, 0.88, -0.24), cam, null, Vector3(0, 0, s * 0.12), 0, s)
		VehicleDoors.piano_hinge(k, m, Vector3(s * 1.27, 0.72, -0.49), Vector3(s * 1.27, 0.72, 0.01), 0.02, Vector3(s, 0, 0))
		for z: float in [-1.85, -0.95, 0.65, 1.5]:
			k._cyl(m, 0.055, 0.075, 0.06, Vector3(s * 1.33, 1.6, z), Vector3(0, 0, s * (PI / 2 - 0.5)), "gunmetal_w", null, 8, false)
		# the stowage box on the sloped side, its lid hinged along the top
		VehicleEquipment.storage(k, m, Vector3(s * 1.33, 1.58, 2.6) + sn * 0.08, Vector3(1.0, 0.16, 0.36), cam, null, Basis(sn.cross(sup), sn, sup).get_euler())
		# the engine's exhaust outlet low on each side of the stern: a guard
		# in the hull's paint over the silencer, louvred to throw the gas
		# down and clear (a bare steel slab there read as a black hole in the
		# side); a wreck keeps the old slab
		if k.wreck:
			VmCore._bx(k, m, Vector3(0.05, 0.2, 0.42), Vector3(s * 1.44, 1.26, 3.3), "gunmetal_w")
		else:
			VmCore._bx(k, m, Vector3(0.05, 0.24, 0.46), Vector3(s * 1.44, 1.26, 3.3), cam)
			VehicleFittings.grille(k, m, Vector3(s * 1.495, 1.26, 3.3), Vector2(0.4, 0.18), VmCsat._face_rot(Vector3(s, 0, 0), Vector3.UP), cam, null, 3)
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.47, 1.3, -2.7), Vector3(s * 1.47, 1.3, 1.7)], 0.022, 0.0, -1, sn, "gunmetal_w", null)
		k._team_mark(m, team, Vector3(s * 1.462, 1.25, -1.7), Vector3(0.02, 0.2, 0.6))
		# the big white hull number on the sloped side between the first two
		# firing ports: battalion, company and vehicle, Soviet style
		VmCore._stencil(k, m, VehicleMarkings.tactical_number(rng_seed), 0.2, Vector3(s * 1.335, 1.6, -1.4), Vector3(0, 0, -s), sn, VehicleMarkings.STENCIL_WHITE)
	# the engine deck: the radiators' louvred intakes either side of the
	# engine's access hatch down the middle, hinged on its front edge, and
	# the access panels ahead of them (one grille 1.7 m across read from
	# above as a striped slab over the whole deck)
	# (wrecks keep their old deck)
	if k.wreck:
		VehicleFittings.grille(k, m, Vector3(0, roof + 0.03, 2.55), Vector2(1.7, 1.6), Vector3(-PI / 2, 0, 0), cam, null, 8)
	else:
		for s: float in [-1.0, 1.0]:
			VehicleFittings.grille(k, m, Vector3(s * 0.56, roof + 0.03, 2.55), Vector2(0.6, 1.6), Vector3(-PI / 2, 0, 0), cam, null, 8)
		k._add(m, VehicleMounts._bevel(Vector3(0.46, 0.04, 1.52), 0.012), cam, null, Vector3(0, roof + 0.02, 2.56))
		VehicleDoors.piano_hinge(k, m, Vector3(-0.19, roof + 0.045, 1.82), Vector3(0.19, roof + 0.045, 1.82), 0.016, Vector3.UP)
	VmCore._bx(k, m, Vector3(1.6, 0.03, 0.55), Vector3(0, roof + 0.012, 1.3), cam)
	# the crew's kit across the roof between the troop hatches and the engine
	# deck, behind the turret's sweep
	VmCore.roof_kit(k, m, Vector3(0, roof, 0.8), PI / 2, Vector2(0.4, 1.1), 0)
	# the stern: the water-jet's flap, tail lights, tow hooks, the antenna
	VehicleDoors.leaf(k, m, Vector3(0.5, 0.42, 0.04), Vector3(0, 0.95, 3.6), cam, null, Vector3(-0.38, 0, 0))
	for s: float in [-1.0, 1.0]:
		VmCore._taillight(k, m, Vector3(s * 0.85, 1.5, 3.74))
		VmCore._shackle(k, m, Vector3(s * 0.45, 0.7, 3.44), 1.0)
	VmCore._antenna(k, m, Vector3(0.85, roof, 3.25), 2.4)
	VmCore._antenna(k, m, Vector3(-0.85, roof, 3.25), 1.6)
	if not turret:
		return
	# --- the BPU-1 turret: a low cone, the mantlet, the KPVT and the PKT
	var t := k._pivot(m, Vector3(0, roof, -1.15))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0), 0.7, 0.72, 0.08, "gunmetal_w", null, 20)
	k._cyl(t, 0.46, 0.66, 0.44, Vector3(0, 0.3, 0), Vector3.ZERO, cam, null, 20)
	k._cyl(t, 0.42, 0.46, 0.04, Vector3(0, 0.54, 0), Vector3.ZERO, cam, null, 20)
	var gy := 0.32
	VehicleMounts.mantlet(k, t, Vector3(0.42, 0.32, 0.36), Vector3(0, gy, -0.56), cam)
	k._cyl(t, 0.13, 0.15, 0.2, Vector3(0, gy, -0.82), VmCore.X90, cam, null, 12)
	# the KPVT: the heavy jacket over its rear third, the bare barrel, the
	# conical flash hider on its muzzle; the coaxial PKT's port to its right
	VehicleWeapons.autocannon(k, t, Vector3(0, gy, -0.89), Vector3(0, gy, -2.9), Vector2(0.065, 0.62), Vector2(0.034, 0.032), Vector2(0.032, 0.001))
	VehicleWeapons.cone_hider(k, t, Vector3(0, gy, -2.9), 0.032, 0.052, 0.2)
	k.mg_tip = k._tip(t, Vector3(0, gy, -2.92))
	VehicleWeapons.coax(k, t, Vector3(0.2, gy - 0.04, -0.85), 0.4, 0.02)
	# the gunner's sight on the left of the roof, a vision block right, the hatch
	VehicleMounts.sight(k, t, Vector3(-0.2, 0.62, -0.25), Vector3(0.16, 0.2, 0.2), [Rect2(Vector2(0, 0.02), Vector2(0.1, 0.08))], "gunmetal_w")
	VmCore._periscope(k, t, Vector3(0.22, 0.58, -0.25))
	VehicleFittings.hatch(k, t, Vector3(0.08, 0.58, 0.18), 0.2, cam, null, 1.0, 0.04)
	# six smoke dischargers in a row across the back, firing over the turret
	var tubes := []
	for i in 6:
		var a := (i - 2.5) * 0.3
		tubes.append(Transform3D(Basis.from_euler(Vector3(-0.6, a, 0)), Vector3(sin(a) * 0.56, 0.42, cos(a) * 0.56)))
	VehicleFittings.smoke_bank(k, t, Vector3(0, 0.3, 0.58), Vector3(0.9, 0.06, 0.14), Vector3.ZERO, tubes, 0.045, 0.24)
