class_name HitReflex
extends RefCounted
## A man hit who keeps his feet and his fight: what his body does about it, laid
## over whatever he was doing. The blow turns him and rocks him back, his head
## ducks, a struck leg gives for a moment, and if his hands are free the near one
## goes to the place. A little later it's only a limp. Timed as NervousSystem
## times a man going down; drawn only, his aim and his pace are the battle's.

const LASTS := 1.9  # before he has himself in hand (s)
const LIMPS := 6.0  # after a round in the leg

var part := NervousSystem.Part.CHEST
var strength := 0.0
var away := Vector3.ZERO  # the way the blow went, in his own axes
var age := INF
## His hands are on something that won't wait (firing, reloading): no clutching.
var busy := false
var _clutch := 0.0
var _turned := 1.0  # which shoulder went back


## Hit again before he's over the last: the harder of the two is the one he feels.
func take(hit_part: NervousSystem.Part, hard: float, way: Vector3) -> void:
	if age < 0.25 and hard < strength:
		return
	part = hit_part
	strength = clampf(hard, 0.3, 1.0)
	away = Defs.flat(way).normalized()
	age = 0.0
	match part:
		NervousSystem.Part.LEFT_ARM: _turned = 1.0
		NervousSystem.Part.RIGHT_ARM: _turned = -1.0
		_: _turned = 1.0 if away.x >= 0.0 else -1.0


func clear() -> void:
	age = INF
	strength = 0.0
	_clutch = 0.0


func active() -> bool:
	return age < LIMPS


func step(dt: float) -> void:
	age += dt
	var goes := not busy and age > NervousSystem.REACT and age < lerpf(0.9, LASTS - 0.3, strength) and part != NervousSystem.Part.HEAD
	_clutch = move_toward(_clutch, 1.0 if goes else 0.0, dt * (4.5 if goes else 5.0))


## The blow itself: there in a few hundredths, gone in half a second.
func rocked() -> float:
	return strength * smoothstep(0.0, 0.05, age) * (1.0 - smoothstep(0.1, 0.55, age))


## The startle: he hunches and ducks.
func ducked() -> float:
	return lerpf(0.5, 1.0, strength) * smoothstep(NervousSystem.STARTLE, 0.16, age) * (1.0 - smoothstep(0.3, 0.9, age))


## How far the hand has left the rifle for the wound.
func clutching() -> float:
	return smoothstep(0.0, 1.0, _clutch)


func leg_hit() -> bool:
	return part == NervousSystem.Part.LEFT_LEG or part == NervousSystem.Part.RIGHT_LEG


## Where his pelvis goes, in his own axes (his boots stay where they are).
func pelvis(stride: float) -> Vector3:
	var gives := strength * 0.17 * smoothstep(NervousSystem.WITHDRAW, 0.14, age) * (1.0 - smoothstep(0.3, 0.85, age)) if leg_hit() else 0.0
	var at := away * rocked() * 0.09 + Vector3.DOWN * (gives + ducked() * 0.06)
	if leg_hit():
		# the bad leg's step is a short, sinking one
		var side := 0.0 if part == NervousSystem.Part.LEFT_LEG else PI
		at.y -= maxf(0.0, sin(stride * TAU + side)) * 0.05 * (1.0 - smoothstep(LIMPS * 0.5, LIMPS, age))
	return at


## His trunk: bent by `x`, turned by `y`, tipped by `z`.
func trunk() -> Vector3:
	var hunch := ducked() * (0.34 if part == NervousSystem.Part.BELLY else 0.2) + clutching() * (0.22 if part != NervousSystem.Part.CHEST else 0.1)
	return Vector3(-hunch + away.z * rocked() * 0.22, _turned * rocked() * (0.55 if part != NervousSystem.Part.BELLY else 0.2), -away.x * rocked() * 0.2)


func head() -> Vector3:
	return Vector3(-0.35 * ducked() + away.z * rocked() * 0.2 - clutching() * 0.15, 0.0, 0.0)
