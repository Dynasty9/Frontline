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
const ROAD := [Vector3(-511, 0, 34), Vector3(-380, 0, 26), Vector3(-280, 0, 20), Vector3(-215, 0, 18), Vector3(-140, 0, 30), Vector3(-40, 0, 58), Vector3(80, 0, 74),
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
	["t72m1", Vector3(58, 0, 128), -0.6, false], ["zamak", Vector3(226, 0, 76), 1.2, false], ["bmp1", Vector3(204, 0, -72), 0.3, true], ["zamak", Vector3(-318, 0, 34), 1.9, false]]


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
	w.set_decor(decor, Rect2())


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
