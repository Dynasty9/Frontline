class_name MogadishuMap
extends RefCounted
## The middle of Mogadishu as it was on 3 October 1993 (MogadishuMission).
##
## The streets and the houses are where they really are (MogadishuPlan, made
## from the map of the city), at four fifths of the size and turned a little so
## that the grid runs square: Hawlwadig Road north and south past the Olympic
## Hotel, the house the raid came for a block up from it, the Bakara market to
## the west, the alley off Marehan Road where the first helicopter fell, and
## National Street along the south, where the men were met at dawn.
##
## +x is east and -z is north, near enough. The houses near the way the raid
## went can be gone into and fought through (MapGen._house); those further off
## are one solid block each (BuildingCoastTown). Yard walls close the gaps
## between them, so many an alley leads nowhere. Everything the mission needs to
## know the place of is a constant here.

const FLAT := 4.6  # the level of the ground (m): above the water table, where it would turn to silt
const TO_CRASH := MogadishuPlan.TO_CRASH
const RELIEF := MogadishuPlan.RELIEF
const WAY_OUT := MogadishuPlan.WAY_OUT

const TARGET := Vector3(-91, 0, -88.4)  # the house the men are meeting in
const YARD := Vector3(-92.6, 0, -78)  # and its yard, behind a high wall
const HOTEL := Vector3(-116.7, 0, -23.2)
const MOSQUE := Vector3(-138.6, 0, 212)
const MINARET := Vector3(-129.4, 0, 205.5)
const CRASH := Vector3(90, 0, -152.2)  # where the Black Hawk comes down, in the alley off Marehan Road
const SECOND := Vector3(-60, 0, 250)  # the other one, south of National Street
const MARKET := Vector3(-209, 0, -51.5)
const BASE := Vector3(236, 0, 226)  # where National Street leaves the map for the airfield
const RENDEZVOUS := Vector3(-104, 0, 228)  # the foot of Hawlwadig Road, where the armour waits at dawn
const MILITIA := Vector3(-216, 0, 207)  # where the militia's arms are handed out

## Where the ropes go down: the corners of the target's block, but for Chalk
## Four, put down a block too far north, on Hawlwadig Road.
const CORNERS := [Vector3(-101.5, 0, -65), Vector3(-101, 0, -122.4), Vector3(-55.5, 0, -94.6), Vector3(-55.5, 0, -65)]
## What the militia drag across the streets once the shooting starts: [where, heading].
const ROADBLOCKS := [[Vector3(-30, 0, -94), PI * 0.5], [Vector3(39.1, 0, -112), 0.0], [Vector3(56, 0, -152.8), PI * 0.5]]
## Old tyres heaped at the side of a junction, for setting alight: when the
## raid begins, across the way to the wreck, and up the street from it at night.
## (Off the middle of the road: a truck driven through one catches fire.)
const TYRES := {
	"raid": [Vector3(-113, 0, -67), Vector3(-53.4, 0, -62.8), Vector3(-19, 0, -91.4)],
	"junk": [Vector3(-26, 0, -91.6), Vector3(41.4, 0, -108), Vector3(52, 0, -150.4)],
	"night": [Vector3(107.4, 0, -150), Vector3(75, 0, -172), Vector3(78.6, 0, -150.1)],  # (the last throws its light on the wreck from behind)
}

## Buildings that stand where they do for the battle's sake: [where, size,
## heading, paint, what it is, storeys].
const LANDMARKS := [
	[HOTEL, Vector3(24.6, 0, 11.8), -PI * 0.5, 0, BuildingCoastTown.HOTEL, 5],
	[MOSQUE, Vector3(11.0, 6.6, 12.0), 0.0, 8, BuildingCoastTown.MOSQUE, 0],
	[MINARET, Vector3(3.0, 21.0, 3.0), 0.0, 8, BuildingCoastTown.MINARET, 0],
]
## The target: [where, wide, deep, heading, storeys]. Two houses in an L about a yard.
const HOUSES := [[TARGET, 10.0, 8.4, PI, 2], [Vector3(-88.4, 0, -77.6), 7.6, 5.0, PI * 0.5, 1]]
const WALL := 2.6  # how high a yard's wall is
const PLAIN_FROM := 40.0  # a house this far off the ways the battle goes is spared its finest wear
const SHANTIES := 232.0  # (z) south of National Street the houses give way to shacks

## Cars left at the side of the street that day, and knots of stalls outside the market.
const CARS := 44
const MORE_CARS := 34  # (put in last, where there is still room at a kerb)
const PITCHES := 80
## Lorries and cars that burnt long before today, never cleared: [what, where, heading].
const HULKS := [["zamak", Vector3(120, 0, -122.6), 1.75], ["btr", Vector3(12, 0, -36), 1.3], ["zamak", Vector3(-20, 0, 224), 1.3], ["technical", Vector3(94, 0, 40), 2.4], ["technical", Vector3(-54, 0, -20), 0.4]]


# --- the streets ------------------------------------------------------------------------

const _CELL := 1.0  # (m) the grid the distance to a street is kept on
const _REACH := 9.0  # (m) as far off as it's worked out
static var _off := PackedFloat32Array()


## Every street as a line of points, one at least every dozen metres.
static func streets() -> Array:
	var out := []
	for i: int in MogadishuPlan.STREETS.size():
		out.append(street(i))
	return out


static func street(i: int) -> PackedVector3Array:
	var s: Array = MogadishuPlan.STREETS[i]
	var pl := PackedVector3Array()
	var last := Vector3.INF
	for k: int in range(2, s.size(), 2):
		var p := Vector3(s[k], 0, s[k + 1])
		if last != Vector3.INF:
			var n := maxi(1, ceili(last.distance_to(p) / 12.0))
			for j: int in range(1, n):
				pl.append(last.lerp(p, float(j) / n))
		pl.append(p)
		last = p
	return pl


static func half_of(i: int) -> float:
	return MogadishuPlan.STREETS[i][1]


## How far a place is from the edge of the nearest street (less than nothing: on
## it). Worked out once, for every metre of the city, because it's asked for
## tens of thousands of times while the place is laid.
static func off_street(p: Vector3) -> float:
	var n := int(MapDims.HALF * 2.0 / _CELL)
	if _off.size() != n * n:
		_survey(n)
	var x := int((p.x + MapDims.HALF) / _CELL)
	var z := int((p.z + MapDims.HALF) / _CELL)
	if x < 0 or z < 0 or x >= n or z >= n:
		return _REACH
	return _off[z * n + x]


static func _survey(n: int) -> void:
	_off.resize(n * n)
	_off.fill(_REACH)
	for s: Array in MogadishuPlan.STREETS:
		var half: float = s[1]
		for k: int in range(2, s.size() - 2, 2):
			var a := Vector2(s[k], s[k + 1])
			var b := Vector2(s[k + 2], s[k + 3])
			var ab := b - a
			var len2 := maxf(ab.length_squared(), 0.0001)
			var lo := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * (half + _REACH) + Vector2.ONE * MapDims.HALF) / _CELL
			var hi := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * (half + _REACH) + Vector2.ONE * MapDims.HALF) / _CELL
			for z: int in range(maxi(0, int(lo.y)), mini(n, int(hi.y) + 1)):
				for x: int in range(maxi(0, int(lo.x)), mini(n, int(hi.x) + 1)):
					var p := Vector2((x + 0.5) * _CELL, (z + 0.5) * _CELL) - Vector2.ONE * MapDims.HALF
					var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
					var off := p.distance_to(a + ab * t) - half
					if off < _off[z * n + x]:
						_off[z * n + x] = off


## A building's nearest corner to a street.
static func _clears(c: Vector3, half: Vector2, yaw: float) -> float:
	var b := Basis(Vector3.UP, yaw)
	var out := 1e9
	for o: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
		out = minf(out, off_street(c + b * Vector3(o.x * half.x, 0, o.y * half.y)))
	return out


## How far a place is from a way through the city.
static func off_way(p: Vector3, way: Array[Vector3]) -> float:
	var out := 1e9
	for i: int in way.size() - 1:
		out = minf(out, Defs.flat(Geometry3D.get_closest_point_to_segment(p, way[i], way[i + 1]) - p).length())
	return out


## How far a place is from the ground the battle is fought over on foot.
static func off_route(p: Vector3) -> float:
	return minf(minf(Defs.flat(p - TARGET).length() - 14.0, Defs.flat(p - CRASH).length() - 22.0), off_way(p, TO_CRASH))


## Places `gap` metres back from the edge of a street, one every `step` metres
## down one side and then the other: [where, which way the street runs there,
## which way is back from it, which side (-1 or 1)].
static func _kerb(i: int, gap: float, step: float) -> Array:
	var out := []
	var pl := street(i)
	for side: float in [-1.0, 1.0]:
		for k: int in pl.size() - 1:
			var way := (pl[k + 1] - pl[k]).normalized()
			var across := way.cross(Vector3.UP) * side
			var length := pl[k].distance_to(pl[k + 1])
			var at := 0.0
			while at < length:
				out.append([pl[k] + way * at + across * (half_of(i) + gap), way, across, side])
				at += step
	return out


# --- laying it (the host) ---------------------------------------------------------------

static func ground(mg: MapGen) -> void:
	var w := mg.world
	var r := w.rules
	_shape(w)
	r.depots = [mg._spawn("depot", Vector3(243, 0, 240), 0.0, 0), mg._spawn("depot", MILITIA + Vector3(-14, 0, 1), 0.0, 1)]
	var f0 := mg._spawn("fob", Vector3(221, 0, 240), 0.0, 0, {"sname": "Airfield Road", "supply": 0.0})
	var f1 := mg._spawn("fob", MILITIA + Vector3(12, 0, 1), 0.0, 1, {"sname": "Arms Market", "supply": 0.0})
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
	_houses(mg, rng)
	_market(mg, decor, rng)
	_traffic(mg, rng, CARS, 5.0)
	for h: Array in HULKS:
		var v: Dictionary = Defs.VEHICLES[h[0]]
		mg._try("wreck", h[1], float(h[2]), -1, {"vk": h[0], "size": v.get("size", Vector3(3.2, 2.2, 6.6)), "variant": 1, "wreck_finish": {"team": 1, "seed": int((h[1] as Vector3).x), "since": 0.0}})
	_backs(mg, rng)
	_walls(mg, rng)
	_dress(mg, decor, rng)
	_power(mg, decor)
	_horizon(decor, rng)
	_traffic(mg, rng, MORE_CARS, 3.9)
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


static func _landmarks(mg: MapGen) -> void:
	for l: Array in LANDMARKS:
		var size: Vector3 = l[1]
		if int(l[5]) > 0:
			size.y = BuildingCoastTown.height(int(l[5]))
		mg._spawn("block_house", l[0], float(l[2]), -1, {"size": size, "variant": int(l[3]) + BuildingCoastTown.STYLE * int(l[4])})
	for h: Array in HOUSES:
		_home(mg, h[0], float(h[1]), float(h[2]), float(h[3]), int(h[4]), 0.0)
	# (the yard's wall, with its gate onto Hawlwadig Road)
	for w: Array in [[Vector3(-96.2, 0, -82.4), PI * 0.5, 3.6], [Vector3(-96.2, 0, -75.4), PI * 0.5, 4.4], [Vector3(-93.8, 0, -73.4), 0.0, 5.0]]:
		mg._spawn("tall_wall", w[0], float(w[1]), -1, {"size": Vector3(float(w[2]), WALL + 0.4, 0.45)})
	mg.world.key_points.append({"pos": TARGET, "kind": "town"})


## A house that can be gone into.
static func _home(mg: MapGen, c: Vector3, w: float, d: float, yaw: float, floors: int, ruin: float) -> bool:
	return mg._house(c, w, d, yaw, 1.0, false, ruin, [], false, {"flat": true, "rendered": true, "terrace": true, "storeys": floors})


## A solid one (`blind`: which of its walls stand against a neighbour's).
static func _block(mg: MapGen, c: Vector3, size: Vector2, yaw: float, floors: int, rng: RandomNumberGenerator, blind := 0) -> bool:
	var kind := BuildingCoastTown.HOUSE
	var tall := BuildingCoastTown.height(floors)
	if floors < 1:
		kind = BuildingCoastTown.SHACK
		tall = rng.randf_range(2.5, 2.9)
	if kind == BuildingCoastTown.HOUSE and minf(off_route(c), off_way(c, WAY_OUT)) > PLAIN_FROM:
		blind += BuildingCoastTown.AWAY
	# (they stand wall to wall: only a real overlap counts)
	if not mg._is_free(c, size * 0.5 - Vector2(0.1, 0.1), yaw, 0.0):
		return false
	mg._spawn("block_house", c, yaw, -1, {"size": Vector3(size.x, tall, size.y), "variant": rng.randi() % BuildingCoastTown.PAINTS.size() + BuildingCoastTown.STYLE * kind + BuildingCoastTown.BLIND * blind})
	return true


## The houses of the plan, each on its own plot: one that can be gone into near
## the fighting, a solid one elsewhere. Low, most of them: the tall blocks there
## now came after the war.
static func _houses(mg: MapGen, rng: RandomNumberGenerator) -> void:
	var plan := MogadishuPlan.HOUSES
	for i: int in range(0, plan.size(), 6):
		var c := Vector3(plan[i], 0, plan[i + 1])
		var size := Vector2(plan[i + 2], plan[i + 3])
		var yaw := plan[i + 4]
		var roll := rng.randf()
		var floors := 1 if roll < 0.6 else (2 if roll < 0.93 else 3)
		var off := off_route(c)
		var small := minf(size.x, size.y) < 4.4
		if small and rng.randf() < 0.55:
			floors = 0
		elif small:
			floors = 1
		if minf(size.x, size.y) > 8.8 and off > 3.0 and rng.randf() < 0.55:
			_round_a_yard(mg, c, size, yaw, rng, int(plan[i + 5]))
			continue
		if c.z > SHANTIES and rng.randf() < 0.75:
			# a plot of shacks where one good house stands today
			_yard_of_shacks(mg, c, size, yaw, rng)
			continue
		var enter := 0.8 if off < 12.0 else (0.22 if off_way(c, WAY_OUT) < 12.0 else 0.0)
		if minf(size.x, size.y) >= 5.0 and rng.randf() < enter and _home(mg, c, size.x, size.y, yaw, clampi(floors, 1, 2), 0.08):
			continue
		_block(mg, c, size, yaw, floors, rng, int(plan[i + 5]))


## One of today's big blocks as the plot was then: a low house along the street,
## a wing down one side of the yard behind it, a wall round the rest, and
## somebody's tree.
static func _round_a_yard(mg: MapGen, c: Vector3, size: Vector2, yaw: float, rng: RandomNumberGenerator, blind: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var deep := rng.randf_range(4.8, 5.8)
	var wing := rng.randf_range(3.6, 4.6)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var rest := size.y - deep
	_block(mg, c + b * Vector3(0, 0, -size.y * 0.5 + deep * 0.5), Vector2(size.x, deep), yaw, 1 if rng.randf() < 0.75 else 2, rng, blind & 13)
	_block(mg, c + b * Vector3(side * (size.x - wing) * 0.5, 0, deep * 0.5), Vector2(rest - 0.1, wing), yaw + side * PI * 0.5, 1, rng, 0)
	var wall := func(at: Vector3, length: float, turn: float) -> void:
		if length > 1.0:
			mg._spawn("tall_wall", c + b * at, yaw + turn, -1, {"size": Vector3(length, WALL, 0.45)})
	wall.call(Vector3(-side * wing * 0.5, 0, size.y * 0.5 - 0.25), size.x - wing - 0.4, 0.0)
	# (a back gate, or a gap in the side wall, now and then: a way through for those who know it)
	wall.call(Vector3(-side * (size.x * 0.5 - 0.25), 0, deep * 0.5 + 0.6), rest - (2.6 if rng.randf() < 0.4 else 1.3), PI * 0.5)


static func _yard_of_shacks(mg: MapGen, c: Vector3, size: Vector2, yaw: float, rng: RandomNumberGenerator) -> void:
	var nx := maxi(1, int(size.x / 4.6))
	var nz := maxi(1, int(size.y / 4.2))
	var b := Basis(Vector3.UP, yaw)
	for i: int in nx:
		for j: int in nz:
			if rng.randf() < 0.18:
				continue
			var at := c + b * Vector3((i + 0.5) * size.x / nx - size.x * 0.5, 0, (j + 0.5) * size.y / nz - size.y * 0.5)
			_block(mg, at, Vector2(rng.randf_range(2.8, 3.8), rng.randf_range(2.6, 3.4)), yaw + rng.randf_range(-0.15, 0.15), 0, rng)


## Ground kept open: both sides' yards, the market, the house's own yard, and
## the waste ground north of National Street where boys played football.
static func _reserved(c: Vector3, r: float) -> bool:
	for k: Array in [[Vector3(228, 0, 239), 24.0, 10.0], [MILITIA, 24.0, 11.0], [MARKET, 27.0, 11.0], [YARD, 5.0, 6.0], [Vector3(36, 0, 184), 20.0, 26.0]]:
		if absf(c.x - (k[0] as Vector3).x) < float(k[1]) + r and absf(c.z - (k[0] as Vector3).z) < float(k[2]) + r:
			return true
	return false


## What has grown up in the yards behind the houses: lean-tos, sheds, shacks.
static func _backs(mg: MapGen, rng: RandomNumberGenerator) -> void:
	for i: int in 1600:
		var p := Vector3(rng.randf_range(-246.0, 246.0), 0, rng.randf_range(-246.0, 246.0))
		if off_street(p) < 3.0 or rng.randf() > (1.0 if p.z > SHANTIES else 0.55):
			continue
		var yaw: float = (rng.randi() % 4) * PI * 0.5 + rng.randf_range(-0.06, 0.06)
		var small := Vector2(rng.randf_range(2.6, 4.6), rng.randf_range(2.4, 3.8))
		if _clears(p, small * 0.5, yaw) > 1.0 and not _reserved(p, 3.0) and mg._is_free(p, small * 0.5, yaw, 0.5):
			_block(mg, p, small, yaw, 0, rng)


## Yard walls: across the gaps between the houses all down both sides of every
## street, but for an alley here and there; and across the yards behind, so that
## most of those alleys come to a blind end.
static func _walls(mg: MapGen, rng: RandomNumberGenerator) -> void:
	for i: int in MogadishuPlan.STREETS.size():
		var skip := 0
		for spot: Array in _kerb(i, 0.9, 1.0):
			if skip > 0:
				skip -= 1
				continue
			var way: Vector3 = spot[1]
			var turn := atan2(-way.z, way.x)
			for length: float in [5.2, 3.6, 2.2, 1.4]:
				var p: Vector3 = (spot[0] as Vector3) + way * length * 0.5
				if _clears(p, Vector2(length * 0.5, 0.2), turn) < 0.1 or _reserved(p, 1.0) or not mg._is_free(p, Vector2(length * 0.5, 0.25), turn, 0.02):
					continue
				skip = int(length - 0.3)
				if rng.randf() < 0.2:
					skip += 1  # (an alley, or a yard's gate that has gone for scrap)
				elif rng.randf() < 0.85:
					mg._spawn("tall_wall", p, turn, -1, {"size": Vector3(length, WALL, 0.45)})
				else:
					mg._spawn("low_wall", p, turn, -1, {"size": Vector3(length, 1.0, 0.5), "variant": 0})
				break
	for i: int in 1500:
		var p := Vector3(rng.randf_range(-244.0, 244.0), 0, rng.randf_range(-244.0, 244.0))
		var off := off_street(p)
		if off < 2.6 or _reserved(p, 2.0):
			continue
		var turn := PI * 0.5 if rng.randf() < 0.5 else 0.0
		var length := rng.randf_range(2.4, 5.6)
		if _clears(p, Vector2(length * 0.5, 0.3), turn) < 1.2 or not mg._is_free(p, Vector2(length * 0.5, 0.25), turn, 0.05):
			continue
		if rng.randf() < 0.75:
			mg._spawn("tall_wall", p, turn, -1, {"size": Vector3(length, WALL, 0.45)})
		else:
			mg._spawn("low_wall", p, turn, -1, {"size": Vector3(length, 1.0, 0.5), "variant": 0 if rng.randf() < 0.6 else 2})


static func _market(mg: MapGen, decor: Array, rng: RandomNumberGenerator) -> void:
	for row: int in 5:
		for i: int in 14:
			if rng.randf() < 0.14:
				continue
			var p := MARKET + Vector3(-24.0 + i * 3.6 + rng.randf_range(-0.5, 0.5), 0, -8.0 + row * 4.0 + (0.5 if row % 2 == 0 else -0.5) + rng.randf_range(-0.25, 0.25))
			if rng.randf() < 0.3:
				_block(mg, p, Vector2(3.0, 2.4), PI if row % 2 == 0 else 0.0, 0, rng)
			elif mg._is_free(p, Vector2(1.4, 1.0), 0.0, 0.2):
				_put(mg, decor, "stall", p, (PI if row % 2 == 0 else 0.0) + rng.randf_range(-0.1, 0.1), rng.randi() % 4)
	for i: int in 18:
		var p := MARKET + Vector3(rng.randf_range(-25, 25), 0, rng.randf_range(-9, 9))
		mg._try("crates", p, rng.randf() * TAU, -1, {"variant": i % 2})


## Cars left at the kerbs, `clear` metres or more from the way the armour comes.
static func _traffic(mg: MapGen, rng: RandomNumberGenerator, cars: int, clear: float) -> void:
	var parked := 0
	for tries: int in 900:
		if parked >= cars:
			break
		var i := rng.randi() % MogadishuPlan.STREETS.size()
		var pl := street(i)
		var k := rng.randi() % (pl.size() - 1)
		var way := (pl[k + 1] - pl[k]).normalized()
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := pl[k].lerp(pl[k + 1], rng.randf()) + way.cross(Vector3.UP) * side * (half_of(i) - 1.2)
		# (nothing's left where the armour has to get by)
		if minf(off_way(p, RELIEF), off_way(p, WAY_OUT)) < clear or Defs.flat(p - CRASH).length() < 26.0:
			continue
		if mg._try("car", p, Defs.yaw_of(way * side) + rng.randf_range(-0.12, 0.12), -1, {"variant": rng.randi() % 5}) != null:
			parked += 1


static func _put(mg: MapGen, decor: Array, kind: String, p: Vector3, yaw: float, ex: Variant = null) -> void:
	p.y = mg.world.terrain.landform.height(p)
	decor.append([kind, p, yaw, ex])


## What lies about in the streets of a city that has had no government for two
## years: rubbish, carts, tyres, stones; palms and thorn behind the walls.
static func _dress(mg: MapGen, decor: Array, rng: RandomNumberGenerator) -> void:
	const LITTER := ["coast_heap", "coast_heap", "coast_rubble", "coast_rubble", "front_rubbish", "front_rubbish", "front_planks", "front_sheet", "front_sacks", "front_boxes", "oil_tyres", "oil_drums", "coast_barrow"]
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
		elif kind == "coast_rubble":
			ex = rng.randf_range(0.7, 1.5)
		elif kind.begins_with("oil_"):
			ex = 0.0
		_put(mg, decor, kind, p, rng.randf() * TAU, ex)
	_pitches(mg, decor, rng)
	_overhead(mg, decor, rng)
	for heaps: Array in TYRES.values():
		for p: Vector3 in heaps:
			_put(mg, decor, "coast_tyres", p, p.x)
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
## wall with their boxes round them, left where they stood when the firing
## began. Thickest in the west, where the market is.
static func _pitches(mg: MapGen, decor: Array, rng: RandomNumberGenerator) -> void:
	var laid := 0
	for tries: int in 2600:
		if laid >= PITCHES:
			return
		var i := rng.randi() % MogadishuPlan.STREETS.size()
		var pl := street(i)
		var k := rng.randi() % (pl.size() - 1)
		var way := (pl[k + 1] - pl[k]).normalized()
		var across := way.cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0)
		var at := pl[k].lerp(pl[k + 1], rng.randf()) + across * (half_of(i) + 0.1)
		if rng.randf() > (1.0 if at.x < -150.0 else (0.45 if at.x < 0.0 else 0.16)) or half_of(i) < 2.9 and off_way(at, RELIEF) < 6.0:
			continue
		var stood := 0
		for n: int in 1 + rng.randi() % 3:
			var p := at + way * n * 3.3
			if _reserved(p, 2.0) or absf(off_street(p) - 0.1) > 1.2 or not mg._is_free(p, Vector2(1.4, 1.1), Defs.yaw_of(across), 0.05):
				continue
			_put(mg, decor, "stall", p, Defs.yaw_of(-across) + rng.randf_range(-0.14, 0.14), rng.randi() % 4)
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
	for line: PackedVector3Array in streets():
		for lane: float in [-1.5, 1.3]:
			var pl := PackedVector3Array()
			for i: int in line.size():
				var on := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
				# (nobody steers straight round two years of holes)
				pl.append(line[i] + on.cross(Vector3.UP) * (lane + 0.7 * sin(i * 0.9 + lane * 3.0 + line[0].x + line[0].z)))
			grass.wheel_tracks.append(pl)
	grass.request_rebuild(0.1)
	_tarmac(w)


## The two roads through the quarter that were ever paved, Hawlwadig Road and
## National Street: a strip of old tarmac down the middle of each, breaking up
## at the edges, with the sand over it.
static func _tarmac(w: World) -> void:
	if w.has_node("OldTarmac"):
		return
	var holder := Node3D.new()
	holder.name = "OldTarmac"
	w.add_child(holder)
	for i: int in MogadishuPlan.STREETS.size():
		if MogadishuPlan.STREETS[i][0] in ["HAWLWADIG", "NATIONAL"]:
			var mi := w.atmo.make_road_mesh([street(i)], 2)
			Mats.set_inst(mi, &"country", 2.0)
			holder.add_child(mi)


## Wires slung from roof to roof across the narrower streets.
static func _overhead(mg: MapGen, decor: Array, rng: RandomNumberGenerator) -> void:
	for i: int in MogadishuPlan.STREETS.size():
		var half := half_of(i)
		if half > 4.2:
			continue
		for spot: Array in _kerb(i, -half, 19.0):
			var p: Vector3 = (spot[0] as Vector3) + (spot[1] as Vector3) * rng.randf_range(-6.0, 6.0)
			# (never over the corners the men rope down to, nor across the wreck)
			if float(spot[3]) > 0.0 or rng.randf() < 0.35 or Defs.flat(p - CRASH).length() < 24.0 or CORNERS.any(func(c: Vector3) -> bool: return Defs.flat(p - c).length() < 14.0):
				continue
			_put(mg, decor, "coast_wires", p, Defs.yaw_of(spot[1]), half * 2.0 + 1.4)


## The power lines down the main roads and the streets the battle goes along:
## the poles are still there, and about half the wire.
static func _power(mg: MapGen, decor: Array) -> void:
	for i: int in MogadishuPlan.STREETS.size():
		var main := String(MogadishuPlan.STREETS[i][0]) != ""
		if not main and i % 4 != 1:
			continue
		var last := Vector3.INF
		var n := 0
		var since := 99.0
		for spot: Array in _kerb(i, 0.45, 3.0):
			var p: Vector3 = spot[0]
			if float(spot[3]) > 0.0:
				break  # (one side of the street only)
			since += 3.0
			# (a pole stands beside its own street, not in the middle of one it crosses)
			if since < 27.0 or off_street(p) < 0.0 or not mg._is_free(p, Vector2(0.2, 0.2), 0.0, 0.05):
				continue
			var yaw := Defs.yaw_of(spot[1])
			p.y = mg.world.terrain.landform.height(p)
			var lamp: Variant = 1 if main and n % 5 == 2 else (null as Variant)
			decor.append(["pole", p, yaw, lamp])
			mg._place([Vector2(p.x, p.z), Vector2(0.3, 0.3), 0.0])
			if last != Vector3.INF and last.distance_to(p) < 60.0 and n % 4 != 3:
				decor.append(["wire", last, yaw, [p, yaw]])
			last = p
			n += 1
			since = 0.0


## The city going on past the edge of the map in every direction, thinning
## out: rows of plain houses (BuildingCoastTown "coast_far"), palms above them.
static func _horizon(decor: Array, rng: RandomNumberGenerator) -> void:
	var plan := MogadishuPlan.OUTSIDE
	for i: int in range(0, plan.size(), 5):
		var at := Vector3(plan[i], FLAT - plan[i + 1] * 0.006 - 0.2, plan[i + 1])
		var roll := rng.randf()
		var tall := 3.6 if roll < 0.6 else (6.6 if roll < 0.93 else 9.6)
		decor.append(["coast_far", at, plan[i + 4], Vector3(plan[i + 2], tall, plan[i + 3])])
		if rng.randf() < 0.035:
			decor.append(["coast_palm", at + Vector3(plan[i + 2] * 0.5 + 1.5, 0.2, 0), rng.randf() * TAU, rng.randf_range(6.0, 10.0)])
