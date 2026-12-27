class_name TrenchMap
extends RefCounted
## The ground of Trench Assault: a defence in depth laid out on the small
## arena. Flat, dry steppe cut up by shelling, with five positions dug in
## one behind another between two dirt tracks: a windbreak shot to matchwood,
## the first trench, a farm in ruins, the main line and the command post. The
## attack comes from the south (+z), out of a jump-off trench of its own.
##
## The trenches are laid the way they're dug there: bays stepped back and forth
## so that nobody can fire along one, a support line behind the front, and
## communication trenches from each position to the next, so men come up and
## fall back below ground. Wire and hedgehogs stand out in front of them, nets
## over the guns, and burnt-out vehicles where the last attack stopped.
##
## Everything here is worked out from constants and the battle's seed, by the
## host and by every player's own game alike. The host sends the structures and
## the kinds of ground; it doesn't send shell holes, so each game digs the same
## ones for itself (dig, scar).

const EAST := Vector3(1, 0, 0)
const WEST := Vector3(-1, 0, 0)
const SOUTH := Vector3(0, 0, 1)  # where the attack comes from
const NORTH := Vector3(0, 0, -1)
const BAY := 6.0  # a bay of trench (TrenchNet.layout's segment)

## Stretches of trench: [team, from, heading, bays, stepped]. An odd number of
## bays ends in line with where it began, so the next can carry straight on.
const RUNS := [
	# the attackers' jump-off trench, and the way up to it
	[0, Vector3(-42, 0, 166), EAST, 7, true], [0, Vector3(0, 0, 166), EAST, 7, true],
	[0, Vector3(-24, 0, 166), SOUTH, 5, true], [0, Vector3(24, 0, 166), SOUTH, 5, true],
	# A: the windbreak
	[1, Vector3(-36, 0, 98), EAST, 5, true], [1, Vector3(-6, 0, 98), EAST, 5, true],
	[1, Vector3(24, 0, 98), Vector3(1, 0, -1), 3, true], [1, Vector3(-36, 0, 98), Vector3(-1, 0, -1), 3, true],
	[1, Vector3(-6, 0, 98), NORTH, 11, true], [1, Vector3(24, 0, 98), NORTH, 11, true],
	# B: the first trench, front and support
	[1, Vector3(-42, 0, 32), EAST, 7, true], [1, Vector3(0, 0, 32), EAST, 7, true],
	[1, Vector3(42, 0, 32), Vector3(1, 0, -1), 3, true], [1, Vector3(-42, 0, 32), Vector3(-1, 0, -1), 3, true],
	[1, Vector3(-30, 0, 14), EAST, 5, true], [1, Vector3(0, 0, 14), EAST, 5, true],
	[1, Vector3(-24, 0, 32), NORTH, 3, false], [1, Vector3(24, 0, 32), NORTH, 3, false],
	[1, Vector3(0, 0, 14), NORTH, 8, true],
	# C: the farm
	[1, Vector3(-30, 0, -34), EAST, 5, true], [1, Vector3(0, 0, -34), EAST, 5, true],
	[1, Vector3(0, 0, -34), NORTH, 12, true],
	# D: the main line
	[1, Vector3(-42, 0, -106), EAST, 7, true], [1, Vector3(0, 0, -106), EAST, 7, true],
	[1, Vector3(42, 0, -106), Vector3(1, 0, -1), 3, true], [1, Vector3(-42, 0, -106), Vector3(-1, 0, -1), 3, true],
	[1, Vector3(-30, 0, -124), EAST, 5, true], [1, Vector3(0, 0, -124), EAST, 5, true],
	[1, Vector3(-24, 0, -106), NORTH, 3, false], [1, Vector3(24, 0, -106), NORTH, 3, false],
	[1, Vector3(0, 0, -124), NORTH, 9, true],
	# E: the command post, dug in all round
	[1, Vector3(-30, 0, -178), EAST, 5, true], [1, Vector3(0, 0, -178), EAST, 5, true],
	[1, Vector3(-30, 0, -178), NORTH, 4, false], [1, Vector3(30, 0, -178), NORTH, 4, false],
	[1, Vector3(-30, 0, -202), EAST, 5, true], [1, Vector3(0, 0, -202), EAST, 5, true],
]

## The positions, in the order they fall. `at` and `r`: the ground to take;
## `posts`: where its men stand to, along the front; `rear`: where men come up
## to it; `guns`: machine guns dug into a bay of its front, by [from, bay];
## `works`: what else stands there ([kind, where, heading, what's particular]).
const POINTS := [
	{"name": "Windbreak", "at": Vector3(-6, 0, 98), "r": 26.0,
		"posts": [Vector3(-26, 0, 98), Vector3(8, 0, 98), Vector3(-46, 0, 88), Vector3(33, 0, 89), Vector3(-10, 0, 98)],
		"rear": [Vector3(-6, 0, 80), Vector3(24, 0, 80)],
		"guns": [[Vector3(-36, 0, 98), 3], [Vector3(-6, 0, 98), 3]],
		"works": [
			["ammo_cache", Vector3(-16, 0, 89), PI, {}], ["camo_net", Vector3(-16, 0, 88), PI, {}],
			["crates", Vector3(4, 0, 90), 0.4, {}], ["sandbags", Vector3(12, 0, 90), 0.1, {}]]},
	{"name": "First Trench", "at": Vector3(0, 0, 27), "r": 27.0,
		"posts": [Vector3(-30, 0, 32), Vector3(12, 0, 32), Vector3(-9, 0, 32), Vector3(33, 0, 32), Vector3(-15, 0, 14)],
		"rear": [Vector3(-15, 0, 14), Vector3(15, 0, 14)],
		"guns": [[Vector3(-42, 0, 32), 1], [Vector3(0, 0, 32), 5]],
		"works": [
			["hmg_nest", Vector3(13, 0, 24), PI, {}], ["bunker", Vector3(-12, 0, 23), PI, {}],
			["mortar_pit", Vector3(-40, 0, 12), PI, {}], ["camo_net", Vector3(-40, 0, 12), 0.2, {}],
			["ammo_cache", Vector3(14, 0, 5), PI, {}], ["camo_net", Vector3(14, 0, 5), 0.1, {}],
			["crates", Vector3(-15, 0, 6), 0.7, {}], ["crates", Vector3(34, 0, 22), 1.4, {"variant": 1}],
			["sandbags", Vector3(38, 0, 16), -0.4, {}]]},
	{"name": "Ruined Farm", "at": Vector3(0, 0, -44), "r": 27.0,
		"posts": [Vector3(-21, 0, -34), Vector3(15, 0, -34), Vector3(-6, 0, -34), Vector3(27, 0, -36), Vector3(3, 0, -58)],
		"rear": [Vector3(0, 0, -70), Vector3(3, 0, -76)],
		"guns": [[Vector3(-30, 0, -34), 1], [Vector3(0, 0, -34), 3]],
		"works": [
			["hmg_nest", Vector3(-10, 0, -44), PI, {}], ["barricade", Vector3(-38, 0, -34), 0.2, {}],
			["barricade", Vector3(38, 0, -33), -0.15, {}], ["ammo_cache", Vector3(12, 0, -62), PI, {}],
			["at_post", Vector3(11, 0, -44), PI, {}], ["crates", Vector3(-12, 0, -64), 0.3, {}]]},
	{"name": "Main Line", "at": Vector3(0, 0, -111), "r": 27.0,
		"posts": [Vector3(-30, 0, -106), Vector3(12, 0, -106), Vector3(-9, 0, -106), Vector3(33, 0, -106), Vector3(15, 0, -124)],
		"rear": [Vector3(-15, 0, -124), Vector3(15, 0, -124)],
		"guns": [[Vector3(-42, 0, -106), 1], [Vector3(0, 0, -106), 5], [Vector3(-42, 0, -106), 5]],
		"works": [
			["hmg_nest", Vector3(13, 0, -114), PI, {}], ["bunker", Vector3(-12, 0, -115), PI, {}],
			["bunker", Vector3(38, 0, -117), PI, {}], ["at_post", Vector3(-37, 0, -115), PI, {}],
			["mortar_pit", Vector3(40, 0, -130), PI, {}], ["camo_net", Vector3(40, 0, -130), -0.15, {}],
			["mortar_pit", Vector3(-40, 0, -131), PI, {}], ["camo_net", Vector3(-40, 0, -131), 0.25, {}],
			["ammo_cache", Vector3(-14, 0, -133), PI, {}], ["camo_net", Vector3(-14, 0, -133), 0.0, {}],
			["crates", Vector3(16, 0, -132), 0.5, {}]]},
	{"name": "Command Post", "at": Vector3(0, 0, -186), "r": 27.0,
		"posts": [Vector3(-21, 0, -178), Vector3(15, 0, -178), Vector3(-6, 0, -178), Vector3(27, 0, -178), Vector3(9, 0, -202)],
		"rear": [Vector3(-15, 0, -202), Vector3(15, 0, -202)],
		"guns": [[Vector3(-30, 0, -178), 1], [Vector3(0, 0, -178), 3]],
		"works": [
			["bunker", Vector3(-15, 0, -189), PI, {}], ["bunker", Vector3(15, 0, -189), PI, {}],
			["hmg_nest", Vector3(0, 0, -186), PI, {}], ["watchtower", Vector3(38, 0, -200), PI, {}],
			["ammo_cache", Vector3(-20, 0, -196), PI, {}], ["camo_net", Vector3(-20, 0, -196), 0.1, {}],
			["camo_net", Vector3(15, 0, -188), 0.0, {}], ["at_post", Vector3(-38, 0, -186), PI, {}],
			["camo_net", Vector3(44, 0, -192), 0.3, {}], ["crates", Vector3(8, 0, -196), 0.2, {}]]},
]
## Where the attackers start: their jump-off trench, and what stands round it.
const JUMP_OFF := {"posts": [Vector3(-30, 0, 166), Vector3(12, 0, 166), Vector3(-9, 0, 166), Vector3(33, 0, 166)],
	"rear": [Vector3(-24, 0, 184), Vector3(24, 0, 184)],
	"works": [
		["ammo_cache", Vector3(-8, 0, 176), 0.0, {}], ["camo_net", Vector3(-8, 0, 177), 0.0, {}],
		["mortar_pit", Vector3(10, 0, 182), 0.0, {}], ["camo_net", Vector3(10, 0, 182), 0.15, {}],
		["crates", Vector3(-14, 0, 184), 0.4, {}], ["sandbags", Vector3(38, 0, 176), 0.3, {}],
		["hesco", Vector3(-46, 0, 176), 0.0, {}], ["hesco", Vector3(-41.4, 0, 176), 0.0, {}]]}

## Rows of wire: [z, from x, to x]; the gaps the attackers are to find in them.
const WIRE := [[122.0, -50.0, 46.0], [127.0, -46.0, 50.0], [56.0, -58.0, 58.0], [61.0, -54.0, 54.0],
	[-80.0, -60.0, 60.0], [-75.0, -56.0, 56.0], [-85.0, -48.0, 48.0], [-154.0, -44.0, 44.0]]
const WIRE_GAPS := [-28.0, 13.0, 40.0]
const HEDGEHOGS := [[68.0, -62.0, 62.0, 9.0], [-68.0, -66.0, 66.0, 8.0], [-148.0, -58.0, 58.0, 11.0]]  # [z, from, to, apart]
const MINES := [Vector3(-52, 0, 74), Vector3(52, 0, 72), Vector3(-46, 0, -92), Vector3(48, 0, -92), Vector3(-66, 0, -66), Vector3(68, 0, -64)]
## The farm: [where, heading, wide, deep, how likely a wall is down, a barn].
const HOUSES := [
	[Vector3(-27, 0, -51), 0.0, 9.0, 7.0, 1.0, false], [Vector3(25, 0, -52), PI * 0.5, 8.0, 6.0, 0.8, false],
	[Vector3(-46, 0, -46), PI * 0.5, 8.0, 6.0, 1.0, false], [Vector3(46, 0, -48), 0.0, 8.0, 6.0, 1.0, false],
	[Vector3(-30, 0, -70), 0.0, 11.0, 7.0, 0.8, true], [Vector3(28, 0, -70), PI * 0.5, 8.0, 6.0, 1.0, false],
	[Vector3(-58, 0, 208), 0.0, 8.0, 6.0, 0.6, false]]
## What the last attack left: [what it was, where, heading].
const WRECKS := [["tank", Vector3(-52, 0, 138), 0.5], ["ifv", Vector3(36, 0, 134), -0.3], ["btr", Vector3(-34, 0, 66), 2.6],
	["ifv", Vector3(56, 0, 78), 0.9], ["tank", Vector3(62, 0, 2), -0.5], ["old_tank", Vector3(-56, 0, -8), 2.9],
	["btr", Vector3(-16, 0, -92), 1.7], ["old_tank", Vector3(58, 0, -146), 2.2], ["humvee", Vector3(-70, 0, 60), 0.2]]
## The dirt tracks either side of it all: the only ground a vehicle can hurry on.
const TRACKS := [
	[Vector3(-86, 0, 254), Vector3(-82, 0, 170), Vector3(-90, 0, 90), Vector3(-84, 0, 10), Vector3(-90, 0, -70), Vector3(-82, 0, -150), Vector3(-60, 0, -214), Vector3(-30, 0, -236)],
	[Vector3(86, 0, 254), Vector3(84, 0, 170), Vector3(92, 0, 90), Vector3(84, 0, 10), Vector3(92, 0, -70), Vector3(84, 0, -150), Vector3(62, 0, -214), Vector3(30, 0, -236)],
]
## The windbreaks: planted rows of trees along the edges of the fields, two
## trees deep with thinner stuff between: [from, to].
const WINDBREAKS := [
	[Vector3(-74, 0, 105), Vector3(74, 0, 106)], [Vector3(-60, 0, 90), Vector3(-16, 0, 88)], [Vector3(30, 0, 88), Vector3(72, 0, 92)],
	[Vector3(-112, 0, 230), Vector3(-114, 0, 40)], [Vector3(114, 0, 230), Vector3(112, 0, 30)],
	[Vector3(-114, 0, 10), Vector3(-112, 0, -210)], [Vector3(113, 0, 0), Vector3(114, 0, -210)],
	[Vector3(-72, 0, -146), Vector3(-36, 0, -150)], [Vector3(-44, 0, -216), Vector3(46, 0, -214)],
	[Vector3(-210, 0, 60), Vector3(-126, 0, 58)], [Vector3(126, 0, -40), Vector3(216, 0, -44)]]

## Where vehicles have come across the open to the line and back, each a pair of
## ruts through the mud, clear of the trenches: ammunition and wounded to the rear of a position, the
## last attack's armour as far as it got.
const RUTS := [
	[Vector3(-83, 0, 176), Vector3(-66, 0, 158), Vector3(-56, 0, 144), Vector3(-44, 0, 134), Vector3(-28, 0, 131), Vector3(-12, 0, 118)],
	[Vector3(84, 0, 172), Vector3(62, 0, 150), Vector3(40, 0, 136), Vector3(22, 0, 133), Vector3(8, 0, 116)],
	[Vector3(-90, 0, 84), Vector3(-64, 0, 76), Vector3(-42, 0, 66), Vector3(-26, 0, 58), Vector3(-15, 0, 44)],
	[Vector3(91, 0, 84), Vector3(66, 0, 80), Vector3(50, 0, 70), Vector3(39, 0, 60), Vector3(33, 0, 46)],
	[Vector3(-84, 0, 14), Vector3(-66, 0, 2), Vector3(-48, 0, -1), Vector3(-28, 0, -6), Vector3(-10, 0, -14)],
	[Vector3(84, 0, 12), Vector3(66, 0, -6), Vector3(46, 0, -3), Vector3(28, 0, -8), Vector3(13, 0, -18)],
	[Vector3(-88, 0, -58), Vector3(-60, 0, -58), Vector3(-38, 0, -60), Vector3(-14, 0, -56), Vector3(-7, 0, -58)],
	[Vector3(91, 0, -60), Vector3(62, 0, -58), Vector3(38, 0, -60), Vector3(16, 0, -54), Vector3(8, 0, -50)],
	[Vector3(-83, 0, -142), Vector3(-60, 0, -138), Vector3(-34, 0, -141), Vector3(-10, 0, -139)],
	[Vector3(85, 0, -142), Vector3(60, 0, -138), Vector3(32, 0, -139), Vector3(14, 0, -140)],
	[Vector3(-60, 0, -212), Vector3(-36, 0, -196), Vector3(-34, 0, -184)], [Vector3(62, 0, -212), Vector3(38, 0, -208), Vector3(35, 0, -190)],
]

const BASE_S := Vector3(0, 0, 226)  # the attackers' base
const BASE_N := Vector3(0, 0, -232)  # and the defenders'
const HOLES := 860  # shell holes tried for (some fall where none may be)


## Every segment of trench: [team, where, heading, length].
static func segments() -> Array:
	var out := []
	for run: Array in RUNS:
		var a: Vector3 = run[1]
		var dir: Vector3 = (run[2] as Vector3).normalized()
		for it: Array in TrenchNet.layout(a, a + dir * BAY * int(run[3]), bool(run[4])):
			out.append([int(run[0]), it[0], float(it[1]), float(it[2])])
	return out


## The middle of a front's bay number `i` counted from `from` (stepped forward
## when it's odd: TrenchNet.layout).
static func bay(from: Vector3, i: int) -> Vector3:
	return from + EAST * BAY * (i + 0.5) + SOUTH * (TrenchNet.JOG if i % 2 == 1 else 0.0)


# --- laying it (the host) ---------------------------------------------------------------

static func lay(mg: MapGen) -> void:
	var w := mg.world
	var r := w.rules
	var h := MapDims.HALF
	r.depots = [mg._spawn("depot", Vector3(0, 0, h - 10.0), 0.0, 0), mg._spawn("depot", Vector3(0, 0, -(h - 10.0)), PI, 1)]
	for team: int in 2:
		var fob := mg._spawn("fob", BASE_S if team == 0 else BASE_N, 0.0 if team == 0 else PI, team,
			{"sname": "Rally" if team == 0 else "Depot", "supply": 0.0})
		r.register_start_fob(fob)
		fob.seen_mask = 3
		(r.depots[team] as Structure).seen_mask = 3
	var segs := segments()
	for sg: Array in segs:
		mg._spawn("trench", sg[1], float(sg[2]), int(sg[0]), {"size": Vector3(float(sg[3]), 3.0, 3.2)})
	var tracks := []
	for t: Array in TRACKS:
		tracks.append(mg._smooth(t))
	w.roads[2] = tracks
	w._rebuild_roads()
	for p: Dictionary in POINTS:
		_furnish(mg, p, 1)
		for g: Array in p.guns:
			mg._spawn("mg_nest", bay(g[0], int(g[1])), PI, 1, {"variant": 1})
	_furnish(mg, JUMP_OFF, 0)
	for hs: Array in HOUSES:
		mg._house(hs[0], float(hs[2]), float(hs[3]), float(hs[1]), 1.0, false, float(hs[4]), [], bool(hs[5]))
	w.key_points.append({"pos": Vector3(0, 0, -52), "kind": "village"})
	for wr: Array in WRECKS:
		mg._try("wreck", wr[1], float(wr[2]), -1, {"vk": String(wr[0])})
	_obstacles(mg, segs)
	_trees(mg, segs)
	# the spoil and the feet of a winter: the ground along a trench is mud
	for sg: Array in segs:
		w.terrain.paint_box(sg[1], Vector2(float(sg[3]) * 0.5 + 2.4, 3.0), float(sg[2]), TerrainMap.MUD)
	dig(w)
	r.rebuild_network(0)
	r.rebuild_network(1)
	w.terrain.tick(1 << 30)  # (its men stand to in it at once, so its cover is worked out now)
	w.set_decor(_litter(w, segs), Rect2())


static func _furnish(mg: MapGen, p: Dictionary, team: int) -> void:
	for wk: Array in p.works:
		var kind := String(wk[0])
		mg._spawn(kind, wk[1], float(wk[2]), -1 if kind == "crates" else team, wk[3])


## Wire in broken rows, hedgehogs and mines, clear of the trenches.
static func _obstacles(mg: MapGen, segs: Array) -> void:
	for row: Array in WIRE:
		var x := float(row[1])
		while x <= float(row[2]):
			var p := Vector3(x, 0, float(row[0]) + mg.rng.randf_range(-0.7, 0.7))
			var gap := false
			for g: float in WIRE_GAPS:
				gap = gap or absf(x - g) < 4.0
			if not gap and mg.rng.randf() < 0.9 and _off_trench(p, segs) > 3.4:
				mg._try("wire", p, mg.rng.randf_range(-0.14, 0.14), 1)
			x += 5.3
	for row: Array in HEDGEHOGS:
		var x := float(row[1])
		while x <= float(row[2]):
			var p := Vector3(x + mg.rng.randf_range(-1.5, 1.5), 0, float(row[0]) + mg.rng.randf_range(-2.0, 2.0))
			if _off_trench(p, segs) > 3.0:
				mg._try("tank_trap", p, mg.rng.randf_range(0.0, TAU), 1)
			x += float(row[3])
	for m: Vector3 in MINES:
		mg._try("mines", m, 0.0, 1)


static func _trees(mg: MapGen, segs: Array) -> void:
	for wb: Array in WINDBREAKS:
		var a: Vector3 = wb[0]
		var b: Vector3 = wb[1]
		var along := (b - a).normalized()
		var across := along.cross(Vector3.UP)
		var n := int(a.distance_to(b) / 3.6)
		for i: int in n:
			for row: int in 2:
				if mg.rng.randf() < 0.2:
					continue
				var p := a + along * (i * 3.6 + row * 1.8 + mg.rng.randf_range(-0.8, 0.8)) + across * (row * 3.4 + mg.rng.randf_range(-0.6, 0.6))
				# (shot to pieces and out of leaf, TreeModels' 32 and 16; with 4 full grown, without it a young one)
				var variant := 52 if mg.rng.randf() < 0.8 else 48
				if _off_trench(p, segs) > 2.4:
					mg._try("tree", p, mg.rng.randf_range(0.0, TAU), -1, {"variant": variant})


## The dugouts, funk holes and shelves cut into the back of the longer bays
## (TrenchNet.recess_of), each as a short trench of its own, as segments()
## gives them: they open the bank up well behind the line's own edge.
static func _recesses(w: World) -> Array:
	var out := []
	for st: Structure in w.structures:
		if st.skind != StructureKind.TRENCH or not TrenchNet.has_recess(st):
			continue
		var ends := TrenchNet.recess_of(st)
		var a: Vector3 = ends[0]
		var b: Vector3 = ends[1]
		out.append([st.team, (a + b) * 0.5, atan2(a.z - b.z, b.x - a.x), a.distance_to(b)])
	return out


## How far `p` is outside the edge of the nearest cut, less than nothing in it.
static func _to_cut(p: Vector3, segs: Array) -> float:
	var best := 1e9
	for sg: Array in segs:
		var c: Vector3 = sg[1]
		var ax := Basis(Vector3.UP, float(sg[2])) * Vector3.RIGHT * float(sg[3]) * 0.5
		best = minf(best, TrenchNet.sd_seg(c - ax, c + ax, p))
	return best


## Whether a clod `r` in radius, laid `off` metres back from its own trench's
## edge, rests on that trench's bank: not out over the cut, nor round a corner
## where another trench (its edge `clear` metres off) has taken the bank away.
static func _lies_on_bank(clear: float, off: float, r: float) -> bool:
	return clear > 0.05 + r * 1.4 and clear > off - 0.1


## How far `p` is from the middle of the nearest trench.
static func _off_trench(p: Vector3, segs: Array) -> float:
	var best := 1e9
	for sg: Array in segs:
		var c: Vector3 = sg[1]
		if absf(c.x - p.x) > 14.0 or absf(c.z - p.z) > 14.0:
			continue
		var ax := Basis(Vector3.UP, float(sg[2])) * Vector3.RIGHT * float(sg[3]) * 0.5
		best = minf(best, Defs.flat(p - Geometry3D.get_closest_point_to_segment(p, c - ax, c + ax)).length())
	return best


# --- what lies about -------------------------------------------------------------------------

## What's laid along a trench's banks, as often as it's named here, and out on
## the ground behind it (Decor's kinds).
const ON_THE_BANK := ["front_rubbish", "front_rubbish", "front_rubbish", "front_planks", "front_planks", "front_sacks", "front_sacks", "front_boxes", "front_tubes",
	"front_tubes", "front_sheet", "front_tools", "front_logs", "front_brush"]
const BEHIND := ["front_boxes", "front_logs", "front_planks", "front_rubbish", "front_brush", "front_sheet", "front_tubes"]
const CLODS := 15  # to a bank of a bay
const COVERS_APART := 13.0  # nets and roofs over the trench


## The litter of a line held for months (Decor's entries): clods and stores
## along the banks, nets and tarpaulins over some bays and logs and earth over
## others, stumps and the tops of trees along the windbreaks.
static func _litter(w: World, segs: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w.settings.get("seed", 0)) * 6151 + 17
	var out := []
	var drop := func(kind: String, p: Vector3, yaw: float, ex: Variant = null, up := 0.0) -> void:
		out.append([kind, Vector3(p.x, w.terrain.landform.height(p) + up, p.z), yaw, ex])
	var hollows := {}  # 8 m cell -> the shell holes in it
	for c: Vector3 in holes(int(w.settings.get("seed", 0))):
		var cell := Vector2i(floori(c.x / 8.0), floori(c.z / 8.0))
		if not hollows.has(cell):
			hollows[cell] = []
		(hollows[cell] as Array).append(c)
	var dug := segs + _recesses(w)
	var covers: Array[Vector3] = []
	var busy: Array[Vector3] = []  # works, houses and wrecks: nothing's dropped inside one
	for p: Dictionary in POINTS + [JUMP_OFF]:
		for wk: Array in p.works:
			busy.append(wk[1])
		for g: Array in p.get("guns", []):
			covers.append(bay(g[0], int(g[1])))
	for hs: Array in HOUSES:
		busy.append(hs[0])
	for wr: Array in WRECKS:
		busy.append(wr[1])
	covers.append_array(busy)
	var free := func(p: Vector3, near: Array, room: float) -> bool:
		if _off_trench(p, near) < TrenchNet.HALF_W + room or _in_hole(p, hollows):
			return false
		return busy.all(func(b: Vector3) -> bool: return Defs.flat(b - p).length() > 4.2)
	for sg: Array in segs:
		var at: Vector3 = sg[1]
		var turn := Basis(Vector3.UP, float(sg[2]))
		var half := float(sg[3]) * 0.5
		var near := dug.filter(func(other: Array) -> bool: return Defs.flat((other[1] as Vector3) - at).length() < 11.0)
		var front := signf((turn.inverse() * (SOUTH if int(sg[0]) == 1 else NORTH)).z)
		var spots := PackedVector3Array()
		for side: float in [-1.0, 1.0]:
			for i: int in roundi(CLODS * half / 3.0):
				# (clear of the sandbags along the front)
				var off := 0.02 + 1.9 * pow(rng.randf(), 1.6) if side != front else rng.randf_range(0.75, 1.9)
				var local := Vector3(rng.randf_range(-half, half), 0, side * (TrenchNet.HALF_W + off))
				var p := at + turn * local
				var r := rng.randf_range(0.05, 0.13) if rng.randf() < 0.75 else rng.randf_range(0.13, 0.24)
				if not _lies_on_bank(_to_cut(p, near), off, r):
					continue
				var edge := at + turn * Vector3(local.x, 0, side * TrenchNet.HALF_W)
				local.y = TrenchNet.spoil_height(edge, off) + w.terrain.landform.height(p) - w.terrain.landform.height(at)
				spots.append(local)
				spots.append(Vector3(r, 0, 0))
		if not spots.is_empty():
			drop.call("front_clods", at, float(sg[2]), spots)
		if half < 2.0:
			continue
		for i: int in rng.randi_range(1, 3):
			var side := -front if rng.randf() < 0.7 else front
			var off := rng.randf_range(0.75, 2.6)
			var x := rng.randf_range(-half, half)
			var p := at + turn * Vector3(x, 0, side * (TrenchNet.HALF_W + off))
			if free.call(p, near, 0.6):
				var up := TrenchNet.spoil_height(at + turn * Vector3(x, 0, side * TrenchNet.HALF_W), off)
				drop.call(ON_THE_BANK[rng.randi() % ON_THE_BANK.size()], p, float(sg[2]) + rng.randf_range(-0.6, 0.6), null, up - 0.03)
		if rng.randf() < 0.3:
			var p := at + turn * Vector3(rng.randf_range(-half, half), 0, -front * rng.randf_range(4.5, 9.0))
			if free.call(p, near, 1.6):
				drop.call(BEHIND[rng.randi() % BEHIND.size()], p, rng.randf() * TAU)
		if rng.randf() < 0.22 and covers.all(func(c: Vector3) -> bool: return Defs.flat(c - at).length() > COVERS_APART * 0.6):
			covers.append(at)
			covers.append(at)
			# men fight from the front, so what's roofed solid is the way up to it
			var to_front := absf((turn * Vector3.RIGHT).z) > 0.8
			if to_front:
				drop.call("front_roof" if rng.randf() < 0.75 else "front_tarp", at, float(sg[2]), rng.randf_range(2.0, 2.8))
			else:
				drop.call("front_net" if rng.randf() < 0.75 else "front_tarp", at, float(sg[2]))
	for wb: Array in WINDBREAKS:
		var a: Vector3 = wb[0]
		var b: Vector3 = wb[1]
		var along := (b - a).normalized()
		var across := along.cross(Vector3.UP)
		var x := 0.0
		while x < a.distance_to(b):
			x += rng.randf_range(0.22, 0.6)
			var p := a + along * x + across * rng.randf_range(-3.2, 6.4)
			if _off_trench(p, segs) < 2.6 or _off_track(p) < 3.5 or _in_hole(p, hollows):
				continue
			# scrub closes the strip from end to end, but for gaps torn in it; the
			# young trees stand up out of it, and what's come down lies about in it
			var thin := sin(x * 0.23 + a.x) + sin(x * 0.61 + a.z) < -1.0
			var u := rng.randf()
			if u < 0.55:
				if not thin:
					drop.call("front_scrub", p, rng.randf() * TAU, rng.randf_range(1.1, 2.4))
			elif u < 0.8:
				drop.call("front_pole", p, rng.randf() * TAU, rng.randf_range(4.0, 8.5))
			elif u < 0.86:
				drop.call("front_stump", p, rng.randf() * TAU, rng.randf_range(0.5, 1.4) if rng.randf() < 0.5 else rng.randf_range(1.5, 3.6))
			elif u < 0.94:
				drop.call("front_fallen", p, rng.randf() * TAU, rng.randf_range(3.2, 6.0))
			else:
				drop.call("front_brush", p, rng.randf() * TAU)
	return out


static func _in_hole(p: Vector3, hollows: Dictionary) -> bool:
	for z: int in range(-1, 2):
		for x: int in range(-1, 2):
			for c: Vector3 in hollows.get(Vector2i(floori(p.x / 8.0) + x, floori(p.z / 8.0) + z), []):
				if Vector2(p.x - c.x, p.z - c.z).length() < 0.8 + 0.8 * c.y:  # (TerrainMap._stamp_crater's hole)
					return true
	return false


# --- the shelling before it (every game for itself) ------------------------------------------

## The shell holes: where, with the shell's size in y. The same from the same
## seed in every game. Thickest in front of the trenches, where the fire was
## aimed; none in a trench, under a work or on a track.
static func holes(battle_seed: int) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = battle_seed * 7919 + 41
	var segs := segments()
	var works := []  # [where, how far round it is kept clear]
	for p: Dictionary in POINTS + [JUMP_OFF]:
		for wk: Array in p.works:
			works.append([wk[1], 4.4])
	for hs: Array in HOUSES:
		works.append([hs[0], 8.0])
	for wr: Array in WRECKS:
		works.append([wr[1], 4.0])
	var out := PackedVector3Array()
	for i: int in HOLES:
		var p := Vector3(rng.randf_range(-118.0, 118.0), 0, rng.randf_range(-206.0, 200.0))
		if rng.randf() < 0.62:
			var at: Vector3 = (POINTS[rng.randi() % POINTS.size()] as Dictionary).at
			p = Vector3(clampf(rng.randfn(0.0, 34.0), -80.0, 80.0), 0, at.z + rng.randfn(24.0, 15.0))
		var u := rng.randf()
		var size := rng.randf_range(0.6, 1.1) if u < 0.5 else (rng.randf_range(1.1, 1.9) if u < 0.86 else rng.randf_range(2.0, 3.2))
		var rad := 0.6 + 0.8 * size  # (TerrainMap._stamp_crater's hole)
		if _off_trench(p, segs) < rad * 1.5 + 1.3 or _off_track(p) < rad + 3.2:
			continue
		var clear := true
		for wk: Array in works:
			clear = clear and Defs.flat(p - (wk[0] as Vector3)).length() > float(wk[1]) + rad
		if clear:
			out.append(Vector3(p.x, size, p.z))
	return out


static func _off_track(p: Vector3) -> float:
	var best := 1e9
	for t: Array in TRACKS:
		for i: int in t.size() - 1:
			best = minf(best, Defs.flat(p - Geometry3D.get_closest_point_to_segment(p, t[i], t[i + 1])).length())
	return best


## Digs the holes into this game's ground.
static func dig(w: World) -> void:
	for c: Vector3 in holes(int(w.settings.get("seed", 0))):
		w.terrain.add_crater(Vector3(c.x, w.terrain.landform.height(c), c.z), c.y)


## The grass left standing in November: olive at the foot, the stems dull brown.
const DEAD_GRASS := {
	"base_col": Color(0.17, 0.16, 0.09),
	"mid_col": Color(0.29, 0.25, 0.15),
	"tip_col": Color(0.4, 0.34, 0.22),
	"dry_col": Color(0.44, 0.36, 0.24),
}


## Turns the ground over the way months of shelling do: black earth along the
## trenches and in the belt before each position, thinning out to dry grass,
## the holes' own earth and soot over it, and old rain standing in the holes.
static func scar(w: World) -> void:
	if w.atmo == null or w.atmo.grass == null:
		return
	var grass := w.atmo.grass
	var segs := segments()
	if grass.scar_img != null:
		_churn(w, segs)
	grass.wheel_tracks.clear()
	for r: Array in RUTS:
		grass.wheel_tracks.append(_curve(r))
	grass.shrubs_grow = false
	grass.request_rebuild(0.1)
	for k: String in DEAD_GRASS:
		grass.mat.set_shader_parameter(k, DEAD_GRASS[k])
	for c: Vector3 in holes(int(w.settings.get("seed", 0))):
		BattleScars.blast(grass, Vector3(c.x, 0, c.z), c.y)
	for sg: Array in segs:
		BattleScars.blast(grass, sg[1], 1.5, "frag")
	if w.atmo.ground_mat != null:
		w.atmo.ground_mat.set_shader_parameter("hole_water", 1.0)
		# late autumn: what grass is left is dead and rained on, brown rather than gold
		w.atmo.ground_mat.set_shader_parameter("land_straw", 0.75)
		w.atmo.ground_mat.set_shader_parameter("land_damp", -0.65)
	w.atmo.ground_lift = 1.6
	if w.atmo.trench_net != null:
		w.atmo.trench_net.set_fresh(1.0)
	if w.fx != null and w.fx.vfx != null:
		w.fx.vfx.ground_fires.sodden = true


## (scar) A track driven through `pts`, rounded at each.
static func _curve(pts: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in pts.size() - 1:
		for s: int in 5:
			out.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], s / 5.0))
	out.append(pts[-1])
	return out


## (scar) The churned belt, a texel a metre: how close each lies to a trench or
## to the beaten zone 10 to 45 m before a position, broken up by noise so the
## grass survives in tongues and islands.
static func _churn(w: World, segs: Array) -> void:
	var img := w.atmo.grass.scar_img
	var half := MapDims.HALF
	var noise := FastNoiseLite.new()
	noise.seed = int(w.settings.get("seed", 0))
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.055
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.62
	var near := PackedFloat32Array()  # 1 at a trench, 0 ten metres off
	const X0 := -110
	const X1 := 110
	const Z0 := -226
	const Z1 := 206
	const REACH := 11.0
	near.resize((X1 - X0) * (Z1 - Z0))
	for sg: Array in segs:
		var c: Vector3 = sg[1]
		var ax := Basis(Vector3.UP, float(sg[2])) * Vector3.RIGHT * float(sg[3]) * 0.5
		var r := ceili(REACH + float(sg[3]) * 0.5)
		for z: int in range(maxi(Z0, int(c.z) - r), mini(Z1, int(c.z) + r)):
			for x: int in range(maxi(X0, int(c.x) - r), mini(X1, int(c.x) + r)):
				var p := Vector3(x + 0.5, 0, z + 0.5)
				var d := Defs.flat(p - Geometry3D.get_closest_point_to_segment(p, c - ax, c + ax)).length()
				var i := (z - Z0) * (X1 - X0) + x - X0
				near[i] = maxf(near[i], 1.0 - d / REACH)
	# (what has been driven over is mud a couple of metres either side of the ruts)
	for r: Array in RUTS:
		for p: Vector3 in _curve(r):
			for z: int in range(maxi(Z0, int(p.z) - 5), mini(Z1, int(p.z) + 5)):
				for x: int in range(maxi(X0, int(p.x) - 5), mini(X1, int(p.x) + 5)):
					var i := (z - Z0) * (X1 - X0) + x - X0
					near[i] = maxf(near[i], 1.0 - Vector2(x + 0.5 - p.x, z + 0.5 - p.z).length() / 5.5)
	for z: int in range(Z0, Z1):
		# (how beaten the ground is this far before the nearest position to the north)
		var beaten := 0.0
		for pt: Dictionary in POINTS:
			var ahead: float = z - (pt.at as Vector3).z
			beaten = maxf(beaten, smoothstep(4.0, 16.0, ahead) * (1.0 - smoothstep(34.0, 52.0, ahead)))
		for x: int in range(X0, X1):
			var wide := 1.0 - smoothstep(38.0, 92.0, absf(x))
			var n := noise.get_noise_2d(x, z) * 1.5
			var earth := maxf(near[(z - Z0) * (X1 - X0) + x - X0] * 1.25, beaten * wide * 0.62 + wide * 0.12)
			earth = smoothstep(0.16, 0.95, earth + n * 0.75)
			if earth < 0.02:
				continue
			var ix := int(x + half)
			var iz := int(z + half)
			var cur := img.get_pixel(ix, iz)
			img.set_pixel(ix, iz, Color(cur.r, cur.g, maxf(cur.b, earth * 0.8), cur.a))
	w.atmo.grass.scar_changed(Rect2i(int(X0 + half), int(Z0 + half), X1 - X0, Z1 - Z0))
