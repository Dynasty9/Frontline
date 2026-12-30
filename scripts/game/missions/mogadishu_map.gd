class_name MogadishuMap
extends RefCounted
## The middle of Mogadishu as it was on 3 October 1993 (MogadishuMission), laid
## by hand on half a kilometre: Hawlwadig Road running north and south past the
## hotel, the house the raid came for across the road from it, the market
## behind that, and the streets a helicopter fell among to the north-east.
##
## +x is east and -z is north. The real distances are about halved. The streets
## are STREETS_NS and STREETS_EW, each with its own drift; everything else is
## built along them, tightly, with alleys where two houses don't quite meet. The
## houses near the way the raid went can be gone into and fought through
## (MapGen._house); those further off are one solid block each (BuildingCoastTown).
## Everything the mission needs to know the place of is a constant here.

const FLAT := 4.6  # the level of the ground (m): above the water table, where it would turn to silt
const HAWLWADIG := -130.0
const MAREHAN := 72.0
const NATIONAL := -128.0
## The streets that run north and south: [x, half its width], and those that
## run east and west: [z, half its width].
const STREETS_NS := [[-178.0, 4.0], [HAWLWADIG, 7.0], [-78.0, 4.2], [-30.0, 4.6], [22.0, 4.0], [MAREHAN, 5.4], [124.0, 4.4], [176.0, 4.0]]
const STREETS_EW := [[-176.0, 3.8], [NATIONAL, 8.0], [-80.0, 4.4], [-40.0, 5.0], [0.0, 5.0], [38.0, 4.2], [76.0, 4.4], [114.0, 4.0], [150.0, 4.2], [196.0, 3.8]]

const TARGET := Vector3(-109, 0, 19)  # the house the men are meeting in
const HOTEL := Vector3(-152.5, 0, 17)
const MOSQUE := Vector3(-52, 0, 57)
const MINARET := Vector3(-41, 0, 48)
const CRASH := Vector3(50, 0, -40)  # where the Black Hawk comes down
const MARKET := Vector3(-154, 0, 57)
const GATE_X := 194.0  # its outer wall, across National Street
const GATE_HALF := 5.5  # half the way in
const STADIUM := Vector3(222, 0, -128)  # the way out: the Pakistani battalion's gate
const MILITIA := Vector3(-222, 0, 222)  # where the militia's arms are handed out

## The four corners of the target's block, where the ropes go down.
const CORNERS := [Vector3(-126, 0, -2), Vector3(-80, 0, 0), Vector3(-80, 0, 38), Vector3(-127, 0, 40)]
## The way from the target to the crash, on foot, and from there out.
const TO_CRASH := [Vector3(-109, 0, 1), Vector3(-78, 0, 0), Vector3(-30, 0, 0), Vector3(-30, 0, -40), Vector3(22, 0, -40), CRASH]
const WAY_OUT := [CRASH, Vector3(MAREHAN, 0, -40), Vector3(MAREHAN, 0, -80), Vector3(124, 0, -80), Vector3(124, 0, NATIONAL), Vector3(176, 0, NATIONAL), Vector3(208, 0, NATIONAL)]
## What the militia drag across the streets once the shooting starts: [where, heading].
const ROADBLOCKS := [[Vector3(-52, 0, 0.6), PI * 0.5], [Vector3(-30.4, 0, -21), 0.0], [Vector3(-2, 0, -40.5), PI * 0.5]]
## Old tyres heaped at the side of a junction, for setting alight: when the
## raid begins, across the way to the wreck, and up the street from it at night.
## (Off the middle of the road: a truck driven through one catches fire.)
const TYRES := {
	"raid": [Vector3(-124.6, 0, 71), Vector3(-26.6, 0, 34), Vector3(-75, 0, -36.4)],
	"junk": [Vector3(-48, 0, 3.6), Vector3(-26.8, 0, -25), Vector3(1, 0, -36.6)],
	"night": [Vector3(29, 0, -43.4), Vector3(18.6, 0, -35.6)],
}

## Buildings that stand where they do for the battle's sake: [where, size,
## heading, paint, what it is].
const LANDMARKS := [
	[HOTEL, Vector3(17.0, 0, 14.0), -PI * 0.5, 0, BuildingCoastTown.HOTEL, 5],
	[MOSQUE, Vector3(15.0, 6.6, 13.0), 0.0, 8, BuildingCoastTown.MOSQUE, 0],
	[MINARET, Vector3(3.2, 21.0, 3.2), 0.0, 8, BuildingCoastTown.MINARET, 0],
]
## The houses round the target and the crash: [where, wide, deep, heading, storeys].
const HOUSES := [
	[TARGET, 12.0, 9.0, 0.0, 2],
	[Vector3(-94, 0, 11), 8.5, 7.0, 0.03, 1], [Vector3(-117, 0, 31), 8.0, 6.5, PI * 0.5, 1],
	[Vector3(-90, 0, 28), 9.0, 7.0, -PI * 0.5, 2],
	# where the men who reached the wreck held out the night
	[Vector3(38, 0, -51), 10.0, 7.5, PI, 1], [Vector3(51, 0, -52), 9.0, 7.5, PI + 0.03, 1], [Vector3(61.4, 0, -53), 7.5, 6.5, PI, 1],
	[Vector3(44, 0, -28.5), 9.0, 7.0, 0.0, 1], [Vector3(57, 0, -28), 10.0, 7.5, -0.03, 2],
]
const WALL := 2.6  # how high a yard's wall is

## Cars on the streets that day: [where, heading, which].
const CARS := [[Vector3(-136, 0, -22), 0.1, 1], [Vector3(-125, 0, 64), 3.0, 3], [Vector3(-60, 0, 3.4), 1.5, 0], [Vector3(-33, 0, 18), 0.05, 4],
	[Vector3(-8, 0, -43.4), 1.66, 2], [Vector3(26, 0, -62), 0.2, 1], [Vector3(75, 0, -14), 3.2, 3], [Vector3(98, 0, -77.5), 1.5, 0], [Vector3(121, 0, -104), 0.0, 4],
	[Vector3(150, 0, -133), 1.6, 2], [Vector3(-82, 0, 60), 3.1, 1], [Vector3(20, 0, 24), 0.1, 3]]
## Knots of street stalls outside the market.
const PITCHES := 46
## Lorries and cars that burnt long before today, never cleared: [what, where, heading].
const HULKS := [["zamak", Vector3(94, 0, -133), 1.75], ["btr", Vector3(-20, 0, -123.5), 1.3], ["zamak", Vector3(-134, 0, 88), 0.3], ["technical", Vector3(27, 0, 60), 2.4]]


# --- the streets ------------------------------------------------------------------------

## Where a north-south street's middle is at `z`: no street here was ever
## laid with a line.
static func ns_x(i: int, z: float) -> float:
	var straight: float = STREETS_NS[i][0]
	var sway := 0.8 if i == 1 or i == 5 else 1.9
	return straight + sway * sin(z * 0.021 + i * 1.7) * smoothstep(8.0, 40.0, absf(z + 40.0))


static func ew_z(i: int, x: float) -> float:
	var straight: float = STREETS_EW[i][0]
	var sway := 0.0 if i == 3 or i == 4 else 1.7
	return straight + sway * sin(x * 0.019 + i * 2.3)


## How far a place is from the edge of the nearest street (less than nothing: on it).
static func off_street(p: Vector3) -> float:
	var out := 1e9
	for i: int in STREETS_NS.size():
		out = minf(out, absf(p.x - ns_x(i, p.z)) - float(STREETS_NS[i][1]))
	for i: int in STREETS_EW.size():
		out = minf(out, absf(p.z - ew_z(i, p.x)) - float(STREETS_EW[i][1]))
	return out


## A building's nearest corner to a street.
static func _clears(c: Vector3, half: Vector2, yaw: float) -> float:
	var b := Basis(Vector3.UP, yaw)
	var out := 1e9
	for o: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
		out = minf(out, off_street(c + b * Vector3(o.x * half.x, 0, o.y * half.y)))
	return out


## Every street as a line of points across the map.
static func streets() -> Array:
	var out := []
	var h := MapDims.HALF - 2.0
	for i: int in STREETS_NS.size():
		var pl := PackedVector3Array()
		var z := -h
		while z < h + 1.0:
			pl.append(Vector3(ns_x(i, z), 0, z))
			z += 12.0
		out.append(pl)
	for i: int in STREETS_EW.size():
		var pl := PackedVector3Array()
		var x := -h
		while x < h + 1.0:
			pl.append(Vector3(x, 0, ew_z(i, x)))
			x += 12.0
		out.append(pl)
	return out


## How far a place is from the ground the battle is fought over on foot.
static func off_route(p: Vector3) -> float:
	var out := Defs.flat(p - TARGET).length() - 14.0
	for way: Array in [TO_CRASH, WAY_OUT]:
		for i: int in way.size() - 1:
			out = minf(out, Defs.flat(Geometry3D.get_closest_point_to_segment(p, way[i], way[i + 1]) - p).length())
	return out


# --- laying it (the host) ---------------------------------------------------------------

static func ground(mg: MapGen) -> void:
	var w := mg.world
	var r := w.rules
	_shape(w)
	r.depots = [mg._spawn("depot", STADIUM + Vector3(18, 0, 26), -PI * 0.5, 0), mg._spawn("depot", MILITIA + Vector3(-12, 0, 14), PI * 0.5, 1)]
	var f0 := mg._spawn("fob", STADIUM + Vector3(12, 0, -14), -PI * 0.5, 0, {"sname": "The Stadium", "supply": 0.0})
	var f1 := mg._spawn("fob", MILITIA + Vector3(12, 0, 6), PI * 0.5, 1, {"sname": "Arms Market", "supply": 0.0})
	for f: Structure in [f0, f1]:
		r.register_start_fob(f)
	for st: Structure in [r.depots[0], r.depots[1], f0, f1]:
		st.seen_mask = 1 << st.team
	w.roads[2] = streets()
	w._rebuild_roads()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1993
	var decor := []
	_landmarks(mg)
	_gate(mg)
	_market(mg, decor, rng)
	_traffic(mg)
	_fronts(mg, rng)
	_backs(mg, rng)
	_walls(mg, rng)
	_dress(mg, decor, rng)
	_power(mg, decor)
	_horizon(decor, rng)
	# (nobody trades where the helicopter comes down: the street there is fought over)
	decor.assign(decor.filter(func(it: Array) -> bool: return it[0] != "stall" or Defs.flat((it[1] as Vector3) - CRASH).length() > 22.0))
	w.set_decor(decor, Rect2())
	r.rebuild_network(0)
	r.rebuild_network(1)


## Sand blown in off the dunes, rising a little to the north, where the city does.
static func _shape(w: World) -> void:
	var lie := FastNoiseLite.new()
	lie.seed = 93
	lie.frequency = 0.007
	var form: Landform = w.terrain.landform
	var samples := PackedFloat32Array()
	samples.resize(form.n * form.n)
	for zi: int in form.n:
		var z := zi * Landform.STEP - form.half
		for xi: int in form.n:
			var x := xi * Landform.STEP - form.half
			samples[zi * form.n + xi] = FLAT - z * 0.006 + 1.1 * lie.get_noise_2d(x, z)
	w.terrain.install_landform(samples, false)


## The battalion's gate across National Street: the stadium's outer wall, earth
## bastions and a tower either side of the way in, and the aid tents behind it
## where the night ends.
static func _gate(mg: MapGen) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in 7:
			mg._spawn("tall_wall", Vector3(GATE_X, 0, NATIONAL + side * (GATE_HALF + 2.6 + i * 5.2)), PI * 0.5, -1, {"size": Vector3(5.2, WALL + 0.6, 0.45)})
		for i: int in 2:
			mg._try("hesco", TrenchNet.snap_pos(Vector3(GATE_X - 3.5 - i * 4.5, 0, NATIONAL + side * (GATE_HALF + 1.6))), 0.0, 0)
		mg._try("watchtower", Vector3(GATE_X + 5.0, 0, NATIONAL + side * (GATE_HALF + 4.0)), -PI * 0.5, 0)
		mg._try("medic_tent", Vector3(GATE_X + 17.0, 0, NATIONAL + side * 24.0), PI * 0.5, 0)


static func _landmarks(mg: MapGen) -> void:
	for l: Array in LANDMARKS:
		var size: Vector3 = l[1]
		if int(l[5]) > 0:
			size.y = BuildingCoastTown.height(int(l[5]))
		mg._spawn("block_house", l[0], float(l[2]), -1, {"size": size, "variant": int(l[3]) + BuildingCoastTown.STYLE * int(l[4])})
	for h: Array in HOUSES:
		_home(mg, h[0], float(h[1]), float(h[2]), float(h[3]), int(h[4]), 0.0)
	mg.world.key_points.append({"pos": TARGET, "kind": "town"})


## A house that can be gone into.
static func _home(mg: MapGen, c: Vector3, w: float, d: float, yaw: float, floors: int, ruin: float) -> bool:
	return mg._house(c, w, d, yaw, 1.0, false, ruin, [], false, {"flat": true, "rendered": true, "storeys": floors})


## A solid one.
static func _block(mg: MapGen, c: Vector3, size: Vector2, yaw: float, floors: int, rng: RandomNumberGenerator) -> bool:
	var kind := BuildingCoastTown.HOUSE
	var tall := BuildingCoastTown.height(floors)
	if floors < 1:
		kind = BuildingCoastTown.SHACK
		tall = rng.randf_range(2.5, 2.9)
	return mg._try("block_house", c, yaw, -1, {"size": Vector3(size.x, tall, size.y), "variant": rng.randi() % BuildingCoastTown.PAINTS.size() + BuildingCoastTown.STYLE * kind}) != null


## The houses along both sides of every street, shoulder to shoulder, with now
## and then an alley between two of them. The streets the raid used first, so
## they get the best of the ground.
static func _fronts(mg: MapGen, rng: RandomNumberGenerator) -> void:
	var rows := []
	for i: int in STREETS_NS.size():
		for side: float in [-1.0, 1.0]:
			rows.append([true, i, side])
	for i: int in STREETS_EW.size():
		for side: float in [-1.0, 1.0]:
			rows.append([false, i, side])
	const FIRST := [[false, 4], [false, 3], [true, 3], [true, 5], [false, 1], [true, 1], [false, 2]]
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		var ra := FIRST.find([a[0], a[1]])
		var rb := FIRST.find([b[0], b[1]])
		ra = 99 if ra < 0 else ra
		rb = 99 if rb < 0 else rb
		return ra < rb if ra != rb else rows_key(a) < rows_key(b))
	var h := MapDims.HALF - 9.0
	for row: Array in rows:
		var ns: bool = row[0]
		var i: int = row[1]
		var side: float = row[2]
		var at := -h
		while at < h:
			var wide := rng.randf_range(7.5, 12.0)
			var deep := rng.randf_range(6.5, 8.6)
			var hw: float = STREETS_NS[i][1] if ns else STREETS_EW[i][1]
			var back := hw + 1.3 + deep * 0.5 + (rng.randf_range(0.3, 2.4) if rng.randf() < 0.35 else rng.randf() * 0.3)
			var mid := at + wide * 0.5
			var c: Vector3
			var yaw: float
			if ns:
				c = Vector3(ns_x(i, mid) + side * back, 0, mid)
				yaw = PI * 0.5 if side > 0.0 else -PI * 0.5
			else:
				c = Vector3(mid, 0, ew_z(i, mid) + side * back)
				yaw = 0.0 if side > 0.0 else PI
			yaw += rng.randf_range(-0.025, 0.025)
			if _build(mg, c, Vector2(wide, deep), yaw, rng):
				at += wide + (rng.randf_range(2.6, 5.0) if rng.randf() < 0.24 else rng.randf_range(1.3, 1.7))
			else:
				at += 1.7


static func rows_key(row: Array) -> int:
	return (0 if bool(row[0]) else 100) + int(row[1]) * 2 + (1 if float(row[2]) > 0.0 else 0)


## A building of one sort or another, if there's room: one that can be entered
## near the fighting, a solid one elsewhere.
static func _build(mg: MapGen, c: Vector3, size: Vector2, yaw: float, rng: RandomNumberGenerator) -> bool:
	if _clears(c, size * 0.5, yaw) < 0.7 or _reserved(c, size.length() * 0.5):
		return false
	var roll := rng.randf()
	var floors := 1 if roll < 0.5 else (2 if roll < 0.9 else 3)
	var off := off_route(c)
	if off < 15.0 and rng.randf() < 0.72:
		return _home(mg, c, size.x, size.y, yaw, mini(floors, 2), 0.1)
	if rng.randf() < 0.07 and off > 12.0:
		return false  # (a gap where one stood)
	return _block(mg, c, size, yaw, floors, rng)


## Ground kept open: the stadium's gate, the militia's yard, the market.
static func _reserved(c: Vector3, r: float) -> bool:
	return (c.x > 176.0 - r and absf(c.z - STADIUM.z) < 46.0 + r) or Defs.flat(c - MILITIA).length() < 26.0 + r \
		or (absf(c.x - MARKET.x) < 19.0 + r * 0.6 and absf(c.z - MARKET.z) < 13.0 + r * 0.6)


## What fills the middle of the blocks: more houses, shacks, sheds.
static func _backs(mg: MapGen, rng: RandomNumberGenerator) -> void:
	for i: int in 1500:
		var p := Vector3(rng.randf_range(-246.0, 246.0), 0, rng.randf_range(-246.0, 246.0))
		if off_street(p) < 6.0:
			continue
		var yaw: float = (rng.randi() % 4) * PI * 0.5 + rng.randf_range(-0.05, 0.05)
		if rng.randf() < 0.4:
			var small := Vector2(rng.randf_range(2.6, 4.6), rng.randf_range(2.4, 3.8))
			if _clears(p, small * 0.5, yaw) > 1.0 and not _reserved(p, 3.0):
				_block(mg, p, small, yaw, 0, rng)
		else:
			var size := Vector2(rng.randf_range(6.0, 9.5), rng.randf_range(5.5, 7.5))
			if _clears(p, size * 0.5, yaw) > 1.5 and not _reserved(p, 5.0):
				_block(mg, p, size, yaw, 1 if rng.randf() < 0.75 else 2, rng)


## Yard walls: where the front of a street has a gap in it, and across the
## middles of the blocks.
static func _walls(mg: MapGen, rng: RandomNumberGenerator) -> void:
	var h := MapDims.HALF - 8.0
	for k: int in (STREETS_NS.size() + STREETS_EW.size()) * 2:
		var ns := k < STREETS_NS.size() * 2
		var i := k / 2 if ns else k / 2 - STREETS_NS.size()
		var side := 1.0 if k % 2 == 1 else -1.0
		var back := (float(STREETS_NS[i][1]) if ns else float(STREETS_EW[i][1])) + 1.7
		var at := -h
		while at < h:
			var length: float = [5.2, 3.6, 2.2][rng.randi() % 3]
			var mid := at + length * 0.5
			var p := Vector3(ns_x(i, mid) + side * back, 0, mid) if ns else Vector3(mid, 0, ew_z(i, mid) + side * back)
			var turn := PI * 0.5 if ns else 0.0
			at += 1.0
			if _clears(p, Vector2(length * 0.5, 0.3), turn) < 0.9 or _reserved(p, 2.0) or not mg._is_free(p, Vector2(length * 0.5, 0.25), turn, 0.05):
				continue
			at += length - 0.7
			if rng.randf() < 0.2:
				at += 2.6  # (an alley, or a yard's gate that has gone for scrap)
				continue
			if rng.randf() < 0.82:
				mg._spawn("tall_wall", p, turn, -1, {"size": Vector3(length, WALL, 0.45)})
			else:
				mg._spawn("low_wall", p, turn, -1, {"size": Vector3(length, 1.0, 0.5), "variant": 0})
	for i: int in 900:
		var p := Vector3(rng.randf_range(-244.0, 244.0), 0, rng.randf_range(-244.0, 244.0))
		var off := off_street(p)
		if off < 1.4 or off > 9.0 or _reserved(p, 2.0):
			continue
		var turn := PI * 0.5 if rng.randf() < 0.5 else 0.0
		var length := rng.randf_range(3.0, 6.0)
		if _clears(p, Vector2(length * 0.5, 0.3), turn) < 1.0:
			continue
		if rng.randf() < 0.6:
			mg._try("tall_wall", p, turn, -1, {"size": Vector3(length, WALL, 0.45)})
		else:
			mg._try("low_wall", p, turn, -1, {"size": Vector3(length, 1.0, 0.5), "variant": 0 if rng.randf() < 0.6 else 2})


static func _market(mg: MapGen, decor: Array, rng: RandomNumberGenerator) -> void:
	for row: int in 7:
		for i: int in 10:
			if rng.randf() < 0.14:
				continue
			var p := MARKET + Vector3(-16.0 + i * 3.6 + rng.randf_range(-0.5, 0.5), 0, -12.0 + row * 4.0 + (0.5 if row % 2 == 0 else -0.5) + rng.randf_range(-0.25, 0.25))
			if rng.randf() < 0.3:
				_block(mg, p, Vector2(3.0, 2.4), PI if row % 2 == 0 else 0.0, 0, rng)
			elif mg._is_free(p, Vector2(1.4, 1.0), 0.0, 0.2):
				_put(mg, decor, "stall", p, (PI if row % 2 == 0 else 0.0) + rng.randf_range(-0.1, 0.1), rng.randi() % 4)
	for i: int in 14:
		var p := MARKET + Vector3(rng.randf_range(-16, 16), 0, rng.randf_range(-11, 11))
		mg._try("crates", p, rng.randf() * TAU, -1, {"variant": i % 2})


static func _traffic(mg: MapGen) -> void:
	for c: Array in CARS:
		mg._try("car", c[0], float(c[1]), -1, {"variant": int(c[2])})
	for h: Array in HULKS:
		var v: Dictionary = Defs.VEHICLES[h[0]]
		mg._try("wreck", h[1], float(h[2]), -1, {"vk": h[0], "size": v.get("size", Vector3(3.2, 2.2, 6.6)), "variant": 1, "wreck_finish": {"team": 1, "seed": int((h[1] as Vector3).x), "since": 0.0}})


static func _put(mg: MapGen, decor: Array, kind: String, p: Vector3, yaw: float, ex: Variant = null) -> void:
	p.y = mg.world.terrain.landform.height(p)
	decor.append([kind, p, yaw, ex])


## What lies about in the streets of a city that has had no government for two
## years: rubbish, carts, tyres, stones; palms and thorn behind the walls.
static func _dress(mg: MapGen, decor: Array, rng: RandomNumberGenerator) -> void:
	const LITTER := ["coast_heap", "coast_heap", "front_rubbish", "front_rubbish", "front_planks", "front_sheet", "front_sacks", "front_boxes", "oil_tyres", "oil_drums", "coast_barrow"]
	for i: int in 9000:
		var p := Vector3(rng.randf_range(-248.0, 248.0), 0, rng.randf_range(-248.0, 248.0))
		var off := off_street(p)
		# (thickest along the foot of the walls, thin in the way of the traffic)
		if off < -1.8 or off > 7.0 or rng.randf() > (0.95 if off > -0.8 and off < 1.6 else 0.3):
			continue
		if not mg._is_free(p, Vector2(0.4, 0.4), 0.0, 0.05, true, 1.0):
			continue
		var kind: String = LITTER[rng.randi() % LITTER.size()]
		var ex: Variant = null
		if kind == "coast_heap":
			ex = rng.randf_range(0.6, 1.7)
		elif kind.begins_with("oil_"):
			ex = 0.0
		_put(mg, decor, kind, p, rng.randf() * TAU, ex)
	_pitches(mg, decor, rng)
	for heaps: Array in TYRES.values():
		for p: Vector3 in heaps:
			_put(mg, decor, "oil_tyres", p, p.x, 0.0)
	# (thorn and dry weed along the foot of every wall nobody sweeps)
	for i: int in 7000:
		var p := Vector3(rng.randf_range(-248.0, 248.0), 0, rng.randf_range(-248.0, 248.0))
		var off := off_street(p)
		if off > 0.1 and off < 1.7 and mg._is_free(p, Vector2(0.2, 0.2), 0.0, 0.0, true, 1.0):
			_put(mg, decor, "desert_scrub" if rng.randf() < 0.45 else "desert_stones", p, rng.randf() * TAU, rng.randf_range(0.16, 0.42))
	for i: int in 2400:
		var p := Vector3(rng.randf_range(-248.0, 248.0), 0, rng.randf_range(-248.0, 248.0))
		if off_street(p) < 0.8 or not mg._is_free(p, Vector2(0.5, 0.5), 0.0, 0.4, true, 1.0):
			continue
		if rng.randf() < 0.34:
			_put(mg, decor, "coast_palm", p, rng.randf() * TAU, rng.randf_range(5.0, 9.5))
			mg._place([Vector2(p.x, p.z), Vector2(0.4, 0.4), 0.0])
		elif rng.randf() < 0.4:
			_put(mg, decor, "clothesline", p, rng.randf() * TAU)
		else:
			_put(mg, decor, "desert_scrub", p, rng.randf() * TAU, rng.randf_range(0.5, 1.1))
	for i: int in 1500:
		var p := Vector3(rng.randf_range(-250.0, 250.0), 0, rng.randf_range(-250.0, 250.0))
		if mg._is_free(p, Vector2(0.3, 0.3), 0.0, 0.2, true, 1.0):
			_put(mg, decor, "desert_stones", p, rng.randf() * TAU, rng.randf_range(0.12, 0.34))


## The street trade that spills out of the market: a stall or three against a
## wall with their boxes round them, left where they stood when the firing began.
static func _pitches(mg: MapGen, decor: Array, rng: RandomNumberGenerator) -> void:
	var laid := 0
	for i: int in 1400:
		if laid >= PITCHES:
			return
		var ns := rng.randf() < 0.5
		var k := rng.randi() % (STREETS_NS.size() if ns else STREETS_EW.size())
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var back := (float(STREETS_NS[k][1]) if ns else float(STREETS_EW[k][1])) + 0.1
		var at := rng.randf_range(-200.0, 180.0)
		var yaw := (PI * 0.5 if side > 0.0 else -PI * 0.5) if ns else (0.0 if side > 0.0 else PI)
		var stood := 0
		for n: int in 1 + rng.randi() % 3:
			var along := at + n * 3.3
			var p := Vector3(ns_x(k, along) + side * back, 0, along) if ns else Vector3(along, 0, ew_z(k, along) + side * back)
			if _reserved(p, 2.0) or not mg._is_free(p, Vector2(1.5, 1.5), 0.0, 0.1):
				continue
			_put(mg, decor, "stall", p, yaw + rng.randf_range(-0.14, 0.14), rng.randi() % 4)
			stood += 1
			for b: int in 2 + rng.randi() % 3:
				var q := p + Vector3(rng.randf_range(-2.0, 2.0), 0, rng.randf_range(-2.0, 2.0))
				if mg._is_free(q, Vector2(0.3, 0.3), 0.0, 0.0):
					_put(mg, decor, ["front_boxes", "front_sacks", "front_sheet", "coast_barrow"][rng.randi() % 4], q, rng.randf() * TAU)
		laid += mini(stood, 1)


## The streets as wheels have left them: two worn lines down each and the
## turnings cut across the corners. (Every player's own game draws this.)
static func scar(w: World) -> void:
	if w.atmo == null or w.atmo.grass == null:
		return
	var grass := w.atmo.grass
	grass.wheel_tracks.clear()
	for street: PackedVector3Array in streets():
		for lane: float in [-1.5, 1.3]:
			var pl := PackedVector3Array()
			for i: int in street.size():
				var on := (street[mini(i + 1, street.size() - 1)] - street[maxi(i - 1, 0)]).normalized()
				# (nobody steers straight round two years of holes)
				pl.append(street[i] + on.cross(Vector3.UP) * (lane + 0.7 * sin(i * 0.9 + lane * 3.0 + street[0].x + street[0].z)))
			grass.wheel_tracks.append(pl)
	grass.request_rebuild(0.1)


## The power line down Hawlwadig Road, Marehan Road and National Street: the
## poles are still there, and about half the wire.
static func _power(mg: MapGen, decor: Array) -> void:
	for line: Array in [[true, 1, 1.0], [true, 5, -1.0], [false, 1, -1.0], [false, 4, 1.0]]:
		var ns: bool = line[0]
		var i: int = line[1]
		var hw: float = STREETS_NS[i][1] if ns else STREETS_EW[i][1]
		var yaw := 0.0 if ns else PI * 0.5
		var last := Vector3.INF
		var at := -236.0
		var n := 0
		while at < 240.0:
			var p := Vector3(ns_x(i, at) + float(line[2]) * (hw + 0.5), 0, at) if ns else Vector3(at, 0, ew_z(i, at) + float(line[2]) * (hw + 0.5))
			if mg._is_free(p, Vector2(0.3, 0.3), 0.0, 0.1) and _clear_of_crossing(p, ns):
				p.y = mg.world.terrain.landform.height(p)
				var lamp: Variant = 1 if n % 5 == 2 else (null as Variant)
				decor.append(["pole", p, yaw, lamp])
				mg._place([Vector2(p.x, p.z), Vector2(0.3, 0.3), 0.0])
				if last != Vector3.INF and last.distance_to(p) < 60.0 and n % 4 != 3:
					decor.append(["wire", last, yaw, [p, yaw]])
				last = p
				n += 1
			at += 27.0


## A pole stands beside its own street, not in the middle of one it crosses.
static func _clear_of_crossing(p: Vector3, ns: bool) -> bool:
	var rows: Array = STREETS_EW if ns else STREETS_NS
	for i: int in rows.size():
		var d := absf(p.z - ew_z(i, p.x)) if ns else absf(p.x - ns_x(i, p.z))
		if d < float(rows[i][1]) + 0.6:
			return false
	return true


## The city going on past the edge of the map in every direction, thinning
## out: rows of plain houses (BuildingCoastTown "coast_far"), palms above them.
static func _horizon(decor: Array, rng: RandomNumberGenerator) -> void:
	const OUT := 470.0
	var z := -OUT
	while z < OUT:
		var x := -OUT + rng.randf_range(0.0, 9.0)
		while x < OUT:
			var edge := maxf(absf(x), absf(z)) - MapDims.HALF
			var wide := rng.randf_range(8.0, 15.0)
			if edge > 7.0 and rng.randf() < 0.86 - edge * 0.0019 and posmod(int(x + 1000.0), 52) > 9:
				var tall := 3.6 if rng.randf() < 0.55 else (6.6 if rng.randf() < 0.8 else 9.6)
				decor.append(["coast_far", Vector3(x, FLAT - z * 0.006 - 0.2, z + rng.randf_range(-2.0, 2.0)), rng.randf_range(-0.06, 0.06), Vector3(wide, tall, rng.randf_range(7.0, 11.0))])
				if rng.randf() < 0.1:
					decor.append(["coast_palm", Vector3(x + wide * 0.5 + 1.5, FLAT, z - 6.0), rng.randf() * TAU, rng.randf_range(6.0, 10.0)])
			x += wide + rng.randf_range(1.0, 6.0)
		z += rng.randf_range(12.0, 17.0)
