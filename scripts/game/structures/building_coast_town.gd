class_name BuildingCoastTown
extends RefCounted
## The houses of a hot, poor city on the Indian Ocean (MogadishuMap): thick
## rendered walls under flat roofs people live on, painted white and the
## colours of ice cream forty years ago, small shuttered windows, steel doors,
## a painted band to hide the dirt, and what has been added since: a room on
## the roof, tin lean-tos, a mosque's minaret, shacks of beaten-out drums.
##
## A "block_house" is one solid building: nobody goes in, it stops shot and
## sight, and it costs a street one structure instead of the fifteen of a house
## that can be fought through (MapGen._house). `st.variant` is its paint
## (0 to PAINTS.size() - 1) and, times STYLE, what it is (HOUSE ... SHACK) and,
## times BLIND, which of a house's walls stand against its neighbours' (1 the
## front, 2 the back, 4 the -x end, 8 the +x end).

const STYLE := 16
const BLIND := 256
const AWAY := 16  # added to its blind walls: a house well off the way the battle goes, spared the finest wear
const HOUSE := 0
const MINARET := 1
const MOSQUE := 2
const HOTEL := 3
const SHACK := 4

const STOREY := BuildingStoreys.STOREY
const PARAPET := 0.75
## Limewash, cream, sand, ochre; faded pink, sea green, pale blue; bare
## cement render; whitewash again, which is what most of the city is.
## All of it bleached by the sun: a colour is what's left of one.
const PAINTS := [Color(0.76, 0.71, 0.62), Color(0.72, 0.65, 0.53), Color(0.66, 0.58, 0.46), Color(0.67, 0.55, 0.4), Color(0.69, 0.57, 0.5), Color(0.58, 0.62, 0.54),
	Color(0.58, 0.63, 0.63), Color(0.54, 0.51, 0.46), Color(0.78, 0.74, 0.66), Color(0.74, 0.69, 0.59)]
## The band along the foot of a wall, and the woodwork.
const BANDS := [Color(0.27, 0.42, 0.5), Color(0.3, 0.44, 0.36), Color(0.5, 0.26, 0.2), Color(0.44, 0.4, 0.34), Color(0.36, 0.5, 0.52)]
const WOODWORK := [Color(0.2, 0.42, 0.46), Color(0.22, 0.38, 0.28), Color(0.3, 0.42, 0.55), Color(0.42, 0.3, 0.2), Color(0.5, 0.48, 0.42)]
const CEMENT := Color(0.52, 0.5, 0.46)
const TIN := [Color(0.5, 0.48, 0.44), Color(0.46, 0.33, 0.24), Color(0.42, 0.27, 0.18), Color(0.38, 0.44, 0.46), Color(0.55, 0.52, 0.46)]
const DARK := Color(0.03, 0.028, 0.025)
## What's painted over the shops, in Somali: shop, pharmacy, tea, restaurant,
## barber, meat, clothes, spares.
const SIGNS := ["DUKAAN", "FARMASHI", "SHAAH", "MAQAAYAD", "TIMO JARE", "HILIB", "DHAR", "QALAB"]
const LINEN := [Color(0.82, 0.8, 0.74), Color(0.62, 0.24, 0.2), Color(0.25, 0.4, 0.55), Color(0.75, 0.6, 0.25), Color(0.4, 0.5, 0.36), Color(0.55, 0.35, 0.5)]


## A structure of this kind's model (StructureModels).
static func build(job: StructureModelJob) -> void:
	var st := job.st
	var k := st._kit(job.rng)
	var paint: Color = Res.vary(PAINTS[st.variant % STYLE % PAINTS.size()], 0.05, job.rng)
	match st.variant % BLIND / STYLE:
		MINARET:
			minaret(k, st.size, paint)
		MOSQUE:
			mosque(k, st.size, paint, job.rng)
		HOTEL:
			hotel(k, st.size, paint, job.rng)
		SHACK:
			shack(k, st.size, job.rng)
		_:
			house(k, st.size, paint, job.rng, st.variant / BLIND)


## How many storeys a building `h` tall to its parapet's top has.
static func storeys(h: float) -> int:
	return maxi(1, roundi((h - PARAPET - 0.2) / STOREY))


## The height of one of `n` storeys, to the top of its parapet.
static func height(n: int) -> float:
	return n * STOREY + PARAPET + 0.2


# --- houses -----------------------------------------------------------------------------

static func house(k: BuildingKit, size: Vector3, col: Color, rng: RandomNumberGenerator, blind := 0) -> void:
	var n := storeys(size.y)
	var top := n * STOREY
	var wood: Color = WOODWORK[rng.randi() % WOODWORK.size()]
	var band: Variant = BANDS[rng.randi() % BANDS.size()] if rng.randf() < 0.55 else null
	var shops := rng.randf() < 0.5
	var balcony := n > 1 and rng.randf() < 0.45
	_core(k, size, top)
	for si: int in 4:
		var length := size.x if si < 2 else size.z - 0.8
		var fk := _face(k, size, si)
		if (blind & (1 << si)) != 0:
			# (hard up against next door, or as good as: nobody has ever painted it)
			fk.plate(Vector3(length, top, 0.2), Vector3(0, top * 0.5, -0.1), "plaster", CEMENT)
			continue
		var bays := maxi(1, roundi(length / 3.0))
		for s: int in n:
			var ground := s == 0
			var sk := fk.at_point(Vector3(0, s * STOREY, 0))
			if ground and si == 0:
				_street_front(sk, length, bays, col, wood, shops, rng)
				continue
			var xs: Array[float] = []
			for i: int in bays:
				if rng.randf() < ((0.9 if si == 0 else 0.6) if not ground else 0.4):
					xs.append((i + 0.5) * length / bays - length * 0.5)
			var dirt := RandomNumberGenerator.new()
			dirt.seed = rng.randi()
			BuildingStoreys.wall(sk, length, STOREY, xs, "plaster", col, dirt if (blind & AWAY) == 0 else null)
			for x: float in xs:
				_window(sk, x, col, wood, rng)
		if band is Color:
			_dado(fk, length, band, si == 0, rng)
		_dust(fk, length, top, col, rng)
		if (blind & AWAY) == 0:
			_wear(fk, length, top, col, rng)
		if balcony and si == 0:
			for s: int in range(1, n):
				_balcony(fk.at_point(Vector3(0, s * STOREY, 0)), length * rng.randf_range(0.5, 0.9), col, rng)
	if n == 1 and rng.randf() < 0.45:
		_tin_roof(k, size, top, rng)
	else:
		_roof(k, size, top, col, rng)


## The black inside of it, seen through a window with nothing in it.
static func _core(k: BuildingKit, size: Vector3, top: float) -> void:
	k.plate(Vector3(size.x - 0.84, top - 0.05, size.z - 0.84), Vector3(0, top * 0.5, 0), "plain_dark", DARK)


## A kit on one of its faces: 0 the street's (-z), 1 the back, 2 and 3 the ends.
static func _face(k: BuildingKit, size: Vector3, si: int) -> BuildingKit:
	match si:
		0:
			return k.at_point(Vector3(0, 0, -size.z * 0.5), Vector3(0, PI, 0))
		1:
			return k.at_point(Vector3(0, 0, size.z * 0.5))
		2:
			return k.at_point(Vector3(-size.x * 0.5, 0, 0), Vector3(0, -PI * 0.5, 0))
	return k.at_point(Vector3(size.x * 0.5, 0, 0), Vector3(0, PI * 0.5, 0))


## A window: a pair of board shutters pulled to against the sun, or folded
## back from a black room, some with iron bars, a few with nothing left in them.
static func _window(k: BuildingKit, x: float, col: Color, wood: Color, rng: RandomNumberGenerator) -> void:
	var size := BuildingStoreys.WINDOW
	var c := Vector3(x, BuildingStoreys.SILL + size.y * 0.5, 0)
	BuildingOpenings.sill(k, x, c.y - size.y * 0.5, size.x, 0.1, "plaster", col)
	var style := "louvred" if rng.randf() < 0.45 else "boarded"
	var r := rng.randf()
	if r < 0.5:
		for sx: float in [-1.0, 1.0]:
			if sx > 0.0 and rng.randf() < 0.12:
				continue  # (that one has gone for firewood)
			k.part(BuildingOpenings.shutter_shape(Vector2(size.x * 0.5, size.y), style), "paint", Mats.place(c + Vector3(sx * size.x * 0.25, 0, -0.1), Vector3.ZERO), Res.vary(wood, 0.06, rng))
	elif r < 0.8:
		k.part(BuildingOpenings.frame_shape(size.x, size.y, 1, -1.0), "paint", Mats.place(c + Vector3(0, 0, -0.16), Vector3.ZERO), wood)
		for sx: float in [-1.0, 1.0]:
			if rng.randf() < 0.85:
				BuildingOpenings.shutter(k, c + Vector3(sx * size.x * 0.5, 0, 0.02), Vector2(size.x * 0.5 + 0.02, size.y), sx, rng.randf_range(0.05, 0.7), style, wood)
	elif r < 0.93:
		for i: int in 6:
			k.rod(c + Vector3((i - 2.5) * 0.18, -size.y * 0.5, -0.08), c + Vector3((i - 2.5) * 0.18, size.y * 0.5, -0.08), 0.011, "metal_dark", Color(0.2, 0.16, 0.13), 5, false)
	if rng.randf() < 0.3:
		# a slab over it to keep the sun off
		k.box(Vector3(size.x + 0.5, 0.09, 0.5), c + Vector3(0, size.y * 0.5 + 0.16, 0.24), "concrete", CEMENT)


## The ground floor on the street: steel doors, or a row of shops with their
## shutters down and what they sell painted over them.
static func _street_front(k: BuildingKit, length: float, bays: int, col: Color, wood: Color, shops: bool, rng: RandomNumberGenerator) -> void:
	var bw := length / bays
	var door := rng.randi() % bays
	for i: int in bays:
		var c := Vector3((i + 0.5) * bw - length * 0.5, 0, 0)
		var bk := k.at_point(c)
		if shops and bw > 2.4:
			var w := minf(2.2, bw - 0.6)
			_pier(bk, bw, w, 2.3, col)
			if rng.randf() < 0.75:
				BuildingOpenings.roller_door(bk, Vector3(0, 0, -0.22), Vector2(w, 2.3), Res.vary(wood if rng.randf() < 0.5 else TIN[rng.randi() % TIN.size()], 0.08, rng))
			_sign(bk.at_point(Vector3(0, 2.52, 0.0)), bw - 0.24, rng)
		elif i == door:
			_pier(bk, bw, 1.15, 2.15, col)
			for sx: float in [-1.0, 1.0]:
				BuildingOpenings.leaf(bk.at_point(Vector3(sx * 0.575, 0, -0.14)), Vector2(0.57, 2.12), "steel", wood, -sx, "paint")
			bk.box(Vector3(1.6, 0.14, 0.5), Vector3(0, 0.07, 0.25), "concrete", CEMENT)
		else:
			var xs: Array[float] = []
			if rng.randf() < 0.7:
				xs.append(0.0)
			BuildingStoreys.wall(bk, bw, STOREY, xs, "plaster", col, null)
			if not xs.is_empty():
				_window(bk, 0.0, col, wood, rng)


## The wall round an opening `w` wide and `h` high in a bay `bw` wide.
static func _pier(k: BuildingKit, bw: float, w: float, h: float, col: Color) -> void:
	var pw := (bw - w) * 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(pw, h, 0.4), Vector3(sx * (w + pw) * 0.5, h * 0.5, -0.2), "plaster", col)
	k.box(Vector3(bw, STOREY - h, 0.4), Vector3(0, (STOREY + h) * 0.5, -0.2), "plaster", col)


static func _sign(k: BuildingKit, w: float, rng: RandomNumberGenerator) -> void:
	var ground: Color = Res.vary(BANDS[rng.randi() % BANDS.size()] if rng.randf() < 0.6 else Color(0.78, 0.74, 0.62), 0.06, rng)
	k.plate(Vector3(w, 0.5, 0.03), Vector3(0, 0, 0.16), "paint", ground, Vector3.ZERO, true)
	if rng.randf() < 0.85:
		var text: String = SIGNS[rng.randi() % SIGNS.size()]
		var ink := Color(0.85, 0.82, 0.72) if ground.get_luminance() < 0.5 else Color(0.5, 0.14, 0.1)
		BuildingFittings.stencil(k.at_point(Vector3(0, 0, 0.176)), text, minf(0.3, w / (text.length() * 0.95)), ink)


## The painted band along the foot of the wall (not across a shop's front).
static func _dado(k: BuildingKit, length: float, col: Color, street: bool, rng: RandomNumberGenerator) -> void:
	if street:
		return
	k.plate(Vector3(length, 0.95, 0.012), Vector3(0, 0.48, 0.006), "plaster", Res.vary(col, 0.05, rng))


## Red dust splashed and rubbed up a wall from an unmade street, black runs
## down from the roof's edge after every rain, and a square of raw cement where
## somebody has made something good.
static func _dust(k: BuildingKit, length: float, top: float, col: Color, rng: RandomNumberGenerator) -> void:
	var tint := Mats.tint_for("plaster", col)
	var tone := func(_p: Vector2) -> Color: return tint
	var half := length * 0.5 - 0.05
	var high := rng.randf_range(0.7, 1.5)
	var ph := rng.randf() * TAU
	BuildingWeathering.stain(k, Rect2(-half, 0.02, half * 2.0, high), "plaster", tone, Color(0.74, 0.55, 0.38), func(u: float, v: float) -> float:
		return (0.85 + 0.25 * sin(u * length * 1.3 + ph)) * pow(1.0 - v, 1.3), maxi(3, ceili(length / 1.1)), 3, 8, 0.013)
	for i: int in rng.randi_range(1, 1 + int(length / 2.5)):
		var w := rng.randf_range(0.2, 0.75)
		var x := rng.randf_range(-half + w, half - w)
		var down := rng.randf_range(0.5, minf(2.4, top - 0.3))
		var deep := rng.randf_range(0.35, 0.8)
		BuildingWeathering.stain(k, Rect2(x - w * 0.5, top - down, w, down), "plaster", tone, Color(0.44, 0.41, 0.37), func(u: float, v: float) -> float:
			return deep * (1.0 - absf(u * 2.0 - 1.0)) * pow(v, 0.8), 2, 3, 7, 0.016)
	if rng.randf() < 0.15 and length > 3.0:
		var s := Vector2(rng.randf_range(0.4, 1.0), rng.randf_range(0.3, 0.8))
		k.plate(Vector3(s.x, s.y, 0.012), Vector3(rng.randf_range(-half + s.x, half - s.x), rng.randf_range(0.9, top - 0.8), 0.012), "plaster", Res.vary(col.lerp(CEMENT, 0.45), 0.05, rng), Vector3(0, 0, rng.randf_range(-0.05, 0.05)), true)


## A yard's wall: block and plaster in the colour of whoever's house it goes
## with, its top course knocked about or never finished, and broken bottles
## set along some of them. (Barbed wire is what the modern compound's wall
## wears, and with 1,600 of these in the city its barbs alone took more
## graphics memory than every house together.)
static func yard_wall(k: BuildingKit, size: Vector3, rng: RandomNumberGenerator) -> void:
	var raw := rng.randf() < 0.3  # (never plastered)
	var col := Res.vary(CEMENT if raw else PAINTS[rng.randi() % PAINTS.size()], 0.06, rng)
	var body := size.y - 0.24
	k.box(Vector3(size.x, body, size.z * 0.8), Vector3(0, body * 0.5, 0), "plaster", col)
	var x := -size.x * 0.5
	var tops: Array[Vector2] = []
	while x < size.x * 0.5 - 0.05:
		var run := minf(rng.randf_range(0.8, 2.4), size.x * 0.5 - x)
		if rng.randf() < 0.86:
			var h := 0.24 if rng.randf() < 0.75 else rng.randf_range(0.1, 0.2)
			k.box(Vector3(run - 0.01, h, size.z * 0.8), Vector3(x + run * 0.5, body + h * 0.5, 0), "plaster", col)
			tops.append(Vector2(x + run * 0.5, body + h))
		x += run
	if not raw and rng.randf() < 0.3:
		for t: Vector2 in tops:
			for i: int in 5:
				var tall := rng.randf_range(0.05, 0.12)
				var glass := Color(0.2, 0.34, 0.2) if rng.randf() < 0.6 else Color(0.36, 0.24, 0.12)
				k.plate(Vector3(0.05, tall, 0.012), Vector3(t.x + (i - 2) * 0.14, t.y + tall * 0.4, rng.randf_range(-0.1, 0.1)), "steel", glass, Vector3(0, rng.randf() * PI, rng.randf_range(-0.4, 0.4)))
	for turn: float in [0.0, PI]:
		var fk := k.at_point(Vector3(0, 0, size.z * (0.4 if turn == 0.0 else -0.4)), Vector3(0, turn, 0))
		if size.x > 2.0:
			_dust(fk, size.x, body, col, rng)
			if rng.randf() < 0.3:
				BuildingWeathering.pocks(fk, Vector2(rng.randf_range(-0.3, 0.3) * size.x, rng.randf_range(0.8, body - 0.5)), rng.randf_range(0.6, 1.4), rng.randi_range(5, 12), Color(0.5, 0.44, 0.36), rng, [], size.x * 0.5)


## A roof of tin, one low slope from front to back, every sheet of it a
## different age and none of them quite straight, held down with whatever's heavy.
static func _tin_roof(k: BuildingKit, size: Vector3, top: float, rng: RandomNumberGenerator) -> void:
	var tip := rng.randf_range(0.05, 0.09) * (1.0 if rng.randf() < 0.5 else -1.0)
	var rows := maxi(1, ceili((size.z + 0.7) / 3.2))
	var deep := (size.z + 0.7) / rows
	var base: Color = TIN[rng.randi() % TIN.size()]
	for r: int in rows:
		var z := (r + 0.5) * deep - (size.z + 0.7) * 0.5
		_tin(k, Vector3(0, top + 0.12 + absf(tip) * size.z * 0.5 - tip * z + (r % 2) * 0.03, z), Vector2(size.x + 0.5, deep + 0.15), Vector3(tip, 0, rng.randf_range(-0.012, 0.012)), rng, base)
	# (the wall's head under the high side of it)
	k.box(Vector3(size.x - 0.05, absf(tip) * size.z, 0.3), Vector3(0, top + absf(tip) * size.z * 0.5, -signf(tip) * (size.z * 0.5 - 0.2)), "plaster", CEMENT)


## Two years of war on a wall: bursts across it, render fallen off the brick.
static func _wear(k: BuildingKit, length: float, top: float, col: Color, rng: RandomNumberGenerator) -> void:
	var tint := Mats.tint_for("plaster", col)
	var tone := func(_p: Vector2) -> Color: return tint
	if rng.randf() < 0.55:
		BuildingWeathering.pocks(k, Vector2(rng.randf_range(-0.35, 0.35) * length, rng.randf_range(1.0, top - 0.8)), rng.randf_range(0.8, 2.2), rng.randi_range(8, 22), Color(0.5, 0.44, 0.36), rng, [], length * 0.5)
	if rng.randf() < 0.14 and length > 5.0:
		var at := Vector2(rng.randf_range(-0.3, 0.3) * length, rng.randf_range(1.4, top - 1.0))
		BuildingWeathering.scar(k, at, rng.randf_range(0.5, 0.9), "plaster", tone, Color(0.46, 0.38, 0.31), Color(0.5, 0.44, 0.36), rng, [], length * 0.5)


static func _balcony(k: BuildingKit, w: float, col: Color, rng: RandomNumberGenerator) -> void:
	const DEEP := 1.05
	k.box(Vector3(w, 0.14, DEEP), Vector3(0, 0.0, DEEP * 0.5), "concrete", CEMENT)
	if rng.randf() < 0.5:
		k.box(Vector3(w, 0.8, 0.1), Vector3(0, 0.45, DEEP - 0.05), "plaster", col)
	else:
		k.bar(Vector3(-w * 0.5, 0.9, DEEP - 0.05), Vector3(w * 0.5, 0.9, DEEP - 0.05), 0.05, 0.05, "metal_dark", Color(0.24, 0.2, 0.17))
		var bars := int(w / 0.22)
		for i: int in bars + 1:
			var x := -w * 0.5 + i * w / bars
			k.bar(Vector3(x, 0.05, DEEP - 0.05), Vector3(x, 0.9, DEEP - 0.05), 0.018, 0.018, "metal_dark", Color(0.24, 0.2, 0.17), false)
	if rng.randf() < 0.6:
		_washing(k.at_point(Vector3(0, 0.98, DEEP)), w * 0.7, 0.75, rng)


## A line of washing `w` wide hanging down from the origin.
static func _washing(k: BuildingKit, w: float, drop: float, rng: RandomNumberGenerator) -> void:
	k.rod(Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), 0.006, "metal_dark", Color(0.3, 0.3, 0.28), 4, false)
	var x := -w * 0.5 + 0.1
	while x < w * 0.5 - 0.35:
		var cw := rng.randf_range(0.35, 1.0)
		var h := drop * rng.randf_range(0.6, 1.0)
		k.plate(Vector3(cw, h, 0.012), Vector3(x + cw * 0.5, -h * 0.5, 0.015), "canvas", Res.vary(LINEN[rng.randi() % LINEN.size()], 0.08, rng), Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.05, 0.05), 0), true)
		x += cw + rng.randf_range(0.05, 0.4)


## The roof: a parapet, and the rest of the household's life.
static func _roof(k: BuildingKit, size: Vector3, top: float, col: Color, rng: RandomNumberGenerator) -> void:
	var wear := RandomNumberGenerator.new()
	wear.seed = rng.randi()
	BuildingRoofs.flat(k, size.x - 0.4, size.z - 0.4, top, {"material": "plaster", "col": col, "parapet": PARAPET, "deck": Color(0.58, 0.54, 0.47), "wear": wear, "scuppers": 0})
	var y := top + 0.2
	var hx := size.x * 0.5 - 1.4
	var hz := size.z * 0.5 - 1.4
	if hx < 0.8 or hz < 0.8:
		return
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	if rng.randf() < 0.4 and hx > 2.6:
		# the stairs come up into a room of their own, a tin awning off its side
		var at := Vector3(side * (hx - 0.6), y, hz - 0.6)
		k.box(Vector3(2.6, 2.3, 2.4), at + Vector3(0, 1.15, 0), "plaster", Res.vary(col, 0.06, rng))
		k.box(Vector3(2.9, 0.14, 2.7), at + Vector3(0, 2.34, 0), "concrete", CEMENT)
		k.plate(Vector3(0.85, 1.9, 0.03), at + Vector3(0.2, 0.95, -1.21), "plain_dark", DARK)
		if rng.randf() < 0.6:
			_tin(k, at + Vector3(-side * 2.5, 1.95, 0), Vector2(2.6, 2.2), Vector3(0.05, 0, side * 0.1), rng)
			for sz: float in [-0.9, 0.9]:
				k.rod(at + Vector3(-side * 3.6, 0, sz), at + Vector3(-side * 3.6, 1.86, sz), 0.035, "wood", Color(0.4, 0.33, 0.25), 6)
	if rng.randf() < 0.55:
		BuildingFittings.water_tank(k, Vector3(-side * hx, y, rng.randf_range(-hz, hz)), 0.5, 1.0, Color(0.3, 0.33, 0.34) if rng.randf() < 0.5 else Color(0.42, 0.3, 0.22))
	if rng.randf() < 0.45:
		var line := k.at_point(Vector3(0, y + 1.75, -hz * rng.randf()), Vector3(0, rng.randf_range(-0.3, 0.3), 0))
		var lw := minf(4.6, hx * 1.6)
		for e: float in [-0.5, 0.5]:
			line.rod(Vector3(lw * e, -1.75, 0), Vector3(lw * e, 0.05, 0), 0.03, "wood", Color(0.42, 0.35, 0.27), 6)
		_washing(line, lw, 1.1, rng)
	if rng.randf() < 0.35:
		# the starter bars of a storey nobody has had the money to build
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var foot := Vector3(sx * (size.x * 0.5 - 0.35), y + 0.4, sz * (size.z * 0.5 - 0.35))
				k.box(Vector3(0.3, 0.75, 0.3), foot + Vector3(0, 0.3, 0), "concrete", CEMENT)
				for b: int in 4:
					var o := Vector3((b % 2 - 0.5) * 0.18, 0.6, (b / 2 - 0.5) * 0.18)
					k.rod(foot + o, foot + o + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.5, 0.95), rng.randf_range(-0.12, 0.12)), 0.01, "metal_dark", Color(0.36, 0.2, 0.12), 4, false)
	if rng.randf() < 0.4:
		var ak := k.at_point(Vector3(hx * rng.randf_range(-0.6, 0.6), y, hz), Vector3(0, rng.randf() * TAU, 0))
		ak.rod(Vector3.ZERO, Vector3(0, 2.6, 0), 0.018, "metal_dark", Color(0.4, 0.4, 0.4), 5)
		for i: int in 5:
			ak.rod(Vector3(-0.4 + i * 0.04, 2.5, -0.5 + i * 0.24), Vector3(0.4 - i * 0.04, 2.5, -0.5 + i * 0.24), 0.008, "metal_dark", Color(0.5, 0.5, 0.5), 4, false)
		ak.rod(Vector3(0, 2.5, -0.55), Vector3(0, 2.5, 0.5), 0.01, "metal_dark", Color(0.5, 0.5, 0.5), 4, false)


## A sheet of tin, rusted, `size` across, and the stones that hold it down.
static func _tin(k: BuildingKit, at: Vector3, size: Vector2, tilt: Vector3, rng: RandomNumberGenerator, like: Variant = null) -> void:
	var n := maxi(1, roundi(size.x / 0.9))
	var tk := k.at_point(at, tilt)
	for i: int in n:
		var w := size.x / n
		tk.plate(Vector3(w + 0.08, 0.025, size.y + rng.randf_range(-0.15, 0.25)), Vector3((i + 0.5) * w - size.x * 0.5, (i % 2) * 0.02, rng.randf_range(-0.08, 0.08)), "corrugated", Res.vary(like if like is Color and rng.randf() < 0.7 else TIN[rng.randi() % TIN.size()], 0.06, rng), Vector3(0, rng.randf_range(-0.03, 0.03), 0), true)
	for i: int in rng.randi_range(1, 4):
		var p := Vector3(rng.randf_range(-0.45, 0.45) * size.x, 0.09, rng.randf_range(-0.45, 0.45) * size.y)
		if rng.randf() < 0.3:
			tk.part(Res.torus(0.19, 0.33), "rubber", Mats.place(p, Vector3.ZERO), Color(0.08, 0.08, 0.08))
		else:
			tk.box(Vector3(0.32, 0.17, 0.2), p, "concrete", CEMENT, Vector3(0, rng.randf() * TAU, 0))


## A shack of poles, tin and sacking.
static func shack(k: BuildingKit, size: Vector3, rng: RandomNumberGenerator) -> void:
	var h := size.y - 0.35
	for si: int in 4:
		var length := size.x if si < 2 else size.z
		var fk := _face(k, size, si)
		var n := maxi(2, roundi(length / 0.85))
		var gap := rng.randi() % n if si == 0 else -1
		for i: int in n:
			var w := length / n
			var x := (i + 0.5) * w - length * 0.5
			if i == gap:
				fk.plate(Vector3(w, h - 0.15, 0.02), Vector3(x, h * 0.5, -0.1), "canvas", Res.vary(LINEN[rng.randi() % LINEN.size()].darkened(0.25), 0.06, rng))
				continue
			var tall := h + rng.randf_range(-0.12, 0.18)
			fk.plate(Vector3(w + 0.09, tall, 0.025), Vector3(x, tall * 0.5, (i % 2) * 0.028), "corrugated", Res.vary(TIN[rng.randi() % TIN.size()], 0.07, rng), Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03)), true)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.rod(Vector3(sx * size.x * 0.5, 0, sz * size.z * 0.5), Vector3(sx * size.x * 0.5 + rng.randf_range(-0.05, 0.05), h + 0.25, sz * size.z * 0.5), 0.05, "bark", Color(0.36, 0.3, 0.24), 6)
	_tin(k, Vector3(0, h + 0.18, 0), Vector2(size.x + 0.5, size.z + 0.6), Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.05, 0.05)), rng)


## A hotel from better days: five storeys, a balcony to every room.
static func hotel(k: BuildingKit, size: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var n := storeys(size.y)
	var top := n * STOREY
	_core(k, size, top)
	for si: int in 4:
		var length := size.x if si < 2 else size.z - 0.8
		var fk := _face(k, size, si)
		var bays := maxi(1, roundi(length / 3.3))
		var bw := length / bays
		for s: int in n:
			var sk := fk.at_point(Vector3(0, s * STOREY, 0))
			if s == 0 and si == 0:
				# an arcade along the street
				for i: int in bays:
					_pier(sk.at_point(Vector3((i + 0.5) * bw - length * 0.5, 0, 0)), bw, bw - 0.7, 2.45, col)
				continue
			var xs: Array[float] = []
			for i: int in bays:
				if si < 2 or i % 2 == 0:
					xs.append((i + 0.5) * bw - length * 0.5)
			var dirt := RandomNumberGenerator.new()
			dirt.seed = rng.randi()
			BuildingStoreys.wall(sk, length, STOREY, xs, "plaster", col, dirt)
			for x: float in xs:
				_window(sk, x, col, WOODWORK[0], rng)
				if si == 0:
					_balcony(sk.at_point(Vector3(x, 0, 0)), bw - 0.5, col, rng)
		_wear(fk, length, top, col, rng)
	_roof(k, size, top, col, rng)
	var front := _face(k, size, 0)
	front.box(Vector3(6.4, 1.25, 0.12), Vector3(0, top + 1.25, -0.1), "paint", Color(0.2, 0.34, 0.42))
	BuildingFittings.stencil(front.at_point(Vector3(0, top + 1.25, -0.03)), "HOTEL", 0.85, Color(0.86, 0.83, 0.74))


# --- the mosque ---------------------------------------------------------------------------

## Its hall: plain white walls, tall arched windows, a row of merlons, a dome.
static func mosque(k: BuildingKit, size: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var top := size.y - PARAPET
	k.box(Vector3(size.x, top, size.z), Vector3(0, top * 0.5, 0), "plaster", col)
	k.box(Vector3(size.x + 0.24, 0.2, size.z + 0.24), Vector3(0, top, 0), "plaster", col.lightened(0.05))
	for si: int in 4:
		var length := size.x if si < 2 else size.z
		var fk := _face(k, size, si)
		var bays := maxi(2, roundi(length / 2.9))
		for i: int in bays:
			var x := (i + 0.5) * length / bays - length * 0.5
			var door := si == 0 and i == bays / 2
			_arch(fk.at_point(Vector3(x, 0.0 if door else 1.1, 0)), 1.5 if door else 0.95, 2.6 if door else 1.9, col, Color(0.16, 0.32, 0.26))
		var n := int(length / 0.8)
		for i: int in n:
			fk.box(Vector3(0.46, 0.55, 0.2), Vector3((i + 0.5) * length / n - length * 0.5, top + 0.36, -0.1), "plaster", col.lightened(0.04))
			fk.prism(Vector3(0.46, 0.25, 0.2), Vector3((i + 0.5) * length / n - length * 0.5, top + 0.76, -0.1), "plaster", col.lightened(0.04))
		_wear(fk, length, top, col, rng)
	var r := minf(size.x, size.z) * 0.27
	k.cyl(r * 1.04, r * 1.08, 0.9, Vector3(0, top + 0.45, 0), "plaster", col, Vector3.ZERO, 20)
	k.part(BuildingKit.lathe("mosque_dome", _dome(), 24), "paint", Mats.place(Vector3(0, top + 0.9, 0), Vector3.ZERO, Vector3(r, r, r)), Color(0.24, 0.42, 0.34))
	_crescent(k, Vector3(0, top + 0.9 + r * 1.22, 0))


## An onion's outline, a unit across at its widest.
static func _dome() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(0.0, 1.24), Vector2(0.03, 1.16)])
	for i: int in range(1, 11):
		var a := lerpf(1.42, -0.12, i / 10.0)
		out.append(Vector2(cos(a), sin(a) + 0.12 * pow(maxf(0.0, sin(a)), 6.0)))
	return out


static func _crescent(k: BuildingKit, at: Vector3) -> void:
	k.rod(at, at + Vector3(0, 0.7, 0), 0.03, "metal_dark", Color(0.55, 0.45, 0.2), 6)
	for i: int in 9:
		var a := lerpf(-0.8, PI + 0.8, i / 8.0)
		var b := lerpf(-0.8, PI + 0.8, (i + 1) / 8.0)
		if i < 8:
			k.rod(at + Vector3(cos(a), -sin(a), 0) * 0.24 + Vector3(0, 0.95, 0), at + Vector3(cos(b), -sin(b), 0) * 0.24 + Vector3(0, 0.95, 0), 0.03, "metal_dark", Color(0.55, 0.45, 0.2), 5, false)


## A pointed arch with its foot at the origin: a dark opening, a raised
## surround, a pierced screen in it.
static func _arch(k: BuildingKit, w: float, h: float, col: Color, screen: Color) -> void:
	var spring := h - w * 0.62
	var outline := func(grow: float) -> PackedVector2Array:
		var o := PackedVector2Array([Vector2(-w * 0.5 - grow, 0), Vector2(w * 0.5 + grow, 0)])
		for i: int in 13:
			var u := i / 12.0
			var x := lerpf(w * 0.5 + grow, -w * 0.5 - grow, u)
			o.append(Vector2(x, spring + (w * 0.62 + grow) * pow(1.0 - absf(u * 2.0 - 1.0) ** 1.8, 0.62)))
		return o
	k.part(BuildingKit.extrusion("arch|%.2f|%.2f" % [w, h], outline.call(0.14), 0.06), "plaster", Mats.place(Vector3(0, 0, 0.03), Vector3.ZERO), col.lightened(0.06))
	k.part(BuildingKit.extrusion("arch_in|%.2f|%.2f" % [w, h], outline.call(0.0), 0.02), "plain_dark", Mats.place(Vector3(0, 0, 0.066), Vector3.ZERO), DARK, false)
	var n := int(w / 0.16)
	for i: int in range(1, n):
		var x := i * w / n - w * 0.5
		k.plate(Vector3(0.028, spring, 0.02), Vector3(x, spring * 0.5, 0.085), "paint", screen)
	for i: int in int(spring / 0.3):
		k.plate(Vector3(w, 0.028, 0.02), Vector3(0, 0.15 + i * 0.3, 0.088), "paint", screen)


## The minaret: a square foot, an octagonal shaft, the gallery the call is
## given from (its loudspeakers), and a small dome.
static func minaret(k: BuildingKit, size: Vector3, col: Color) -> void:
	var w := size.x
	var g := size.y * 0.7  # the gallery's floor
	k.box(Vector3(w, 4.2, w), Vector3(0, 2.1, 0), "plaster", col)
	k.box(Vector3(w + 0.2, 0.25, w + 0.2), Vector3(0, 4.2, 0), "plaster", col.lightened(0.05))
	k.cyl(w * 0.4, w * 0.46, g - 4.2, Vector3(0, (g + 4.2) * 0.5, 0), "plaster", col, Vector3.ZERO, 8)
	for y: float in [0.45, 0.75]:
		k.cyl(w * 0.45, w * 0.45, 0.35, Vector3(0, lerpf(4.2, g, y), 0), "paint", Color(0.26, 0.44, 0.38), Vector3.ZERO, 8, false)
	k.cyl(w * 0.72, w * 0.42, 0.7, Vector3(0, g - 0.35, 0), "plaster", col.lightened(0.04), Vector3.ZERO, 16)
	k.cyl(w * 0.72, w * 0.72, 0.12, Vector3(0, g + 0.06, 0), "concrete", CEMENT, Vector3.ZERO, 16)
	for i: int in 16:
		var a := TAU * i / 16.0
		var b := TAU * (i + 1) / 16.0
		var p := Vector3(cos(a), 0, sin(a)) * w * 0.68
		var q := Vector3(cos(b), 0, sin(b)) * w * 0.68
		k.rod(p + Vector3(0, g, 0), p + Vector3(0, g + 1.0, 0), 0.03, "paint", col, 5, false)
		k.rod(p + Vector3(0, g + 1.0, 0), q + Vector3(0, g + 1.0, 0), 0.04, "paint", col, 5, false)
	var up := size.y - g - w * 0.55
	k.cyl(w * 0.27, w * 0.3, up, Vector3(0, g + up * 0.5, 0), "plaster", col, Vector3.ZERO, 8)
	for i: int in 4:
		var a := i * PI * 0.5
		k.cyl(0.24, 0.05, 0.4, Vector3(sin(a), 0, cos(a)) * w * 0.42 + Vector3(0, g + up - 0.5, 0), "metal_dark", Color(0.55, 0.55, 0.53), Vector3(PI * 0.5, a, 0), 10)
	k.cyl(w * 0.4, w * 0.4, 0.16, Vector3(0, g + up, 0), "plaster", col.lightened(0.05), Vector3.ZERO, 12)
	k.part(BuildingKit.lathe("mosque_dome", _dome(), 24), "paint", Mats.place(Vector3(0, g + up + 0.1, 0), Vector3.ZERO, Vector3.ONE * w * 0.33), Color(0.24, 0.42, 0.34))
	_crescent(k, Vector3(0, g + up + 0.1 + w * 0.4, 0))


# --- set dressing (Decor) ------------------------------------------------------------------

## The kinds of Decor made here: "coast_far" (a house of the city past the
## edge of the map, `ex` its size), "coast_palm" (`ex` its height),
## "coast_barrow", "coast_heap" (rubbish nobody collects, `ex` its size),
## "coast_tyres" (a waist-high heap of tyres, dragged there to be set alight),
## "coast_rubble" (what's left where a wall came down, `ex` its size),
## "coast_wires" (wires slung over a street, `ex` how wide it is, across x).
static func dress(k: BuildingKit, kind: String, ex: Variant, rng: RandomNumberGenerator) -> void:
	match kind:
		"coast_far":
			_far(k, ex, rng)
		"coast_palm":
			_palm(k, float(ex), rng)
		"coast_barrow":
			_barrow(k, rng)
		"coast_heap":
			_heap(k, float(ex), rng)
		"coast_tyres":
			_tyre_heap(k, rng)
		"coast_rubble":
			_rubble(k, float(ex), rng)
		"coast_wires":
			_wires(k, float(ex), rng)


## Broken block and render in a spill against a wall, reinforcing rods out of it.
static func _rubble(k: BuildingKit, r: float, rng: RandomNumberGenerator) -> void:
	k.part(Res.dome(0.5, 12), "earth", Mats.place(Vector3(0, -0.08, 0), Vector3(0, rng.randf() * TAU, 0), Vector3(r * 2.1, r * 0.6, r * 1.5)), Color(0.5, 0.44, 0.35))
	for i: int in int(14 + r * 16.0):
		var a := rng.randf() * TAU
		var u := pow(rng.randf(), 0.6) * 1.15
		var s := rng.randf_range(0.12, 0.5) * (1.25 - u * 0.6)
		var p := Vector3(cos(a) * u * r, 0.3 * r * sqrt(maxf(0.0, 1.0 - u * u)) + s * 0.15, sin(a) * u * r * 0.72)
		var turn := Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
		if rng.randf() < 0.7:
			k.box(Vector3(s, s * rng.randf_range(0.35, 0.7), s * rng.randf_range(0.5, 1.0)), p, "concrete", Res.vary(CEMENT, 0.08, rng), turn)
		else:
			k.box(Vector3(s * 1.3, 0.05, s), p, "plaster", Res.vary(PAINTS[rng.randi() % PAINTS.size()], 0.05, rng), turn)
	for i: int in rng.randi_range(0, 4):
		var foot := Vector3(rng.randf_range(-0.5, 0.5) * r, 0.1, rng.randf_range(-0.4, 0.4) * r)
		k.rod(foot, foot + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.4, 0.9), rng.randf_range(-0.5, 0.5)), 0.009, "metal_dark", Color(0.33, 0.18, 0.11), 4, false)


## A tangle of wires over a street from one roof to the other, each hung as
## slack as whoever stole the current liked, and a rag or two caught in them.
static func _wires(k: BuildingKit, span: float, rng: RandomNumberGenerator) -> void:
	for i: int in rng.randi_range(2, 5):
		var a := Vector3(-span * 0.5, rng.randf_range(3.3, 4.5), rng.randf_range(-0.7, 0.7))
		var b := Vector3(span * 0.5, rng.randf_range(3.3, 4.5), rng.randf_range(-0.7, 0.7))
		var sag := rng.randf_range(0.2, 0.9)
		var last := a
		for j: int in range(1, 9):
			var u := j / 8.0
			var p := a.lerp(b, u) - Vector3(0, sag * 4.0 * u * (1.0 - u), 0)
			k.rod(last, p, 0.012, "metal_dark", Color(0.06, 0.06, 0.06), 4, false)
			if rng.randf() < 0.05:
				k.plate(Vector3(0.3, 0.5, 0.01), p - Vector3(0, 0.25, 0), "canvas", Res.vary(LINEN[rng.randi() % LINEN.size()].darkened(0.2), 0.06, rng), Vector3(0.1, rng.randf(), 0.1), true)
			last = p


## Tyres thrown on a heap: laid two and three deep in the middle, the rest
## leaning against it at every angle or rolled off to the side. (Wide enough
## to be seen round the foot of the fire they feed.)
static func _tyre_heap(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	for i: int in 17:
		var out := sqrt(float(i) / 17.0) * 1.9 * rng.randf_range(0.85, 1.15)
		var a := i * 2.4 + rng.randf_range(-0.4, 0.4)
		var truck := rng.randf() < 0.3
		var size := Vector2(0.25, 0.54) if truck else Vector2(0.16, 0.37)
		# (half as thick as it lies: a tyre's tread is wider than its wall is deep)
		var thick := (size.y - size.x) * 0.5 * 1.3
		var leans := out > 0.7 and out < 1.5
		var up := thick + maxf(0.0, 0.75 - out * 0.55) * rng.randf_range(0.5, 1.0)
		var tip := rng.randf_range(0.5, 1.1) if leans else rng.randf_range(-0.16, 0.16)
		if leans:
			up = thick + sin(tip) * size.y * 0.75
		var lie := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, tip) * Basis.from_scale(Vector3(1.0, 1.3, 1.0))
		k.part(BuildingKit.ring(size.x, size.y, 14), "rubber", Transform3D(lie, Vector3(cos(a) * out, up, sin(a) * out)), Color(0.02, 0.02, 0.021).lightened(rng.randf_range(0.0, 0.02)))


## A house too far off to be more than its shape, its paint and its windows.
static func _far(k: BuildingKit, size: Vector3, rng: RandomNumberGenerator) -> void:
	var col: Color = Res.vary(PAINTS[rng.randi() % PAINTS.size()], 0.07, rng)
	k.box(size, Vector3(0, size.y * 0.5 - 0.5, 0), "plaster", col)
	var top := size.y - 0.5
	# (the roofs are what's seen of them from the air: some of them tin, as in the city itself)
	if size.y < 5.0 and rng.randf() < 0.4:
		var strips := maxi(2, int(size.x / 2.4))
		for i: int in strips:
			k.plate(Vector3(size.x / strips, 0.05, size.z), Vector3((i + 0.5) * size.x / strips - size.x * 0.5, top + 0.02, 0), "corrugated", Res.vary(TIN[rng.randi() % TIN.size()], 0.08, rng))
	else:
		k.plate(Vector3(size.x - 0.5, 0.05, size.z - 0.5), Vector3(0, top + 0.01, 0), "roof_concrete", Res.vary(Color(0.6, 0.55, 0.47), 0.12, rng))
	if rng.randf() < 0.5:
		var hut := Vector3(size.x * 0.3, 2.2, size.z * 0.35)
		k.box(hut, Vector3(size.x * rng.randf_range(-0.3, 0.3), top + 1.1, size.z * rng.randf_range(-0.25, 0.25)), "plaster", Res.vary(col, 0.06, rng))
	for si: int in 4:
		var length := size.x if si < 2 else size.z
		var fk := _face(k, size, si)
		var bays := maxi(1, int(length / 3.0))
		for s: int in maxi(1, int(top / STOREY)):
			for i: int in bays:
				if rng.randf() < 0.65:
					fk.plate(Vector3(1.1, 1.25, 0.03), Vector3((i + 0.5) * length / bays - length * 0.5, s * STOREY + 1.5, 0.01), "plain_dark", DARK if rng.randf() < 0.6 else WOODWORK[rng.randi() % WOODWORK.size()].darkened(0.3))


static var _fronds := {}


## A coconut palm leaning over a wall.
static func _palm(k: BuildingKit, tall: float, rng: RandomNumberGenerator) -> void:
	var lean := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22)) * tall
	var at := func(u: float) -> Vector3: return Vector3(0, tall * u, 0) + lean * u * u
	const N := 9
	for i: int in N:
		var a: Vector3 = at.call(float(i) / N)
		var b: Vector3 = at.call(float(i + 1) / N)
		var r0 := lerpf(0.2, 0.12, float(i) / N) + (0.09 if i == 0 else 0.0)
		k.part(Res.cyl(r0 * 0.86, r0, a.distance_to(b) + 0.05, 9), "bark", Transform3D(BuildingKit.aim(b - a), (a + b) * 0.5), Color(0.5, 0.45, 0.38))
	var top: Vector3 = at.call(1.0)
	var fronds := rng.randi_range(17, 23)
	for i: int in fronds:
		var u := (i + 0.5) / fronds
		var shape := mini(3, int(u * 4.0))
		var col := Color(0.24, 0.33, 0.12).lerp(Color(0.36, 0.38, 0.16), rng.randf())
		if u > 0.86:
			col = Color(0.46, 0.36, 0.2)  # (the dead ones hang down the trunk)
		k.part(_frond(shape), "plain", Transform3D(Basis(Vector3.UP, i * 2.399963 + rng.randf_range(-0.2, 0.2)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.12)), top), col)
	for i: int in rng.randi_range(3, 8):
		var a := rng.randf() * TAU
		k.part(Res.sphere(0.5, 8), "paint", Mats.place(top + Vector3(cos(a) * 0.24, -0.22, sin(a) * 0.24), Vector3.ZERO, Vector3(0.24, 0.28, 0.24)), Color(0.36, 0.34, 0.14), false)


## A frond running out along +x: a rib that arches over and droops (more, the
## higher its `shape`), narrow leaflets hanging off both sides of it.
static func _frond(shape: int) -> ArrayMesh:
	if _fronds.has(shape):
		return _fronds[shape]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var rise: float = [1.5, 0.85, 0.2, -0.7][shape]
	var rib := func(u: float) -> Vector3: return Vector3(3.1 * u * (1.0 - 0.18 * u), rise * u - (1.5 + 0.35 * shape) * u * u, 0)
	const LEAVES := 26
	for i: int in LEAVES:
		var u := 0.08 + 0.92 * i / LEAVES
		var p: Vector3 = rib.call(u)
		var q: Vector3 = rib.call(minf(1.0, u + 0.05))
		var long := 0.75 * sin(PI * clampf(u * 0.86 + 0.12, 0.0, 1.0)) + 0.12
		var along := (q - p).normalized()
		for s: float in [-1.0, 1.0]:
			var tip := p + along * long * 0.55 + Vector3(0, -long * (0.32 + 0.1 * ((i * 7) % 3)), s * long * 0.8)
			var up := (along * 0.075)
			for face: float in [-1.0, 1.0]:
				BuildingKit._tri(v, n, p - up, p + up, tip, (up.cross(tip - p) * face).normalized())
	for i: int in 8:
		var a: Vector3 = rib.call(i / 8.0)
		var b: Vector3 = rib.call((i + 1) / 8.0)
		var w := Vector3(0, 0, lerpf(0.035, 0.008, i / 8.0))
		for face: float in [-1.0, 1.0]:
			var nn := Vector3(0, face, 0)
			BuildingKit._tri(v, n, a - w, a + w, b + w, nn)
			BuildingKit._tri(v, n, a - w, b + w, b - w, nn)
	_fronds[shape] = BuildingKit._commit(v, n)
	return _fronds[shape]


## A two-wheeled handcart, tipped on its shafts.
static func _barrow(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	var bk := k.at_point(Vector3(0, 0.52, 0), Vector3(0.16, 0, 0))
	var wood: Color = Res.vary(Color(0.44, 0.35, 0.25), 0.06, rng)
	bk.box(Vector3(1.15, 0.06, 1.9), Vector3.ZERO, "wood", wood)
	for sx: float in [-1.0, 1.0]:
		bk.box(Vector3(0.05, 0.3, 1.9), Vector3(sx * 0.56, 0.16, 0), "wood", wood.darkened(0.1))
		bk.bar(Vector3(sx * 0.45, -0.04, 0.6), Vector3(sx * 0.4, -0.04, 2.0), 0.06, 0.05, "wood", wood)
		k.cyl(0.36, 0.36, 0.13, Vector3(sx * 0.7, 0.36, 0), "rubber", Color(0.07, 0.07, 0.07), Vector3(0, 0, PI * 0.5), 14)
		k.cyl(0.18, 0.18, 0.14, Vector3(sx * 0.7, 0.36, 0), "metal_dark", Color(0.4, 0.3, 0.22), Vector3(0, 0, PI * 0.5), 10, false)
	for i: int in rng.randi_range(0, 5):
		bk.sack(Vector3(0.62, 0.24, 0.4), Vector3(rng.randf_range(-0.25, 0.25), 0.14 + i * 0.08, rng.randf_range(-0.65, 0.65)), Color(0.6, 0.52, 0.38), Vector3(0, rng.randf_range(-0.5, 0.5), 0))


## A drift of rubbish against a wall: tin, rags, paper, broken block.
static func _heap(k: BuildingKit, r: float, rng: RandomNumberGenerator) -> void:
	k.part(Res.dome(0.5, 12), "earth", Mats.place(Vector3(0, -0.05, 0), Vector3(0, rng.randf() * TAU, 0), Vector3(r * 2.0, r * 0.45, r * 1.3)), Color(0.42, 0.36, 0.28))
	for i: int in int(r * 16.0):
		var a := rng.randf() * TAU
		var u := sqrt(rng.randf())
		var p := Vector3(cos(a) * u * r, 0.22 * r * sqrt(1.0 - u * u) + 0.03, sin(a) * u * r * 0.66)
		var turn := Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		var pick := rng.randf()
		if pick < 0.35:
			k.plate(Vector3(rng.randf_range(0.15, 0.5), 0.012, rng.randf_range(0.12, 0.4)), p, "canvas", Res.vary(LINEN[rng.randi() % LINEN.size()].darkened(0.2), 0.08, rng), turn)
		elif pick < 0.6:
			k.plate(Vector3(rng.randf_range(0.2, 0.7), 0.015, rng.randf_range(0.15, 0.5)), p, "corrugated", TIN[rng.randi() % TIN.size()], turn, true)
		elif pick < 0.85:
			k.box(Vector3(0.3, 0.16, 0.18) * rng.randf_range(0.5, 1.1), p, "concrete", CEMENT, turn)
		else:
			k.cyl(0.05, 0.05, 0.14, p, "steel", Color(0.5, 0.45, 0.36), turn + Vector3(PI * 0.5, 0, 0), 8, false)
