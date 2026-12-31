class_name EastingMap
extends RefCounted
## The desert of the Battle of 73 Easting (EastingMission), laid by hand on a
## kilometre of southern Iraq: empty rolling sand, a village on an east-west
## track, and the two folds in the ground the battle turned on. The first is a
## rise so gentle nobody saw it on the map; the Republican Guard's first line
## of tanks sat dug in just behind it, where they could only be seen, and shot,
## from the top. The second hid their reserve.
##
## East is +x and the attack runs that way. The army's map called the
## north-south grid lines "eastings", a kilometre apart; here they are EASTING
## metres apart, so the real distances are about a ninth, and at_easting(73)
## is where the battle ended. Everything the mission needs to know the place of
## is a constant here, so the ground and the fight can't drift apart.

const EASTING := 110.0  # metres between one grid line and the next
const VILLAGE := Vector3(-215, 0, 18)
const OUTPOST := Vector3(-322, 0, -14)  # the early-warning bunker the scouts drive on to
const START := Vector3(-425, 0, 0)  # where the troop's tanks start
const RIDGE_X := -62.0  # the first rise's crest
const RIDGE_HIGH := 5.5
const LINE_X := 4.0  # the tanks dug in behind it
const SECOND_X := 142.0  # the carriers and tanks behind those
const RISE_X := 246.0  # the second rise's crest
const RISE_HIGH := 4.0
## The level of the open desert (m): high enough that no hollow or bomb hole
## gets down to the water table, where the ground turns to damp silt.
const FLAT := 4.6
const RESERVE := Vector3(326, 0, 6)  # the reserve's laager and the command post

## The road through the village, and the track the Guard's trucks have worn to
## the reserve.
const ROAD := [Vector3(-511, 0, 236), Vector3(-404, 0, 204), Vector3(-318, 0, 138), Vector3(-258, 0, 56), Vector3(-215, 0, 18), Vector3(-140, 0, 30), Vector3(-40, 0, 58), Vector3(80, 0, 74),
	Vector3(210, 0, 66), Vector3(360, 0, 58), Vector3(511, 0, 70)]
const TRACK := [Vector3(210, 0, 66), Vector3(262, 0, 40), Vector3(326, 0, 34)]

## The first line: [where each tank is dug in, how far its nose is off west,
## in degrees]. Crews who put themselves wherever the sand would take a blade:
## no two the same distance apart, back from the crest or square to it.
const LINE := [[Vector3(-2, 0, -128), 12.0], [Vector3(-10, 0, -108), -8.0], [Vector3(-3, 0, -71), 20.0], [Vector3(16, 0, -52), -14.0],
	[Vector3(2, 0, -9), 6.0], [Vector3(-8, 0, 14), -18.0], [Vector3(13, 0, 60), 10.0], [Vector3(4, 0, 101), -22.0]]
## The second: [kind, place, degrees off west]. A deeper, looser belt.
const SECOND := [["bmp1", Vector3(112, 0, -101), 14.0], ["t72m1", Vector3(151, 0, -77), -6.0], ["bmp1", Vector3(134, 0, -66), 22.0], ["t72m1", Vector3(171, 0, -21), 5.0],
	["bmp1", Vector3(120, 0, 3), -16.0], ["t72m1", Vector3(146, 0, 38), 9.0], ["bmp1", Vector3(137, 0, 53), -11.0], ["t72m1", Vector3(166, 0, 118), -20.0]]
## The reserve, drawn up in a ring (a "coil") as tired crews park, noses
## roughly outward: [degrees round the ring, how far out, degrees off outward].
const COIL := [[18.0, 27.0, 12.0], [58.0, 36.0, -20.0], [96.0, 30.0, 31.0], [151.0, 25.0, -9.0], [187.0, 38.0, 16.0], [222.0, 29.0, -27.0], [284.0, 33.0, 8.0], [331.0, 40.0, -14.0]]
## The village's guns, out on the sand either side of its west end.
const GUNS := [Vector3(-250, 0, -22), Vector3(-246, 0, 50)]
const NESTS := [Vector3(-252, 0, 6), Vector3(-226, 0, -34)]
## The infantry's bunkers and trenches among the first line, and the mines
## ahead of it.
const BUNKERS := [Vector3(-23, 0, -90), Vector3(-19, 0, -33), Vector3(-21, 0, 78)]
const TRENCHES := [[Vector3(20, 0, -106), Vector3(20, 0, -78)], [Vector3(31, 0, -36), Vector3(31, 0, -2)], [Vector3(18, 0, 22), Vector3(18, 0, 44)], [Vector3(28, 0, 90), Vector3(28, 0, 122)]]
## Banks of sand bulldozed up across the front of the second line and round the
## laager: [from, to, how high]. Broken where the Guard's own trucks go through.
const BERMS := [[Vector3(88, 0, -138), Vector3(96, 0, -84), 1.7], [Vector3(99, 0, -58), Vector3(92, 0, -14), 1.5], [Vector3(96, 0, 18), Vector3(106, 0, 56), 1.8],
	[Vector3(92, 0, 92), Vector3(104, 0, 146), 1.6], [Vector3(278, 0, -62), Vector3(312, 0, -84), 2.0], [Vector3(274, 0, 66), Vector3(300, 0, 92), 1.8], [Vector3(372, 0, -48), Vector3(384, 0, -4), 2.1],
	[Vector3(-268, 0, 74), Vector3(-226, 0, 92), 1.5]]
const POLE_GAP := 38.0  # between one telegraph pole and the next (m)
const BERM_FOOT := 6.5  # half the width of one (m)
## The holes five weeks of bombing left: [middle, how far across to the lip (m)].
const BOMB_HOLES := [[Vector3(-150, 0, -48), 9.0], [Vector3(-112, 0, 66), 8.0], [Vector3(-96, 0, -14), 7.0], [Vector3(52, 0, -92), 10.0], [Vector3(64, 0, -18), 8.0], [Vector3(46, 0, 34), 9.0],
	[Vector3(76, 0, 112), 8.0], [Vector3(198, 0, -46), 10.0], [Vector3(206, 0, 22), 8.0], [Vector3(222, 0, -98), 9.0], [Vector3(-338, 0, 62), 8.0], [Vector3(272, 0, -20), 7.0]]
## The oil field's wells, blown by the retreating army and burning, for
## OilFires: [where, how tall the flame stands (m), how it burns]. The first few stand on the
## flanks of the battle, clear of anyone's way through it and downwind enough
## that their smoke leans away from it; the rest are past the edge of the map,
## all round the horizon, some close together and some alone.
const WELLS := [[Vector3(96, 0, 214), 32.0, "plume"], [Vector3(238, 0, -226), 47.0, "gusher"], [Vector3(402, 0, 172), 21.0, "split"], [Vector3(-168, 0, 262), 9.0, "lake"], [Vector3(424, 0, -262), 36.0, "split"], [Vector3(-60, 0, -318), 10.0, "dying"],
	[Vector3(690, 0, 96), 68.0, "gusher"], [Vector3(728, 0, 146), 15.0, "lake"], [Vector3(980, 0, 60), 46.0, "plume"], [Vector3(1030, 0, -40), 16.0, "dying"], [Vector3(900, 0, -390), 76.0, "split"], [Vector3(812, 0, -322), 14.0, "lake"],
	[Vector3(60, 0, 760), 27.0, "plume"], [Vector3(410, 0, 700), 52.0, "split"], [Vector3(-560, 0, 420), 13.0, "lake"], [Vector3(-655, 0, 505), 70.0, "gusher"], [Vector3(-730, 0, 470), 29.0, "split"],
	[Vector3(-880, 0, -210), 54.0, "plume"], [Vector3(-835, 0, -335), 14.0, "dying"], [Vector3(-1010, 0, -40), 25.0, "split"]]
## The flow lines between them, storage tanks, and the power line's towers.
const PIPES := [[Vector3(-160, 0, 246), Vector3(96, 0, 196)], [Vector3(110, 0, 200), Vector3(392, 0, 160)], [Vector3(-52, 0, -300), Vector3(238, 0, -212)], [Vector3(250, 0, -214), Vector3(416, 0, -248)],
	[Vector3(-470, 0, -176), Vector3(-196, 0, -170)]]
const TANKS := [[Vector3(330, 0, 206), 13.0], [Vector3(350, 0, 222), 10.0], [Vector3(312, 0, 226), 11.0], [Vector3(150, 0, -252), 12.0], [Vector3(134, 0, -238), 9.0]]
const TOWERS_Z := -196.0
## Where wheels and tracks have cut the sand between one place and another.
const RUTS := [
	[Vector3(-470, 0, -16), Vector3(-380, 0, -30), Vector3(-322, 0, -24), Vector3(-262, 0, -52), Vector3(-160, 0, -76), Vector3(-90, 0, -60)],
	[Vector3(-450, 0, 60), Vector3(-350, 0, 84), Vector3(-270, 0, 104), Vector3(-150, 0, 96), Vector3(-70, 0, 112)],
	[Vector3(-196, 0, 62), Vector3(-150, 0, 120), Vector3(-160, 0, 190), Vector3(-166, 0, 246)],
	[Vector3(18, 0, -132), Vector3(26, 0, -70), Vector3(20, 0, -20), Vector3(24, 0, 30), Vector3(22, 0, 72), Vector3(14, 0, 122)],
	[Vector3(16, 0, -112), Vector3(60, 0, -118), Vector3(112, 0, -108), Vector3(160, 0, -84), Vector3(214, 0, -56), Vector3(286, 0, -30), Vector3(320, 0, -14)],
	[Vector3(24, 0, 18), Vector3(58, 0, 12), Vector3(118, 0, 10), Vector3(160, 0, -10), Vector3(196, 0, 40), Vector3(210, 0, 64)],
	[Vector3(128, 0, -96), Vector3(140, 0, -50), Vector3(150, 0, 10), Vector3(152, 0, 60), Vector3(172, 0, 118)],
	[Vector3(80, 0, 78), Vector3(84, 0, 130), Vector3(92, 0, 190)],
	[Vector3(326, 0, 38), Vector3(364, 0, 84), Vector3(396, 0, 152)],
	[Vector3(352, 0, -22), Vector3(396, 0, -90), Vector3(414, 0, -170), Vector3(420, 0, -240)],
	[Vector3(372, 0, 10), Vector3(430, 0, -4), Vector3(500, 0, 14)],
]
const HOUSES := [[Vector3(-232, 0, 4), 9.0, 7.0, 0.0], [Vector3(-216, 0, -2), 8.0, 7.0, 0.05], [Vector3(-198, 0, 2), 10.0, 7.0, -0.04], [Vector3(-181, 0, 6), 8.0, 6.0, 0.1],
	[Vector3(-230, 0, 34), 10.0, 7.0, PI], [Vector3(-211, 0, 37), 8.0, 7.0, PI + 0.06], [Vector3(-194, 0, 38), 9.0, 6.0, PI], [Vector3(-220, 0, -20), 8.0, 6.0, PI * 0.5],
	[Vector3(-200, 0, -18), 9.0, 7.0, 0.0], [Vector3(-206, 0, 56), 9.0, 7.0, PI * 0.5]]


## The x of a grid line of the army's map (68 is the troop's start, 73 the end).
static func at_easting(e: float) -> float:
	return (e - 70.0) * EASTING


## The reserve's tanks: [place, yaw].
static func coil() -> Array:
	var out := []
	for c: Array in COIL:
		var a := deg_to_rad(float(c[0]))
		var dir := Vector3(cos(a), 0, sin(a))
		out.append([RESERVE + dir * float(c[1]), Defs.yaw_of(dir.rotated(Vector3.UP, deg_to_rad(float(c[2]))))])
	return out


## The way a vehicle `off` degrees round from west is facing.
static func facing(off: float) -> Vector3:
	return Vector3.LEFT.rotated(Vector3.UP, deg_to_rad(off))


## The lie of the land (metres), before it's cut into the height grid: long low
## dunes, the two rises, and a horseshoe of spoil bulldozed up round the front
## of every dug-in vehicle.
static func height(x: float, z: float, dunes: FastNoiseLite, dug: Array) -> float:
	# (the rises bend a little and sag to the flanks, as real ones do)
	var bend := 14.0 * sin(z * 0.011 + 0.6)
	var fade := 1.0 - smoothstep(230.0, 470.0, absf(z)) * 0.55
	var h := FLAT + 1.5 * dunes.get_noise_2d(x, z * 0.7) + 0.35 * dunes.get_noise_2d(x * 5.0, z * 5.0)
	h += RIDGE_HIGH * fade * _swell(x - RIDGE_X - bend, 125.0, 66.0)
	h += RISE_HIGH * fade * _swell(x - RISE_X + bend * 0.7, 80.0, 62.0)
	# higher dunes round the edge of the battlefield, so the sand closes it in
	var out := maxf(absf(x) - 440.0, absf(z) - 250.0)
	h += clampf(out / 160.0, 0.0, 1.0) * (4.0 + 5.0 * absf(dunes.get_noise_2d(x * 0.6 + 900.0, z * 0.6)))
	# the wind has combed the sand into ridges that run across it
	var comb := sin(x * 0.085 + z * 0.03 + 3.0 * dunes.get_noise_2d(x * 0.8 + 300.0, z * 0.8))
	h += 0.42 * (1.0 - absf(comb)) * (0.55 + 0.9 * dunes.get_noise_2d(x * 1.7, z * 1.7 - 400.0))
	for b: Array in BERMS:
		h += _bank(x, z, b, dunes)
	for c: Array in BOMB_HOLES:
		var r := Vector2(x - (c[0] as Vector3).x, z - (c[0] as Vector3).z).length() / float(c[1])
		if r < 1.8:
			# a bowl, and the earth thrown out of it round the lip
			h += -1.7 * maxf(0.0, 1.0 - r * r) + 0.55 * clampf(1.0 - absf(r - 1.15) / 0.55, 0.0, 1.0)
	# level under the village
	var v := Vector2(x - VILLAGE.x, z - VILLAGE.z).length()
	h = lerpf(FLAT, h, smoothstep(58.0, 96.0, v))
	for s: Array in dug:
		var at: Vector3 = s[0]
		var off := Vector3(x - at.x, 0, z - at.z)
		var r := off.length()
		if r > 13.0:
			continue
		var dir: Vector3 = s[1]
		var ahead := off.normalized().dot(dir) if r > 0.1 else 0.0
		h += 1.05 * smoothstep(-0.1, 0.45, ahead) * clampf(1.0 - absf(r - 8.0) / 4.5, 0.0, 1.0)
	return maxf(h, 0.0)


## What a bulldozed bank adds at a place: uneven along its top, tailing off at
## its ends.
static func _bank(x: float, z: float, b: Array, dunes: FastNoiseLite) -> float:
	var a: Vector3 = b[0]
	var ab := (b[1] as Vector3) - a
	var at := Vector3(x, 0, z)
	var t := clampf((at - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var off := (a + ab * t - at).length()
	if off >= BERM_FOOT:
		return 0.0
	var ends := smoothstep(0.0, 0.14, t) * smoothstep(0.0, 0.14, 1.0 - t)
	return float(b[2]) * (1.0 - off / BERM_FOOT) * lerpf(0.35, 1.0, ends) * (0.85 + 0.6 * dunes.get_noise_2d(x * 6.0, z * 6.0))


## A rounded swell of height 1 at 0, running out `west` metres one way and
## `east` the other.
static func _swell(d: float, west: float, east: float) -> float:
	var t := clampf(absf(d) / (west if d < 0.0 else east), 0.0, 1.0)
	return 0.5 + 0.5 * cos(t * PI)


## Every vehicle that's dug in: [place, the way it faces].
static func scrapes() -> Array:
	var out := []
	for t: Array in LINE:
		out.append([t[0], facing(float(t[1]))])
	for e: Array in SECOND:
		out.append([e[1], facing(float(e[2]))])
	for g: Vector3 in GUNS:
		out.append([g, Vector3.LEFT])
	return out


static func ground(mg: MapGen) -> void:
	var w := mg.world
	var r := w.rules
	var half := MapDims.HALF
	_shape(w)
	# the troop's trains far behind it, the Guard's rear beyond the reserve
	var d0 := mg._spawn("depot", Vector3(-(half - 14.0), 0, 0), PI * 0.5, 0)
	var d1 := mg._spawn("depot", Vector3(half - 14.0, 0, 0), -PI * 0.5, 1)
	r.depots = [d0, d1]
	var f0 := mg._spawn("fob", Vector3(-(half - 40.0), 0, 0), PI * 0.5, 0, {"sname": "Troop Trains", "supply": 0.0})
	var f1 := mg._spawn("fob", Vector3(half - 42.0, 0, -8), -PI * 0.5, 1, {"sname": "Brigade Rear", "supply": 0.0})
	for f: Structure in [f0, f1]:
		r.register_start_fob(f)
	for st: Structure in [d0, d1, f0, f1]:
		st.seen_mask = 1 << st.team  # (nobody knew where the Guard's brigade was)
	w.roads[2] = [mg._smooth(ROAD), mg._smooth(TRACK)]
	w._rebuild_roads()
	_village(mg)
	_positions(mg)
	_laager(mg)
	_dress(mg)
	r.rebuild_network(0)
	r.rebuild_network(1)


static func _shape(w: World) -> void:
	var dunes := FastNoiseLite.new()
	dunes.seed = 1991
	dunes.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	dunes.frequency = 0.006
	dunes.fractal_octaves = 3
	var form: Landform = w.terrain.landform
	var dug := scrapes()
	var samples := PackedFloat32Array()
	samples.resize(form.n * form.n)
	for zi: int in form.n:
		var z := zi * Landform.STEP - form.half
		var near := dug.filter(func(s: Array) -> bool: return absf((s[0] as Vector3).z - z) < 13.0)
		for xi: int in form.n:
			samples[zi * form.n + xi] = height(xi * Landform.STEP - form.half, z, dunes, near)
	w.terrain.install_landform(samples, false)


static func _village(mg: MapGen) -> void:
	for h: Array in HOUSES:
		mg._house(h[0], float(h[1]), float(h[2]), float(h[3]), 1.0, true, 0.0, [], false, {"flat": true, "rendered": true})
	mg.world.key_points.append({"pos": VILLAGE, "kind": "village"})
	for n: Vector3 in NESTS:
		mg._spawn("hmg_nest", n, Defs.yaw_of(Vector3.LEFT), 1)
	for g: Vector3 in GUNS:
		for s: float in [-1.0, 1.0]:
			mg._try("sandbags", g + Vector3(0.6, 0, s * 4.4), 0.0, 1)
	for row: Array in [[Vector3(-176, 0, 44), 0.0], [Vector3(-240, 0, -8), PI * 0.5], [Vector3(-186, 0, -12), 0.0]]:
		mg._try("low_wall", row[0], float(row[1]), -1, {"size": Vector3(12.0, 1.1, 0.5)})
	for c: Array in [[Vector3(-208, 0, 13), 0.1], [Vector3(-188, 0, 24), PI * 0.5]]:
		mg._try("car", c[0], float(c[1]), -1, {"variant": 1})


static func _positions(mg: MapGen) -> void:
	mg._spawn("bunker", OUTPOST, Defs.yaw_of(Vector3.LEFT), -1)  # (nobody's: its crew gives up)
	for b: Vector3 in BUNKERS:
		mg._spawn("bunker", b, Defs.yaw_of(Vector3.LEFT), 1)
	for t: Array in TRENCHES:
		mg._trench_line(TrenchNet.snap_pos(t[0]), TrenchNet.snap_pos(t[1]), 1)
	# the mines on the forward slope's far side: a broken belt, as it was laid,
	# with gaps a crew can find
	for i: int in 13:
		if i % 4 == 2:
			continue
		var z := -132.0 + i * 21.0
		for k: int in 2:
			mg._try("mines", Vector3(-31.0 + k * 5.0 + 3.0 * sin(i * 2.3), 0, z + k * 6.0), 0.0, 1, {"built": true})
	for z: float in [-68.0, 30.0]:
		for k: int in 3:
			mg._try("wire", Vector3(-20, 0, z + k * 5.4), PI * 0.5, 1, {"built": true})


## The reserve's assembly area: the command post under its net, tents, stores.
static func _laager(mg: MapGen) -> void:
	mg._spawn("camo_net", RESERVE, 0.0, 1, {"built": true})
	mg._spawn("bunker", RESERVE + Vector3(16, 0, 0), Defs.yaw_of(Vector3.LEFT), 1)
	mg._try("medic_tent", RESERVE + Vector3(58, 0, -26), 0.2, 1, {"built": true})
	mg._try("medic_tent", RESERVE + Vector3(62, 0, -10), 0.1, 1, {"built": true})
	mg._try("ammo_cache", RESERVE + Vector3(54, 0, 22), 0.4, 1, {"built": true})
	mg._try("ammo_cache", RESERVE + Vector3(62, 0, 30), 0.1, 1, {"built": true})
	for k: int in 5:
		mg._try("crates", RESERVE + Vector3(48.0 + 3.5 * k, 0, 8.0 + (k % 2) * 2.6), 0.3 * k, -1, {"variant": k % 2})


## What's left of five weeks of bombing, some of it still burning: [what it
## was, place, yaw, is it alight].
const HULKS := [["zamak", Vector3(-128, 0, 38), 0.7, false], ["t72m1", Vector3(-104, 0, -66), 2.6, true], ["bmp1", Vector3(-158, 0, 74), 1.1, false], ["zamak_ammo", Vector3(66, 0, 84), 2.3, true],
	["t72m1", Vector3(58, 0, 128), -0.6, false], ["zamak", Vector3(226, 0, 76), 1.2, false], ["bmp1", Vector3(204, 0, -72), 0.3, true], ["zamak", Vector3(-318, 0, 34), 1.9, false],
	# a column caught on the road from the air, and what tried to get off it
	["zamak", Vector3(118, 0, 82), 1.7, false], ["zamak", Vector3(134, 0, 63), 1.4, true], ["bmp1", Vector3(152, 0, 80), 0.9, false], ["zamak", Vector3(182, 0, 77), 1.5, false],
	["zamak_ammo", Vector3(394, 0, 66), 1.6, false], ["zamak", Vector3(412, 0, 50), 1.2, true], ["zamak", Vector3(430, 0, 72), 1.9, false], ["bmp1", Vector3(452, 0, 54), 2.4, false], ["t72m1", Vector3(392, 0, -128), 0.4, false],
	["bmp1", Vector3(-46, 0, 148), 2.0, false], ["zamak", Vector3(-364, 0, -92), 0.5, false], ["t72m1", Vector3(196, 0, 154), 2.2, true]]


## What lies about: the poles along the road, wrecks the air war left, the
## crews' stores and nets behind the lines, and stones.
static func _dress(mg: MapGen) -> void:
	var w := mg.world
	for h: Array in HULKS:
		var v: Dictionary = Defs.VEHICLES[h[0]]
		var size: Vector3 = v.get("size", Vector3(3.2, 2.2, 6.6))
		mg._try("wreck", h[1], float(h[2]), -1, {"vk": h[0], "size": size, "variant": 6 if bool(h[3]) else 1, "wreck_finish": {"team": 1, "seed": int((h[1] as Vector3).x), "since": 0.0}})
	for n: Array in [[LINE[3][0], 0.2], [SECOND[1][1], -0.1], [SECOND[3][1], 0.3], [SECOND[7][1], 0.1], [RESERVE + Vector3(64, 0, -40), 0.2]]:
		mg._spawn("camo_net", n[0], float(n[1]), 1, {"built": true})
	for c: Array in [[Vector3(30, 0, -60), 0.4], [Vector3(24, 0, 66), 1.0], [Vector3(182, 0, -28), 0.2], [Vector3(160, 0, 46), 0.9], [Vector3(178, 0, 110), 0.5], [Vector3(163, 0, -84), 1.3],
		[Vector3(-236, 0, -28), 0.3], [Vector3(-240, 0, 58), 0.8]]:
		mg._try("crates", c[0], float(c[1]), -1, {"variant": 0})
		mg._try("crates", (c[0] as Vector3) + Vector3(2.4, 0, 2.1), float(c[1]) + 0.7, -1, {"variant": 1})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7373
	var decor := []
	var clumps := FastNoiseLite.new()
	clumps.seed = 74
	clumps.frequency = 0.02
	for i: int in 2400:
		var p := Vector3(rng.randf_range(-500.0, 500.0), 0, rng.randf_range(-330.0, 330.0))
		var patch := clumps.get_noise_2d(p.x, p.z)
		if rng.randf() > smoothstep(-0.1, 0.55, patch) * 0.6 + 0.03 or _on_road(p, 5.0) or not mg._is_free(p, Vector2(0.4, 0.4), 0.0, 1.2, true, 1.0):
			continue
		p.y = w.terrain.landform.height(p) - 0.06
		decor.append(["desert_stones", p, rng.randf() * TAU, rng.randf_range(0.25, 0.7)])
	_poles(w, decor)
	_oilfield(mg, decor, rng)
	_litter(mg, decor, rng, clumps)
	w.set_decor(decor, Rect2())


## The oil field the battle is fought beside.
static func _oilfield(mg: MapGen, decor: Array, rng: RandomNumberGenerator) -> void:
	var w := mg.world
	var put := func(kind: String, p: Vector3, yaw: float, ex: float) -> void:
		decor.append([kind, Vector3(p.x, w.terrain.landform.height(p), p.z), yaw, ex])
	for f: Array in WELLS:
		var p: Vector3 = f[0]
		if absf(p.x) < MapDims.HALF and absf(p.z) < MapDims.HALF:
			put.call("oil_well", p, 0.0, 0.0)
			# (its concrete cellar, which also keeps men and vehicles out of the fire)
			mg._try("low_wall", p, 0.0, -1, {"size": Vector3(3.4, 0.5, 3.4)})
	for line: Array in PIPES:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var along := (b - a).normalized()
		var n := int((b - a).length() / BuildingOilfield.SPAN)
		for i: int in n:
			# (cut in places, and dug under where the road goes through)
			var roll := rng.randf()
			var p := a + along * (i + 0.5) * BuildingOilfield.SPAN
			if roll < 0.08 or _on_road(p, 9.0):
				continue
			put.call("oil_pipe", p, Defs.yaw_of(along.rotated(Vector3.UP, PI * 0.5)), 1.0 if roll < 0.16 else 0.0)
	for t: Array in TANKS:
		if mg._is_free(t[0], Vector2(float(t[1]), float(t[1])), 0.0, 1.0, true, 1.0):
			put.call("oil_tank", t[0], 0.0, float(t[1]))
			mg._try("low_wall", t[0], 0.0, -1, {"size": Vector3(float(t[1]) * 0.7, 2.0, float(t[1]) * 0.7)})
	var x := -470.0
	var i := 0
	while x < 500.0:
		put.call("oil_tower", Vector3(x, 0, TOWERS_Z + 0.03 * x), 0.0, 1.0 if i in [3, 7, 8, 12] else 0.0)
		x += 74.0
		i += 1


## Litter: what a few thousand men in the sand for six months leave about,
## thickest behind the lines and round the village, and the thorn that grows
## in the hollows.
static func _litter(mg: MapGen, decor: Array, rng: RandomNumberGenerator, clumps: FastNoiseLite) -> void:
	var w := mg.world
	var spots: Array = [[VILLAGE, 46.0, 22], [RESERVE, 64.0, 34], [OUTPOST, 16.0, 8]]
	for t: Array in LINE:
		spots.append([(t[0] as Vector3) + Vector3(13, 0, 0), 13.0, 5])
	for e: Array in SECOND:
		spots.append([(e[1] as Vector3) + Vector3(12, 0, 0), 13.0, 5])
	const KINDS := ["oil_drums", "oil_tyres", "front_boxes", "front_planks", "front_rubbish", "front_rubbish", "front_tubes", "front_sheet", "front_tools", "front_sacks"]
	for s: Array in spots:
		for i: int in int(s[2]):
			var a := rng.randf() * TAU
			var p := (s[0] as Vector3) + Vector3(cos(a), 0, sin(a)) * float(s[1]) * sqrt(rng.randf())
			if _on_road(p, 5.0) or not mg._is_free(p, Vector2(1.6, 1.6), 0.0, 0.6, true, 1.0):
				continue
			var kind: String = KINDS[rng.randi() % KINDS.size()]
			p.y = w.terrain.landform.height(p)
			var ex: Variant = null
			if kind.begins_with("oil_"):
				ex = 0.0
			decor.append([kind, p, rng.randf() * TAU, ex])
	for i: int in 4600:
		var p := Vector3(rng.randf_range(-505.0, 505.0), 0, rng.randf_range(-400.0, 400.0))
		var patch := clumps.get_noise_2d(p.x * 0.8 + 700.0, p.z * 0.8)
		if rng.randf() > smoothstep(-0.15, 0.5, patch) * 0.8 + 0.09 or _on_road(p, 4.0) or not mg._is_free(p, Vector2(0.5, 0.5), 0.0, 0.8, true, 1.0):
			continue
		p.y = w.terrain.landform.height(p)
		decor.append(["desert_scrub", p, rng.randf() * TAU, rng.randf_range(0.4, 0.95)])


## (each player's game) What months of traffic and bombing have done to the
## ground: ruts from every position back to the road, burnt earth round the
## wells and in the bomb holes.
static func scar(w: World) -> void:
	if w.atmo == null or w.atmo.grass == null:
		return
	var grass := w.atmo.grass
	grass.wheel_tracks.clear()
	for r: Array in RUTS:
		grass.wheel_tracks.append(_curve(r))
	grass.request_rebuild(0.1)
	for c: Array in BOMB_HOLES:
		BattleScars.blast(grass, c[0], float(c[1]) * 0.5)
	for f: Array in WELLS:
		var p: Vector3 = f[0]
		if absf(p.x) < MapDims.HALF and absf(p.z) < MapDims.HALF:
			BattleScars.scorch(grass, p, float(f[1]) * 2.6, 0.75)
			BattleScars.scorch(grass, p + Vector3(float(f[1]), 0, float(f[1]) * 0.4), float(f[1]) * 2.2, 0.5)


## A driver's line through a few places: smooth, a point every couple of metres.
static func _curve(pts: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[maxi(0, i - 1)]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var e: Vector3 = pts[mini(pts.size() - 1, i + 2)]
		var n := maxi(2, int(b.distance_to(c) / 2.0))
		for k: int in n:
			out.append(b.cubic_interpolate(c, a, e, float(k) / n))
	out.append(pts[-1])
	return out


## The telegraph line along the road: some of its poles have gone.
static func _poles(w: World, decor: Array) -> void:
	var gone := [3, 4, 9, 13, 14, 15, 20]
	var n := 0
	for i: int in ROAD.size() - 1:
		var a: Vector3 = ROAD[i]
		var b: Vector3 = ROAD[i + 1]
		var along := (b - a).normalized()
		var at := 4.0
		while at < (b - a).length():
			var p := a + along * at + Vector3(along.z, 0, -along.x) * 8.0
			if n not in gone and Defs.flat(p - VILLAGE).length() > 14.0:
				p.y = w.terrain.landform.height(p)
				decor.append(["pole", p, TownGen.yaw_along(along), 1 if n % 7 == 5 else 0])
			n += 1
			at += POLE_GAP


static func _on_road(p: Vector3, r: float) -> bool:
	for line: Array in [ROAD, TRACK]:
		for i: int in line.size() - 1:
			var a: Vector3 = line[i]
			var b: Vector3 = line[i + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			if (a + ab * t - p).length() < r:
				return true
	return false
