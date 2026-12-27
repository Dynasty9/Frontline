class_name VmT55
extends RefCounted
## The T-55A, the "old_tank" key (VmCore's core roster).
## Conventions and shared parts as in VmCore, which picks the builder by key.






## The T-55's cast dome: its rings (half width, reach forward, reach back,
## height), lofted bottom to top.
const T55_DOME := [[1.06, 1.08, 1.02, 0.02], [1.16, 1.2, 1.14, 0.13], [1.14, 1.15, 1.13, 0.32], [1.03, 0.99, 1.04, 0.5],
	[0.84, 0.76, 0.88, 0.65], [0.58, 0.5, 0.64, 0.75], [0.28, 0.22, 0.34, 0.8]]


## How far out the dome's flank is at height y and z (+x side): each ring's
## polygon where it crosses z, between the two rings either side of y.
static func _dome_x(y: float, z: float) -> float:
	for i in T55_DOME.size() - 1:
		var a: Array = T55_DOME[i]
		var b: Array = T55_DOME[i + 1]
		if y <= float(b[3]) or i == T55_DOME.size() - 2:
			var t := clampf((y - float(a[3])) / (float(b[3]) - float(a[3])), 0.0, 1.0)
			return lerpf(_ring_x(VmCore._round_ring(a[0], a[1], a[2], a[3]), z), _ring_x(VmCore._round_ring(b[0], b[1], b[2], b[3]), z), t)
	return 0.0


## Where a plan ring's polygon crosses z on its +x side.
static func _ring_x(r: PackedVector3Array, z: float) -> float:
	var x := 0.0
	for i in r.size():
		var p := r[i]
		var q := r[(i + 1) % r.size()]
		if p.x > 0.0 and q.x > 0.0 and (p.z - z) * (q.z - z) <= 0.0 and absf(q.z - p.z) > 0.00001:
			x = maxf(x, lerpf(p.x, q.x, (z - p.z) / (q.z - p.z)))
	return x








## An infrared searchlight's filter glass: the deep violet-black a Soviet
## IR lamp's face shows by day.
const IR_FILTER := Color(0.07, 0.055, 0.09)


## T-55A (the Rebels' old tank, full scale): the low hull with its 60-degree
## glacis and the V of the splash board across it, five big "starfish" road
## wheels a side with the gap after the first and the track sagging straight
## onto them (no return rollers), thin sheet-steel fenders running the full
## length with the external fuel tanks on the right and the stowage boxes and
## the exhaust on the left, two 200-litre drums on the back; the cast dome
## turret, its 100 mm D-10T with the fume extractor near the muzzle and the
## canvas boot over the mantlet, the IR searchlight beside the gun, the
## commander's cupola and the loader's hatch with its DShK, grab rails, the
## snorkel stowed on the back. Worn: faded, rust-streaked, a replacement road
## wheel in another army's green, a bent mudguard, mismatched fuel drums.
static func build(k: VehicleModels, team: int, rng_seed: int) -> void:
	var cam := VmCore._cam(team)
	var m := k.root
	var roof := 1.5
	var green := Color(0.29, 0.31, 0.22)
	# --- running gear: front idler, five road wheels (the gap after the
	# first), rear sprocket; the track sagging onto the wheels
	var tx := 1.32
	var tw := 0.58
	var rw := [-1.98, -0.88, -0.03, 0.82, 1.67]
	var wr := 0.405
	var wy := 0.48
	for s: float in [-1.0, 1.0]:
		var circles := []
		for i in rw.size():
			var z: float = rw[i]
			# one road wheel a replacement, still in its old green
			var odd := (s < 0.0 and i == 2) or (s > 0.0 and i == (rng_seed % 3) + 1 and rng_seed % 2 == 0)
			VmCore._road_wheel(k, m, Vector3(s * tx, wy, z), wr, tw * 0.82, "paint" if odd else cam, green if odd else (null as Variant), 6)
			circles.append(Vector3(z, wy, wr))
		VmCore._idler(k, m, Vector3(s * tx, 0.56, -2.72), 0.28, tw * 0.8, cam)
		VmCore._sprocket(k, m, Vector3(s * tx, 0.6, 2.58), 0.33, tw * 0.8, cam, null, 13)
		circles.append(Vector3(-2.72, 0.56, 0.28))
		circles.append(Vector3(2.58, 0.6, 0.33))
		VmCore._belt(k, m, s * tx, tw, circles, 0.075, true)
	# --- the hull: the belly between the tracks with the lower glacis, the
	# upper hull over the tracks, the glacis rising at 60 degrees
	k._add(m, VehicleModels.loft("core_t55_low", VmCore._oct(-1.0, 1.0, -2.78, 2.86, 0.08), VmCore._oct(-1.0, 1.0, -3.08, 3.06, 0.08), 0.42, 0.97), cam, null, Vector3.ZERO)
	var u0 := VmCore._oct(-1.0, 1.0, -3.1, 3.06, 0.05)
	var u1 := VmCore._oct(-1.0, 1.0, -3.08, 3.04, 0.05)
	# The belly fits between the tracks. The upper hull widens above
	# the return run, including when a road wheel is at full bump.
	var inner := VmCore._oct(-1.0, 1.0, -2.60, 3.01, 0.05)
	var shelf := VmCore._oct(-1.38, 1.38, -2.60, 3.01, 0.05)
	var u2 := VmCore._oct(-1.37, 1.37, -2.12, 2.98, 0.05)
	k._add(m, VehicleModels.solid(VmCore._rings([u0, u1, inner, shelf, u2], [0.96, 1.0, 1.25, 1.25, roof]), "core_t55_up"), cam, null, Vector3.ZERO)
	# the welds round the hull roof's edge, the glacis's top with it, down
	# in the joints
	VmCore._weld(k, m, VmCore._seated(u2, roof), cam)
	var ga := Vector2(-3.08, 1.0)
	var gb := Vector2(-2.12, roof)
	var gu := Vector3(0, gb.y - ga.y, gb.x - ga.x).normalized()
	# The glacis normal points up and forward, out of the plate.
	var gn := Vector3(0, gu.z, -gu.y)
	# the splash board: a V across the glacis, its point forward
	for s: float in [-1.0, 1.0]:
		var a := Vector3(0, ga.lerp(gb, 0.18).y, ga.lerp(gb, 0.18).x)
		var b := Vector3(s * 1.04, ga.lerp(gb, 0.62).y, ga.lerp(gb, 0.62).x)
		var mid := (a + b) * 0.5
		var along := (b - a).normalized()
		VmCore._on_face(k, m, mid, along, gn.cross(along), gn, Vector3(a.distance_to(b), 0.034, 0.075), cam)
	# spare track links bolted across the glacis below it, tow hooks under the nose
	var c := ga.lerp(gb, 0.79)
	VehicleTracks.spare_links(k, m, Vector3(0.53, c.y, c.x), Vector3.RIGHT, gn, 4, Vector3(0.175, 0.51, 0.046), 0.19)
	for s: float in [-1.0, 1.0]:
		VmCore._shackle(k, m, Vector3(s * 0.7, 0.78, -2.95))
	# the driver's hatch front left and his two periscopes, the lights on the
	# glacis corners: the headlight and the IR driving light on the left (its
	# lens long gone), one headlight on the right
	VehicleFittings.panel_hatch(k, m, Vector3(-0.72, roof + 0.025, -1.75), Vector3(0.62, 0.05, 0.56), cam, null, -1.0)
	for i in 2:
		VmCore._periscope(k, m, Vector3(-0.86 + i * 0.28, roof + 0.05, -2.08), (i - 0.5) * 0.4)
	for e: Variant in [[-0.9, 0.34, true], [-0.63, 0.34, false], [0.9, 0.34, true]]:
		var c2 := ga.lerp(gb, float(e[1]))
		var lp2 := Vector3(float(e[0]), c2.y + 0.16, c2.x + 0.06)
		k._cyl(k.root, 0.012, 0.012, 0.18, lp2 + Vector3(0, -0.1, 0.02), Vector3.ZERO, "gunmetal_w", null, 4, false)
		VehicleFittings.lamp_unit(k, m, lp2, Vector3(0.22, 0.19, 0.16), -1.0, [0.08] if bool(e[2]) else [], Rect2(), "", Vector3.ZERO, "round")
		if not bool(e[2]) and not k.burnt:
			k._cyl(m, 0.08, 0.08, 0.02, lp2 + Vector3(0, 0, -0.08), VmCore.X90, "plain_dark", null, 12, false)
		# The guard arches over the lamp. Keep its steel clear of the lens.
		for x: float in [-0.113, 0.113]:
			VmCore._bar(k, m, lp2 + Vector3(x, -0.082, -0.044), lp2 + Vector3(x, 0.115, -0.1), 0.018, 0.018, "gunmetal_w", null, false)
		VmCore._bx(k, m, Vector3(0.244, 0.018, 0.018), lp2 + Vector3(0, 0.124, -0.1), "gunmetal_w", null, Vector3.ZERO, false)
	# --- fenders: thin shelves the full length over the tracks with a lip
	# down their outer edge, on gussets, the front mudguards angled down (the
	# left one bent up), the rear ones
	for s: float in [-1.0, 1.0]:
		var front := Vector2(0.53, 0.21) if s > 0.0 else Vector2(0.56, -0.02)
		VehicleBody.track_guard(k, m, Vector3(s * 1.52, 1.28, -0.05), Vector3(0.3, 0.035, 5.6), s, cam, null, 6, 0.075, front, Vector2(0.525, 0.194))
	# the right fender: three external fuel tanks (dented, one streaked with
	# rust), a stowage box forward; their straps and pipes
	for i in 3:
		var z := 0.35 + i * 0.82
		# (each box tank, with its straps and filler cap, set a little askew
		# where the tank is dented). The tanks are painted with the hull, as
		# every army paints them; the middle one is a replacement in another
		# army's green, like the odd road wheel. (Bare steel, they glared
		# white from above.)
		var tank_mat := "paint" if i == 1 else cam
		VehicleRunningGear.fuel_tank(k, m, Vector3(1.52, 1.515, z), Vector3(0.27, 0.42, 0.74), 1.0, tank_mat, green if i == 1 else (null as Variant), false, Vector3(0, [0.0, 0.03, -0.02][i], [0.0, 0.02, 0.04][i]))
	VmCore._bx(k, m, Vector3(0.02, 0.3, 0.06), Vector3(1.665, 1.495, 0.97), "paint", VmCore.RUST, Vector3.ZERO, false)
	VmCore._bx(k, m, Vector3(0.02, 0.22, 0.05), Vector3(1.665, 1.445, 1.85), "paint", VmCore.RUST, Vector3.ZERO, false)
	VmCore._tube(k, m, Vector3(1.42, 1.675, 0.0), Vector3(1.42, 1.675, 2.6), 0.022, "gunmetal_w", null, 6)
	VehicleEquipment.storage(k, m, Vector3(1.52, 1.4975, -1.15), Vector3(0.27, 0.385, 0.95), cam)
	k.engine_deck = Vector3(-0.74, roof + 0.12, 1.85)
	k.engine_vent = Vector3(-1.45, 1.49, 1.35)
	# the left fender: stowage boxes, the spare parts box, the oil tank; the
	# exhaust louvre on the hull side above it, sooted round
	for e: Variant in [[-1.6, 0.85], [-0.55, 0.95], [0.55, 0.6]]:
		VehicleEquipment.storage(k, m, Vector3(-1.52, 1.475, float(e[0])), Vector3(0.26, 0.34, float(e[1])), cam, null, Vector3(0, 0.02, 0))
		VmCore._bx(k, m, Vector3(0.02, 0.06, 0.08), Vector3(-1.665, 1.555, float(e[0])), "gunmetal_w", null, Vector3.ZERO, false)
	VehicleRunningGear.fuel_tank(k, m, Vector3(-1.5, 1.475, 2.4), Vector3(0.34, 0.34, 0.8), -1.0, cam)
	# (turned about Y so the louvre faces out to the left)
	VehicleFittings.grille(k, m, Vector3(-1.415, 1.385, 1.35), Vector2(0.62, 0.18), Vector3(0, -PI / 2, 0), "gunmetal_w", null, 4)
	# the dark outlet behind the louvres, and the diesel's soot streaked back
	# along the side plate from their trailing edge to the fuel tank, graded
	# into the paint (it was one flat black slab running on past the louvres,
	# its edges hard as a sticker's)
	VmCore._bx(k, m, Vector3(0.02, 0.17, 0.6), Vector3(-1.385, 1.385, 1.35), "plain", Color(0.07, 0.07, 0.065), Vector3.ZERO, false)
	VehicleBody.soot(k, m, Vector3(-1.375, 1.385, 1.62), Vector3.BACK, Vector3(0.04, 1.0, 0), Vector3(-1.0, 0.04, 0), 0.9, 0.18)
	# rust streaks down the hull sides and the glacis corners
	for e: Variant in [[1.385, 1.22, -0.4, 0.32], [-1.385, 1.25, -0.9, 0.36], [1.385, 1.2, 2.2, 0.26], [-1.385, 1.18, 2.7, 0.3]]:
		VmCore._bx(k, m, Vector3(0.012, float(e[3]), 0.04), Vector3(float(e[0]), float(e[1]), float(e[2])), "paint", VmCore.RUST, Vector3.ZERO, false)
	# --- the engine deck: the louvred grilles, the access plates, the
	# radiator grille across the back
	VehicleFittings.grille(k, m, Vector3(0, roof + 0.03, 2.25), Vector2(2.2, 1.15), Vector3(-PI / 2, 0, 0), cam, null, 7)
	for s: float in [-1.0, 1.0]:
		VmCore._bx(k, m, Vector3(0.9, 0.035, 0.75), Vector3(s * 0.55, roof + 0.012, 0.95), cam, null, Vector3(0, s * 0.01, 0))
		VehicleDoors.pull(k, m, Vector3(s * 0.55, roof + 0.0295, 0.75), Vector3.UP, Vector3.RIGHT, 0.1, 0.0055, "gunmetal_w")
	k._cyl(m, 0.13, 0.13, 0.06, Vector3(0.6, roof + 0.03, 0.35), Vector3.ZERO, "gunmetal_w", null, 10, false)
	# --- the rear: the sloped plate, the two 200-litre drums on their
	# brackets (one rust-brown, one green), the unditching log under them,
	# tail lights, tow hooks
	VmCore._bx(k, m, Vector3(2.6, 0.4, 0.06), Vector3(0, 1.22, 3.06), "gunmetal_w", null, Vector3(-0.35, 0, 0))
	# (the drums are run dry first and dropped: about a crew in four has
	# dumped one, and its two brackets with it, as they're the drum's own
	# cradle bolted to the plate: left behind, the bare arms stuck out into
	# the air behind the deck like spikes; from the kit seed, so neighbours
	# differ, and scenery and wrecks carry both)
	var drums := VehicleCargo.kit(k, m, Vector3(0, 1.5, 3.3), 0x55d)
	var dropped := 0.0
	if drums != null and drums.randf() < 0.25:
		dropped = -1.0 if drums.randf() < 0.5 else 1.0
	for s: float in [-1.0, 1.0]:
		var dc: Color = Color(0.3, 0.2, 0.14) if s < 0.0 else Color(0.28, 0.31, 0.22)
		# Each drum lies fore and aft with its bung head to the rear, strapped
		# down to the two brackets off the plate.
		if s != dropped:
			VehicleEquipment.drum(k, m, Vector3(s * 0.66, 1.5, 3.3), 0.29, 0.86, Vector3.BACK, "paint", dc, Vector3(s, 1, 0), 0.2, [-0.15, 0.25], 16)
			for dz: float in [-0.15, 0.25]:
				VmCore._bar(k, m, Vector3(s * 0.66, 1.18, 3.06), Vector3(s * 0.66, 1.2, 3.3 + dz), 0.05, 0.04, "gunmetal_w", null, false)
		VmCore._taillight(k, m, Vector3(s * 1.2, 1.25, 3.1))
		VmCore._shackle(k, m, Vector3(s * 0.75, 0.7, 2.95), 1.0)
	k._cyl(m, 0.13, 0.14, 2.7, Vector3(0, 1.0, 3.12), VmCore.Z90, "bark", null, 10)
	VmCore._beam_fittings(k, m, Vector3(0, 1.0, 3.12), 1.35, 0.13, 0.14, [-0.78, 0.78])
	for x: float in [-0.95, 0.95]:
		VmCore._bx(k, m, Vector3(0.05, 0.3, 0.3), Vector3(x, 1.02, 3.12), "gunmetal_w", null, Vector3.ZERO, false)
	VmCore._antenna(k, m, Vector3(-1.1, roof, 2.85), 1.8)
	k._team_mark(m, team, Vector3(0, roof + 0.012, 1.5), Vector3(0.7, 0.02, 0.4))
	# --- the turret: the cast dome
	var t := k._pivot(m, Vector3(0, roof, -0.95))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.03, 0.0), 1.02, 1.06, 0.06, "gunmetal_w", null, 22)
	var dome := []
	for r: Array in T55_DOME:
		dome.append(VmCore._round_ring(r[0], r[1], r[2], r[3]))
	k._add(t, VehicleModels.solid(dome, "core_t55_dome", true), "cast_" + cam, null, Vector3.ZERO)
	# the cast mantlet in the dome's front and the canvas boot over the gun
	var gy := 0.4
	k._add(t, VehicleModels.solid([VmCore.ring_z([-0.36, gy - 0.26, 0.36, gy - 0.26, 0.42, gy - 0.1, 0.42, gy + 0.14, 0.3, gy + 0.28, -0.3, gy + 0.28, -0.42, gy + 0.14, -0.42, gy - 0.1], -0.85),
		VmCore.ring_z([-0.3, gy - 0.22, 0.3, gy - 0.22, 0.36, gy - 0.08, 0.36, gy + 0.1, 0.26, gy + 0.22, -0.26, gy + 0.22, -0.36, gy + 0.1, -0.36, gy - 0.08], -1.24)], "core_t55_mant"), cam, null, Vector3.ZERO)
	# the 100 mm: the long tapering barrel, the fume extractor near the muzzle
	var trunnion := Vector3(0, gy, -1.38)
	k.gun_mount = k._pivot(t, trunnion)
	var slide := k._pivot(k.gun_mount, -trunnion)
	# the boot: pleated canvas from the mantlet's face, tied round the barrel,
	# with the gun so it lays as the gun elevates (on the turret, the barrel
	# swung out through its side)
	var boot := k._pivot(slide, Vector3(0, gy, 0))
	VehicleMounts.gun_boot(k, boot, -1.24, 0.2, 0.07, 0.3)
	k._fold(boot)
	VehicleFittings.barrel(k, slide, Vector3(0, gy, -1.5), Vector3(0, gy, -5.065), 0.07, cam, null, false)
	VehicleFittings.evacuator(k, slide, Vector3(0, gy, -4.42), 0.118, 0.64, cam)
	k.gun_tip = k._tip(slide, Vector3(0, gy, -5.1))
	# the coaxial PKT's port right of the gun
	VehicleWeapons.coax(k, t, Vector3(0.27, gy - 0.02, -1.26), 0.16, 0.022)
	k.mg_tip = k._tip(t, Vector3(0.27, gy - 0.02, -1.34))
	# the L-2 IR searchlight on its bracket to the right of the gun, braced
	# to the mantlet
	VehicleFittings.searchlight(k, t, Vector3(0.5, 0.82, -1.02), Vector3.FORWARD, 0.17, 0.34, "bracket", Vector3(0.5, 0.52, -0.98), cam)
	# its IR filter over the face, the near-black violet glass a Luna lamp
	# shows by day (a clear white-light reflector glared off the turret as a
	# second headlight); a wreck keeps its old face
	if not k.wreck:
		k._cyl(t, 0.153, 0.153, 0.008, Vector3(0.5, 0.82, -1.178), Vector3(PI / 2, 0, 0), "glass", IR_FILTER, 16, false)
	VmCore._bar(k, t, Vector3(0.38, 0.5, -1.1), Vector3(0.42, 0.74, -1.04), 0.03, 0.03, "gunmetal_w", null, false)
	# the gunner's sight port front left, the ventilator dome front right
	k.periscope = Vector3(-0.45, 0.73, -0.89)
	VehicleMounts.sight(k, t, Vector3(-0.45, 0.72, -0.72), Vector3(0.18, 0.12, 0.24), [Rect2(Vector2(0, -0.016), Vector2(0.12, 0.06))], "gunmetal_w", null, Vector3.ZERO, Vector3(0.2, 0, 0))
	k._cyl(t, 0.12, 0.15, 0.08, Vector3(0.12, 0.8, -0.5), Vector3.ZERO, cam, null, 12)
	# (its cap painted with the turret: in bare steel it was a second pale
	# disc on the roof from above)
	k._cyl(t, 0.16, 0.13, 0.06, Vector3(0.12, 0.86, -0.5), Vector3.ZERO, cam, null, 12)
	# the commander's cupola on the left with its vision blocks and the small
	# IR spotlight, the loader's hatch on the right with the DShK on its ring
	var cp := Vector3(-0.44, 0.73, 0.18)
	VehicleMounts.cupola(k, t, cp + Vector3(0, 0.08, 0), 0.34, 0.37, 0.16, 5, -1.0, 0.5, cam, null, Vector3(0.11, 0.06, 0.05))
	VmCore._hatch(k, t, cp + Vector3(0, 0.14, 0.02), 0.27, cam)
	VehicleFittings.searchlight(k, t, cp + Vector3(0, 0.3, -0.34), Vector3.FORWARD, 0.08, 0.14, "bracket", cp + Vector3(0, 0.17, -0.3))
	if not k.wreck:
		k._cyl(t, 0.072, 0.072, 0.006, cp + Vector3(0, 0.3, -0.404), Vector3(PI / 2, 0, 0), "glass", IR_FILTER, 16, false)
	var lp := Vector3(0.46, 0.7, 0.28)
	k._cyl(t, 0.36, 0.38, 0.08, lp + Vector3(0, 0.04, 0), Vector3.ZERO, cam, null, 16)
	# the ring's race round the open hatch, painted with the turret, the
	# hatch dark inside it: a solid steel disc here read from above as a
	# closed grey plate under the gun, though its lid stands open behind
	k._add(t, VmCore._annulus(0.27, 0.39, 0.04, 18), cam, null, lp + Vector3(0, 0.08, 0))
	k._cyl(t, 0.275, 0.275, 0.004, lp + Vector3(0, 0.082, 0), Vector3.ZERO, "plain_dark", null, 18, false)
	k._cyl(t, 0.3, 0.32, 0.05, lp + Vector3(0.0, 0.2, 0.52), Vector3(-0.35, 0, 0), cam, null, 16)
	VmCore._bx(k, t, Vector3(0.24, 0.06, 0.1), lp + Vector3(0, 0.12, 0.36), "gunmetal_w", null, Vector3.ZERO, false)
	k.roof_gun = lp + Vector3(0, 0.56, -0.35)
	# the DShK's pintle on the ring's race, its cradle under the receiver
	VehicleMounts.pintle(k, t, lp + Vector3(0, 0.12, -0.3), k.roof_gun + Vector3(0, 0, 0.1), "gunmetal_w", null, Vector2(0.03, 0.04), Vector2(0.13, 0.15))
	VmCore._dshk(k, t, k.roof_gun)
	# grab rails round the dome, the snorkel stowed across the back, a rolled
	# tarpaulin, lifting eyes
	for s: float in [-1.0, 1.0]:
		var rp := []
		for i in 5:
			var a := -1.0 + i * 0.52
			rp.append(Vector3(s * sin(PI / 2 + a) * 1.18 * 0.98, 0.36, -cos(PI / 2 + a) * 1.16 * 0.98 - 0.0))
		VmCore._path(k, t, rp, 0.016, "gunmetal_w", null, 6)
		for q: Variant in [rp[0], rp[4]]:
			VmCore._tube(k, t, q, (q as Vector3) * Vector3(0.93, 1.0, 0.93), 0.016, "gunmetal_w", null, 6, false)
		VmCore._eye(k, t, Vector3(s * 0.6, 0.7, -0.62), s * 0.5)
		k._team_mark(t, team, Vector3(s * 1.155, 0.26, 0.15), Vector3(0.02, 0.18, 0.5))
		# the turret number, painted big on both flanks of the dome as on
		# every T-55 that ever served, a little ahead of the identification
		# panel; laid on the cast curve, 12 mm out from its facets
		var number := VehicleMarkings.tactical_number(rng_seed)
		var side: float = s
		var on_dome := func(q: Vector2) -> Vector3:
			var y := 0.47 + q.y
			var z := -0.3 - side * q.x
			return Vector3(side * (_dome_x(y, z) + 0.012), y, z)
		VehicleMarkings.digits(k, t, number, 0.17, on_dome, Vector3(s, 0.35, 0), VehicleMarkings.STENCIL_WHITE, Vector2.ZERO, "tactical")
	# (the snorkel's tube painted, as the tanks are)
	k._cyl(t, 0.16, 0.16, 1.7, Vector3(-0.15, 0.36, 1.2), VmCore.Z90, "paint", Color(0.32, 0.33, 0.26), 12)
	for x: float in [-0.75, 0.45]:
		k._cyl(t, 0.175, 0.175, 0.04, Vector3(x, 0.36, 1.2), VmCore.Z90, "gunmetal_w", null, 12, false)
		VmCore._bar(k, t, Vector3(x, 0.36, 1.04), Vector3(x, 0.42, 0.96), 0.04, 0.03, "gunmetal_w", null, false)
	VehicleCloth.roll(k, t, Vector3(0.82, 0.48, 0.55), 0.14, 1.1, Vector3(PI / 2, 0.55, 0), Color(0.35, 0.33, 0.24))
	VmCore._antenna(k, t, Vector3(-0.62, 0.72, 0.62), 2.1)
	# rust round the cupola and a streak down the dome's flank
	VmCore._bx(k, t, Vector3(0.012, 0.22, 0.05), Vector3(1.1, 0.25, -0.6), "paint", VmCore.RUST, Vector3(0, 0.5, 0.1), false)
