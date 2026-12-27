class_name VmNyx
extends RefCounted
## Nyx: Rheinmetall Wiesel AWC tankette: one of VmIndep's models (VmIndep.build picks it by key).
## Conventions and shared parts as in VmIndep.


## Wiesel: a tiny box on four road wheels a side, the long shallow glacis with
## the driver's hatch front-left and the engine grilles front-right, the
## weapon mount at the back of the roof. kind: "ac" (open 20 mm cannon
## mount), "at" (twin missile launcher and a .50), "aa" (two four-round
## Stinger-class pods and a .50) or "recon" (radar and a periscope mast).
static func build(k: VehicleModels, team: int, kind: String, rng_seed := 0) -> void:
	var pc := VmIndep._paint(team)
	var cam: String = pc[0]
	var col: Variant = pc[1]
	var m := k.root
	for s: float in [-1.0, 1.0]:
		VmIndep._running_gear(k, s, 0.72, 0.26, [-0.95, -0.38, 0.19, 0.76], 0.19, Vector3(-1.42, 0.46, 0.18), Vector3(1.38, 0.38, 0.19), [-0.1], 0.53, 0.05, cam, col)
	# hull: the belly between the tracks, the upper hull over them with the
	# long glacis
	k._add(m, VmIndep._block("indep_nyx_low", VmIndep._oct(-0.55, 0.55, -1.38, 1.5, 0.06), VmIndep._oct(-0.58, 0.58, -1.77, 1.76, 0.06), 0.28, 0.66, 0.03), cam, col, Vector3.ZERO)
	k._add(m, VmIndep._armour([VmIndep._ring(VmIndep._oct(-0.91, 0.91, -1.775, 1.775, 0.04), 0.66), VmIndep._ring(VmIndep._oct(-0.91, 0.91, -1.7, 1.775, 0.04), 0.78), VmIndep._ring(VmIndep._oct(-0.88, 0.88, -0.92, 1.73, 0.04), 1.2)], "indep_nyx_up", 0.035), cam, col, Vector3.ZERO)
	var ga := Vector2(-1.7, 0.78)
	var gb := Vector2(-0.92, 1.2)
	# the driver's hatch and periscopes front-left, the engine grille on the
	# glacis front-right, the exhaust on the right flank
	VehicleFittings.panel_hatch(k, m, Vector3(-0.42, 1.22, -0.62), Vector3(0.48, 0.05, 0.5), cam, col)
	for i in 3:
		VehicleFittings.periscope(k, m, Vector3(-0.56 + i * 0.14, 1.21, -0.9), Vector3(0.12, 0.07, 0.05), Vector3(-0.5, 0, 0))
	VmIndep._glacis_grille(k, m, 0.42, 0.72, ga, gb, 0.3, 0.92, cam, col, 5)
	# (the exhaust's heat shield in the hull's paint; a wreck keeps it bare)
	k._box(m, Vector3(0.1, 0.16, 0.45), Vector3(0.95, 0.98, -0.75), "gunmetal_w" if k.wreck else cam, null if k.wreck else col)
	VehicleFittings.exhaust(k, m, Vector3(0.98, 0.9, -0.94), Vector3.FORWARD, 0.12, 0.04, false)
	for s: float in [-1.0, 1.0]:
		# headlights with guards on the glacis corners, tow eyes, smoke
		# dischargers on the roof's front corners
		VmIndep._light(k, m, Vector3(s * 0.7, 0.86, -1.72), 0.18, 0.09)
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.32, 0.6, -1.76), -1.0, Vector3(0.08, 0.1, 0.12), 0.04)
		VmIndep._smoke(k, m, Vector3(s * 0.74, 1.22, -0.78), 3, s * -0.5, 0.5, 0.04)
		# a stowage box on each flank aft, tail lights, a jerrycan
		VehicleEquipment.storage(k, m, Vector3(s * 0.95, 0.98, 1.1), Vector3(0.1, 0.24, 0.6), cam, col, Vector3.ZERO)
		VmIndep._light(k, m, Vector3(s * 0.7, 0.98, 1.79), 0.16, 0.08, 1.0, false, true)
	# rear: the crew door and its handle, the tow pintle, a jerrycan rack
	VehicleDoors.leaf(k, m, Vector3(0.7, 0.42, 0.05), Vector3(-0.08, 0.95, 1.79), cam, col, Vector3.ZERO, 2)
	VehicleDoors.lever(k, m, Vector3(0.18, 0.95, 1.815), Vector3.BACK, Vector3.DOWN, 0.1, 0.095)
	VehicleMounts.hitch(k, m, Vector3(0, 0.55, 1.8), Vector3(0.12, 0.1, 0.14))
	VmIndep._jerrycan(k, m, Vector3(0.52, 0.6, 1.9), Color(0.3, 0.33, 0.23), PI / 2)
	VmIndep._antenna(k, m, Vector3(0.72, 1.2, 1.55), 1.7)
	# the crew's kit on the deck behind the weapon mount's sweep, clear of the
	# antenna and the recon mast (a two-man tankette carries its kit outside:
	# the bare deck read from above as a plain lid round the mount); the patch
	# is kept under the width an ammunition-can pair needs (the two cans cost
	# the little hull a twentieth of its vertices), so its crews carry a
	# bundle or the coiled tow cable
	VmCore.roof_kit(k, m, Vector3(0.22, 1.2, 1.35), PI / 2, Vector2(0.34, 0.6), 0, Color(0.33, 0.35, 0.24))
	k._team_mark(m, team, Vector3(0.915, 0.95, 0.3), Vector3(0.03, 0.18, 0.5))
	k._team_mark(m, team, Vector3(-0.915, 0.95, 0.3), Vector3(0.03, 0.18, 0.5))
	VehicleMarkings.side_number(k, m, VehicleMarkings.tactical_number(rng_seed, VmIndep.TAC), 0.17, Vector3(0.91, 0.7, 1.7), Vector3(0.91, 0.7, -0.9), Vector3(0.88, 1.18, -0.9), Vector3(0.88, 1.18, 1.7), Vector2(0.75, 0.48), VehicleMarkings.STENCIL_AAF)
	if kind == "recon":
		# the periscope mast, extended, at the back left
		k._box(m, Vector3(0.24, 0.1, 0.24), Vector3(-0.5, 1.25, 1.25), "gunmetal_w")
		VehicleMounts.mast_segment(k, m, Vector3(-0.5, 1.5, 1.25), 0.45, 0.08, cam, col)
		VehicleMounts.mast_segment(k, m, Vector3(-0.5, 1.92, 1.25), 0.45, 0.055, "gunmetal_w", null)
		VehicleMounts.mast_segment(k, m, Vector3(-0.5, 2.3, 1.25), 0.4, 0.04, "gunmetal_w", null)
		VmIndep._sensor_head(k, m, Vector3(-0.5, 2.6, 1.25), cam, col, 0.55)
		# the radar: a flat array on a turning pedestal over its electronics
		var r := k._pivot(m, Vector3(0.1, 1.2, 0.2))
		k.turret = r
		VehicleMounts.turret_ring(k, r, Vector3(0, 0.04, 0), 0.3, 0.32, 0.08, "gunmetal_w", null, 14)
		k._box(r, Vector3(0.46, 0.22, 0.4), Vector3(0, 0.19, 0.05), cam, col)
		k._cyl(r, 0.06, 0.06, 0.2, Vector3(0, 0.38, 0), Vector3.ZERO, "gunmetal_w", null, 8)
		VehicleMounts.radar_array(k, r, Vector3(0.8, 0.46, 0.07), Vector3(0, 0.66, -0.02), cam, col, Vector3(0.25, 0, 0))
		k._box(r, Vector3(0.72, 0.38, 0.02), Vector3(0, 0.66, -0.065), "plain_dark", null, Vector3(0.25, 0, 0), false)
		k._box(r, Vector3(0.2, 0.12, 0.12), Vector3(0, 0.66, 0.08), "gunmetal_w")
		return
	# the weapon mount: a low armoured turntable at the back of the roof
	var t := k._pivot(m, Vector3(0, 1.2, 0.45))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0), 0.5, 0.52, 0.08, "gunmetal_w", null, 16)
	k._add(t, VmIndep._armour([VmIndep._ring(VmIndep._oct(-0.42, 0.42, -0.5, 0.45, 0.14), 0.0), VmIndep._ring(VmIndep._oct(-0.36, 0.36, -0.38, 0.4, 0.12), 0.3)], "indep_nyx_mount", 0.03), cam, col, Vector3(0, 0.08, 0))
	# the roof plate welded onto the mount's sloped plates: the bead down the
	# middle of its ground-off edge (the smooth cast-looking cone had no plate
	# edge to catch the light); a wreck keeps the plain one
	if not k.wreck:
		var rim := Array(VmIndep._ring(VmIndep._oct(-0.348, 0.348, -0.371, 0.3875, 0.115), 0.365))
		rim.append(rim[0])
		VehicleBody.bead(k, t, rim, 0.01, cam, col, 4, false)
	match kind:
		"ac":
			# the Rh 202 in its cradle on top: its long receiver under the top
			# cover, and at the receiver's front the dual feeder, wider than the
			# gun, which takes a belt from each side - high explosive from one
			# box, armour piercing from the other, the gunner choosing between
			# them shot by shot - each belt in its chute from its box beside the
			# receiver; a sight
			VehicleMounts.mantlet(k, t, Vector3(0.26, 0.2, 0.66), Vector3(-0.04, 0.47, -0.08), cam, col)
			VehicleMounts.receiver(k, t, Vector3(0.18, 0.18, 0.84), Vector3(-0.04, 0.6, -0.02))
			k._add(t, BevelMesh.make(Vector3(0.185, 0.035, 0.4), 0.008), "gunmetal_w", null, Vector3(-0.04, 0.7, 0.1))
			k._add(t, BevelMesh.make(Vector3(0.28, 0.13, 0.2), 0.012), "gunmetal_w", null, Vector3(-0.04, 0.63, -0.3))
			VehicleWeapons.autocannon(k, t, Vector3(-0.04, 0.58, -0.42), Vector3(-0.04, 0.58, -2.36), Vector2(0.06, 0.4), Vector2(0.032, 0.032), Vector2(0.05, 0.16))
			k.mg_tip = k._tip(t, Vector3(-0.04, 0.58, -2.38))
			var ammo := Color(0.3, 0.33, 0.23)
			for s: float in [-1.0, 1.0]:
				var bx: float = -0.04 + s * 0.23
				VehicleFittings.ammo_can(k, t, Vector3(bx, 0.55, 0.1), ammo, Vector3.ZERO, Vector3(0.16, 0.24, 0.38))
				k._box(t, Vector3(0.006, 0.06, 0.12), Vector3(-0.04 + s * 0.141, 0.64, -0.3), "plain_dark", Color(0.03, 0.03, 0.03), Vector3.ZERO, false)
				var a := Vector3(bx - s * 0.03, 0.69, -0.04)
				var arch := Vector3(-0.04 + s * 0.19, 0.72, -0.2)
				var f := Vector3(-0.04 + s * 0.155, 0.66, -0.3)
				for leg: Array in [[a, arch], [arch, f]]:
					VmIndep._strip(k, t, leg[0], leg[1], Vector2(0.08, 0.024), "metal_dark", Color(0.12, 0.12, 0.11), Vector3.RIGHT)
			VehicleMounts.sight(k, t, Vector3(0.3, 0.5, -0.28), Vector3(0.16, 0.18, 0.24), [Rect2(Vector2(0, 0.02), Vector2(0.1, 0.08))], cam, col)
			k._cyl(t, 0.2, 0.2, 0.05, Vector3(0.18, 0.4, 0.25), Vector3.ZERO, cam, col, 12)
		"at":
			# a twin launcher for the fire-and-forget missiles on the left, a
			# sight head in the middle, the .50 on the right
			k._box(t, Vector3(0.1, 0.32, 0.3), Vector3(-0.3, 0.46, 0.0), cam, col)
			for i in 2:
				var lx := -0.44 - i * 0.2
				VehicleWeapons.launch_tube(k, t, Vector3(lx, 0.58, -0.1), 0.08, 1.1, "paint", Color(0.33, 0.35, 0.26), Color(0.3, 0.32, 0.24))
			k._box(t, Vector3(0.44, 0.04, 0.6), Vector3(-0.54, 0.68, -0.1), "gunmetal_w", null, Vector3.ZERO, false)
			k.gun_tip = k._tip(t, Vector3(-0.54, 0.58, -0.72))
			VmIndep._sensor_head(k, t, Vector3(0.0, 0.62, -0.15), cam, col, 0.6)
			_nyx_m2(k, t, Vector3(0.36, 0.48, 0.0), cam, col)
		"aa":
			# two four-round pods either side of the sight head, the .50
			# under the left one
			VmIndep._sensor_head(k, t, Vector3(0.0, 0.58, -0.12), cam, col, 0.65)
			k._cyl(t, 0.04, 0.04, 1.05, Vector3(0, 0.62, 0.05), VmIndep.Z90, "gunmetal_w", null, 8)
			for s: float in [-1.0, 1.0]:
				# each pod is lugged to the cross tube on its inboard face
				var px: float = s * 0.52
				VehicleWeapons.missile_box(k, t, Vector3(px, 0.62, -0.1), Vector3(0.3, 0.3, 1.45), 2, 2, 0.055, cam, col, Vector3.ZERO, false, Vector3(-s, 0, 0), Vector2(0.14, 0.14))
			k.gun_tip = k._tip(t, Vector3(0.52, 0.62, -0.86))
			_nyx_m2(k, t, Vector3(-0.52, 0.32, -0.05), cam, col)
	VmIndep._smoke(k, t, Vector3(0.0, 0.38, 0.42), 2, PI, 0.5, 0.04)


## The Nyx's .50 cal, drawn a size down to suit the little tankette, on a
## small cradle with its ammunition box on the right. Sets k.mg_tip.
static func _nyx_m2(k: VehicleModels, p: Node3D, pos: Vector3, cam: String, col: Variant) -> void:
	k._box(p, Vector3(0.18, 0.12, 0.4), pos + Vector3(0, -0.08, 0.05), cam, col)
	VehicleWeapons.hmg(k, p, pos + Vector3(0, 0.04, 0.02), pos + Vector3(0, 0.04, -1.32), 0.8, 1.0, false, "gunmetal_w", Color(0.3, 0.33, 0.23))
	k.mg_tip = k._tip(p, pos + Vector3(0, 0.04, -1.32))
