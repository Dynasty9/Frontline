class_name SquadMarch
extends RefCounted
## How a squad moves together on a move order: the marching formation
## (its shape from the ground, each man's place along the leader's route,
## pace nudges so the shape holds, a little drift so they don't march like a
## drill) and soft leapfrogging between bits of cover on the way. Squad's
## order_move sets the march up; follow_tick keeps it, every half second.
## The state lives on the Squad (_rank, _shape, _leap...).


## Followers can receive the new order before the leader takes the first step.
static func travel_heading(sq: Squad, ld: Soldier) -> Vector3:
	var target: Vector3 = ld.path[ld.path_i] if ld.path_i < ld.path.size() else sq.final_slots.get(ld.eid, sq.order_pos)
	var to := Defs.flat(target - ld.position)
	return to.normalized() if to.length_squared() > 0.01 else sq.facing


## Travelling in formation, as Company of Heroes squads march: every half
## second each man re-aims for his place, taken not from where the leader
## is but from where he'll be a couple of seconds on along his route, turned
## to the way he'll be heading then. So the men keep up with him rather than
## trail him, and swing round a bend together.
## - The shape suits the ground under the leader's feet: a wide wedge in the
##   open, a tight one among walls and houses, a staggered column on a road.
## - A place behind a wall or a building isn't run for: he takes the nearest
##   point to it he can reach from the leader's way (a short search, only
##   when the straight line's blocked), so the squad squeezes through a gap
##   and opens out again past it.
## - Each man's pace is nudged by how far ahead or behind his place he is,
##   along the line of march, so the shape holds without the stop-start of
##   men breaking into a run and halting; the leader eases off for laggards.
## - Each drifts a little about his place, so they don't march like a drill.
static func follow_tick(sq: Squad) -> void:
	var ld := sq.get_leader()
	if ld == null:
		sq.travel = false
		return
	var goal: Vector3 = sq.final_slots.get(ld.eid, sq.order_pos)
	if Defs.flat(goal - ld.position).length() < 9.0 or (not ld.is_moving() and ld.goal_kind != MoveGoal.SLOT):
		_fall_in(sq, ld)
		return
	var head := travel_heading(sq, ld)
	var side := head.cross(Vector3.UP)
	# where he'll be in two seconds, and which way he'll be facing
	var ahead := leader_ahead(sq, ld, clampf(ld._speed() * 2.0, 4.0, 12.0))
	var fp: Vector3 = ahead[0]
	var fh: Vector3 = ahead[1]
	var fs := fh.cross(Vector3.UP)
	_vote_shape(sq, ground_shape(sq, fp, fh))
	sq.world.stat("march_" + sq._shape)
	var max_behind := 0.0
	var leaping := _leaping(sq)
	var followers := _followers(sq, ld)
	for m in sq.members:
		if m == ld or not m.can_take_orders() or m.detached or not sq._rank.has(m.eid):
			continue
		var o := march_offset(sq._shape, int(sq._rank[m.eid])) + drift_of(sq, m.eid)
		var ideal := fp + fs * o.x - fh * o.y
		var tgt := reachable_place(sq, fp, ideal)
		var leap := soft_leap(sq, m, ideal, fh, leaping < maxi(1, followers / 3))
		if leap != Vector3.INF:
			# veering to the cover: most of the way to it, a little slower,
			# but never stopping (the squad's on the move)
			if not sq._leap.has(m.eid) or float(sq._leap[m.eid][1]) <= sq.world.time:
				leaping += 1
			tgt = tgt.lerp(leap, 0.8)
		# his pace: by how far he's ahead of (or behind) his place round the
		# leader as he stands now, along the way the leader's going
		var now := ld.position + side * o.x - head * o.y
		var along := Defs.flat(m.position - now).dot(head)
		max_behind = maxf(max_behind, -along)
		var lag := Defs.flat(tgt - m.position).length()
		var mode := sq.travel_mode
		if lag > 14.0:
			mode = 2
		elif lag > 9.0:
			mode = maxi(sq.travel_mode, 1)
		m.set_pace(clampf(1.0 - 0.1 * along, 0.75, 1.3) * (0.9 if leap != Vector3.INF else 1.0))
		m.follow_to(tgt, mode, sq.facing, 1.5)
	# don't run off and leave them: ease off for a laggard, walk for a straggler
	ld.move_mode = 0 if max_behind > 14.0 else sq.travel_mode
	ld.set_pace(clampf(1.0 - 0.04 * maxf(0.0, max_behind - 4.0), 0.7, 1.0))


## There (or the leader's stopped short): the march is over and each man
## goes to his own spot.
static func _fall_in(sq: Squad, ld: Soldier) -> void:
	sq.travel = false
	for m in sq.members:
		if m != ld and m.can_take_orders() and not m.detached and sq.final_slots.has(m.eid):
			m.follow_to(sq.final_slots[m.eid], sq.travel_mode, sq.facing)


## The ground ahead calls for `shape`: the squad takes it up once it's
## called for twice running (not just for a doorway or a patch of road).
static func _vote_shape(sq: Squad, shape: String) -> void:
	if shape != sq._shape:
		if shape == sq._shape_vote:
			sq._shape = shape
		sq._shape_vote = shape
	else:
		sq._shape_vote = shape


## How many of the squad are veering off to cover just now (soft_leap).
static func _leaping(sq: Squad) -> int:
	var leaping := 0
	for k: Variant in sq._leap:
		if sq.world.time < float(sq._leap[k][1]):
			leaping += 1
	return leaping


## How many follow the leader `ld` on the march, in their places.
static func _followers(sq: Squad, ld: Soldier) -> int:
	var followers := 0
	for m in sq.members:
		if m != ld and m.can_take_orders() and not m.detached and sq._rank.has(m.eid):
			followers += 1
	return followers


## Soft leapfrogging, as Company of Heroes squads move (Jurney): on the
## march a man now and then veers off his place to a bit of cover close by
## it - a wall, sandbags, a car - and on past it back into his place, never
## stopping. It's what a soldier does crossing ground where he might be shot
## at, and it makes the squad look awake. The cover he's making for, or INF.
## Ahead of him along the march and in plain reach only; a third of the
## squad at most at once (`may`), and each man not again for 9 to 15 s (his
## own interval, from who he is: no draw on the battle's random numbers).
static func soft_leap(sq: Squad, m: Soldier, place: Vector3, head: Vector3, may: bool) -> Vector3:
	var cur: Array = sq._leap.get(m.eid, [])
	if not cur.is_empty() and sq.world.time < float(cur[1]):
		var q: Vector3 = cur[0]
		if Defs.flat(q - m.position).length() > 1.6 and Defs.flat(q - m.position).dot(head) > -1.0:
			return q
		sq._leap.erase(m.eid)  # (got there, or it's fallen behind him: back to his place)
		return Vector3.INF
	if not may or sq.world.time < float(sq.leap_next.get(m.eid, 0.0)):
		return Vector3.INF
	sq.leap_next[m.eid] = sq.world.time + 9.0 + fmod(float(m.eid) * 2.7183, 6.0)
	var found := Cover.best_near(sq.world, place, 6.0, place + head * 40.0, [])
	if found.is_empty():
		return Vector3.INF
	var q2: Vector3 = found[0]
	var rel := Defs.flat(q2 - m.position)
	if rel.dot(head) < 1.0 or rel.length() > 9.0 or not sq.world.nav._line_free(m.position, q2, false):
		return Vector3.INF
	sq._leap[m.eid] = [q2, sq.world.time + 4.0]
	sq.world.stat("march_leapfrog")
	return q2


## How far a man has wandered off his exact place in the formation (up to
## 0.8 m): a slow, smooth wander of his own, worked out from who he is and
## the clock (so it takes nothing from the battle's random numbers, and a
## seed replays it exactly).
static func drift_of(sq: Squad, eid: int) -> Vector2:
	var t := sq.world.time * 0.35
	var a := float(eid) * 1.618
	return Vector2(sin(t + a) + 0.5 * sin(t * 2.3 + a * 3.1), cos(t * 0.8 + a * 2.0) + 0.5 * sin(t * 1.7 + a * 0.7)) * 0.55


## Where the leader will be `dist` metres on along his route, and the way
## he'll be heading there.
static func leader_ahead(sq: Squad, ld: Soldier, dist: float) -> Array:
	var p := Defs.flat(ld.position)
	var dir := travel_heading(sq, ld)
	var left := dist
	for i in range(ld.path_i, ld.path.size()):
		var q := Defs.flat(ld.path[i])
		var seg := q - p
		var l := seg.length()
		if l < 0.01:
			continue
		dir = seg / l
		if l >= left:
			return [p + dir * left, dir]
		left -= l
		p = q
	return [p, dir]


## The marching formation's places behind the leader, as (to his right,
## behind him) in metres: the k-th man's, k counting from 0.
static func march_offset(shape: String, k: int) -> Vector2:
	var row := k / 2 + 1
	var hand := -1.0 if k % 2 == 0 else 1.0
	match shape:
		"column":
			# a staggered file, both sides of the road in turn
			return Vector2(hand * 1.2, (k + 1) * 2.4)
		"tight":
			return Vector2(hand * row * 1.4, row * 2.0)
	return Vector2(hand * row * 2.8, row * 2.3)


## The formation the ground at p (heading `dir`) calls for: a staggered
## column on a road, a tight wedge where walls, houses or steep ground hem
## it in, a wide wedge in the open.
static func ground_shape(sq: Squad, p: Vector3, dir: Vector3) -> String:
	var t: TerrainMap = sq.world.terrain
	if t.base[t.idx_of(p)] == TerrainMap.ROAD and t.base[t.idx_of(p + dir * 6.0)] == TerrainMap.ROAD:
		return "column"
	var blocked := 0
	for k in 12:
		var a := k * TAU / 12.0
		if sq.world.nav.kind_at(p + Vector3(cos(a), 0, sin(a)) * 5.0) == Nav.SOLID:
			blocked += 1
	return "tight" if blocked >= 3 else "wedge"


## The place to make for: `ideal` if the leader's way reaches it in a
## straight line, otherwise the nearest point to it a short search from
## `from` reaches (64 cells: the far side of a long wall is out of reach,
## and so he stays on the leader's side of it).
static func reachable_place(sq: Squad, from: Vector3, ideal: Vector3) -> Vector3:
	var nav: Nav = sq.world.nav
	if nav.walkable(ideal) and nav._line_free(from, ideal, false):
		return ideal
	var g: NavRaster = nav.inf
	var start := nav.cell_of(from)
	var aim := nav.cell_of(ideal)
	if g.is_point_solid(start):
		return from
	# (a squad hemmed in by walls asks this for most of its men in a tick,
	# so the grid is read here directly and each open cell keeps how far it
	# is from the place, worked out once as it's found rather than at every
	# step; the cells, their order and the ties come out just as before)
	var solid := g.solid  # (read only: no copy is made)
	var n := g.side
	var best := start
	var bd := Vector2(start - aim).length_squared()
	var seen := {start.y * n + start.x: true}
	var open: Array[Vector2i] = [start]
	var near := PackedFloat64Array([bd])
	var steps := 0
	while not open.is_empty() and steps < 64:
		# (greedy: always on from the open cell nearest the place, the
		# first found of those as near)
		var bi := 0
		var bo := INF
		for i in near.size():
			var dq := near[i]
			if dq < bo:
				bo = dq
				bi = i
		var c: Vector2i = open[bi]
		open.remove_at(bi)
		near.remove_at(bi)
		steps += 1
		if bo < bd:
			bd = bo
			best = c
			if c == aim:
				break
		for dz in range(-1, 2):
			var qz := c.y + dz
			if qz < 0 or qz >= n:
				continue  # (off the map counts as solid)
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var qx := c.x + dx
				if qx < 0 or qx >= n:
					continue
				var qi := qz * n + qx
				if seen.has(qi) or solid[qi] != 0:
					continue
				# (no cutting a corner between two solid cells)
				if dx != 0 and dz != 0 and (solid[c.y * n + qx] != 0 or solid[qz * n + c.x] != 0):
					continue
				seen[qi] = true
				var q := Vector2i(qx, qz)
				open.append(q)
				near.append(Vector2(q - aim).length_squared())
	return ideal if best == aim else nav.center(best)
