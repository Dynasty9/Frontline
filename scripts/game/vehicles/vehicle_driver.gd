class_name VehicleDriver
extends RefCounted
## (host) A ground vehicle driven along its route, the way a driver does: it
## steers for a point some way down the road (further the faster it goes),
## slows for the bends ahead and brakes to stop where it's going. Wheeled
## vehicles steer like cars - a real turning circle from their wheelbase and
## steering lock, no turning on the spot; tracked ones skid-steer - they can
## pivot where they stand, but turn wider the faster they go. Weight decides
## how hard they accelerate and brake and how fast they can take a bend. A
## spot close behind is backed into rather than reached by driving round in a
## circle, and a vehicle keeps its distance behind another on its line rather
## than driving into it. Where the hull meets walls and what it crushes is
## HullContact; boats steer their own way (Vehicle's "on the water") but
## look ahead, give way and keep their distance here too.

## The turn plan: how it sets about the route it has (decided once a route,
## as Company of Heroes 3 does, rather than tick by tick, so it never flips
## between going forward and backing up). FWD drives off (a tracked hull
## pivots for a sharp turn), REV backs into a spot close behind it, and
## KTURN turns a wheeled vehicle round where there isn't room for one
## sweep: back with the wheel over so the nose swings round, then forward
## on full lock, as many times as it takes. (Only this driver reads it, and
## it's read every tick: a number, not text.)
enum TurnPlan { FWD, REV, KTURN }
var _plan := TurnPlan.FWD
var _plan_sig := Vector4.INF  # (the route it was made for: its ends)
var _kt_back := false  # backing, in a turn
var _kt_d := 0.0  # how far this leg has backed
var _kt_legs := 0
var _stuck_yaw := 0.0
var _unstick_dir := 1.0
var _unstick_from := Vector3.INF  # where it last backed off from
var _unstick_way := -1.0  # backing off (-1), or pulling forward out of it (1)
## Hung up again and again in one spot (see note_stuck): how often, and
## where (HullContact lets it squeeze past what it keeps meeting).
var _stuck_n := 0
var _stuck_at := Vector3.INF
var unstick_t := 0.0  # backing off what it's hung up on (driver or a lorry's watchdog), for this long yet
var _prog_i := -1  # (no_progress: the leg of the route it's on, the nearest it's been to that leg's end, and for how long not nearer)
var _prog_d := INF
var _prog_t := 0.0
## (for the tests) false: every tick's drive is the script's own.
static var native_drive := true
var _step: HullStep = null  # (see _down_the_road)
var _going_cell := -1  # (_going: the square metre it's on, and how fast that is)
var _going_as_of := -1
var _going_mul := 1.0
var _v: Vehicle


func _init(v: Vehicle) -> void:
	_v = v


## The point `ld` metres from the vehicle along pts (from index i on), or the last point.
func lookahead(pts: PackedVector3Array, i: int, ld: float) -> Vector3:
	var me := _v.position
	me.y = 0.0
	var prev := me
	for j in range(i, pts.size()):
		var q := pts[j]
		q.y = 0.0
		var dq := q.distance_to(me)
		if dq >= ld:
			var dp := prev.distance_to(me)
			var k := clampf((ld - dp) / maxf(dq - dp, 0.001), 0.0, 1.0)
			return prev.lerp(q, k)
		prev = q
	return Defs.flat(pts[pts.size() - 1])


const ONCOMING := 24.0  # (m) how much further off it minds one coming the other way


## How far ahead it looks for one to give way to (avoid), and for one to
## keep its distance behind (traffic_limit): the radius of a circle whose
## middle is half as far ahead of it.
func _avoid_look() -> float:
	return 8.0 + absf(_v.speed) * 1.5


func _traffic_look() -> float:
	return 6.0 + absf(_v.speed) * 1.8


## The other vehicles either look may mind: those ahead of him and not clear
## of his side. Nothing moves between the two looks in a tick, so they're
## gathered once for both; most of the time there's nobody.
func others_ahead(fwd: Vector3) -> Array[Vehicle]:
	var out: Array[Vehicle] = []
	var w := _v.world
	w.note_traffic()
	for v: Vehicle in w.vehicle_traffic.ahead(_v.position, fwd, _minding(), _v._size.x):
		out.append(v)
	return out


## How far ahead of him anyone either look minds can be: the far side of the
## larger circle.
func _minding() -> float:
	return maxf(maxf(_avoid_look(), _traffic_look()) * 1.5, _avoid_look() + ONCOMING)


## How fast it may close on a vehicle ahead going the same way (m/s): it
## follows at a gap rather than run into the back of it. `others`: see
## others_ahead.
func traffic_limit(fwd: Vector3, vmax: float, others: Array[Vehicle]) -> float:
	if others.is_empty():
		return vmax
	var veh := _v
	var lim := vmax
	var look := _traffic_look()
	var pos := veh.position
	var mid := pos + fwd * look * 0.5
	var side := fwd.cross(Vector3.UP)
	var me := veh._hull_size()
	# (where it is comes first: whether it's off the ground costs more to tell)
	for v in others:
		if v.gone or absf(v.speed) < 0.8:
			continue  # standing: steered round (see avoid)
		var at := v.position
		var mx := at.x - mid.x
		var mz := at.z - mid.z
		if mx * mx + mz * mz > look * look:
			continue
		var rel := at - pos
		rel.y = 0.0
		var ahead := rel.dot(fwd)
		if ahead <= 0.0:
			continue
		var oh: Vector3 = v._hull_size()
		if absf(rel.dot(side)) > (me.x + oh.x) * 0.5 + 0.8:
			continue
		if Defs.dir_of(v.rotation.y).dot(fwd) < 0.3 or v.aloft():
			continue  # oncoming: steered round
		var gap := ahead - (me.z + oh.z) * 0.5
		# (nearer than its gap it drops back, the more the nearer: only easing
		# off a tenth, two lanes that ran together drove on hull in hull)
		lim = minf(lim, maxf(absf(v.speed) * clampf(gap / 2.5, 0.25, 0.9), (gap - 2.5) * 0.9))
	return lim


## The turn plan for a route (see _plan): which way round it sets off.
func _plan_turn(pts: PackedVector3Array, i: int) -> TurnPlan:
	var veh := _v
	if veh.approach == VehicleApproach.REV:
		return TurnPlan.REV  # backing in, front plate towards the facing it was given
	var off := wrapf(Defs.yaw_of(lookahead(pts, i, 6.0) - Defs.flat(veh.position)) - veh.rotation.y, -PI, PI)
	if absf(off) < 1.4:
		return TurnPlan.FWD
	# close behind (the whole route, not just the spot): back into it, as a
	# driver would, rather than drive round in a loop. Further off, it turns
	# round and drives there: backing a long way is slow and blind. (Told
	# which way to face, that's been weighed already: see _approach_route.)
	if absf(off) > 1.9 and _route_left(pts, i) <= 15.0 and veh.approach == "":
		return TurnPlan.REV
	if veh.is_tracked() or _sweep_clear(signf(off), absf(off)):
		return TurnPlan.FWD  # (a tracked hull pivots; a wheeled one has room to come round)
	if _room_across() < _ground_turn_radius():
		# a lane or a bridge too narrow to turn in at all: back along it
		# (until there's room: see _follow)
		return TurnPlan.REV
	return TurnPlan.KTURN


## How much room it has across its heading (m): how far its centre could
## go to either side, added together (looked at out to 8 m each way).
func _room_across() -> float:
	var veh := _v
	var side := Defs.dir_of(veh.rotation.y + PI * 0.5)
	var room := 0.0
	for hand: float in [-1.0, 1.0]:
		var d := 0.0
		while d < 8.0 and veh.world.nav.can_step(veh.position, veh.position + side * hand * (d + 0.5), true, veh.is_tracked()):
			d += 0.5
		room += d
	return room


## The legs of a turn: backing until the nose has swung round far enough,
## or it's backed a turning circle's worth, or there's no more room behind;
## then forward on full lock until it's facing the way it's going (the
## plan's done), or the way ahead is blocked (another leg). After a
## fifth, it gives the turn up and backs the way it's going.
func _turn_legs(err: float, dt: float) -> void:
	var veh := _v
	var fwd := Defs.dir_of(veh.rotation.y)
	var half := veh._hull_size().z * 0.5
	if _kt_back:
		_kt_d += absf(veh.speed) * dt
		if absf(err) < 0.7 or _kt_d > _ground_turn_radius() * 1.3 or not veh.world.nav.can_step(veh.position, veh.position - fwd * (half + 0.5), true, veh.is_tracked()):
			_kt_back = false
			_kt_d = 0.0
			veh._stuck_t = 0.0  # (each leg of a turn is the turn going on, not stuck)
	elif absf(err) < 0.8:
		_plan = TurnPlan.FWD
	elif not veh.world.nav.can_step(veh.position, veh.position + fwd * (half + 0.5), true, veh.is_tracked()):
		_kt_legs += 1
		if _kt_legs > 4:
			_plan = TurnPlan.REV
		else:
			veh.world.stat("veh_kturn_leg")
			_kt_back = true
			_kt_d = 0.0
			veh._stuck_t = 0.0


## How tight it can turn (m): a wheeled vehicle on full lock; a tracked
## one turns on the spot, but at speed takes a bend at a few metres.
func _ground_turn_radius() -> float:
	var veh := _v
	if veh.is_tracked():
		return 2.5
	return veh._wheelbase() / tan(veh._max_steer())


## Whether it has room to come round `angle` radians (towards `hand`: + to
## port) in one forward sweep on full lock.
func _sweep_clear(hand: float, angle: float) -> bool:
	var veh := _v
	var r := _ground_turn_radius()
	var yaw := veh.rotation.y
	var p := veh.position
	var gone_t := 0.0
	while gone_t < angle:
		var step := minf(1.0 / r, angle - gone_t)
		yaw += hand * step
		var q := p + Defs.dir_of(yaw) * step * r
		if not veh.world.nav.can_step(p, q, true, veh.is_tracked()):
			return false
		p = q
		gone_t += step
	return true


## How far along the route there is still to go.
func _route_left(pts: PackedVector3Array, i: int) -> float:
	var veh := _v
	var l := 0.0
	var p := Defs.flat(veh.position)
	for j in range(i, pts.size()):
		l += p.distance_to(Defs.flat(pts[j]))
		p = Defs.flat(pts[j])
	return l


## The route with its corners rounded to the arc it can drive (a little
## wider than its tightest turn), wherever that arc is clear: a driver
## starts his turn before the corner and comes out of it on the new line,
## rather than drive to the corner, stop the turn short and swing wide. A
## corner with no room for the arc (or a hairpin) stays a corner, where it
## slows and turns as it can.
func fillet(pts: PackedVector3Array) -> PackedVector3Array:
	var veh := _v
	if pts.size() < 2 or veh.is_boat():
		return pts
	var r := _ground_turn_radius() * 1.1
	var tracks := veh.is_tracked()
	var out := PackedVector3Array()
	var a := Defs.flat(veh.position)
	for k in pts.size() - 1:
		var b := Defs.flat(pts[k])
		var arc := _corner_arc(a, b, Defs.flat(pts[k + 1]), r, tracks)
		if arc.is_empty():
			out.append(pts[k])
		else:
			out.append_array(arc)
		a = b
	out.append(pts[pts.size() - 1])
	return out


## The arc (radius r, or a little less where a leg is short) that rounds the
## corner at b between the legs a-b and b-c, or nothing where the corner stays
## a corner: a leg too short to tell its line, a turn too slight to bother
## with or too sharp to round (a hairpin), too little room for most of the
## radius, or ground on the arc it can't drive.
func _corner_arc(a: Vector3, b: Vector3, c: Vector3, r: float, tracks: bool) -> PackedVector3Array:
	var lab := a.distance_to(b)
	var lbc := b.distance_to(c)
	if lab <= 0.5 or lbc <= 0.5:
		return PackedVector3Array()
	var u1 := (b - a) / lab
	var u2 := (c - b) / lbc
	var th := acos(clampf(u1.dot(u2), -1.0, 1.0))
	if th <= 0.2 or th >= 2.6:
		return PackedVector3Array()
	var tn := tan(th * 0.5)
	var rr := minf(r, 0.45 * minf(lab, lbc) / tn)
	if rr < r * 0.6:
		return PackedVector3Array()
	var p1 := b - u1 * rr * tn
	var p2 := b + u2 * rr * tn
	var cen := b + (u2 - u1).normalized() * (rr / cos(th * 0.5))
	var a1 := atan2(p1.z - cen.z, p1.x - cen.x)
	var sweep := wrapf(atan2(p2.z - cen.z, p2.x - cen.x) - a1, -PI, PI)
	var steps := maxi(2, ceili(absf(sweep) * rr / 2.0))
	var arc := PackedVector3Array([p1])
	for s in range(1, steps):
		var ang := a1 + sweep * float(s) / steps
		arc.append(cen + Vector3(cos(ang), 0.0, sin(ang)) * rr)
	arc.append(p2)
	for j in range(1, arc.size()):
		if not _v.world.nav.can_step(arc[j - 1], arc[j], true, tracks):
			return PackedVector3Array()
	return arc


## The furthest point along the route, short of ld, it can drive straight
## at. Rounding a building or the shoulder of a hill, the point well down the
## road is round the corner: steering for it puts the hull across the
## corner, where it scrapes along until it's wedged with the route on the far
## side. A driver steers for the corner first, and turns at it.
func _clear_lookahead(pts: PackedVector3Array, i: int, ld: float) -> Vector3:
	var veh := _v
	var d := ld
	while d > 2.5:
		d *= 0.6
		var p := lookahead(pts, i, d)
		if veh.world.nav.can_step(veh.position, p, true, veh.is_tracked()):
			return p
	return Defs.flat(pts[i])


## A vehicle standing in the way, or coming the other way, is driven round:
## the point it steers for moves off to the side - right of an oncoming one,
## the roomier side of a standing one - far enough to clear it, and it slows
## while it passes. `others`: see others_ahead.
func avoid(la: Vector3, fwd: Vector3, others: Array[Vehicle]) -> Vector3:
	var veh := _v
	veh.avoid_cap = INF
	if others.is_empty():
		return la
	var side := fwd.cross(Vector3.UP)  # (to the right)
	var me := veh._hull_size()
	var look := _avoid_look()
	var pos := veh.position
	var mid := pos + fwd * look * 0.5
	var best := INF
	var out := la
	for v in others:
		if v.gone:
			continue
		var at := v.position
		var rel := at - pos
		rel.y = 0.0
		var ahead := rel.dot(fwd)
		if ahead <= 0.5 or ahead > best:
			continue
		var standing: bool = absf(v.speed) < 0.8
		var same_way := Defs.dir_of(v.rotation.y).dot(fwd)
		# (one coming head-on closes twice as fast, and two who only drew aside
		# once they were nose to nose met before either had turned)
		if standing or same_way > -0.7:
			var mx := at.x - mid.x
			var mz := at.z - mid.z
			if ahead > look or mx * mx + mz * mz > look * look:
				continue
		elif ahead > look + ONCOMING:
			continue
		if not standing and same_way > 0.3:
			continue  # going our way: followed instead
		var lat := rel.dot(side)
		var clear: float = (me.x + v._hull_size().x) * 0.5 + 1.0
		if absf(lat) > clear or v.aloft():
			continue
		var go := 1.0
		if standing:
			go = -signf(lat) if absf(lat) > 0.3 else 1.0
			var past := pos + fwd * ahead + side * go * clear
			# (a boat's room is open water - which is no way at all for anything on wheels)
			if (not veh.world.nav.boat_ok(past)) if veh.is_boat() else veh.world.nav.vkind_at(past, veh.is_tracked()) == Nav.SOLID:
				go = -go
			veh.avoid_cap = 3.0
		elif ahead > look:
			# (no room to draw aside that far off: he waits till he's nearer)
			var past := pos + fwd * ahead + side * (lat + clear)
			if (not veh.world.nav.boat_ok(past)) if veh.is_boat() else veh.world.nav.vkind_at(past, veh.is_tracked()) == Nav.SOLID:
				continue
		best = ahead
		out = Defs.flat(pos) + fwd * maxf(ahead, 4.0) + side * (lat + go * clear)
	return out


## Drives along pts from index i (see the class notes); returns the index it has got to,
## pts.size() once it's there.
func follow(pts: PackedVector3Array, i: int, dt: float, vmax: float, may_reverse := true, lane := 0.0) -> int:
	var veh := _v
	var n := pts.size()
	if i >= n:
		_coast(dt)
		return i
	# (it stays where it is, facing the way it does, till the move at the end)
	var pos := veh.position
	var yaw := veh.rotation.y
	var tracks := veh.is_tracked()
	vmax *= _going(pos, tracks)
	if veh._foot_mode >= 0:
		vmax = minf(vmax, Soldier.SPEEDS[veh._foot_mode] * veh.world.terrain.speed_mul(pos, false))
	if native_drive and _plan == TurnPlan.FWD and may_reverse and lane == 0.0:
		var got := _down_the_road(pts, i, dt, vmax)
		if got >= 0:
			return got
	var h: Array = veh._handling()
	i = _passed(pts, i)
	var to_end := Defs.flat(pts[n - 1] - pos).length()
	if i >= n - 1 and _done_here(pts, i, to_end):
		_coast(dt)
		return n if absf(veh.speed) < 0.4 else i
	# a long vehicle looks further down the road (and doesn't weave at a crawl)
	var ld0 := maxf(4.0, veh._wheelbase() * 1.4)
	var ld := clampf(ld0 + absf(veh.speed) * 0.9, ld0, 16.0)
	var la := _aim_point(pts, i, ld, lane)
	_replan(pts, i, may_reverse)
	veh.rev = _plan == TurnPlan.REV or (_plan == TurnPlan.KTURN and _kt_back)
	var here := Defs.flat(pos)
	var fwd := Defs.dir_of(yaw)
	var others := others_ahead(fwd)
	if not veh.rev:
		veh.avoid_cap = INF
		if not others.is_empty():
			la = avoid(la, fwd, others)
	var to := la - here
	var err := wrapf(Defs.yaw_of(to) - yaw, -PI, PI)
	if _plan == TurnPlan.REV and may_reverse and _route_left(pts, i) > 15.0 and veh.approach != VehicleApproach.REV:
		# backing out of somewhere too tight to turn: turn round as soon as
		# there's room (looked for once a second)
		_kt_d += dt
		if _kt_d > 1.0:
			_kt_d = 0.0
			_plan = _plan_turn(pts, i)
			_kt_back = false
			_kt_legs = 0
	if _plan == TurnPlan.KTURN:
		_turn_legs(err, dt)
	veh.rev = _plan == TurnPlan.REV or (_plan == TurnPlan.KTURN and _kt_back)
	var swing := _plan == TurnPlan.KTURN and _kt_back  # (backing with the nose swinging round)
	var e := wrapf(err - PI, -PI, PI) if veh.rev else err  # measured from the way it's travelling
	# the arc that runs through the point it's steering for - but a point
	# abaft the beam is steered for as hard as one abeam: sin(e) dwindles
	# back to nothing as it comes round dead astern, and a driver (or a
	# coxswain) with where he's going right behind him puts the wheel over
	# and comes round, rather than keep on away from it
	var kappa := 2.0 * (sin(e) if absf(e) < PI * 0.5 else signf(e)) / maxf(to.length(), 1.0)
	var v_t: float = vmax * (float(h[3]) if veh.rev else 1.0)
	# slow for the bend ahead, and to stop where it's going
	var far := lookahead(pts, i, 18.0) - here
	var bend := absf(wrapf(Defs.yaw_of(far) - yaw - (PI if veh.rev else 0.0), -PI, PI))
	var k_ahead := maxf(absf(kappa), 2.0 * sin(minf(bend, PI * 0.5)) / 18.0)
	v_t = minf(v_t, sqrt(float(h[2]) / maxf(k_ahead, 0.0005)))
	v_t = minf(v_t, sqrt(2.0 * float(h[1]) * maxf(0.0, to_end - 1.5)) + 0.3)
	v_t = _steer(e, err, kappa, swing, tracks, vmax, v_t, h, dt)
	if not veh.rev:
		var free := v_t if others.is_empty() else traffic_limit(fwd, v_t, others)
		v_t = minf(minf(v_t, minf(veh.avoid_cap, veh.column.cap)), free)
	var want := -v_t if veh.rev else v_t
	var speed := veh.speed
	var rate: float = float(h[0]) if absf(want) > absf(speed) and signf(want) == signf(speed + want * 0.001) else float(h[1])
	veh.speed = move_toward(speed, want, rate * dt)
	veh.rotation.y = yaw + veh.yaw_rate * dt
	veh.hull.move_by(Defs.dir_of(veh.rotation.y) * veh.speed, dt)
	return i


## How fast the ground at `p` lets it go (TerrainMap.speed_mul), asked once for
## each square metre it drives over.
func _going(p: Vector3, tracks: bool) -> float:
	var w := _v.world
	var cell := w.terrain.idx_of(p)
	if cell != _going_cell or w.ground_writes != _going_as_of:
		_going_cell = cell
		_going_as_of = w.ground_writes
		_going_mul = w.terrain.speed_mul(p, true, tracks)
	return _going_mul


## The tick's drive down an open road (HullStep, native): where on the route it
## has got to, or -1 if there's more to it than that, and the rest of follow
## must drive it. Both do the same sums.
func _down_the_road(pts: PackedVector3Array, i: int, dt: float, vmax: float) -> int:
	var veh := _v
	if _step == null:
		_step = _fitted()
	var w := veh.world
	w.note_traffic()
	var from := veh.position
	var did := _step.down_the_road(pts, i, from, veh.rotation.y, veh.speed, veh.yaw_rate, vmax, veh.column.cap, _plan_sig, dt)
	if did.is_empty():
		return -1
	veh.rev = false
	veh.speed = did[1]
	veh.yaw_rate = did[2]
	veh.rotation.y = did[3]
	var going := Vector3(did[4], 0.0, did[5])
	if did[8] == 0.0:
		veh.hull.move_by(going, dt)  # (up against something: it scrapes along)
		return int(did[0])
	veh.velocity = going
	var to := Vector3(did[6], 0.0, did[7])
	to.y = w.terrain.landform.height(to)
	veh.position = to
	veh.grounded_at = to
	if did[9] != 0.0:
		veh.hull.clear_from = from
	return int(did[0])


func _fitted() -> HullStep:
	var veh := _v
	var w := veh.world
	var how := veh.motion_profile()
	var out := HullStep.new()
	out.fit(PackedFloat64Array(how.handling as Array), float(how.hull_turn), float(how.hull_accel), veh._wheelbase(), veh._max_steer(),
			veh.is_tracked(), veh._hull_size(), w.nav.step_cells, w.vehicle_traffic, w.combat.standing if w.combat != null else null)
	return out


## Past the points of `pts` from `i` it has reached (or driven by): the
## point it has got to.
func _passed(pts: PackedVector3Array, i: int) -> int:
	var veh := _v
	var n := pts.size()
	var here := veh.position
	here.y = 0.0
	while i < n - 1:
		var pi := pts[i]
		pi.y = 0.0
		var seg := pts[i + 1] - pi
		seg.y = 0.0
		if here.distance_to(pi) < 2.5:
			i += 1
		elif seg.length() > 0.01 and (here - pi).dot(seg) > 0.0 and veh.world.nav.can_step(veh.position, pts[i + 1], true, veh.is_tracked()):
			# (by it, and the next is in plain view: drifted wide at a corner,
			# the corner is still to be got round, not cut across)
			i += 1
		else:
			break
	return i


## At the end of its route (`to_end` m off, at point `i`): near enough, or
## the spot is inside a wheeled hull's turning circle and off to the side.
func _done_here(pts: PackedVector3Array, i: int, to_end: float) -> bool:
	var veh := _v
	var n := pts.size()
	if i >= n - 1 and to_end < 1.8:
		return true
	if i >= n - 1 and not veh.is_tracked() and not veh.is_boat() and to_end < _ground_turn_radius():
		# the spot's within its turning circle and off to the side: steering
		# for it on full lock only circles it for ever. A driver stops where
		# he is, near enough.
		var off_end := absf(wrapf(Defs.yaw_of(Defs.flat(pts[n - 1] - veh.position)) - veh.rotation.y - (PI if veh.rev else 0.0), -PI, PI))
		if off_end > 1.1:
			return true
	return false


## The point it steers for, `ld` m down the route from point `i`: on its
## side of the road (`lane`), and in plain view.
func _aim_point(pts: PackedVector3Array, i: int, ld: float, lane: float) -> Vector3:
	var veh := _v
	var la := lookahead(pts, i, ld)
	if lane != 0.0:
		# keep to the right-hand side of the road
		var rd := lookahead(pts, i, ld + 2.5) - la
		if rd.length() > 0.1:
			la += rd.normalized().cross(Vector3.UP) * lane
	if not veh.world.nav.can_step(veh.position, la, true, veh.is_tracked()):
		la = _clear_lookahead(pts, i, ld)
	return la


## A new route (or none to back along): plan the turn onto it.
func _replan(pts: PackedVector3Array, i: int, may_reverse: bool) -> void:
	if may_reverse:
		var n := pts.size()
		# (a route is known by its first two points: a column's grows at the far end)
		var sig := Vector4(pts[0].x, pts[0].z, pts[mini(1, n - 1)].x, pts[mini(1, n - 1)].z)
		if sig != _plan_sig:
			_plan_sig = sig
			_plan = _plan_turn(pts, i)
			_kt_back = false
			_kt_d = 0.0
			_kt_legs = 0
	else:
		_plan = TurnPlan.FWD


## Turning it for the arc `kappa` (`e` off its way of travel, `err` off
## its nose): skid steer, pivoting for a sharp turn, or steered wheels no
## tighter than full lock (`swing`: backing round on it). Returns `v_t`,
## slowed for the turn.
func _steer(e: float, err: float, kappa: float, swing: bool, tracks: bool, vmax: float, v_t: float, h: Array, dt: float) -> float:
	var veh := _v
	var how := veh.motion_profile()
	var accel := float(how.hull_accel) * dt
	var speed := absf(veh.speed)
	if tracks:
		# skid steer: pivot on the spot for a sharp turn, wider turns at speed
		var turn_most := float(how.hull_turn)
		var ymax := turn_most * (1.0 - 0.45 * clampf(speed / maxf(vmax, 0.1), 0.0, 1.0))
		var turn := kappa * speed
		if absf(e) > 0.9:
			turn = signf(e) * turn_most * 0.75
			v_t = minf(v_t, 0.8)
		veh.yaw_rate = move_toward(veh.yaw_rate, clampf(turn, -ymax, ymax), accel)
	else:
		# steered wheels: no tighter than full lock; slow right down for a hairpin
		var wb := veh._wheelbase()
		var kmax := tan(veh._max_steer()) / wb
		if absf(e) > 1.0:
			# the road doubles back: round on full lock, as fast as the tyres hold it
			v_t = minf(v_t, sqrt(float(h[2]) / kmax))
		var turn := clampf(kappa, -kmax, kmax) * speed
		if swing:
			# backing on full lock the way that brings the nose round to it
			turn = signf(err) * kmax * speed
			v_t = minf(v_t, 2.5)
		# A wheeled hull cannot pivot as its speed crosses zero.
		veh.yaw_rate = clampf(move_toward(veh.yaw_rate, turn, accel), -kmax * speed, kmax * speed)
	return v_t


## Rolling to a stop where it is.
func _coast(dt: float) -> void:
	var veh := _v
	veh.speed = move_toward(veh.speed, 0.0, float(veh._handling()[1]) * dt)
	# (unless the hull is pivoting to a facing: _face drives the turn, and
	# bleeding it off here first held it to a creep of a degree a second)
	if not (veh.face_yaw != INF and veh.is_tracked() and not veh.track_broken and absf(wrapf(veh.face_yaw - veh.rotation.y, -PI, PI)) >= 0.12):
		veh.yaw_rate = move_toward(veh.yaw_rate, 0.0, 2.0 * dt)
	if veh.speed == 0.0 and veh.position == veh.grounded_at:
		veh.velocity = Vector3.ZERO
		return  # (standing where it was set down)
	veh.hull.move_by(Defs.dir_of(veh.rotation.y) * veh.speed, dt)


## (each tick) Along its path, or rolling to a stop, or turning to face the
## threat where it stands.
func drive(dt: float) -> void:
	var veh := _v
	if veh.column.head != null:
		veh.column.tick()
	if veh._route_retry_t > 0.0 and veh.path.is_empty() and not veh.path_pending and not veh.track_broken:
		veh._route_retry_t -= dt
		if veh._route_retry_t <= 0.0:
			veh._request_ground_path(veh.path_destination, 0.5)
	if veh.track_broken or veh.path_i >= veh.path.size() or veh.brain_hold:
		_coast(dt)
		veh._stuck_t = 0.0
		_face(dt)
		return
	# attack-move: halt for steady shots - but close in on men dug into a trench,
	# whom a round from range just bursts over
	if veh.assault and veh._target_ok():
		var halt := 65.0 if veh.vdef.cannon else 50.0
		if veh.target is Soldier and veh.world.terrain.in_trench(veh.target.position) and veh.hp > veh.max_hp * 0.45:
			halt = 32.0
		if Defs.flat(veh.target.position - veh.position).length() < halt:
			_coast(dt)
			veh._stuck_t = 0.0
			_face(dt)
			return
	# watchdog: hung up on something -> back off, turn, and plan again
	veh._stuck_t += dt
	if unstick_t > 0.0:
		unstick_t -= dt
		veh.speed = move_toward(veh.speed, 2.6 * _unstick_way, 8.0 * dt)
		veh.yaw_rate = move_toward(veh.yaw_rate, _unstick_dir * float(veh.motion_profile().hull_turn) * 0.5, float(veh.motion_profile().hull_accel) * dt)
		if not veh.is_tracked():
			var limit := absf(veh.speed) * tan(veh._max_steer()) / veh._wheelbase()
			veh.yaw_rate = clampf(veh.yaw_rate, -limit, limit)
		veh.rotation.y += veh.yaw_rate * dt
		veh.velocity = Defs.dir_of(veh.rotation.y) * veh.speed
		var bp := veh.position + veh.velocity * dt
		if veh.world.nav.can_step(veh.position, bp, true, veh.is_tracked()):
			veh.position = bp
		if unstick_t <= 0.0:
			veh._request_ground_path(veh.path[veh.path.size() - 1], 0.0)
			veh.path_i = 0
			veh._stuck_t = 0.0
			veh._stuck_p = veh.position
		return
	var circling := no_progress(veh.path_i, veh.path[mini(veh.path_i, veh.path.size() - 1)], dt)
	if veh._stuck_t > 3.0 or circling:
		# (a tank pivoting on the spot is going somewhere, if not anywhere yet)
		if circling or Defs.flat(veh.position - veh._stuck_p).length() < 1.2 and absf(wrapf(veh.rotation.y - _stuck_yaw, -PI, PI)) < 0.5:
			if _spot_taken():
				veh.path_i = veh.path.size()
				veh._stuck_t = 0.0
				veh.world.stat("veh_pulled_up")
				return
			veh.world.stat("veh_unstick")
			note_stuck()
			unstick_t = 1.6
			# Backing off, the driver swings the nose round towards where the
			# route goes on (the first leg of a three-point turn), not
			# whichever way: the other way only wedges it again further round.
			# If the last try got it nowhere (that way is blocked too), the
			# other way.
			var on := Defs.flat(veh.path[mini(veh.path_i, veh.path.size() - 1)] - veh.position)
			var off := wrapf(Defs.yaw_of(on) - veh.rotation.y, -PI, PI) if on.length() > 0.5 else 0.0
			if Defs.flat(veh.position - _unstick_from).length() < 0.5:
				_unstick_dir = -_unstick_dir
			elif absf(off) > 0.15:
				_unstick_dir = signf(off)
			else:
				_unstick_dir = 1.0 if veh.world.rng.randf() < 0.5 else -1.0
			_unstick_from = veh.position
			# (backing in, hung up, it pulls forward out of it: backing off
			# further only presses it harder into what it's backed against)
			_unstick_way = 1.0 if veh.rev else -1.0
		veh._stuck_t = 0.0
		veh._stuck_p = veh.position
		_stuck_yaw = veh.rotation.y
	veh.path_i = follow(veh.path, veh.path_i, dt, veh._top_speed)
	# shove soldiers out of the way
	var front := veh.position + Defs.dir_of(veh.rotation.y) * 2.5
	for s in veh.world.soldiers_near(front, 2.6):
		if s.life == Soldier.Life.HIDDEN or s.flinging:
			continue
		var push := Defs.flat(s.position - veh.position)
		var side := Defs.dir_of(veh.rotation.y).cross(Vector3.UP)
		var dir := side if push.dot(side) > 0.0 else -side
		var np: Vector3 = s.position + dir * 3.0 * dt
		if veh.world.nav.walkable(np):
			s.position = np


## Pulled up against a vehicle that stands where it was told to go: it's as
## near as it will get, and stops there.
func _spot_taken() -> bool:
	var veh := _v
	var other := veh.hull.met
	if other == null or not is_instance_valid(other) or other.gone or absf(other.speed) > 0.5:
		return false
	var spot := veh.path[veh.path.size() - 1]
	var reach := (veh._hull_size().z + other._hull_size().z) * 0.5 + 2.0
	return Defs.flat(spot - veh.position).length() < reach and Defs.flat(spot - other.position).length() < reach


## Standing still: a tracked hull turns on the spot to put its front plate
## (the thickest armour) towards the threat the crew's watching (see VehicleBrain).
func _face(dt: float) -> void:
	var veh := _v
	if veh.face_yaw == INF or veh.track_broken or not veh.is_tracked() or absf(veh.speed) > 0.5:
		return
	var e := wrapf(veh.face_yaw - veh.rotation.y, -PI, PI)
	if absf(e) < 0.12:
		return
	var next := VehicleMotion.slew(veh.rotation.y, veh.yaw_rate, veh.face_yaw,
		float(veh.motion_profile().hull_turn) * 0.6, float(veh.motion_profile().hull_accel), dt)
	var step := wrapf(next.x - veh.rotation.y, -PI, PI)
	veh.yaw_rate = next.y
	veh.rotation.y += step
	if veh.base() != "tank":
		veh.turret_yaw -= step  # tanks stabilize across every driving manoeuvre in sim()


## The watchdogs' last resort. A route keeps a vehicle's middle a pad's width
## off a building, and a long hull swung across a corner can still touch it:
## backing off and planning again finds the same way past, and it touches
## again. The third time in one spot, it's let squeeze past the one thing it
## keeps meeting for a few seconds, as a driver would scrape by, rather than
## sit there for the rest of the battle.
func note_stuck() -> void:
	var veh := _v
	if _stuck_at != Vector3.INF and Defs.flat(veh.position - _stuck_at).length() < 4.0:
		_stuck_n += 1
	else:
		_stuck_n = 1
		_stuck_at = veh.position
	# (another vehicle may yet move, and going through one looks far worse than
	# grazing a corner: only when it has tried for half a minute)
	if _stuck_n >= (6 if veh.hull.met != null else 3) and veh.hull.last_block != 0:
		veh.hull.squeeze_past()
		_stuck_n = 0
		veh.world.stat("veh_squeeze")


## Shunting to and fro (a three-point turn that never comes out, backing off
## and driving back into the same corner) moves it more than the watchdogs
## look for, and they never fired: a lorry spent three minutes at a FOB's
## Hesco wall like that. What it isn't doing is getting nearer the end of the
## leg it's on: ten seconds of that and it's stuck, however much it moves.
const CIRCLING_T := 10.0

func no_progress(i: int, nxt: Vector3, dt: float) -> bool:
	var veh := _v
	var d := Defs.flat(nxt - veh.position).length()
	if i != _prog_i or d < _prog_d - 1.0:
		_prog_i = i
		_prog_d = d
		_prog_t = 0.0
		return false
	# (only while it's under way: one waiting - for a gun to stow, a column
	# to close up - is the other watchdogs' business)
	if absf(veh.speed) > 0.5:
		_prog_t += dt
	if _prog_t < CIRCLING_T:
		return false
	_prog_t = 0.0
	_prog_d = d
	veh.world.stat("veh_circling")
	return true
