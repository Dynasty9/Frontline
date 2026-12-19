class_name Cover
extends RefCounted
## Fighting positions. Everything solid a man can get behind is turned into
## anchors along its faces: where he stands, which way he faces, how high the
## barrier is at that spot, what it's made of, and how he fights from it -
## over the top (prone behind a low lip, kneeling behind sandbags or a car,
## standing behind a chest-high wall or a trench parapet), round the edge of
## something too tall to see over, or only sheltering behind it.
##
## Built from the structure's parts on every peer, so the move preview shows
## the spots the server will put the men in. What the barrier is made of
## decides what it's worth: a hedge hides you but bullets go straight through
## it; a car or a house wall stops a rifle but not a machine gun; sandbags,
## concrete and earth stop everything short of a heavy machine gun, and a
## trench, a bunker or a HESCO wall stops that too.

enum {OVER = 1, EDGE_L = 2, EDGE_R = 3, SHELTER = 4, STACK = 5}
enum {SOFT, MEDIUM, HARD, FORT}
enum {PRONE, KNEEL, STAND, TALL}

const MAT_NAMES := ["Soft cover", "Medium cover", "Hard cover", "Fortified"]
const MAT_STOPS := ["Hides you; bullets go through it", "Stops rifles, not machine guns", "Stops everything short of a heavy MG", "Stops everything"]
const STANCE_NAMES := ["fire prone over it", "fire kneeling over it", "fire standing over it", "fire round its edges"]
const PRONE_MAX := 0.62  # below this he lies behind it
const KNEEL_MAX := 1.12  # below this he kneels behind it
const STAND_MAX := 1.55  # below this he stands behind it; above, it's too tall to see over
const SPACING := 1.25  # a man's width and a bit between fighting positions
# chance a round goes through, by material and by the weapon's penetration
# (pistol and SMG / rifle / machine gun / heavy machine gun and cannon)
const PASS := [[0.5, 0.75, 0.9, 1.0], [0.0, 0.08, 0.3, 0.75], [0.0, 0.0, 0.0, 0.15], [0.0, 0.0, 0.0, 0.0]]
const PASS_DMG := [0.7, 0.55, 0.45, 0.0]  # what's left of the round on the other side
const BLAST := [0.8, 0.45, 0.25, 0.2]  # share of a blast that gets round or through
const SUPP := [0.85, 0.62, 0.4, 0.35]  # how much near misses still rattle him behind it
# down behind solid cover he gathers himself even with rounds smacking into
# it: a machine gun can still pin him there (that's what it's for), but it
# can't paralyse him - he'll come up again the moment the fire slackens
const SUPP_CAP := [100.0, 86.0, 68.0, 62.0]
const ANCHOR_OUT := 4.0  # no anchor is further than this outside its structure's own radius
const WORTH: Array[float] = [3.5, 5.0, 6.5, 7.0]  # how good a place behind it is, for a squad forming up
## The four upright faces of a box part, in the part's own frame: each face's
## outward normal, the direction along it, and whether its length runs along
## the part's x (else its z).
const FACES := [
	[Vector3(0, 0, -1), Vector3(1, 0, 0), true],
	[Vector3(0, 0, 1), Vector3(-1, 0, 0), true],
	[Vector3(-1, 0, 0), Vector3(0, 0, -1), false],
	[Vector3(1, 0, 0), Vector3(0, 0, 1), false],
]


static func stance(h: float) -> int:
	if h < PRONE_MAX:
		return PRONE
	if h < KNEEL_MAX:
		return KNEEL
	if h <= STAND_MAX:
		return STAND
	return TALL


## How far from the face of the barrier he stands: his chest to it standing
## or kneeling (the forward knee needs a little room); lying, his head is at
## it and his body stretches back.
static func offset(h: float) -> float:
	match stance(h):
		PRONE:
			return 1.02
		KNEEL:
			return 0.56
	return 0.46


## The weapon's penetration class: 0 pistol / SMG, 1 rifle, 2 machine gun,
## 3 heavy machine gun or cannon.
static func pen_class(w: Dictionary) -> int:
	var snd := String(w.get("snd", "rifle"))
	if w.get("ap", false) or snd == "hmg":
		return 3
	if snd in ["mg", "minigun"]:
		return 2
	if snd == "rifle" or snd == "sniper":
		return 1
	return 0


static func mat_of(st: Variant) -> int:
	match String(st.skind):
		"low_wall":
			return SOFT if st.variant % 3 == 1 else HARD  # a hedge, or stone / brick
		"crates":
			return SOFT if st.variant == 0 else MEDIUM
		"medic_tent", "watchtower":
			return SOFT
		"car", "house_wall", "barracks", "research", "depot", "factory", "tree", "town":
			return MEDIUM
		"trench", "bunker", "fob", "hesco":
			return FORT
		"ammo_cache":
			return MEDIUM
	return HARD


## Fills st.anc_* with the fighting positions round its parts.
static func build(st: Variant) -> void:
	st.anc_p = PackedVector3Array()
	st.anc_n = PackedVector3Array()
	st.anc_h = PackedFloat32Array()
	st.anc_k = PackedByteArray()
	if st.skind in [StructureKind.FLOOR, StructureKind.ROOF, StructureKind.WIRE, StructureKind.MINES, StructureKind.TANK_TRAP, StructureKind.TUNNEL, StructureKind.HELIPAD, StructureKind.TREE, StructureKind.CAMO_NET]:
		return
	if st.skind == StructureKind.TRENCH:
		_trench(st)
		return
	var b := Basis(Vector3.UP, st.yaw)
	for p: Variant in st.parts:
		if p.cover and p.col:
			_part(st, p, b)


## The anchors along every face of one part a man can get behind.
static func _part(st: Variant, p: Variant, b: Basis) -> void:
	var s: Vector3 = p.s
	var bottom: float = p.p.y - s.y * 0.5
	var top: float = p.p.y + s.y * 0.5
	if bottom > 0.5 or top < 0.3:
		return  # a lintel, or nothing to get behind
	if st.skind == StructureKind.LOW_WALL and st.variant % 3 != 1:
		top += 0.08  # the coping stones along the top
	var pr := Basis(Vector3.UP, p.r)
	var base := Vector3(p.p.x, 0, p.p.z)
	for face: Array in FACES:
		# its half length, and how far the face is from the part's middle
		var hl: float = s.x * 0.5 if face[2] else s.z * 0.5
		var hd: float = s.z * 0.5 if face[2] else s.x * 0.5
		if hl < 0.4:
			continue  # the end of a thin wall: nothing to stand behind
		_face(st, b, pr, base, face[0], face[1], hl, hd, top)


## The anchors along one face (outward normal nl, along it tl, half length hl,
## hd out from the part's middle): behind something a man stands up behind,
## a firing spot just inside each end, sheltered spots between them and a
## row behind those for the overflow; behind something low, firing spots
## along it, over the top.
static func _face(st: Variant, b: Basis, pr: Basis, base: Vector3, nl: Vector3, tl: Vector3, hl: float, hd: float, top: float) -> void:
	# he stands on the nl side and fires across the barrier: -nl
	var wn: Vector3 = (b * pr * -nl).normalized()
	var wt: Vector3 = (b * pr * tl).normalized()
	if stance(top) == TALL:
		var off := 0.5
		for sg: float in [-1.0, 1.0]:
			# just inside each end: lean out round it
			var lp: Vector3 = base + pr * (nl * (hd + off) + tl * sg * maxf(0.0, hl - 0.35))
			var kind := EDGE_R if wn.cross(Vector3.UP).dot(wt * sg) > 0.0 else EDGE_L
			_add(st, st.position + b * lp, wn, top, kind)
		# and sheltered spots between them
		var ns := int((hl * 2.0 - 1.6) / 1.6)
		for k in ns:
			var t := ((float(k) + 0.5) / ns - 0.5) * (hl * 2.0 - 1.6)
			_add(st, st.position + b * (base + pr * (nl * (hd + off) + tl * t)), wn, top, SHELTER)
		# Overflow men shelter a pace behind the front row, inside the wall's ends.
		for k in ns:
			var t := ((float(k) + 0.5) / ns - 0.5) * (hl * 2.0 - 1.6)
			_add(st, st.position + b * (base + pr * (nl * (hd + off + 1.5) + tl * t)), wn, top, STACK)
	else:
		var off := offset(top)
		var n := maxi(1, int((hl * 2.0 + 0.2) / SPACING))
		var usable := maxf(0.0, hl * 2.0 - 0.6)
		for k in n:
			var t := ((float(k) + 0.5) / n - 0.5) * usable
			_add(st, st.position + b * (base + pr * (nl * (hd + off) + tl * t)), wn, top, OVER)

static func _add(st: Variant, wp: Vector3, n: Vector3, h: float, kind: int) -> void:
	wp.y = 0.0
	if not Defs.in_map(wp, 2.0) or st._inside_any_part(wp):
		return
	st.anc_p.append(wp)
	st.anc_n.append(n)
	st.anc_h.append(h)
	st.anc_k.append(kind)


## Down in a trench a man stands on the fire step against whichever wall
## faces the enemy, rifle over the parapet: a row of positions along each wall.
static func _trench(st: Variant) -> void:
	var sg := TrenchNet.seg_of(st)
	var a := Defs.flat(sg[0])
	var ab := Defs.flat(sg[1]) - a
	var span := ab.length()
	if span < 0.5:
		return
	var dir := ab / span
	var side := Vector3(-dir.z, 0, dir.x)
	var n := maxi(1, int(span / SPACING))
	for k in n:
		var c := a + dir * ((float(k) + 0.5) / n * span)
		for s: float in [-1.0, 1.0]:
			var wp: Vector3 = c + side * s * (TrenchNet.HALF_W - 0.34)
			if TrenchNet.inside(st, wp + side * s * 0.5):
				continue  # a recessed bay has no parapet across its entrance
			st.anc_p.append(wp)
			st.anc_n.append(side * s)
			st.anc_h.append(0.34 + st.trench_depth() - (0.3 if st.trench_depth() >= 1.0 else st.trench_depth() * 0.125))
			st.anc_k.append(OVER)


## Can a man get to this spot? Fighting positions sit half a metre off a
## wall, often inside a nav cell padded out by it; the path finishes those
## with a short direct step (see Nav.find_path), so a free cell close by is enough.
static func reachable(world: Variant, p: Vector3) -> bool:
	return world.nav.walkable(p) or Defs.flat(world.nav.nearest_walkable(p) - p).length() < 1.6


static func _blocked_near(world: Variant, from: Vector3, to: Vector3) -> bool:
	var stop: Vector3 = world.combat.ray_stop(from, to)
	return stop != Vector3.INF and from.distance_to(stop) < 3.5


## How anchor i of st serves against the threats (enemy eye points): {} if it
## gives no protection from any of them. "fire" is whether he can shoot back
## from it (over the top or round the edge) at at least one of them.
static func evaluate(world: Variant, st: Variant, i: int, threats: Array, prone := false) -> Dictionary:
	var p: Vector3 = st.anc_p[i]
	var n: Vector3 = st.anc_n[i]
	var h: float = st.anc_h[i]
	var k: int = st.anc_k[i]
	var g: float = world.ground_y(p)
	var stn := stance(h)
	var hide_h := 0.28 if (prone or stn == PRONE or h < 0.8) else (h - 0.2 if stn == KNEEL else 1.0)
	var lean := Vector3.ZERO
	if k == EDGE_R:
		lean = n.cross(Vector3.UP)
	elif k == EDGE_L:
		lean = -n.cross(Vector3.UP)
	var prot := 0
	var fire := 0
	var td := Vector3.ZERO
	for th: Variant in threats:
		var to := Defs.flat(th - p)
		if to.length() < 0.5:
			continue
		to = to.normalized()
		td += to
		if n.dot(to) < 0.25:
			continue  # the threat isn't on the far side of it
		if not _blocked_near(world, p + Vector3(0, g + hide_h, 0), th):
			continue
		prot += 1
		var fp := Vector3.INF
		if k == OVER:
			fp = p + n * 0.2 + Vector3(0, g + h + 0.14, 0)
		elif k == EDGE_L or k == EDGE_R:
			fp = p + lean * 0.75 + Vector3(0, g + 1.45, 0)
		if fp != Vector3.INF and not world.combat.line_blocked(fp, th):
			fire += 1
	if prot == 0:
		return {}
	var typ: int = Soldier.Cov.HIDE
	if k == OVER:
		typ = Soldier.Cov.LOW
	elif (k == EDGE_L or k == EDGE_R) and fire > 0:
		typ = Soldier.Cov.LEAN
	return {"type": typ, "prot": float(prot) / threats.size(), "fire": fire > 0, "lean": lean,
		"tdir": td.normalized() if td.length() > 0.01 else n, "pos": p, "n": n, "h": h,
		"mat": anchor_mat(st, i), "st": st, "ai": i}


static func anchor_mat(st: Variant, i: int) -> int:
	# A pace back, less of the man is sheltered from flanks and near misses.
	return maxi(SOFT, mat_of(st) - 1) if st.anc_k[i] == STACK else mat_of(st)


## The best anchor within r of p to fight from against a threat at `from`,
## as [pos, terrain cover level, info] - or [] if none faces that way.
## Shared by the server's formation slots and the client's move preview.
## (A squad forming up asks this for each of its men, one after another, about
## much the same walls: what's true of an anchor whoever asks is worked out
## once, see _places.)
static func best_near(world: Variant, p: Vector3, r: float, from: Vector3, taken: Array, group_center := Vector3.INF, group_radius := 0.0, search: Dictionary = {}) -> Array:
	var best_st: Structure = null
	var best_i := -1
	var bs := -1e9
	var grouped := group_center != Vector3.INF
	var crowding := 100.0 if grouped else 6.0
	for st: Structure in (_round_squad(world, p, r, from, group_center, group_radius, search) if grouped else _close_by(world, p, r + 2.0)):
		var places: Array = search[st] if grouped and search.has(st) else _places(world, st, from, group_center, group_radius, search)
		if grouped:
			search[st] = places
		for place: Array in places:
			var q: Vector3 = place[1]
			var off := q - p
			off.y = 0.0
			var d := off.length()
			if d > r:
				continue
			var worth: float = place[2]
			var extra: float = place[3]
			var less: float = place[4]
			var sc := worth - d * 0.6 + extra - less
			if sc <= bs:
				continue  # (company only makes it worse)
			for occupied: Variant in world.terrain.occupied_count(q, 1.15, taken, search):
				sc -= crowding
			if sc > bs:
				bs = sc
				best_st = st
				best_i = place[0]
	if best_st == null:
		return []
	return [best_st.anc_p[best_i], bs, {"n": best_st.anc_n[best_i], "h": best_st.anc_h[best_i], "k": best_st.anc_k[best_i], "mat": anchor_mat(best_st, best_i), "eid": best_st.eid}]


static func _close_by(world: Variant, p: Vector3, r: float) -> Array:
	# (the formations' tests stand a squad on ground that is no World)
	return StructureSearch.near(world, p, r) if world is World else world.structures_near(p, r)


## What a man of a squad forming up round `center` has within r of his place p
## with an anchor for him, in the order _close_by gives it. The squad's first
## man looks once round its middle, as far as the things with an anchor in its
## circle can be: there's seldom more than a wall or two, and often nothing.
static func _round_squad(world: Variant, p: Vector3, r: float, from: Vector3, center: Vector3, radius: float, search: Dictionary) -> Array:
	if not search.has("walls"):
		var walls := []
		var in_order := true
		for st: Structure in _close_by(world, center, radius + ANCHOR_OUT):
			var places := _places(world, st, from, center, radius, search)
			search[st] = places
			if not places.is_empty():
				walls.append(st)
				in_order = in_order and st.hash_cells.size() == 1
		search.walls = walls
		# Of two places just as good, the one come to first is taken, and where
		# a big thing comes in the order depends on where the search is made
		# from: then each man makes his own.
		search.one_look = in_order or walls.size() < 2
	if not search.one_look:
		return _close_by(world, p, r + 2.0)
	var out := []
	for st: Structure in search.walls:
		if Defs.flat(st.position - p).length() <= r + 2.0 + st.radius:
			out.append(st)
	return out


## The anchors of st that face a threat at `from` (and, for a squad forming up
## round group_center, are within its circle and on its side of the wall), each
## as [anchor, where, what its cover is worth, more for a trench, less for a
## poor kind of place]: all that doesn't depend on which man it's for.
static func _places(world: Variant, st: Structure, from: Vector3, group_center: Vector3, group_radius: float, search: Dictionary) -> Array:
	var out := []
	if not st.provides_cover():
		return out
	var grouped := group_center != Vector3.INF
	var mat := -1
	var extra := 2.5 if st.skind == StructureKind.TRENCH else 0.0
	for i in st.anc_p.size():
		var q := st.anc_p[i]
		if grouped:
			# (the first thing group_spot asks, and most of a town fails it)
			var out_by := q - group_center
			out_by.y = 0.0
			if out_by.length_squared() > group_radius * group_radius:
				continue
		var n := st.anc_n[i]
		var to := from - q
		to.y = 0.0
		if to.length() < 0.5 or n.dot(to.normalized()) < 0.3:
			continue
		if grouped and not world.terrain.group_place(q, group_center, group_radius, n, search):
			continue
		if mat < 0:
			mat = mat_of(st)
		var k := st.anc_k[i]
		var less := 0.0
		if k == SHELTER:
			less = 1.5
		elif k == STACK:
			less = 2.5
		elif k == OVER and stance(st.anc_h[i]) == PRONE:
			less = 0.5
		out.append([i, q, WORTH[maxi(SOFT, mat - 1) if k == STACK else mat], extra, less])
	return out


## Terrain cover level an anchor counts as on the map's scale.
static func level_of(mat: int) -> int:
	return TerrainMap.HEAVY if mat >= HARD else TerrainMap.LIGHT


static func describe(info: Dictionary) -> String:
	var m: int = info.mat
	var k: int = info.k
	var how: String = STANCE_NAMES[stance(info.h)]
	if k == STACK:
		how = "second row shelter; less protection"
	elif k == SHELTER:
		how = "no line of fire"
	elif k == EDGE_L or k == EDGE_R:
		how = STANCE_NAMES[TALL]
	return "%s  -  %s" % [MAT_NAMES[m], how]
