class_name VmHilux
extends RefCounted
## The Toyota Hilux double cab technicals, the "technical" and "aa_tech"
## keys (VmCore's core roster).
## Conventions and shared parts as in VmCore, which picks the builder by key.


## What the technicals were before the war: sun-faded white (most of them),
## beige, a tired light blue, maroon, dark green, silver.
const HILUX := [Color(0.72, 0.71, 0.66), Color(0.6, 0.54, 0.42), Color(0.45, 0.5, 0.53), Color(0.34, 0.15, 0.12),
	Color(0.27, 0.31, 0.25), Color(0.55, 0.56, 0.55)]
const TRIM := Color(0.12, 0.12, 0.12)  # black plastic
const PRIMER := Color(0.46, 0.46, 0.43)  # a replacement panel in grey primer
const MUD := Color(0.27, 0.22, 0.16)


## Toyota Hilux double cab (full scale): the long bonnet over the front
## axle with its grille and square headlights, the raked windscreen, the
## four-door cab, the short bed behind it with the roll bar; a pipe bull bar
## welded on the front. Rough: faded paint, a door in grey primer, rust round
## the arches, mud up the sills, a brushed-on sand camouflage on some, a
## dented tailgate hanging open. aa: a ZU-23-2 on a raised turntable in the
## bed; otherwise a DShK on a pintle with a welded gun shield.
static func build(k: VehicleModels, team: int, rng_seed: int, aa: bool) -> void:
	var m := k.root
	# A burning pickup keeps its original finish away from the bonnet.
	k.engine_deck = Vector3(0, 1.12, -1.55)
	var h := absi(hash(rng_seed * 7919 + (31 if aa else 17)))
	var col: Color = HILUX[h % HILUX.size()]
	col = col.lerp(Color(0.55, 0.5, 0.42), 0.08 * float((h >> 3) % 3))
	var hw := 0.87
	var zf := -1.65
	var zr := 1.4
	var wr := 0.385
	var ar := 0.47
	# ladder frame, the front diff and the rear axle, the exhaust, fuel tank
	VehicleRunningGear.frame(k, m, Vector3(0, 0.44, 0), 0.36, 4.6, Vector2(0.12, 0.18), [zf, 0.0, zr])
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.66, z), Vector3(1.22, 0.46, 0.92))
	VehicleRunningGear.axle(k, m, Vector3(0, wr, zr), 1.35, 0.055, 0.36, 0.8)
	VmCore._bx(k, m, Vector3(0.62, 0.12, 0.45), Vector3(0, 0.3, zf), "gunmetal_w")
	# (the exhaust hangs from the right frame rail, 5 cm over its centre line)
	VehicleFittings.exhaust_run(k, m, [Vector3(0.36, 0.3, 0.05), Vector3(0.36, 0.3, 2.35)], 0.032, Vector3.ZERO, Vector3.ZERO, Vector2.ZERO, 0.05)
	VehicleRunningGear.fuel_tank(k, m, Vector3(-0.45, 0.42, 0.55), Vector3(0.5, 0.26, 0.7), -1.0, "gunmetal_w", null, false)
	# the body: bonnet, front wings and the cab's lower half in one panel, the
	# bed's sides in another, their arches cut round the wheels. A technical
	# is a pickup years past its last polish, baked in the sun: its paint is
	# chalky and matte, worn through at the edges (in a showroom clear coat
	# the cab roof glinted like a toy's from the battle camera). A wreck
	# keeps the finish it was built in.
	var fin := "car_paint" if k.wreck else "paint"
	# (pressed panels: the bends of the bonnet and the nose shaded round, the
	# bonnet crowned, as the civilian pickups' are; cut as flat blocks they
	# read as a painted box beside them. A wreck keeps the cut look.)
	var roll := 0.0 if k.wreck else VmCiv.ROLL_BOXY
	VmCiv._xbody(k, m, "core_hlx_body", [-2.42, 0.5, 0.96, 0.5, 0.96, 1.13, -0.85, 1.12, -2.3, 1.02, -2.45, 0.86],
		-hw, hw, 0.04, [[zf, wr, ar]], fin, col, 8, [0.22, 0.08, 0.0, 0.0], roll)
	VmCiv._xbody(k, m, "core_hlx_bed", [1.0, 0.52, 2.44, 0.52, 2.44, 0.86, 1.0, 0.86], -hw, hw, 0.03, [[zr, wr, ar]], fin, col, 8, [], roll)
	VmCore._bx(k, m, Vector3(1.6, 0.6, 0.06), Vector3(0, 0.84, 0.98), "plain_dark")
	# the bed: its walls, the top rails rolled over their edges, the wheel
	# tubs, a ribbed floor in the body's paint, scuffed matt by years of
	# loads (bare bright steel here glared like a mirror from above)
	for s: float in [-1.0, 1.0]:
		VmCore._bx(k, m, Vector3(0.07, 0.3, 1.44), Vector3(s * (hw - 0.035), 1.01, 1.72), fin, col)
		VmCiv._rolled(k, m, "core_hlx_rail", Vector3(s * (hw - 0.05), 1.165, 1.72), Vector3(0.1, 0.035, 1.44), fin, col.darkened(0.1))
		VehicleWheelArches.tub(k, m, Vector3(s * 0.66, 0.96, zr), Vector3(0.2, 0.2, 0.9), s, fin, col.darkened(0.2))
	VmCore._bx(k, m, Vector3(hw * 2.0, 0.34, 0.07), Vector3(0, 1.0, 1.0), fin, col)
	# (in the body's worn paint, so the ribs' tops scuff through to bare steel)
	var bed := "plain_dark" if k.wreck else fin
	VmCore._bx(k, m, Vector3(1.6, 0.02, 1.42), Vector3(0, 0.87, 1.72), bed, col.darkened(0.35))
	for i in 6:
		VmCore._bx(k, m, Vector3(0.05, 0.02, 1.4), Vector3(-0.62 + i * 0.25, 0.885, 1.72), bed, col.darkened(0.45), Vector3.ZERO, false)
	# the tailgate hanging open on its chains, dented
	VehicleDoors.leaf(k, m, Vector3(hw * 2.0 - 0.04, 0.06, 0.34), Vector3(0, 0.82, 2.62), fin, col, Vector3(0.12, 0, 0.03), 1)
	for s: float in [-1.0, 1.0]:
		VmCore._tube(k, m, Vector3(s * 0.8, 1.1, 2.42), Vector3(s * 0.8, 0.86, 2.76), 0.008, "gunmetal_w", null, 4, false)
	# the glasshouse: the windscreen raked well back, the four-door cab, its
	# back window; the panes laid on its faces
	var lo := [-0.86, -0.85, 0.86, -0.85, 0.86, 0.93, -0.86, 0.93]
	var hi := [-0.71, -0.22, 0.71, -0.22, 0.73, 0.86, -0.73, 0.86]
	# (the roof crowned twice as hard as a car's: a pickup's cab roof is
	# pressed to a tighter curve across its narrow width, so the sun glints
	# off it in a small spot rather than a hard white blob across its front)
	VmCiv._yloft(k, m, "core_hlx_gh", [lo, hi], [1.12, 1.79], 0.05, fin, col, Vector3.ZERO, 0.6)
	var r0 := VehicleModels.ring_y(VehicleModels._v2(lo), 1.12)
	var r1 := VehicleModels.ring_y(VehicleModels._v2(hi), 1.79)
	var inside := Vector3(0, 1.45, 0.1)
	if not k.burnt:
		VmCiv._pane(k, m, "core_hlx_ws", VmCiv._face(r0, r1, 0), inside, 0.03, 0.97, 0.05, 0.94, 0.0, 0.012, "glass")
		VmCiv._pane(k, m, "core_hlx_bw", VmCiv._face(r0, r1, 2), inside, 0.14, 0.86, 0.2, 0.85, 0.0, 0.012, "glass")
		for f: int in [1, 3]:
			var a := 0.0 if f == 1 else 0.48
			VmCiv._pane(k, m, "core_hlx_sw%d" % f, VmCiv._face(r0, r1, f), inside, a + 0.03, a + 0.49, 0.07, 0.9, 0.0, 0.012, "glass")
			VmCiv._pane(k, m, "core_hlx_sv%d" % f, VmCiv._face(r0, r1, f), inside, 0.52 - a, 0.97 - a, 0.07, 0.9, 0.0, 0.012, "glass")
	# the doors: shut lines, handles; one rear door a replacement in primer
	var primer := (h >> 5) % 2 == 0
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.83, 0.08, 0.93]:
			VehicleBody.seam(k, m, [Vector3(s * (hw + 0.003), 1.17, z), Vector3(s * (hw + 0.003), 0.51, z)])
		for z: float in [-0.12, 0.74]:
			VehicleDoors.pull(k, m, Vector3(s * (hw + 0.002), 1.04, z), Vector3(s, 0, 0), Vector3.BACK, 0.13, 0.006, "plain_dark", TRIM)
		VmCore._bx(k, m, Vector3(0.012, 0.022, 3.3), Vector3(s * (hw + 0.002), 1.0, -0.75), fin, col.darkened(0.25), Vector3.ZERO, false)
		# (the mud up the sills is the surface's own, splashed up from the
		# wheels: a brown slab along each sill here read as a plank nailed on)
		# wing mirrors at the windscreen's foot
		VehicleFittings.mirror(k, m, Vector3(s * 1.02, 1.22, -0.74), Vector2(0.20, 0.14), -s * 0.3, [Vector3(s * 0.84, 1.16, -0.78)])
		# arches flared in black, rust round the rear ones, the side step
		VmCiv._flare(k, m, "core_hlx_ff%d" % int(s), zf, wr, ar - 0.01, ar + 0.06, s * hw - 0.03, s * hw + 0.035, 0.25, PI - 0.25, "plain_dark", TRIM, 7)
		VmCiv._flare(k, m, "core_hlx_fr%d" % int(s), zr, wr, ar - 0.01, ar + 0.06, s * hw - 0.03, s * hw + 0.035, 0.25, PI - 0.25, "plain_dark", TRIM, 7)
		# rust bubbling through the paint behind the rear arch: a film on the
		# panel clear of the arch's flare, not a board standing off it and
		# over the wheel opening
		# (a wreck keeps the old film; on a running truck the rust is a
		# bubbled patch, dark and flaking at its heart where the water sits
		# and fading upward into a stained halo through the paint: a hard
		# rotated strip of one brown read as a sticker)
		if k.wreck:
			VmCore._bx(k, m, Vector3(0.004, 0.1, 0.36), Vector3(s * (hw + 0.002), 0.74, zr + 0.57), "paint", VmCore.RUST, Vector3(0.5, 0, 0), false)
		else:
			# Rust starts where mud and water sit, in the lip round the back
			# of the arch, and creeps up and back from it: a ragged crescent of
			# blisters round the arch's rear quarter, flaking dark in the lip
			# and fading through stained paint to a faint halo above (one
			# tilted blob read as a rhombus glued on). Each blister's own
			# outline and size, darkest low down, all on the bed's flank
			# between its foot (0.52 m) and its rail: (angle round the arch
			# from the back, out from its edge, length, height, how far gone).
			# (each film a little prouder than the one under it, so where two
			# overlap neither flickers through the other)
			var rust: Array = [[0.8, 0.21, 0.34, 0.2, 0.22], [0.5, 0.07, 0.24, 0.14, 0.8], [0.8, 0.07, 0.22, 0.13, 0.62], [1.1, 0.07, 0.18, 0.1, 0.45]]
			for i in rust.size():
				var b: Array = rust[i]
				var a: float = b[0]
				var at := Vector2(zr, wr) + Vector2(cos(a), sin(a)) * (ar + float(b[1]))
				var size := Vector2(float(b[2]), float(b[3]))
				var gone: float = b[4]
				_daub(k, m, s * (hw + 0.0015 + 0.0008 * i), at.x, at.y, size, -a, int(a * 10.0) % 3, col.lerp(VmCore.RUST, gone * 0.75), "paint")
				if gone > 0.3:
					# (the flaking heart of each blister, nearer the lip)
					var heart := at - Vector2(cos(a), sin(a)) * 0.02
					_daub(k, m, s * (hw + 0.0048), heart.x, heart.y, size * 0.55, -a + 0.5, int(a * 10.0 + 1.0) % 3, col.lerp(VmCore.RUST, gone).lerp(VmCore.RUST_D, gone * 0.7), "paint")
			# (and a run of it along the quarter panel's foot to the bed's end)
			_daub(k, m, s * (hw + 0.0045), zr + ar + 0.28, 0.6, Vector2(0.3, 0.07), 0.0, 2, col.lerp(VmCore.RUST_D, 0.6), "paint")
		# the side step: a black moulded running board, its ribs along it (in
		# bright steel with eight ribs across it, it read as piano keys
		# along the sill from the battle camera)
		VehicleFrames.step(k, m, Vector3(s * 0.84, 0.45, -0.38), Vector2(0.12, 1.66), Vector3.ZERO, "steel" if k.wreck else "plain_dark", Color(0.4, 0.4, 0.4) if k.wreck else TRIM)
		# (on its two brackets up to the sill: on its own it hung in the air)
		for z: float in [-0.95, 0.2]:
			VmCore._bx(k, m, Vector3(0.04, 0.08, 0.06), Vector3(s * 0.8, 0.49, z), "gunmetal_w", null, Vector3.ZERO, false)
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.76, wr, z), wr, 0.27, "steel", Color(0.58, 0.58, 0.55))
		# tail lights up the bed's corners, set in its back face
		VehicleFittings.signal_lens(k, m, Vector3(s * (hw - 0.05), 1.0, 2.44), Vector2(0.1, 0.3), Color(0.5, 0.06, 0.05))
		VehicleFittings.signal_lens(k, m, Vector3(s * (hw - 0.05), 0.8, 2.44), Vector2(0.1, 0.08), Color(0.75, 0.45, 0.12))
	if primer and not k.burnt:
		if k.wreck:
			VmCore._bx(k, m, Vector3(0.014, 0.6, 0.8), Vector3(hw + 0.006, 0.82, 0.5), fin, PRIMER, Vector3(0, 0, -0.01), false)
		else:
			# The replacement rear door is the whole pressing in primer, so
			# it ends at the door's own shut lines, its corners rounded as the
			# door's are, laid on the panel (a box 1.4 cm proud stood off the
			# flank as a grey board). Primer is a dead-flat, even grey with no
			# clear coat to wear through, so it takes the plain moulded finish,
			# not the service paint's chipped and speckled one (which read as
			# a texture swatch glued on).
			var door := PackedVector2Array()
			var corners: Array[Vector2] = [Vector2(0.14, 0.58), Vector2(0.87, 0.58), Vector2(0.87, 1.06), Vector2(0.14, 1.06)]
			for i in 4:
				for j in 3:
					var a := PI + i * PI * 0.5 + j * PI * 0.25
					door.append(corners[i] + Vector2(cos(a), sin(a)) * 0.04)
			VehicleMarkings.polygons(k, m, [door], func(q: Vector2) -> Vector3: return Vector3(hw + 0.002, q.y, q.x), Vector3.RIGHT, PRIMER, "plain_dark", false)
	# brushed-on sand camouflage on some: blotches down the flanks
	if (h >> 7) % 3 == 0 and not k.burnt:
		var bc := Color(0.55, 0.47, 0.33) if col.v < 0.6 else Color(0.42, 0.36, 0.26)
		for e: Variant in [[1, -0.4, 0.8, 0.5], [1, 0.5, 0.92, 0.42], [-1, -0.1, 0.75, 0.6], [-1, 1.7, 0.98, 0.5], [1, 1.9, 0.98, 0.36]]:
			if k.wreck:
				var sx := float(e[0]) * (hw + 0.007)
				for j in 2:
					VmCore._bx(k, m, Vector3(0.012, 0.2 - j * 0.07, float(e[3]) * (1.0 - j * 0.35)), Vector3(sx + float(e[0]) * j * 0.002, float(e[2]) + j * 0.08, float(e[1]) + (j * 0.14 if j == 1 else 0.0)), fin, bc, Vector3(0.22 - j * 0.6, 0, 0), false)
				continue
			# Each blotch is brushed on by hand: a ragged daub of sand with a
			# thinner, dry-brushed margin round it where the brush ran out and
			# the paint under it shows through, painted on the panel (boxes
			# with straight edges in one flat tan read as cut cardboard).
			var x := float(e[0]) * (hw + 0.002)
			var v := absi(int(float(e[1]) * 10.0)) % 3
			var at := Vector2(float(e[1]), float(e[2]))
			var size := Vector2(float(e[3]), 0.2)
			_daub(k, m, x, at.x, at.y, size * 1.18, 0.12, v, col.lerp(bc, 0.55), fin)
			_daub(k, m, x + float(e[0]) * 0.001, at.x + 0.02, at.y + 0.005, size, 0.16, v + 1, bc, fin)
	# the face: grille, square headlights, indicators, a dented bumper and the
	# pipe bull bar welded across it, the number plate long gone
	var nz := -2.45
	VehicleFittings.grille(k, m, Vector3(0, 0.88, nz - 0.03), Vector2(0.94, 0.3), Vector3(0, PI, 0), "steel", Color(0.55, 0.55, 0.53), 4)
	VmCore._bx(k, m, Vector3(0.24, 0.07, 0.03), Vector3(0, 0.88, nz - 0.045), "steel", Color(0.6, 0.6, 0.58), Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.66, 0.9, nz + 0.01), Vector3(0.3, 0.17, 0.05), -1.0, [Rect2(Vector2(-s * 0.06, 0), Vector2(0.18, 0.12))], Rect2(Vector2(s * 0.1, 0), Vector2(0.07, 0.12)))
	VehicleMounts.bumper(k, m, Vector3(1.8, 0.2, 0.16), Vector3(0, 0.6, nz - 0.04), "steel", Color(0.45, 0.45, 0.44), Vector3(0, 0, 0.02))
	VehicleFrames.bull_bar(k, m, [[Vector3(-0.7, 0.62, nz - 0.2), Vector3(-0.7, 1.08, nz - 0.18), Vector3(0.7, 1.08, nz - 0.18), Vector3(0.7, 0.62, nz - 0.2)],
		[Vector3(-0.7, 0.86, nz - 0.19), Vector3(0.7, 0.86, nz - 0.19), 0.03],
		[Vector3(-0.7, 0.62, nz - 0.2), Vector3(-0.7, 0.55, nz + 0.05), 0.03], [Vector3(0.7, 0.62, nz - 0.2), Vector3(0.7, 0.55, nz + 0.05), 0.03]], 0.035, "gunmetal_w", null, 2)
	# the rear: a step bumper, the tow ball on it. (The ball's mount runs
	# along the bumper's top from its plate, hidden in the bed's back panel;
	# the box is 1/6 m tall for a ball 4 cm in radius, its crown 0.76 m up.)
	VehicleMounts.bumper(k, m, Vector3(1.7, 0.14, 0.14), Vector3(0, 0.55, 2.52), "steel", Color(0.42, 0.42, 0.41))
	var ball := Vector3(0.14, 1.0 / 6.0, 0.3)
	VehicleMounts.hitch(k, m, Vector3(0, 0.76 - ball.y * 0.5, 2.476), ball, Vector3.ZERO, "ball")
	# wipers, a whip antenna on the wing
	for x: float in [-0.32, 0.22]:
		VehicleFittings.parked_wiper(k, m, Vector3(x, 1.15, -0.81), 0.48, Vector3(-0.8, 0, 0.1))
	VehicleFittings.antenna(k, m, Vector3(0.82, 1.1, -0.95), 1.38)
	# the roll bar behind the cab: the hoop and its stays back to the bed rails
	VehicleFrames.roll_bar(k, m, [[Vector3(-0.8, 1.17, 1.12), Vector3(-0.74, 1.86, 1.08), Vector3(0.74, 1.86, 1.08), Vector3(0.8, 1.17, 1.12)],
		[Vector3(-0.76, 1.8, 1.1), Vector3(-0.8, 1.17, 1.62), 0.03], [Vector3(0.76, 1.8, 1.1), Vector3(0.8, 1.17, 1.62), 0.03]], 0.036)
	k._team_mark(m, team, Vector3(hw + 0.008, 0.85, -0.4), Vector3(0.02, 0.18, 0.42))
	k._team_mark(m, team, Vector3(-hw - 0.008, 0.85, -0.4), Vector3(0.02, 0.18, 0.42))
	if aa:
		_zu23(k, team)
	else:
		_hilux_dshk(k)


## A daub of paint (or rust) laid on a flank at `x`, facing out along its
## sign: a ragged ten-sided blob `size` long (z) and tall (y), centred at
## (z, y) and turned by `tilt`. `v` picks one of three outlines, so blotches
## down one truck aren't one stamp.
static func _daub(k: VehicleModels, m: Node3D, x: float, z: float, y: float, size: Vector2, tilt: float, v: int, col: Color, mat: String) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0
		var r := 1.0 + 0.17 * sin(i * 2.3 + v * 1.9) + 0.09 * sin(i * 4.7 + v * 0.8)
		pts.append(Vector2(cos(a) * size.x * 0.5, sin(a) * size.y * 0.5).rotated(tilt) * r + Vector2(z, y))
	VehicleMarkings.polygons(k, m, [pts], func(q: Vector2) -> Vector3: return Vector3(x, q.y, q.x), Vector3(signf(x), 0, 0), col, mat, false)


## The DShK on a tall pedestal welded to the bed floor, its bore 40 cm clear
## of the cab roof so it fires forward over the cab, behind a small welded
## shield; the gunner stands on the bed floor behind it, the grips at his
## chest. The spare stands against the cab's back, ammunition and a jerrycan
## in the front corner, so the floor behind the gun is his.
static func _hilux_dshk(k: VehicleModels) -> void:
	var m := k.root
	var px := Vector3(0, 0.89, 1.5)
	var pivot := px + Vector3(0, 1.02, 0)
	# kit in the bed's front: the spare upright against the cab with a strap
	# over it to the wall, two ammo boxes and a jerrycan in the right corner
	VehicleWheels.spare(k, m, Vector3(-0.42, 1.25, 1.17), 0.36, 0.25, Vector3(PI / 2, 0, 0), "steel", Color(0.5, 0.5, 0.48), "road")
	var lash := VehicleCargo.kit(k, m, Vector3(-0.42, 1.25, 1.17), 44)
	if lash == null or k.wreck or lash.randf() < 0.3:
		VmCore._bx(k, m, Vector3(0.04, 0.006, 0.32), Vector3(-0.42, 1.615, 1.14), "webbing", Color(0.3, 0.28, 0.2), Vector3.ZERO, false)
		VmCore._bx(k, m, Vector3(0.04, 0.46, 0.006), Vector3(-0.42, 1.38, 1.04), "webbing", Color(0.3, 0.28, 0.2), Vector3.ZERO, false)
	else:
		# (or, as most crews do, roped to the roll bar's leg: a hitch round
		# the tube, across the tyre's face and through its wheel's centre,
		# behind it along the cab and back round the leg, tied off)
		var line := Color(0.5, 0.45, 0.33) if lash.randf() < 0.5 else Color(0.2, 0.3, 0.4)
		VehicleCloth.rope(k, m, [Vector3(-0.77, 1.45, 1.15), Vector3(-0.672, 1.505, 1.305), Vector3(-0.42, 1.25, 1.315), Vector3(-0.42, 1.25, 1.026), Vector3(-0.8, 1.25, 1.026), Vector3(-0.79, 1.25, 1.16)], 0.006, line, [0, 5])
	for i in 2:
		VmCore._ammo_can(k, m, Vector3(0.36, 0.99 + i * 0.205, 1.22), 0.0, Color(0.27, 0.3, 0.21))
	VmCore._jerry(k, m, Vector3(0.62, 1.125, 1.22), Color(0.32, 0.34, 0.24), 0.0)
	if lash != null and not k.wreck:
		# the jerrycan roped round its waist to the rail, so it can't walk
		VehicleCloth.rope(k, m, [Vector3(0.8, 1.185, 1.05), Vector3(0.712, 1.2, 1.045), Vector3(0.528, 1.2, 1.045), Vector3(0.528, 1.2, 1.395), Vector3(0.712, 1.2, 1.395), Vector3(0.8, 1.185, 1.42)], 0.006, Color(0.5, 0.45, 0.33), [0, 5])
	# a steel plate bolted over each rear door on some, cut from whatever the
	# crew found, its cut edges rusting (the front doors keep the side's mark)
	var plate := VehicleCargo.kit(k, m, Vector3(0, 0.8, 0.5), 45)
	if plate != null and not k.wreck and plate.randf() < 0.4:
		# (Mild steel plate comes off the stack in its blue-black mill scale,
		# or a crew slaps the truck's own primer over it; it rusts first
		# along its cut edges and where water runs off its bolts, a stain
		# streaking down the door under it. Rusted across its whole face in
		# one even speckle, the plate read as a texture swatch glued on.)
		# (Mill scale and primer are dull: as polished gunmetal the plate
		# mirrored a dark sky and read as a black hole in the door. So it's
		# matt paint-finish steel in the scale's blue-grey, a grey primer, or
		# a darker scale gone dusty.)
		var steel: Color = [Color(0.35, 0.37, 0.39), Color(0.46, 0.46, 0.44), Color(0.3, 0.31, 0.32)][plate.randi_range(0, 2)]
		for s: float in [-1.0, 1.0]:
			VehicleMounts.applique(k, m, Vector3(s * 0.893, 0.8, 0.5), Vector3(0.78, 0.4, 0.012), Vector3(0, s * PI / 2, 0), "paint", steel, Vector2i(3, 2))
			for z: float in [0.2, 0.62]:
				# (on the door's skin, from under the plate's foot to the sill)
				_daub(k, m, s * 0.873, z, 0.57, Vector2(0.06, 0.09), 0.0, int(z * 10.0) % 3, Color(0.36, 0.22, 0.13), "paint")
	# the pedestal: the post on its plate welded to the bed floor, braced to
	# its corners; the traversing head on it with the yoke, the gun, the
	# shield, a rust streak down its face
	var t := k._pivot(m, pivot)
	k.turret = t
	VehicleMounts.pedestal(k, m, px, pivot, t, "gunmetal_w", null, 0.44, Vector2(0.045, 0.052), 4, Vector3(0.085, 0.26, 0.13))
	var tip := VmCore._dshk(k, t, Vector3(0, 0.3, 0.02))
	k.mg_tip = k._tip(t, tip)
	VehicleMounts.gun_shield(k, t, Vector3(0, 0.322, -0.4), Vector2(0.66, 0.4), "paint", Color(0.27, 0.28, 0.23), 0.12, Vector2(0.16, -0.5), Vector2(0.11, 0.17), 0.02)
	VmCore._bx(k, t, Vector3(0.1, 0.14, 0.003), Vector3(0.18, 0.403, -0.402), "paint", VmCore.RUST, Vector3(0.12, 0, 0), false)
	k.gunner_floor = {"on": m, "y": px.y, "area": Rect2(Vector2(-0.62, 1.45), Vector2(1.24, 0.85))}


## A ZU-23-2 (its wheeled carriage dropped) on a turntable raised on a
## welded box in the bed: the two 23 mm guns side by side in their cradle,
## the long barrels with their flash hiders, the ammunition boxes outboard,
## the gunner's seat and the ZAP-23 sight on the left, the second seat right.
static func _zu23(k: VehicleModels, _team: int) -> void:
	var m := k.root
	var g := Color(0.33, 0.35, 0.27)
	var px := Vector3(0, 0.88, 1.62)
	VmCore._bx(k, m, Vector3(1.0, 0.3, 0.9), px + Vector3(0, 0.15, 0), "steel", Color(0.32, 0.31, 0.27))
	VmCore._bx(k, m, Vector3(1.06, 0.04, 0.96), px + Vector3(0, 0.31, 0), "gunmetal_w")
	# loose kit in the corners: ammunition boxes, a jerrycan
	for i in 2:
		VehicleCargo.crate_stack(k, m, Vector3(-0.72, 0.88, 1.95), Vector3(0.22, 0.2, 0.5), Vector3i.ONE, "wood_dark", null, 0.0, [], 0.12, Color(0.28, 0.26, 0.2), 0.1 * i)
	VmCore._jerry(k, m, Vector3(0.7, 1.12, 2.2), Color(0.32, 0.34, 0.24), 0.2)
	var t := k._pivot(m, px + Vector3(0, 0.33, 0))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0), 0.46, 0.5, 0.08, "paint", g, 18)
	VmCore._bx(k, t, Vector3(0.95, 0.06, 1.0), Vector3(0, 0.1, 0.1), "paint", g)
	# the side frames carrying the trunnions
	for s: float in [-1.0, 1.0]:
		k._add(t, VehicleModels.extrude_x("core_zu_frame", [-0.3, 0.12, 0.42, 0.12, 0.3, 0.42, -0.12, 0.62, -0.3, 0.5], -0.025, 0.025), "paint", g, Vector3(s * 0.4, 0, 0))
	# the cradle, raised a little, with both guns
	var el := k._pivot(t, Vector3(0, 0.58, -0.02))
	el.rotation.x = 0.2
	for s: float in [-1.0, 1.0]:
		var gx: float = s * 0.17
		VmCore._bx(k, el, Vector3(0.15, 0.22, 0.82), Vector3(gx, 0.0, 0.05), "paint", g)
		VmCore._bx(k, el, Vector3(0.12, 0.06, 0.5), Vector3(gx, 0.13, 0.0), "gunmetal_w")
		VehicleWeapons.autocannon(k, el, Vector3(gx, 0.02, -0.325), Vector3(gx, 0.02, -2.62), Vector2(0.048, 0.55), Vector2(0.03, 0.026), Vector2(0.026, 0.001), "gunmetal_w", null, 1)
		VehicleWeapons.cone_hider(k, el, Vector3(gx, 0.02, -2.62), 0.026, 0.048, 0.26)
		# the ammunition box outboard of each gun, the spent-case chute under it
		VmCore._bx(k, el, Vector3(0.17, 0.3, 0.56), Vector3(s * 0.38, 0.02, 0.1), "paint", g.darkened(0.08))
		VmCore._bx(k, el, Vector3(0.18, 0.03, 0.58), Vector3(s * 0.38, 0.18, 0.1), "paint", g.darkened(0.2))
		VmCore._bx(k, el, Vector3(0.1, 0.16, 0.2), Vector3(gx, -0.18, 0.15), "gunmetal_w")
	VmCore._bx(k, el, Vector3(0.22, 0.1, 0.4), Vector3(0, -0.05, -0.2), "paint", g)
	k.mg_tip = k._tip(el, Vector3(0, 0.02, -2.63))
	# the gunner's seat and his sight on the left, the hand wheels, the second
	# seat on the right
	VmCore._bx(k, t, Vector3(0.05, 0.4, 0.06), Vector3(-0.3, 0.75, -0.3), "gunmetal_w")
	VehicleMounts.sight(k, t, Vector3(-0.3, 0.98, -0.32), Vector3(0.14, 0.16, 0.22), [Rect2(Vector2(0, 0.02), Vector2(0.1, 0.08))], "paint", g)
	for s: float in [-1.0, 1.0]:
		VehicleCab.seat(k, t, Vector3(s * 0.38, 0.42, 0.55), Vector3(0.32, 0.2, 0.3), Vector3.ZERO, Color(0.2, 0.2, 0.17))
		VmCore._tube(k, t, Vector3(s * 0.38, 0.12, 0.55), Vector3(s * 0.38, 0.4, 0.55), 0.025, "gunmetal_w", null, 6)
		k._cyl(t, 0.11, 0.11, 0.02, Vector3(s * 0.48, 0.5, 0.22), VmCore.Z90, "gunmetal_w", null, 12, false)
