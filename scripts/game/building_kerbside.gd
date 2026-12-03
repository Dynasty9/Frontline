class_name BuildingKerbside
extends RefCounted
## What stands at the kerb: street lamps (a town's steel columns, a village's
## lamp on a wooden pole, the square's lanterns), hydrants, stop signs, a
## farm's mailbox on its post, the electricity board's cabinet. Each in a kit
## at its foot; a lamp's arm reaches along +x, a sign or a cabinet faces -z.
## Their lenses glow from Decor (its _lens), where the lamp heads hang.

const COLUMN := Color(0.3, 0.32, 0.32)
const HERITAGE := Color(0.12, 0.16, 0.13)


## A town's street lamp: a steel column (a base with its service door, tapered
## up 6 m), an outreach arm sweeping up and out, the lantern at its end, its
## underside (the glow, 6.05 m up and 1.44 m out) a flat lens.
static func column(k: BuildingKit) -> void:
	k.cyl(0.17, 0.2, 0.9, Vector3(0, 0.45, 0), "metal_dark", COLUMN.darkened(0.1), Vector3.ZERO, 12)
	k.box(Vector3(0.14, 0.34, 0.02), Vector3(0, 0.5, -0.18), "metal_dark", COLUMN.darkened(0.2), Vector3.ZERO, false)
	k.cyl(0.19, 0.19, 0.04, Vector3(0, 0.92, 0), "metal_dark", COLUMN, Vector3.ZERO, 12, false)
	k.cyl(0.055, 0.1, 5.3, Vector3(0, 0.9 + 2.65, 0), "metal_dark", COLUMN, Vector3.ZERO, 10)
	# the arm: up out of the column's top, curving out to the lantern
	var prev := Vector3(0, 6.15, 0)
	for i in 6:
		var t := (i + 1) / 6.0
		var p := Vector3(1.2 * t, 6.15 + 0.2 * sin(t * PI * 0.5), 0)
		k.rod(prev, p, 0.04, "metal_dark", COLUMN, 8)
		prev = p
	# The socket drops into the cast head; the lens stays at its lighting anchor.
	k.rod(prev, Vector3(1.2, 6.21, 0), 0.04, "metal_dark", COLUMN, 8)
	# the lantern: a cast head, its lens under it
	k.part(Res.sphere(0.5, 10), "metal_dark", Transform3D(Basis.from_scale(Vector3(0.7, 0.18, 0.32)), Vector3(1.44, 6.17, 0)), COLUMN.lightened(0.05))
	k.box(Vector3(0.56, 0.05, 0.27), Vector3(1.44, 6.09, 0), "metal_dark", COLUMN.darkened(0.15), Vector3.ZERO, false)


## A village's lamp on its wooden pole: the pole, a steel bracket out from it,
## an enamelled shade over the bulb (its underside 5.33 m up, 1.0 m out).
static func pole_lamp(k: BuildingKit) -> void:
	k.cyl(0.085, 0.12, 6.0, Vector3(0, 3.0, 0), "wood_dark", Color(0.3, 0.24, 0.17), Vector3.ZERO, 8)
	k.rod(Vector3(0, 5.75, 0), Vector3(0.95, 5.75, 0), 0.025, "metal_dark", Color(0.2, 0.22, 0.21), 6)
	k.rod(Vector3(0, 5.3, 0), Vector3(0.6, 5.73, 0), 0.02, "metal_dark", Color(0.2, 0.22, 0.21), 6, false)
	k.cyl(0.03, 0.03, 0.18, Vector3(0.98, 5.65, 0), "metal_dark", Color(0.2, 0.22, 0.21), Vector3.ZERO, 6, false)
	k.cyl(0.06, 0.3, 0.16, Vector3(1.0, 5.47, 0), "paint", Color(0.22, 0.32, 0.25), Vector3.ZERO, 14)
	k.cyl(0.31, 0.31, 0.02, Vector3(1.0, 5.38, 0), "paint", Color(0.9, 0.9, 0.86), Vector3.ZERO, 14, false)


## A heritage lantern on the square: a cast base with its mouldings, a fluted
## column, the ladder bar under the lantern, the lantern (its glass, the
## glow, about 4.4 m up), its roof and finial.
static func lantern_post(k: BuildingKit) -> void:
	var c := HERITAGE
	k.cyl(0.2, 0.24, 0.12, Vector3(0, 0.06, 0), "metal_dark", c, Vector3.ZERO, 12)
	k.cyl(0.14, 0.2, 0.55, Vector3(0, 0.395, 0), "metal_dark", c, Vector3.ZERO, 12)
	k.cyl(0.17, 0.17, 0.06, Vector3(0, 0.7, 0), "metal_dark", c.lightened(0.05), Vector3.ZERO, 12, false)
	k.cyl(0.055, 0.075, 3.0, Vector3(0, 0.7 + 1.5, 0), "metal_dark", c, Vector3.ZERO, 10)
	for i in 8:
		var a := TAU * i / 8.0
		k.box(Vector3(0.012, 2.6, 0.012), Vector3(cos(a) * 0.07, 1.95, sin(a) * 0.07), "metal_dark", c.lightened(0.08), Vector3.ZERO, false)
	k.cyl(0.11, 0.08, 0.14, Vector3(0, 3.77, 0), "metal_dark", c, Vector3.ZERO, 10)
	k.rod(Vector3(-0.32, 3.9, 0), Vector3(0.32, 3.9, 0), 0.018, "metal_dark", c, 6, false)
	# the lantern: four glazed sides between its frame, its roof and finial
	k.cyl(0.16, 0.12, 0.08, Vector3(0, 4.0, 0), "metal_dark", c, Vector3(0, PI * 0.25, 0), 4)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(0.025, 0.5, 0.025), Vector3(sx * 0.15, 4.3, sz * 0.15), "metal_dark", c, Vector3.ZERO, false)
	k.cyl(0.0, 0.24, 0.22, Vector3(0, 4.66, 0), "metal_dark", c, Vector3(0, PI * 0.25, 0), 4)
	k.cyl(0.25, 0.25, 0.03, Vector3(0, 4.56, 0), "metal_dark", c.lightened(0.05), Vector3(0, PI * 0.25, 0), 4, false)
	k.part(Res.sphere(0.05, 6), "metal_dark", Transform3D(Basis.IDENTITY, Vector3(0, 4.83, 0)), c)


## A pillar hydrant: its flange on the pavement, the barrel, the bonnet
## with its operating nut, two hose outlets with their caps on chains.
static func hydrant(k: BuildingKit, col := Color(0.7, 0.12, 0.08)) -> void:
	k.cyl(0.17, 0.17, 0.05, Vector3(0, 0.025, 0), "paint", col.darkened(0.2), Vector3.ZERO, 12)
	for i in 6:
		var a := TAU * i / 6.0
		k.cyl(0.02, 0.02, 0.03, Vector3(cos(a) * 0.14, 0.06, sin(a) * 0.14), "metal_dark", Color(0.2, 0.2, 0.2), Vector3.ZERO, 6, false)
	k.cyl(0.11, 0.12, 0.55, Vector3(0, 0.33, 0), "paint", col, Vector3.ZERO, 12)
	k.cyl(0.14, 0.14, 0.05, Vector3(0, 0.6, 0), "paint", col.darkened(0.08), Vector3.ZERO, 12, false)
	k.part(Res.sphere(0.12, 10), "paint", Transform3D(Basis.from_scale(Vector3(1.0, 0.7, 1.0)), Vector3(0, 0.64, 0)), col)
	k.cyl(0.03, 0.03, 0.06, Vector3(0, 0.74, 0), "metal_dark", Color(0.3, 0.3, 0.3), Vector3(0, PI * 0.2, 0), 5, false)
	for sx: float in [-1.0, 1.0]:
		k.cyl(0.045, 0.045, 0.1, Vector3(sx * 0.15, 0.42, 0), "paint", col, Vector3(0, 0, PI * 0.5), 10, false)
		k.cyl(0.055, 0.055, 0.04, Vector3(sx * 0.21, 0.42, 0), "metal_dark", Color(0.62, 0.55, 0.32), Vector3(0, 0, PI * 0.5), 6, false)
		k.rod(Vector3(sx * 0.21, 0.4, 0.03), Vector3(sx * 0.1, 0.5, 0.06), 0.005, "steel", Color(0.55, 0.55, 0.55), 3, false)


## Where the sign's face is: its middle's height, its half-width across the
## flats (a 750 mm sign), the white border's width, and where the sheeting's
## face lies (z: the sign stands off the post towards -z).
const STOP_Y := 2.15
const STOP_HALF := 0.375
const STOP_BORDER := 0.025
const STOP_FACE := -0.062
## The blank's corners, rounded as the press cuts them, and how deep its
## edge is folded back to stiffen the sheet.
const STOP_CORNER := 0.04
const STOP_RIM := 0.022
## The legend's cap height: a third of the sign across its flats, as on a
## real one (250 mm letters on a 750 mm sign).
const STOP_CAP := 0.25
## A sign's white sheeting: a retroreflective film is a shade greyer than
## white paint (it hands much of the light back to the lamps that lit it) and
## its acrylic has gone a little warm with the years; the sign's red a deep
## one before the sun gets at it.
const SHEETING := Color(0.87, 0.86, 0.8)
const SIGN_RED := Color(0.64, 0.1, 0.1)
const GALV := Color(0.56, 0.57, 0.56)


## A stop sign on its post, as a highways crew puts one up: a galvanised
## tube set in the pavement (a collar of concrete round its foot, a cap on
## its top), the aluminium blank clamped to it on two rails across its back,
## its edge folded back and its corners rounded. The face is reflective
## sheeting, not paint (no chips through to bare metal): the white over the
## whole face, the red octagon inside its border level with it, and STOP. No
## two stand quite alike: the post a degree or so out of plumb, the sign
## turned a little on it where the clamps have been knocked, and now and then
## a scratch across the red or what's left of a sticker someone peeled off.
static func stop_sign(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	k.cyl(0.062, 0.07, 0.024, Vector3(0, 0.012, 0), "concrete", Color(0.5, 0.49, 0.46), Vector3.ZERO, 10, false)
	var post := k.at_point(Vector3.ZERO, Vector3(rng.randf_range(-0.006, 0.006), 0.0, rng.randf_range(-0.018, 0.018)))
	post.cyl(0.035, 0.035, 2.45, Vector3(0, 1.225, 0), "sign_post", GALV, Vector3.ZERO, 10)
	# (the post's cap, sloped to shed the rain and lipped over the tube)
	post.cyl(0.026, 0.039, 0.02, Vector3(0, 2.46, 0), "sign_post", GALV.darkened(0.25), Vector3.ZERO, 10, false)
	var sk := post.at_point(Vector3.ZERO, Vector3(0.0, rng.randf_range(-0.05, 0.05), 0.0))
	var at := Transform3D(Basis.IDENTITY, Vector3(0, STOP_Y, STOP_FACE))
	sk.part(stop_blank(), "aluminium", at, GALV)
	var red: PackedVector2Array = _octagon(STOP_HALF - STOP_BORDER, STOP_CORNER - STOP_BORDER)[0]
	_dirty_border(sk, "stop", _octagon(STOP_HALF, STOP_CORNER), red, 0.016, at)
	sk.part(_octagon_mesh(STOP_HALF - STOP_BORDER, STOP_CORNER - STOP_BORDER, 0.0), "sheeting", at, SIGN_RED)
	# The legend lies 3 mm proud of the red: flat, as printed, and far enough
	# off it that the depth buffer keeps the two apart at the battle camera's
	# distance (no shadow of its own: one 3 mm off the face would be acne).
	sk.part(stop_letters(), "sheeting", Transform3D(Basis.IDENTITY, Vector3(0, STOP_Y, STOP_FACE - 0.003)), SHEETING, false)
	# Wear on the red, on some signs: scratches where something dragged across
	# it (the film cut through to the bare aluminium), and what's left of a
	# sticker someone peeled off (a torn scrap of paper in a ring of its glue,
	# gone grey with the dirt it caught), all level with the legend and clear
	# of it (in the red above or below the word, where nothing else lies).
	var stuck := rng.randf() < 0.3
	if stuck:
		# (up in one of the red's top corners, where a hand reaches across)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var where := Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.35, 0.35)), Vector3(side * rng.randf_range(0.15, 0.18), STOP_Y + 0.19, STOP_FACE - 0.003))
		sk.part(_sticker(), "sheeting", where, Color(0.86, 0.84, 0.76), false)
		sk.part(_sticker_glue(), "sheeting", where, Color(0.44, 0.4, 0.37), false)
	if rng.randf() < 0.45:
		# (below the word where the sticker's above it: the two never overlap)
		var band := -1.0 if stuck or rng.randf() < 0.6 else 1.0
		sk.part(_scratches(rng.randi_range(0, 2)), "aluminium", Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.25, 0.25)), Vector3(rng.randf_range(-0.07, 0.07), STOP_Y + band * 0.22, STOP_FACE - 0.003)), Color(0.6, 0.6, 0.6), false)
	# the maker's label on the back: the order, the sheeting's class, the year
	sk.plate(Vector3(0.08, 0.05, 0.002), Vector3(-0.16, STOP_Y - 0.25, STOP_FACE + 0.003), "plain", Color(0.66, 0.65, 0.6))
	sk.part(_label_print(), "plain_dark", Transform3D(Basis.IDENTITY, Vector3(-0.16, STOP_Y - 0.25, STOP_FACE + 0.0055)), Color(0.12, 0.12, 0.13), false)
	# Two rails across the back, and on each a clamp round the post.
	for y: float in [STOP_Y - 0.17, STOP_Y + 0.17]:
		_rail_and_clamp(sk, Vector3(0, y, STOP_FACE + 0.002), 0.52, 0.035)


## A rail across a sign's back (its sheet's back on `at`, the post's axis
## straight behind it on z = 0) and the clamp on it: the rail a galvanised
## channel `length` long, its two lips standing out either side of the slot;
## the clamp a saddle in the slot and a bar across the back of the post
## (`post_r`), drawn together by two bolts either side of the post, their nuts
## on the bar with the threads standing out past them. Each one cached mesh,
## shared by every sign.
static func _rail_and_clamp(k: BuildingKit, at: Vector3, length: float, post_r: float) -> void:
	var xf := Transform3D(Basis.IDENTITY, at)
	k.part(BuildingKit.shape("sign_rail|%.3f" % length, func() -> Array:
		return [BuildingKit.piece(Vector3(length, 0.036, 0.01), Vector3(0, 0, 0.005)),
			BuildingKit.piece(Vector3(length, 0.01, 0.008), Vector3(0, -0.013, 0.014)),
			BuildingKit.piece(Vector3(length, 0.01, 0.008), Vector3(0, 0.013, 0.014))]), "sign_post", xf, GALV.darkened(0.3))
	var behind := -at.z
	k.part(BuildingKit.shape("sign_clamp|%.3f|%.3f" % [post_r, behind], func() -> Array:
		var bolt_x := post_r + 0.012
		var bar := behind + post_r + 0.003
		var nut := PackedVector2Array()
		for i in 6:
			nut.append(Vector2(cos(TAU * i / 6.0), sin(TAU * i / 6.0)) * 0.0085)
		var parts: Array = [BuildingKit.piece(Vector3(2.0 * bolt_x + 0.032, 0.04, 0.006), Vector3(0, 0, 0.021)),
			BuildingKit.piece(Vector3(2.0 * bolt_x + 0.032, 0.034, 0.006), Vector3(0, 0, bar))]
		for x: float in [-bolt_x, bolt_x]:
			parts.append([_rod(PackedVector3Array([Vector3(x, 0, 0.024), Vector3(x, 0, bar + 0.02)]), 0.0045), Transform3D.IDENTITY])
			parts.append([BuildingKit.extrusion("sign_nut", nut, 0.009), Transform3D(Basis.IDENTITY, Vector3(x, 0, bar + 0.0075))])
		return parts), "sign_post", xf, GALV.darkened(0.2))


## A sign's white along its edge (`outline`: points and the ways out from
## them) round `inner` (what it borders, point for point; empty: the white
## fills it), with the road's dirt along its lower edges in two bands, the
## outer the darker: `dirt` wide along the bottom, tapering away by three
## tenths of the way up the sides, as spray and the rain running off leave
## it. Three cached meshes a sign (`key`), placed by `at`, level with each
## other.
static func _dirty_border(k: BuildingKit, key: String, outline: Array, inner: PackedVector2Array, dirt: float, at: Transform3D) -> void:
	var pts: PackedVector2Array = outline[0]
	var outs: PackedVector2Array = outline[1]
	var lo := INF
	var hi := -INF
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var mid := PackedVector2Array()
	var edge := PackedVector2Array()
	for i in pts.size():
		var t := clampf((lo + (hi - lo) * 0.3 - pts[i].y) / ((hi - lo) * 0.26), 0.0, 1.0)
		var w := dirt * t * t * (3.0 - 2.0 * t)
		mid.append(pts[i] - outs[i] * w * 0.45)
		edge.append(pts[i] - outs[i] * w)
	k.part(BuildingKit.shape("sign_white|" + key, func() -> Array: return [[_sheet(edge, inner), Transform3D.IDENTITY]]), "sheeting", at, SHEETING)
	k.part(BuildingKit.shape("sign_dirt|" + key, func() -> Array: return [[_sheet(pts, mid), Transform3D.IDENTITY]]), "sheeting", at, SHEETING * Color(0.66, 0.64, 0.6))
	k.part(BuildingKit.shape("sign_grime|" + key, func() -> Array: return [[_sheet(mid, edge), Transform3D.IDENTITY]]), "sheeting", at, SHEETING * Color(0.82, 0.8, 0.76))


## (a round bar `r` thick along `points`, four-sided but shaded round, its
## ends open: a bolt's are in its saddle and stand out past its nut)
static func _rod(points: PackedVector3Array, r: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var rings: Array = []
	for i in points.size():
		var t := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := t.cross(Vector3.UP).normalized()
		rings.append([Vector3.UP, side, Vector3.DOWN, -side])
	for i in points.size() - 1:
		for s in 4:
			var s2 := (s + 1) % 4
			var a0: Vector3 = rings[i][s]
			var a1: Vector3 = rings[i][s2]
			var b0: Vector3 = rings[i + 1][s]
			var b1: Vector3 = rings[i + 1][s2]
			_quad(v, n, [points[i] + a0 * r, points[i + 1] + b0 * r, points[i + 1] + b1 * r, points[i] + a1 * r], [a0, b0, b1, a1])
	return BuildingKit._commit(v, n)


## The outline of a sign's octagon `half` across its flats (on x and y),
## its corners rounded to `corner`, anticlockwise from the right-hand flat;
## each point with the way out from it (a corner's points round its arc).
static func _octagon(half: float, corner: float) -> Array:
	var pts := PackedVector2Array()
	var outs := PackedVector2Array()
	var reach := (half - corner) / cos(PI / 8.0)
	for i in 8:
		var mid := (i + 0.5) * PI / 4.0
		var c := Vector2(cos(mid), sin(mid)) * reach
		for s in 3:
			var a := i * PI / 4.0 + s * PI / 8.0
			var out := Vector2(cos(a), sin(a))
			pts.append(c + out * corner)
			outs.append(out)
	return [pts, outs]


## The outline of a rectangular sign `half` across (x, y), its corners
## rounded to `corner`, as _octagon gives it (anticlockwise from the right).
static func _panel(half: Vector2, corner: float) -> Array:
	var pts := PackedVector2Array()
	var outs := PackedVector2Array()
	var inner := half - Vector2(corner, corner)
	for i in 4:
		var c := Vector2(inner.x if i == 0 or i == 3 else -inner.x, inner.y if i < 2 else -inner.y)
		for s in 3:
			var a := i * PI * 0.5 + s * PI * 0.25
			var out := Vector2(cos(a), sin(a))
			pts.append(c + out * corner)
			outs.append(out)
	return [pts, outs]


## A sign's sheeting, flat and facing -z on z = 0: the octagon `half`
## across its flats with corners of `corner`, or with `ring` > 0 only the
## border that wide round its edge. One cached mesh a size.
static func _octagon_mesh(half: float, corner: float, ring: float) -> ArrayMesh:
	return BuildingKit.shape("sign_octagon|%.3f|%.3f|%.3f" % [half, corner, ring], func() -> Array:
		return [[_sheet(_octagon(half, corner)[0], _octagon(half - ring, corner - ring)[0] if ring > 0.0 else PackedVector2Array()), Transform3D.IDENTITY]])


## A rectangular sign's sheeting, as _octagon_mesh: the panel `half` across
## with corners of `corner`, or only a border `ring` wide round its edge.
static func _panel_mesh(half: Vector2, corner: float, ring: float) -> ArrayMesh:
	return BuildingKit.shape("sign_panel|%.3f|%.3f|%.3f|%.3f" % [half.x, half.y, corner, ring], func() -> Array:
		return [[_sheet(_panel(half, corner)[0], _panel(half - Vector2(ring, ring), corner - ring)[0] if ring > 0.0 else PackedVector2Array()), Transform3D.IDENTITY]])


## (a flat sheet facing -z: the outline filled, or with `inner` the band
## between the two; the inner outline is the smaller one point for point, so
## what fills it meets the band exactly, with no crack to see through)
static func _sheet(pts: PackedVector2Array, inner: PackedVector2Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var count := pts.size()
	for i in count:
		var j := (i + 1) % count
		var a := Vector3(pts[i].x, pts[i].y, 0.0)
		var b := Vector3(pts[j].x, pts[j].y, 0.0)
		if not inner.is_empty():
			# (a band that narrows to nothing has no triangles there)
			if pts[i].is_equal_approx(inner[i]) and pts[j].is_equal_approx(inner[j]):
				continue
			var ai := Vector3(inner[i].x, inner[i].y, 0.0)
			var bi := Vector3(inner[j].x, inner[j].y, 0.0)
			BuildingKit._tri(v, n, a, b, bi, Vector3.FORWARD)
			BuildingKit._tri(v, n, a, bi, ai, Vector3.FORWARD)
		else:
			BuildingKit._tri(v, n, Vector3.ZERO, a, b, Vector3.FORWARD)
	return BuildingKit._commit(v, n)


## The stop sign's aluminium blank behind the sheeting (see _blank).
static func stop_blank() -> ArrayMesh:
	return BuildingKit.shape("stop_blank", func() -> Array:
		return [[_blank(_octagon(STOP_HALF, STOP_CORNER), _octagon(STOP_HALF - 0.006, STOP_CORNER - 0.006)[0]), Transform3D.IDENTITY]])


## A rectangular sign's blank `half` across with corners of `corner`.
static func panel_blank(half: Vector2, corner: float) -> ArrayMesh:
	return BuildingKit.shape("sign_panel_blank|%.3f|%.3f|%.3f" % [half.x, half.y, corner], func() -> Array:
		return [[_blank(_panel(half, corner), _panel(half - Vector2(0.006, 0.006), corner - 0.006)[0]), Transform3D.IDENTITY]])


## (the aluminium blank behind a sign's sheeting along `outline` (its face on
## z = 0, facing -z): its edge folded back STOP_RIM all round and turned in at
## the back to `inset` (the lip that catches the light behind a sign), shaded
## round its corners, and the back of the sheet within)
static func _blank(outline: Array, inset: PackedVector2Array) -> ArrayMesh:
	var pts: PackedVector2Array = outline[0]
	var outs: PackedVector2Array = outline[1]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var count := pts.size()
	var back := 0.002
	for i in count:
		var j := (i + 1) % count
		var na := Vector3(outs[i].x, outs[i].y, 0.0)
		var nb := Vector3(outs[j].x, outs[j].y, 0.0)
		var a0 := Vector3(pts[i].x, pts[i].y, 0.0)
		var b0 := Vector3(pts[j].x, pts[j].y, 0.0)
		var a1 := a0 + Vector3(0, 0, STOP_RIM)
		var b1 := b0 + Vector3(0, 0, STOP_RIM)
		var ai := Vector3(inset[i].x, inset[i].y, STOP_RIM)
		var bi := Vector3(inset[j].x, inset[j].y, STOP_RIM)
		_quad(v, n, [a0, b0, b1, a1], [na, nb, nb, na])
		_quad(v, n, [a1, b1, bi, ai], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		_quad(v, n, [ai, bi, Vector3(bi.x, bi.y, back), Vector3(ai.x, ai.y, back)], [-na, -nb, -nb, -na])
		BuildingKit._tri(v, n, Vector3(0, 0, back), Vector3(ai.x, ai.y, back), Vector3(bi.x, bi.y, back), Vector3.BACK)
	return BuildingKit._commit(v, n)


## (a quad into v, n with a normal at each corner, wound to face the way
## they point)
static func _quad(v: PackedVector3Array, n: PackedVector3Array, p: Array, pn: Array) -> void:
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector3 = p[t[0]]
		var b: Vector3 = p[t[1]]
		var c: Vector3 = p[t[2]]
		var facing: Vector3 = pn[t[0]] + pn[t[1]] + pn[t[2]]
		if (b - a).cross(c - a).dot(facing) > 0.0:
			v.append_array([a, c, b])
			n.append_array([pn[t[0]], pn[t[2]], pn[t[1]]])
		else:
			v.append_array([a, b, c])
			n.append_array([pn[t[0]], pn[t[1]], pn[t[2]]])


## Scratches through a sign's film (one of three sets): three or four short
## gouges in no one direction, each a few jagged runs that wander and thin
## out, as grit under a branch or a ladder's foot cuts them. Flat, facing -z,
## around the origin.
static func _scratches(which: int) -> ArrayMesh:
	return BuildingKit.shape("sign_scratches|%d" % which, func() -> Array:
		var r := RandomNumberGenerator.new()
		r.seed = 7331 + which
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		for s in 3 + which % 2:
			var p := Vector2(r.randf_range(-0.06, 0.05), r.randf_range(-0.025, 0.025))
			var heading := r.randf_range(-1.1, 1.1) + (PI if r.randf() < 0.5 else 0.0)
			var width := r.randf_range(0.0011, 0.0019)
			for run in r.randi_range(2, 4):
				heading += r.randf_range(-0.45, 0.45)
				var q := p + Vector2(cos(heading), sin(heading)) * r.randf_range(0.006, 0.02)
				_ribbon(PackedVector2Array([p, q]), width, false, v, n)
				p = q
				width *= r.randf_range(0.6, 0.95)
		return [[BuildingKit._commit(v, n), Transform3D.IDENTITY]])


## What's left of a sticker someone peeled off a sign: a torn scrap of paper
## a few centimetres across (its outline; flat, facing -z, around the origin).
static func _sticker_outline() -> PackedVector2Array:
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var rim := PackedVector2Array()
	for i in 23:
		var a := TAU * i / 23.0
		# (torn: ragged all round, bitten into here and there, and off to one
		# side of where the sticker was, where the rest tore away)
		var bite := r.randf_range(0.5, 0.72) if i % 5 == 2 else r.randf_range(0.8, 1.0)
		rim.append(Vector2(0.008, -0.003) + Vector2(cos(a) * 0.03, sin(a) * 0.021) * bite)
	return rim


## (the scrap of paper)
static func _sticker() -> ArrayMesh:
	return BuildingKit.shape("sign_sticker", func() -> Array:
		return [[_sheet(_sticker_outline(), PackedVector2Array()), Transform3D.IDENTITY]])


## (the ring of its glue round the scrap, out to where the sticker's edge
## was: level with the paper and meeting it point for point)
static func _sticker_glue() -> ArrayMesh:
	return BuildingKit.shape("sign_sticker_glue", func() -> Array:
		var inner := _sticker_outline()
		var outer := PackedVector2Array()
		for i in inner.size():
			var a := TAU * i / inner.size()
			outer.append(Vector2(cos(a) * 0.042, sin(a) * 0.029) * (0.94 + 0.06 * sin(a * 3.0 + 1.0)))
		return [[_sheet(outer, inner), Transform3D.IDENTITY]])


## The print on a sign maker's label (facing +z, the sign's back, around the
## origin, on an 80 by 50 mm label): the maker's name in a bold line, the
## order number, the sheeting's class and the year in small type, as runs of
## short bars, no longer readable from arm's length.
static func _label_print() -> ArrayMesh:
	return BuildingKit.shape("sign_label_print", func() -> Array:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var lines := [[0.016, 0.0045, [0.034, 0.012]], [0.003, 0.0028, [0.012, 0.018, 0.01]], [-0.006, 0.0028, [0.02, 0.008, 0.016]], [-0.015, 0.0028, [0.009, 0.014]]]
		for line: Array in lines:
			var x := -0.032
			for w: float in line[2]:
				var y: float = line[0]
				var h: float = line[1] * 0.5
				BuildingKit._tri(v, n, Vector3(x, y - h, 0), Vector3(x + w, y - h, 0), Vector3(x + w, y + h, 0), Vector3.BACK)
				BuildingKit._tri(v, n, Vector3(x, y - h, 0), Vector3(x + w, y + h, 0), Vector3(x, y + h, 0), Vector3.BACK)
				x += w + 0.004
		return [[BuildingKit._commit(v, n), Transform3D.IDENTITY]])


## STOP as road signs letter it, one cached mesh every sign shares.
static func stop_letters() -> ArrayMesh:
	return sign_word("STOP", STOP_CAP)


## A word as road signs letter it (of the letters _glyph draws, and spaces),
## one cached mesh a size: the highway sans (tall, upright, round-ended O,
## curved S, a P with a round bowl), its strokes about a sixth of the cap
## height `cap`, centred on the origin and facing -z. Seen from -z the word
## reads along -x. Small type takes fewer steps round its curves.
static func sign_word(word: String, cap: float) -> ArrayMesh:
	return BuildingKit.shape("sign_word|%s|%.3f" % [word, cap], func() -> Array:
		var stroke := 0.16
		var gap := 0.12
		var steps := 6 if cap > 0.12 else 3
		var strokes: Array = []  # [closed, centre line], in cap heights, x as read
		var x := 0.0
		for ch in word:
			if ch == " ":
				x += 0.3 - gap
				continue
			var w := _glyph(ch, stroke, x, strokes, steps)
			x += w + gap
		# (centred on the word's middle, seen from -z: what reads left to
		# right runs along -x)
		var place := Transform2D(Vector2(-cap, 0.0), Vector2(0.0, cap), Vector2((x - gap) * 0.5 * cap, -0.5 * cap))
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		for st: Array in strokes:
			_ribbon(place * (st[1] as PackedVector2Array), stroke * cap, st[0], v, n)
		return [[BuildingKit._commit(v, n), Transform3D.IDENTITY]])


## A letter's centre lines (cubic Bezier runs: a point, two controls, the
## next point...) into `out`, set at `x0`, over a cap height of 1, `steps`
## to a curve; returns its width. The proportions follow the condensed
## highway alphabet road signs are lettered in, each letter about half as
## wide as it's tall: S, T, O and P for the stop and parking signs, and the
## M, A, h, 1, 8 and dash a parking plate's hours take.
static func _glyph(ch: String, stroke: float, x0: float, out: Array, steps: int) -> float:
	var h := stroke * 0.5  # (the centre lines run half a stroke in from the edges)
	var arm := 0.5523  # (a quarter ellipse's control arm, as a fraction of its radius)
	var o := Vector2(x0, 0.0)
	match ch:
		"S":
			# one run: the upper terminal, over the top, the spine across, round
			# the bottom to the lower terminal; the upper bowl a little the smaller
			out.append([false, _sample(o, [Vector2(0.415, 0.775), Vector2(0.405, 0.87), Vector2(0.345, 1.0 - h), Vector2(0.25, 1.0 - h),
				Vector2(0.15, 1.0 - h), Vector2(h, 0.865), Vector2(h, 0.735),
				Vector2(h, 0.6), Vector2(0.16, 0.555), Vector2(0.255, 0.515),
				Vector2(0.355, 0.475), Vector2(0.5 - h, 0.43), Vector2(0.5 - h, 0.28),
				Vector2(0.5 - h, 0.14), Vector2(0.355, h), Vector2(0.25, h),
				Vector2(0.145, h), Vector2(0.09, 0.125), Vector2(0.075, 0.235)], steps)])
			return 0.5
		"T":
			out.append([false, _sample(o, _line(Vector2(0.0, 1.0 - h), Vector2(0.48, 1.0 - h)), steps)])
			out.append([false, _sample(o, _line(Vector2(0.24, 0.0), Vector2(0.24, 1.0 - h)), steps)])
			return 0.48
		"O":
			# straight sides, the ends half circles: a running track
			var w := 0.52
			var r := w * 0.5 - h
			var top := 1.0 - h - r
			var bot := h + r
			var c := w * 0.5
			var pts: Array = _line(Vector2(w - h, bot), Vector2(w - h, top))
			pts.append_array([Vector2(w - h, top + arm * r), Vector2(c + arm * r, 1.0 - h), Vector2(c, 1.0 - h),
				Vector2(c - arm * r, 1.0 - h), Vector2(h, top + arm * r), Vector2(h, top)])
			pts.append_array(_line(Vector2(h, top), Vector2(h, bot)).slice(1))
			pts.append_array([Vector2(h, bot - arm * r), Vector2(c - arm * r, h), Vector2(c, h),
				Vector2(c + arm * r, h), Vector2(w - h, bot - arm * r), Vector2(w - h, bot)])
			out.append([true, _sample(o, pts, steps)])
			return w
		"P":
			# the stem, and the bowl from its top round to its foot just under
			# the middle (its ends hidden in the stem, so its corners are square)
			var w := 0.48
			var foot := 0.44
			var ry := (1.0 - h - foot) * 0.5
			var rx := 0.16
			var bx := w - h - rx
			var cy := foot + ry
			out.append([false, _sample(o, _line(Vector2(h, 0.0), Vector2(h, 1.0)), steps)])
			var pts: Array = _line(Vector2(h, 1.0 - h), Vector2(bx, 1.0 - h))
			pts.append_array([Vector2(bx + arm * rx, 1.0 - h), Vector2(w - h, cy + arm * ry), Vector2(w - h, cy),
				Vector2(w - h, cy - arm * ry), Vector2(bx + arm * rx, foot), Vector2(bx, foot)])
			pts.append_array(_line(Vector2(bx, foot), Vector2(h, foot)).slice(1))
			out.append([false, _sample(o, pts, steps)])
			return w
		"M":
			# two upright stems, the V between them meeting well above the line
			var w := 0.62
			out.append([false, _sample(o, _line(Vector2(h, 0.0), Vector2(h, 1.0)), steps)])
			out.append([false, _sample(o, _line(Vector2(w - h, 0.0), Vector2(w - h, 1.0)), steps)])
			var pts: Array = _line(Vector2(h, 0.88), Vector2(w * 0.5, 0.3))
			pts.append_array(_line(Vector2(w * 0.5, 0.3), Vector2(w - h, 0.88)).slice(1))
			out.append([false, _sample(o, pts, steps)])
			return w
		"A":
			# the two legs, flat across the top where they meet, the bar low
			var w := 0.6
			out.append([false, _sample(o, _line(Vector2(0.06, 0.0), Vector2(0.3, 0.95)), steps)])
			out.append([false, _sample(o, _line(Vector2(0.3, 0.95), Vector2(w - 0.06, 0.0)), steps)])
			out.append([false, _sample(o, _line(Vector2(0.22, 1.0 - h), Vector2(0.38, 1.0 - h)), steps)])
			out.append([false, _sample(o, _line(Vector2(0.14, 0.3), Vector2(w - 0.14, 0.3)), steps)])
			return w
		"h":
			# the stem, the shoulder over at the x-height, the leg down
			var w := 0.5
			var xh := 0.72 - h
			out.append([false, _sample(o, _line(Vector2(h, 0.0), Vector2(h, 1.0)), steps)])
			var pts: Array = [Vector2(h, 0.44), Vector2(h, 0.58), Vector2(0.15, xh), Vector2(0.27, xh),
				Vector2(0.38, xh), Vector2(w - h, 0.6), Vector2(w - h, 0.46)]
			pts.append_array(_line(Vector2(w - h, 0.46), Vector2(w - h, 0.0)).slice(1))
			out.append([false, _sample(o, pts, steps)])
			return w
		"1":
			# the stem, and its flag down to the left
			out.append([false, _sample(o, _line(Vector2(0.28, 0.0), Vector2(0.28, 1.0)), steps)])
			out.append([false, _sample(o, _line(Vector2(0.28, 1.0 - h), Vector2(0.05, 0.8)), steps)])
			return 0.4
		"8":
			# two closed bowls, the upper a little the smaller, touching at the waist
			out.append([true, _sample(o, _ellipse(Vector2(0.27, 0.29), 0.19, 0.21), steps)])
			out.append([true, _sample(o, _ellipse(Vector2(0.27, 0.72), 0.16, 0.2), steps)])
			return 0.54
		"-":
			out.append([false, _sample(o, _line(Vector2(0.04, 0.42), Vector2(0.3, 0.42)), steps)])
			return 0.34
	push_error("BuildingKerbside: no road-sign glyph for '%s'" % ch)
	return 0.0


## (an ellipse's centre line as four Bezier quarters, anticlockwise from its
## right-hand side)
static func _ellipse(c: Vector2, rx: float, ry: float) -> Array:
	var arm := 0.5523
	return [Vector2(c.x + rx, c.y), Vector2(c.x + rx, c.y + arm * ry), Vector2(c.x + arm * rx, c.y + ry), Vector2(c.x, c.y + ry),
		Vector2(c.x - arm * rx, c.y + ry), Vector2(c.x - rx, c.y + arm * ry), Vector2(c.x - rx, c.y),
		Vector2(c.x - rx, c.y - arm * ry), Vector2(c.x - arm * rx, c.y - ry), Vector2(c.x, c.y - ry),
		Vector2(c.x + arm * rx, c.y - ry), Vector2(c.x + rx, c.y - arm * ry), Vector2(c.x + rx, c.y)]


## (a straight run as a Bezier piece: its controls on the line)
static func _line(a: Vector2, b: Vector2) -> Array:
	return [a, a.lerp(b, 1.0 / 3.0), a.lerp(b, 2.0 / 3.0), b]


## (Bezier pieces into points along the centre line, moved `by`; a straight
## piece one step, a curve `steps`)
static func _sample(by: Vector2, pts: Array, steps := 8) -> PackedVector2Array:
	var out := PackedVector2Array([(pts[0] as Vector2) + by])
	for i in range(0, pts.size() - 1, 3):
		var p0: Vector2 = pts[i]
		var c0: Vector2 = pts[i + 1]
		var c1: Vector2 = pts[i + 2]
		var p1: Vector2 = pts[i + 3]
		var chord := (p1 - p0).normalized()
		var bend := maxf(absf(chord.cross(c0 - p0)), absf(chord.cross(c1 - p0)))
		var count := 1 if bend < 0.0001 else steps
		for s in range(1, count + 1):
			out.append(p0.bezier_interpolate(c0, c1, p1, float(s) / count) + by)
	return out


## A flat stroke `width` wide along `line` in the z = 0 plane, facing -z:
## mitred where it bends, so it keeps its width round a curve, and cut
## square at its ends unless it's `closed`.
static func _ribbon(line: PackedVector2Array, width: float, closed: bool, v: PackedVector3Array, n: PackedVector3Array) -> void:
	var count := line.size()
	if closed and line[0].is_equal_approx(line[count - 1]):
		count -= 1
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in count:
		var prev: Vector2 = line[(i - 1 + count) % count] if closed or i > 0 else line[0]
		var next: Vector2 = line[(i + 1) % count] if closed or i < count - 1 else line[count - 1]
		var a: Vector2 = (line[i] - prev).normalized() if i > 0 or closed else (next - line[i]).normalized()
		var b: Vector2 = (next - line[i]).normalized() if i < count - 1 or closed else a
		var across := (a.orthogonal() + b.orthogonal()).normalized()
		var reach := width * 0.5 / maxf(across.dot(a.orthogonal()), 0.3)
		var p := line[i]
		left.append(Vector3(p.x + across.x * reach, p.y + across.y * reach, 0.0))
		right.append(Vector3(p.x - across.x * reach, p.y - across.y * reach, 0.0))
	for i in (count if closed else count - 1):
		var j := (i + 1) % count
		for tri: Array in [[left[i], left[j], right[j]], [left[i], right[j], right[i]]]:
			# (wound so the front faces -z, whichever way the line runs)
			var a3: Vector3 = tri[0]
			var b3: Vector3 = tri[1]
			var c3: Vector3 = tri[2]
			v.append_array([a3, c3, b3] if (b3 - a3).cross(c3 - a3).z < 0.0 else [a3, b3, c3])
			n.append_array([Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])


## (traffic blue, RAL 5017: a greenish blue, not a violet one)
const PARKING_BLUE := Color(0.02, 0.25, 0.42)


## The sign at the start of a run of parking bays (TownGen.kerbside), facing
## the traffic coming to it: a white P (lettered as the stop signs are) on a
## blue panel, white-bordered, and under it the plate with the hours, black on
## white inside a thin black border, both blanks made as the stop sign's is
## (rounded corners, the edge folded back) and clamped on rails to a
## galvanised post. The faces are the stop sign's sheeting.
static func parking_sign(k: BuildingKit) -> void:
	k.cyl(0.03, 0.03, 2.55, Vector3(0, 1.275, 0), "sign_post", GALV, Vector3.ZERO, 8)
	k.cyl(0.022, 0.034, 0.02, Vector3(0, 2.56, 0), "sign_post", GALV.darkened(0.25), Vector3.ZERO, 8, false)
	var face := -0.056
	var panel := Transform3D(Basis.IDENTITY, Vector3(0, 2.27, face))
	k.part(panel_blank(Vector2(0.23, 0.23), 0.03), "aluminium", panel, GALV)
	_dirty_border(k, "parking", _panel(Vector2(0.23, 0.23), 0.03), _panel(Vector2(0.21, 0.21), 0.01)[0], 0.012, panel)
	k.part(_panel_mesh(Vector2(0.21, 0.21), 0.01, 0.0), "sheeting", panel, PARKING_BLUE)
	# (the P 3 mm proud of the blue, as STOP is of the red)
	k.part(sign_word("P", 0.3), "sheeting", panel.translated(Vector3(0, 0, -0.003)), SHEETING, false)
	# the plate: its border printed in from the edge and the hours in two
	# lines of the same type, both 3 mm proud of the white as the P is
	var plate := Transform3D(Basis.IDENTITY, Vector3(0, 1.91, face))
	k.part(panel_blank(Vector2(0.23, 0.1), 0.02), "aluminium", plate, GALV)
	_dirty_border(k, "plate", _panel(Vector2(0.23, 0.1), 0.02), PackedVector2Array(), 0.014, plate)
	k.part(_panel_mesh(Vector2(0.222, 0.092), 0.012, 0.006), "sheeting", plate.translated(Vector3(0, 0, -0.003)), Color(0.1, 0.1, 0.11), false)
	k.part(sign_word("MO-SA", 0.06), "sheeting", plate.translated(Vector3(0, 0.042, -0.003)), Color(0.1, 0.1, 0.11), false)
	k.part(sign_word("8-18 h", 0.06), "sheeting", plate.translated(Vector3(0, -0.042, -0.003)), Color(0.1, 0.1, 0.11), false)
	for y: float in [2.15, 2.39, 1.91]:
		_rail_and_clamp(k, Vector3(0, y, face + 0.002), 0.36, 0.03)


## The pay-and-display machine by a run of parking bays (TownGen.kerbside),
## facing the street: a steel pillar on a concrete foot, its head under a
## rain hood with the little green display, the coin slot and the keys, the
## instructions plate, the ticket tray below, a blue P on top to find it by.
static func pay_station(k: BuildingKit) -> void:
	var body := Color(0.24, 0.27, 0.3)
	k.box(Vector3(0.5, 0.06, 0.38), Vector3(0, 0.03, 0), "concrete", Color(0.5, 0.5, 0.47))
	k.box(Vector3(0.38, 1.2, 0.26), Vector3(0, 0.66, 0), "paint", body)
	k.box(Vector3(0.44, 0.06, 0.34), Vector3(0, 1.29, -0.02), "paint", body.darkened(0.2))
	# the face: display, coin slot, keys, the plate of instructions, the tray
	var f := -0.131
	k.box(Vector3(0.3, 0.38, 0.006), Vector3(0, 1.0, f - 0.003), "paint", Color(0.66, 0.67, 0.66), Vector3.ZERO, false)
	k.box(Vector3(0.17, 0.07, 0.006), Vector3(-0.03, 1.12, f - 0.007), "car_paint", Color(0.16, 0.3, 0.2), Vector3.ZERO, false)
	k.box(Vector3(0.014, 0.05, 0.008), Vector3(0.1, 1.12, f - 0.008), "steel", Color(0.15, 0.15, 0.15), Vector3.ZERO, false)
	for i in 3:
		k.box(Vector3(0.03, 0.022, 0.012), Vector3(-0.07 + i * 0.05, 1.02, f - 0.008), "steel", Color(0.7, 0.7, 0.68), Vector3.ZERO, false)
	k.box(Vector3(0.22, 0.14, 0.004), Vector3(0, 0.88, f - 0.007), "car_paint", Color(0.85, 0.78, 0.3), Vector3.ZERO, false)
	k.box(Vector3(0.16, 0.06, 0.05), Vector3(0, 0.58, f - 0.02), "paint", body.darkened(0.35))
	# the P on top, both ways
	k.box(Vector3(0.024, 0.16, 0.024), Vector3(0, 1.4, 0), "steel", Color(0.5, 0.5, 0.5), Vector3.ZERO, false)
	k.box(Vector3(0.26, 0.26, 0.012), Vector3(0, 1.6, 0), "sheeting", PARKING_BLUE)
	for side: float in [0.0, PI]:
		k.at_point(Vector3(0, 1.6, 0), Vector3(0, side, 0)).part(sign_word("P", 0.18), "sheeting", Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.009)), SHEETING, false)


## A farm's mailbox on its post: the round-topped box, its door, the red
## flag at its side (up or down), the post with a brace.
static func mailbox(k: BuildingKit, col: Color, up: bool) -> void:
	k.box(Vector3(0.08, 1.0, 0.08), Vector3(0, 0.5, 0), "wood_dark", Color(0.32, 0.25, 0.17))
	k.box(Vector3(0.06, 0.04, 0.4), Vector3(0, 0.97, 0), "wood_dark", Color(0.32, 0.25, 0.17))
	k.box(Vector3(0.22, 0.16, 0.44), Vector3(0, 1.07, 0), "car_paint", col)
	k.cyl(0.11, 0.11, 0.44, Vector3(0, 1.15, 0), "car_paint", col, Vector3(PI * 0.5, 0, 0), 12)
	k.box(Vector3(0.21, 0.24, 0.02), Vector3(0, 1.09, -0.22), "car_paint", col.darkened(0.1), Vector3.ZERO, false)
	var flag := Basis(Vector3.RIGHT, 0.0 if up else PI * 0.5)
	k.part(Res.box(Vector3(0.012, 0.22, 0.03)), "paint", Transform3D(flag, Vector3(0.125, 1.1, 0.1)) * Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)), Color(0.82, 0.12, 0.08), false)
	k.part(Res.box(Vector3(0.012, 0.08, 0.1)), "paint", Transform3D(flag, Vector3(0.125, 1.1, 0.1)) * Transform3D(Basis.IDENTITY, Vector3(0, 0.19, 0.03)), Color(0.82, 0.12, 0.08), false)


## The electricity board's cabinet: green steel on a concrete plinth, double
## doors with their handle and lock, louvres low and high for its cooling, a
## danger plate, its roof overhanging.
static func cabinet(k: BuildingKit) -> void:
	var g := Color(0.3, 0.4, 0.3)
	k.box(Vector3(1.2, 0.12, 0.7), Vector3(0, 0.06, 0), "concrete", Color(0.5, 0.5, 0.48))
	k.box(Vector3(1.1, 1.3, 0.6), Vector3(0, 0.77, 0), "paint", g)
	k.box(Vector3(1.18, 0.05, 0.68), Vector3(0, 1.445, 0), "paint", g.darkened(0.12))
	k.plate(Vector3(0.012, 1.18, 0.008), Vector3(0, 0.77, -0.302), "paint", g.darkened(0.3))
	for sx: float in [-1.0, 1.0]:
		BuildingOpenings.louvre(k.at_point(Vector3(sx * 0.27, 0, -0.302), Vector3(0, PI, 0)), Vector3(0, 0.35, 0), Vector2(0.36, 0.2), g.darkened(0.2), "paint")
		BuildingOpenings.louvre(k.at_point(Vector3(sx * 0.27, 0, -0.302), Vector3(0, PI, 0)), Vector3(0, 1.22, 0), Vector2(0.36, 0.14), g.darkened(0.2), "paint")
		k.box(Vector3(0.03, 0.14, 0.03), Vector3(sx * 0.05, 0.85, -0.31), "metal_dark", Color(0.18, 0.18, 0.18), Vector3.ZERO, false)
	k.plate(Vector3(0.2, 0.15, 0.006), Vector3(0.27, 0.9, -0.305), "paint", Color(0.95, 0.8, 0.1))
	k.prism(Vector3(0.1, 0.07, 0.004), Vector3(0.27, 0.91, -0.309), "plain_dark", Color(0.05, 0.05, 0.05), Vector3(PI, 0, 0), false)
