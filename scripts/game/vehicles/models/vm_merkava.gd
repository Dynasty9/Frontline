class_name VmMerkava
extends RefCounted
## tracked: the Merkava IV family: one of VmNato's models (VmNato.build picks it by key).
## Conventions and shared parts as in VmNato.








## The Merkava IV hull: the long shallow glacis over the front engine with its
## sharp nose, the flat hull roof aft, the sponsons over the tracks with the
## big side skirts, the rear door into the troop compartment. era: reactive
## armour on the glacis and skirts. Returns nothing; the roof is at y 1.9.
static func _mk_hull(k: VehicleModels, team: int, cam: String, era: bool) -> void:
	var m := k.root
	VmNato._mk_running(k, m)
	# lower hull between the tracks: the lower nose plate, the belly, the tail
	k._add(m, VehicleModels.loft("nato_mk_low", [-1.08, -3.2, 1.08, -3.2, 1.08, 3.5, -1.08, 3.5], [-1.1, -3.82, 1.1, -3.82, 1.1, 3.78, -1.1, 3.78], 0.45, 1.21), cam, null, Vector3.ZERO)
	# the upper hull: the sponsons over the tracks, the glacis rising from the
	# nose to the front of the roof, the roof flat back to the rear
	var u0 := [-1.5, -3.82, 1.5, -3.82, 1.78, -3.42, 1.78, 3.78, -1.78, 3.78, -1.78, -3.42]
	var u1 := [-1.24, -0.92, 1.24, -0.92, 1.72, -0.52, 1.72, 3.72, -1.72, 3.72, -1.72, -0.52]
	var up := VmNato._rings([u0, 1.2, u1, 1.9])
	k._add(m, VehicleModels.loft("nato_mk_up", u0, u1, 1.2, 1.9, 0.05), cam, null, Vector3.ZERO)
	# the welds along the hull roof's chamfered edges (the back edge stays
	# under the bustle) and down the glacis's corners to the chamfer
	VmNato._weld(k, m, VmNato._seated(up, 0.05, [4, 5, 0, 1, 2, 3]), cam)
	var feet := VmNato._seated(up, 0.05, [0, 1, 5, 2], true)
	for s: float in [-1.0, 1.0]:
		var i := 1 if s > 0.0 else 0
		VmNato._weld(k, m, [Vector3(s * 1.5, 1.2, -3.82), feet[i]], cam)
		VmNato._weld(k, m, [Vector3(s * 1.78, 1.2, -3.42), feet[i + 2]], cam)
	# the nose: a heavy cast beak with tow eyes and the headlight clusters
	k._box(m, Vector3(2.9, 0.12, 0.16), Vector3(0, 1.18, -3.84), cam)
	for s: float in [-1.0, 1.0]:
		VmNato._shackle(k, m, Vector3(s * 0.75, 0.98, -3.62))
		VmNato._lamp(k, m, Vector3(s * 1.25, 1.42, -3.08), 0.07)
		k._box(m, Vector3(0.36, 0.06, 0.24), Vector3(s * 1.25, 1.5, -3.06), "gunmetal_w", null, Vector3(-0.24, 0, 0))
	# glacis: the engine access panel (hinged along its top) and the big
	# intake grilles, the driver's hatch and periscopes at the top on the left
	var ga := Vector2(-3.82, 1.2)
	var gb := Vector2(-0.92, 1.9)
	VmNato._zy_grille(k, m, 0.55, 1.3, ga.lerp(gb, 0.3), ga.lerp(gb, 0.8), 0.04, cam, 7)
	VmNato._zy_hatch(k, m, -0.6, 0.9, ga.lerp(gb, 0.25), ga.lerp(gb, 0.6), 0.04, 0.02, cam)
	VehicleFittings.hatch(k, m, Vector3(-0.85, 1.92, -1.25), 0.28, cam, null, 1.0, 0.06)
	for i in 3:
		VehicleFittings.periscope(k, m, Vector3(-1.05 + i * 0.2, 1.88, -1.58), Vector3(0.15, 0.1, 0.07), Vector3(-0.24, (i - 1) * 0.3, 0))
	# the exhaust louvres on the left of the glacis, facing out of the side,
	# the recess behind them clear of the side leaning in
	VehicleFittings.grille(k, m, Vector3(-1.8, 1.48, -2.1), Vector2(1.0, 0.3), Vector3(0, -PI / 2, 0), "gunmetal_w", null, 4)
	VmNato._soot(k, m, Vector3(-1.756, 1.48, -1.6), Vector3.BACK, Vector3(0.0855, 0.9963, 0), Vector3(-0.9963, 0.0855, 0), 0.85, 0.26)
	# skirts: bolted heavy panels hanging off the sponsons, the front one raked
	for s: float in [-1.0, 1.0]:
		var sx: float = s * 1.82
		for i in 5:
			var z := -2.25 + i * 1.12
			VehicleEquipment.skirt(k, m, Vector3(sx, 0.93, z), Vector3(0.08, 0.62, 1.08), s, cam)
		VehicleEquipment.skirt_bow(k, m, Vector3(sx, 0.98, -3.22), Vector3(0.08, 0.55, 0.9), s, cam, null, Vector3(0.42, 0, 0))
		# the rail along the sponson edge the skirts hang from (painted with
		# the hull: bare, it read from above as a pale stripe down each side)
		# and a tow cable on it
		k._box(m, Vector3(0.1, 0.06, 6.9), Vector3(s * 1.8, 1.24, -0.02), cam)
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.79, 1.4, -2.9), Vector3(s * 1.76, 1.4, 1.6)], 0.028, 0.04)
		# tool boxes along the sponson (the hull roof aft stays clear: the
		# bustle and its chains sweep over it), the long one's latch lever
		VehicleEquipment.storage(k, m, Vector3(s * 1.82, 1.52, 1.0), Vector3(0.12, 0.3, 1.1), cam)
		VehicleEquipment.storage(k, m, Vector3(s * 1.82, 1.52, 2.3), Vector3(0.12, 0.3, 0.7), cam)
		VehicleDoors.lever(k, m, Vector3(s * 1.88, 1.55, 0.946), Vector3(s, 0, 0), Vector3.BACK, 0.134, 0.03, 0.015)
		VmNato._taillight(k, m, Vector3(s * 1.45, 1.58, 3.8))
		VmNato._shackle(k, m, Vector3(s * 0.85, 0.85, 3.6), 1.0)
		if era:
			# reactive armour bricks over the skirts and up the glacis, each
			# facing out of the side it covers
			for i in 6:
				for j in 2:
					VehicleMounts.era_brick(k, m, Vector3(s * 1.9, 0.72 + j * 0.33, -2.4 + i * 0.93), Vector3(0.86, 0.3, 0.12), Vector3(0, s * PI / 2, 0), cam)
	if era:
		# the glacis bricks lie along its slope (as _zy lays a plate), turned
		# over so their covers face up and out of the plate
		var gd := (gb - ga) * 0.1
		var gn := Vector2(-gd.normalized().y, gd.normalized().x)
		var glacis := Vector3(atan2(gd.x, gd.y) + PI, 0, 0)
		for i in 4:
			for j in 5:
				var f := 0.06 + j * 0.115
				var x := (i - 1.5) * 0.72
				if absf(x + 0.6) < 0.4 and f > 0.7:
					continue
				var c := ga.lerp(gb, f + 0.05) + gn * 0.08
				VehicleMounts.era_brick(k, m, Vector3(x, c.y, c.x), Vector3(0.66, gd.length(), 0.12), glacis, cam)
	# the rear: the troop door with its lever handle and vision block, steps,
	# stowage baskets
	# (the door in the upright back plate, its sill where the tail plate
	# starts to slope away under it: run on down, its foot hung 15 cm off it)
	var sill := 0.75 if k.wreck else 1.08
	VehicleDoors.leaf(k, m, Vector3(1.0, 1.85 - sill, 0.08), Vector3(0.2, (1.85 + sill) * 0.5, 3.8), cam, null, Vector3.ZERO, 2)
	VehicleDoors.lever(k, m, Vector3(0.55, 1.415, 3.84), Vector3.BACK, Vector3.DOWN, 0.165, 0.05)
	VehicleGlazing.rectangle(k, m, Vector2(0.24, 0.14), Vector3(0.2, 1.62, 3.85), Vector3.ZERO, false, null, 0.04)
	for y: Variant in ([0.88, 1.7] if k.wreck else [1.19, 1.7]):
		VehicleDoors.hinge(k, m, Vector3(-0.32, y, 3.82), Vector3.BACK, Vector3.UP, 0.04, "gunmetal_w")
	# (the fold-down tread held level by a stay at each end, back under it to
	# the sloping tail plate: on its own it stuck out like a shelf)
	VehicleFrames.step(k, m, Vector3(0.2, 0.68, 3.9), Vector2(0.9, 0.3), Vector3.ZERO, "gunmetal_w", null)
	for x: float in ([] if k.wreck else [-0.2, 0.6]):
		VmNato._beam(k, m, Vector3(x, 0.665, 3.99), Vector3(x, 0.47, 3.51), 0.04, 0.012, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		VehicleMounts.basket(k, m, Vector3(s * 1.2, 1.32, 3.98), Vector3(0.62, .36, 0.36), "paint", VmNato.STOW)
		k._bag(m, Vector3(0.5, 0.42, 0.3), Vector3(s * 1.2, 1.56, 3.98), "canvas", VmNato.BAG)
		VmNato._jerry(k, m, Vector3(s * 1.62, 1.55, 3.92), Color(0.3, 0.33, 0.22), Vector3(0, PI / 2, 0))
	var mx := 1.975 if era else 1.865
	VmNato._team_mark(k, m, team, Vector3(mx, 0.95, 1.2), Vector3(0.02, 0.24, 0.8))
	VmNato._team_mark(k, m, team, Vector3(-mx, 0.95, 1.2), Vector3(0.02, 0.24, 0.8))


## The Merkava IV turret: a long, sharply wedged nose round a small mantlet,
## the roof sloping down to it, the long bustle overhanging the hull with the
## ball-and-chain curtain hanging under it, sights, cupola, smoke dischargers,
## 120 mm with its thermal sleeve and fume extractor. up: reactive armour on
## the turret sides and a remote .50 on the roof.
static func _mk_turret(k: VehicleModels, team: int, cam: String, up: bool, rng_seed := 0) -> void:
	var m := k.root
	var t := k._pivot(m, Vector3(0, 1.9, 0.75))
	k.turret = t
	# the turret's body: the wedge in front, the main body over the ring. Seen
	# from the side the real wedge is an arrowhead: its long upper plates slope
	# down to a sharp nose at the gun's height, and under the nose the chin is
	# cut back toward the ring (the gun depresses past it, and the nose throws
	# its shadow on the hull); behind the cheeks the sides run straight from
	# the ring to the roof, where the side modules lie
	var nose := 0.36
	var b0 := [-0.28, -2.08, 0.28, -2.08, 1.44, -0.68, 1.6, 1.2, -1.6, 1.2, -1.44, -0.68]
	var bn := [-0.3, -2.58, 0.3, -2.58, 1.4, -0.6, 1.519, 1.2, -1.519, 1.2, -1.4, -0.6]
	var b1 := [-0.26, -1.75, 0.26, -1.75, 1.3, -0.42, 1.42, 1.2, -1.42, 1.2, -1.3, -0.42]
	var shell := VmNato._rings([b0, 0.0, bn, nose, b1, 0.8])
	k._add(t, VehicleModels.solid(shell, "nato_mk_tur_nose", false, 0.05), cam, null, Vector3.ZERO)
	# the bustle, raised clear of the hull roof (the chains hang across the gap)
	var c0 := [-1.6, 1.15, 1.6, 1.15, 1.56, 2.55, 1.3, 2.85, -1.3, 2.85, -1.56, 2.55]
	var c1 := [-1.42, 1.15, 1.42, 1.15, 1.4, 2.5, 1.16, 2.76, -1.16, 2.76, -1.4, 2.5]
	k._add(t, VehicleModels.loft("nato_mk_bustle", c0, c1, 0.3, 0.8, 0.05), cam, null, Vector3.ZERO)
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.06, 0.4), 1.2, 1.25, 0.12, "gunmetal_w", null, 20)
	# The turret is welded plate under bolted modular armour: the weld along
	# the roof's chamfered edge, round the wedge and on round the bustle, the
	# roof plate over the wedge welded in ahead of the hatches. Where the
	# bustle's roof meets the turret's, their chamfers meet in a shallow vee
	# across the roof: the joint between the two castings.
	var body := VmNato._seated(shell, 0.05, [5, 0, 1, 2])
	var back := VmNato._seated(VmNato._rings([c0, 0.3, c1, 0.8]), 0.05, [1, 2, 3, 4, 5, 0])
	VmNato._weld(k, t, body + back + [body[0]], cam)
	# the weld along the nose's crease, where the upper plates meet the chin
	VmNato._weld(k, t, [Vector3(-1.4, nose, -0.6), Vector3(-0.3, nose, -2.58), Vector3(0.3, nose, -2.58), Vector3(1.4, nose, -0.6)], cam, 0.014)
	var wedge_top := [-0.18, -1.62, 0.18, -1.62, 1.1, -0.44, 1.12, -0.3, -1.12, -0.3, -1.1, -0.44]
	k._add(t, VehicleModels.loft("nato_mk_wedge_plate", wedge_top, wedge_top, 0.796, 0.82), cam, null, Vector3.ZERO)
	VmNato._weld(k, t, VmCore.loop_y(wedge_top, 0.8), cam, 0.012)
	if not up:
		# the wedge's flanks: the modules' joints across them and the rows
		# of heavy bolts that hold them (reactive armour covers them on the
		# urban package), each upper plate as the solid folds it
		for s: float in [-1.0, 1.0]:
			var q := [Vector3(0.3, nose, -2.58), Vector3(1.4, nose, -0.6), Vector3(0.26, 0.8, -1.75), Vector3(1.3, 0.8, -0.42)]
			if s < 0.0:
				q = [Vector3(-1.4, nose, -0.6), Vector3(-0.3, nose, -2.58), Vector3(-1.3, 0.8, -0.42), Vector3(-0.26, 0.8, -1.75)]
			var out := Vector3(s, 0.7, -0.5)
			# (f runs from the wedge's nose back along the flank)
			var u := func(f: float) -> float: return f if s > 0.0 else 1.0 - f
			VmNato._loft_seam(k, t, q, Vector2(u.call(0.06), 0.46), Vector2(u.call(0.98), 0.46))
			for f: float in [0.37, 0.69]:
				# (up to the foot of the roof's chamfer)
				VmNato._loft_seam(k, t, q, Vector2(u.call(f), 0.03), Vector2(u.call(f), 0.88))
			for row: float in [0.18, 0.56, 0.8]:
				for i in 9:
					var f := 0.1 + i * 0.105
					if absf(f - 0.37) < 0.04 or absf(f - 0.69) < 0.04:
						continue
					var uv := Vector2(u.call(f), row)
					VehicleBody.fastener(k, t, VmNato._on_loft(q[0], q[1], q[2], q[3], uv), VmNato._loft_normal(q[0], q[1], q[2], q[3], uv, out), 0.022)
	# ball-and-chain curtain along the bustle's rear and sides
	for i in 11:
		var x := -1.15 + i * 0.23
		_chain(k, t, Vector3(x, 0.3, 2.78 - absf(x) * 0.12))
	for s: float in [-1.0, 1.0]:
		for i in 3:
			_chain(k, t, Vector3(s * 1.5, 0.3, 1.5 + i * 0.4))
	# the gun: a small mantlet low in the wedge, the barrel's thermal sleeve
	# in sections, the fume extractor, the muzzle reference sensor
	var gy := 0.32
	VehicleMounts.mantlet(k, t, Vector3(0.48, 0.4, 0.5), Vector3(0, gy, -2.4), cam)
	k._cyl(t, 0.16, 0.16, 0.5, Vector3(0, gy, -2.8), Vector3(PI / 2, 0, 0), "paint", VmNato.GUN, 14)
	VehicleFittings.barrel(k, t, Vector3(0, gy, -2.8), Vector3(0, gy, -5.99), 0.105, "paint", VmNato.GUN)
	VehicleFittings.evacuator(k, t, Vector3(0, gy, -3.85), 0.17, 0.75, "paint", VmNato.GUN)
	VehicleWeapons.muzzle_sensor(k, t, Vector3(0, gy + 0.14, -5.88), Vector3(0.07, 0.06, 0.1), Vector3(0, gy, -5.88), 0.105)
	k.gun_tip = k._tip(t, Vector3(0, gy, -6.0))
	VehicleWeapons.coax(k, t, Vector3(0.36, gy + 0.06, -2.55), 0.3, 0.025)
	k.mg_tip = k._tip(t, Vector3(0.36, gy + 0.06, -2.72))
	# the gunner's sight box forward left, the commander's big panoramic sight
	# forward right, the cupola behind it, the loader's hatch, the 60 mm mortar
	VehicleMounts.sight(k, t, Vector3(-0.68, 0.92, -0.55), Vector3(0.36, 0.3, 0.5), [Rect2(Vector2(0, 0.03), Vector2(0.28, 0.18))], cam)
	VehicleMounts.sight(k, t, Vector3(0.62, 1.18, -0.25), Vector3(0.38, 0.32, 0.38), [Rect2(Vector2(0, 0.02), Vector2(0.26, 0.16))], cam, null, Vector3(0.08, 0.1, 0.4))
	VehicleMounts.cupola(k, t, Vector3(0.62, 0.88, 0.62), 0.36, 0.38, 0.16, 5, -0.9, 0.45, cam)
	VehicleFittings.hatch(k, t, Vector3(0.62, 0.99, 0.62), 0.32, cam, null, 1.0, 0.06)
	VehicleFittings.hatch(k, t, Vector3(-0.6, 0.83, 0.75), 0.3, cam, null, 1.0, 0.06)
	k._box(t, Vector3(0.1, 0.06, 0.24), Vector3(-0.35, 0.86, 0.75), "gunmetal_w")
	k._cyl(t, 0.055, 0.055, 0.7, Vector3(-0.85, 1.0, 1.35), Vector3(PI / 2 - 0.5, 0, 0), "gunmetal_w", null, 8)
	k._box(t, Vector3(0.16, 0.16, 0.2), Vector3(-0.85, 0.86, 1.62), "gunmetal_w")
	# the loader's MAG on its pintle ahead of his hatch, as high as his chest
	# when he stands in it, its 100-round box on the left and the belt rising
	# into the feed; on the plain tank the commander has one of his own on a
	# post at his cupola's front (the urban package's remote .50 replaces it)
	var lg := Vector3(-0.6, 1.3, 0.36)
	VehicleMounts.pintle(k, t, Vector3(-0.6, 0.8, 0.36), lg, "gunmetal_w", null, Vector2(0.03, 0.04), Vector2(0.08, 0.13))
	VehicleWeapons.mmg(k, t, lg, lg + Vector3(0, 0.01, -0.8), 1.0, -1.0, true, "gunmetal_w", VmNato.STOW)
	if not up:
		k.roof_gun = lg
		var cg := Vector3(0.34, 1.32, 0.42)
		VehicleMounts.pintle(k, t, Vector3(0.34, 0.96, 0.42), cg, "gunmetal_w", null, Vector2(0.03, 0.04), Vector2(0.08, 0.13))
		VehicleWeapons.mmg(k, t, cg, cg + Vector3(0, 0.01, -0.8), 1.0, -1.0, true, "gunmetal_w", VmNato.STOW)
	VehicleMounts.mast_segment(k, t, Vector3(0.0, 1.05, 2.2), 0.5, 0.02, "gunmetal_w", null)
	k._box(t, Vector3(0.12, 0.05, 0.05), Vector3(0.0, 1.3, 2.2), "gunmetal_w", null, Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		VmNato._antenna(k, t, Vector3(s * 1.05, 0.8, 2.4), 1.5)
		# smoke dischargers on the wedge's flanks, side armour modules with
		# their channels, stowage baskets along the bustle
		VmNato._smoke(k, t, Vector3(s * 1.2, 0.62, -0.95), s, 5, s * -0.6)
		VmNato._xy_module(k, t, s, 0.3, 1.5, Vector2(1.6, 0.04), Vector2(1.42, 0.78), 0.08, cam, Vector2i(4, 2), 0.0)
		if not up and team >= 0:
			# the tactical number on the module, above its channel
			VmNato._stencil(k, t, VmNato._tac(rng_seed, false), 0.22, Vector3(s * 1.551, 0.579, 0.3), Vector3(0, 0, -s), Vector3(s * 0.972, 0.236, 0))
		VmNato._xy(k, t, s, 0.3, 1.52, Vector2(1.52, 0.38), Vector2(1.51, 0.44), 0.06, 0.09, "gunmetal_w", null, false)
		VehicleMounts.basket(k, t, Vector3(s * 1.66, 0.425, 2.05), Vector3(0.3, .32, 1.3), "paint", VmNato.STOW)
		k._bag(t, Vector3(0.24, 0.34, 1.2), Vector3(s * 1.64, 0.62, 2.05), "canvas", VmNato.BAG if s < 0 else VmNato.STOW)
	if up:
		# reactive armour bricks over the wedge's faces and the turret sides
		for s: float in [-1.0, 1.0]:
			VmNato._era(k, t, Vector3(s * 0.3, nose, -2.58), Vector3(s * 1.4, nose, -0.6), Vector3(s * 0.26, 0.8, -1.75), Vector3(s * 1.3, 0.8, -0.42), 4, 2, Vector3(s, 0.7, -0.5), cam, 0.12, 0.0, 0.78)
			for i in 3:
				for j in 2:
					VehicleMounts.era_brick(k, t, Vector3(s * 1.72, 0.25 + j * 0.34, -0.25 + i * 0.5), Vector3(0.46, 0.3, 0.12), Vector3(0, s * PI / 2, 0), cam)
		var gt := t
		VmNato._rcws(k, t, Vector3(-0.15, 0.8, 1.55), "hmg", cam, 0.9)
		k.turret = gt
		# the active protection system (the Trophy pattern): a flat radar panel
		# looking out from each corner of the roof, and on each side a launcher
		# on its trainable arm under an armoured cover, its tray of charges
		# pointed out over the side modules
		for s: float in [-1.0, 1.0]:
			for fz: float in [-0.25, 1.05]:
				var out := Vector3(s * 0.9, 0.12, -0.45 if fz < 0.0 else 0.45).normalized()
				VehicleMounts.radar_array(k, t, Vector3(0.3, 0.2, 0.03), Vector3(s * 1.18, 0.93, fz) + out * 0.015, "gunmetal_w", null, VmCsat._face_rot(out, Vector3.UP, true))
				k._box(t, Vector3(0.1, 0.14, 0.1), Vector3(s * 1.1, 0.87, fz), cam, null, Vector3.ZERO, false)
			k._add(t, VehicleMounts._bevel(Vector3(0.34, 0.2, 0.52), 0.02), cam, null, Vector3(s * 1.12, 0.9, 0.42))
			VehicleWeapons.launch_tube(k, t, Vector3(s * 1.32, 0.94, 0.42), 0.07, 0.3, "paint", VmNato.STOW, null, Vector3(s, 0.25, 0).normalized())


## A hanging chain with a ball on its end (the Merkava's curtain).
static func _chain(k: VehicleModels, p: Node3D, top: Vector3) -> void:
	k._cyl(p, 0.012, 0.012, 0.2, top + Vector3(0, -0.1, 0), Vector3.ZERO, "gunmetal_w", null, 4, false)
	k._add(p, Res.sphere(0.045, 6), "gunmetal_w", null, top + Vector3(0, -0.22, 0), Vector3.ZERO, Vector3.ONE, false)


## M2A1 Slammer: the Merkava IV. up: the urban package (ERA, remote .50).
static func slammer(k: VehicleModels, team: int, up: bool, rng_seed := 0) -> void:
	var cam := VmNato._cam(team)
	_mk_hull(k, team, cam, up)
	_mk_turret(k, team, cam, up, rng_seed)
	# (no air-recognition panel: on the bustle's roof it was the loudest
	# patch on the tank from the battle camera, and the hull has no deck it
	# lies flat on: the bustle and its chains sweep the roof aft, the
	# glacis carries the intakes and the driver's hatch)
	# the crew's kit on the bustle's roof, either side of the wind sensor's
	# mast and ahead of the antennas
	VmCore.roof_kit(k, k.turret, Vector3(-0.55, 0.8, 2.4), PI / 2, Vector2(0.4, 0.7), 0, VmNato.BAG)
	VmCore.roof_kit(k, k.turret, Vector3(0.55, 0.8, 2.4), PI / 2, Vector2(0.4, 0.7), 1, VmNato.BAG)


## M4 Scorcher: the Merkava IV hull under a tall boxy M109A7-style turret set
## aft, the long 155 mm on k.elev (pivot at the trunnion, raises to fire), a
## travel lock on the glacis, the commander's remote .50 on the roof.
static func scorcher(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var cam := VmNato._cam(team)
	var m := k.root
	_mk_hull(k, team, cam, false)
	# the barrel's travel lock folded down on the glacis: one box arm from its
	# hinge low on the plate up to the cradle
	var lock := Basis.from_euler(Vector3(-0.24, 0, 0))
	var lc := Vector3(0, 1.48, -2.6)
	VehicleMounts.travel_lock(k, m, lc - lock.z * 0.4, lc + lock.z * 0.38, lock.y, "gunmetal_w", null, Vector2.ZERO, Vector2(0.12, 0.1), Vector3(0.3, 0.1, 0.14))
	var t := k._pivot(m, Vector3(0, 1.9, 1.0))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.06, 0), 1.2, 1.25, 0.12, "gunmetal_w", null, 20)
	# the tall box: sloped front faces, vertical sides, the bustle
	var b0 := [-1.0, -1.85, 1.0, -1.85, 1.58, -1.3, 1.58, 2.55, -1.58, 2.55, -1.58, -1.3]
	var b1 := [-0.9, -1.55, 0.9, -1.55, 1.5, -1.05, 1.5, 2.45, -1.5, 2.45, -1.5, -1.05]
	var box := VmNato._rings([b0, 0.08, b0, 0.7, b1, 1.28])
	k._add(t, VehicleModels.solid(box, "nato_scorch_tur", false, 0.05), cam, null, Vector3.ZERO)
	# the welds along the roof's chamfered edge and along the crease where the
	# walls start leaning in, and the gun's number painted big on the walls
	VmNato._weld(k, t, VmNato._seated(box, 0.05), cam)
	VmNato._weld(k, t, VmCore.loop_y(b0, 0.7), cam)
	if team >= 0:
		for s: float in [-1.0, 1.0]:
			VmNato._stencil(k, t, VmNato._tac(rng_seed, false), 0.26, Vector3(s * 1.541, 0.98, 2.0), Vector3(0, 0, -s), Vector3(s * 0.991, 0.137, 0))
	# side doors, roof hatches, the commander's cupola with a remote .50
	for s: float in [-1.0, 1.0]:
		# each door's face turned out of its own side, the grab bar near its front
		VehicleDoors.leaf(k, t, Vector3(0.04, 0.8, 0.7), Vector3(s * 1.6, 0.62, 0.9), cam, null, Vector3.ZERO, 0, s)
		VehicleDoors.pull(k, t, Vector3(s * 1.62, 0.62, 0.65), Vector3(s, 0, 0), Vector3.BACK, 0.14)
		VmNato._smoke(k, t, Vector3(s * 1.45, 0.88, -1.3), s, 4, s * -0.4)
		k._box(t, Vector3(0.3, 0.05, 1.2), Vector3(s * 1.74, 0.335, -0.15), cam)
		k._bag(t, Vector3(0.24, 0.32, 1.1), Vector3(s * 1.72, 0.52, -0.15), "canvas", VmNato.BAG)
		VmNato._antenna(k, t, Vector3(s * 1.2, 1.28, 2.2), 1.4)
	VehicleFittings.panel_hatch(k, t, Vector3(-0.6, 1.31, 0.9), Vector3(0.7, 0.06, 0.6), cam)
	# the non-skid roof behind the hatches, where the crew work on top
	VmNato._walkway(k, t, Vector3(0, 1.28, 1.8), Vector2(1.7, 0.7))
	# the crew's kit on the roof's front corners, ahead of the hatch and the
	# remote gun's base (a self-propelled gun's crew stows on its roof what
	# the turret has no room for: bare, the big lid read as an empty box),
	# each in a low rail rack welded to the roof, as a Paladin's crew carries
	# it, so nothing lies loose to slide off when the turret swings (a roll and
	# a can left lying bare on the roof read as dropped there)
	VmCore.roof_kit(k, t, Vector3(-0.7, 1.28, -0.5), 0.0, Vector2(0.55, 0.6), 0, VmNato.BAG)
	VmCore.roof_kit(k, t, Vector3(0.65, 1.28, -0.55), 0.0, Vector2(0.5, 0.55), 1, VmNato.BAG)
	if not k.wreck:
		VehicleMounts.basket(k, t, Vector3(-0.7, 1.285, -0.5), Vector3(0.62, 0.13, 0.66), "paint", VmNato.STOW)
		VehicleMounts.basket(k, t, Vector3(0.65, 1.285, -0.55), Vector3(0.58, 0.13, 0.62), "paint", VmNato.STOW)
	VmNato._bustle_basket(k, t, Vector3(0, 0.5, 2.8), Vector3(2.8, 0.42, 0.48), 2.55, cam)
	for i in 3:
		k._bag(t, Vector3(0.7, 0.36, 0.4), Vector3(-0.9 + i * 0.9, 0.7, 2.8), "canvas", VmNato.BAG if i != 1 else VmNato.STOW)
	VmNato._team_mark(k, t, team, Vector3(1.59, 0.42, 1.75), Vector3(0.02, 0.24, 0.6))
	VmNato._team_mark(k, t, team, Vector3(-1.59, 0.42, 1.75), Vector3(0.02, 0.24, 0.6))
	# the gun: trunnions at the turret front, the cradle, recoil cylinders, the
	# long tube with its fume extractor and the double-baffle muzzle brake
	var e := k._pivot(t, Vector3(0, 0.72, -1.4))
	k.elev = e
	# (the M109's big canvas cover gathered round the cradle's front)
	VehicleMounts.mantlet(k, e, Vector3(0.8, 0.62, 0.5), Vector3(0, 0, -0.22), cam, null, Vector3.ZERO, Vector2(0.22, 0.32))
	k._cyl(e, 0.22, 0.22, 0.8, Vector3(0, 0, -0.8), Vector3(PI / 2, 0, 0), "paint", VmNato.GUN, 14)
	for s: float in [-1.0, 1.0]:
		VehicleFrames.ram(k, e, Vector3(s * 0.22, -0.12, -1.25), Vector3(s * 0.22, -0.12, -0.25), 0.07, "gunmetal_w", null, 0.35, Vector3.RIGHT, false, false)
	# the tube ends inside the brake's sleeve, so its windows stay open
	VehicleFittings.barrel(k, e, Vector3(0, 0, -1.0), Vector3(0, 0, -6.42), 0.11, "paint", VmNato.GUN)
	VehicleFittings.evacuator(k, e, Vector3(0, 0, -3.9), 0.19, 0.9, "paint", VmNato.GUN)
	VehicleWeapons.muzzle_brake(k, e, Vector3(0, 0, -6.33), Vector3(0, 0, -6.78), Vector2(0.36, 0.36), "double", "gunmetal_w", null, 0.11)
	k.gun_tip = k._tip(e, Vector3(0, 0, -6.8))
	var gt := t
	VmNato._rcws(k, t, Vector3(0.62, 1.28, 0.6), "hmg", cam, 0.85)
	k.turret = gt


## M5 Sandstorm: the Merkava IV hull with an M270-style launcher at the back:
## a traversing mount (k.turret) and the armoured box of two six-round pods
## on k.elev, pivoting at its rear so the front rises to fire.
static func sandstorm(k: VehicleModels, team: int) -> void:
	var cam := VmNato._cam(team)
	var m := k.root
	_mk_hull(k, team, cam, false)
	# the crew's cupola and periscopes forward, where a turret would be
	VehicleMounts.cupola(k, m, Vector3(0.7, 1.97, -0.5), 0.4, 0.42, 0.14, 0, 0.0, 0.0, cam)
	VehicleFittings.hatch(k, m, Vector3(0.7, 2.06, -0.5), 0.34, cam, null, 1.0, 0.06)
	VehicleFittings.hatch(k, m, Vector3(-0.55, 1.93, -0.3), 0.3, cam, null, 1.0, 0.06)
	VehicleMounts.sight(k, m, Vector3(0.2, 2.05, -0.6), Vector3(0.36, 0.3, 0.36), [Rect2(Vector2(0, 0.03), Vector2(0.24, 0.14))], cam)
	for s: float in [-1.0, 1.0]:
		VmNato._antenna(k, m, Vector3(s * 1.35, 1.9, -0.75), 1.5)
	# the launcher's travel rest on the roof, where the box's front end sits:
	# two posts up from the deck and the padded bar across them
	VehicleMounts.travel_lock(k, m, Vector3(0, 1.9, -0.1), Vector3(0, 2.2, -0.1), Vector3.UP, "gunmetal_w", null, Vector2(0.7, 0.7), Vector2(0.12, 0.14), Vector3(1.6, 0.08, 0.2))
	# the turntable and the launcher's base with its elevation rams
	var t := k._pivot(m, Vector3(0, 1.9, 2.2))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.07, 0), 1.15, 1.2, 0.14, "gunmetal_w", null, 20)
	k._box(t, Vector3(2.0, 0.2, 1.6), Vector3(0, 0.22, 0.6), cam)
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.16, 0.3, 0.5), Vector3(s * 1.0, 0.38, 1.25), cam)
		VehicleFrames.ram(k, t, Vector3(s * 0.7, 0.3425, 0.6495), Vector3(s * 0.7, 0.2975, -0.2495), 0.06, "steel")
	# the launcher box: hinged at its rear end, the pods' tubes facing forward
	var e := k._pivot(t, Vector3(0, 0.34, 1.3))
	k.elev = e
	var length := 3.8
	var height := 0.86
	# (an armoured box of welded plate: its edges ground off like the hull's)
	k._add(e, VehicleMounts._bevel(Vector3(2.2, height, length), 0.03), cam, null, Vector3(0, height * 0.5, -length * 0.5))
	k._box(e, Vector3(2.0, 0.3, 0.36), Vector3(0, 0.35, 0.18), "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		# each pod's face standing proud of the box on its end plate: six tube
		# mouths in two rows behind the frangible covers
		VehicleWeapons.missile_face(k, e, Vector3(s * 0.54, height * 0.5, -length - 0.03), Vector2(1.0, height - 0.1), 2, 3, 0.12, "gunmetal_w", null, Vector3.ZERO, true, Vector2(0.31, 0.38), 0.04)
		# ribs down the sides, the boom-hoists along the top edges
		for i in 4:
			k._box(e, Vector3(0.04, height - 0.06, 0.08), Vector3(s * 1.11, height * 0.5, -0.45 - i * 0.98), "gunmetal_w", null, Vector3.ZERO, false)
		VehicleMounts.boom_box(k, e, Vector3(0.12, 0.12, length - 0.3), Vector3(s * 0.95, height + 0.06, -length * 0.5), cam)
		k._cyl(e, 0.07, 0.07, 0.14, Vector3(s * 0.95, height + 0.1, -length + 0.1), Vector3(0, 0, PI / 2), "gunmetal_w", null, 10)
		k._box(e, Vector3(0.04, 0.2, 0.04), Vector3(s * 0.95, height - 0.04, -length + 0.06), "gunmetal_w", null, Vector3.ZERO, false)
	k._box(e, Vector3(0.04, 0.03, length - 0.2), Vector3(0, height + 0.01, -length * 0.5), "gunmetal_w", null, Vector3.ZERO, false)
	# each pod's lid over its tubes: a raised cover plate with the lifting
	# straps' stiffeners across it, the biggest face the RTS camera sees
	for s: float in [-1.0, 1.0]:
		VehicleMounts.applique(k, e, Vector3(s * 0.5, height + 0.02, -length * 0.5), Vector3(0.78, length - 0.5, 0.04), Vector3(-PI / 2, 0, 0), cam, null, Vector2i(2, 6))
		for i in 3:
			k._box(e, Vector3(0.74, 0.035, 0.06), Vector3(s * 0.5, height + 0.055, -0.75 - i * 1.15), cam, null, Vector3.ZERO, false)
	k.gun_tip = k._tip(e, Vector3(0, height * 0.5, -length - 0.1))
	VmNato._team_mark(k, e, team, Vector3(1.105, 0.5, -2.0), Vector3(0.02, 0.26, 0.9))
	VmNato._team_mark(k, e, team, Vector3(-1.105, 0.5, -2.0), Vector3(0.02, 0.26, 0.9))
