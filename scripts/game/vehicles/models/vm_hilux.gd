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


## Toyota Hilux double cab (full scale), a pickup years past its last polish:
## its body is modelled whole with textures of its own (VehiclePhotoBody),
## chalky paint rusting at its edges, in a colour picked by the seed; some with
## a rear door off another truck still in grey primer, some with sand brushed
## over them. Round it the frame, wheels and exhaust, a pipe bull bar welded on
## the front, side steps and a roll bar. aa: a ZU-23-2 on a raised turntable in
## the bed; otherwise a DShK on a pintle with a welded gun shield.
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
	VehiclePhotoBody.add(k, "pickup", col, {"primer_door": (h >> 5) % 2 == 0, "sand_daubs": (h >> 7) % 3 == 0})
	# ladder frame, the front diff and the rear axle, the exhaust, fuel tank
	VehicleRunningGear.frame(k, m, Vector3(0, 0.44, 0), 0.36, 4.6, Vector2(0.12, 0.18), [zf, 0.0, zr])
	VehicleRunningGear.axle(k, m, Vector3(0, wr, zr), 1.35, 0.055, 0.36, 0.8)
	VmCore._bx(k, m, Vector3(0.62, 0.12, 0.45), Vector3(0, 0.3, zf), "gunmetal_w")
	# (the exhaust hangs from the right frame rail, 5 cm over its centre line)
	VehicleFittings.exhaust_run(k, m, [Vector3(0.36, 0.3, 0.05), Vector3(0.36, 0.3, 2.35)], 0.032, Vector3.ZERO, Vector3.ZERO, Vector2.ZERO, 0.05)
	VehicleRunningGear.fuel_tank(k, m, Vector3(-0.45, 0.42, 0.55), Vector3(0.5, 0.26, 0.7), -1.0, "gunmetal_w", null, false)
	for s: float in [-1.0, 1.0]:
		# the side step: a black moulded running board, its ribs along it (in
		# bright steel with eight ribs across it, it read as piano keys
		# along the sill from the battle camera), on its two brackets up to
		# the sill
		VehicleFrames.step(k, m, Vector3(s * 0.8, 0.45, -0.38), Vector2(0.14, 1.5), Vector3.ZERO, "plain_dark", TRIM)
		for z: float in [-0.95, 0.2]:
			VmCore._bx(k, m, Vector3(0.04, 0.08, 0.06), Vector3(s * 0.76, 0.49, z), "gunmetal_w", null, Vector3.ZERO, false)
		for z: float in [zf, zr]:
			k._wheel(m, Vector3(s * 0.76, wr, z), wr, 0.27, "steel", Color(0.58, 0.58, 0.55))
	# the pipe bull bar welded across the face
	var nz := -2.45
	VehicleFrames.bull_bar(k, m, [[Vector3(-0.7, 0.62, nz - 0.2), Vector3(-0.7, 1.08, nz - 0.18), Vector3(0.7, 1.08, nz - 0.18), Vector3(0.7, 0.62, nz - 0.2)],
		[Vector3(-0.7, 0.86, nz - 0.19), Vector3(0.7, 0.86, nz - 0.19), 0.03],
		[Vector3(-0.7, 0.62, nz - 0.2), Vector3(-0.7, 0.55, nz + 0.05), 0.03], [Vector3(0.7, 0.62, nz - 0.2), Vector3(0.7, 0.55, nz + 0.05), 0.03]], 0.035, "gunmetal_w", null, 2)
	# a whip antenna on the wing
	VehicleFittings.antenna(k, m, Vector3(0.82, 1.1, -0.95), 1.38)
	# the roll bar behind the cab: the hoop and its stays back to the bed rails
	VehicleFrames.roll_bar(k, m, [[Vector3(-0.8, 1.27, 1.12), Vector3(-0.74, 1.89, 1.08), Vector3(0.74, 1.89, 1.08), Vector3(0.8, 1.27, 1.12)],
		[Vector3(-0.76, 1.83, 1.1), Vector3(-0.8, 1.27, 1.62), 0.03], [Vector3(0.76, 1.83, 1.1), Vector3(0.8, 1.27, 1.62), 0.03]], 0.036)
	k._team_mark(m, team, Vector3(hw + 0.03, 0.85, -0.4), Vector3(0.02, 0.18, 0.42))
	k._team_mark(m, team, Vector3(-hw - 0.03, 0.85, -0.4), Vector3(0.02, 0.18, 0.42))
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
	var px := Vector3(0, 0.88, 1.62)
	VmCore._bx(k, m, Vector3(1.0, 0.3, 0.9), px + Vector3(0, 0.15, 0), "steel", Color(0.32, 0.31, 0.27))
	VmCore._bx(k, m, Vector3(1.06, 0.04, 0.96), px + Vector3(0, 0.31, 0), "gunmetal_w")
	# loose kit in the corners: ammunition boxes, a jerrycan
	for i in 2:
		VehicleCargo.crate_stack(k, m, Vector3(-0.72, 0.88, 1.95), Vector3(0.22, 0.2, 0.5), Vector3i.ONE, "wood_dark", null, 0.0, [], 0.12, Color(0.28, 0.26, 0.2), 0.1 * i)
	VmCore._jerry(k, m, Vector3(0.7, 1.12, 2.2), Color(0.32, 0.34, 0.24), 0.2)
	zu23_guns(k, px + Vector3(0, 0.33, 0))


## The twin guns themselves on their turntable, at `at` in the model (a pickup's
## bed, or the carriage on the ground: VmGulf). `mat` paints them in an army's
## coat; plain, they're the irregulars' olive.
static func zu23_guns(k: VehicleModels, at: Vector3, mat := "paint") -> void:
	var plain := mat == "paint"
	var olive := Color(0.33, 0.35, 0.27)
	var g: Variant = null  # (an army's paint keeps its own colours)
	var shade: Variant = null
	var dark: Variant = null
	if plain:
		g = olive
		shade = olive.darkened(0.08)
		dark = olive.darkened(0.2)
	var t := k._pivot(k.root, at)
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0), 0.46, 0.5, 0.08, mat, g, 18)
	VmCore._bx(k, t, Vector3(0.95, 0.06, 1.0), Vector3(0, 0.1, 0.1), mat, g)
	# the side frames carrying the trunnions
	for s: float in [-1.0, 1.0]:
		k._add(t, VehicleModels.extrude_x("core_zu_frame", [-0.3, 0.12, 0.42, 0.12, 0.3, 0.42, -0.12, 0.62, -0.3, 0.5], -0.025, 0.025), mat, g, Vector3(s * 0.4, 0, 0))
	# the cradle, raised a little, with both guns
	var el := k._pivot(t, Vector3(0, 0.58, -0.02))
	el.rotation.x = 0.2
	for s: float in [-1.0, 1.0]:
		var gx: float = s * 0.17
		VmCore._bx(k, el, Vector3(0.15, 0.22, 0.82), Vector3(gx, 0.0, 0.05), mat, g)
		VmCore._bx(k, el, Vector3(0.12, 0.06, 0.5), Vector3(gx, 0.13, 0.0), "gunmetal_w")
		VehicleWeapons.autocannon(k, el, Vector3(gx, 0.02, -0.325), Vector3(gx, 0.02, -2.62), Vector2(0.048, 0.55), Vector2(0.03, 0.026), Vector2(0.026, 0.001), "gunmetal_w", null, 1)
		VehicleWeapons.cone_hider(k, el, Vector3(gx, 0.02, -2.62), 0.026, 0.048, 0.26)
		# the ammunition box outboard of each gun, the spent-case chute under it
		VmCore._bx(k, el, Vector3(0.17, 0.3, 0.56), Vector3(s * 0.38, 0.02, 0.1), mat, shade)
		VmCore._bx(k, el, Vector3(0.18, 0.03, 0.58), Vector3(s * 0.38, 0.18, 0.1), mat, dark)
		VmCore._bx(k, el, Vector3(0.1, 0.16, 0.2), Vector3(gx, -0.18, 0.15), "gunmetal_w")
	VmCore._bx(k, el, Vector3(0.22, 0.1, 0.4), Vector3(0, -0.05, -0.2), mat, g)
	k.mg_tip = k._tip(el, Vector3(0, 0.02, -2.63))
	# the gunner's seat and his sight on the left, the hand wheels, the second
	# seat on the right
	VmCore._bx(k, t, Vector3(0.05, 0.4, 0.06), Vector3(-0.3, 0.75, -0.3), "gunmetal_w")
	VehicleMounts.sight(k, t, Vector3(-0.3, 0.98, -0.32), Vector3(0.14, 0.16, 0.22), [Rect2(Vector2(0, 0.02), Vector2(0.1, 0.08))], mat, g)
	for s: float in [-1.0, 1.0]:
		VehicleCab.seat(k, t, Vector3(s * 0.38, 0.42, 0.55), Vector3(0.32, 0.2, 0.3), Vector3.ZERO, Color(0.2, 0.2, 0.17))
		VmCore._tube(k, t, Vector3(s * 0.38, 0.12, 0.55), Vector3(s * 0.38, 0.4, 0.55), 0.025, "gunmetal_w", null, 6)
		k._cyl(t, 0.11, 0.11, 0.02, Vector3(s * 0.48, 0.5, 0.22), VmCore.Z90, "gunmetal_w", null, 12, false)
