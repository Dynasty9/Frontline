class_name RuinWalls
## The pieces a burnt-out building's walls are cut into (Structure's ruin):
## the courses a wall breaks off along, the brick bond and its perpendicular
## joints, the jagged crown, the rubble core and stones showing in the break,
## the scorch over what the fire licked and the render strips left hanging.
## Each takes what it builds from and keeps nothing.


## A ruin's wall: its body, as drawn, stands whole to CUT, and its broken
## crown (Structure._ruin_crown) stands on that, here and there to the old top
## (TOP), nowhere lower than LOW (over all that hangs or stands on
## it, inside and out: a cupboard, a clock, the lamp by a door) nor than the
## head over an opening. (Its cover stays the whole wall's: all of that is
## above a standing man's eyes.) Between the two its render and its plaster
## may have come away.
const CUT := 2.0


const LOW := 2.25


const TOP := 3.0


## (and the room's plaster stands a little over its body, as high as it can
## and still be under the room's leaf of the crown everywhere: the shader
## takes it back off the brick in flakes below the break)
const LINED := 2.2


## Where the brick wall's photograph (Mats "brick", and the brick the plaster
## shows under it) lays its joints in the world: its bed joints every
## fourteenth of a metre, their middles BRICK_BED up, and in each of its
## fourteen courses from there up the perpends, as fractions of a metre along
## it (read off the photograph). A ruin's broken courses end on them.
const BRICK_BED := 0.012


const BRICK_PERPENDS := [[0.0848, 0.2784, 0.4749, 0.6797, 0.8837], [0.1937, 0.3923, 0.5871, 0.7827, 0.9925],
	[0.0923, 0.2864, 0.4867, 0.6933, 0.8877], [0.1905, 0.3802, 0.596, 0.7962, 0.998], [0.0678, 0.2624, 0.4676, 0.6671, 0.8614],
	[0.1821, 0.3862, 0.5796, 0.7829, 0.9869], [0.0728, 0.278, 0.4714, 0.6848, 0.8871], [0.1512, 0.3579, 0.5531, 0.7535, 0.9573],
	[0.0578, 0.2588, 0.4668, 0.6684, 0.8575], [0.1515, 0.3603, 0.5571, 0.7607, 0.9558], [0.0691, 0.2644, 0.4666, 0.6624, 0.868],
	[0.1821, 0.3876, 0.5805, 0.7718, 0.97], [0.0729, 0.2592, 0.4594, 0.676, 0.8749], [0.1954, 0.3948, 0.5816, 0.7784, 0.9786]]


## The heights a ruin's wall can break off at, from CUT up to its old
## top (local, its foot `foot` up in the world): its bed joints, where the
## surface lays them in the world (brick at BRICK_BED and every fourteenth of
## a metre; coursed stone in courses of 0.34, 0.22 and 0.3 m in turn), so a
## course breaks off whole along its joint, as masonry does; boards at their
## laps (BuildingWalls.boards).
static func courses(finish: String, foot_v: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([CUT])
	var lo := CUT + 0.03
	var hi := TOP - 0.03
	match finish:
		"stone":
			var n := floori((foot_v + lo) / 0.86)
			while float(n) * 0.86 - foot_v <= hi:
				for o: float in [0.0, 0.34, 0.56]:
					var y := float(n) * 0.86 + o - foot_v
					if y >= lo and y <= hi:
						out.append(y)
				n += 1
		"boards":
			var y := 0.34 + ceilf((lo - 0.34) / 0.24) * 0.24
			while y <= hi:
				out.append(y)
				y += 0.24
		_:
			var n := ceili((foot_v + lo - BRICK_BED) * 14.0)
			while float(n) / 14.0 + BRICK_BED - foot_v <= hi:
				out.append(float(n) / 14.0 + BRICK_BED - foot_v)
				n += 1
	out.append(TOP)
	return out


## A ruin's wall's broken top along its `L`, as runs [x0, x1, base, top,
## colour, leaf]. A masonry wall is two leaves, the face's and the room's (a
## brick thick, a stone deep), with its core between them, and each leaf
## stands on its body (or on an opening's head, where that's higher) and
## breaks off along its courses on its own: `leaf` says whose run it is (1
## the face's, -1 the room's; 0 the whole wall's, as a corner is; the core is
## drawn from the two, see Structure._ruin_crown). It breaks a column at a time, every
## width a brick breaks to (a quarter brick to two bricks; a stone's length),
## and how high each stands follows how walls come down: the ends
## (the piers, the corners) hold best, the masonry over an opening goes first
## once its lintel has burned, and some bays took a blast harder than others.
## Along that it's ragged, not stepped: a course or two up and down from one
## column to the next, here a brick or two standing proud, there one knocked
## out, now and then a drop of several courses where a crack ran down; and
## the room's leaf breaks a few courses above or below the face's, wandering
## along the wall.


## The perpend joints of the brick course whose middle is `ym` up in the
## world, along a wall `half` each way (in its x), as it lies on the
## photograph (`frame`, from Structure._bond_frame).
static func perpends(ym: float, frame: Vector3, half: float) -> PackedFloat32Array:
	var r := posmod(floori((ym - BRICK_BED) * 14.0), 14)
	var us: Array = BRICK_PERPENDS[r] if frame.z > 0.5 else ([0.1, 0.3, 0.5, 0.7, 0.9] if r % 2 == 0 else [0.0, 0.2, 0.4, 0.6, 0.8])
	var out := PackedFloat32Array()
	var lo := frame.x - half - 1.0
	for m in range(floori(lo), ceili(frame.x + half + 1.0) + 1):
		for u: float in us:
			var x := (float(m) + u - frame.x) * frame.y
			if absf(x) < half + 0.3:
				out.append(x)
	out.sort()
	return out


## A brick leaf of a ruin's wall (`outline`, its runs in order along it as
## Structure._ruin_profile made them, on `levels`) laid course by course, as masonry
## breaks: each course ends on one of its own perpend joints (now and then
## mid-brick, a half brick), none reaching out past the course it stands on,
## so its broken top steps a course and a half brick at a time, every edge on
## the photograph's joints. The `fixed` ends stand where they are (the wall's
## own ends, an opening's jambs, a part's edge). Returns the new outline.


## A leaf of a ruin's wall, racked back as masonry breaks (see Structure._ruin_profile):
## its columns' courses `at`, none standing higher than its neighbours let it
## (a few courses at most, unevenly, as it broke), nor alone more than a
## course above both (a stone, as deep as a course, never: a row of them
## would be a battlement), and none below `least`.
static func rack_of(at_in: PackedInt32Array, least: PackedInt32Array, stone: bool, crown: RandomNumberGenerator) -> PackedInt32Array:
	var at := at_in.duplicate()
	var rack := PackedInt32Array()
	for i in at.size():
		rack.append(crown.randi_range(1, 2) if stone else [1, 1, 2, 2, 3, 4][crown.randi() % 6])
	for i in range(1, at.size()):
		at[i] = mini(at[i], at[i - 1] + rack[i])
	for i in range(at.size() - 2, -1, -1):
		at[i] = mini(at[i], at[i + 1] + rack[i + 1])
	var racked := at.duplicate()
	for i in at.size():
		if at.size() > 1:
			at[i] = mini(at[i], maxi(racked[i - 1] if i > 0 else 0, racked[i + 1] if i < at.size() - 1 else 0) + (0 if stone else 1))
		at[i] = maxi(at[i], least[i])
	return at


## A weatherboarded ruin's broken top, as runs (as Structure._ruin_profile's, a tenth
## of a metre wide): a timber frame doesn't break along its courses, it burns,
## down to a line that wanders along the wall. It stands highest at the
## corners (their posts are the heaviest timbers in it), lowest over an
## opening, and some bays burned harder than others; never below what hangs
## or stands on it (LOW, a little over an opening's head).


## What a ruin's wall's crown stands on at `x`: its body (CUT), or the
## head over an opening, where that's higher.
static func base_at(gaps: Array, x: float) -> float:
	var base := CUT
	for g: Rect2 in gaps:
		if x > g.position.x and x < g.end.x and g.end.y > base:
			base = g.end.y
	return base


## How high a ruin's wall stands at `x` (from its runs), or `base` where
## nothing stands.


## How high a ruin's wall stands at `x` (from its runs), or `base` where
## nothing stands.
static func top_at(runs: Array, x: float, base: float) -> float:
	for r: Array in runs:
		if x >= float(r[0]) and x < float(r[1]):
			return float(r[3])
	return base


## A ruin's crown (`runs`) carried on over the corner its wall closes at its
## `side` end (BuildingWalls.corner: a square the end wall's thickness out
## past its length), the whole wall's depth, as high as the face's end (the
## end's bonded through: see Structure._ruin_profile).


## A ruin's crown (`runs`) carried on over the corner its wall closes at its
## `side` end (BuildingWalls.corner: a square the end wall's thickness out
## past its length), the whole wall's depth, as high as the face's end (the
## end's bonded through: see Structure._ruin_profile).
static func corner(runs: Array, wall_len: float, side: float) -> Array:
	var half := wall_len * 0.5
	for i in runs.size():
		var r: Array = runs[i]
		if int(r[5]) < 0:
			continue
		if (side > 0.0 and float(r[1]) >= half - 0.001) or (side < 0.0 and float(r[0]) <= -half + 0.001):
			var x0 := half if side > 0.0 else -half - 0.2
			var c: Array = [x0, x0 + 0.2, r[2], r[3], r[4], 0]
			if side > 0.0:
				runs.append(c)
			else:
				runs.insert(0, c)
			break
	return runs


## The colour a ruin's wall's part at `x` was drawn in (see _crown_parts).


## How high a ruin's wall stands at its lowest between `a` and `b` (its body
## where nothing stands on it), in its `leaf` (1 the face's, -1 the room's;
## a run of the whole wall's stands in both).
static func crown_low(runs: Array, a: float, b: float, leaf := 1) -> float:
	var low := TOP
	var x := a
	for r: Array in runs:
		if float(r[1]) <= a or float(r[0]) >= b or (int(r[5]) != leaf and int(r[5]) != 0):
			continue
		if float(r[0]) > x + 0.01:
			return CUT
		low = minf(low, float(r[3]))
		x = float(r[1])
	return low if x >= b - 0.01 else CUT


## A ruin's wall broken off along its top (its `runs`, from Structure._ruin_profile), in
## a kit at the wall's middle (local +z out). Each leaf is the wall's own
## masonry carried on up from its body, square-edged and in the same surface
## and colour, so the break is the same wall; under render it's the brick the
## render was laid on, a little in from the face; the room's leaf is common
## brick, the brick the room's plaster shows where it's flaked off below.
## Between the leaves the core shows where they parted, lower than either and
## rough: broken brick and mortar, or a stone wall's rubble. A brick or a
## stone lies knocked askew on the break here and there and broken bits lie
## in the core; the render has come away back from the break in a jagged
## edge, a sheet of it peeling off; more lies fallen at the foot with a slab of
## render, and where the wall still stands to the eaves the joists that bore
## on it are charred stubs in their pockets (`paint` is the room's: none in a
## barn), the brick round them sooted: the fire burned in the roof, so that's
## where the scorch is.


## The core of a ruin's masonry wall (`runs`, from Structure._ruin_profile) between its
## leaves, along `span` and from `across.x` to `across.y` through it: what
## bound the two faces together (the headers' broken ends and their mortar; a
## stone wall's rubble and lime) parts first when a wall breaks, so it stands
## lower than either leaf beside it, ragged, with broken bits lying on it.
static func core(k: BuildingKit, span: Vector2, runs: Array, gaps: Array, across: Vector2, col: Color, bits: RandomNumberGenerator) -> void:
	var depth := across.y - across.x
	var zc := (across.x + across.y) * 0.5
	var x := span.x
	while x < span.y - 0.02:
		var w := minf(bits.randf_range(0.2, 0.55), span.y - x)
		# (no length across an opening's edge, where what it stands on changes)
		for g: Rect2 in gaps:
			for e: float in [g.position.x, g.end.x]:
				if e > x + 0.04 and e < x + w:
					w = e - x
		if span.y - (x + w) < 0.08:
			w = span.y - x
		var base := base_at(gaps, x + w * 0.5)
		var top := minf(crown_low(runs, x, x + w, 1), crown_low(runs, x, x + w, -1)) - bits.randf_range(0.0, 0.12)
		if top - base > 0.02:
			k.block(Vector3(w, top - base, depth), Vector3(x + w * 0.5, (base + top) * 0.5, zc), "ruin_core", col.darkened(bits.randf_range(0.0, 0.1)))
			for i in bits.randi_range(1, 3) if top < TOP - 0.1 else 0:
				var s := Vector3(bits.randf_range(0.05, 0.14), bits.randf_range(0.03, 0.07), bits.randf_range(0.04, minf(0.11, depth)))
				var px := bits.randf_range(x + 0.03, x + w - 0.03)
				k.block(s, Vector3(px, top + s.y * 0.3, zc + bits.randf_range(-0.25, 0.25) * depth), "fieldstone_cap", col.lerp(Color(0.5, 0.47, 0.42), bits.randf_range(0.0, 0.2)).darkened(bits.randf_range(0.0, 0.15)),
					Vector3(bits.randf_range(-0.3, 0.3), bits.randf() * TAU, bits.randf_range(-0.3, 0.3)), false)
		x += w


## The top course of a ruin's stone leaf along `span`, its bed at `bed` and
## the course's top at `top`, `depth` deep at `z`: its own stones, each its
## length and shade, settled a little askew on what's left of their mortar,
## one here and there gone, or spalled shorter than its neighbours.


## The top course of a ruin's stone leaf along `span`, its bed at `bed` and
## the course's top at `top`, `depth` deep at `z`: its own stones, each its
## length and shade, settled a little askew on what's left of their mortar,
## one here and there gone, or spalled shorter than its neighbours.
static func stones(k: BuildingKit, span: Vector2, bed: float, top: float, depth: float, z: float, col: Color, bits: RandomNumberGenerator) -> void:
	var x := span.x
	while x < span.y - 0.03:
		var w := minf(bits.randf_range(0.18, 0.42), span.y - x)
		if span.y - (x + w) < 0.12:
			w = span.y - x
		if bits.randf() > 0.12 or w >= span.y - span.x - 0.01:
			var sh := (top - bed) * bits.randf_range(0.8, 1.0)
			var sd := depth * bits.randf_range(0.86, 1.0)
			k.block(Vector3(w - 0.014, sh, sd), Vector3(x + w * 0.5, bed + sh * 0.5 - 0.004, z + bits.randf_range(-0.015, 0.015)), "fieldstone_cap", Res.vary(col, 0.07, bits),
				Vector3(bits.randf_range(-0.03, 0.03), bits.randf_range(-0.05, 0.05), bits.randf_range(-0.04, 0.04)))
		x += w


## How a painted board looks `d` below the line a fire burned down to (its
## top, from the line above it): [its surface ("" for its own paint), its
## colour]. Black and cracked to charcoal just under the burn; scorched near
## black-brown below that, the paint gone, matte; then the paint blistered,
## peeled back to grey wood in patches; then duller and smoke-browned, fading
## a metre and a half down to paint the heat didn't reach. `smoke` darkens
## it more (over an opening, smoke poured up the boards).


## How a painted board looks `d` below the line a fire burned down to (its
## top, from the line above it): [its surface ("" for its own paint), its
## colour]. Black and cracked to charcoal just under the burn; scorched near
## black-brown below that, the paint gone, matte; then the paint blistered,
## peeled back to grey wood in patches; then duller and smoke-browned, fading
## a metre and a half down to paint the heat didn't reach. `smoke` darkens
## it more (over an opening, smoke poured up the boards).
static func scorch(d: float, paint: Color, char_col: Color, timber: Color, smoke: float, bits: RandomNumberGenerator) -> Array:
	d += bits.randf_range(-0.06, 0.06)
	if d < 0.14:
		# (charcoal, some of it furred grey with ash)
		return ["charred", char_col.lerp(timber, bits.randf_range(0.0, 0.25)).lerp(Color(0.34, 0.32, 0.3), bits.randf_range(0.0, 0.3))]
	# below that the paint burned off and the wood under it scorched a pale
	# toasted brown (paler than the paint, a band that reads from afar);
	# then the paint blistered, grey wood showing where it lifted off; then
	# the paint dulled
	var brown := Color(0.36, 0.24, 0.15)
	var kind := "wood"
	var col: Color
	if d < 0.4:
		col = Color(0.1, 0.075, 0.055).lerp(brown, smoothstep(0.14, 0.32, d))
	elif d < 1.0:
		col = brown.lerp(paint.lerp(brown, 0.3), smoothstep(0.4, 0.75, d))
		# (here and there the paint blistered off to the grey wood under it)
		if bits.randf() < 0.35:
			col = col.lerp(Color(0.42, 0.38, 0.33), 0.55)
	else:
		kind = ""
		col = paint.lerp(Color(0.22, 0.17, 0.13), clampf((1.6 - d) / 0.6, 0.0, 1.0) * 0.4)
	return [kind, col.darkened(smoke * bits.randf_range(0.6, 1.0) + bits.randf_range(0.0, 0.06))]


## How a painted board looks `d` below where the fire burned it off (as
## scorch, but running on smoothly, so that board after board reads as one
## scorch): charcoal under the burn line; then the paint burned off and the
## bare wood toasted a pale brown; then the paint blistered, grey wood
## showing; then the paint `paint`, duller nearer; `smoke` darker over an
## opening.


## How a painted board looks `d` below where the fire burned it off (as
## scorch, but running on smoothly, so that board after board reads as one
## scorch): charcoal under the burn line; then the paint burned off and the
## bare wood toasted a pale brown; then the paint blistered, grey wood
## showing; then the paint `paint`, duller nearer; `smoke` darker over an
## opening.
static func scorch_col(d: float, paint: Color, smoke: float) -> Color:
	var toast := Color(0.46, 0.31, 0.19)
	var blister := paint.lerp(Color(0.46, 0.42, 0.37), 0.5)
	var col := Color(0.16, 0.145, 0.13).lerp(toast, smoothstep(0.08, 0.45, d))
	col = col.lerp(blister, smoothstep(0.45, 0.95, d))
	col = col.lerp(paint.lerp(Color(0.22, 0.17, 0.13), 0.25), smoothstep(0.95, 1.45, d))
	col = col.lerp(paint, smoothstep(1.45, 2.0, d))
	return col.darkened(smoke * (1.0 - smoothstep(0.8, 1.6, d)))


## A scorched board from `x0` to `x1`, `y0` to `y1`, `z0` (its back) to `z1`
## (its face; the other way, `facing` -1, z0 its face), added to `v`/`n`/`c`
## (a mesh in `kind`, its colours in its
## vertices): each corner as near as the fire came over it (`burn`, how high
## the burned edge is along the wall), so the scorch runs on across it.


## A scorched board from `x0` to `x1`, `y0` to `y1`, `z0` (its back) to `z1`
## (its face; the other way, `facing` -1, z0 its face), added to `v`/`n`/`c`
## (a mesh in `kind`, its colours in its
## vertices): each corner as near as the fire came over it (`burn`, how high
## the burned edge is along the wall), so the scorch runs on across it.
static func scorch_board(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, kind: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, burn_v: Callable, paint: Color, smoke: float, facing := 1.0, back := true) -> void:
	var pack := func(col: Color) -> Color:
		var t := Mats.tint_for(kind, col)
		if not Mats.per_material:
			t = t.srgb_to_linear()
		return Mats.stored_color(Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K))
	var b0: float = burn_v.call(x0)
	var b1: float = burn_v.call(x1)
	var c00: Color = pack.call(scorch_col(b0 - y0, paint, smoke))
	var c10: Color = pack.call(scorch_col(b1 - y0, paint, smoke))
	var c11: Color = pack.call(scorch_col(b1 - y1, paint, smoke))
	var c01: Color = pack.call(scorch_col(b0 - y1, paint, smoke))
	# face, back, top, bottom, ends: [corners], normal, [colours] (the back
	# too: from the room, over a burned skin, a board's back is what shows);
	# its face in lengths of 30 cm or less, each end its own colour, so the
	# scorch runs smoothly along a long board rather than in blocks
	var zb := z0 if facing > 0.0 else z1
	var zf := z1 if facing > 0.0 else z0
	var faces := [] if not back else [
		[[Vector3(x0, y0, zb), Vector3(x1, y0, zb), Vector3(x1, y1, zb), Vector3(x0, y1, zb)], Vector3(0, 0, -facing), [c00, c10, c11, c01]]]
	faces.append_array([
		[[Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], Vector3(0, 1, 0), [c01, c11, c11, c01]],
		[[Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1)], Vector3(0, -1, 0), [c00, c10, c10, c00]],
		[[Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0)], Vector3(-1, 0, 0), [c00, c00, c01, c01]],
		[[Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0)], Vector3(1, 0, 0), [c10, c10, c11, c11]],
	])
	var pieces := maxi(1, ceili((x1 - x0) / 0.3))
	for j in pieces:
		var xa := lerpf(x0, x1, float(j) / pieces)
		var xb := lerpf(x0, x1, float(j + 1) / pieces)
		var ba: float = burn_v.call(xa)
		var bb: float = burn_v.call(xb)
		faces.append([[Vector3(xa, y0, zf), Vector3(xb, y0, zf), Vector3(xb, y1, zf), Vector3(xa, y1, zf)], Vector3(0, 0, facing),
			[pack.call(scorch_col(ba - y0, paint, smoke)), pack.call(scorch_col(bb - y0, paint, smoke)), pack.call(scorch_col(bb - y1, paint, smoke)), pack.call(scorch_col(ba - y1, paint, smoke))]])
	for f: Array in faces:
		var p: Array = f[0]
		var nm: Vector3 = f[1]
		var cc: Array = f[2]
		var sn := Mats.stored_normal(nm)
		for tri: Array in [[0, 1, 2], [0, 2, 3]]:
			var a: Vector3 = p[tri[0]]
			var b: Vector3 = p[tri[1]]
			var d: Vector3 = p[tri[2]]
			if (b - a).cross(d - a).dot(nm) > 0.0:
				v.append_array([a, d, b])
				c.append_array([cc[tri[0]], cc[tri[2]], cc[tri[1]]])
			else:
				v.append_array([a, b, d])
				c.append_array([cc[tri[0]], cc[tri[1]], cc[tri[2]]])
			n.append_array([sn, sn, sn])


## The skin inside a weatherboarded ruin's frame (boards nailed to the
## studs' backs) at `z` (its face), `pitch` a board, burned lower than the
## line outside (`runs`) and more raggedly: the fire was in the building.
## Charred black near its own line, scorched below. Returns its line as
## runs, as the outside's are.


## The skin inside a weatherboarded ruin's frame (boards nailed to the
## studs' backs) at `z` (its face), `pitch` a board, burned lower than the
## line outside (`runs`) and more raggedly: the fire was in the building.
## Charred black near its own line, scorched below. Returns its line as
## runs, as the outside's are.
static func skin(k: BuildingKit, wall_len: float, gaps: Array, runs: Array, bits: RandomNumberGenerator, z: float, pitch: float, wood: Color, char_col: Color, timber: Color) -> Array:
	var half := wall_len * 0.5
	var line: Array = []
	var drift := bits.randf_range(0.1, 0.4)
	var x := -half
	while x < half - 0.001:
		var w := minf(0.1, half - x)
		drift = clampf(drift * 0.8 + bits.randf_range(-0.12, 0.14), 0.05, 0.7)
		var base := base_at(gaps, x + w * 0.5)
		var top := maxf(base + 0.02, top_at(runs, x + w * 0.5, base) - drift - bits.randf_range(0.0, 0.08))
		line.append([x, x + w, base, top, wood, 0])
		x += w
	var yb := 0.34 + floorf((CUT - 0.34) / pitch) * pitch
	while yb < TOP - 0.02:
		var lo := maxf(yb, CUT)
		var hi := minf(yb + pitch, TOP)
		if hi - lo >= 0.05:
			var a := NAN
			for i in line.size() + 1:
				var r: Array = line[i] if i < line.size() else []
				var ok := not r.is_empty() and float(r[3]) >= lo + (hi - lo) * 0.6 and float(r[2]) <= lo + 0.03
				if not r.is_empty():
					for g: Rect2 in gaps:
						var m := (float(r[0]) + float(r[1])) * 0.5
						if m > g.position.x and m < g.end.x and lo < g.end.y and hi > g.position.y:
							ok = false
				if ok and is_nan(a):
					a = float(r[0])
				elif not ok and not is_nan(a):
					var b := float(line[i - 1][1])
					# (the fire was in the room: the skin smoked dark all over)
					var col := wood.lerp(Color(0.12, 0.08, 0.05), 0.85)
					k.block(Vector3(b - a, hi - lo, 0.02), Vector3((a + b) * 0.5, (lo + hi) * 0.5, z + 0.01), "wood", col, Vector3.ZERO, false)
					# (its ends charred black where they burned)
					for e: Vector2 in [Vector2(a, 1.0), Vector2(b, -1.0)]:
						if absf(e.x) < half - 0.01:
							var cl := minf(bits.randf_range(0.03, 0.09), (b - a) * 0.4)
							k.block(Vector3(cl, (hi - lo) * bits.randf_range(0.7, 1.0), 0.022), Vector3(e.x + e.y * cl * 0.5, lo + (hi - lo) * 0.45, z + 0.01), "charred", char_col.lerp(timber, bits.randf_range(0.0, 0.2)), Vector3(0, 0, bits.randf_range(-0.1, 0.1)), false)
					a = NAN
		yb += pitch
	return line


## A ruined room's plaster, in the room's face kit (+z into the room), up to
## LINED round the openings in `gaps`, in `paint`: a few grids whose
## vertex colours' alpha carries (Mats, plaster_loss) where the fire and the
## water did most to it (under the break, round the openings, into the
## house's corners: the shader breaks more of it away there, less mid-wall)
## and whose colour the smoke that blackened it: soot-black from about a metre and a half
## up, where the smoke hung under the ceiling, with a grey-brown tide line at
## the smoke's lowest and a dirtier wash below; and in plumes up from the
## openings it poured out of. A stone house's plaster is on rubble stone.


## A render's broken sheet along a run of its edge (`segs`, each [x from, x
## to, base, top at each end, the face's colour, the break's, the lip]), in
## one mesh (its colours in its vertices): the face up to a lip under its
## edge, and over that the fresh break, its thickness from `z0` to `z0 + dz`
## (the face) showing along the top and at each end where it stops.
static func render_strip(k: BuildingKit, segs: Array, z0: float, dz: float, kind: String) -> void:
	if segs.is_empty():
		return
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var out := signf(dz)
	var zf := z0 + dz
	var zl := zf - out * 0.0015
	var zb := z0 + out * 0.0015
	var pack := func(col: Color) -> Color:
		var t := Mats.tint_for(kind, col)
		if not Mats.per_material:
			t = t.srgb_to_linear()
		return Mats.stored_color(Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K))
	var quad := func(p: Array, nm: Vector3, col: Color) -> void:
		var sn := Mats.stored_normal(nm)
		for tri: Array in [[p[0], p[1], p[2]], [p[0], p[2], p[3]]]:
			var a: Vector3 = tri[0]
			var b: Vector3 = tri[1]
			var cc: Vector3 = tri[2]
			if (b - a).cross(cc - a).dot(nm) > 0.0:
				v.append_array([a, cc, b])
			else:
				v.append_array([a, b, cc])
			n.append_array([sn, sn, sn])
			c.append_array([col, col, col])
	for i in segs.size():
		var sg: Array = segs[i]
		var a: float = sg[0]
		var b: float = sg[1]
		var base: float = sg[2]
		var ya: float = sg[3]
		var yb: float = sg[4]
		var face: Color = pack.call(sg[5])
		var brk: Color = pack.call(sg[6])
		var lip: float = sg[7]
		var la := maxf(ya - lip, base)
		var lb := maxf(yb - lip, base)
		if maxf(la, lb) > base + 0.002:
			quad.call([Vector3(a, base, zf), Vector3(b, base, zf), Vector3(b, lb, zf), Vector3(a, la, zf)], Vector3(0, 0, out), face)
		quad.call([Vector3(a, la, zl), Vector3(b, lb, zl), Vector3(b, yb, zl), Vector3(a, ya, zl)], Vector3(0, 0, out), brk)
		var up := Vector3(b - a, yb - ya, 0.0).cross(Vector3(0, 0, -out)).normalized()
		if up.y < 0.0:
			up = -up
		quad.call([Vector3(a, ya, zb), Vector3(b, yb, zb), Vector3(b, yb, zl), Vector3(a, ya, zl)], up, brk)
		# (an end where the next piece doesn't carry on from it)
		var prev: Array = segs[i - 1] if i > 0 else []
		if prev.is_empty() or absf(float(prev[1]) - a) > 0.001 or absf(float(prev[4]) - ya) > 0.002:
			quad.call([Vector3(a, base, zb), Vector3(a, base, zf), Vector3(a, ya, zf), Vector3(a, ya, zb)], Vector3(-1, 0, 0), brk)
		var next: Array = segs[i + 1] if i < segs.size() - 1 else []
		if next.is_empty() or absf(float(next[0]) - b) > 0.001 or absf(float(next[3]) - yb) > 0.002:
			quad.call([Vector3(b, base, zb), Vector3(b, base, zf), Vector3(b, yb, zf), Vector3(b, yb, zb)], Vector3(1, 0, 0), brk)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Mats.keep_arrays(mesh, arrays, true)
	k.part_with(mesh, Mats.vc_variant(Mats.get_mat(kind)), Transform3D.IDENTITY, Color(1, 1, 1), false)


## A weatherboarded ruin's wall above its body (its `runs`, from Structure._ruin_burn),
## in a kit at the wall's middle (local +z out): what a timber frame looks
## like once the fire has been through it. The studs stand charred, each to
## its own height, some above the boards and some burned to stumps, their
## tops gone to a point (charcoal eats in from both faces); the boards nailed
## across them are each burned back to their own length along the line the
## fire reached, the paint blistered dark near it, the ends charred and
## tapering (the upper edge goes first: flames climb); here and there a board
## that lost its nails at one end hangs off the other; where the frame stood
## on the wall's body, or on an opening's head, its charred sole and the ash
## and charcoal that fell into it; and the boards below that didn't burn
## through scorched. (Charred timber is `charred`: cracked to charcoal.)
