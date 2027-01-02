class_name BlastThrow
extends RefCounted
## A blast throws him off his feet, as he sees it: his head snapped back and
## rolled over while he's in the air, the ground coming up hard, a moment on it,
## and up again onto his feet with his weapon back in his shoulder. The host
## throws him (SoldierWounds.fling_from) and has him down for as long (`UP`).

const UP := 1.15  # from hitting the ground to being on his feet and able to do anything (s)

const EASE := RifleReload.EASE
const BLOW := RifleReload.BLOW
const AWAY := RifleReload.AWAY

## In the air: [when (s), how far his eyes sink (m), how his head's turned
## (pitch, yaw, roll), how it gets there].
const ALOFT := [
	[0.0, 0.0, Vector3.ZERO, EASE],
	[0.16, 0.1, Vector3(0.24, 0.03, 0.14), AWAY],
	[0.55, 0.5, Vector3(0.3, 0.05, 0.3), EASE],
]
## And from the moment he hits the ground, from wherever that left him.
const DOWN := [
	[0.0, 0.0, Vector3.ZERO, EASE],
	[0.07, 1.12, Vector3(0.34, 0.06, 0.42), BLOW],
	[0.17, 1.02, Vector3(0.22, 0.03, 0.34), AWAY],
	[0.45, 1.06, Vector3(0.12, -0.02, 0.26), EASE],
	# (pushed up in one heave: he doesn't stop half way)
	[0.8, 0.52, Vector3(0.055, -0.01, 0.12), BLOW],
	[UP, 0.0, Vector3.ZERO, AWAY],
]
const LOWEST := 0.34  # his eyes off the ground at the least (m)

var t := -1.0  # how long in the air (s; -1: he isn't)
var down_t := -1.0  # and how long since he came down
var side := 1.0  # which way he's rolled over: 1 to his left, -1 to his right
var _sunk := 0.0  # where the air left him
var _tipped := Vector3.ZERO


func busy() -> bool:
	return t >= 0.0 or down_t >= 0.0


func drop() -> void:
	t = -1.0
	down_t = -1.0


## `dt` on, `aloft` while the blast has him. True the moment he hits the ground.
func run(dt: float, aloft: bool) -> bool:
	if aloft:
		if t < 0.0:
			t = 0.0
			down_t = -1.0
		t += dt
		return false
	if t >= 0.0:
		_sunk = sunk()
		_tipped = tipped()
		t = -1.0
		down_t = 0.0
		return true
	if down_t >= 0.0:
		down_t += dt
		if down_t >= UP:
			down_t = -1.0
	return false


## How far down his eyes are (m).
func sunk() -> float:
	if t >= 0.0:
		var i := RifleReload.step_of(ALOFT, t)
		return lerpf(ALOFT[i - 1][1], ALOFT[i][1], RifleReload.along(ALOFT, i, t))
	if down_t < 0.0:
		return 0.0
	var j := RifleReload.step_of(DOWN, down_t)
	return lerpf(_sunk if j == 1 else float(DOWN[j - 1][1]), DOWN[j][1], RifleReload.along(DOWN, j, down_t))


## How his head's turned off where he looks (pitch, yaw, roll).
func tipped() -> Vector3:
	var by := Vector3(1.0, side, side)
	if t >= 0.0:
		var i := RifleReload.step_of(ALOFT, t)
		return (ALOFT[i - 1][2] as Vector3).lerp(ALOFT[i][2], RifleReload.along(ALOFT, i, t)) * by
	if down_t < 0.0:
		return Vector3.ZERO
	var j := RifleReload.step_of(DOWN, down_t)
	return (_tipped if j == 1 else (DOWN[j - 1][2] as Vector3) * by).lerp((DOWN[j][2] as Vector3) * by, RifleReload.along(DOWN, j, down_t))


## Whether his weapon's knocked out of the way of his eyes: from the blast till
## he's getting his feet under him.
func disarmed() -> bool:
	return t >= 0.0 or down_t >= 0.0 and down_t < 0.62
