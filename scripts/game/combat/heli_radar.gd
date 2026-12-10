class_name HeliRadar
extends RefCounted
## An attack helicopter's fire-control radar, the dome over her rotor (the
## Longbow's, the Mi-28N's): a millimetre-wave set that sees vehicles, not
## men. Ground targets it finds in a sector ahead of the nose, forty-five
## degrees either side; aircraft all the way round (it scans the sky in a
## full circle). What moves it picks out to its full reach, what sits still
## only nearer in (the clutter of the ground hides a parked hull), and
## nothing behind a hill: the dome must see it.
##
## Whatever it finds goes over the data link to her side, as a radar
## vehicle's contacts do (`Vehicle.radar_mask`, the way AirDefence shows
## aircraft): for a couple of seconds after each sweep the side sees it.
## `vdef.fcr` is its reach (m); only a helicopter in the air sweeps.

const SECTOR := 0.7071068  # cos 45 degrees: the ground sector's half-width
const STILL_REACH := 0.7  # a stationary hull is found this share of the reach out
const MOVING := 0.6  # m/s: moving fast enough for the radar's Doppler to pick it out
const HOLD := 2.0  # s a contact stays with the side after a sweep finds it
const MAST := 0.5  # m over the top of the hull: where the dome sits


## How far `v`'s radar reaches (m); nothing for one without.
static func reach(v: Vehicle) -> float:
	return float(v.vdef.get("fcr", 0.0))


## Where the dome is, over the rotor head.
static func mast(v: Vehicle) -> Vector3:
	return v.position + Vector3(0.0, v._hull_size().y + MAST, 0.0)


## Whether the radar of `v` (dome at `from`, nose along `fwd`) can find `e`.
## No sight line is tested here: that is the dearest part, and the caller
## does it last.
static func in_cover(v: Vehicle, e: Vehicle, fwd: Vector3, r: float) -> bool:
	var d := Defs.flat(e.position - v.position)
	var dist := d.length()
	if dist > r or dist < 1.0:
		return false
	if e.is_air():
		return true  # (the air mode looks all the way round)
	if d.dot(fwd) < dist * SECTOR:
		return false
	return dist <= r * STILL_REACH or moving(e)


## Fast enough for the radar to see it move.
static func moving(e: Vehicle) -> bool:
	return absf(e.speed) > MOVING or Defs.flat(e.velocity).length() > MOVING


## (server) One sweep: every enemy vehicle the radar finds is shown to her
## side for the next `HOLD` seconds. Returns how many it found.
static func sweep(v: Vehicle) -> int:
	var r := reach(v)
	if r <= 0.0 or v.team < 0 or not v.is_air():
		return 0
	var w := v.world
	var from := mast(v)
	var fwd := Defs.dir_of(v.rotation.y)
	var found := 0
	for e: Vehicle in w.vehicles_near(v.position, r):
		if e == v or e.gone or e.team < 0 or e.team == v.team:
			continue
		if not in_cover(v, e, fwd, r):
			continue
		if w.terrain != null and not w.terrain.ray_ground(from, e.center_point()).is_empty():
			continue
		if w.time >= e.radar_t:
			e.radar_mask = 0
		e.radar_mask |= 1 << v.team
		e.radar_t = w.time + HOLD
		found += 1
	return found
