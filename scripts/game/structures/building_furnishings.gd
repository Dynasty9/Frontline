class_name BuildingFurnishings
extends RefCounted
## What makes a house somebody's home: curtains, blinds and nets at its
## windows, a lamp by the front door, flowers in a box under a window, a TV
## aerial on the roof; and inside, painted walls with a skirting, pictures, a
## mirror, a clock, shelves of books, a radiator under each window, a rug.
## Work in a face kit (see BuildingWalls: x along the face, y up, z out of
## it); for the inside of a wall, a kit turned to face into the room.
##
## Nothing in a room may stand where a man does: Cover puts fighting positions
## half a metre off both faces of every house wall, and men walk through the
## middle of the room. So the room's things hang on the walls (above head
## height when they stand out from them) or lie flat on the floor.

## What picture frames are made of: dark oak, walnut, gilt, painted black.
const FRAMES: Array[Color] = [Color(0.3, 0.2, 0.12), Color(0.42, 0.28, 0.16), Color(0.62, 0.47, 0.22), Color(0.1, 0.09, 0.08)]
static var _canvases: Dictionary[String, ArrayMesh] = {}
const FABRICS := [Color(0.55, 0.2, 0.16), Color(0.3, 0.42, 0.3), Color(0.75, 0.68, 0.5), Color(0.28, 0.33, 0.5),
	Color(0.62, 0.45, 0.22), Color(0.42, 0.31, 0.35), Color(0.8, 0.78, 0.72)]
const NETS := Color(0.86, 0.85, 0.8)
## Inside walls: distemper and paint in the colours people chose.
const INTERIORS := [Color(0.85, 0.8, 0.66), Color(0.72, 0.78, 0.68), Color(0.7, 0.76, 0.82), Color(0.84, 0.72, 0.66),
	Color(0.88, 0.86, 0.8), Color(0.8, 0.74, 0.56)]
const BOOKS := [Color(0.36, 0.15, 0.12), Color(0.17, 0.22, 0.32), Color(0.19, 0.27, 0.2), Color(0.52, 0.44, 0.28),
	Color(0.3, 0.2, 0.14), Color(0.55, 0.52, 0.46)]


# --- windows ---------------------------------------------------------------------------

## What hangs in a window `size` with its pane plane at `fp` (the frame's
## middle): "drapes" (a pair drawn to the sides, folded), "blind" (a roller
## blind half down), "nets" (a net across the lower panes) or "" for none.
## They hang just in front of the glass (the glass is opaque, so this is how
## they show through it), behind the glazing bars.
static func curtains(k: BuildingKit, fp: Vector3, size: Vector2, style: String, col: Color) -> void:
	var w := size.x - 0.14
	var h := size.y - 0.14
	var z := fp.z + 0.01
	match style:
		"drapes":
			var cw := w * 0.24
			for sx: float in [-1.0, 1.0]:
				k.part(drape_shape(Vector2(cw, h)), "canvas", Transform3D(Basis.IDENTITY, Vector3(fp.x + sx * (w - cw) * 0.5, fp.y, z)), col)
			k.plate(Vector3(w + 0.06, 0.035, 0.03), Vector3(fp.x, fp.y + h * 0.5 - 0.02, z + 0.006), "wood_dark", Color(0.3, 0.22, 0.15))
		"blind":
			var bh := h * 0.45
			k.plate(Vector3(w, bh, 0.006), Vector3(fp.x, fp.y + (h - bh) * 0.5, z), "canvas_white", col.lightened(0.35))
			k.plate(Vector3(w, 0.03, 0.016), Vector3(fp.x, fp.y + h * 0.5 - bh, z + 0.004), "wood", Color(0.5, 0.4, 0.28))
		"nets":
			var nh := h * 0.55
			k.plate(Vector3(w, nh, 0.005), Vector3(fp.x, fp.y - (h - nh) * 0.5, z), "canvas_white", NETS)


## A curtain gathered in folds: alternate pleats stand forward and back.
static func drape_shape(size: Vector2) -> ArrayMesh:
	return BuildingKit.shape("drape|%.2f|%.2f" % [size.x, size.y], func() -> Array:
		var out: Array = []
		var folds := maxi(3, int(size.x / 0.09))
		var fw := size.x / folds
		for i in folds:
			out.append(BuildingKit.piece(Vector3(fw * 1.08, size.y, 0.008), Vector3(-size.x * 0.5 + (i + 0.5) * fw, 0, 0.007 if i % 2 == 0 else -0.003), Vector3(0, 0.35 if i % 2 == 0 else -0.35, 0)))
		return out)


## Flowers in a box on a window's sill, `w` wide, whose top is at `y`: the
## box on two brackets, greenery and blooms in it.
static func window_box(k: BuildingKit, x: float, y: float, w: float, bloom: Color, box_col := Color(0.42, 0.3, 0.2)) -> void:
	var z := 0.17
	k.box(Vector3(w, 0.16, 0.18), Vector3(x, y + 0.08, z), "wood", box_col)
	for sx: float in [-1.0, 1.0]:
		k.plate(Vector3(0.03, 0.12, 0.16), Vector3(x + sx * w * 0.36, y - 0.04, z - 0.03), "metal_dark", Color(0.18, 0.18, 0.17))
	k.part_with(Res.foliage_cards(false), Mats.leaf_cards(false), Transform3D(Basis.from_scale(Vector3(w * 0.5, 0.17, 0.12)), Vector3(x, y + 0.24, z)), Color(0.25, 0.4, 0.18), false)
	k.part_with(Res.foliage_cards(false), Mats.leaf_cards(false), Transform3D(Basis.from_scale(Vector3(w * 0.42, 0.11, 0.1)), Vector3(x, y + 0.3, z + 0.02)), bloom, false)


# --- outside ---------------------------------------------------------------------------

## A lantern on a bracket beside a door at `p` on the face: its glass lit at
## night like the windows (unless `lit` is false: the house is dark).
static func lantern(k: BuildingKit, p: Vector3, col := Color(0.12, 0.12, 0.11), lit := true) -> void:
	k.plate(Vector3(0.1, 0.16, 0.02), p + Vector3(0, 0, 0.01), "metal_dark", col)
	k.bar(p + Vector3(0, 0.03, 0.01), p + Vector3(0, 0.08, 0.2), 0.025, 0.025, "metal_dark", col, false)
	var c := p + Vector3(0, -0.04, 0.22)
	k.plate(Vector3(0.16, 0.03, 0.16), c + Vector3(0, 0.14, 0), "metal_dark", col)
	k.plate(Vector3(0.12, 0.2, 0.12), c, "window_lit" if lit else "glass", BuildingOpenings.GLASS)
	k.plate(Vector3(0.14, 0.025, 0.14), c + Vector3(0, -0.11, 0), "metal_dark", col)


## A skylight let into a roof, in a kit lying on the slope: its frame and
## the glass (lit by night when there's a lamp on under it).
static func skylight(k: BuildingKit, lit := true) -> void:
	k.part(BuildingKit.shape("skylight", func() -> Array:
		var out: Array = []
		for sx: float in [-1.0, 1.0]:
			out.append(BuildingKit.piece(Vector3(0.06, 0.07, 0.9), Vector3(sx * 0.33, 0.035, 0)))
		for sz: float in [-1.0, 1.0]:
			out.append(BuildingKit.piece(Vector3(0.72, 0.07, 0.06), Vector3(0, 0.035, sz * 0.42)))
		return out), "metal_dark", Transform3D.IDENTITY, Color(0.22, 0.23, 0.22))
	k.plate(Vector3(0.6, 0.012, 0.78), Vector3(0, 0.06, 0), "window_lit" if lit else "glass", BuildingOpenings.GLASS)


## A TV aerial at `base` (on a chimney's side or the ridge): its pole and a
## Yagi aimed along `yaw` to the transmitter.
static func aerial(k: BuildingKit, base: Vector3, h := 1.6, yaw := 0.0) -> void:
	k.cyl(0.018, 0.022, h, base + Vector3(0, h * 0.5, 0), "steel", Color(0.55, 0.56, 0.55), Vector3.ZERO, 6, false)
	k.part(BuildingKit.shape("yagi", func() -> Array:
		var out: Array = [BuildingKit.piece(Vector3(1.1, 0.02, 0.02), Vector3(0.25, 0, 0))]
		for i in 7:
			var span := 0.5 - i * 0.04
			out.append(BuildingKit.piece(Vector3(0.012, 0.012, span), Vector3(-0.2 + i * 0.15, 0, 0)))
		out.append(BuildingKit.piece(Vector3(0.04, 0.05, 0.05), Vector3(-0.18, -0.02, 0)))
		return out), "steel", Mats.place(base + Vector3(0, h - 0.05, 0), Vector3(0, yaw, 0)), Color(0.6, 0.61, 0.6), false)


# --- inside ----------------------------------------------------------------------------

## The inside of a wall `length` wide and `height` tall: its paint, round the
## openings in `gaps`, and a skirting board along its foot.
static func lining(k: BuildingKit, length: float, height: float, gaps: Array, paint: Color, surface := "plaster") -> void:
	# (and back into the openings as far as their frames, over the brick)
	for g: Rect2 in gaps:
		# (a door's frame stands further out than a window's)
		var deep := 0.24 if g.position.y > 0.1 else 0.285
		for sx: float in [-1.0, 1.0]:
			k.plate(Vector3(0.006, g.size.y, deep), Vector3(g.get_center().x + sx * (g.size.x * 0.5 - 0.003), g.get_center().y, 0.006 - deep * 0.5), surface, paint)
		k.plate(Vector3(g.size.x, 0.006, deep), Vector3(g.get_center().x, g.end.y - 0.003, 0.006 - deep * 0.5), surface, paint)
		if g.position.y > 0.1:
			# (a window's board, painted as the skirting is)
			k.plate(Vector3(g.size.x + 0.08, 0.025, deep + 0.05), Vector3(g.get_center().x, g.position.y + 0.0125, 0.03 - deep * 0.5), "room_paint", Color(0.86, 0.84, 0.78))
	for r: Rect2 in panels(Rect2(-length * 0.5, 0.0, length, height), gaps):
		k.plate(Vector3(r.size.x, r.size.y, 0.006), Vector3(r.get_center().x, r.get_center().y, 0.003), surface, paint)
	for run: Vector2 in BuildingWalls.runs(-length * 0.5, length * 0.5, 0.0, 0.1, gaps):
		if run.y - run.x > 0.05:
			k.plate(Vector3(run.y - run.x, 0.1, 0.018), Vector3((run.x + run.y) * 0.5, 0.05, 0.012), "room_paint", Color(0.86, 0.84, 0.78))


## A rectangle less the openings in it, as the rectangles left (each opening
## takes out a column: what's left of the column above and below it, and the
## strips either side).
static func panels(area: Rect2, gaps: Array) -> Array[Rect2]:
	var out: Array[Rect2] = [area]
	for g: Rect2 in gaps:
		var next: Array[Rect2] = []
		for r in out:
			var cut := r.intersection(g)
			if cut.size.x <= 0.0 or cut.size.y <= 0.0:
				next.append(r)
				continue
			if cut.position.x > r.position.x:
				next.append(Rect2(r.position.x, r.position.y, cut.position.x - r.position.x, r.size.y))
			if cut.end.x < r.end.x:
				next.append(Rect2(cut.end.x, r.position.y, r.end.x - cut.end.x, r.size.y))
			if cut.position.y > r.position.y:
				next.append(Rect2(cut.position.x, r.position.y, cut.size.x, cut.position.y - r.position.y))
			if cut.end.y < r.end.y:
				next.append(Rect2(cut.position.x, cut.end.y, cut.size.x, r.end.y - cut.end.y))
		out = next
	return out


## A radiator under a window, `w` wide, hung just off the wall: a pressed steel
## panel, fluted down its face, its grille along the top, a valve at one end
## and the pipes down into the floor.
static func radiator(k: BuildingKit, x: float, w: float) -> void:
	var at := Transform3D(Basis.IDENTITY, Vector3(x, 0, 0))
	k.part(BuildingKit.shape("radiator|%.2f" % w, func() -> Array:
		return [
			[BuildingKit.fluted(w - 0.05, 0.46, maxi(6, roundi(w / 0.075)), 0.012), Mats.place(Vector3(0, 0.44, 0.1))],
			BuildingKit.piece(Vector3(w - 0.05, 0.46, 0.05), Vector3(0, 0.44, 0.07)),
			# (the rolled edge round it, a thumb's width proud)
			BuildingKit.piece(Vector3(w, 0.035, 0.07), Vector3(0, 0.685, 0.075), Vector3.ZERO, true),
			BuildingKit.piece(Vector3(w, 0.03, 0.065), Vector3(0, 0.2, 0.075)),
			BuildingKit.piece(Vector3(0.025, 0.47, 0.065), Vector3(-w * 0.5 + 0.0125, 0.44, 0.075)),
			BuildingKit.piece(Vector3(0.025, 0.47, 0.065), Vector3(w * 0.5 - 0.0125, 0.44, 0.075)),
			[Res.cyl(0.011, 0.011, 0.24, 6), Mats.place(Vector3(-w * 0.5 - 0.035, 0.12, 0.075))],
			[Res.cyl(0.011, 0.011, 0.24, 6), Mats.place(Vector3(w * 0.5 + 0.035, 0.12, 0.075))],
			[Res.cyl(0.011, 0.011, 0.06, 6), Mats.place(Vector3(-w * 0.5 - 0.01, 0.23, 0.075), Vector3(0, 0, PI * 0.5))],
		]), "room_paint", at, Color(0.88, 0.87, 0.83), false)
	k.part(BuildingKit.shape("radiator|dark|%.2f" % w, func() -> Array:
		return [
			BuildingKit.piece(Vector3(w - 0.08, 0.002, 0.03), Vector3(0, 0.7035, 0.075)),
			[Res.cyl(0.019, 0.022, 0.06, 8), Mats.place(Vector3(w * 0.5 + 0.035, 0.27, 0.075))],
		]), "plain_dark", at, Color(0.16, 0.16, 0.16), false)


## Books side by side on a shelf, filling `size` (the run's width, its tallest
## book, how deep they are) from `p`, the middle of its foot: each its own
## height and thickness, standing a little in or out of line.
static func books(k: BuildingKit, size: Vector3, p: Vector3, col: Color, which: int) -> void:
	var n := clampi(roundi(size.x / 0.034), 2, 9)
	var mesh := BuildingKit.shape("books|%d|%d" % [n, which % 3], func() -> Array:
		var rng := RandomNumberGenerator.new()
		rng.seed = n * 31 + which % 3
		var edges: Array[float] = [-0.5]
		var wide := 0.0
		for i in n:
			wide += rng.randf_range(0.6, 1.4)
			edges.append(wide)
		var out: Array = []
		for i in n:
			var x0 := -0.5 + (edges[i] / wide if i > 0 else 0.0)
			var x1 := -0.5 + edges[i + 1] / wide
			var tall := rng.randf_range(0.78, 1.0)
			var deep := rng.randf_range(0.88, 1.0)
			out.append([BuildingKit.plain(Vector3.ONE), Mats.place(Vector3((x0 + x1) * 0.5, tall * 0.5, deep * 0.5), Vector3.ZERO, Vector3((x1 - x0) * 0.9, tall, deep))])
		return out)
	k.part(mesh, "room_paint", Mats.place(p - Vector3(0, 0, size.z * 0.5), Vector3.ZERO, size), col, false)


## Something on a plain stretch of wall: a picture or two, a mirror, a clock,
## or a shelf of books above head height; now and then nothing.
static func wall_things(k: BuildingKit, length: float) -> void:
	var r := k.rng.randf()
	if r < 0.3:
		var n := 1 if length < 2.4 or k.rng.randf() < 0.5 else 2
		for i in n:
			var x := (float(i) - (n - 1) * 0.5) * 0.9 + k.rng.randf_range(-0.15, 0.15)
			var s := Vector2(k.rng.randf_range(0.35, 0.7), k.rng.randf_range(0.3, 0.55))
			picture(k, Vector3(x, k.rng.randf_range(1.5, 1.75), 0), s, FABRICS[k.rng.randi() % FABRICS.size()])
	elif r < 0.45:
		# a mirror in a frame
		k.plate(Vector3(0.5, 0.75, 0.025), Vector3(0, 1.55, 0.012), "wood_dark", Color(0.35, 0.25, 0.15))
		k.plate(Vector3(0.42, 0.67, 0.006), Vector3(0, 1.55, 0.027), "glass", Color(0.2, 0.24, 0.28))
	elif r < 0.55:
		# a clock
		k.cyl(0.17, 0.17, 0.05, Vector3(0, 2.1, 0.025), "wood_dark", Color(0.35, 0.25, 0.15), Vector3(PI * 0.5, 0, 0), 10, false)
		k.cyl(0.14, 0.14, 0.01, Vector3(0, 2.1, 0.052), "room_paint", Color(0.9, 0.88, 0.82), Vector3(PI * 0.5, 0, 0), 10, false)
		k.plate(Vector3(0.012, 0.1, 0.004), Vector3(0, 2.13, 0.06), "metal_dark", Color(0.1, 0.1, 0.1))
	elif r < 0.85:
		shelf(k, Vector3(k.rng.randf_range(-0.2, 0.2), 2.0, 0), minf(length - 0.6, 1.4))


## A picture `size` hung at `c`: its moulded frame, and one of the sixteen in
## assets/town/wall_pictures.jpg, cut to the frame's shape. `col` picks which,
## so hanging one draws no random number the wall didn't draw before.
static func picture(k: BuildingKit, c: Vector3, size: Vector2, col: Color) -> void:
	var which := absi(hash(Vector3i(roundi(size.x * 1000.0), roundi(size.y * 1000.0), roundi(col.r * 1000.0)))) % 16
	k.plate(Vector3(size.x - 0.02, size.y - 0.02, 0.012), c + Vector3(0, 0, 0.006), "wood_dark", Color(0.3, 0.21, 0.12))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(size.x, 0.035, 0.03), c + Vector3(0, s * (size.y * 0.5 - 0.0175), 0.015), "furniture", FRAMES[which % FRAMES.size()], Vector3.ZERO, false)
		k.box(Vector3(0.035, size.y - 0.07, 0.03), c + Vector3(s * (size.x * 0.5 - 0.0175), 0, 0.015), "furniture", FRAMES[which % FRAMES.size()], Vector3.ZERO, false)
	k.part(canvas_shape(size - Vector2(0.06, 0.06), which), "wall_picture", Transform3D(Basis.IDENTITY, c + Vector3(0, 0, 0.014)), Color.WHITE, false)


## The painted face of picture `which`, `size` across, facing +z: as much of
## its square in the sheet as the frame has room for.
static func canvas_shape(size: Vector2, which: int) -> ArrayMesh:
	var key := "%d|%.2f|%.2f" % [which, size.x, size.y]
	if _canvases.has(key):
		return _canvases[key]
	# (a hair inside its square, so its neighbours don't bleed in from afar)
	var half := size / maxf(size.x, size.y) * 0.47
	var mid := Vector2(which % 4 + 0.5, floorf(which / 4.0) + 0.5)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
		v.append(Vector3(corner.x * size.x * 0.5, corner.y * size.y * 0.5, 0))
		uv.append((mid + Vector2(corner.x, -corner.y) * half) / 4.0)
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.BACK)
	var arrays := MeshArrays.surface(v, n)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var m := MeshArrays.kept_mesh(arrays)
	_canvases[key] = m
	return m


## A stuffed cushion a metre each way, to be stretched to size: a box blown
## out round, `soft` 0 a hard block and 1 a ball.
static func cushion_shape(soft: float) -> ArrayMesh:
	return BuildingKit.shape("cushion|%.2f" % soft, func() -> Array:
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 20
		ball.rings = 9
		var arrays := ball.get_mesh_arrays()
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in v.size():
			var d := v[i] * 2.0
			v[i] = Vector3(signf(d.x) * pow(absf(d.x), soft), signf(d.y) * pow(absf(d.y), soft), signf(d.z) * pow(absf(d.z), soft)) * 0.5
			# (the same swelled box's own normal)
			var e := 2.0 - soft
			n[i] = Vector3(signf(d.x) * pow(absf(d.x), e), signf(d.y) * pow(absf(d.y), e), signf(d.z) * pow(absf(d.z), e)).normalized()
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return [[m, Transform3D.IDENTITY]])


## A shelf `w` long on brackets with its books along it, its top at `c.y`
## (kept above a standing man's head).
static func shelf(k: BuildingKit, c: Vector3, w: float) -> void:
	k.plate(Vector3(w, 0.03, 0.24), c + Vector3(0, -0.015, 0.12), "furniture", Color(0.46, 0.34, 0.2), Vector3.ZERO, true)
	for sx: float in [-1.0, 1.0]:
		k.plate(Vector3(0.025, 0.16, 0.18), c + Vector3(sx * w * 0.38, -0.11, 0.09), "metal_dark", Color(0.2, 0.2, 0.19))
	# the books in runs of a binding each (a set, a shelf of paperbacks), with
	# gaps where some were taken down
	var x := -w * 0.5 + 0.04
	while x < w * 0.5 - 0.1:
		var bw := minf(k.rng.randf_range(0.08, 0.22), w * 0.5 - 0.04 - x)
		var bh := k.rng.randf_range(0.17, 0.26)
		if k.rng.randf() < 0.2:
			x += 0.12
			continue
		books(k, Vector3(bw, bh, k.rng.randf_range(0.14, 0.2)), c + Vector3(x + bw * 0.5, 0, 0.1), BOOKS[k.rng.randi() % BOOKS.size()], k.rng.randi())
		x += bw + 0.012


## A rug on a floor, `size` across, lying flat (nothing to trip a man).
static func rug(k: BuildingKit, c: Vector3, size: Vector2, col: Color, yaw := 0.0) -> void:
	k.plate(Vector3(size.x, 0.008, size.y), c + Vector3(0, 0.004, 0), "canvas", col.darkened(0.35), Vector3(0, yaw, 0))
	k.plate(Vector3(size.x - 0.2, 0.008, size.y - 0.2), c + Vector3(0, 0.009, 0), "canvas", col, Vector3(0, yaw, 0))
