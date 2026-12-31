class_name SnapshotPath
extends RefCounted
## The way between the places the host says something is, for the one pair of
## eyes that rides on it. Easing toward the last word (Entity.net_smooth) is
## fast just after it comes and slow just before the next: unseen on a man
## across the field, but a view carried that way shivers at the rate of the
## words. Here each one is walked to at an even pace, in the time words take.

const JUMP := 8.0  # further than this at once he was put there, not walked (m)
const STOOD := 0.25  # a longer silence than this says he stood still, not how often words come (s)

var at := Vector3.INF
var _from := Vector3.ZERO
var _to := Vector3.INF
var _t := 0.0  # since the last word (s)
var _every := 1.0 / 30.0  # how long words take to come (s)


## Where he is `dt` on, the host's latest word being `told`.
func follow(told: Vector3, dt: float) -> Vector3:
	_t += dt
	if at == Vector3.INF or at.distance_squared_to(told) > JUMP * JUMP:
		at = told
		_from = told
		_to = told
		_t = 0.0
		return at
	if told != _to:
		if _t < STOOD:
			_every = lerpf(_every, maxf(_t, 0.01), 0.15)
		_from = at
		_to = told
		_t = dt
	# (a little longer than they take, so a late one finds him still going)
	at = _from.lerp(_to, clampf(_t / (_every * 1.15), 0.0, 1.0))
	return at
