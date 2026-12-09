class_name VehicleApproach
extends RefCounted
## How a crew gets to a spot it has been told to face a given way from: drive
## there nose first, or back in. A tank commander thinks in terms of what the
## enemy sees of him. Driving away from the threat shows it his engine deck
## and thin rear plates the whole way; backing away keeps the glacis towards
## it. So every way of getting there is timed (turning to set off, the drive,
## turning to the facing at the end) and charged for every metre that shows
## the side or rear towards where he was told to face, and the cheapest wins.
##
## Backing is slow (a quarter to a third of the forward speed) and the driver
## is half blind, so it is only weighed for short moves; beyond that the crew
## turns round, drives, and comes round at the end. A tracked hull pivots in
## place for that last turn. A wheeled one can't, so it is given a lead-in:
## the last stretch lined up with the facing (or against it, backing in), and
## it simply arrives the right way round.
##
## The same sum runs on the player's screen (on a straight line, as the route
## isn't known there) to say beforehand which it will be.

const FWD := "fwd"
const REV := "rev"
const PIVOT := "pivot"  # near enough already: it only turns on the spot

## How far each kind of hull will consider backing (m).
const MAX_REV_TRACKED := 60.0
const MAX_REV_WHEELED := 35.0
## Seconds charged for each metre driven with the rear (1) or side (0.5)
## towards the facing, scaled by how much armour there is to protect.
const EXPOSE_S_PER_M := 0.9
## The lead-in a wheeled hull lines up on before the spot (m).
const LEAD_IN := 12.0


## The way to go: FWD, REV or PIVOT. `route` is the way there (flattened
## points after `from`), `yaw` the hull's heading now, `face` the yaw it is
## to end up on. `turn` is the hull's turn rate (rad/s) on the spot (0 for a
## wheeled hull, which turns only as it moves), `v` its forward speed (m/s),
## `rev_frac` its reverse speed as a fraction of that, `armour` 0..1 how
## much its front plate matters.
static func choose(from: Vector3, yaw: float, route: PackedVector3Array, face: float, tracked: bool,
		turn: float, v: float, rev_frac: float, armour: float) -> String:
	var length := route_length(from, route)
	if length < 3.0:
		return PIVOT
	var limit := MAX_REV_TRACKED if tracked else MAX_REV_WHEELED
	if length > limit:
		return FWD
	return REV if cost(from, yaw, route, face, true, tracked, turn, v, rev_frac, armour) \
		< cost(from, yaw, route, face, false, tracked, turn, v, rev_frac, armour) else FWD


## The time it takes, in seconds, plus the exposure charge (see above).
static func cost(from: Vector3, yaw: float, route: PackedVector3Array, face: float, rev: bool, tracked: bool,
		turn: float, v: float, rev_frac: float, armour: float) -> float:
	var flip := PI if rev else 0.0
	var speed := maxf(0.5, v * (rev_frac if rev else 1.0))
	var t := 0.0
	var p := Defs.flat(from)
	var first := INF
	var last := 0.0
	for q3 in route:
		var q := Defs.flat(q3)
		var seg := q - p
		var l := seg.length()
		if l < 0.25:
			continue
		var hull := Defs.yaw_of(seg) + flip  # (the way the nose points along it)
		if first == INF:
			first = hull
		last = hull
		t += l / speed
		# what the facing sees of it: nothing of the rear while the nose is
		# towards it, all of it while driving straight away
		var show := 0.5 - 0.5 * cos(wrapf(hull - face, -PI, PI))
		t += l * show * EXPOSE_S_PER_M * armour
		p = q
	if first == INF:
		return absf(wrapf(face - yaw, -PI, PI)) * _turn_s(tracked, turn)
	t += absf(wrapf(first - yaw, -PI, PI)) * _turn_s(tracked, turn)
	t += absf(wrapf(face - last, -PI, PI)) * _turn_s(tracked, turn)
	return t


## Seconds per radian of turning: a tracked hull on the spot; a wheeled one
## has to shunt (a three-point turn), which costs several times more.
static func _turn_s(tracked: bool, turn: float) -> float:
	if tracked and turn > 0.01:
		return 1.0 / turn
	return 4.0


static func route_length(from: Vector3, route: PackedVector3Array) -> float:
	var l := 0.0
	var p := Defs.flat(from)
	for q in route:
		l += p.distance_to(Defs.flat(q))
		p = Defs.flat(q)
	return l


## The route with its last stretch lined up on the facing: a lead-in point
## LEAD_IN short of the spot, on the side it will be approached from (behind
## the spot for nose first, in front of it for backing in). `clear(a, b)`
## says whether a hull can drive from a to b. Left as it was where the lead-in
## would be blocked, or the route is too short to need one.
static func lead_in(from: Vector3, route: PackedVector3Array, face: float, rev: bool, clear: Callable) -> PackedVector3Array:
	var n := route.size()
	if n == 0 or route_length(from, route) < LEAD_IN * 1.6:
		return route
	var dest := route[n - 1]
	var fd := Defs.dir_of(face)
	var lead := dest + (fd if rev else -fd) * LEAD_IN
	# drop the points that fall inside the lead-in (they'd make it double back)
	var out := PackedVector3Array()
	for k in n - 1:
		if Defs.flat(route[k] - dest).length() > LEAD_IN * 1.2:
			out.append(route[k])
	var prev: Vector3 = out[out.size() - 1] if not out.is_empty() else from
	if not clear.call(prev, lead) or not clear.call(lead, dest):
		return route
	out.append(lead)
	out.append(dest)
	return out
