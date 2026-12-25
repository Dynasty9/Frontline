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
	VehiclePhotoBody.add(k, "btr", Color.WHITE, {"camo": cam})
	# the wheels on their axles, mud flaps
	for s: float in [-1.0, 1.0]:
		for z: Variant in axles:
			k._wheel(m, Vector3(s * 1.2, wr, z), wr, 0.38, cam)
			VmCore._bx(k, m, Vector3(0.24, 0.22, 0.2), Vector3(s * 0.9, wr, z), "gunmetal_w")
		VehicleFittings.mudflap(k, m, Vector3(s * 1.2, 0.62, 2.48), Vector2(0.36, 0.36))
	for s: float in [-1.0, 1.0]:
		var sn := Vector3(s * 0.67, 0.38, 0).normalized()
		k._team_mark(m, team, Vector3(s * 1.462, 1.25, -1.7), Vector3(0.02, 0.2, 0.6))
		# the big white hull number on the sloped side between the first two
		# firing ports: battalion, company and vehicle, Soviet style
		VmCore._stencil(k, m, VehicleMarkings.tactical_number(rng_seed), 0.2, Vector3(s * 1.335, 1.6, -1.4), Vector3(0, 0, -s), sn, VehicleMarkings.STENCIL_WHITE)
	# the crew's kit across the roof between the troop hatches and the engine
	# deck, behind the turret's sweep
	VmCore.roof_kit(k, m, Vector3(0, roof, 0.8), PI / 2, Vector2(0.4, 1.1), 0)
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
