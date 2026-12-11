class_name RipRap
extends RefCounted
## Rip rap: loose quarry stone dumped as armour where running water or the
## sea would eat a bank away. An engineer puts it where the scour is worst -
## the outside of a river's bends, where the current swings in hard against
## the bank; round a bridge's abutments, where the flow piles up against the
## deck's ends; the approaches of a ford, churned by every wheel that crosses;
## and the shore either side of a harbour's quay, where the waves break - from
## a couple of metres out under the water up the bank to above the flood line.
##
## Nothing here is sent over the network: every peer works the same patches
## out of the water's shapes (WaterMap: the rivers, the fords, the coast and
## the bridges, quays among them) and the same sums, so the stones lie in the
## same places everywhere. The ground they cover is rough going and gives a
## man lying among them a little cover (TerrainMap.RIPRAP); RipRapView draws
## the stones.

enum {BEND, FORD, ABUTMENT, HARBOUR}
## How far each kind of patch reaches up the bank and out under the water
## (metres from the waterline): a ford's approach is a short apron; by the
## harbour the beach itself gives way to a revetment, stone from the back of
## the sand out under the clear shallows.
const UP := [4.2, 3.4, 4.6, 9.0]
const DOWN := [2.2, 1.6, 2.0, 5.5]
## A river curving tighter than this (1 / its radius in metres) scours its
## outer bank: the bends that get armoured.
const BEND_CURVE := 1.0 / 105.0

var water: WaterMap
## The patches, each a disc of bank [centre, radius, kind]: where its stones
## may lie (the disc) and how far up the bank and out under the water (kind).
var centres := PackedVector3Array()
var radii := PackedFloat64Array()
var kinds := PackedByteArray()
# (what each patch needs to look at, worked out once: the patches that
# overlap it, itself among them, and the stretches of river near it)
var _near: Array[PackedInt32Array] = []
var _segs: Array[PackedInt32Array] = []
var _sa := PackedVector3Array()  # every river's every stretch: from,
var _sb := PackedVector3Array()  # to,
var _shw := PackedFloat64Array()  # and the river's half width


## Where the rip rap goes on `w`'s banks.
static func plan(w: WaterMap) -> RipRap:
	var rr := RipRap.new()
	rr.water = w
	rr._bends()
	rr._fords()
	rr._bridges()
	rr._index()
	return rr


func _index() -> void:
	for r: Variant in water.rivers:
		var pts: PackedVector3Array = r.pts
		for si in pts.size() - 1:
			_sa.append(pts[si])
			_sb.append(pts[si + 1])
			_shw.append(float(r.w) * 0.5)
	for i in centres.size():
		var c := centres[i]
		var r := radii[i]
		var near := PackedInt32Array()
		for j in centres.size():
			if Vector2(centres[j].x - c.x, centres[j].z - c.z).length() < r + radii[j]:
				near.append(j)
		_near.append(near)
		var segs := PackedInt32Array()
		for s in _sa.size():
			var reach_v := r + _shw[s] + 8.0  # (a spot in the disc, and the waterline within its reach)
			var a := _sa[s]
			var b := _sb[s]
			if c.x > minf(a.x, b.x) - reach_v and c.x < maxf(a.x, b.x) + reach_v and c.z > minf(a.z, b.z) - reach_v and c.z < maxf(a.z, b.z) + reach_v:
				segs.append(s)
		_segs.append(segs)


## The patch whose disc (x, z) lies in, or -1.
func patch_at(x: float, z: float) -> int:
	for i in centres.size():
		if Vector2(x - centres[i].x, z - centres[i].z).length() < radii[i]:
			return i
	return -1


func is_empty() -> bool:
	return centres.is_empty()


func _add(c: Vector3, r: float, kind: int) -> void:
	var h := MapDims.HALF
	if absf(c.x) > h + r or absf(c.z) > h + r:
		return
	centres.append(Vector3(c.x, 0.0, c.z))
	radii.append(r)
	kinds.append(kind)


## The outer bank of every tight bend: the river's points bend most where the
## turn from one to the next is sharpest, and the outer bank lies away from the
## middle of the turn.
func _bends() -> void:
	for r: Variant in water.rivers:
		var pts: PackedVector3Array = r.pts
		var hw: float = float(r.w) * 0.5
		for i in range(1, pts.size() - 1):
			var a := pts[i - 1]
			var p := pts[i]
			var b := pts[i + 1]
			var along := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
			# (the turn, as a second difference: it points into the bend)
			var turn := Vector3(a.x + b.x - 2.0 * p.x, 0.0, a.z + b.z - 2.0 * p.z)
			turn -= along * turn.dot(along)
			var step := (Vector2(p.x - a.x, p.z - a.z).length() + Vector2(b.x - p.x, b.z - p.z).length()) * 0.5
			var curve := turn.length() / maxf(step * step, 1.0)
			if curve < BEND_CURVE:
				continue
			var outer := -turn.normalized()
			# (the tighter the bend, the further along it the bank is armoured)
			_add(p + outer * hw, minf(7.0 + (curve - BEND_CURVE) * 600.0, 9.0), BEND)


## Both banks where a ford comes up out of the river.
func _fords() -> void:
	for f: Vector3 in water.fords:
		for r: Variant in water.rivers:
			var pts: PackedVector3Array = r.pts
			var hw: float = float(r.w) * 0.5
			var near := -1
			var best := INF
			for i in pts.size():
				var d := Vector2(pts[i].x - f.x, pts[i].z - f.z).length_squared()
				if d < best:
					best = d
					near = i
			if near < 0 or best > hw * hw:
				continue
			var a := pts[maxi(near - 1, 0)]
			var b := pts[mini(near + 1, pts.size() - 1)]
			var along := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
			var across := Vector3(along.z, 0.0, -along.x)
			for s: float in [-1.0, 1.0]:
				_add(f + across * hw * s, 7.0, FORD)


## Each bridge's ends (whatever kind of bridge: the abutments are where it
## meets the bank), wrapped round the abutment and run a way up and down the
## bank either side of the deck; and the shore for a stretch either side of a
## harbour's quay.
func _bridges() -> void:
	for br: Variant in water.bridges:
		var a: Vector3 = br[0]
		var b: Vector3 = br[1]
		var hw: float = float(br[2])
		if br.size() > 3 and String(br[3]) == "quay":
			if water.coast.is_empty():
				continue
			var z := -40.0
			while z <= 40.0:
				var at_v := a.z + z
				_add(Vector3(water.coast_x(at_v) - 1.5, 0.0, at_v), 10.0, HARBOUR)
				z += 8.0
			continue
		var along := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		var across := Vector3(along.z, 0.0, -along.x)
		for k in 2:
			var end: Vector3 = a if k == 0 else b
			var out := along if k == 0 else -along  # (from the end out over the water)
			_add(end + out * 2.0, hw + 5.0, ABUTMENT)
			for s: float in [-1.0, 1.0]:
				_add(end + out * 3.0 + across * (hw + 6.0) * s, 8.0, ABUTMENT)


# --- where the stones lie ------------------------------------------------------------

## How far in from the nearest waterline (x, z) lies: positive out in the
## water, negative up the bank (WaterMap's shapes, as it rasterizes them:
## the sea's shoreline, a river's half width from its middle, a pond's wavy edge).
## (Only the stretches of river near patch `pi` are looked at.)
func into(pi: int, x: float, z: float) -> float:
	var best := -INF
	if not water.coast.is_empty():
		best = x - water.coast_x(z)
	for s in _segs[pi]:
		var a := _sa[s]
		var b := _sb[s]
		var abx := b.x - a.x
		var abz := b.z - a.z
		var t := clampf(((x - a.x) * abx + (z - a.z) * abz) / maxf(abx * abx + abz * abz, 0.0001), 0.0, 1.0)
		var dx := x - a.x - abx * t
		var dz := z - a.z - abz * t
		best = maxf(best, _shw[s] - sqrt(dx * dx + dz * dz))
	for p: Variant in water.ponds:
		var c: Vector3 = p.c
		var pr: float = float(p.r)
		var ps: float = float(p.s)
		var rel := Vector2(x - c.x, z - c.z)
		if rel.length() > pr * 1.3 + 8.0:
			continue
		var ang := rel.angle()
		best = maxf(best, pr * (1.0 + 0.18 * sin(ang * 3.0 + ps) + 0.1 * sin(ang * 5.0 + ps * 1.7)) - rel.length())
	return best


## How far up the bank and out under the water the armour reaches at (x, z)
## (x up, y out: metres from the waterline), from the patches there (those
## overlapping patch `pi`); zero where there's none. A patch thins out towards
## its rim, and its top edge wanders, as stone tipped from a lorry and pushed
## about by a dozer does.
func reach(pi: int, x: float, z: float) -> Vector2:
	var out := Vector2.ZERO
	for i in _near[pi]:
		var c := centres[i]
		var r := radii[i]
		var dx := x - c.x
		var dz := z - c.z
		var d2 := dx * dx + dz * dz
		if d2 >= r * r:
			continue
		var k: int = kinds[i]
		var f := 1.0 - smoothstep(0.55, 1.0, sqrt(d2) / r)
		out.x = maxf(out.x, float(UP[k]) * f)
		out.y = maxf(out.y, float(DOWN[k]) * f)
	if out.x > 0.0:
		out.x *= 0.82 + 0.18 * sin(x * 0.61 + z * 0.23) * sin(z * 0.47 - x * 0.19 + 1.3)
	return out


## Whether stone lies at (x, z), and how far in from the waterline it is
## there (INF where there's none). `pi`: a patch whose disc it lies in, if
## known (-1: found here). (Every patch covering the spot overlaps that one,
## so whichever is asked the answer is the same.)
func at(x: float, z: float, pi := -1) -> float:
	if pi < 0:
		pi = patch_at(x, z)
		if pi < 0:
			return INF
	var rc := reach(pi, x, z)
	if rc.x < 0.8:
		return INF
	var t := into(pi, x, z)
	if t < -rc.x or t > rc.y:
		return INF
	return t


## The ground cells (1 m) the armour covers on dry ground: the bank above
## the water (the shallows stay shallows), never a bridge (its deck, or the
## ends of it that stand on the bank) or a road.
## The map's own layer (TerrainMap.riprap) is cleared and filled; returns
## the cells that changed. (Typed throughout, no whole-number division: a
## joining player lays it out on a worker.)
func paint(tm: TerrainMap, deck: PackedByteArray) -> PackedInt32Array:
	var n := MapDims.N
	var h := MapDims.HALF
	var out: PackedByteArray = tm.riprap
	# (the cells it covered, found by the array's own search: not a million read)
	var was := PackedInt32Array()
	var i0 := out.find(1)
	while i0 >= 0:
		was.append(i0)
		out[i0] = 2
		i0 = out.find(1, i0 + 1)
	var base: PackedByteArray = tm.base
	var changed := PackedInt32Array()
	for pi in centres.size():
		var c := centres[pi]
		var r := radii[pi]
		for z in range(maxi(0, floori(c.z - r + h)), mini(n - 1, ceili(c.z + r + h)) + 1):
			var wz := z - h + 0.5
			for x in range(maxi(0, floori(c.x - r + h)), mini(n - 1, ceili(c.x + r + h)) + 1):
				var i := z * n + x
				if out[i] == 1 or Vector2(x - h + 0.5 - c.x, wz - c.z).length_squared() >= r * r:
					continue
				var b: int = base[i]
				if b >= TerrainMap.WATER or b == TerrainMap.ROAD or (not deck.is_empty() and deck[i] == 1):
					continue
				if at(x - h + 0.5, wz, pi) != INF and not water._in_bridge(x - h + 0.5, wz, 0.6):
					if out[i] == 0:
						changed.append(i)
					out[i] = 1
	# (what it covered before and no longer does)
	for i in was:
		if out[i] == 2:
			out[i] = 0
			changed.append(i)
	return changed
