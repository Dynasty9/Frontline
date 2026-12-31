class_name FirstRaise
extends RefCounted
## His weapon coming up for the first time, as his boots are on the ground or he
## steps out of the barracks: brought up across him and made ready, the M4 by its
## charging handle, the AKM by its bolt, the shotgun by its pump. Anything else
## he's asked to do ends it at once. It's his own view only: the weapon was
## loaded all along, and he's still getting out of his harness meanwhile.

const LASTS := 1.25  # (s)
const EASED := 0.12  # how long it takes him to drop it for something else (s)

const EASE := RifleReload.EASE
const BLOW := RifleReload.BLOW
const AWAY := RifleReload.AWAY

## The M4, off where he holds it (laid out as RifleReload's tables are, in seconds).
const M4_RIFLE := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.3, Vector3(-0.055, 0.105, -0.075), Vector3(0.2, 0.2, -0.42), EASE],
	[0.47, Vector3(-0.055, 0.1, -0.08), Vector3(0.18, 0.22, -0.46), EASE],
	[0.58, Vector3(-0.045, 0.092, -0.045), Vector3(0.25, 0.16, -0.38), BLOW],
	[0.68, Vector3(-0.055, 0.09, -0.075), Vector3(0.13, 0.17, -0.4), AWAY],
	[1.0, Vector3(0.0, 0.004, 0.0), Vector3(0.02, 0.0, 0.0), EASE],
	[LASTS, Vector3.ZERO, Vector3.ZERO, EASE],
]
## His other hand: [when, how far it's off its place on the handle, how much of
## the way there from the handguard, how open it is, how far the handle's drawn].
const M4_HAND := [
	[0.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[0.17, Vector3(-0.06, 0.02, 0.0), 0.4, 0.8, 0.0, EASE],
	[0.4, Vector3(-0.012, 0.016, -0.012), 1.0, 0.45, 0.0, EASE],
	[0.47, Vector3.ZERO, 1.0, 0.0, 0.0, EASE],
	[0.58, Vector3.ZERO, 1.0, 0.0, 1.0, BLOW],
	[0.61, Vector3(-0.004, 0.006, 0.012), 1.0, 0.35, 1.0, AWAY],
	[0.65, Vector3(-0.02, 0.014, 0.1), 1.0, 0.7, 0.0, BLOW],
	[0.8, Vector3(-0.07, 0.0, 0.05), 0.6, 0.8, 0.0, EASE],
	[1.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[LASTS, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
]
const M4_BEATS := [
	[0.55, "own_charge_back", Vector3(0.6, -0.4, 0.5)],
	[0.65, "own_bolt_drop", Vector3(-0.7, 0.5, -0.8)],
]
## The AKM: the end of a change of its magazine shot dry, his trigger hand round
## to the bolt (RifleReload._rack), from and to this far through that.
const AKM_FROM := 0.555
const AKM_TO := 0.945
const AKM_BEGINS := 0.14
const AKM_ENDS := 1.12
const AKM_RIFLE := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.34, Vector3(-0.045, 0.075, -0.035), Vector3(0.14, 0.13, 0.62), EASE],
	[0.64, Vector3(-0.04, 0.07, -0.015), Vector3(0.18, 0.15, 0.72), BLOW],
	[0.8, Vector3(-0.035, 0.055, -0.045), Vector3(0.1, 0.1, 0.5), AWAY],
	[1.15, Vector3.ZERO, Vector3.ZERO, EASE],
	[LASTS, Vector3.ZERO, Vector3.ZERO, EASE],
]
const PUMPED := 0.42  # when he works the shotgun's pump

var hands: CommanderHands
var at := -1.0  # how long he's been at it (s; -1: he isn't)
var much := 0.0  # and how much of him is


func _init(of: CommanderHands) -> void:
	hands = of


func begin() -> void:
	at = 0.0
	much = 1.0


func stop() -> void:
	at = -1.0


## How the weapon is moved and turned for it, `dt` on from the frame before.
func turn(dt: float) -> Array:
	var was := at
	if at >= 0.0:
		at += dt
		_beats(was)
		_last = at
		if at >= LASTS:
			at = -1.0
			much = 0.0
	else:
		much = move_toward(much, 0.0, dt / EASED)
	if much <= 0.0 or hands.pump != null:
		return [Vector3.ZERO, Vector3.ZERO]
	var way: Array = AKM_RIFLE if hands.change.akm else M4_RIFLE
	var i := RifleReload.step_of(way, _last)
	var u := RifleReload.along(way, i, _last)
	return [(way[i - 1][1] as Vector3).lerp(way[i][1], u) * much, (way[i - 1][2] as Vector3).lerp(way[i][2], u) * much]


## His hands and the bolt.
func work() -> void:
	if much <= 0.0 or hands.pump != null:
		return
	var change := hands.change
	if change.akm:
		if at >= 0.0:
			change._rack(remap(clampf(_last, AKM_BEGINS, AKM_ENDS), AKM_BEGINS, AKM_ENDS, AKM_FROM, AKM_TO))
		return
	var i := RifleReload.step_of(M4_HAND, _last)
	var u := RifleReload.along(M4_HAND, i, _last)
	var a: Array = M4_HAND[i - 1]
	var b: Array = M4_HAND[i]
	var on := FirstPersonArms.hold("m4 charge")
	change.drawn = lerpf(a[4], b[4], u) * much
	var there := on.at.translated(Vector3(0.0, 0.0, change.drawn * RifleReload.BOLT_DRAWN))
	var way := lerpf(a[2], b[2], u) * much
	hands.support.transform = CommanderHands.between(hands.holds.at, there, way, (a[1] as Vector3).lerp(b[1], u) * much)
	hands.support.bend(hands.holds.toward(on, way).toward(FirstPersonArms.hold("open").mirrored(), lerpf(a[3], b[3], u) * much))


func _beats(was: float) -> void:
	if hands.pump != null:
		if was < PUMPED and at >= PUMPED:
			hands.pump.rack()
		return
	if hands.change.akm:
		for beat: Array in RifleReload.AKM_DRY_BEATS:
			var when := remap(float(beat[0]), AKM_FROM, AKM_TO, AKM_BEGINS, AKM_ENDS)
			if float(beat[0]) > AKM_FROM and was < when and at >= when:
				_beat(beat)
		return
	for beat: Array in M4_BEATS:
		if was < float(beat[0]) and at >= float(beat[0]):
			_beat(beat)


func _beat(beat: Array) -> void:
	hands.change.sounded.emit(beat[1])
	hands.jolt(beat[2])


var _last := 0.0  # where he was in it last, to put it down from
