class_name BuildingRoofs
extends RefCounted
## Roofs, in a kit whose origin is the building's middle at the ground (or,
## for a canopy, the wall face at its top edge). The ridge of a gable runs
## along x; the eaves along x either side of it at ±z.
##
## The covering is a material (BuildingMaterials: roof_tile, roof_sheet,
## roof_concrete, canvas) and decides how the roof is finished: tiles get a
## round ridge, fascia and barge boards; sheet a ridge capping, lapped sheets
## and drip edges; a flat slab a parapet under a coping, scuppers through it.
## Gutters and downpipes come from BuildingFittings.

## How far a tiled gable's verge tiles run on past its barge boards.
const VERGE := 0.1
## The lime mortar they're bedded on.
const MORTAR := Color(0.66, 0.64, 0.6)


## A pitched roof over walls whose tops are at `eave`, pitched at `pitch`
## degrees: `L` along the ridge (the gable walls' line; the slopes overhang it
## by `overhang` at each end), `W` across. The roof bears on the walls' outer
## faces (`wall_face` either side of the ridge, W/2 by default): its underside
## meets the wall tops there, so no wall shows through the covering, and runs
## on `overhang` beyond them to the eaves. Returns the rise of the top of the
## covering at the ridge above the eaves. opts:
##   gable_material, gable_col  the infill in each gable end (the walls')
##   trim                       fascia and barge-board colour
##   gutters                    gutters along both eaves
##   downpipes                  [x, side] pairs: a downpipe from that end of that eave
##   weeds                      a generator: grass grows in the gutters (BuildingWeathering.gutter_weeds)
##   wall_face                  half-depth to the walls' outer faces
##   gable_inset                how far in from x = ±L/2 the gables stand (0.12)
static func gable(k: BuildingKit, length: float, width: float, eave: float, pitch: float, overhang: float, covering: String, col: Color, opts := {}) -> float:
	var t := deg_to_rad(pitch)
	var tn := tan(t)
	var face: float = opts.get("wall_face", width * 0.5)
	var ov := overhang
	var kind := BuildingMaterials.surface(covering)
	var th: float = BuildingMaterials.value(covering, "thickness", 0.09)
	var trim_col: Color = opts.get("trim", Color(0.3, 0.24, 0.18))
	var trim_kind: String = BuildingMaterials.trim(covering)
	var run := length + ov * 2.0
	var reach := face + ov  # ridge to the eave's edge, level
	var lift := th * 0.5 / cos(t)  # the covering's middle above its underside, straight up
	var edge := eave - ov * tn  # the underside at the eave's edge
	var ridge := eave + face * tn  # the underside at the ridge
	var rise := face * tn + th / cos(t)
	# the two slopes: underside y = eave + (face - |z|) * tan
	for s: float in [-1.0, 1.0]:
		var mz := reach * 0.5
		var my := eave + (face - mz) * tn + lift
		k.box(Vector3(run, th, reach / cos(t)), Vector3(0, my, s * mz), kind, col, Vector3(s * t, 0, 0))
		var laps: float = BuildingMaterials.value(covering, "laps", 0.0)
		if laps > 0.0:
			_laps(k, run, reach / cos(t), Vector3(0, my, s * mz) + Vector3(0, cos(t), s * sin(t)) * (th * 0.5 + 0.004), s * t, laps, col)
	# the gable ends, in the walls' own material, filling up under the slopes
	var gi: float = opts.get("gable_inset", 0.12)
	var gm: String = opts.get("gable_material", "plaster")
	var gc: Color = opts.get("gable_col", BuildingMaterials.color(gm))
	for e: float in [-1.0, 1.0]:
		k.prism(Vector3(face * 2.0, face * tn, 0.25), Vector3(e * (length * 0.5 - gi), eave + face * tn * 0.5 - 0.005, 0), BuildingMaterials.surface(gm), gc, Vector3(0, PI * 0.5, 0))
	# a tiled roof's verges: the tiles run on past the barge boards up each
	# gable, bedded on mortar that shows as a pale line under their edge
	var eaves: String = BuildingMaterials.value(covering, "eaves", "fascia")
	var verge := VERGE if eaves == "fascia" else 0.0
	if verge > 0.0:
		var slope := reach / cos(t)
		for s: float in [-1.0, 1.0]:
			var mid := Vector3(0, eave + (face - reach * 0.5) * tn + lift, s * reach * 0.5)
			var nrm := Vector3(0, cos(t), s * sin(t))
			for e: float in [-1.0, 1.0]:
				k.plate(Vector3(verge, th, slope), mid + Vector3(e * (run + verge) * 0.5, 0, 0), kind, col.darkened(0.06), Vector3(s * t, 0, 0), true)
				k.plate(Vector3(verge - 0.03, 0.035, slope), mid + Vector3(e * (run * 0.5 + 0.028 + (verge - 0.03) * 0.5), 0, 0) - nrm * (th * 0.5 + 0.0175), trim_kind, MORTAR, Vector3(s * t, 0, 0))
	# the ridge
	match BuildingMaterials.value(covering, "ridge", "round"):
		"round":
			var ry := eave + rise - 0.03
			ridge_tiles(k, Vector3(-(run * 0.5 + verge), ry, 0), Vector3(run * 0.5 + verge, ry, 0), 0.11, kind, col.darkened(0.22))
		"capping":
			for s: float in [-1.0, 1.0]:
				k.plate(Vector3(run + 0.02, 0.014, 0.34), Vector3(0, eave + rise + 0.008 - 0.17 * sin(t), s * 0.17 * cos(t)), "steel", col.darkened(0.15), Vector3(s * t, 0, 0), true)
	# along the eaves a fascia board (or a drip edge on sheet); up the gables
	# the barge boards, their tops flush with the covering
	for s: float in [-1.0, 1.0]:
		if eaves == "fascia":
			k.plate(Vector3(run, 0.17, 0.028), Vector3(0, edge - 0.03, s * (reach + 0.015)), trim_kind, trim_col, Vector3.ZERO, true)
		elif eaves == "drip":
			k.plate(Vector3(run, 0.06, 0.012), Vector3(0, edge + 0.01, s * (reach + 0.008)), "steel", col.darkened(0.2))
		for e: float in [-1.0, 1.0]:
			var x := e * (run * 0.5 + 0.014)
			k.beam(Vector3(x, edge - 0.012, s * reach), Vector3(x, ridge - 0.012, 0), 0.028, 0.2, trim_kind, trim_col)
	if opts.get("gutters", false):
		var gy := edge - 0.1
		var gz := reach + 0.07
		for s: float in [-1.0, 1.0]:
			BuildingFittings.gutter(k, Vector3(-run * 0.5, gy, s * gz), Vector3(run * 0.5, gy, s * gz), Vector3(0, 0, s))
			if opts.get("weeds") is RandomNumberGenerator:
				BuildingWeathering.gutter_weeds(k, Vector3(-run * 0.5, gy, s * gz), Vector3(run * 0.5, gy, s * gz), opts.weeds)
		for dp: Array in opts.get("downpipes", []):
			var x: float = dp[0]
			var s: float = dp[1]
			BuildingFittings.downpipe(k, Vector3(x, gy - 0.02, s * gz), Vector3(x, 0.12, s * (face + 0.06)))
	return rise


## A hipped roof: four slopes at one pitch over walls whose outer faces are
## `wall_face_x` and `wall_face` either side of the middle (along and across
## the ridge), their tops at `eave`. The long sides are trapezoids up to a ridge
## (none, a pyramid, over a square house), the ends triangles; round tiles over
## the hips and the ridge, a fascia, gutters and downpipes all round. Returns
## the covering's rise above the eaves. opts as for gable() (no gables).
static func hip(k: BuildingKit, length: float, width: float, eave: float, pitch: float, overhang: float, covering: String, col: Color, opts := {}) -> float:
	var t := deg_to_rad(pitch)
	var tn := tan(t)
	var fz: float = opts.get("wall_face", width * 0.5)
	var fx: float = maxf(opts.get("wall_face_x", length * 0.5), fz)
	var ov := overhang
	var kind := BuildingMaterials.surface(covering)
	var th: float = BuildingMaterials.value(covering, "thickness", 0.09)
	var trim_col: Color = opts.get("trim", Color(0.3, 0.24, 0.18))
	var trim_kind: String = BuildingMaterials.trim(covering)
	var ez := fz + ov
	var ex := fx + ov
	var half := fx - fz  # half the ridge
	var slant := ez / cos(t)
	var low := eave - ov * tn  # the underside at the eaves' edge
	var lift := th / cos(t)
	# the +z slope's frame: x along the eave, y up the slope, z out of it
	var up := Basis(Vector3.RIGHT, Vector3(0, sin(t), -cos(t)), Vector3(0, cos(t), sin(t)))
	var side := PackedVector2Array([Vector2(-ex, 0), Vector2(ex, 0), Vector2(half, slant), Vector2(-half, slant)]) if half > 0.05 \
		else PackedVector2Array([Vector2(-ex, 0), Vector2(ex, 0), Vector2(0, slant)])
	var end := PackedVector2Array([Vector2(-ez, 0), Vector2(ez, 0), Vector2(0, slant)])
	for q in 4:
		var turn := Basis(Vector3.UP, q * PI * 0.5)
		var b := turn * up
		var long := q % 2 == 0
		var reach := ez if long else ex
		var mesh := BuildingKit.extrusion("hip|%s|%.2f|%.2f|%.2f" % ["side" if long else "end", ex if long else ez, half, slant], side if long else end, th)
		k.part(mesh, kind, Transform3D(b, turn * Vector3(0, low, reach) + b.z * th * 0.5), col)
	# hip and ridge tiles
	var top := eave + fz * tn + lift - 0.03
	var tile := col.darkened(0.22)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			ridge_tiles(k, Vector3(sx * ex, low + lift, sz * ez), Vector3(sx * half, top, 0), 0.09, kind, tile, 4)
	if half > 0.05:
		ridge_tiles(k, Vector3(-half, top, 0), Vector3(half, top, 0), 0.11, kind, tile)
	# fascia boards and gutters round all four sides
	for q in 4:
		var turn := Basis(Vector3.UP, q * PI * 0.5)
		var run := (ex if q % 2 == 0 else ez) * 2.0
		var reach := ez if q % 2 == 0 else ex
		k.part(BuildingKit.plain(Vector3(run, 0.17, 0.028)), trim_kind, Transform3D(turn, turn * Vector3(0, low - 0.03, reach + 0.015)), trim_col)
		if opts.get("gutters", false):
			var gz := reach + 0.07
			BuildingFittings.gutter(k, turn * Vector3(-run * 0.5, low - 0.1, gz), turn * Vector3(run * 0.5, low - 0.1, gz), turn * Vector3(0, 0, 1))
			if opts.get("weeds") is RandomNumberGenerator:
				BuildingWeathering.gutter_weeds(k, turn * Vector3(-run * 0.5, low - 0.1, gz), turn * Vector3(run * 0.5, low - 0.1, gz), opts.weeds)
	if opts.get("gutters", false):
		for dp: Array in opts.get("downpipes", []):
			var x: float = dp[0]
			var s: float = dp[1]
			BuildingFittings.downpipe(k, Vector3(x, low - 0.12, s * (ez + 0.07)), Vector3(x, 0.12, s * (fz + 0.06)))
	return fz * tn + lift


## Ridge (or hip) tiles from `a` to `b`, `r` round: half-round tiles a
## hand under half a metre long, each a little narrower at its far end where
## the next one's socket laps over it, bedded on mortar that shows as a band at
## every joint. Only the half that shows is built (an open arc, a little more
## than half round so it beds down onto the slopes), in two cached shapes a
## length: the tiles and the joints.
static func ridge_tiles(k: BuildingKit, a: Vector3, b: Vector3, r: float, kind: String, col: Color, segs := 5) -> void:
	var ln := snappedf(a.distance_to(b), 0.05)
	if ln < 0.1:
		return
	var n := maxi(1, int(round(ln / RIDGE_TILE)))
	var tl := ln / n
	var tiles := BuildingKit.shape("ridge|%.2f|%.3f|%d" % [ln, r, segs], func() -> Array:
		var out: Array = []
		var tile := _half_tube(r, r * 0.94, tl - 0.01, segs)
		for i in n:
			out.append([tile, Transform3D(Basis.IDENTITY, Vector3(0, -ln * 0.5 + (i + 0.5) * tl, 0))])
		return out)
	# (the tube's arc is round its +z: turned so that's as near up as it goes)
	var y := (b - a).normalized()
	var z := (Vector3.UP - y * y.dot(Vector3.UP)).normalized()
	var xf := Transform3D(Basis(y.cross(z), y, z), (a + b) * 0.5)
	k.part(tiles, kind, xf, col)
	if n > 1:
		var joints := BuildingKit.shape("ridge_joints|%.2f|%.3f|%d" % [ln, r, segs], func() -> Array:
			var out: Array = []
			var band := _half_tube(r * 1.02, r * 1.02, 0.025, segs)
			for i in range(1, n):
				out.append([band, Transform3D(Basis.IDENTITY, Vector3(0, -ln * 0.5 + i * tl, 0))])
			return out)
		k.part(joints, "paint", xf, MORTAR.darkened(0.3), false)


static var _tubes := {}


## An open arc of tube along y, `ln` long, `r0` round at its foot and `r1` at
## its head, over the top (+z) and a little down either side: `segs` faces.
static func _half_tube(r0: float, r1: float, ln: float, segs: int) -> ArrayMesh:
	var key := "%.3f|%.3f|%.3f|%d" % [r0, r1, ln, segs]
	if _tubes.has(key):
		return _tubes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := deg_to_rad(-30.0)
	var to := deg_to_rad(210.0)
	for i in segs:
		var p := from + (to - from) * i / segs
		var q := from + (to - from) * (i + 1) / segs
		var dp := Vector3(cos(p), 0, sin(p))
		var dq := Vector3(cos(q), 0, sin(q))
		var quad := [dp * r0 + Vector3(0, -ln * 0.5, 0), dq * r0 + Vector3(0, -ln * 0.5, 0), dq * r1 + Vector3(0, ln * 0.5, 0), dp * r1 + Vector3(0, ln * 0.5, 0)]
		var nrm := [dp, dq, dq, dp]
		for j: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm[j])
			st.add_vertex(quad[j])
	var m := MeshArrays.commit(st)  # (its arrays kept: merged without a readback)
	_tubes[key] = m
	return m


## How long a ridge tile is.
const RIDGE_TILE := 0.45


## How far apart a ceiling's beams (and a barn's trusses) stand, at most.
const BEAMS := 1.3
const TRUSSES := 2.4


## The ceiling of the rooms under a roof over walls `length` by `width` (their
## middles; they are 0.4 m thick), its underside at `y`: limewashed plaster on
## dark beams across the house. `board` false: beams alone, under a slab that
## is there already. `turned`: the beams run along the map's x rather than its
## z (nearer), for the grain underneath them.
static func ceiling(k: BuildingKit, length: float, width: float, y: float, board := true, turned := false) -> void:
	var span := length - 0.4
	var deep := width - 0.4
	if board:
		k.plate(Vector3(span, 0.05, deep), Vector3(0, y + 0.025, 0), "curbstone", Color(0.8, 0.78, 0.74))
	var wood := Color(0.27, 0.2, 0.14)
	var n := maxi(2, ceili(span / BEAMS))
	for i in range(1, n):
		# (boards' grain stands upright on a wall: a rail's lies along it, and
		# underneath it's whichever runs the beam's way)
		var x := (float(i) / n - 0.5) * span
		k.plate(Vector3(0.13, 0.15, deep), Vector3(x, y - 0.07, 0), "fence_rail", wood)
		k.plate(Vector3(0.126, 0.004, deep), Vector3(x, y - 0.146, 0), "fence_rail" if turned else "wood_dark", wood)


## What holds a barn's open roof up, seen from its floor: trusses of a tie
## beam from wall to wall, a pair of rafters under the covering and a king
## post, over walls as for gable().
static func trusses(k: BuildingKit, length: float, width: float, eave: float, pitch: float, face: float) -> void:
	var col := Color(0.33, 0.25, 0.17)
	var half := width * 0.5 - 0.1
	var foot := eave + (face - half) * tan(deg_to_rad(pitch)) - 0.09
	var peak := eave + face * tan(deg_to_rad(pitch)) - 0.09
	var n := maxi(2, ceili((length - 0.4) / TRUSSES))
	for i in range(1, n):
		var x := (float(i) / n - 0.5) * (length - 0.4)
		k.plate(Vector3(0.16, 0.2, half * 2.0), Vector3(x, eave - 0.1, 0), "fence_rail", col)
		k.plate(Vector3(0.14, peak - eave, 0.14), Vector3(x, (peak + eave) * 0.5, 0), "wood_dark", col)
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(x, foot, s * half), Vector3(x, peak, 0), 0.12, 0.15, "wood_dark", col, false)


## The height of a pitched roof's underside at (x, z) over walls whose outer
## faces are `fx` and `fz` from the middle, eaves at `eave`: a gable's falls
## only across the ridge, a hip's to all four sides.
static func underside(fx: float, fz: float, eave: float, pitch: float, x: float, z: float, hipped: bool) -> float:
	var run := fz - absf(z)
	if hipped:
		run = minf(run, fx - absf(x))
	return eave + run * tan(deg_to_rad(pitch))


## Sheet laps down a slope: the edges of the sheets, one every `pitch` along
## the ridge, a shadow line from eave to ridge.
static func _laps(k: BuildingKit, run: float, slope: float, c: Vector3, ang: float, pitch: float, col: Color) -> void:
	var n := int(run / pitch)
	for i in n:
		var x := -run * 0.5 + (i + 1) * run / (n + 1)
		k.plate(Vector3(0.03, 0.012, slope), Vector3(x, c.y, c.z), "plain_dark", col.darkened(0.3), Vector3(ang, 0, 0))


## A flat roof: a slab over walls `L` x `W` whose tops are at `y`, and round it
## a parapet in the walls' material under a coping, scuppers through the
## parapet at the back with a hopper and downpipe under one. opts:
##   material, col  the parapet's (the walls')        parapet  its height (0.55; 0 for none)
##   scuppers       how many (2)                        wall_face  half-depth to the walls' faces (W/2 + 0.2)
##   hatch          a roof hatch
##   deck           what the deck is covered in, its colour (BuildingMaterials.deck_color; the bare deck)
static func flat(k: BuildingKit, length: float, width: float, y: float, opts := {}) -> void:
	var material: String = opts.get("material", "plaster")
	var col: Color = opts.get("col", BuildingMaterials.color(material))
	var deck: Color = opts.get("deck", BuildingMaterials.color("roof_concrete"))
	k.box(Vector3(length + 0.1, 0.2, width + 0.1), Vector3(0, y + 0.1, 0), "roof_concrete", deck)
	var ph: float = opts.get("parapet", 0.55)
	if ph <= 0.0:
		k.plate(Vector3(length + 0.16, 0.07, width + 0.16), Vector3(0, y + 0.22, 0), "concrete", Color(0.5, 0.49, 0.46), Vector3.ZERO, true)
		return
	var pt := 0.18
	var wk := BuildingMaterials.surface(material)
	for e: float in [-1.0, 1.0]:
		k.box(Vector3(length + 0.1, ph, pt), Vector3(0, y + 0.2 + ph * 0.5 - 0.005, e * (width * 0.5 - 0.04)), wk, col)
		k.box(Vector3(pt, ph, width + 0.1), Vector3(e * (length * 0.5 - 0.04), y + 0.2 + ph * 0.5 - 0.005, 0), wk, col)
	var top := y + 0.2 + ph - 0.005
	for e: float in [-1.0, 1.0]:
		BuildingWalls.coping(k.at_point(Vector3(0, 0, e * (width * 0.5 - 0.04))), length + 0.1, pt, top, material, col)
		BuildingWalls.coping(k.at_point(Vector3(e * (length * 0.5 - 0.04), 0, 0), Vector3(0, PI * 0.5, 0)), width - 0.26, pt, top, material, col)
	var n: int = opts.get("scuppers", 2)
	var face: float = opts.get("wall_face", width * 0.5 + 0.2)
	for i in n:
		var x := (-0.5 + (i + 0.5) / n) * length * 0.8
		var sz := width * 0.5 + 0.08
		k.plate(Vector3(0.16, 0.09, 0.42), Vector3(x, y + 0.26, sz), "paint", BuildingFittings.IRON, Vector3(-0.08, 0, 0), true)
		if i == 0:
			BuildingFittings.hopper(k, Vector3(x, y + 0.02, face + 0.17))
			BuildingFittings.downpipe(k, Vector3(x, y - 0.18, face + 0.12), Vector3(x, 0.12, face + 0.06))
	if opts.get("hatch", false):
		var hp := Vector3(length * 0.3, y + 0.2, -width * 0.25)
		k.box(Vector3(0.8, 0.28, 0.8), hp + Vector3(0, 0.14, 0), wk, col)
		k.plate(Vector3(0.88, 0.04, 0.88), hp + Vector3(0, 0.3, 0), "metal_dark", Color(0.3, 0.32, 0.3), Vector3.ZERO, true)
	var wear: RandomNumberGenerator = opts.get("wear", null)
	if wear != null:
		flat_wear(k, length - 0.26, width - 0.26, y + 0.2, wear, deck)


## Years on a flat roof `L` by `W` inside its parapets, its deck at `y`: dark
## rings where rain stood in the hollows, patches of new membrane over old
## leaks, moss in the angle along a parapet, a vent pipe or two. The stains
## are BuildingWeathering.stain on the deck (its own surface, so they fade
## into it).
## `cover` is the deck's colour, so the stains fade into it and the patches
## are of the same stuff, newer. `vents`: the odd vent pipe through it (a roof
## whose plant is laid out by its builder has its own); `surface` the deck's
## (a felted roof's stains are felt).
static func flat_wear(k: BuildingKit, span: float, wide: float, y: float, rng: RandomNumberGenerator, cover := Color(0.52, 0.5, 0.47), vents := true, surface := "roof_concrete", tide := false) -> void:
	# the deck as a face: x along, face y toward -z, out of it up
	var deck := k.at_point(Vector3(0, y, 0), Vector3(-PI * 0.5, 0, 0))
	var tint := Mats.tint_for(surface, cover)
	var white := func(_p: Vector2) -> Color: return tint
	for i in rng.randi_range(1, 3):
		var r := rng.randf_range(0.6, 1.4)
		var c := Vector2(rng.randf_range(-span * 0.5 + r, span * 0.5 - r), rng.randf_range(-wide * 0.5 + r, wide * 0.5 - r))
		var ph := rng.randf() * TAU
		var tone: Color = Color(0.5, 0.5, 0.48) if rng.randf() < 0.6 else Color(0.52, 0.6, 0.4)
		# (on a membrane, grey-brown silt rather than algae)
		if tide:
			tone = Color(0.6, 0.54, 0.45)
		var fill := 0.6
		var band := func(u: float, v: float) -> float:
			var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
			var d := q.length() * (1.0 + 0.2 * sin(q.angle() * 3.0 + ph))
			# (a tide mark: darkest at its edge, where the water dried last)
			return clampf((1.0 - d) * 1.5, 0.0, 1.0) * fill + clampf(1.0 - absf(d - 0.75) * 5.0, 0.0, 1.0) * (1.0 - fill)
		if tide:
			# (`tide`: the silt a membrane's pond leaves as it dries, a broad
			# soft band where its edge stood a while, wider and heavier on its
			# low side, the roof falling to +x, ragged round, and a faint
			# film over what it covered)
			band = func(u: float, v: float) -> float:
				var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
				var a := q.angle()
				var d := q.length() * (1.0 + 0.14 * sin(a * 3.0 + ph) + 0.07 * sin(a * 7.0 + ph * 2.0))
				var width := 0.13 + 0.06 * (q.x * 0.5 + 0.5)
				var heavy := 0.55 + 0.3 * sin(a * 2.0 + ph * 1.7) + 0.15 * q.x
				var ring := exp(-pow((d - 0.68) / width, 2.0)) * heavy
				return clampf(maxf(ring, smoothstep(0.75, 0.45, d) * 0.22), 0.0, 1.0)
		BuildingWeathering.stain(deck, Rect2(c - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6)), surface, white, tone, band, 18 if tide else 11, 15 if tide else 11)
	for i in rng.randi_range(0, 2):
		var s := Vector2(rng.randf_range(0.8, 2.0), rng.randf_range(0.6, 1.4))
		var p := Vector3(rng.randf_range(-span * 0.5 + s.x * 0.6, span * 0.5 - s.x * 0.6), 0.004 + i * 0.002, rng.randf_range(-wide * 0.5 + s.y * 0.6, wide * 0.5 - s.y * 0.6))
		k.plate(Vector3(s.x, 0.006, s.y), Vector3(p.x, y + p.y, p.z), surface, cover.darkened(0.3).lightened(rng.randf_range(0.0, 0.2)), Vector3(0, rng.randf_range(-0.08, 0.08) + (PI * 0.5 if rng.randf() < 0.3 else 0.0), 0))
	if rng.randf() < 0.6:
		# moss along the foot of one parapet
		var along := span if rng.randf() < 0.5 else wide
		var turn := 0.0 if along == span else PI * 0.5
		var e := 1.0 if rng.randf() < 0.5 else -1.0
		var off := (wide if along == span else span) * 0.5
		var moss := deck.at_point(Vector3(0, 0, 0), Vector3(0, 0, turn))
		var lo := rng.randf_range(-0.4, 0.1) * along
		var hi := lo + rng.randf_range(0.3, 0.6) * along
		BuildingWeathering.stain(moss, Rect2(lo, e * off - (0.7 if e > 0.0 else 0.0), hi - lo, 0.7), surface, white, Color(0.45, 0.58, 0.28), func(u: float, v: float) -> float:
			var wall := v if e > 0.0 else 1.0 - v
			return pow(wall, 1.5) * (1.0 - absf(u * 2.0 - 1.0)) * 1.4, 8, 4, 15 - (8 if e > 0.0 else 4))
	if not vents:
		return
	for i in rng.randi_range(0, 2):
		BuildingFittings.flue(k, Vector3(rng.randf_range(-span * 0.4, span * 0.4), y, rng.randf_range(-wide * 0.4, wide * 0.4)), 0.05, rng.randf_range(0.4, 0.7))


## A single-pitch roof centred on the kit's origin, `width` along x and
## `depth` down its fall along z, falling `fall` radians towards +z: the
## covering, edges trimmed as the covering is (drip, fascia), purlins under
## it so it reads as built from below too.
static func mono(k: BuildingKit, width: float, depth: float, fall: float, covering: String, col: Color, trim_col := Color(0.3, 0.24, 0.18), purlins := 2) -> void:
	var kind := BuildingMaterials.surface(covering)
	var th: float = BuildingMaterials.value(covering, "thickness", 0.04)
	var rot := Vector3(fall, 0, 0)
	var b := Basis.from_euler(rot)
	k.box(Vector3(width, th, depth), Vector3.ZERO, kind, col, rot)
	if BuildingMaterials.value(covering, "laps", 0.0) > 0.0:
		_laps(k, width, depth, b * Vector3(0, th * 0.5 + 0.004, 0), fall, float(BuildingMaterials.value(covering, "laps", 0.95)), col)
	var tk := BuildingMaterials.trim(covering)
	k.plate(Vector3(width + 0.02, 0.12 if kind == "roof_tile" else 0.05, 0.025), b * Vector3(0, -0.03, depth * 0.5 + 0.012), tk, trim_col if kind == "roof_tile" else col.darkened(0.2), Vector3.ZERO, true)
	for i in purlins:
		var z := lerpf(-depth * 0.38, depth * 0.38, float(i) / maxi(1, purlins - 1)) if purlins > 1 else 0.0
		k.box(Vector3(width - 0.1, 0.07, 0.07), b * Vector3(0, -th * 0.5 - 0.035, z), "wood_dark", Color(0.33, 0.26, 0.18), rot)


## A canopy on brackets over a door or a porch, in a kit at the wall face at
## its top edge (+z out from the wall): it falls a little to its front edge.
static func canopy(k: BuildingKit, width: float, depth: float, covering: String, col: Color, trim_col := Color(0.3, 0.24, 0.18)) -> void:
	var fall := atan2(0.22, depth)
	mono(k.at_point(Vector3(0, -0.11, depth * 0.5)), width, Vector2(depth, 0.22).length(), fall, covering, col, trim_col, 1)
	# a flashing where it meets the wall, a knee brace under each end
	k.plate(Vector3(width, 0.08, 0.04), Vector3(0, 0.02, 0.02), "steel", Color(0.4, 0.4, 0.38))
	for sx: float in [-1.0, 1.0]:
		var x := sx * (width * 0.5 - 0.12)
		k.beam(Vector3(x, -0.6, 0.02), Vector3(x, -0.2, depth * 0.8), 0.06, 0.06, "wood_dark", trim_col)


## How high the sheet of a run of north lights (as `sawtooth` lays them,
## centred on x = 0) stands over the roof under it at `x`: up each tooth's
## slope, nothing in the valleys between.
static func sawtooth_rise(length: float, teeth: int, rise: float, x: float) -> float:
	var p := length / teeth
	var sl := p * 0.78
	var u := fposmod(x + length * 0.5, p)
	if x < -length * 0.5 or x > length * 0.5 or u > sl:
		return 0.0
	return rise * u / sl


## A run of north lights over a roof whose top is at the kit's origin, `L`
## along x and `W` across: each tooth a sheeted slope up to a glazed upright
## face, triangular ends, a valley gutter between teeth.
static func sawtooth(k: BuildingKit, span: float, width: float, teeth: int, rise: float, covering: String, col: Color, frame_col := Color(0.3, 0.32, 0.3), lit := false) -> void:
	var p := span / teeth
	var sl := p * 0.78
	var kind := BuildingMaterials.surface(covering)
	var ang := atan2(rise, sl)
	for i in teeth:
		var x0 := -span * 0.5 + i * p
		var ln := Vector2(sl, rise).length()
		k.box(Vector3(ln, 0.04, width), Vector3(x0 + sl * 0.5, rise * 0.5 + 0.02, 0), kind, col, Vector3(0, 0, ang))
		if BuildingMaterials.value(covering, "laps", 0.0) > 0.0:
			for j in int(width / 0.95):
				var z := -width * 0.5 + (j + 1) * width / (int(width / 0.95) + 1)
				k.plate(Vector3(ln, 0.012, 0.03), Vector3(x0 + sl * 0.5 - sin(ang) * 0.025, rise * 0.5 + 0.02 + cos(ang) * 0.025, z), "plain_dark", col.darkened(0.3), Vector3(0, 0, ang))
		var tri := PackedVector2Array([Vector2(0, 0), Vector2(sl, 0), Vector2(sl, rise)])
		for e: float in [-1.0, 1.0]:
			k.part(BuildingKit.extrusion("tooth|%.2f|%.2f" % [sl, rise], tri, 0.06), kind, Transform3D(Basis.IDENTITY, Vector3(x0, 0, e * (width * 0.5 - 0.03))), col.darkened(0.08))
		# the glazed face, its bars and rails
		var gx := x0 + sl
		k.plate(Vector3(0.012, rise - 0.08, width - 0.1), Vector3(gx + 0.01, rise * 0.5, 0), "window_lit" if lit else "glass", BuildingOpenings.GLASS)
		k.part(BuildingKit.shape("northlight|%.2f|%.2f" % [rise, width], func() -> Array:
			var out: Array = []
			for sy: float in [0.03, rise - 0.03]:
				out.append(BuildingKit.piece(Vector3(0.07, 0.06, width), Vector3(0, sy, 0)))
			var bars := maxi(2, int(width / 1.1))
			for j in bars + 1:
				out.append(BuildingKit.piece(Vector3(0.05, rise - 0.08, 0.04), Vector3(0, rise * 0.5, -width * 0.5 + 0.05 + j * (width - 0.1) / bars)))
			return out), "metal_dark", Transform3D(Basis.IDENTITY, Vector3(gx + 0.02, 0, 0)), frame_col)
		if i < teeth - 1:
			k.plate(Vector3(p - sl, 0.06, width), Vector3(gx + (p - sl) * 0.5, 0.03, 0), "steel", col.darkened(0.25))
