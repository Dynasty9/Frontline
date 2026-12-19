class_name Coxswain
extends RefCounted

# The coxswain of a boat under way: helm and engines to take her down her
# route (her hull answers as BoatHull has it), coming about the way there's
# sea room for, picking the route up further on once she's round, going
# astern off the bank she runs onto, and lying to once she's there.

var landing := false  # under way with men aboard: they go ashore where it stops
var _about := 0.0  # the way she's coming about (+1 to the left; 0: the nearer way)
var _rejoin_t := 0.0
var _astern := false  # going astern off the bank (see _back_off)
var _astern_t := 0.0
var _astern_from := Vector3.ZERO  # where she began
var _astern_stop := false  # backed off far enough: taking the way off her
var _tries := 0  # how many times she's gone astern to try again for...
var _tries_for := Vector3.INF  # ...this spot
var _tries_t := -INF  # (when she last did)
var _v: Vehicle


func _init(v: Vehicle) -> void:
	_v = v


## The coxswain: helm and engines to take her on for `to` at `want` m/s
## (stern first, going astern, if it's less than nothing). He steers by the
## way she's really going - skid, current and all - not where her bow points.
func _con(dt: float, to: Vector3, want: float) -> void:
	var v := _v
	var astern := want < 0.0
	var me := Defs.flat(v.position)
	var ground := Defs.flat(v.velocity)
	var course := v.rotation.y + (PI if astern else 0.0)
	if ground.length() > 1.0 and (ground.dot(Defs.dir_of(v.rotation.y)) < 0.0) == astern:
		course = Defs.yaw_of(ground)
	var e := wrapf(Defs.yaw_of(to - me) - course, -PI, PI)
	var turn := 0.0  # the rate of turn he wants
	if absf(e) < PI * 0.5:
		turn = 2.0 * sin(e) * maxf(ground.length(), 1.0) / maxf(me.distance_to(to), 1.0)
	else:
		turn = (_about if _about != 0.0 and not astern else signf(e)) * 10.0  # (hard over)
	# the helm that gives her that: a touch more while she gathers the turn,
	# less - or the other way, meeting her - as she comes up to it
	var flow := v.boat_hull.rudder_flow(v.speed)
	var helm := (2.0 * turn - v.yaw_rate) * v.boat_hull.turn_radius() / flow if absf(flow) > 0.3 else v.boat_hull.rudder
	# and the engines: what holds that speed against the drag, more to gather
	# way, astern to take it off
	var vmax := float(v.vdef.speed)
	var hold := v.boat_hull.drag(want) / float(v.boat_hull.handling()[0]) * (1.0 / float(v.boat_hull.handling()[8]) if astern else 1.0)
	v.boat_hull.tick(dt, hold + (want - v.speed) * 3.0 / vmax, helm)


## How far down her route she looks to steer by: further the faster she's
## going and the slower she answers.
func _ld() -> float:
	var v := _v
	var k: Array = v.boat_hull.handling()
	return clampf(0.8 * v._hull_size().z + absf(v.speed) * (1.0 + float(k[2]) + float(k[4])), 8.0, 45.0)


## How fast she should be going down her route (from point i): for the bends
## ahead - looked for as far off as she'd need to slow for them, which with no
## brakes is a long way - and to stop where she's going (astern, once the
## engines have come round).
func _passage_speed(pts: PackedVector3Array, i: int) -> float:
	var veh := _v
	var k: Array = veh.boat_hull.handling()
	var me := Defs.flat(veh.position)
	var stop := 0.4 * float(k[0])
	var to_end := me.distance_to(Defs.flat(pts[pts.size() - 1]))
	var v := minf(float(veh.vdef.speed), sqrt(2.0 * stop * maxf(0.0, to_end - 2.0 - absf(veh.speed) * float(k[3]))) + 0.4)
	var heading := veh.rotation.y + (PI if veh.rev else 0.0)
	var d := 16.0
	var far := veh.speed * veh.speed / (2.0 * stop) + 16.0
	while d < far * 1.5 and d <= 128.0:
		var bend := absf(wrapf(Defs.yaw_of(veh.driver.lookahead(pts, i, d) - me) - heading, -PI, PI))
		# (the curve through it from here - round hard over for one abaft her beam)
		var kappa := 1.0 / veh.boat_hull.turn_radius() if bend > PI * 0.5 else 2.0 * sin(bend) / d
		var v_bend := sqrt(float(k[5]) / maxf(kappa, 0.0005))
		v = minf(v, sqrt(v_bend * v_bend + 2.0 * stop * maxf(0.0, d - 16.0)))
		d *= 2.0
	return v


## On her way down her route from point path_i: past the points she's reached
## or gone by, then steering for one some way down it at the speed for the
## water ahead (and no more than `cap`). Returns the point she's got to,
## path.size() once she's there.
func _under_way(dt: float, cap := INF) -> int:
	var v := _v
	var pts := v.path
	var n := pts.size()
	var i := v.path_i
	var me := Defs.flat(v.position)
	var reach := maxf(2.5, v._hull_size().z * 0.2)
	while i < n - 1:
		var pi := Defs.flat(pts[i])
		var seg := Defs.flat(pts[i + 1]) - pi
		if me.distance_to(pi) < reach or (seg.length() > 0.01 and (me - pi).dot(seg) > 0.0):
			i += 1
		else:
			break
	var to_end := me.distance_to(Defs.flat(pts[n - 1]))
	if i >= n - 1 and to_end < reach and Defs.flat(v.velocity).length() < 0.6:
		return n
	var la := v.driver.lookahead(pts, i, _ld())
	if not v.world.nav.boat_line(v.position, la):
		la = Defs.flat(pts[i])  # (where her route rounds a point of land she doesn't cut the corner over it)
	# close behind her she backs into it, rather than come about for it
	var err := wrapf(Defs.yaw_of(la - me) - v.rotation.y, -PI, PI)
	if not v.rev and absf(err) > 2.1 and to_end < v.boat_hull.back_in():
		v.rev = true
	elif v.rev and (absf(err) < 1.2 or to_end > v.boat_hull.back_in() + 10.0):
		v.rev = false
	var fwd := Defs.dir_of(v.rotation.y)
	var want := _passage_speed(pts, i)
	if v.rev:
		want = -minf(want, float(v.vdef.speed) * 0.3)
	else:
		var others := v.driver.others_ahead(fwd)
		la = v.driver.avoid(la, fwd, others)
		want = minf(minf(minf(want, cap), v.avoid_cap), v.driver.traffic_limit(fwd, want, others))
	_con(dt, la, want)
	return i


## Under way: down her route - on an attack, fighting at a steady speed (or
## lying to) when there's something in range. A hull with a big turning
## circle comes about the way she has the sea room for (_choose_about) and
## picks her route up further on once she's round (_rejoin); one that runs
## onto the bank goes astern off it (_back_off).
func drive(dt: float) -> void:
	var v := _v
	v.position.y = WaterMap.LEVEL
	v.boat_hull.feel_current(dt)
	if v.path_i >= v.path.size():
		_astern = false
		_tries = 0
		v.boat_hull.lie_to(dt)
		return
	if not v.passengers.is_empty():
		landing = true
	if OS.has_environment("FL_DEBUG_BOAT") and fmod(v.world.time, 2.0) < dt:
		_debug("")
	if _astern:
		_back_off(dt)
		return
	# on an attack she fights at a steady speed rather than stop dead for the
	# shot, as a tank would: a boat lying stopped is a sitting target, her
	# guns are stabilised, and stopping a big hull and getting her going
	# again takes the best part of a minute. But she doesn't steam away from
	# a fight: with the enemy abaft her beam she lies to and fights it out.
	var cap := INF
	if v.assault and v._target_ok() and Defs.flat(v.target.position - v.position).length() < (70.0 if v.vdef.cannon else 58.0):
		var bearing := wrapf(Defs.yaw_of(Defs.flat(v.target.position - v.position)) - v.rotation.y, -PI, PI)
		cap = float(v.vdef.speed) * 0.4 if absf(bearing) < PI * 0.5 else 0.0
	# watchdog: hung up on something without touching the bank - or just not
	# quite settling where she's going (a big hull is hard to put exactly on
	# a spot: close is there)
	v._stuck_t = 0.0 if cap == 0.0 else v._stuck_t + dt
	if v._stuck_t > 4.0:
		if Defs.flat(v.position - v._stuck_p).length() < 1.5:
			if _near_end():
				v.path_i = v.path.size()
				return
			v.world.stat("boat_unstick")
			_tried_for()
			_go_astern()
			return
		v._stuck_t = 0.0
		v._stuck_p = v.position
	_rejoin_t -= dt
	if _rejoin_t <= 0.0:
		_rejoin_t = 1.0
		_rejoin()
	_choose_about()
	v.path_i = _under_way(dt, cap)
	if v.boat_hull.grounded and v.speed > 0.5 and v.path_i < v.path.size():
		# run onto the bank: close to where she's going, that's as far in as
		# she gets, and she's there (a boat landing men runs in till she
		# touches); short of it, she doesn't sit on the sand but goes astern
		if _near_end():
			v.path_i = v.path.size()
		else:
			v.world.stat("boat_aground")
			if OS.has_environment("FL_DEBUG_BOAT"):
				_debug(" aground")
			_tried_for()
			_go_astern()


## (FL_DEBUG_BOAT) where she is, how she's going, and how far down her route.
func _debug(what: String) -> void:
	var v := _v
	print("BOAT t=%.1f %s %d at %s heading %.2f speed %.1f sliding %.1f turning %.2f engines %.2f helm %.2f point %d/%d of a route to %s%s%s" % [
		v.world.time, v.vkind, v.eid, Defs.flat(v.position).snapped(Vector3.ONE * 0.1), wrapf(v.rotation.y, -PI, PI), v.speed, v.boat_hull.sway, v.yaw_rate,
		v.boat_hull.throttle, v.boat_hull.rudder, v.path_i, v.path.size(), Defs.flat(v.path[v.path.size() - 1]).snapped(Vector3.ONE), " (astern)" if _astern else "", what])


## Close to where she's going: within 10 m, or most of her length for a big
## hull - and further each time she's had to go astern and try again for the
## same spot (as close in as she'll get is close enough), up to a few times
## that: further off she's still on her way, working round in narrow water.
func _near_end() -> bool:
	var v := _v
	var end := v.path[v.path.size() - 1]
	var tries := mini(_tries, 3) if end.is_equal_approx(_tries_for) else 0
	return Defs.flat(end - v.position).length() < maxf(10.0, v._hull_size().z * 0.6) * (1 + tries)


## Another go astern to try again for where she's going (a nudge against the
## bank a moment after the last isn't another try: she's working round).
func _tried_for() -> void:
	var v := _v
	var end := v.path[v.path.size() - 1]
	if not end.is_equal_approx(_tries_for):
		_tries = 1
	elif v.world.time - _tries_t > 6.0:
		_tries += 1
	_tries_for = end
	_tries_t = v.world.time


## Having come about (or been pushed off her route), a hull with a big
## turning circle can find the next point of her route out of her reach:
## astern of her, or inside the circle she turns in, so that steering for it
## only takes her round again - back to where the route began. A coxswain
## picks his route up further on instead: the furthest point of it ahead of
## him, wide enough of his turning circle to make for, with open water for
## the turn onto it and the run in.
func _rejoin() -> void:
	var v := _v
	var n := v.path.size()
	var me := Defs.flat(v.position)
	# (within as far as she looks ahead to steer, she's on her route; and
	# backing into a spot astern, there's nothing ahead to pick up)
	if v.path_i >= n - 1 or v.rev or me.distance_to(Defs.flat(v.path[v.path_i])) < _ld():
		return
	var fwd := Defs.dir_of(v.rotation.y)
	var r := v.boat_hull.turn_radius()
	if _in_reach(Defs.flat(v.path[v.path_i]) - me, fwd, r):
		return
	var tries := 0
	for j in range(mini(n - 1, v.path_i + 24), v.path_i, -1):
		var rel := Defs.flat(v.path[j]) - me
		if rel.length() > 150.0 or not _in_reach(rel, fwd, r):
			continue
		if _can_come_round(signf(wrapf(Defs.yaw_of(rel) - v.rotation.y, -PI, PI)), Defs.flat(v.path[j]), PI):
			v.path_i = j
			v.world.stat("boat_rejoin")
			return
		tries += 1
		if tries >= 6:
			return


## Coming about for a point abaft her beam, she goes round on full lock, the
## nearer way for her course - and a big hull's turning circle is a lot of
## water. With the shore in the way of coming round that side, the coxswain
## brings her round the other way, out to sea, if that way's clear.
func _choose_about() -> void:
	var v := _v
	var err := wrapf(Defs.yaw_of(v.driver.lookahead(v.path, v.path_i, _ld()) - Defs.flat(v.position)) - v.rotation.y, -PI, PI)
	# (close behind her she backs into it instead: see _under_way)
	if absf(err) < PI * 0.5 or v.rev or (absf(err) > 2.1 and Defs.flat(v.path[v.path.size() - 1] - v.position).length() < v.boat_hull.back_in()):
		_about = 0.0
	elif _about == 0.0:
		# round towards her course a few turning circles on - not the point
		# she's just missed, which may lie dead astern and either way round
		var course := v.driver.lookahead(v.path, v.path_i, v.boat_hull.turn_radius() * 3.0)
		var ce := wrapf(Defs.yaw_of(course - Defs.flat(v.position)) - v.rotation.y, -PI, PI)
		var s := signf(ce) if absf(ce) < 3.0 else signf(err)
		_about = s
		if not _can_come_round(s, course, TAU) and _can_come_round(-s, course, TAU):
			_about = -s
			v.world.stat("boat_about_seaward")
			if OS.has_environment("FL_DEBUG_BOAT"):
				_debug(" comes about the other way, for sea room")


## Can she come round on full lock to that side (+1 left, -1 right) till
## she's pointing at `to`, and then run in to it, in open water all the way
## for her beam? (Not if she'd go round more than `most` radians first: a
## point inside her turning circle she never comes to point at.)
func _can_come_round(side: float, to: Vector3, most: float) -> bool:
	var v := _v
	var r := v.boat_hull.turn_radius()
	var me := Defs.flat(v.position)
	var c := me + Vector3.UP.cross(Defs.dir_of(v.rotation.y)) * side * r  # what she turns about
	var hw := v._hull_size().x * 0.5
	var step := minf(4.0 / r, 0.3)  # (about 4 m of the turn at a time)
	var p := me
	var a := 0.0
	while a < most:
		var off := wrapf(Defs.yaw_of(to - p) - (v.rotation.y + side * a), -PI, PI)
		if absf(off) < PI * 0.5 and (absf(off) <= step or signf(off) != side):
			# round: she straightens up and runs in (the last length of it
			# may be close by the bank: that's a spot she comes alongside)
			var run := to - p
			var by := to - run.normalized() * minf(run.length(), v._hull_size().z)
			return v.world.nav.boat_line(p, by, hw) and v.world.nav.boat_line(by, to)
		a += step
		var arm := (me - c).rotated(Vector3.UP, side * a)
		p = c + arm
		var out := arm.normalized() * hw
		if not v.world.nav.boat_ok(p) or not v.world.nav.boat_ok(p + out) or not v.world.nav.boat_ok(p - out):
			return false
	return false


## Can she steer straight for a point `rel` off her bow: ahead of her beam,
## and outside the circle she turns in on that side?
static func _in_reach(rel: Vector3, fwd: Vector3, r: float) -> bool:
	var f := rel.dot(fwd)
	var l := absf(rel.dot(fwd.cross(Vector3.UP)))
	return f > 0.0 and f * f + l * l > 2.0 * r * l


## Off the bank she has run onto, or whatever she's hung up on: astern, on
## a fresh course from where she is.
func _go_astern() -> void:
	var v := _v
	v.path = v.world.nav.find_boat_path(v.position, v.path[v.path.size() - 1])
	v.path_i = 0
	_about = 0.0
	_astern = true
	_astern_t = 12.0
	_astern_from = v.position
	_astern_stop = false
	v._stuck_t = 0.0
	v._stuck_p = v.position


## Going astern, swinging her bow round towards her course as she goes: far
## enough to get clear of the bank (a fair way, for a big hull), then till
## she points near enough the way she's going to go ahead for it - or till
## her stern touches too. Then, the way off her, she plans her course again
## from there.
func _back_off(dt: float) -> void:
	var v := _v
	_astern_t -= dt
	var r := v.boat_hull.turn_radius()
	var aim := 0.0
	if not v.path.is_empty():
		aim = wrapf(Defs.yaw_of(v.driver.lookahead(v.path, 0, r * 2.0) - Defs.flat(v.position)) - v.rotation.y, -PI, PI)
	var backed := Defs.flat(v.position - _astern_from).length()
	if backed > r * 1.5 or (backed > maxf(3.0, r * 0.3) and absf(aim) < 0.7) or _astern_t <= 0.0:
		_astern_stop = true
	var vmax := float(v.vdef.speed)
	var want := 0.0 if _astern_stop else -vmax * 0.3
	# (going astern the helm works the other way round, and not for much)
	var flow := v.boat_hull.rudder_flow(v.speed)
	var helm := clampf(aim * 2.0, -1.0, 1.0) * absf(v.speed) / flow if absf(flow) > 0.3 else v.boat_hull.rudder
	v.boat_hull.tick(dt, v.boat_hull.drag(want) / float(v.boat_hull.handling()[0]) * 2.0 + (want - v.speed) * 3.0 / vmax, helm)
	if v.path.is_empty() or (_astern_stop and absf(v.speed) < 0.3) or (v.boat_hull.grounded and v.speed < 0.0) or _astern_t < -8.0:
		_astern = false
		if not v.path.is_empty():
			v.path = v.world.nav.find_boat_path(v.position, v.path[v.path.size() - 1])
			v.path_i = 0
		v._stuck_t = 0.0
		v._stuck_p = v.position
