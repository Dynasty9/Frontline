class_name BuildingWeathering
extends RefCounted
## What time and the war leave on buildings: ivy climbing an old wall, weeds
## in the angle between a wall and the ground, and in a house that has burned
## and fallen in, its roof on the floor: charred rafters, broken tiles, lumps
## of plaster and brick, soot, glass. Work in a face kit (see BuildingWalls)
## or, for a floor, a kit at its middle.
##
## As with furnishings, nothing may stand where a man does (Cover's fighting
## positions are half a metre off every wall): ivy and weeds keep within a
## hand's breadth of the wall, and the debris of a ruin lies flat on the floor,
## no higher than a man's ankle. Everything is a world-space surface or leaf
## cards, so batched scenery stays batched.

const IVY := [Color(0.16, 0.27, 0.11), Color(0.2, 0.3, 0.12), Color(0.13, 0.22, 0.1)]
const WEEDS := [Color(0.34, 0.42, 0.16), Color(0.42, 0.44, 0.2), Color(0.3, 0.38, 0.17)]
const CHAR := Color(0.09, 0.085, 0.08)


static func _leaves(k: BuildingKit, c: Vector3, half: Vector3, col: Color) -> void:
	k.part_with(Res.foliage_cards(false), Mats.leaf_cards(false), Transform3D(Basis.from_scale(half), c), col, false)


## Ivy up a face from its foot at `x`, `width` across at the bottom and no
## higher than `height`: clumps narrowing and wandering as it climbs.
static func ivy(k: BuildingKit, x: float, width: float, height: float, rng: RandomNumberGenerator) -> void:
	var y := 0.0
	var w := width
	var col: Color = IVY[rng.randi() % IVY.size()]
	while y < height - 0.3 and w > 0.3:
		var h := minf(rng.randf_range(0.55, 0.85), height - y)
		_leaves(k, Vector3(x, y + h * 0.5, 0.07), Vector3(w * 0.5, h * 0.5, 0.07), col.lightened(rng.randf_range(0.0, 0.08)))
		y += h * 0.7
		w *= rng.randf_range(0.62, 0.86)
		x += rng.randf_range(-0.22, 0.22)


## Grass and weeds rooted in the silt of a gutter from `a` to `b` (its top
## along its middle), in a few tufts: a house nobody has cleared the gutters
## of in years.
static func gutter_weeds(k: BuildingKit, a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(1, 4):
		var p := a.lerp(b, rng.randf_range(0.1, 0.9))
		var h := rng.randf_range(0.08, 0.18)
		_leaves(k, p + Vector3(0, h * 0.6, 0), Vector3(rng.randf_range(0.12, 0.26), h, 0.07), WEEDS[rng.randi() % WEEDS.size()])


## Weeds along the foot of a face `length` long, in tufts, stopping at the
## openings in `gaps` (no weeds across a doorstep).
static func weeds(k: BuildingKit, length: float, gaps: Array, rng: RandomNumberGenerator, z := 0.1) -> void:
	for run: Vector2 in BuildingWalls.runs(-length * 0.5, length * 0.5, 0.0, 0.3, gaps):
		var n := int((run.y - run.x) / 0.55)
		for i in n:
			if rng.randf() < 0.45:
				continue
			var x := lerpf(run.x, run.y, (i + rng.randf_range(0.2, 0.8)) / n)
			var h := rng.randf_range(0.08, 0.2)
			_leaves(k, Vector3(x, h * 0.6, z), Vector3(rng.randf_range(0.14, 0.3), h, 0.09), WEEDS[rng.randi() % WEEDS.size()])


## A stain on a wall face, in a face kit (+z out, x along it, y up): a patch
## of the wall's own surface laid `z` proud over `rect` (face x and y), each
## point the colour `tone` gives for the wall there (as its body was tinted:
## see Structure._tone) times `mul` as far as `amount` says (a Callable of u
## across and v up the patch's unit square, 0 to 1), and the wall's own colour
## all round its rim. So it fades into the wall with no edge: soot over a
## window that burned, rain stains under a sill, the scorch round a shell hit.
## `edges` says which rims fade out (1 left, 2 right, 4 bottom, 8 top): leave
## one open where something proud of the wall (a head, a sill) hides the seam.
## `z` is how far proud it lies: the years' grime (see grime) lowest, the
## marks of the war over it.
static func stain(k: BuildingKit, rect: Rect2, surface: String, tone: Callable, mul: Color, amount: Callable, cols := 8, rows := 8, edges := 15, z := 0.006) -> void:
	var at := PackedVector3Array()
	var shade := PackedColorArray()
	for j in rows + 1:
		for i in cols + 1:
			var u := float(i) / cols
			var v := float(j) / rows
			var p := Vector2(rect.position.x + u * rect.size.x, rect.position.y + v * rect.size.y)
			var a := 0.0
			var rim := (i == 0 and (edges & 1) != 0) or (i == cols and (edges & 2) != 0) or (j == 0 and (edges & 4) != 0) or (j == rows and (edges & 8) != 0)
			if not rim:
				a = clampf(float(amount.call(u, v)), 0.0, 1.0)
			var base: Color = tone.call(p)
			var c := Color(base.r * lerpf(1.0, mul.r, a), base.g * lerpf(1.0, mul.g, a), base.b * lerpf(1.0, mul.b, a))
			at.append(Vector3(p.x, p.y, z))
			# (packed once a corner, as the renderer will keep it: the bake takes
			# it as it is rather than working out each corner of each cell again)
			shade.append(BuildingKit.shade_color(c))
	var v3 := PackedVector3Array()
	var n3 := PackedVector3Array()
	var c3 := PackedColorArray()
	var facing := MeshArrays.stored_normal(Vector3.BACK)
	for j in rows:
		for i in cols:
			var a0 := j * (cols + 1) + i
			# two triangles a cell, wound to face +z
			for tri: Array in [[a0, a0 + cols + 2, a0 + 1], [a0, a0 + cols + 1, a0 + cols + 2]]:
				for q: int in tri:
					v3.append(at[q])
					c3.append(shade[q])
					n3.append(facing)
	k.shaded_part(v3, n3, c3, surface)


## The dirt every wall gathers over the years, over the solid parts of a
## face (`rects`, face x and y: the wall's body as built, never across an
## opening) whose band under the eaves is at `top`: a grey shadow of grime
## under the eaves, where the overhang keeps the rain from washing it off,
## fading down the wall; the rain splashed up off the ground darkening it
## above its plinth; and here and there a dark run down from the eaves where
## the gutter overflows. `strength` says how much shows (render the most;
## brick and stone, darker already, less). Each part is covered from plinth
## to band in one patch, so the face reads as one surface rather than the
## pieces it's built of; the amount wanders a little along the wall but comes
## back to the same at both ends of its `length`, so the walls of a house
## meet with no step between them. `foot` is where the face starts above
## whatever's under it: the ground's splash only reaches a face that stands
## on the ground (`splash`).
static func grime(k: BuildingKit, length: float, top: float, rects: Array, surface: String, tone: Callable, strength: float, rng: RandomNumberGenerator, splash := true, foot := 0.3) -> void:
	var wob := rng.randf_range(-0.35, 0.35)
	var wob2 := rng.randf_range(-0.2, 0.2)
	var ph := rng.randf() * TAU
	var x0 := -length * 0.5
	var lo := foot
	var hi := top - 0.04
	var wet := 0.6 if splash else 0.0
	var mul := Color(0.58, 0.58, 0.54)
	var amount := func(x: float, y: float) -> float:
		var along := 1.0 + sin(PI * (x - x0) / length) * (wob + wob2 * sin(x * 2.3 + ph))
		var eaves := pow(clampf((y - (top - 0.75)) / 0.71, 0.0, 1.0), 1.7)
		var splashed := wet * pow(clampf(1.0 - (y - lo) / 0.65, 0.0, 1.0), 1.5)
		return strength * maxf(eaves, splashed) * along
	for r: Rect2 in rects:
		var a := maxf(r.position.x, x0)
		var b := minf(r.end.x, -x0)
		var y0 := maxf(r.position.y, lo)
		var y1 := minf(r.end.y, hi)
		if b - a < 0.05 or y1 - y0 < 0.05:
			continue
		var inside := func(p: Vector2) -> Color:
			return tone.call(Vector2(clampf(p.x, a + 0.01, b - 0.01), clampf(p.y, y0 + 0.01, y1 - 0.01)))
		stain(k, Rect2(a, y0, b - a, y1 - y0), surface, inside, mul, func(u: float, v: float) -> float:
			return amount.call(lerpf(a, b, u), lerpf(y0, y1, v)), maxi(1, ceili((b - a) / 0.7)), maxi(1, ceili((y1 - y0) / 0.3)), 0, 0.002)
	# where the gutter has overflowed, or a joint in it leaks, a dark run
	# down the wall from the eaves (only down a part that reaches them, and
	# no further than its foot)
	for i in rng.randi_range(0, 2):
		var sw := rng.randf_range(0.14, 0.32)
		var x := rng.randf_range(x0 + sw, -x0 - sw)
		for r: Rect2 in rects:
			if x - sw * 0.5 < r.position.x + 0.02 or x + sw * 0.5 > r.end.x - 0.02 or r.end.y < hi:
				continue
			var bottom := maxf(hi - rng.randf_range(0.7, 1.8), r.position.y + 0.1)
			if hi - bottom < 0.5:
				break
			var deep := rng.randf_range(0.5, 0.85) * strength
			# (over the grime: its rim the grimed wall's colour)
			var inside := func(p: Vector2) -> Color:
				var c: Color = tone.call(Vector2(x, clampf(p.y, r.position.y + 0.01, r.end.y - 0.01)))
				var g: float = clampf(float(amount.call(p.x, p.y)), 0.0, 1.0)
				return Color(c.r * lerpf(1.0, mul.r, g), c.g * lerpf(1.0, mul.g, g), c.b * lerpf(1.0, mul.b, g))
			stain(k, Rect2(x - sw * 0.5, bottom, sw, hi - bottom + 0.002), surface, inside, Color(0.6, 0.59, 0.57), func(u: float, v: float) -> float:
				var across := 1.0 - absf(u * 2.0 - 1.0)
				return deep * sqrt(across) * pow(v, 0.6), 2, 4, 7, 0.004)
			break


## Soot from a fire inside, licked up the wall from an opening whose top is
## `head` high and `w` wide at `x`: densest at the head, widening and thinning
## as it climbs to `top`.
## (`reach` keeps it on the face: no further than that from the middle.)
static func soot(k: BuildingKit, x: float, head: float, w: float, top: float, surface: String, tone: Callable, rng: RandomNumberGenerator, reach := INF) -> void:
	var lean := rng.randf_range(-0.12, 0.12)
	var ph := rng.randf() * TAU
	var x0 := maxf(x - w * 0.5 - 0.5, -reach)
	var rect := Rect2(x0, head, minf(x + w * 0.5 + 0.5, reach) - x0, maxf(0.5, top - head))
	stain(k, rect, surface, tone, Color(0.06, 0.055, 0.05), func(u: float, v: float) -> float:
		var wide := lerpf(0.7, 1.0, v)
		var off := absf((u - 0.5 - lean * v) * 2.0) / wide
		var body := clampf(1.0 - pow(off, 2.5), 0.0, 1.0)
		var wisp := 0.85 + 0.15 * sin(u * 17.0 + v * 6.0 + ph)
		return body * pow(1.0 - v, 0.45) * wisp * 1.5, 12, 8, 11)


## Rain off a sill run down the wall under its ends: two pale-dark streaks
## below a sill `w` wide at `x`, `y` high.
static func streaks(k: BuildingKit, x: float, y: float, w: float, surface: String, tone: Callable, rng: RandomNumberGenerator) -> void:
	for sx: float in [-1.0, 1.0]:
		var length := rng.randf_range(0.55, minf(1.2, y - 0.4))
		var sw := rng.randf_range(0.18, 0.3)
		var cx := x + sx * (w * 0.5 - sw * 0.2)
		var strength := rng.randf_range(0.6, 0.95)
		stain(k, Rect2(cx - sw * 0.5, y - 0.06 - length, sw, length), surface, tone, Color(0.5, 0.48, 0.45), func(u: float, v: float) -> float:
			var across := 1.0 - absf(u * 2.0 - 1.0)
			return across * pow(v, 0.7) * strength, 4, 6, 7)


## Where a shell burst against a wall: the face blown off in a ragged patch
## round `c` (`raw`: the brick under the render, or raw brick or stone), the
## scorch round it, strikes (`chips`) spattered further out.
static func scar(k: BuildingKit, c: Vector2, r: float, surface: String, tone: Callable, raw: Color, chips: Color, rng: RandomNumberGenerator, gaps: Array = [], reach := INF) -> void:
	var ph := rng.randf() * TAU
	stain(k, Rect2(c.x - r * 1.9, c.y - r * 1.6, r * 3.8, r * 3.4), surface, tone, Color(0.2, 0.19, 0.18), func(u: float, v: float) -> float:
		var q := Vector2((u - 0.5) * 2.0, (v - 0.47) * 2.0)
		# (ragged: the blast throws it further one way than another)
		var d := q.length() * (1.0 + 0.12 * sin(q.angle() * 3.0 + ph) + 0.06 * sin(q.angle() * 7.0 - ph))
		return pow(clampf(1.0 - d, 0.0, 1.0), 1.1) * 1.3, 14, 14)
	var brick := BuildingMaterials.surface("brick")
	for i in rng.randi_range(5, 8):
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, r * 0.45)
		var s := Vector2(rng.randf_range(0.3, 0.55), rng.randf_range(0.18, 0.4)) * r * 1.6
		k.plate(Vector3(s.x, s.y, 0.012), Vector3(c.x + cos(a) * d, c.y + sin(a) * d * 0.8, 0.008 + i * 0.001), brick, raw.darkened(rng.randf_range(0.0, 0.25)), Vector3(0, 0, rng.randf() * TAU))
	# the hole it punched (dark) and the pocks round it
	k.plate(Vector3(r * 0.42, r * 0.34, 0.01), Vector3(c.x, c.y, 0.02), "plain_dark", Color(0.05, 0.045, 0.04), Vector3(0, 0, rng.randf() * TAU))
	pocks(k, c, r * 2.6, rng.randi_range(10, 18), chips, rng, gaps, reach)


## Bullet strikes on a face: `count` chips round `c` within `spread`, each a
## flake of the face knocked off (the fresh `raw` under it) round a dark hole;
## none in the openings (`gaps`) or further than `reach` from the middle.
static func pocks(k: BuildingKit, c: Vector2, spread: float, count: int, raw: Color, rng: RandomNumberGenerator, gaps: Array = [], reach := INF) -> void:
	for i in count:
		var p := c + Vector2(rng.randfn(0.0, spread * 0.45), rng.randfn(0.0, spread * 0.35))
		var s := rng.randf_range(0.05, 0.1)
		var inside := p.y < 0.4 or p.y > 2.8 or absf(p.x) > reach - s
		for g: Rect2 in gaps:
			inside = inside or g.grow(s).has_point(p)
		if inside:
			continue
		var turn := Basis(Vector3.BACK, rng.randf() * TAU)
		k.part(_flake(), "plain", Transform3D(turn.scaled(Vector3(s, s * rng.randf_range(0.7, 1.0), 1.0)), Vector3(p.x, p.y, 0.005)), raw.darkened(rng.randf_range(0.0, 0.15)), false)
		k.part(_flake(), "plain_dark", Transform3D(turn.scaled(Vector3(s * 0.34, s * 0.34, 1.0)), Vector3(p.x, p.y, 0.009)), Color(0.05, 0.045, 0.04), false)


## A flake knocked off a face: a jagged outline a unit across, 8 mm thick.
static func _flake() -> ArrayMesh:
	var o := PackedVector2Array()
	for i in 9:
		var a := TAU * i / 9.0
		var r := 0.5 * (0.62 + 0.38 * absf(sin(i * 2.3 + 0.7)))
		o.append(Vector2(cos(a), sin(a)) * r)
	return BuildingKit.extrusion("flake", o, 0.008)


## Planks nailed across a window from outside (`c` its middle, `size` the
## opening), weathered grey: two or three with gaps between, so it's still a
## window a man can see and shoot through.
static func boards(k: BuildingKit, c: Vector3, size: Vector2, rng: RandomNumberGenerator) -> void:
	var wood := Color(0.47, 0.4, 0.32).darkened(rng.randf_range(0.0, 0.25))
	var n := rng.randi_range(2, 3)
	for i in n:
		var y := c.y + size.y * (0.32 if i == 0 else (-0.3 if i == 1 else 0.0))
		var tilt := rng.randf_range(-0.07, 0.07) if i < 2 else rng.randf_range(0.42, 0.55) * (1.0 if rng.randf() < 0.5 else -1.0)
		var ln := (size.x + 0.26) / cos(tilt) if i < 2 else size.y / sin(absf(tilt)) * 0.9
		k.plate(Vector3(ln, rng.randf_range(0.15, 0.2), 0.026), Vector3(c.x, y, 0.035 + i * 0.027), "wood", wood.lightened(rng.randf_range(-0.05, 0.08)), Vector3(0, 0, tilt), true)


## Sandbags laid along a window's sill (`c` the window's middle, `size` its
## opening), two courses: a firing position somebody made of it.
static func sill_bags(k: BuildingKit, c: Vector3, size: Vector2, rng: RandomNumberGenerator) -> void:
	var y := c.y - size.y * 0.5
	var col := Color(0.55, 0.49, 0.34)
	var per := maxi(2, int(size.x / 0.42))
	for row in 2:
		var count := per if row == 0 else per - 1
		for i in count:
			var x := c.x + (float(i) - (count - 1) * 0.5) * size.x / per
			k.sack(Vector3(size.x / per + 0.02, 0.14, 0.24), Vector3(x, y + 0.07 + row * 0.13, 0.0), col.darkened(rng.randf_range(0.0, 0.18)), Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.08, 0.08), 0))


## Straw strewn over a barn's floor (`size` its slab, `top` its height),
## thickest along the walls where it's swept: flat, so nobody trips on it.
static func straw(k: BuildingKit, size: Vector3, top: float, rng: RandomNumberGenerator) -> void:
	var hx := size.x * 0.5 - 0.3
	var hz := size.z * 0.5 - 0.3
	for i in rng.randi_range(14, 22):
		var edge := rng.randf() < 0.6
		var p := Vector3(rng.randf_range(-hx, hx), 0, rng.randf_range(-hz, hz))
		if edge:
			if rng.randf() < 0.5:
				p.x = signf(p.x) * (hx - rng.randf_range(0.0, 0.5))
			else:
				p.z = signf(p.z) * (hz - rng.randf_range(0.0, 0.5))
		var s := Vector2(rng.randf_range(0.5, 1.4), rng.randf_range(0.3, 0.8))
		k.plate(Vector3(s.x, 0.012, s.y), p + Vector3(0, top + 0.006 + i * 0.0005, 0), "plain", Color(0.72, 0.62, 0.36).darkened(rng.randf_range(0.0, 0.25)), Vector3(0, rng.randf() * TAU, 0))


## A heap of rubble where a wall came down, `L` long and `D` deep, standing
## on y = 0 (its cover is the boxes Structure gives it: about 0.7 m high, a
## metre at its crown off to one side): a mound of broken masonry and
## dust, lumps of brick, concrete and plaster on it, a charred joist or two and
## bent reinforcing rods sticking out. `made` says what the wall that came
## down was built of (BuildingMaterials' finish; `brick` the colour of its
## brick or stone, `face` its render's): a brick or rendered wall's heap is
## its own bricks, whole, broken and still mortared together, and lumps of
## its mortar, slabs of its render among them, the dust brick-red and
## grey-buff; a stone wall's its stones; a weatherboarded one's its boards
## and studs burned to charcoal, on ash, a few tiles from its roof among them.
## Without it, brick and stone and concrete. Its mound is lumpy, pieces lying
## down its slopes and out round its foot as well as on top.
static func heap(k: BuildingKit, length: float, depth: float, rng: RandomNumberGenerator, made := "", brick := Color(0.5, 0.29, 0.22), face: Variant = null) -> void:
	var bricky := made in ["brick", "render"]
	var stony := made == "stone"
	var burned := made == "boards"
	var nx := maxi(10, int(length / 0.16))
	var nz := maxi(7, int(depth / 0.15))
	var ph := rng.randf() * TAU
	# Seen from above it is no oblong: its corners are rounded off and its foot
	# runs in and out, or strewn heaps look like tiles dropped on the grass.
	var bend := func(p: Vector3) -> Vector3:
		var u := clampf(p.x / (length * 0.5), -1.1, 1.1)
		var w := clampf(p.z / (depth * 0.5), -1.1, 1.1)
		var q := Vector2(u * sqrt(1.0 - w * w * 0.42), w * sqrt(1.0 - u * u * 0.42))
		var way := q.angle()
		q *= 1.02 + minf(q.length(), 1.0) * (0.09 * sin(way * 2.0 + ph) + 0.08 * sin(way * 3.0 + ph * 2.0) + 0.05 * sin(way * 7.0 + ph * 3.0))
		return Vector3(q.x * length * 0.5, p.y, q.y * depth * 0.5)
	var cx := length * 0.15
	var lumps := PackedFloat32Array()
	for i in (nx + 1) * (nz + 1):
		lumps.append(rng.randf_range(-0.12, 0.12))
	# (and lumps under the dust as big as a barrow-load: a few low humps of
	# their own on its flanks)
	var humps: Array[Vector4] = []
	for i in rng.randi_range(4, 7):
		humps.append(Vector4(rng.randf_range(-length * 0.42, length * 0.42), rng.randf_range(-depth * 0.34, depth * 0.34), rng.randf_range(0.16, 0.38), rng.randf_range(0.22, 0.5)))
	var at := func(i: int, j: int) -> Vector3:
		var x := -length * 0.5 + length * i / nx
		var z := -depth * 0.5 + depth * j / nz
		var ex := absf(x) / (length * 0.5)
		var ez := absf(z) / (depth * 0.5)
		var body := 0.62 * (1.0 - pow(ex, 3.0)) * (1.0 - pow(ez, 2.5))
		var crown := 0.8 * exp(-(pow((x - cx) / (length * 0.32), 4.0) + pow((z - 0.1) / maxf(0.6, depth * 0.36), 4.0))) * (1.0 - pow(ez, 2.5))
		for hp: Vector4 in humps:
			body = maxf(body, hp.w * exp(-(pow(x - hp.x, 2.0) + pow(z - hp.y, 2.0)) / (hp.z * hp.z)) * (1.0 - pow(ez, 2.5)) * (1.0 - pow(ex, 3.0)))
		var rough := 0.0 if i == 0 or j == 0 or i == nx or j == nz else lumps[j * (nx + 1) + i] + 0.04 * sin(x * 6.0 + ph)
		# (its foot straggles: no straight edge where it meets the ground)
		if i == 0 or i == nx:
			x -= signf(x) * absf(lumps[j * (nx + 1) + i]) * 1.2
		if j == 0 or j == nz:
			z -= signf(z) * absf(lumps[j * (nx + 1) + i]) * 1.1
		return bend.call(Vector3(x, maxf(0.0, maxf(body, crown) + rough), z))
	# (its surface shaded smooth across the grid, not in facets: dust and
	# small broken stuff, the concrete photograph's grit, which no slope
	# draws out into streaks)
	var pts := PackedVector3Array()
	for j in nz + 1:
		for i in nx + 1:
			pts.append(at.call(i, j))
	var nrm := PackedVector3Array()
	for j in nz + 1:
		for i in nx + 1:
			var dx: Vector3 = pts[j * (nx + 1) + mini(i + 1, nx)] - pts[j * (nx + 1) + maxi(i - 1, 0)]
			var dz: Vector3 = pts[mini(j + 1, nz) * (nx + 1) + i] - pts[maxi(j - 1, 0) * (nx + 1) + i]
			var nm := dz.cross(dx).normalized()
			nrm.append(nm if nm.y >= 0.0 else -nm)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for j in nz:
		for i in nx:
			var q := [j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i]
			for tri: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				var a: Vector3 = pts[tri[0]]
				var b: Vector3 = pts[tri[1]]
				var c: Vector3 = pts[tri[2]]
				if (b - a).cross(c - a).y > 0.0:
					v.append_array([a, c, b])
					n.append_array([nrm[tri[0]], nrm[tri[2]], nrm[tri[1]]])
				else:
					v.append_array([a, b, c])
					n.append_array([nrm[tri[0]], nrm[tri[1]], nrm[tri[2]]])
	k.part(BuildingKit._commit(v, n), "debris", Transform3D.IDENTITY, Color(0.24, 0.23, 0.22) if burned else (brick.lerp(MORTAR, 0.6).darkened(0.25) if bricky or stony else Color(0.38, 0.35, 0.31)))
	var top := func(x: float, z: float) -> float:
		var p: Vector3 = at.call(clampi(roundi((x / length + 0.5) * nx), 0, nx), clampi(roundi((z / depth + 0.5) * nz), 0, nz))
		return p.y
	# lumps of brick (some still mortared together) and of concrete and stone
	# (a brick wall's in bricks: half as many again, as they're smaller than
	# lumps, for as much brick on the heap)
	var lumps_n := rng.randi_range(22, 32) if burned else rng.randi_range(36, 44) * maxi(2, roundi(length))
	for i in lumps_n + (lumps_n >> 1) if bricky else lumps_n:
		var x := rng.randf_range(-length * 0.5, length * 0.5)
		var z := rng.randf_range(-depth * 0.47, depth * 0.47)
		if i % 3 == 0 and not burned:
			# (thickest over the crown, where the wall came down on itself)
			x = clampf(rng.randfn(cx, length * 0.2), -length * 0.45, length * 0.45)
			z = clampf(rng.randfn(0.1, depth * 0.2), -depth * 0.4, depth * 0.4)
		# (a few big ones, most of them small)
		var s := rng.randf_range(0.8, 2.0) if burned else lerpf(0.6, 2.8, pow(rng.randf(), 2.0))
		var roll := rng.randf()
		if burned:
			var turn := Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
			var y := float(top.call(x, z)) + 0.01
			if roll < 0.55:
				# (a board burned through, charcoal both faces)
				k.block(Vector3(rng.randf_range(0.3, 0.9), 0.022, rng.randf_range(0.1, 0.16)), bend.call(Vector3(x, y + 0.011, z)), "charred", Color(0.12, 0.11, 0.1).lerp(Color(0.24, 0.22, 0.2), rng.randf_range(0.0, 0.5)), turn, false)
			elif roll < 0.8:
				# (a stud's charred length)
				k.block(Vector3(rng.randf_range(0.5, 1.3), 0.095, 0.045), bend.call(Vector3(x, y + 0.04, z)), "charred", Color(0.11, 0.1, 0.09), turn, false)
			elif roll < 0.92:
				# (a tile off its roof)
				k.block(Vector3(0.27, 0.014, 0.19), bend.call(Vector3(x, y + 0.007, z)), "paint", Color(0.5, 0.24, 0.16).darkened(rng.randf_range(0.1, 0.45)), turn, false)
			else:
				# (a lump of ash and cinder)
				k.block(Vector3(0.12, 0.06, 0.1) * s, bend.call(Vector3(x, y, z)), "concrete", Color(0.26, 0.25, 0.24).darkened(rng.randf_range(0.0, 0.3)), turn, false)
			continue
		if bricky or stony:
			var turn := Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
			# (half bedded in the dust, some of them)
			var y := maxf(float(top.call(x, z)) + rng.randf_range(0.0, 0.05), 0.05 * s)
			if stony:
				# (its stones, broken and whole)
				k.block(Vector3(0.18, 0.09, 0.13) * s, bend.call(Vector3(x, y, z)), "fieldstone_cap", brick.darkened(rng.randf_range(-0.06, 0.2)), turn, false)
			elif roll < 0.85:
				# (its own bricks: half ones, whole ones, two still mortared
				# together)
				piece(k, bend.call(Vector3(x, y, z)), turn, brick.darkened(rng.randf_range(-0.05, 0.25)), 0 if s < 1.1 else (1 if s < 1.7 else 2))
			else:
				# (a crumbling lump of its mortar)
				lump(k, "block", bend.call(Vector3(x, y, z)), Vector3(0.12, 0.06, 0.1) * s, turn, MORTAR.darkened(rng.randf_range(0.0, 0.2)))
			continue
		var col := Color(0.5, 0.29, 0.22) if roll < 0.55 else (Color(0.55, 0.54, 0.5) if roll < 0.85 else Color(0.62, 0.58, 0.5))
		# (at the heap's foot on the ground, not into it)
		lump(k, "brick" if roll < 0.55 else "block", bend.call(Vector3(x, maxf(float(top.call(x, z)) + 0.05, 0.07 * s), z)), Vector3(0.2, 0.08, 0.13) * s if roll < 0.55 else Vector3(0.22, 0.13, 0.19) * s,
			Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)), col.darkened(rng.randf_range(0.0, 0.3)).lerp(Color(0.5, 0.48, 0.44), 0.25))
	# down its slopes and along its foot, all the way round: what rolled down
	# the heap and stopped against the ground, one lump by the next, so its
	# dust never ends in a bare edge
	var rolled := RandomNumberGenerator.new()
	rolled.seed = rng.seed + 5
	for i in roundi((length + depth) * 2.0 / 0.075) if not burned and not stony else 0:
		var along := rolled.randf() * (length + depth)
		var far := 1.0 if i % 2 == 0 else -1.0
		var x := along - length * 0.5 if along < length else far * length * rolled.randf_range(0.36, 0.5)
		var z := far * depth * (rolled.randf_range(0.46, 0.52) if i % 5 < 3 else rolled.randf_range(0.22, 0.46)) if along < length else along - length - depth * 0.5
		var s := lerpf(0.9, 2.4, pow(rolled.randf(), 1.6))
		var turn := Vector3(rolled.randf_range(-0.4, 0.4), rolled.randf() * TAU, rolled.randf_range(-0.4, 0.4))
		var y := maxf(float(top.call(x, z)) + 0.02, 0.045 * s)
		if rolled.randf() < (0.7 if bricky else 0.3):
			piece(k, bend.call(Vector3(x, y, z)), turn, (brick if bricky else Color(0.5, 0.29, 0.22)).darkened(rolled.randf_range(0.0, 0.25)), 1 if s < 1.7 else 2)
		else:
			lump(k, "block", bend.call(Vector3(x, y, z)), Vector3(0.2, 0.12, 0.17) * s, turn, (MORTAR if bricky else Color(0.52, 0.5, 0.45)).darkened(rolled.randf_range(0.0, 0.25)))
	# great pieces of the wall that came down whole, bedded in the rest: of
	# its brickwork, or cast concrete with its bars torn out of it
	for i in rng.randi_range(2, 3) + roundi(length * 1.5) if not burned and not stony else 0:
		var x := rng.randf_range(-length * 0.38, length * 0.38)
		var z := rng.randf_range(-depth * 0.3, depth * 0.3)
		var thing: String = "brickwork" if bricky or rng.randf() < 0.45 else (["concrete", "slab"][rng.randi() % 2])
		var size: Vector3 = (LUMPS[thing][1] as Vector3) * rng.randf_range(0.5, 1.0)
		lump(k, thing, bend.call(Vector3(x, float(top.call(x, z)) + size.y * 0.1, z)), size, Vector3(rng.randf_range(-0.45, 0.45), rng.randf() * TAU, rng.randf_range(-0.45, 0.45)),
			(brick if thing == "brickwork" else Color(0.5, 0.47, 0.42)).darkened(rng.randf_range(0.0, 0.15)), true)
	# slabs of plaster, still painted on one side (a burned barn has none)
	for i in rng.randi_range(3, 6) if not burned else 0:
		var x := rng.randf_range(-length * 0.4, length * 0.4)
		var z := rng.randf_range(-depth * 0.35, depth * 0.35)
		# (outside, the render, painted on its face, where the wall had it)
		var slab: Color = face if face is Color and rng.randf() < 0.5 else Color(0.74, 0.69, 0.6)
		lump(k, "plaster", bend.call(Vector3(x, float(top.call(x, z)) + 0.03, z)), Vector3(rng.randf_range(0.35, 0.7), rng.randf_range(0.06, 0.12), rng.randf_range(0.25, 0.55)),
			Vector3(rng.randf_range(-0.45, 0.45), rng.randf() * TAU, rng.randf_range(-0.45, 0.45)), slab.darkened(rng.randf_range(0.0, 0.2)), true)
	# a joist or two, charred or bare, run up out of the heap
	# (lying on the heap, one end buried in it and the other resting on it
	# or on the ground at its foot: nothing holds a joist up in the air)
	for i in rng.randi_range(1, 2):
		var x := rng.randf_range(-length * 0.3, length * 0.3)
		var z := rng.randf_range(-depth * 0.2, depth * 0.2)
		var base: Vector3 = bend.call(Vector3(x, float(top.call(x, z)) - 0.05, z))
		var yaw := rng.randf() * TAU
		var rise := rng.randf_range(0.25, 0.6)
		var ln := rng.randf_range(1.1, 1.9)
		var tip := base + Vector3(cos(yaw), 0.0, sin(yaw)) * ln * cos(rise)
		tip.x = clampf(tip.x, -length * 0.5 - 0.2, length * 0.5 + 0.2)
		tip.z = clampf(tip.z, -depth * 0.5 - 0.2, depth * 0.5 + 0.2)
		tip.y = float(top.call(clampf(tip.x, -length * 0.5, length * 0.5), clampf(tip.z, -depth * 0.5, depth * 0.5))) + 0.05
		var charred := rng.randf() < 0.5 or burned
		k.bar(base, tip, 0.14, 0.09, "charred" if charred else "wood_dark", Color(0.12, 0.11, 0.1) if charred else Color(0.36, 0.27, 0.18))
	# reinforcing rods bent out of a lump of concrete (none in timber)
	for i in rng.randi_range(0, 3) if not burned else 0:
		var x := rng.randf_range(-length * 0.35, length * 0.35)
		var z := rng.randf_range(-depth * 0.3, depth * 0.3)
		var a: Vector3 = bend.call(Vector3(x, float(top.call(x, z)), z))
		var b := a + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.3, 0.55), rng.randf_range(-0.2, 0.2))
		var c := b + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.1, 0.15), rng.randf_range(-0.35, 0.35))
		var rust := Color(0.36, 0.22, 0.14)
		k.rod(a, b, 0.012, "metal_dark", rust, 4, false)
		k.rod(b, c, 0.012, "metal_dark", rust, 4, false)


## A tarpaulin's colours: blue and grey-blue sheet, green, brown, orange, all
## faded by the sun.
const TARPS := [Color(0.22, 0.38, 0.6), Color(0.3, 0.42, 0.55), Color(0.29, 0.36, 0.25), Color(0.47, 0.42, 0.32), Color(0.62, 0.38, 0.16)]


## A tarpaulin pulled over a hole in a roof, in a kit lying on the slope (-z
## down it, `eave` how far down the slope the eave is, 0 if unknown; `room`
## the most it may spread either side, short of a hip): the sheet heaped over
## the broken tiles under it, drawn into ridges between the weights holding
## it down (old tyres, a sandbag, a batten along its top edge) and creased by
## the wind, its edges pulled in between the corners, its hem a darker band
## with eyelets at the corners; cords from the lower two run down the tiles and
## over the eave.
static func tarp(k: BuildingKit, rng: RandomNumberGenerator, eave := 0.0, room := INF) -> void:
	var t := RandomNumberGenerator.new()
	t.seed = rng.randi()
	var sx := minf(t.randf_range(1.9, 2.7), room * 2.0)
	var sz := t.randf_range(1.5, 2.1)
	if sx < 1.0:
		return
	var col: Color = TARPS[t.randi() % TARPS.size()].darkened(t.randf_range(0.0, 0.12))
	var tk := k.at_point(Vector3.ZERO, Vector3(0, t.randf_range(-0.06, 0.06), 0))
	var hx := sx * 0.5
	var hz := sz * 0.5
	# where it's weighted: a tyre near each lower corner, one or two more
	# and a sandbag on it, none on top of another; the batten holds the top
	var weights: Array = []  # [where, how wide it presses, a sandbag]
	for cx: float in [-1.0, 1.0]:
		weights.append([Vector2(cx * (hx - t.randf_range(0.3, 0.4)), -(hz - t.randf_range(0.3, 0.4))), 0.34, false])
	for i in t.randi_range(2, 3):
		for attempt in 8:
			var p := Vector2(t.randf_range(-0.32, 0.32) * sx, t.randf_range(-0.15, 0.32) * sz)
			var clear := true
			for w: Array in weights:
				if (w[0] as Vector2).distance_to(p) < 0.75:
					clear = false
			if clear:
				weights.append([p, 0.32, i == 0])
				break
	var heap_v := Vector2(t.randf_range(-0.15, 0.15) * sx, t.randf_range(-0.1, 0.15) * sz)
	var creases: Array = []
	for i in 4:
		var a := t.randf() * TAU
		creases.append([Vector2(cos(a), sin(a)) * t.randf_range(6.0, 12.0), t.randf() * TAU, t.randf_range(0.01, 0.022)])
	var height := func(x: float, z: float) -> float:
		var u := x / hx
		var v := z / hz
		var q := Vector2(x, z)
		# heaped over the broken battens and tiles under it, highest over the hole
		var y := 0.06 * maxf(0.0, (1.0 - u * u) * (1.0 - v * v)) + 0.08 * exp(-(pow((x - heap_v.x) / 0.5, 2.0) + pow((z - heap_v.y) / 0.4, 2.0)))
		for c: Array in creases:
			y += float(c[2]) * sin((c[0] as Vector2).dot(q) + float(c[1]))
		# pulled taut into a ridge between each pair of weights
		for i in weights.size():
			for j in range(i + 1, weights.size()):
				var a: Vector2 = weights[i][0]
				var b: Vector2 = weights[j][0]
				var ab := b - a
				var f := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var off := q.distance_to(a + ab * f)
				y += 0.03 * exp(-pow(off / 0.07, 2.0)) * sin(f * PI)
		# the edges lie on the tiles, lifting a little between the weights
		var edge := minf(hx - absf(x), hz - absf(z))
		y = y * smoothstep(0.0, 0.25, edge) + 0.012 * (1.0 + sin(x * 4.0 + z * 3.0)) * (1.0 - smoothstep(0.0, 0.2, edge))
		for w: Array in weights:
			var d: float = (w[0] as Vector2).distance_to(q)
			y = lerpf(y, 0.0, exp(-pow(d / float(w[1]), 2.0)))
		return 0.014 + maxf(0.0, y)
	# (its edges pulled in between the corners, as a sheet held by its corners is)
	var drawn := func(x: float, z: float) -> Vector2:
		var u := x / hx
		var v := z / hz
		return Vector2(x - signf(x) * 0.07 * (1.0 - v * v) * pow(absf(u), 6.0), z - signf(z) * 0.06 * (1.0 - u * u) * pow(absf(v), 6.0))
	# the sheet on a grid, its outermost band the hem
	var xs := PackedFloat32Array([-hx, -hx + 0.045])
	var zs := PackedFloat32Array([-hz, -hz + 0.045])
	var nx := maxi(10, int(sx / 0.11))
	var nz := maxi(8, int(sz / 0.11))
	for i in range(1, nx):
		xs.append(lerpf(-hx + 0.045, hx - 0.045, float(i) / nx))
	for j in range(1, nz):
		zs.append(lerpf(-hz + 0.045, hz - 0.045, float(j) / nz))
	xs.append_array([hx - 0.045, hx])
	zs.append_array([hz - 0.045, hz])
	var pts: Array = []
	var nrm: Array = []
	for j in zs.size():
		var row := PackedVector3Array()
		var nrow := PackedVector3Array()
		for i in xs.size():
			var x := xs[i]
			var z := zs[j]
			var at: Vector2 = drawn.call(x, z)
			row.append(Vector3(at.x, float(height.call(x, z)), at.y))
			var e := 0.025
			var dx: float = float(height.call(x + e, z)) - float(height.call(x - e, z))
			var dz: float = float(height.call(x, z + e)) - float(height.call(x, z - e))
			nrow.append(Vector3(-dx / (2.0 * e), 1.0, -dz / (2.0 * e)).normalized())
		pts.append(row)
		nrm.append(nrow)
		Mats.breathe()  # (a sheet is some 600 points: a slice may hand back between rows)
	var body_v := PackedVector3Array()
	var body_n := PackedVector3Array()
	var hem_v := PackedVector3Array()
	var hem_n := PackedVector3Array()
	var last_i := xs.size() - 2
	var last_j := zs.size() - 2
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			var hem := i == 0 or j == 0 or i == last_i or j == last_j
			var v := hem_v if hem else body_v
			var n := hem_n if hem else body_n
			var r0: PackedVector3Array = pts[j]
			var r1: PackedVector3Array = pts[j + 1]
			var m0: PackedVector3Array = nrm[j]
			var m1: PackedVector3Array = nrm[j + 1]
			Res.tri(v, n, r0[i], r0[i + 1], r1[i + 1], m0[i], m0[i + 1], m1[i + 1])
			Res.tri(v, n, r0[i], r1[i + 1], r1[i], m0[i], m1[i + 1], m1[i])
	tk.part(BuildingKit._commit(body_v, body_n), "canvas", Transform3D.IDENTITY, col)
	tk.part(BuildingKit._commit(hem_v, hem_n), "canvas", Transform3D.IDENTITY, col.darkened(0.3), false)
	# the eyelets at its corners; cords from the lower two down to the eave
	var cord := Color(0.78, 0.74, 0.62) if t.randf() < 0.6 else Color(0.85, 0.66, 0.18)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var c2: Vector2 = drawn.call(cx * (hx - 0.05), cz * (hz - 0.05))
			var e := Vector3(c2.x, 0.02, c2.y)
			tk.part(BuildingKit.ring(0.008, 0.016), "metal", Transform3D(Basis.IDENTITY, e), Color(0.6, 0.6, 0.58), false)
			if cz < 0.0 and eave > hz + 0.2:
				var foot := Vector3(e.x + cx * t.randf_range(0.0, 0.2), 0.02, -eave)
				tk.rod(e, foot, 0.006, "canvas", cord, 4, false)
				tk.rod(foot, foot + Vector3(0, -0.18, -0.06), 0.006, "canvas", cord, 4, false)
	# the weights on it: old tyres lying flat, a sandbag, a batten along the top
	for w: Array in weights:
		var p: Vector2 = w[0]
		if w[2]:
			tk.part(SandbagWalls.pillow(), "scan_sack", Transform3D(Basis.from_euler(Vector3(t.randf_range(-0.08, 0.08), t.randf() * TAU, 0)) * Basis.from_scale(Vector3(0.52, 0.18, 0.32)), Vector3(p.x, 0.09, p.y)), Color(0.55, 0.49, 0.34))
		else:
			var tilt := Basis.from_euler(Vector3(t.randf_range(-0.07, 0.07), t.randf() * TAU, t.randf_range(-0.07, 0.07)))
			tk.scan("tyre", Transform3D(tilt * Basis.from_scale(Vector3(0.74, 0.65, 0.74)), Vector3(p.x, 0.0, p.y)))
	if t.randf() < 0.6:
		tk.bar(Vector3(-hx + 0.08, 0.035, hz - 0.12), Vector3(hx - 0.08, 0.035, hz - 0.12), 0.07, 0.035, "wood", Color(0.46, 0.38, 0.27))


## A hole in a roof, in a kit lying on the slope: the dark of the loft, the
## battens across it, broken tiles at its edges.
static func hole(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	var size := Vector2(rng.randf_range(0.8, 1.4), rng.randf_range(0.6, 1.1))
	k.plate(Vector3(size.x, 0.006, size.y), Vector3(0, 0.003, 0), "plain_dark", Color(0.03, 0.025, 0.02))
	for i in 3:
		k.bar(Vector3(-size.x * 0.55, 0.012, (i - 1) * size.y * 0.3), Vector3(size.x * 0.55, 0.012, (i - 1) * size.y * 0.3), 0.04, 0.025, "wood", Color(0.42, 0.32, 0.2), false)
	for i in rng.randi_range(3, 6):
		var a := rng.randf() * TAU
		k.plate(Vector3(0.2, 0.014, 0.14), Vector3(cos(a) * size.x * 0.52, 0.01, sin(a) * size.y * 0.52), "paint", Color(0.48, 0.22, 0.14), Vector3(rng.randf_range(-0.3, 0.3), a, 0))


## A crack in the render from the corner of an opening at `from` (face x, y),
## where a wall is weakest and a house settles or a blast shook it: it runs
## off at a slant, `side` (-1 or +1) the way it leans, stepping as it goes, up
## to `top` (or down to the plinth, given a lower `top`), in short dark runs
## of hairline. `col` the wall's. Flat to the face, so cover is as it was.
static func crack(k: BuildingKit, from: Vector2, side: float, top: float, col: Color, rng: RandomNumberGenerator) -> void:
	var p := from
	var up := 1.0 if top > from.y else -1.0
	var dark := col.darkened(0.55)
	for i in 8:
		if (top - p.y) * up <= 0.05:
			break
		var a := deg_to_rad(rng.randf_range(35.0, 70.0))
		var run := minf(rng.randf_range(0.12, 0.3), absf(top - p.y) / sin(a))
		var q := p + Vector2(side * cos(a), up * sin(a)) * run
		k.plate(Vector3(run + 0.01, 0.009 if i < 3 else 0.006, 0.003), Vector3((p.x + q.x) * 0.5, (p.y + q.y) * 0.5, 0.0045), "plaster", dark, Vector3(0, 0, (q - p).angle()))
		p = q


## Tiles shaken off a pitched roof by the blasts round about, or slipped as
## their nails rusted through, in a slope's frame (`k`: y out of the slope, x
## along it, `down` the way down it along z): a gap or two along a course where
## the felt shows dark, and as often as not the tile that came out lying
## askew a little way below, caught on the ones under it. `col` the tiles'.
static func slipped(k: BuildingKit, rng: RandomNumberGenerator, col: Color, down: float) -> void:
	var gaps := rng.randi_range(1, 3)
	var x0 := -(gaps - 1) * TILE.x * 0.5
	for i in gaps:
		k.plate(Vector3(TILE.x - 0.02, 0.004, TILE.y - 0.02), Vector3(x0 + i * TILE.x, 0.003, 0), "roof_tile", FELT)
		if rng.randf() < 0.55:
			var at := Vector3(x0 + i * TILE.x + rng.randf_range(-0.08, 0.08), 0.02, down * rng.randf_range(0.3, 0.75))
			k.plate(Vector3(TILE.x, 0.014, TILE.y), at, "paint", col.darkened(rng.randf_range(0.0, 0.15)), Vector3(down * rng.randf_range(0.04, 0.1), rng.randf_range(-0.5, 0.5), 0))
	# (an odd one cracked in place beside them, a shade off the rest)
	if rng.randf() < 0.5:
		k.plate(Vector3(TILE.x - 0.01, 0.006, TILE.y - 0.01), Vector3(x0 + gaps * TILE.x, 0.004, 0), "paint", col.lightened(0.1))

## Where a roof was mended with newer tiles, in a slope's frame (`k`: y out of
## the slope, x along it): a run of courses a few tiles across, a shade
## brighter and warmer than the weathered ones round them (`col`), laid flush
## on the covering in whole tiles.
static func retiled(k: BuildingKit, rng: RandomNumberGenerator, col: Color) -> void:
	var across := rng.randi_range(3, 7)
	var courses := rng.randi_range(2, 4)
	var fresh := col.lerp(Color(0.6, 0.3, 0.19), 0.2).lightened(rng.randf_range(0.02, 0.07))
	k.plate(Vector3(across * TILE.x, 0.004, courses * TILE.y), Vector3(0, 0.0025, 0), "roof_tile", fresh)


## A roof tile's size on the slope (across, up), and the felt under them
## (in the tiles' own surface, as dark as it goes: a gap in the roof's shade).
const TILE := Vector2(0.27, 0.19)
const FELT := Color(0.045, 0.04, 0.037)


## Lime mortar, grey-buff: what held a brick or stone wall together, lying in
## lumps and dust where it came down.
const MORTAR := Color(0.57, 0.53, 0.46)


## The scanned lumps of a building (assets/scans/field.res): what colour each
## is in its own picture, and its size.
const LUMPS := {
	"brick": [Color(0.524, 0.417, 0.352), Vector3(0.196, 0.079, 0.187)],
	"brickwork": [Color(0.518, 0.419, 0.359), Vector3(0.707, 0.275, 0.749)],
	"concrete": [Color(0.495, 0.463, 0.413), Vector3(0.769, 0.311, 0.801)],
	"slab": [Color(0.522, 0.488, 0.435), Vector3(0.805, 0.245, 0.903)],
	"plaster": [Color(0.553, 0.481, 0.423), Vector3(0.451, 0.213, 0.5)],
	"block": [Color(0.48, 0.444, 0.393), Vector3(0.509, 0.229, 0.491)],
}


## One of LUMPS, `size` over all with its middle at `p`, turned `turn`, its
## picture brought to the colour `col`.
static func lump(k: BuildingKit, thing: String, p: Vector3, size: Vector3, turn: Vector3, col: Color, shadow := false) -> void:
	var own: Color = LUMPS[thing][0]
	var whole: Vector3 = LUMPS[thing][1]
	var plain := MaterialPresets.SCAN_PLAIN
	var tint := Color(col.r / own.r * plain.r, col.g / own.g * plain.g, col.b / own.b * plain.b)
	# (a scan stands on its foot)
	var at := Transform3D(Basis.from_euler(turn), p) * Transform3D(Basis.from_scale(size / whole), Vector3(0, -size.y * 0.5, 0))
	k.scan(thing, at, tint, shadow)


## A broken piece of a brick wall, in bricks of colour `col`, its middle at
## `p` and turned `turn`: `n` 0 half a brick, 1 a whole one, 2 two courses
## still mortared together (the upper a half brick along on the lower, the
## bed joint between them showing). Its middle is half a course over its
## underside for 0 and 1, a course for 2 (whose bricks it is between).
static func piece(k: BuildingKit, p: Vector3, turn: Vector3, col: Color, n: int) -> void:
	var sz := Vector3(0.115 if n == 0 else 0.22, 0.07, 0.11)
	if n < 2:
		lump(k, "brick", p, sz, turn, col)
		return
	var b := Basis.from_euler(turn)
	lump(k, "brick", p + b * Vector3(-0.0525, -0.0385, 0.0), sz, turn, col)
	lump(k, "brick", p + b * Vector3(0.0525, 0.0385, 0.0), sz, turn, col.darkened(0.06))
	k.block(Vector3(0.19, 0.012, 0.092), p + b * Vector3(0.0525, 0.0, 0.0), "concrete", MORTAR, turn, false)


## What a ruined or shelled house sheds at the foot of a wall `length` long,
## in its face kit (+z out, y = 0 the ground): lumps of brick and render,
## flakes of plaster, shards of roof tile, splinters of timber and glass,
## thickest near the wall and thinning out to a metre and a half from it,
## all lying flat (a man walks over it, nothing stands where he would).
## `wall` is the wall's own colour, for the render that came off it. `made`
## says what the wall was built of (BuildingMaterials' finish, with `brick`
## the colour of its brick or stone): a brick or rendered wall drops its
## own bricks, whole and broken and a few still mortared together, and
## grey-buff crumbs of mortar (a rendered one flakes of its render, painted
## side up); a stone one its stones; a weatherboarded one charred ends of
## its boards and flakes of its blistered paint. Without it, lumps of stone
## and brick.
static func spill(k: BuildingKit, length: float, wall: Color, rng: RandomNumberGenerator, made := "", brick := Color(0.55, 0.3, 0.22)) -> void:
	var hx := length * 0.5 - 0.15
	var near := func() -> float: return 0.15 + pow(rng.randf(), 1.8) * 1.4
	for i in rng.randi_range(7, 12):
		var s := rng.randf_range(0.07, 0.15)
		var p := Vector3(rng.randf_range(-hx, hx), s * 0.35, near.call())
		if made in ["brick", "render", "stone", "boards"]:
			var turn := Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0)
			if made == "boards":
				# (a board's end burned off, charcoal through)
				k.block(Vector3(s * 2.6, 0.022, s * 1.1), Vector3(p.x, 0.012, maxf(p.z, 0.22)), "charred", Color(0.12, 0.11, 0.1).lerp(Color(0.24, 0.22, 0.2), rng.randf_range(0.0, 0.5)), turn, false)
			elif made == "stone":
				# (a stone of it, or a piece of one)
				k.block(Vector3(s * 1.6, s * 0.8, s * 1.1), Vector3(p.x, s * 0.32, p.z), "fieldstone_cap", brick.darkened(rng.randf_range(-0.06, 0.2)), turn, false)
			elif i % 4 == 3:
				# (a lump of the mortar it was laid in)
				lump(k, "block", Vector3(p.x, s * 0.24, p.z), Vector3(s * 1.2, s * 0.6, s), turn, MORTAR.darkened(rng.randf_range(0.0, 0.2)))
			else:
				# (a brick, half of one, or two still mortared together)
				var n: int = [0, 1, 1, 2][rng.randi() % 4]
				piece(k, Vector3(p.x, 0.027 + (0.0385 if n == 2 else 0.0), p.z), turn, brick.darkened(rng.randf_range(-0.05, 0.2)), n)
			continue
		lump(k, "block" if i % 3 != 0 else "brick", p, Vector3(s * 1.5, s * 0.8, s), Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0),
			Color(0.58, 0.55, 0.5).darkened(rng.randf_range(0.0, 0.3)) if i % 3 != 0 else Color(0.55, 0.3, 0.22))
	for i in rng.randi_range(4, 8):
		# (render off a rendered wall, painted side up; off brick or stone,
		# crumbs of the mortar)
		var flake: Color = wall if made == "render" else (MORTAR if made in ["brick", "stone"] else (wall.darkened(0.35) if made == "boards" else wall.lerp(Color(0.8, 0.78, 0.72), 0.4)))
		k.plate(Vector3(rng.randf_range(0.1, 0.32), 0.018, rng.randf_range(0.08, 0.2)), Vector3(rng.randf_range(-hx, hx), 0.012, near.call()), "plaster",
			flake.darkened(rng.randf_range(0.0, 0.2)), Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1)))
	for i in rng.randi_range(4, 9):
		k.plate(Vector3(rng.randf_range(0.1, 0.22), 0.014, rng.randf_range(0.08, 0.16)), Vector3(rng.randf_range(-hx, hx), 0.01, near.call()), "paint",
			Color(0.5, 0.24, 0.16).darkened(rng.randf_range(0.0, 0.35)), Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15)))
	for i in rng.randi_range(0, 2):
		var ln := rng.randf_range(0.5, 1.2)
		var x := rng.randf_range(-hx, hx) * 0.55
		var z: float = near.call() + 0.3
		var kind := "wood_dark" if rng.randf() < 0.5 else "burnt"
		var col := Color(0.36, 0.27, 0.18) if rng.randf() < 0.5 else CHAR
		var skew := rng.randf_range(-0.45, 0.45)
		# (lying roughly along the wall, as it fell from it, its far end no
		# further out than the rest)
		z = minf(z, 1.8 - absf(sin(skew)) * ln * 0.5)
		k.box(Vector3(0.06, 0.04, ln), Vector3(x, 0.02, z), kind, col, Vector3(0, PI * 0.5 + skew, 0), false)
	for i in rng.randi_range(3, 6):
		k.plate(Vector3(rng.randf_range(0.04, 0.1), 0.004, rng.randf_range(0.03, 0.08)), Vector3(rng.randf_range(-hx, hx), 0.006, near.call() * 0.6), "glass", BuildingOpenings.GLASS, Vector3(0, rng.randf() * TAU, 0))


## Broken glass on the ground under a shot-out window `w` wide at `x`, in the
## wall's face kit: shards out to most of a metre from the wall.
static func shards(k: BuildingKit, x: float, w: float, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(5, 10):
		k.plate(Vector3(rng.randf_range(0.04, 0.12), 0.004, rng.randf_range(0.03, 0.09)), Vector3(x + rng.randf_range(-w * 0.55, w * 0.55), 0.006, 0.12 + pow(rng.randf(), 1.5) * 0.7),
			"glass", BuildingOpenings.GLASS, Vector3(0, rng.randf() * TAU, 0))


## The floor of a house that burned and fell in, `size` its footprint, its
## top at `top`: a film of grey ash over most of it, the tiles showing
## through here and there, and darker drifts of soot and ash where the fire
## was hottest, all of no shape; the
## rafters that came down with the roof, burned through into two or three
## lengths each and lying askew, an end up on the rubble; broken tiles, the
## ceiling's plaster in lumps and slabs, charred laths, glass.
static func ruin(k: BuildingKit, size: Vector3, top: float, rng: RandomNumberGenerator) -> void:
	var hx := size.x * 0.5 - 0.6
	var hz := size.z * 0.5 - 0.6
	# (the film: broad drifts laid one over another, a millimetre apart)
	# (inside the walls, however it lies: see ash)
	var within := func(r: float) -> Vector2:
		var reach := r * 1.15
		return Vector2(maxf(size.x * 0.5 - 0.25 - reach, 0.0), maxf(size.z * 0.5 - 0.25 - reach, 0.0))
	var film := rng.randi_range(11, 15)
	for i in film:
		var r := minf(rng.randf_range(1.2, 2.5), minf(size.x, size.z) * 0.5 / 1.15 - 0.25)
		var span: Vector2 = within.call(r)
		ash(k, Vector3(rng.randf_range(-span.x, span.x), top + 0.001 + i * 0.0008, rng.randf_range(-span.y, span.y)), Vector2(r, r * rng.randf_range(0.6, 0.95)),
			Color(0.31, 0.3, 0.29).darkened(rng.randf_range(0.0, 0.18)), rng, Color(0.17, 0.165, 0.16))
	for i in rng.randi_range(4, 6):
		var r := minf(rng.randf_range(0.6, 1.4), minf(size.x, size.z) * 0.5 / 1.15 - 0.25)
		var span: Vector2 = within.call(r)
		ash(k, Vector3(rng.randf_range(-span.x, span.x), top + 0.0012 + film * 0.0008 + i * 0.0008, rng.randf_range(-span.y, span.y)), Vector2(r, r * rng.randf_range(0.55, 0.9)),
			CHAR.lerp(Color(0.34, 0.33, 0.31), rng.randf_range(0.1, 0.5)), rng, Color(0.2, 0.195, 0.188))
	for i in rng.randi_range(2, 4):
		var ln := rng.randf_range(1.8, minf(3.6, size.x))
		var c := Vector3(rng.randf_range(-hx, hx) * 0.7, top, rng.randf_range(-hz, hz) * 0.7)
		var yaw := rng.randf() * TAU
		var sec := Vector2(rng.randf_range(0.08, 0.12), rng.randf_range(0.1, 0.13))
		var along := Vector3(cos(yaw), 0, -sin(yaw))
		# (burned through where the fire was hottest: two or three lengths,
		# a gap of ash between, each lying its own way, an end up on what
		# fell before it)
		var cuts := rng.randi_range(2, 3)
		var x := -ln * 0.5
		for j in cuts:
			var pl := ln / cuts - rng.randf_range(0.06, 0.2)
			var mid := c + along * (x + pl * 0.5)
			var lift := rng.randf_range(0.0, 0.07)
			var tilt := atan2(lift, pl) * (1.0 if rng.randf() < 0.5 else -1.0)
			var turn := yaw + rng.randf_range(-0.25, 0.25)
			# (inside the walls, end to end)
			var reach := Vector2(absf(cos(turn)), absf(sin(turn))) * pl * 0.5 + Vector2(0.06, 0.06)
			var room := Vector2(size.x * 0.5 - 0.3, size.z * 0.5 - 0.3)
			mid.x = clampf(mid.x, -maxf(room.x - reach.x, 0.0), maxf(room.x - reach.x, 0.0))
			mid.z = clampf(mid.z, -maxf(room.y - reach.y, 0.0), maxf(room.y - reach.y, 0.0))
			k.block(Vector3(pl, sec.y, sec.x), mid + Vector3(0, sec.y * 0.5 + lift * 0.5, 0), "charred", Color(0.11, 0.1, 0.09).lerp(Color(0.2, 0.18, 0.16), rng.randf_range(0.0, 0.4)),
				Vector3(rng.randf_range(-0.04, 0.04), turn, tilt))
			x += ln / cuts
	for i in rng.randi_range(14, 22):
		k.plate(Vector3(rng.randf_range(0.12, 0.28), 0.016, rng.randf_range(0.1, 0.2)), Vector3(rng.randf_range(-hx, hx), top + 0.01, rng.randf_range(-hz, hz)),
			"paint", Color(0.5, 0.24, 0.16).darkened(rng.randf_range(0.0, 0.4)), Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12)))
	# (the ceiling that came down: its plaster in lumps and slabs, white
	# underneath and sooted on the side that faced the fire, and the charred
	# laths it was keyed to)
	for i in rng.randi_range(8, 14):
		var s := rng.randf_range(0.06, 0.16)
		var face_up := rng.randf() < 0.5
		k.block(Vector3(s * 1.6, s * 0.3, s * 1.2), Vector3(rng.randf_range(-hx, hx), top + s * 0.12, rng.randf_range(-hz, hz)), "plaster",
			Color(0.74, 0.7, 0.62).darkened(rng.randf_range(0.0, 0.15)) if face_up else Color(0.3, 0.28, 0.26), Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)), false)
	for i in rng.randi_range(6, 10):
		k.block(Vector3(rng.randf_range(0.25, 0.6), 0.012, 0.035), Vector3(rng.randf_range(-hx, hx), top + 0.008, rng.randf_range(-hz, hz)), "charred", Color(0.13, 0.12, 0.1),
			Vector3(0, rng.randf() * TAU, rng.randf_range(-0.05, 0.05)), false)
	for i in rng.randi_range(4, 8):
		k.plate(Vector3(rng.randf_range(0.04, 0.1), 0.004, rng.randf_range(0.03, 0.08)), Vector3(rng.randf_range(-hx, hx), top + 0.006, rng.randf_range(-hz, hz)), "glass", BuildingOpenings.GLASS, Vector3(0, rng.randf() * TAU, 0))


## A drift of ash or soot lying flat at `c`, about `r` across each way (x
## and z), of no particular shape: a ragged outline round its middle, its
## colour `col` thinning out over its outer half to `under` (what it lies
## on, as near as a colour gets it), so it has no edge.
static func ash(k: BuildingKit, c: Vector3, r: Vector2, col: Color, rng: RandomNumberGenerator, under := Color(0.2, 0.195, 0.188)) -> void:
	var n := 12
	var ph := rng.randf() * TAU
	var rim: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var f := (0.62 + 0.38 * (0.5 + 0.5 * sin(a * 3.0 + ph))) * rng.randf_range(0.75, 1.15)
		rim.append(Vector3(cos(a) * r.x * f, 0.0, sin(a) * r.y * f))
	var pack := func(cc: Color) -> Color:
		return BuildingKit.shade_color(Mats.tint_for("concrete", cc))
	var inner: Color = pack.call(col)
	var outer: Color = pack.call(under)
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var cs := PackedColorArray()
	var up := MeshArrays.stored_normal(Vector3.UP)
	for i in n:
		var j := i + 1 if i + 1 < n else 0
		var m0: Vector3 = rim[i] * 0.5
		var m1: Vector3 = rim[j] * 0.5
		for tri: Array in [[Vector3.ZERO, m0, m1, inner, inner, inner], [m0, rim[i], rim[j], inner, outer, outer], [m0, rim[j], m1, inner, outer, inner]]:
			var a: Vector3 = tri[0]
			var b: Vector3 = tri[1]
			var d: Vector3 = tri[2]
			if (b - a).cross(d - a).y > 0.0:
				v.append_array([a, d, b])
				cs.append_array([tri[3], tri[5], tri[4]])
			else:
				v.append_array([a, b, d])
				cs.append_array([tri[3], tri[4], tri[5]])
			nm.append_array([up, up, up])
	k.shaded_part(v, nm, cs, "concrete", Mats.place(c, Vector3(0, rng.randf() * TAU, 0)))


## What fell on the floor of a burned room along the foot of a wall
## `length` long, in the room's face kit (+z into the room, y = 0 the
## ground, the floor's top at `floor_y`): flakes of the room's plaster in its
## paint (`paint`), smoked, or white where they broke; shards of roof tile,
## charred ends of joists and laths, a drift of ash; thickest by the wall,
## out to most of a metre, within its length and clear of a doorway
## (`doors`, their x ranges).
static func fallen_in(k: BuildingKit, length: float, doors: Array, paint: Color, rng: RandomNumberGenerator, floor_y := 0.06) -> void:
	var hx := length * 0.5 - 0.3
	var spot := func() -> Vector3:
		var x := rng.randf_range(-hx, hx)
		for d: Vector2 in doors:
			if x > d.x - 0.1 and x < d.y + 0.1:
				x = d.x - 0.15 if x < (d.x + d.y) * 0.5 else d.y + 0.15
		return Vector3(clampf(x, -hx, hx), floor_y, 0.08 + pow(rng.randf(), 1.6) * 0.45)
	for i in rng.randi_range(6, 10):
		var p: Vector3 = spot.call()
		var smoked := paint.darkened(rng.randf_range(0.25, 0.55))
		k.block(Vector3(rng.randf_range(0.08, 0.22), 0.012, rng.randf_range(0.06, 0.16)), p + Vector3(0, 0.007, 0), "plaster",
			smoked if rng.randf() < 0.7 else Color(0.78, 0.75, 0.68), Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12)), false)
	for i in rng.randi_range(3, 6):
		var p: Vector3 = spot.call()
		k.block(Vector3(rng.randf_range(0.08, 0.18), 0.014, rng.randf_range(0.06, 0.12)), p + Vector3(0, 0.008, 0), "paint",
			Color(0.5, 0.24, 0.16).darkened(rng.randf_range(0.0, 0.35)), Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15)), false)
	for i in rng.randi_range(2, 4):
		var p: Vector3 = spot.call()
		var t := rng.randf_range(0.035, 0.07)
		k.block(Vector3(rng.randf_range(0.15, 0.45), t, t * 1.3), p + Vector3(0, t * 0.5, 0), "charred", Color(0.12, 0.11, 0.1).lerp(Color(0.22, 0.2, 0.18), rng.randf_range(0.0, 0.5)),
			Vector3(0, rng.randf() * TAU, rng.randf_range(-0.1, 0.1)), false)
	if rng.randf() < 0.75:
		var p: Vector3 = spot.call()
		ash(k, Vector3(p.x, floor_y + 0.003, 0.12 + rng.randf() * 0.25), Vector2(rng.randf_range(0.25, 0.38), rng.randf_range(0.18, 0.3)), Color(0.24, 0.23, 0.22).darkened(rng.randf_range(0.0, 0.3)), rng)
