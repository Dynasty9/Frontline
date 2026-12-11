class_name RuinWalls
## The pieces a burnt-out building's walls are cut into (Structure's ruin):
## the courses a wall breaks off along, the brick bond and its perpendicular
## joints, the jagged crown, the rubble core and stones showing in the break,
## the scorch over what the fire licked and the render strips left hanging.
## Each takes what it builds from and keeps nothing.


## A ruin's wall: its body, as drawn, stands whole to CUT, and its broken
## crown (RuinWalls.build_crown) stands on that, here and there to the old top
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
## drawn from the two, see RuinWalls.build_crown). It breaks a column at a time, every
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
## photograph (`frame`, from RuinWalls.bond_frame).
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
## RuinWalls.crown_profile made them, on `levels`) laid course by course, as masonry
## breaks: each course ends on one of its own perpend joints (now and then
## mid-brick, a half brick), none reaching out past the course it stands on,
## so its broken top steps a course and a half brick at a time, every edge on
## the photograph's joints. The `fixed` ends stand where they are (the wall's
## own ends, an opening's jambs, a part's edge). Returns the new outline.


## A leaf of a ruin's wall, racked back as masonry breaks (see RuinWalls.crown_profile):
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


## A weatherboarded ruin's broken top, as runs (as RuinWalls.crown_profile's, a tenth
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
## end's bonded through: see RuinWalls.crown_profile).


## A ruin's crown (`runs`) carried on over the corner its wall closes at its
## `side` end (BuildingWalls.corner: a square the end wall's thickness out
## past its length), the whole wall's depth, as high as the face's end (the
## end's bonded through: see RuinWalls.crown_profile).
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


## A ruin's wall broken off along its top (its `runs`, from RuinWalls.crown_profile), in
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


## The core of a ruin's masonry wall (`runs`, from RuinWalls.crown_profile) between its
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
		return MeshArrays.stored_color(Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K))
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
		var sn := MeshArrays.stored_normal(nm)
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
		return MeshArrays.stored_color(Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K))
	var quad := func(p: Array, nm: Vector3, col: Color) -> void:
		var sn := MeshArrays.stored_normal(nm)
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
	MeshArrays.keep_arrays(mesh, arrays, true)
	k.part_with(mesh, Mats.vc_variant(Mats.get_mat(kind)), Transform3D.IDENTITY, Color(1, 1, 1), false)


## A weatherboarded ruin's wall above its body (its `runs`, from RuinWalls.crown_burn),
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


static func crown_profile(ruin: Structure, wall_len: float, material: String, wall: Color, gaps: Array, rng: RandomNumberGenerator) -> Array:
	var crown := RandomNumberGenerator.new()
	crown.seed = rng.seed ^ 0x4c7a91d3
	var finish: String = BuildingMaterials.value(material, "finish", "render")
	if finish == "boards":
		return crown_burn(ruin, wall_len, wall, gaps, crown)
	var foot_v: float = ruin.global_position.y if ruin.is_inside_tree() else ruin.position.y
	var levels := RuinWalls.courses(finish, foot_v)
	var top_n := levels.size() - 1
	var half := wall_len * 0.5
	var stone := finish == "stone"
	# the columns, edge to edge: at the parts' and openings' edges, and
	# between them as the masonry broke (under render, its brick)
	var edges: Array[float] = [half]
	for g: Rect2 in gaps:
		edges.append_array([g.position.x, g.end.x])
	for p: Array in ruin._crown_parts:
		edges.append_array([float(p[0]), float(p[1])])
	var x := -half
	while x < half:
		if stone:
			x += crown.randf_range(0.18, 0.5)
		else:
			x += 0.056 * float([1, 2, 2, 3, 4, 4, 6, 8][crown.randi() % 8])
		edges.append(x)
	edges.sort()
	var cols: Array[Vector2] = []
	var last := -half
	for e in edges:
		var c := clampf(e, -half, half)
		if c - last >= 0.04:
			cols.append(Vector2(last, c))
			last = c
	if last < half and not cols.is_empty():
		cols[cols.size() - 1] = Vector2(cols[cols.size() - 1].x, half)
	# (the wall's ends, bonded through, at least a brick or a stone long)
	while cols.size() > 2 and cols[0].y - cols[0].x < 0.2:
		cols[1] = Vector2(cols[0].x, cols[1].y)
		cols.remove_at(0)
	while cols.size() > 2 and cols[-1].y - cols[-1].x < 0.2:
		cols[cols.size() - 2] = Vector2(cols[-2].x, cols[-1].y)
		cols.remove_at(cols.size() - 1)
	# how it stands: knots along it, the ends highest, lower between, lowest
	# over an opening; `blast`, how hard this bay was hit
	var blast := crown.randf()
	var knots: Array[Vector2] = [Vector2(-half, RuinWalls.TOP - crown.randf() * (0.15 + 0.6 * blast))]
	# (stone, in its few deep courses, breaks more raggedly along than brick)
	var apart := Vector2(0.35, 0.75) if stone else Vector2(0.5, 1.1)
	var kx := -half + crown.randf_range(0.4, 0.9)
	while kx < half - 0.3:
		knots.append(Vector2(kx, lerpf(RuinWalls.TOP, RuinWalls.CUT, clampf(crown.randf() * 0.75 + blast * 0.4, 0.0, 1.0))))
		kx += crown.randf_range(apart.x, apart.y)
	knots.append(Vector2(half, RuinWalls.TOP - crown.randf() * (0.15 + 0.6 * blast)))
	for g: Rect2 in gaps:
		var notch := Vector2(g.get_center().x + crown.randf_range(-0.2, 0.2), g.end.y + crown.randf_range(0.3, 0.55))
		var kept: Array[Vector2] = [notch]
		for kn in knots:
			if absf(kn.x - notch.x) > 0.35 or absf(kn.x) >= half - 0.01:
				kept.append(kn)
		knots = kept
	knots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	# each column's course: the one under where the knots put it, wandering
	# up and down along the wall, a brick proud or knocked out here and there;
	# and no lower than it has to stand
	var face := PackedInt32Array()
	var least := PackedInt32Array()
	var lows := PackedFloat32Array()
	var bases := PackedFloat32Array()
	var wander := 0.0
	for c in cols:
		var mid := (c.x + c.y) * 0.5
		var want := knots[-1].y
		for i in range(1, knots.size()):
			if mid <= knots[i].x:
				want = lerpf(knots[i - 1].y, knots[i].y, clampf((mid - knots[i - 1].x) / maxf(knots[i].x - knots[i - 1].x, 0.01), 0.0, 1.0))
				break
		# what it stands on: its body, or the head over an opening; and what
		# it has to stand to: over what hangs on it, and the head
		var base := RuinWalls.CUT
		var low := RuinWalls.LOW
		for g: Rect2 in gaps:
			if mid > g.position.x and mid < g.end.x and g.end.y > base:
				base = g.end.y
			if c.y > g.position.x - 0.17 and c.x < g.end.x + 0.17:
				low = maxf(low, g.end.y + 0.3)
		var n := 0
		while n < top_n and levels[n + 1] <= want + 0.001:
			n += 1
		wander = clampf(wander * 0.82 + crown.randf_range(-0.8, 0.8), -2.5, 2.5)
		n += roundi(wander * (0.5 if stone else 1.0))
		var r := crown.randf()
		if r < 0.07:
			n += 1
		elif r < (0.27 if stone else 0.17):
			n -= 1 if stone else crown.randi_range(1, 2)
		elif r < 0.2 and not stone:
			n -= crown.randi_range(3, 6)
		var lo := 0
		while lo < top_n and levels[lo] < low - 0.001:
			lo += 1
		# (a shop's front stands whole under its fascia)
		face.append(top_n if ruin.variant == 3 else clampi(n, lo, top_n))
		least.append(lo)
		lows.append(low)
		bases.append(base)
	# the room's leaf: a few courses above or below the face's, the
	# difference wandering along the wall (a stone house's is common brick,
	# so it breaks along a brick's courses)
	var inner := RuinWalls.courses("brick", foot_v) if stone else levels
	var room := PackedInt32Array()
	var room_least := PackedInt32Array()
	var off := crown.randi_range(-3, 1)
	for i in face.size():
		if crown.randf() < 0.18:
			off = clampi(off + crown.randi_range(-1, 1), -4, 2)
		var jit := crown.randi_range(-1, 1) if crown.randf() < 0.15 else 0
		var m := 0
		while m < inner.size() - 1 and inner[m + 1] <= levels[face[i]] + 0.001:
			m += 1
		var lo := 0
		while lo < inner.size() - 1 and inner[lo] < lows[i] - 0.001:
			lo += 1
		room.append(inner.size() - 1 if ruin.variant == 3 else clampi(m + off + jit, lo, inner.size() - 1))
		room_least.append(lo)
	var runs: Array = []
	for leaf: int in [1, -1]:
		var at := RuinWalls.rack_of(face, least, stone, crown) if leaf == 1 else RuinWalls.rack_of(room, room_least, false, crown)
		for i in cols.size():
			var c := cols[i]
			# (a corner's end is the whole wall's, bonded through, as the face's
			# stands; where the wall runs on into its next length, it's two
			# leaves and the core as anywhere along it)
			var whole := ((i == 0 and (ruin.ends & 1) != 0) or (i == cols.size() - 1 and (ruin.ends & 2) != 0)) and cols.size() > 2
			if whole and leaf < 0:
				continue
			var top := levels[at[i]] if leaf == 1 else inner[at[i]]
			var base := bases[i]
			if top <= base + 0.01:
				continue
			var col := crown_color(ruin, (c.x + c.y) * 0.5, wall)
			var prev: Array = runs[-1] if not runs.is_empty() else []
			if not whole and not prev.is_empty() and int(prev[5]) == leaf and absf(float(prev[1]) - c.x) < 0.001 and prev[2] == base and prev[3] == top and prev[4] == col:
				prev[1] = c.y
			else:
				runs.append([c.x, c.y, base, top, col, 0 if whole else leaf])
	# a brick leaf laid course by course, each course ending on its own
	# joints (crown_bond): the face's (unless it's stone) and the room's
	var fixed := PackedFloat32Array([-half, half])
	for g: Rect2 in gaps:
		fixed.append_array([g.position.x, g.end.x])
	for p: Array in ruin._crown_parts:
		fixed.append_array([float(p[0]), float(p[1])])
	if cols.size() > 2:
		fixed.append_array([cols[0].y, cols[-1].x])
	var frame := bond_frame(ruin)
	var laid: Array = []
	for leaf: int in [1, -1]:
		var own: Array = runs.filter(func(r: Array) -> bool: return int(r[5]) == leaf or int(r[5]) == 0)
		own.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		if leaf == 1 and stone:
			laid.append_array(own)
		else:
			own = crown_bond(ruin, own, levels if leaf == 1 else inner, foot_v, frame, fixed, half, wall, crown)
			# (the ends are both leaves', laid as the face's: once)
			laid.append_array(own if leaf == 1 else own.filter(func(r: Array) -> bool: return int(r[5]) != 0))
	runs = laid
	# (along the wall, so each leaf's runs come in order: see RuinWalls.crown_low)
	runs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]) or (float(a[0]) == float(b[0]) and int(a[5]) > int(b[5])))
	return runs


## How a ruin's wall lies against the brick photograph's joints (see
## RuinWalls.BRICK_PERPENDS): [where along the photograph its middle is, which way its x
## runs along it (+1 or -1), 1 if it's square to the world's x or z (as the
## photograph is laid) or 0 if not (then its bond is only a regular one)].
## From where it stands in the world, or for a preview where it's placed.


## How a ruin's wall lies against the brick photograph's joints (see
## RuinWalls.BRICK_PERPENDS): [where along the photograph its middle is, which way its x
## runs along it (+1 or -1), 1 if it's square to the world's x or z (as the
## photograph is laid) or 0 if not (then its bond is only a regular one)].
## From where it stands in the world, or for a preview where it's placed.
static func bond_frame(ruin: Structure) -> Vector3:
	var xf := ruin.global_transform if ruin.is_inside_tree() else ruin.transform
	var bx := xf.basis.x.normalized()
	var bz := xf.basis.z.normalized()
	# (a face turned mostly along z takes the photograph along x, else along z)
	var along := bx.x if absf(bz.z) >= absf(bz.x) else bx.z
	if absf(along) < 0.999:
		return Vector3(0.0, 1.0, 0.0)
	return Vector3(xf.origin.x if absf(bz.z) >= absf(bz.x) else xf.origin.z, signf(along), 1.0)


static func crown_bond(ruin: Structure, outline: Array, levels: PackedFloat32Array, foot_v: float, frame: Vector3, fixed: PackedFloat32Array, half: float, wall: Color, crown: RandomNumberGenerator) -> Array:
	# (a column can straddle one of them by a sliver: see crown_profile)
	var is_fixed := func(x: float) -> bool:
		for f in fixed:
			if absf(f - x) < 0.045:
				return true
		return false
	var laid_courses: Array = []  # per course, its pieces [x0, x1]
	for j in range(1, levels.size()):
		var have: Array = []
		for r: Array in outline:
			if float(r[3]) >= levels[j] - 0.001 and float(r[2]) < levels[j] - 0.001:
				if not have.is_empty() and absf(float(have[-1][1]) - float(r[0])) < 0.001:
					have[-1][1] = float(r[1])
				else:
					have.append([float(r[0]), float(r[1])])
		var joints := RuinWalls.perpends(foot_v + (levels[j - 1] + levels[j]) * 0.5, frame, half)
		# (what it stands on: the course under it, or an opening's head)
		var under: Array = []
		if j > 1:
			under = (laid_courses[-1] as Array).duplicate(true)
			for r: Array in outline:
				if float(r[2]) >= levels[j - 1] - 0.001:
					under.append([float(r[0]), float(r[1])])
		var laid: Array = []
		for piece: Array in have:
			var ends_v: Array[float] = [float(piece[0]), float(piece[1])]
			for e in 2:
				if is_fixed.call(ends_v[e]):
					continue
				var best := ends_v[e]
				var gap := INF
				var mid := crown.randf() < 0.15
				for i in joints.size():
					var c := joints[i] if not mid or i == joints.size() - 1 else (joints[i] + joints[i + 1]) * 0.5
					if absf(c - ends_v[e]) < gap:
						gap = absf(c - ends_v[e])
						best = c
				# (never across an end that's fixed: a jamb, the wall's end)
				for f in fixed:
					if (f - ends_v[e]) * (f - best) < 0.0:
						best = f
				ends_v[e] = clampf(best, -half, half)
			if ends_v[1] - ends_v[0] < 0.05:
				continue
			if j == 1:
				laid.append([ends_v[0], ends_v[1]])
				continue
			for u: Array in under:
				var a := maxf(ends_v[0], float(u[0]))
				var b := minf(ends_v[1], float(u[1]))
				if b - a >= 0.05:
					laid.append([a, b])
		laid.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		laid_courses.append(laid)
	# the new outline: at each run's own edges and every course's ends
	var cuts: Array[float] = []
	for r: Array in outline:
		cuts.append_array([float(r[0]), float(r[1])])
	for laid: Array in laid_courses:
		for piece: Array in laid:
			cuts.append_array([float(piece[0]), float(piece[1])])
	cuts.sort()
	var out: Array = []
	for i in cuts.size() - 1:
		if cuts[i + 1] - cuts[i] < 0.002:
			continue
		var m := (cuts[i] + cuts[i + 1]) * 0.5
		var src: Array = []
		for r: Array in outline:
			if m > float(r[0]) and m < float(r[1]):
				src = r
				break
		if src.is_empty():
			continue
		var top := float(src[2])
		for j in laid_courses.size():
			for piece: Array in laid_courses[j]:
				if m > float(piece[0]) and m < float(piece[1]):
					top = maxf(top, levels[j + 1])
		if top <= float(src[2]) + 0.01:
			continue
		var col := crown_color(ruin, m, wall)
		var prev: Array = out[-1] if not out.is_empty() else []
		if not prev.is_empty() and absf(float(prev[1]) - cuts[i]) < 0.002 and prev[2] == src[2] and float(prev[3]) == top and prev[4] == col and int(prev[5]) == int(src[5]):
			prev[1] = cuts[i + 1]
		else:
			out.append([cuts[i], cuts[i + 1], src[2], top, col, int(src[5])])
	return out


static func crown_burn(ruin: Structure, wall_len: float, wall: Color, gaps: Array, crown: RandomNumberGenerator) -> Array:
	var half := wall_len * 0.5
	var blast := crown.randf()
	var knots: Array[Vector2] = [Vector2(-half, RuinWalls.TOP - crown.randf() * (0.1 + 0.4 * blast))]
	var kx := -half + crown.randf_range(0.5, 1.0)
	while kx < half - 0.4:
		knots.append(Vector2(kx, lerpf(RuinWalls.TOP, RuinWalls.CUT, clampf(crown.randf() * 0.7 + blast * 0.45, 0.0, 1.0))))
		kx += crown.randf_range(0.6, 1.2)
	knots.append(Vector2(half, RuinWalls.TOP - crown.randf() * (0.1 + 0.4 * blast)))
	for g: Rect2 in gaps:
		var notch := Vector2(g.get_center().x + crown.randf_range(-0.2, 0.2), g.end.y + crown.randf_range(0.3, 0.5))
		var kept: Array[Vector2] = [notch]
		for kn in knots:
			if absf(kn.x - notch.x) > 0.35 or absf(kn.x) >= half - 0.01:
				kept.append(kn)
		knots = kept
	knots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var n := maxi(1, ceili(wall_len / 0.1))
	var w := wall_len / float(n)
	var drift := 0.0
	var runs: Array = []
	for i in n:
		var x0 := -half + float(i) * w
		var x1 := x0 + w
		var mid := (x0 + x1) * 0.5
		var want := knots[-1].y
		for j in range(1, knots.size()):
			if mid <= knots[j].x:
				want = lerpf(knots[j - 1].y, knots[j].y, clampf((mid - knots[j - 1].x) / maxf(knots[j].x - knots[j - 1].x, 0.01), 0.0, 1.0))
				break
		# (the line wanders: the fire ate further where it found dry wood or
		# a draught)
		drift = drift * 0.8 + crown.randf_range(-0.09, 0.09)
		var top := want + drift + crown.randf_range(-0.04, 0.04)
		var base := RuinWalls.base_at(gaps, mid)
		var low := RuinWalls.LOW
		for g: Rect2 in gaps:
			if x1 > g.position.x - 0.17 and x0 < g.end.x + 0.17:
				low = maxf(low, g.end.y + 0.3)
		# (and where it stopped short of what must stand, it still wanders)
		top = RuinWalls.TOP if ruin.variant == 3 else clampf(maxf(top, low + absf(drift) * 0.6 + crown.randf_range(0.0, 0.05)), low, RuinWalls.TOP)
		if top > base + 0.01:
			runs.append([x0, x1, base, top, crown_color(ruin, mid, wall), 0])
	return runs


static func crown_color(ruin: Structure, x: float, fallback: Color) -> Color:
	for p: Array in ruin._crown_parts:
		if x >= float(p[0]) - 0.001 and x <= float(p[1]) + 0.001:
			return p[2]
	return fallback


static func build_crown(ruin: Structure, k: BuildingKit, wall_len: float, material: String, wall: Color, runs: Array, paint: Variant, rng: RandomNumberGenerator, gaps: Array = []) -> void:
	var bits := RandomNumberGenerator.new()
	bits.seed = rng.seed ^ 0x2b7e1516
	var finish: String = BuildingMaterials.value(material, "finish", "render")
	var rendered := finish == "render"
	var stone := finish == "stone"
	var surface := ruin._face_surface(material)
	# (the common brick behind a render, a face or a room's plaster: the brick
	# the plaster shows where it's come off, see MaterialPresets.COMMON_BRICK)
	var brick := Res.vary(MaterialPresets.COMMON_BRICK, 0.05, bits)
	# (render is a couple of centimetres on its brick)
	var th := 0.37 if rendered else 0.4
	# (each leaf a brick deep, or a squared stone's bed)
	var lt_face := 0.15 if stone else 0.11
	var lt_room := 0.11
	# (its broken brick, its beds drawn along the way the wall runs in the world)
	var xf := ruin.global_transform if ruin.is_inside_tree() else ruin.transform
	var bond := "ruin_brick" if absf(xf.basis.z.z) >= absf(xf.basis.z.x) else "ruin_brick_z"
	if finish == "boards":
		build_timber(ruin, k, wall_len, material, wall, gaps, runs, bits, th, paint is Color)
	else:
		# the face's leaf in the wall's own masonry (under render, common
		# brick), the room's in common brick, the ends bonded through as the
		# face; broken brick dusted on its beds with what the course above
		# left (ruin_brick); a stone wall's top course its own stones
		var levels := RuinWalls.courses(finish, ruin.global_position.y if ruin.is_inside_tree() else ruin.position.y)
		# (how high each run's neighbours stand, to know which of its ends
		# is a step down: an exposed corner, where a brick gets knocked)
		var stands := {}
		for r: Array in runs:
			for e: float in [float(r[0]), float(r[1])]:
				var key := Vector2i(roundi(e * 500.0), int(r[5]))
				if not stands.has(key):
					stands[key] = []
				(stands[key] as Array).append(float(r[3]))
		for r: Array in runs:
			var x0: float = r[0]
			var x1: float = r[1]
			var base: float = r[2]
			var top: float = r[3]
			var leaf := float(r[5])
			# (the face's out to the brick under a render; the room's, and an
			# end's, back to the body's face behind the room's plaster)
			var d := th * 0.5 + 0.2 if leaf == 0.0 else lt_face
			var z := th * 0.5 - d * 0.5
			var col: Color = brick if leaf < 0.0 or rendered else r[4]
			if leaf < 0.0:
				# (the room's leaf from the top of the room's plaster up, flush
				# with its face: under that the plaster covers it; blackened by
				# the smoke that filled the room, as the plaster is)
				base = maxf(base, RuinWalls.LINED)
				col = col.darkened(0.25)
				d = lt_room + 0.006
				z = -0.206 + d * 0.5
				if top <= base + 0.01:
					continue
			if stone and leaf >= 0.0:
				var bed := base
				for y: float in levels:
					if y > bed and y < top - 0.05:
						bed = y
				if bed > base + 0.01:
					k.block(Vector3(x1 - x0, bed - base, d), Vector3((x0 + x1) * 0.5, (base + bed) * 0.5, z), surface, col)
				# (its top course its own stones, weathered darker than the
				# face; at a bonded end, a stone on each face, not one block
				# through)
				var sc := col.darkened(0.18)
				if leaf == 0.0:
					RuinWalls.stones(k, Vector2(x0, x1), bed, top, th * 0.5, th * 0.25, sc, bits)
					RuinWalls.stones(k, Vector2(x0, x1), bed, lerpf(bed, top, bits.randf_range(0.55, 1.0)), th * 0.5, -th * 0.25, sc, bits)
				else:
					RuinWalls.stones(k, Vector2(x0, x1), bed, top, d, z, sc, bits)
			else:
				# (a stone house's rooms are its own rubble stone behind their
				# plaster, not brick)
				var kind := surface if stone else bond
				if stone:
					col = crown_color(ruin, (x0 + x1) * 0.5, wall).darkened(0.25)
				elif leaf >= 0.0:
					# (smoked over an opening, where the fire poured out of it)
					col = col.lerp(Color(0.08, 0.072, 0.065), Structure._plume(gaps, (x0 + x1) * 0.5, base) * 0.85)
				# (a course end standing over a lower neighbour has as often as
				# not had its corner knocked off: a sloping break across it)
				var side := 0.0
				if x1 - x0 > 0.14 and top - base > 0.08 and bits.randf() < 0.45:
					side = -1.0 if bits.randf() < 0.5 else 1.0
					var e := x0 if side < 0.0 else x1
					var tops: Array = (stands.get(Vector2i(roundi(e * 500.0), int(r[5])), []) as Array).duplicate()
					tops.erase(top)
					var other := -1.0
					for t: float in tops:
						other = maxf(other, t)
					# (only where it steps down to its neighbour, not at the
					# wall's end, where the corner carries on round)
					if other > top - 0.03 or absf(e) > wall_len * 0.5 - 0.01:
						side = 0.0
				if side == 0.0:
					k.block(Vector3(x1 - x0, top - base, d), Vector3((x0 + x1) * 0.5, (base + top) * 0.5, z), kind, col)
				else:
					var ch := bits.randf_range(0.03, 0.06)
					var cw := bits.randf_range(0.035, 0.075)
					k.block(Vector3(x1 - x0, top - ch - base, d), Vector3((x0 + x1) * 0.5, (base + top - ch) * 0.5, z), kind, col)
					var ux0 := x0 + (cw if side < 0.0 else 0.0)
					var ux1 := x1 - (cw if side > 0.0 else 0.0)
					k.block(Vector3(ux1 - ux0, ch, d), Vector3((ux0 + ux1) * 0.5, top - ch * 0.5, z), kind, col)
					var wedge := BuildingKit.extrusion("ruin_chip", PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5)]), 1.0)
					var wx := x0 + cw * 0.5 if side < 0.0 else x1 - cw * 0.5
					k.part(wedge, kind, Mats.place(Vector3(wx, top - ch * 0.5, z), Vector3(0, 0.0 if side < 0.0 else PI, 0), Vector3(cw, ch, d)), col.lightened(0.06))
		# (the core between the ends, which are bonded through)
		var ends_v := Vector2(-wall_len * 0.5, wall_len * 0.5)
		for r: Array in runs:
			if int(r[5]) == 0 and float(r[0]) <= -wall_len * 0.5 + 0.001 and float(r[1]) < 0.0:
				ends_v.x = maxf(ends_v.x, float(r[1]))
			elif int(r[5]) == 0 and float(r[1]) >= wall_len * 0.5 - 0.001 and float(r[0]) > 0.0:
				ends_v.y = minf(ends_v.y, float(r[0]))
		RuinWalls.core(k, ends_v, runs, gaps, Vector2(-0.2 + lt_room, th * 0.5 - lt_face), (brick if not stone else wall.darkened(0.08)).lerp(Color(0.5, 0.48, 0.44), 0.25), bits)
	var loose := "fieldstone_cap"
	var piece_col := func(x: float) -> Color:
		return (brick if rendered else crown_color(ruin, x, wall)).darkened(bits.randf_range(0.0, 0.16))
	# render outside, come away back from the break: a sheet over its leaf up
	# to a jagged edge, as high as the leaf under it less how far it's gone
	# there (wandering along the wall, a bigger piece gone here and there,
	# and never right up to the break: it lets go of a broken edge first).
	# (Inside, the room's plaster comes off the brick in the shader's flakes:
	# see RuinWalls.LINED.)
	var faces: Array = []
	if rendered:
		faces.append([th * 0.5, 0.2 - th * 0.5, surface, null, 1])
	for f: Array in faces:
		var z0: float = f[0]
		var dz: float = f[1]
		var leaf: int = f[4]
		# the points along its edge, close and uneven (two to ten centimetres
		# apart: no straight run longer than a broken render keeps), and at
		# each part's and opening's edge (no sheet across one)
		var xs: Array[float] = []
		var x := -wall_len * 0.5
		while x < wall_len * 0.5 - 0.03:
			xs.append(x)
			x += bits.randf_range(0.02, 0.05) if bits.randf() < 0.75 else bits.randf_range(0.05, 0.08)
		for p: Array in ruin._crown_parts:
			xs.append_array([float(p[0]), float(p[1])])
		for g: Rect2 in gaps:
			xs.append_array([g.position.x, g.end.x])
		xs.sort()
		var at: Array[float] = []
		for xi in xs:
			if xi >= -wall_len * 0.5 - 0.001 and xi <= wall_len * 0.5 - 0.03 and (at.is_empty() or xi - at[-1] >= 0.02):
				at.append(xi)
		at.append(wall_len * 0.5)
		# how far it's come away at each: a slow wander along the wall, and on
		# that the break's own shape, scallop after scallop where a flake of it
		# let go (rounded, a hand to a forearm across, shallow to deep, now and
		# then a big bite); the points between them blunted, as a cusp that
		# fine snaps off at a touch
		var spall := bits.randf_range(0.08, 0.3)
		var drift := 0.0
		var sc_at := -INF
		var sc := Vector2.ONE  # [width, depth]
		var ys := PackedFloat32Array()
		var last := at[0]
		for xi in at:
			# (wandering by the metre, however close the points)
			var step := (xi - last) / 0.08
			last = xi
			drift = drift * pow(0.85, step) + bits.randf_range(-0.03, 0.03) * step
			spall = clampf(spall + drift * step, 0.07, 0.5)
			if xi >= sc_at + sc.x - 0.01:
				sc_at = xi
				var big := bits.randf() < 0.2
				var sw := bits.randf_range(0.45, 0.9) if big else bits.randf_range(0.2, 0.45)
				sc = Vector2(sw, sw * (bits.randf_range(0.15, 0.32) if big else bits.randf_range(0.12, 0.3)))
			var t := clampf((xi - sc_at) / sc.x, 0.0, 1.0)
			var dip := sc.y * sqrt(maxf(0.0, 1.0 - pow(2.0 * t - 1.0, 2.0)))
			# (and its height there from the brick under it as it stands over a
			# span, not at the point: the render doesn't follow the bricks'
			# steps, it lets go of them)
			# (and never broken back to the body's level top for long: what
			# a bite takes is below that wander)
			var over := RuinWalls.crown_low(runs, xi - 0.12, xi + 0.12, leaf)
			ys.append(over - minf(spall, over - RuinWalls.base_at(gaps, xi) - 0.07) - dip + bits.randf_range(-0.004, 0.004))
		for i in range(1, ys.size() - 1):
			ys[i] = minf(ys[i], minf(ys[i - 1], ys[i + 1]) + 0.028)
		var hung := false
		var lip_ph := bits.randf() * TAU
		var fresh: Color = (f[3] if f[3] is Color else wall).lerp(Color(0.8, 0.78, 0.73), 0.35)
		var segs: Array = []
		for i in at.size() - 1:
			var a := at[i]
			var b := at[i + 1]
			var mid := (a + b) * 0.5
			var pbase := RuinWalls.base_at(gaps, mid)
			var cap := RuinWalls.crown_low(runs, a, b, leaf) - 0.015
			var ya := clampf(ys[i], pbase, cap)
			var yb := clampf(ys[i + 1], pbase, cap)
			if maxf(ya, yb) - pbase < 0.025:
				continue
			var col: Color = f[3] if f[3] is Color else crown_color(ruin, mid, wall)
			# (its thickness shows at the edge: the fresh break, paler than
			# the weathered face, a lip a finger deep under the face's own)
			# (smoked over an opening, where the fire poured out of it)
			var plume := Structure._plume(gaps, mid, pbase) * 0.85
			var soot := Color(0.09, 0.08, 0.075)
			# (the lip's breadth, how thick the render was there and how it broke:
			# wandering along the edge, a few millimetres to three centimetres)
			var lip_w := 0.004 + 0.026 * (0.5 + 0.5 * sin(mid * 4.3 + lip_ph) * sin(mid * 1.7 + lip_ph * 2.0))
			segs.append([a, b, pbase, ya, yb, col.lerp(soot, plume), fresh.darkened(bits.randf_range(0.0, 0.08)).lerp(soot, plume * 0.6), lip_w])
			# (a sheet of it that has lost its key on the brick peels away
			# from the wall below the edge, its foot out from the face; and
			# here and there a flake still hangs on at the edge)
			var sh := bits.randf_range(0.16, 0.3)
			if not hung and b - a > 0.08 and minf(ya, yb) - pbase > sh + 0.05 and bits.randf() < 0.1:
				hung = true
				var sw := bits.randf_range(0.18, 0.34)
				var peel := bits.randf_range(0.12, 0.32)
				var edge := minf(ya, yb) - 0.01
				# (standing off the face, its own shadow on the render under it)
				k.block(Vector3(sw, sh, absf(dz)), Vector3(mid, edge - sh * 0.5 * cos(peel), z0 + absf(dz) * 1.5 + 0.012 + sh * 0.5 * sin(peel)), f[2], col.darkened(0.06),
					Vector3(-peel, 0, bits.randf_range(-0.1, 0.1)), true)
			elif minf(ya, yb) - pbase > 0.12 and bits.randf() < 0.05:
				var fw := bits.randf_range(0.04, 0.12)
				var fh := bits.randf_range(0.03, 0.08)
				var tilt_v := bits.randf_range(0.15, 0.5)
				k.block(Vector3(fw, fh, 0.008), Vector3(mid, minf(ya, yb) - fh * 0.5 - 0.005, z0 + absf(dz) + 0.004 + fh * 0.5 * sin(tilt_v)), f[2], col.darkened(bits.randf_range(0.0, 0.1)),
					Vector3(-tilt_v, 0, bits.randf_range(-0.4, 0.4)), false)
		RuinWalls.render_strip(k, segs, z0, dz, f[2])
		# hairline cracks run down the render from the bottoms of a few of the
		# bites (where the flake that let go pulled at what's left), each a
		# fine dark line wandering down a hand or two, finer as it goes; never
		# across an opening
		var bottoms: Array[int] = []
		for i in range(1, ys.size() - 1):
			if ys[i] <= ys[i - 1] and ys[i] <= ys[i + 1] and ys[i - 1] - ys[i] + ys[i + 1] - ys[i] > 0.02:
				bottoms.append(i)
		var cracks := 0
		var want := bits.randi_range(2, 4)
		var cracked: Array[int] = []
		for j in bottoms.size():
			var i: int = bottoms[posmod(j * 7 + bits.randi_range(0, 2), bottoms.size())]
			if cracks >= want:
				break
			var cx := at[i]
			var py := ys[i] - 0.004
			# (down the body's render as far as it runs, but not across an
			# opening)
			var floor_y := 0.5
			for g: Rect2 in gaps:
				if cx > g.position.x - 0.08 and cx < g.end.x + 0.08 and g.end.y < py:
					floor_y = maxf(floor_y, g.end.y + 0.06)
			if py - floor_y < 0.15 or i in cracked:
				continue
			cracks += 1
			cracked.append(i)
			var reach := minf(bits.randf_range(0.18, 0.55), py - floor_y)
			var px := cx
			var y_end := py - reach
			var lean := bits.randf_range(-0.35, 0.35)
			var wd := 0.007
			var ink := bits.randf_range(0.55, 0.75)
			var top_y := py
			while py > y_end + 0.01:
				var step := minf(bits.randf_range(0.025, 0.06), py - y_end)
				var qx := clampf(px + (lean + bits.randf_range(-0.6, 0.6)) * step, -wall_len * 0.5 + 0.03, wall_len * 0.5 - 0.03)
				var qy := py - step
				var dl := Vector2(qx - px, qy - py)
				# (finer and fainter as it runs out, darker where it opened most)
				var run := clampf((top_y - py) / maxf(reach, 0.01), 0.0, 1.0)
				k.block(Vector3(dl.length() + 0.002, wd, 0.002), Vector3((px + qx) * 0.5, (py + qy) * 0.5, z0 + dz + 0.0012 * signf(dz)), f[2], wall.darkened(ink * (1.0 - run * 0.55) * bits.randf_range(0.85, 1.0)),
					Vector3(0, 0, dl.angle()), false)
				px = qx
				py = qy
				wd = maxf(0.002, wd * 0.8)
		# and the rain since, off the broken top: a dark streak or two run
		# down the render from the lowest bites, fading as they go (never
		# over an opening, nor over a crack)
		var face_k := k.at_point(Vector3(0, 0, z0 + dz))
		var streaked := 0
		for j in bottoms.size():
			var i: int = bottoms[posmod(j * 5 + 2, bottoms.size())]
			if streaked >= 2 or i in cracked or bits.randf() < 0.4:
				continue
			var sx := at[i]
			var sy := ys[i] - 0.02
			var stop := 0.45
			for g: Rect2 in gaps:
				if sx > g.position.x - 0.25 and sx < g.end.x + 0.25 and g.end.y < sy:
					stop = maxf(stop, g.end.y + 0.08)
			var reach := minf(bits.randf_range(0.5, 1.1), sy - stop)
			if reach < 0.25:
				continue
			streaked += 1
			var sw := bits.randf_range(0.14, 0.26)
			BuildingWeathering.stain(face_k, Rect2(sx - sw * 0.5, sy - reach, sw, reach), f[2], Callable(ruin, "_tone"), Color(0.6, 0.58, 0.54), func(u: float, v: float) -> float:
				return pow(1.0 - absf(u * 2.0 - 1.0), 0.8) * pow(v, 0.7) * 0.85, 3, 5, 7, 0.003)
	# knocked askew on its leaf here and there, below the old top: a brick,
	# half of one, or a stone
	for r: Array in runs:
		var leaf := float(r[5])
		if leaf == 0.0 or float(r[3]) > RuinWalls.TOP - 0.12 or float(r[1]) - float(r[0]) < 0.1 or bits.randf() > (0.16 if stone else 0.1):
			continue
		var stony := stone
		var s := Vector3(bits.randf_range(0.18, 0.3), bits.randf_range(0.08, 0.13), bits.randf_range(0.12, 0.15)) if stony else Vector3(0.21 if bits.randf() < 0.6 else 0.1, 0.065, 0.1)
		var px := clampf(bits.randf_range(float(r[0]), float(r[1])), -wall_len * 0.5 + 0.12, wall_len * 0.5 - 0.12)
		# (on its leaf, a little in from the face: it was knocked askew, not
		# off the wall)
		var pz := (th * 0.5 - lt_face * 0.5 - 0.02) if leaf > 0.0 else (-0.206 + lt_room * 0.5 + 0.03)
		k.block(s, Vector3(px, float(r[3]) + s.y * 0.42, pz + bits.randf_range(-0.01, 0.01)), loose, (crown_color(ruin, px, wall) if stony else brick).darkened(bits.randf_range(0.0, 0.16)),
			Vector3(bits.randf_range(-0.12, 0.12), bits.randf_range(-0.25, 0.25), bits.randf_range(-0.15, 0.15)))
	var piece := func() -> Vector3:
		if stone:
			return Vector3(bits.randf_range(0.2, 0.36), bits.randf_range(0.1, 0.17), bits.randf_range(0.14, 0.24))
		if finish == "boards":
			return Vector3(bits.randf_range(0.3, 0.5), 0.022, bits.randf_range(0.12, 0.2))
		# a brick, half of one, or two or three still mortared together
		return Vector3(0.21 * [1.0, 0.5, 1.0, 2.0][bits.randi() % 4], 0.065 * (2.0 if bits.randf() < 0.25 else 1.0), 0.1)
	# and fallen at its foot, either side (flat: no higher than an ankle), as
	# many more as more of it came down; a slab of render among them; clear
	# of a doorway
	var fallen := wall_len * (RuinWalls.TOP - RuinWalls.CUT)
	for r: Array in runs:
		if float(r[5]) >= 0.0:
			fallen -= (float(r[1]) - float(r[0])) * (float(r[3]) - float(r[2]))
	for i in bits.randi_range(2, 3) + clampi(int(fallen * 3.0), 0, 5):
		var s: Vector3 = piece.call()
		var px := bits.randf_range(-wall_len * 0.5 + 0.3, wall_len * 0.5 - 0.3)
		var side := 1.0 if bits.randf() < 0.5 else -1.0
		if ruin.variant == 2 and absf(px) < 1.15:
			continue
		k.block(s, Vector3(px, s.y * 0.42, side * bits.randf_range(0.3, 0.75)), "charred" if finish == "boards" else loose, piece_col.call(px),
			Vector3(bits.randf_range(-0.2, 0.2), bits.randf() * TAU, bits.randf_range(-0.2, 0.2)))
	if rendered and ruin.variant != 2:
		var px := bits.randf_range(-wall_len * 0.5 + 0.45, wall_len * 0.5 - 0.45)
		k.block(Vector3(bits.randf_range(0.3, 0.55), 0.022, bits.randf_range(0.2, 0.34)), Vector3(px, 0.02, bits.randf_range(0.35, 0.7)), surface,
			crown_color(ruin, px, wall).darkened(0.05), Vector3(bits.randf_range(-0.12, 0.12), bits.randf() * TAU, bits.randf_range(-0.12, 0.12)), false)
	# the joists that bore on it where it stands to the eaves: charred stubs
	# in their pockets under its top, soot up the room's leaf round them
	if paint is Color and finish != "boards":
		var leaf_tone := Mats.tint_for(bond, brick.darkened(0.25))
		for r: Array in runs:
			if int(r[5]) > 0 or float(r[3]) < RuinWalls.TOP - 0.01 or float(r[1]) - float(r[0]) < 0.3 or bits.randf() < 0.4:
				continue
			var jx := bits.randf_range(float(r[0]) + 0.12, float(r[1]) - 0.12)
			var reach := bits.randf_range(0.08, 0.3)
			k.block(Vector3(0.075, 0.16, reach + 0.08), Vector3(jx, RuinWalls.TOP - 0.2, -th * 0.5 - reach * 0.5 + 0.04), "wood_dark", Color(0.12, 0.1, 0.085),
				Vector3(bits.randf_range(-0.1, 0.0), bits.randf_range(-0.08, 0.08), 0.0))
			var sw := minf(0.6, float(r[1]) - float(r[0]))
			var sx := clampf(jx, float(r[0]) + sw * 0.5, float(r[1]) - sw * 0.5)
			var stain_kind := surface if stone else bond
			var stain_tone := Mats.tint_for(surface, crown_color(ruin, sx, wall).darkened(0.25)) if stone else leaf_tone
			BuildingWeathering.stain(k.at_point(Vector3(0, 0, -0.206), Vector3(0, PI, 0)), Rect2(-sx - sw * 0.5, RuinWalls.LINED, sw, RuinWalls.TOP - 0.04 - RuinWalls.LINED), stain_kind,
				func(_p: Vector2) -> Color: return stain_tone, Color(0.08, 0.075, 0.07), func(u: float, v: float) -> float:
					var across := 1.0 - absf(u * 2.0 - 1.0)
					return pow(across, 0.7) * pow(v, 1.4) * 1.2, 4, 4, 3, 0.003)


static func build_lining(ruin: Structure, k: BuildingKit, wall_len: float, gaps: Array, paint: Color, stone := false) -> void:
	var kind := "ruin_plaster_stone" if stone else "ruin_plaster"
	var tint := Mats.tint_for(kind, paint)
	# (the room's ends are the wall's the other way round)
	var c_lo := 1.0 if ruin.ends & 2 else 0.0
	var c_hi := 1.0 if ruin.ends & 1 else 0.0
	var room_gaps: Array = []
	for g: Rect2 in gaps:
		room_gaps.append(Rect2(-g.end.x, g.position.y, g.size.x, g.size.y))
	# (where the smoke settled: its lowest line wanders a little along the wall)
	var tide := 1.1 + float(hash(Vector2i(roundi(wall_len * 100.0), ruin.ends)) & 127) * 0.0016
	var shade := func(p: Vector2) -> Color:
		var worse := smoothstep(RuinWalls.LINED - 0.85, RuinWalls.LINED, p.y)
		var line := tide + 0.06 * sin(p.x * 1.7 + tide * 9.0)
		# (feathering down over a hand's span and more, never quite black:
		# soot is a charcoal grey)
		var smoke := smoothstep(line - 0.1, line + 0.55, p.y) * 0.6
		smoke = maxf(smoke, 0.26 * exp(-pow((p.y - line) / 0.14, 2.0)) + 0.14 * smoothstep(0.2, line, p.y))
		for g: Rect2 in room_gaps:
			var d := Vector2(maxf(maxf(g.position.x - p.x, p.x - g.end.x), 0.0), maxf(maxf(g.position.y - p.y, p.y - g.end.y), 0.0)).length()
			worse = maxf(worse, (1.0 - smoothstep(0.0, 0.5, d)) * 0.85)
			if p.y > g.end.y - 0.05:
				var spread := g.size.x * 0.5 + 0.1 + (p.y - g.end.y) * 0.6
				smoke = maxf(smoke, (1.0 - smoothstep(0.55, 1.0, absf(p.x - g.get_center().x) / spread)) * 0.74)
		worse = maxf(worse, (1.0 - smoothstep(0.0, 0.6, p.x + wall_len * 0.5)) * c_lo)
		worse = maxf(worse, (1.0 - smoothstep(0.0, 0.6, wall_len * 0.5 - p.x)) * c_hi)
		# (the paint darkened brown-black by the smoke; its alpha how sound)
		var m := 1.0 - clampf(smoke, 0.0, 1.0)
		var t := Color(tint.r * m, tint.g * m * 0.95, tint.b * m * 0.88)
		if not Mats.per_material:
			t = t.srgb_to_linear()
		return MeshArrays.stored_color(Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K, 1.0 - clampf(worse, 0.0, 1.0)))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var facing := MeshArrays.stored_normal(Vector3.BACK)
	for r: Rect2 in BuildingFurnishings.panels(Rect2(-wall_len * 0.5, 0.0, wall_len, RuinWalls.LINED), room_gaps):
		if r.size.x < 0.005 or r.size.y < 0.005:
			continue
		var cols := maxi(1, ceili(r.size.x / 0.36))
		var rows := maxi(1, ceili(r.size.y / 0.2))
		var at := PackedVector3Array()
		var sh := PackedColorArray()
		for j in rows + 1:
			for i in cols + 1:
				var p := Vector2(r.position.x + r.size.x * i / cols, r.position.y + r.size.y * j / rows)
				at.append(Vector3(p.x, p.y, 0.006))
				sh.append(shade.call(p))
		for j in rows:
			for i in cols:
				var a0 := j * (cols + 1) + i
				for tri: Array in [[a0, a0 + cols + 2, a0 + 1], [a0, a0 + cols + 1, a0 + cols + 2]]:
					for q: int in tri:
						v.append(at[q])
						c.append(sh[q])
						n.append(facing)
	if not v.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		MeshArrays.keep_arrays(mesh, arrays, true)
		k.part_with(mesh, Mats.vc_variant(Mats.get_mat(kind)), Transform3D.IDENTITY, Color(1, 1, 1), false)
	# the skirting, grimed
	for run: Vector2 in BuildingWalls.runs(-wall_len * 0.5, wall_len * 0.5, 0.0, 0.1, room_gaps):
		if run.y - run.x > 0.05:
			k.plate(Vector3(run.y - run.x, 0.1, 0.018), Vector3((run.x + run.y) * 0.5, 0.05, 0.012), "paint", Color(0.86, 0.84, 0.78).darkened(0.62))


static func build_timber(ruin: Structure, k: BuildingKit, wall_len: float, material: String, wall: Color, gaps: Array, runs: Array, bits: RandomNumberGenerator, th: float, lined: bool) -> void:
	var half := wall_len * 0.5
	var face := th * 0.5
	var surface := BuildingMaterials.surface(material)
	var pitch: float = BuildingMaterials.value(material, "boards", 0.24)
	# (charcoal is a dark grey, not black: it catches the light in its
	# cracks, see "charred")
	var char_col := Color(0.15, 0.14, 0.13)
	var timber := Color(0.16, 0.12, 0.09)
	# (the scorched boards, in one mesh: see RuinWalls.scorch_board; those burned to
	# charcoal in another)
	var sv := PackedVector3Array()
	var sn := PackedVector3Array()
	var sc_c := PackedColorArray()
	var ch_v := PackedVector3Array()
	var ch_n := PackedVector3Array()
	var ch_c := PackedColorArray()
	# the wall is a frame with a skin either side (its boards outside, boards
	# inside too), so above its body it's hollow: between the skins, where
	# the frame stood on the body (on an opening's head, where that's higher),
	# its charred sole along each skin and the charcoal and ash that fell
	# into it as it burned, black, in lengths (none across an opening's
	# edge), lying unevenly
	var edges: Array[float] = [-half, half]
	for g: Rect2 in gaps:
		edges.append_array([clampf(g.position.x, -half, half), clampf(g.end.x, -half, half)])
	edges.sort()
	for i in edges.size() - 1:
		var x := edges[i]
		while x < edges[i + 1] - 0.02:
			var w := minf(bits.randf_range(0.3, 0.8), edges[i + 1] - x)
			if edges[i + 1] - (x + w) < 0.1:
				w = edges[i + 1] - x
			var base := RuinWalls.base_at(gaps, x + w * 0.5)
			var ph := bits.randf_range(0.01, 0.035)
			k.block(Vector3(w, ph, th - 0.05), Vector3(x + w * 0.5, base + ph * 0.5 - 0.006, 0.0), "charred", char_col.darkened(bits.randf_range(0.2, 0.5)),
				Vector3(bits.randf_range(-0.03, 0.03), 0.0, bits.randf_range(-0.02, 0.02)), false)
			for zs: float in [face - 0.055, -face + 0.055]:
				k.block(Vector3(w, 0.045, 0.06), Vector3(x + w * 0.5, base + 0.02, zs), "charred", char_col.lerp(timber, bits.randf_range(0.0, 0.2)),
					Vector3(bits.randf_range(-0.03, 0.03), 0.0, 0.0), false)
			x += w
	# and on it what fell into the wall as it burned: charred ends of
	# boards, lying every way
	for i in int(wall_len * 0.8):
		var bx := bits.randf_range(-half + 0.2, half - 0.2)
		var bl := bits.randf_range(0.12, 0.3)
		k.block(Vector3(bl, bits.randf_range(0.02, 0.035), bits.randf_range(0.05, 0.09)), Vector3(bx, RuinWalls.base_at(gaps, bx) + 0.04, bits.randf_range(-face + 0.14, face - 0.14)), "charred",
			char_col.darkened(bits.randf_range(0.0, 0.3)), Vector3(bits.randf_range(-0.15, 0.15), bits.randf() * TAU, bits.randf_range(-0.1, 0.1)), false)
	# the skin inside, boards nailed to the studs' backs: the fire was in the
	# building, so it burned lower than the outside's, raggedly, and scorched
	# the boards under it as the outside's are
	var inside_v := RuinWalls.skin(k, wall_len, gaps, runs, bits, -face, pitch, Color(0.34, 0.27, 0.19), char_col, timber)
	# and the room's side of the body under it, scorched from that line down
	# as the outside is (the fire was in the room), into the paint
	var inner_edge := func(x: float) -> float:
		var t := 0.0
		for dx: float in [-0.3, -0.15, 0.0, 0.15, 0.3]:
			t += RuinWalls.top_at(inside_v, x + dx, RuinWalls.CUT)
		return t * 0.2
	var iy := 0.34 + floorf((RuinWalls.CUT - 0.34) / pitch) * pitch
	for course in 6:
		var lo := iy - pitch * float(course)
		var hi := minf(lo + pitch, RuinWalls.CUT)
		if lo < 0.4:
			break
		var x := -half
		while x < half - 0.05:
			var w := minf(bits.randf_range(0.35, 0.9), half - x)
			if half - (x + w) < 0.15:
				w = half - x
			var clear := true
			for g: Rect2 in gaps:
				if x < g.end.x + 0.02 and x + w > g.position.x - 0.02 and lo < g.end.y and hi > g.position.y:
					clear = false
			if clear and hi - lo > 0.05:
				RuinWalls.scorch_board(sv, sn, sc_c, surface, x, x + w, lo, hi, -face - 0.004, -face + 0.016, inner_edge, crown_color(ruin, x + w * 0.5, wall), 0.0, -1.0, false)
			x += w
	# the studs: one at each end, either side of an opening, and a stride
	# apart between (as a carpenter sets them out, near enough)
	var studs: Array[float] = [-half + 0.035, half - 0.035]
	for g: Rect2 in gaps:
		for e: float in [g.position.x - 0.03, g.end.x + 0.03]:
			if e > -half + 0.1 and e < half - 0.1:
				studs.append(e)
	var sx := -half + bits.randf_range(0.45, 0.62)
	while sx < half - 0.25:
		var clear := true
		for s: float in studs:
			if absf(s - sx) < 0.22:
				clear = false
		if clear:
			studs.append(sx)
		sx += bits.randf_range(0.52, 0.64)
	# (a stud a hand deep behind the boards; a house's wall is framed again
	# behind the plaster of its rooms, a barn's isn't)
	var rows: Array[float] = [face - 0.022 - 0.045]
	if lined:
		rows.append(-face + 0.045)
	for s: float in studs:
		var base := RuinWalls.base_at(gaps, s)
		var line := RuinWalls.top_at(runs, s, base)
		var at_corner := absf(s) > half - 0.06
		var top := line + bits.randf_range(-0.3, 0.45) + (0.15 if at_corner else 0.0)
		if not at_corner and bits.randf() < 0.35:
			top = base + bits.randf_range(0.06, 0.3)  # burned to a stump
		top = minf(top, RuinWalls.TOP - 0.03)
		if top - base < 0.05:
			continue
		# (charcoal, cracked, and greyed with ash in places: never one flat
		# black)
		var sc := char_col.lerp(timber, bits.randf_range(0.05, 0.35)).lerp(Color(0.36, 0.34, 0.32), bits.randf_range(0.1, 0.45))
		var lean := bits.randf_range(-0.035, 0.035)
		for z: float in rows:
			var st := top if z == rows[0] else minf(top, base + (top - base) * bits.randf_range(0.6, 1.0))
			k.block(Vector3(0.045, st - base, 0.09), Vector3(s, (base + st) * 0.5, z), "charred", sc, Vector3(0, 0, lean), false)
			k.block(Vector3(0.032, 0.032, 0.09), Vector3(s - sin(lean) * (st - base) * 0.5, st, z), "charred", sc, Vector3(0, 0, PI * 0.25), false)
	# where it closes a corner (its crown runs on past its ends: see
	# RuinWalls.corner), the corner post, the heaviest timber in the frame,
	# standing charred over the corner's own charred plate
	for r: Array in runs:
		if float(r[0]) < half - 0.001 and float(r[1]) > -half + 0.001:
			continue
		var cx := (float(r[0]) + float(r[1])) * 0.5
		var cbase: float = r[2]
		var ctop := minf(float(r[3]) + bits.randf_range(0.05, 0.3), RuinWalls.TOP - 0.03)
		var cc := char_col.lerp(timber, bits.randf_range(0.05, 0.3)).lerp(Color(0.36, 0.34, 0.32), bits.randf_range(0.1, 0.4))
		k.block(Vector3(0.2, bits.randf_range(0.025, 0.045), th - 0.02), Vector3(cx, cbase + 0.012, -0.01), "charred", char_col.darkened(0.45), Vector3.ZERO, false)
		k.block(Vector3(0.12, ctop - cbase, 0.12), Vector3(cx, (cbase + ctop) * 0.5, face - 0.08), "charred", cc, Vector3.ZERO, false)
		k.block(Vector3(0.085, 0.085, 0.12), Vector3(cx, ctop, face - 0.08), "charred", cc, Vector3(0, 0, PI * 0.25), false)
	# the boards, course by course from the body's top: present where the
	# fire's line stays above most of the board's height (each board its own
	# share of it), clear of an opening
	var boards: Array = []  # the boards left: [x0, x1, y0, y1, z0, z1, paint, smoke]
	var yb := 0.34 + floorf((RuinWalls.CUT - 0.34) / pitch) * pitch
	var step := 0.05
	while yb < RuinWalls.TOP - 0.02:
		var lo := maxf(yb, RuinWalls.CUT)
		var hi := minf(yb + pitch, RuinWalls.TOP)
		if hi - lo < 0.05:
			yb += pitch
			continue
		var need := lo + (hi - lo) * bits.randf_range(0.45, 0.85)
		var spans: Array[Vector2] = []
		var a := NAN
		var x := -half
		while x < half - 0.001:
			var mid := x + step * 0.5
			var ok := RuinWalls.top_at(runs, mid, RuinWalls.CUT) >= need and RuinWalls.base_at(gaps, mid) <= lo + 0.03
			for g: Rect2 in gaps:
				if mid > g.position.x and mid < g.end.x and lo < g.end.y and hi > g.position.y:
					ok = false
			if ok and is_nan(a):
				a = x
			elif not ok and not is_nan(a):
				spans.append(Vector2(a, x))
				a = NAN
			x += step
		if not is_nan(a):
			spans.append(Vector2(a, half))
		for si in spans.size():
			# (each board burned back as far as it did, not to a line: one
			# that caught well goes shorter than the one over it)
			var sp: Vector2 = spans[si]
			var moved := Vector2(sp.x + bits.randf_range(-0.12, 0.22), sp.y - bits.randf_range(-0.12, 0.22))
			moved = Vector2(maxf(moved.x, -half), minf(moved.y, half))
			if sp.x <= -half + 0.001:
				moved.x = sp.x
			if sp.y >= half - 0.001:
				moved.y = sp.y
			for g: Rect2 in gaps:
				if lo < g.end.y and hi > g.position.y and moved.x < g.end.x and moved.y > g.position.x:
					moved = sp
			if moved.y - moved.x >= 0.08:
				sp = moved
			if sp.y - sp.x < 0.08:
				continue
			var mid := (sp.x + sp.y) * 0.5
			# (each length of board as near as the fire came to it: see
			# RuinWalls.scorch_board)
			var col := crown_color(ruin, mid, wall)
			var bx0 := sp.x
			while bx0 < sp.y - 0.02:
				var bw := minf(bits.randf_range(0.3, 0.7), sp.y - bx0)
				if sp.y - (bx0 + bw) < 0.12:
					bw = sp.y - bx0
				var smoke := 0.0
				for g: Rect2 in gaps:
					if bx0 < g.end.x + 0.15 and bx0 + bw > g.position.x - 0.15 and lo >= g.end.y - 0.01:
						smoke = 0.3
				# (drawn once the burned edge is known: see below)
				boards.append([bx0, bx0 + bw, lo, hi, face - 0.022, face, col, smoke])
				if absf(lo - yb) < 0.001:
					boards.append([bx0, bx0 + bw, yb - 0.011, yb + 0.011, face, face + 0.016, col.darkened(0.12), smoke])
				bx0 += bw
			for e: Vector2 in [Vector2(sp.x, -1.0), Vector2(sp.y, 1.0)]:
				# (how far it could reach on before the wall's end or an
				# opening: there it was sawn, not burned)
				var room := half - 0.01 - e.y * e.x
				for g: Rect2 in gaps:
					if lo < g.end.y and hi > g.position.y:
						var edge2 := g.position.x if e.y > 0.0 else g.end.x
						var d := (edge2 - e.x) * e.y
						if d > -0.01:
							room = minf(room, d - 0.01)
				if room < 0.04:
					continue
				# the end charred and tapering: the flames climbed, so the
				# upper edge burned back furthest and the lower reaches on
				# past it
				var cl := minf(bits.randf_range(0.03, 0.08), (sp.y - sp.x) * 0.3)
				k.block(Vector3(cl, hi - lo, 0.024), Vector3(e.x - e.y * cl * 0.5, (lo + hi) * 0.5, face - 0.011), "charred", char_col, Vector3.ZERO, false)
				var reach := minf(bits.randf_range(0.03, 0.15), room)
				# (not every end burned to a taper: some just to a black edge)
				if reach > 0.02 and bits.randf() < 0.65:
					var q := bits.randi_range(1, 3)
					var tip := PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5 + float(q) * 0.25, 0.5), Vector2(-0.5, 0.5)])
					# (the shape reaches right: turned round for an end that reaches left)
					k.part(BuildingKit.extrusion("char_tip|%d" % q, tip, 1.0), "charred", Mats.place(Vector3(e.x + e.y * reach * 0.5, (lo + hi) * 0.5, face - 0.011),
						Vector3(0, 0.0 if e.y > 0.0 else PI, bits.randf_range(-0.06, 0.06)), Vector3(reach, hi - lo, 0.02)), char_col.lerp(timber, bits.randf_range(0.0, 0.25)), false)
		yb += pitch
	# how high the boards still stand along the wall (the burned edge, as the
	# boards left it, smoothed by a board's length or so: the heat that
	# burned them off scorched what's below, whatever length it was in)
	# (worked out once every 5 cm along the wall)
	var stand := PackedFloat32Array()
	stand.resize(ceili(wall_len / 0.05) + 1)
	stand.fill(RuinWalls.CUT)
	for b: Array in boards:
		for q in range(maxi(0, ceili((float(b[0]) + half) / 0.05)), mini(stand.size(), ceili((float(b[1]) + half) / 0.05))):
			stand[q] = maxf(stand[q], float(b[3]))
	var edge := func(x: float) -> float:
		var t := 0.0
		for dx: float in [-0.45, -0.3, -0.15, 0.0, 0.15, 0.3, 0.45]:
			t += stand[clampi(roundi((x + dx + half) / 0.05), 0, stand.size() - 1)]
		return t / 7.0
	# (a board up at the burned edge is charcoal: in the charred surface,
	# cracked; the rest in the wall's own, the paint)
	for b: Array in boards:
		var top_d: float = minf(float(edge.call(b[0])), float(edge.call(b[1]))) - float(b[3])
		if top_d < 0.14:
			RuinWalls.scorch_board(ch_v, ch_n, ch_c, "charred", b[0], b[1], b[2], b[3], b[4], b[5], edge, b[6], b[7])
		else:
			RuinWalls.scorch_board(sv, sn, sc_c, surface, b[0], b[1], b[2], b[3], b[4], b[5], edge, b[6], b[7])
	# and below where the frame burned out, the boards that didn't burn
	# through, each length as near as the fire came over it (RuinWalls.scorch): black
	# under the burn, scorched brown, then the paint blistered and peeling
	# for a metre and more down, duller to the sound paint below; smoke up
	# over an opening. Each over its own lap (so the lap shadow is its own),
	# in lengths as the boards lie, clear of an opening.
	var by := 0.34 + floorf((RuinWalls.CUT - 0.34) / pitch) * pitch
	for course in 6:
		var lo := by - pitch * float(course)
		var hi := minf(lo + pitch, RuinWalls.CUT)
		if lo < 0.4:
			break
		var x := -half
		while x < half - 0.05:
			var w := minf(bits.randf_range(0.35, 0.9), half - x)
			if half - (x + w) < 0.15:
				w = half - x
			var mid := x + w * 0.5
			var near := minf(RuinWalls.top_at(runs, x + 0.02, RuinWalls.CUT), RuinWalls.top_at(runs, x + w - 0.02, RuinWalls.CUT)) - hi
			var clear := true
			var smoke := 0.0
			for g: Rect2 in gaps:
				if x < g.end.x + 0.02 and x + w > g.position.x - 0.02 and lo - 0.011 < g.end.y and hi > g.position.y:
					clear = false
				if x < g.end.x + 0.2 and x + w > g.position.x - 0.2 and lo >= g.end.y - 0.3:
					smoke = 0.2
			if clear and hi - lo > 0.05 and near < 2.4:
				# (over its lap, up under the next board's, or to the body's top)
				var b0 := lo - 0.011
				var b1 := hi if hi >= RuinWalls.CUT - 0.001 else hi - 0.011
				RuinWalls.scorch_board(sv, sn, sc_c, surface, x, x + w, b0, b1, face - 0.01, face + 0.018, edge, crown_color(ruin, mid, wall), smoke, 1.0, false)
			x += w
	for group: Array in [[sv, sn, sc_c, surface], [ch_v, ch_n, ch_c, "charred"]]:
		if (group[0] as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = group[0]
		arrays[Mesh.ARRAY_NORMAL] = group[1]
		arrays[Mesh.ARRAY_COLOR] = group[2]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		MeshArrays.keep_arrays(mesh, arrays, true)
		k.part_with(mesh, Mats.vc_variant(Mats.get_mat(group[3])), Transform3D.IDENTITY, Color(1, 1, 1), false)


## (server) This wall's or roof's lamps are out (see house_dark). Whether
## they were on till now.
