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
const RESERVE := Vector3(326, 0, 6)  # the reserve's laager and the command post

## The road through the village, and the track the Guard's trucks have worn to
## the reserve.
const ROAD := [Vector3(-511, 0, 34), Vector3(-380, 0, 26), Vector3(-280, 0, 20), Vector3(-215, 0, 18), Vector3(-140, 0, 30), Vector3(-40, 0, 58), Vector3(80, 0, 74),
	Vector3(210, 0, 66), Vector3(360, 0, 58), Vector3(511, 0, 70)]
const TRACK := [Vector3(210, 0, 66), Vector3(262, 0, 40), Vector3(326, 0, 34)]

## The first line: where each tank is dug in, all facing west.
const LINE_Z := [-116.0, -84.0, -52.0, -20.0, 12.0, 44.0, 92.0, 124.0]
## The second: [kind, place].
const SECOND := [["bmp1", Vector3(118, 0, -92)], ["t72m1", Vector3(150, 0, -66)], ["bmp1", Vector3(126, 0, -36)], ["t72m1", Vector3(158, 0, -10)],
	["bmp1", Vector3(122, 0, 20)], ["t72m1", Vector3(156, 0, 44)], ["bmp1", Vector3(128, 0, 100)], ["t72m1", Vector3(160, 0, 122)]]
## The reserve, drawn up in a ring (a "coil"), noses outward.
const COIL := 8
const COIL_R := 31.0
## The village's guns, out on the sand either side of its west end.
const GUNS := [Vector3(-250, 0, -22), Vector3(-246, 0, 50)]
const NESTS := [Vector3(-252, 0, 6), Vector3(-226, 0, -34)]
## The infantry's bunkers and trenches among the first line, and the mines
## ahead of it.
const BUNKERS := [Vector3(-14, 0, -100), Vector3(-10, 0, -4), Vector3(-16, 0, 108)]
const TRENCHES := [[Vector3(22, 0, -106), Vector3(22, 0, -70)], [Vector3(24, 0, -34), Vector3(24, 0, 2)], [Vector3(26, 0, 24), Vector3(26, 0, 54)], [Vector3(30, 0, 98), Vector3(30, 0, 122)]]
const HOUSES := [[Vector3(-232, 0, 4), 9.0, 7.0, 0.0], [Vector3(-216, 0, -2), 8.0, 7.0, 0.05], [Vector3(-198, 0, 2), 10.0, 7.0, -0.04], [Vector3(-181, 0, 6), 8.0, 6.0, 0.1],
	[Vector3(-230, 0, 34), 10.0, 7.0, PI], [Vector3(-211, 0, 37), 8.0, 7.0, PI + 0.06], [Vector3(-194, 0, 38), 9.0, 6.0, PI], [Vector3(-220, 0, -20), 8.0, 6.0, PI * 0.5],
	[Vector3(-200, 0, -18), 9.0, 7.0, 0.0], [Vector3(-206, 0, 56), 9.0, 7.0, PI * 0.5]]


## The x of a grid line of the army's map (68 is the troop's start, 73 the end).
static func at_easting(e: float) -> float:
	return (e - 70.0) * EASTING


## The reserve's tanks: [place, yaw].
static func coil() -> Array:
	var out := []
	for i: int in COIL:
		var a := TAU * (float(i) + 0.5) / COIL
		var dir := Vector3(cos(a), 0, sin(a))
		out.append([RESERVE + dir * COIL_R, Defs.yaw_of(dir)])
	return out


## The lie of the land (metres), before it's cut into the height grid: long low
## dunes, the two rises, and a horseshoe of spoil bulldozed up round the front
## of every dug-in vehicle.
static func height(x: float, z: float, dunes: FastNoiseLite, dug: Array) -> float:
	# (the rises bend a little and sag to the flanks, as real ones do)
	var bend := 14.0 * sin(z * 0.011 + 0.6)
	var fade := 1.0 - smoothstep(230.0, 470.0, absf(z)) * 0.55
	var h := 1.6 + 1.5 * dunes.get_noise_2d(x, z * 0.7) + 0.35 * dunes.get_noise_2d(x * 5.0, z * 5.0)
	h += RIDGE_HIGH * fade * _swell(x - RIDGE_X - bend, 125.0, 66.0)
	h += RISE_HIGH * fade * _swell(x - RISE_X + bend * 0.7, 80.0, 62.0)
	# higher dunes round the edge of the battlefield, so the sand closes it in
	var out := maxf(absf(x) - 440.0, absf(z) - 250.0)
	h += clampf(out / 160.0, 0.0, 1.0) * (4.0 + 5.0 * absf(dunes.get_noise_2d(x * 0.6 + 900.0, z * 0.6)))
	# level under the village
	var v := Vector2(x - VILLAGE.x, z - VILLAGE.z).length()
	h = lerpf(1.6, h, smoothstep(58.0, 96.0, v))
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


## A rounded swell of height 1 at 0, running out `west` metres one way and
## `east` the other.
static func _swell(d: float, west: float, east: float) -> float:
	var t := clampf(absf(d) / (west if d < 0.0 else east), 0.0, 1.0)
	return 0.5 + 0.5 * cos(t * PI)


## Every vehicle that's dug in: [place, the way it faces].
static func scrapes() -> Array:
	var out := []
	for z: float in LINE_Z:
		out.append([Vector3(LINE_X, 0, z), Vector3.LEFT])
	for e: Array in SECOND:
		out.append([e[1], Vector3.LEFT])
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
		mg._house(h[0], float(h[1]), float(h[2]), float(h[3]), 1.0, true, 0.0, [], false, {"flat": true})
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


## What little lies about on the open sand: stones, dry scrub, and the wrecks
## the air war left along the road.
static func _dress(mg: MapGen) -> void:
	var w := mg.world
	for p: Array in [[Vector3(-128, 0, 36), 0.7, 1], [Vector3(66, 0, 82), 2.3, 0], [Vector3(226, 0, 74), 1.2, 1]]:
		mg._try("wreck", p[0], float(p[1]), -1, {"variant": int(p[2])})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7373
	var decor := []
	var clumps := FastNoiseLite.new()
	clumps.seed = 74
	clumps.frequency = 0.02
	for i: int in 5200:
		var p := Vector3(rng.randf_range(-500.0, 500.0), 0, rng.randf_range(-330.0, 330.0))
		var patch := clumps.get_noise_2d(p.x, p.z)
		if rng.randf() > smoothstep(-0.1, 0.55, patch) * 0.6 + 0.03 or _on_road(p, 5.0) or not mg._is_free(p, Vector2(0.4, 0.4), 0.0, 1.2, true, 1.0):
			continue
		p.y = w.terrain.landform.height(p) - 0.06
		var stone := rng.randf() < 0.35
		decor.append(["desert_stones" if stone else "desert_scrub", p, rng.randf() * TAU, rng.randf_range(0.35, 0.9) if stone else rng.randf_range(0.5, 1.0)])
	w.set_decor(decor, Rect2())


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
