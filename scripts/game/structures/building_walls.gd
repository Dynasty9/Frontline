class_name BuildingWalls
extends RefCounted
## The faces and tops of walls. Work in a face kit (BuildingKit.on_face or
## at_point): x along the wall and centred on it, y up from its foot, z out of
## the face, the face itself at z = 0. `gaps` are the openings in it (Rect2s
## in x and y: windows, doorways) that a plinth, a band or a run of boards
## stops at, as they would on a real wall.
##
## A face is finished as its material is built (see BuildingMaterials):
##   render  a darker rendered plinth, a band under the eaves
##   brick   a base of darker (engineering) brick, concrete dressings
##   stone   dressed quoins at the corners, a stone base course
##   boards  lapped weatherboards (each lap a shadow line), corner boards
##   sheet   lapped corrugated sheets, a base angle and a top flashing
##   panels  precast panels with sealed joints


## Dresses a face `length` wide and `height` tall built in `material`, its
## surface tinted `col`. opts: "plinth" (height, 0 for none; default 0.34),
## "band" (height of a projecting band, e.g. under the eaves), "corners"
## (x of the corners the face turns: quoins, corner boards).
static func face(k: BuildingKit, length: float, height: float, material: String, col: Color, gaps: Array = [], opts := {}) -> void:
	var finish: String = BuildingMaterials.value(material, "finish", "render")
	var ph: float = opts.get("plinth", 0.34)
	if ph > 0.0:
		plinth(k, length, ph, material, col, gaps)
	match finish:
		"boards":
			boards(k, length, height, ph, material, col, gaps)
		"sheet":
			sheeting(k, length, height, material, col, gaps)
		"panels":
			joints(k, length, height, float(BuildingMaterials.value(material, "joints", 2.0)), col, gaps)
	if opts.has("band"):
		band(k, length, float(opts.band), material, col, gaps)
	for x: float in opts.get("corners", []):
		var side := signf(x) if x != 0.0 else 1.0
		match finish:
			"stone":
				quoins(k, x, height, side, col)
			"boards":
				k.plate(Vector3(0.12, height - ph, 0.03), Vector3(x - side * 0.06, ph + (height - ph) * 0.5, 0.015), BuildingMaterials.trim(material), BuildingMaterials.trim_color(material, col, -0.18), Vector3.ZERO, true)


## The base course along the foot of a face: proud of it and darker
## (splashed and damp, or a harder brick).
static func plinth(k: BuildingKit, length: float, h: float, material: String, col: Color, gaps: Array = []) -> void:
	var kind := BuildingMaterials.trim(material, "base")
	var tone: float = BuildingMaterials.value(material, "base_tone", -0.3)
	var c := BuildingMaterials.trim_color(material, col, tone) if kind == BuildingMaterials.surface(material) else Color(0.5, 0.49, 0.46)
	for run: Vector2 in runs(-length * 0.5, length * 0.5, 0.0, h, gaps):
		var w := run.y - run.x
		if w < 0.05:
			continue
		var x := (run.x + run.y) * 0.5
		k.box(Vector3(w, h, 0.05), Vector3(x, h * 0.5, 0.025), kind, c)


## A projecting band (a string course, the cornice under the eaves) at `y`.
static func band(k: BuildingKit, length: float, y: float, material: String, col: Color, gaps: Array = [], h := 0.12, depth := 0.04) -> void:
	var kind := BuildingMaterials.trim(material)
	var c := BuildingMaterials.trim_color(material, col, 0.12)
	for run: Vector2 in runs(-length * 0.5, length * 0.5, y - h * 0.5, y + h * 0.5, gaps):
		if run.y - run.x <= 0.05:
			continue
		var size := Vector3(run.y - run.x, h, depth)
		var at := Vector3((run.x + run.y) * 0.5, y, depth * 0.5)
		if BuildingMaterials.value(material, "trim_sheet", false):
			TrimSheet.board(k, size, at, "edge", c)
		else:
			k.plate(size, at, kind, c, Vector3.ZERO, true)


## Weatherboarding: each board laps over the one below, so every lap is a
## shadow line across the face. (A faint one: a lap is a pixel or two high
## from any distance, and a dark one stepped along it in dots, a grid of
## them over a whole wall.)
static func boards(k: BuildingKit, length: float, height: float, from: float, material: String, col: Color, gaps: Array = []) -> void:
	var pitch: float = BuildingMaterials.value(material, "boards", 0.24)
	var c := col.darkened(0.09)
	var y := from + pitch
	while y < height - 0.05:
		for run: Vector2 in runs(-length * 0.5, length * 0.5, y - 0.01, y + 0.01, gaps):
			if run.y - run.x > 0.05:
				k.plate(Vector3(run.y - run.x, 0.022, 0.016), Vector3((run.x + run.y) * 0.5, y, 0.008), BuildingMaterials.surface(material), c)
		y += pitch


## Corrugated cladding: the laps between sheets, a base angle along the foot,
## a flashing along the top.
static func sheeting(k: BuildingKit, length: float, height: float, material: String, col: Color, gaps: Array = []) -> void:
	var pitch: float = BuildingMaterials.value(material, "sheets", 1.05)
	var n := maxi(1, int(round(length / pitch)))
	for i in range(1, n):
		var x := -length * 0.5 + i * length / n
		for run: Vector2 in vertical_runs(x, 0.0, height, gaps):
			k.plate(Vector3(0.035, run.y - run.x, 0.012), Vector3(x, (run.x + run.y) * 0.5, 0.006), "corrugated", col.darkened(0.25))
	var tc := BuildingMaterials.trim_color(material, col)
	for run: Vector2 in runs(-length * 0.5, length * 0.5, 0.0, 0.08, gaps):
		k.plate(Vector3(run.y - run.x, 0.07, 0.04), Vector3((run.x + run.y) * 0.5, 0.035, 0.02), "steel", tc)
	k.plate(Vector3(length + 0.02, 0.09, 0.05), Vector3(0, height - 0.045, 0.025), "steel", tc, Vector3.ZERO, true)


## The sealed joints between precast panels.
static func joints(k: BuildingKit, length: float, height: float, spacing: float, col: Color, gaps: Array = []) -> void:
	var n := maxi(1, int(round(length / spacing)))
	for i in range(1, n):
		var x := -length * 0.5 + i * length / n
		for run: Vector2 in vertical_runs(x, 0.02, height - 0.02, gaps):
			k.plate(Vector3(0.022, run.y - run.x, 0.008), Vector3(x, (run.x + run.y) * 0.5, 0.003), "precast", col.darkened(0.35))


## Dressed corner stones up a corner at `x`, long and short in turn, laid
## inwards from it (`side` is the way out of the face), from `y0` up to
## `height`; `first` says whether the lowest is long (the faces either side of
## a corner start opposite ways, so the stones bond round it). One cached
## shape a height.
static func quoins(k: BuildingKit, x: float, height: float, side: float, col: Color, y0 := 0.0, kind := "stone", first := true, depth := 0.035) -> void:
	var mesh := BuildingKit.shape("quoins|%.2f|%d|%.3f" % [height - y0, int(first), depth], func() -> Array:
		var out: Array = []
		var y := 0.0
		var i := 0 if first else 1
		while y0 + y + 0.26 < height:
			var w := 0.44 if i % 2 == 0 else 0.28
			out.append(BuildingKit.piece(Vector3(w, 0.26, depth), Vector3(-w * 0.5, y + 0.15, depth * 0.5), Vector3.ZERO, true))
			y += 0.3
			i += 1
		return out)
	# (the shape is laid in from a corner on its right: turned round for one
	# on its left, and brought forward onto the face again)
	var b := Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)
	var at := Vector3(x, y0, 0.0 if side > 0.0 else depth)
	k.part(mesh, kind, Transform3D(b, at), col.lightened(0.1) if kind == "stone" else col)


## Which houses have their corners picked out: every stone house, two in three
## rendered ones (by the house's colour, so its four corners and the storey
## over them agree) in the pale paint their window surrounds are, and a brick
## shade in three in a pale stone.
static func quoined(material: String, col: Color) -> bool:
	match BuildingMaterials.value(material, "finish", "render"):
		"stone":
			return true
		"render":
			return ((hash(col) >> 3) & 1) == 1
		"brick":
			return ((hash(col) >> 4) & 1) == 1
	return false


## The pale stone a brick house's corners are dressed in.
const BRICK_DRESSING := Color(0.62, 0.59, 0.52)


## A house's corner at this face's `side` end (-1 or +1), where the face's
## wall, `length` long, runs on across the end wall's edge: the long walls
## of a house run across its corners and the ends fit between them, which
## leaves the corner itself (the end wall's thickness by this wall's) for
## this wall to close. Fills it to `height` in the wall's surface, carries the
## plinth (`plinth`, 0 for none) and the band (`band`, if any) round it, and
## dresses it as the material is: dressed quoins on stone, quoins picked out
## in paint on some rendered houses (`quoined`), a corner board on boards.
static func corner(k: BuildingKit, length: float, side: float, height: float, material: String, col: Color, plinth_h := 0.34, band_y := -1.0) -> void:
	var finish: String = BuildingMaterials.value(material, "finish", "render")
	var surf := BuildingMaterials.surface(material)
	var edge := side * (length * 0.5 + 0.2)
	k.block(Vector3(0.2, height, 0.4), Vector3(side * (length * 0.5 + 0.1), height * 0.5, -0.2), surf, col)
	# the end wall's outer face, seen from outside: x runs into the house
	# from this corner (`side` turns it), z out of it
	var end := k.on_face(Vector3(edge, 0, 0), Vector3(side, 0, 0))
	var inward := side  # (along the end face's x)
	if plinth_h > 0.0:
		# (the plinth round it as the faces' own are made, in plain blocks)
		var pk := BuildingMaterials.trim(material, "base")
		var pc := BuildingMaterials.trim_color(material, col, BuildingMaterials.value(material, "base_tone", -0.3)) if pk == surf else Color(0.5, 0.49, 0.46)
		k.block(Vector3(0.25, plinth_h, 0.05), Vector3(side * (length * 0.5 + 0.125), plinth_h * 0.5, 0.025), pk, pc)
		end.block(Vector3(0.4, plinth_h, 0.05), Vector3(inward * 0.2, plinth_h * 0.5, 0.025), pk, pc)
	if band_y > 0.0:
		band(k.at_point(Vector3(side * (length * 0.5 + 0.12), 0, 0)), 0.24, band_y, material, col)
		band(end.at_point(Vector3(inward * 0.2, 0, 0)), 0.4, band_y, material, col)
	var top := band_y - 0.06 if band_y > 0.0 else height
	match finish:
		"stone":
			quoins(k, edge, top, side, col, plinth_h)
			quoins(end, 0.0, top, -inward, col, plinth_h, "stone", false)
		"brick":
			# (some brick houses are dressed in a pale stone at the corners)
			if quoined(material, col):
				quoins(k, edge, top, side, BRICK_DRESSING, plinth_h)
				quoins(end, 0.0, top, -inward, BRICK_DRESSING, plinth_h, "stone", false)
		"render":
			if quoined(material, col):
				var paint := col.lerp(BuildingOpenings.SURROUND, 0.65)
				var kind := BuildingMaterials.trim(material, "head")
				quoins(k, edge, top, side, paint, plinth_h, kind, true, 0.02)
				quoins(end, 0.0, top, -inward, paint, plinth_h, kind, false, 0.02)
		"boards":
			var tk := BuildingMaterials.trim(material)
			var tc := BuildingMaterials.trim_color(material, col, -0.18)
			k.plate(Vector3(0.14, height - plinth_h, 0.03), Vector3(edge - side * 0.07, plinth_h + (height - plinth_h) * 0.5, 0.015), tk, tc, Vector3.ZERO, true)
			end.plate(Vector3(0.14, height - plinth_h, 0.03), Vector3(inward * 0.07, plinth_h + (height - plinth_h) * 0.5, 0.015), tk, tc, Vector3.ZERO, true)


## The cap on top of a wall `width` thick whose top is at `y`, in `material`:
## a brick-on-edge course over a creasing, a saddleback stone, field stones
## on edge (cock_and_hen), or a cast cap with drips under its overhang.
## Returns the height of its top.
static func coping(k: BuildingKit, length: float, width: float, y: float, material: String, col: Color) -> float:
	var kind := BuildingMaterials.trim(material, "cap")
	match BuildingMaterials.value(material, "finish", "render"):
		"rubble":
			return cock_and_hen(k, length, width, y, col)
		"brick":
			k.plate(Vector3(length + 0.05, 0.025, width + 0.05), Vector3(0, y + 0.012, 0), "concrete", Color(0.42, 0.41, 0.39), Vector3.ZERO, true)
			k.box(Vector3(length, 0.11, width), Vector3(0, y + 0.08, 0), "brick", col.darkened(0.12))
			return y + 0.135
		"stone":
			var sc := col.darkened(0.1)
			k.box(Vector3(length + 0.06, 0.08, width + 0.08), Vector3(0, y + 0.04, 0), "stone", sc)
			k.prism(Vector3(width + 0.04, 0.07, length + 0.04), Vector3(0, y + 0.115, 0), "stone", sc.lightened(0.06), Vector3(0, PI * 0.5, 0))
			return y + 0.15
	var c := BuildingMaterials.trim_color(material, col, 0.06)
	k.box(Vector3(length + 0.06, 0.08, width + 0.08), Vector3(0, y + 0.04, 0), kind, c)
	for s: float in [-1.0, 1.0]:
		k.plate(Vector3(length + 0.06, 0.014, 0.014), Vector3(0, y - 0.004, s * (width * 0.5 + 0.024)), kind, c.darkened(0.2))
	return y + 0.08


## How many ways a field-stone wall's top of one length is laid: each wall
## takes one (from its kit's generator), so neighbours seldom match.
const CROWN_LAYOUTS := 6
## (the tallest a stone on edge stands over the wall's top)
const CROWN_H := 0.25
static var _crowns := {}
const COPE := "fieldstone_cope"  # the surface they're drawn in: the wall's own photographed stones
const MORTAR_AT := Vector2(0.69, 0.235)  # bare mortar in that picture
## The whole stones in it (left, top, width, height, well in from their edges):
## each on the wall's top is skinned with one of them.
const COPE_SKINS: Array[Rect2] = [
	Rect2(0.49, 0.045, 0.155, 0.085), Rect2(0.465, 0.435, 0.14, 0.095), Rect2(0.46, 0.875, 0.145, 0.1), Rect2(0.415, 0.175, 0.125, 0.075),
	Rect2(0.715, 0.115, 0.1, 0.095), Rect2(0.21, 0.615, 0.11, 0.095), Rect2(0.735, 0.255, 0.12, 0.08), Rect2(0.405, 0.745, 0.14, 0.08),
	Rect2(0.235, 0.755, 0.12, 0.08), Rect2(0.25, 0.495, 0.125, 0.07), Rect2(0.62, 0.77, 0.115, 0.055), Rect2(0.02, 0.375, 0.095, 0.1),
	Rect2(0.87, 0.115, 0.1, 0.08),
]
const COPE_LEVELS := 2  # how many lighter versions of each there are,
const COPE_COARSE: Array[float] = [0.018, 0.06]  # and about how far each is out (m)
## Round one of them as it stands, from its foot on one side over the top to the
## other (half its thickness, its height), and from one end to the other (half
## its length, how thick it still is there).
const COPE_ROUND: Array[Vector2] = [Vector2(-0.98, -0.1), Vector2(-1.03, 0.34), Vector2(-0.93, 0.74), Vector2(-0.5, 0.97), Vector2(0.45, 1.0), Vector2(0.91, 0.77), Vector2(1.03, 0.36), Vector2(0.98, -0.1)]
const COPE_ALONG: Array[Vector2] = [Vector2(-1.0, 0.8), Vector2(-0.87, 0.97), Vector2(-0.05, 1.02), Vector2(0.87, 0.97), Vector2(1.0, 0.8)]


## The top of a field-stone wall, as a waller finishes one: field stones set
## on edge across it, packed tight, a tall one (the cock) and one or two
## shorter (hens) in turn, each knocked in leaning a little as the one before
## it leans, their feet bedded in darker mortar. So the top is more stones of
## the wall's own kind with a ragged skyline, not a lid laid over it. The
## whole run is one cached mesh per length, width and layout (a wall costs
## one part), each stone its own shade in its vertex colours, drawn in the
## `fieldstone_cope` surface. Returns the height of its top.
static func cock_and_hen(k: BuildingKit, length: float, width: float, y: float, col: Color) -> float:
	var layout := k.rng.randi() % CROWN_LAYOUTS
	var key := "%.2f|%.2f|%d|%s|%s" % [length, width, layout, col.to_html(false), Mats.per_material]
	var mesh: ArrayMesh = _crowns.get(key)
	if mesh == null:
		mesh = _crown(length, width, col, layout)
		_crowns[key] = mesh
	k.part_with(mesh, Mats.vc_variant(Mats.get_mat(COPE)), Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Color(1, 1, 1))
	return y + CROWN_H


## (cock_and_hen's mesh, in a frame on the wall's top: x along it, z across)
static func _crown(length: float, width: float, col: Color, layout: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%.2f|%.2f|%d" % [length, width, layout])
	var p: Dictionary = MaterialPresets.of(COPE)
	var ca: Color = p.col_a
	var cb: Color = p.col_b
	var cc: Color = p.col_c
	var base := Mats.tint_for(COPE, col)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	# the mortar the stones are bedded in, swept up between them in a low
	# ridge: under the stones' feet, so it shows only in the joints
	var mortar := _vc(base, Color(cb.r * 0.9 / ca.r, cb.g * 0.9 / ca.g, cb.b * 0.9 / ca.b))
	var hw := width * 0.5 - 0.045
	var x0 := -length * 0.5
	var x1 := length * 0.5
	var bed := [Vector2(-hw, -0.01), Vector2(-hw, 0.04), Vector2(-hw * 0.6, 0.085), Vector2(hw * 0.6, 0.085), Vector2(hw, 0.04), Vector2(hw, -0.01)]
	for i in bed.size() - 1:
		var a: Vector2 = bed[i]
		var b: Vector2 = bed[i + 1]
		var face_v := [Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x)]
		_solid(v, n, c, mortar, face_v, [[0, 1, 2, 3]], Vector3(0, -1, 0), 0.0)
	var uv := PackedVector2Array()
	uv.resize(v.size())
	uv.fill(MORTAR_AT)
	# (whole, and its lighter versions: the mortar's the same in them all)
	var levels: Array[PackedInt32Array] = []
	for level in COPE_LEVELS + 1:
		levels.append(PackedInt32Array(range(v.size())))
	# the stones, end to end; the first and last stop flush with the wall's
	# ends, so walls laid in a line run on unbroken
	var x := x0
	var lean := r.randf_range(-0.08, 0.08)
	var hens := 0
	while x < x1 - 0.02:
		var cock := hens >= 2 or (hens >= 1 and r.randf() < 0.55)
		var t := r.randf_range(0.12, 0.22) if cock else r.randf_range(0.08, 0.15)
		var h := r.randf_range(0.2, CROWN_H) if cock else r.randf_range(0.11, 0.17)
		if r.randf() < 0.1:
			# now and then a big block of a stone, set in where it fitted
			t = r.randf_range(0.22, 0.32)
			h = r.randf_range(0.16, 0.22)
		var last := x1 - x - t < 0.08
		if last:
			t = x1 - x  # (the last fills out to the end)
		# (the stones at the ends stand upright and square to them)
		var end := last or x == x0
		hens = 0 if cock else hens + 1
		lean = clampf(lean * 0.85 + r.randf_range(-0.025, 0.025), -0.12, 0.12)
		var w := width + r.randf_range(-0.03, 0.07)
		# each its own shade, as the face's stones are (Mats pattern 24): grey
		# to brown, now and then a warmer one, lighter or darker
		var stone := ca.lerp(cc, r.randf())
		var tone := r.randf()
		if tone > 0.82:
			stone = stone.lerp(Color(ca.r * 1.05, ca.g * 0.95, ca.b * 0.82), 0.6)
		var shade := 0.72 + 0.34 * tone
		var tint := _vc(base, Color(stone.r * shade / ca.r, stone.g * shade / ca.g, stone.b * shade / ca.b))
		var twist := r.randf_range(-0.07, 0.07)
		var xf := Transform3D(Basis(Vector3.UP, 0.0 if end else twist) * Basis(Vector3.BACK, 0.0 if end else -lean), Vector3(x + t * 0.5, 0.0, r.randf_range(-0.015, 0.015)))
		_cope_stone(v, n, c, uv, levels, tint, xf, Vector3(t, h, w), r, end)
		x += t
	var arrays := MeshArrays.surface(v, n)
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = levels[0]
	var mesh := MeshArrays.kept_mesh(arrays)
	var chain := []
	for level in COPE_LEVELS:
		chain.append([COPE_COARSE[level], levels[level + 1]])
	MergeLods.carry_lods(mesh, {0: chain})
	return mesh


## A stone on edge, `size.x` thick along the wall, `size.z` across it and `size.y`
## tall, placed by `xf`, its foot sunk in the bed: worn round, no two alike, and
## skinned with one of the wall's own (COPE_SKINS). `square`: at the wall's end,
## so flush with it. Its triangles go on `levels`, whole and then lighter.
static func _cope_stone(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, levels: Array[PackedInt32Array], col: Color, xf: Transform3D, size: Vector3, r: RandomNumberGenerator, square: bool) -> void:
	var skin := COPE_SKINS[r.randi() % COPE_SKINS.size()]
	var flip := r.randf() < 0.5
	var around := COPE_ROUND.size()
	var along := COPE_ALONG.size()
	var first := v.size()
	# (its crown runs down to one end, and it's thicker at one end than the other)
	var falls := r.randf_range(-0.14, 0.14)
	var wedge := 0.0 if square else r.randf_range(-0.14, 0.14)
	var knocks := PackedFloat32Array()
	for i in around:
		knocks.append(r.randf_range(-0.09, 0.07))
	for j in along:
		var end := COPE_ALONG[j]
		for i in around:
			var p := COPE_ROUND[i]
			var knock := 1.0 + knocks[i] + r.randf_range(-0.05, 0.04)
			var x := p.x * end.y * (1.0 + wedge * end.x) * (minf(knock, 1.0) if square else knock + 0.04)
			var y := p.y * (knock + falls * end.x) * lerpf(1.0, end.y, 0.8) if p.y > 0.0 else p.y
			v.append(xf * Vector3(x * size.x * 0.5, y * size.y, end.x * size.z * 0.5 + r.randf_range(-0.006, 0.006)))
			c.append(col)
			# (to and fro over its picture, which is smaller than all its sides)
			uv.append(_on_skin(skin, pingpong(0.9 * (1.0 + end.x), 1.0), pingpong(0.5 * i, 1.0), flip))
	# its two ends, which are what's seen from beside the wall
	var caps := v.size()
	for j: int in [0, along - 1]:
		for i in around:
			v.append(v[first + j * around + i])
			c.append(col)
			uv.append(_on_skin(skin, 0.5 + 0.48 * COPE_ROUND[i].x, 1.0 - clampf(COPE_ROUND[i].y, 0.0, 1.0), flip))
	var mids := v.size()
	for side: float in [-1.0, 1.0]:
		v.append(xf * Vector3(0.0, size.y * 0.42, side * size.z * 0.5 + side * 0.012))
		c.append(col)
		uv.append(_on_skin(skin, 0.5, 0.55, flip))
	for level in levels.size():
		var ring: Array = [range(around), [0, 2, 3, 4, 5, 7], [0, 3, 4, 7]][level]
		var rows: Array = range(along) if level == 0 else ([0, 2, along - 1] if level == 1 else [0, along - 1])
		var to := levels[level]
		for k in rows.size() - 1:
			for i in ring.size() - 1:
				var a0: int = first + rows[k] * around + ring[i]
				var a1: int = first + rows[k] * around + ring[i + 1]
				var b0: int = first + rows[k + 1] * around + ring[i]
				var b1: int = first + rows[k + 1] * around + ring[i + 1]
				to.append_array([a0, a1, b0, a1, b1, b0])
		for i in ring.size() - 1:
			var near := caps
			var far := caps + around
			to.append_array([mids, near + ring[i + 1], near + ring[i], mids + 1, far + ring[i], far + ring[i + 1]])
			if i == 0:
				to.append_array([mids, near + ring[0], near + ring[-1], mids + 1, far + ring[-1], far + ring[0]])
		levels[level] = to
	_round_normals(v, n, levels[0], first, caps, xf)


## Where on a stone's picture: `a` along it and `b` down it, 0 to 1.
static func _on_skin(skin: Rect2, a: float, b: float, flip: bool) -> Vector2:
	return skin.position + skin.size * Vector2(1.0 - a if flip else a, b)


## Normals for the corners from `first` on, each the average of its faces'; the
## ends' (from `caps`) leant half round to the sides, as a worn edge catches light.
static func _round_normals(v: PackedVector3Array, n: PackedVector3Array, index: PackedInt32Array, first: int, caps: int, xf: Transform3D) -> void:
	n.resize(v.size())
	for i in range(first, v.size()):
		n[i] = Vector3.ZERO
	for t in range(0, index.size(), 3):
		if index[t] < first:
			continue
		var across := (v[index[t + 2]] - v[index[t]]).cross(v[index[t + 1]] - v[index[t]])
		for k in 3:
			n[index[t + k]] += across
	for i in range(first, v.size()):
		n[i] = n[i].normalized()
		if i >= caps and i < v.size() - 2:
			n[i] = (n[i] + (xf.basis * Vector3(signf((xf.affine_inverse() * v[i]).x) * 0.5, 0.3, 0.0))).normalized()


## Faces (three or four corner indices into `pts`) of a solid round
## `inside`, coloured `col`, every face turned away from `inside`. `smooth`
## blends each corner's normal from its own face's toward the average of the
## faces meeting there: 0 flat facets, 1 shaded round.
static func _solid(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, col: Color, pts: Array, faces: Array, inside: Vector3, smooth: float) -> void:
	var normals := []
	var corner_v := []
	corner_v.resize(pts.size())
	corner_v.fill(Vector3.ZERO)
	for f: Array in faces:
		var a: Vector3 = pts[f[0]]
		var b: Vector3 = pts[f[1]]
		var d: Vector3 = pts[f[2]]
		var e: Vector3 = pts[f[3]] if f.size() > 3 else d
		var fn := (d - a).cross(e - b) if f.size() > 3 else (b - a).cross(d - a)
		var mid := (a + b + d + e) * 0.25 if f.size() > 3 else (a + b + d) / 3.0
		if fn.dot(mid - inside) < 0.0:
			fn = -fn
		fn = fn.normalized()
		normals.append(fn)
		for i: int in f:
			corner_v[i] += fn
	for fi in faces.size():
		var f: Array = faces[fi]
		var fn: Vector3 = normals[fi]
		var tris := [[f[0], f[1], f[2]]]
		if f.size() > 3:
			tris.append([f[0], f[2], f[3]])
		for tri: Array in tris:
			var i0: int = tri[0]
			var i1: int = tri[1]
			var i2: int = tri[2]
			var p0: Vector3 = pts[i0]
			var e1: Vector3 = (pts[i1] as Vector3) - p0
			var e2: Vector3 = (pts[i2] as Vector3) - p0
			if e1.cross(e2).length_squared() < 1e-12:
				continue
			# (wound the way Godot draws front faces: see BuildingKit._tri)
			if e1.cross(e2).dot(fn) > 0.0:
				var sw := i1
				i1 = i2
				i2 = sw
			for i: int in [i0, i1, i2]:
				v.append(pts[i])
				n.append(fn.lerp((corner_v[i] as Vector3).normalized(), smooth).normalized())
				c.append(col)


## A tint (a multiplier on the surface's own colour) as a baked part's
## vertex colour holds it: linear light outside the browser, scaled down for
## the merged material to restore (see Mats.VC_K, BuildingWeathering.stain).
static func _vc(base: Color, mul: Color) -> Color:
	var t := Color(base.r * mul.r, base.g * mul.g, base.b * mul.b)
	if not Mats.per_material:
		t = t.srgb_to_linear()
	return Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K)


## A square pier at `x` (a gate post, the end of a garden wall), `size` its
## footprint, `h` tall, under a cap.
static func pier(k: BuildingKit, x: float, size: Vector2, h: float, material: String, col: Color) -> void:
	k.box(Vector3(size.x, h, size.y), Vector3(x, h * 0.5, 0), BuildingMaterials.surface(material), col)
	var pk := k.at_point(Vector3(x, 0, 0))
	coping(pk, size.x, size.y, h, material, col)


## The stretches of [x0, x1] a band from y0 to y1 runs along, between the gaps.
static func runs(x0: float, x1: float, y0: float, y1: float, gaps: Array) -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(x0, x1)]
	for g: Rect2 in gaps:
		if g.end.y <= y0 or g.position.y >= y1:
			continue
		var next: Array[Vector2] = []
		for r in out:
			if g.end.x <= r.x or g.position.x >= r.y:
				next.append(r)
				continue
			if g.position.x > r.x:
				next.append(Vector2(r.x, g.position.x))
			if g.end.x < r.y:
				next.append(Vector2(g.end.x, r.y))
		out = next
	return out


## The stretches of [y0, y1] a vertical line at `x` runs up, between the gaps.
static func vertical_runs(x: float, y0: float, y1: float, gaps: Array) -> Array[Vector2]:
	var flipped: Array = []
	for g: Rect2 in gaps:
		flipped.append(Rect2(g.position.y, g.position.x, g.size.y, g.size.x))
	return runs(y0, y1, x - 0.02, x + 0.02, flipped)
