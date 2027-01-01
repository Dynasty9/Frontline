class_name HandSignal
extends RefCounted
## What his free hand does for a moment as he tells the others something, a
## finger thrown out at the spot he marks, two fingers to his headset as he
## calls for supplies, or as he shoves open a door he comes to. It leaves his weapon for that long and goes back to it. His own
## view only, and dropped at once for anything he needs the hand for.

const EASE := RifleReload.EASE
const BLOW := RifleReload.BLOW
const AWAY := RifleReload.AWAY

## Each: his hand in the view's frame, [when (s), where its wrist is, how it's
## turned (pitch, yaw, roll), how far it's off his weapon and shaped to the
## signal, how it gets there].
const SIGNALS := {
	# drawn back a little, thrown out at it, a second smaller jab, and home
	"point": [
		[0.0, Vector3(-0.13, -0.17, -0.34), Vector3(0.3, 0.05, 0.5), 0.0, EASE],
		[0.13, Vector3(-0.13, -0.12, -0.26), Vector3(0.7, 0.0, 0.5), 0.9, AWAY],
		[0.23, Vector3(-0.1, -0.075, -0.37), Vector3(0.2, -0.05, 0.3), 1.0, BLOW],
		[0.33, Vector3(-0.105, -0.08, -0.335), Vector3(0.3, -0.04, 0.33), 1.0, EASE],
		[0.42, Vector3(-0.098, -0.075, -0.375), Vector3(0.19, -0.05, 0.3), 1.0, BLOW],
		[0.56, Vector3(-0.105, -0.085, -0.36), Vector3(0.22, -0.03, 0.33), 1.0, EASE],
		[0.8, Vector3(-0.14, -0.19, -0.34), Vector3(0.25, 0.05, 0.4), 0.0, EASE],
	],
	# up past the edge of his view to his ear, held there while he speaks
	"call": [
		[0.0, Vector3(-0.14, -0.18, -0.34), Vector3(0.4, 0.05, 0.5), 0.0, EASE],
		[0.18, Vector3(-0.19, -0.1, -0.27), Vector3(1.0, 0.1, 0.6), 1.0, AWAY],
		[0.34, Vector3(-0.3, -0.07, -0.2), Vector3(1.35, 0.1, 0.5), 1.0, EASE],
		[1.0, Vector3(-0.3, -0.075, -0.2), Vector3(1.32, 0.1, 0.5), 1.0, EASE],
		[1.3, Vector3(-0.15, -0.19, -0.33), Vector3(0.3, 0.05, 0.4), 0.0, EASE],
	],
	# flat on the door and straight through with it, his weight behind it
	"shove": [
		[0.0, Vector3(-0.13, -0.17, -0.32), Vector3(0.5, 0.05, 0.4), 0.0, EASE],
		[0.1, Vector3(-0.11, -0.11, -0.3), Vector3(1.0, 0.0, 0.25), 1.0, AWAY],
		[0.26, Vector3(-0.1, -0.085, -0.45), Vector3(0.95, -0.1, 0.15), 1.0, BLOW],
		[0.42, Vector3(-0.16, -0.1, -0.42), Vector3(0.9, 0.2, 0.3), 1.0, EASE],
		[0.66, Vector3(-0.16, -0.2, -0.33), Vector3(0.3, 0.1, 0.4), 0.0, EASE],
	],
}
## The weapon meanwhile, in one hand: its muzzle sinks a little to the left.
const HELD := [Vector3(0.012, -0.012, 0.02), Vector3(-0.04, 0.05, -0.1)]

var what := ""  # the signal he's giving ("": none)
var at := 0.0  # and how long he has been (s)
var _shapes: Dictionary[String, FirstPersonArms.Hold] = {}


func give(signal_name: String) -> void:
	what = signal_name
	at = 0.0


func stop() -> void:
	what = ""


## Runs it on, and how that moves and turns the weapon.
func turn(dt: float) -> Array[Vector3]:
	if what == "":
		return [Vector3.ZERO, Vector3.ZERO]
	var rows: Array = SIGNALS[what]
	at += dt
	if at >= float(rows[-1][0]):
		stop()
		return [Vector3.ZERO, Vector3.ZERO]
	var off := _off(rows)
	return [(HELD[0] as Vector3) * off, (HELD[1] as Vector3) * off]


## Puts the hand there, from wherever it is on the weapon this frame.
func work(hands: CommanderHands) -> void:
	if what == "" or hands.support == null:
		return
	var rows: Array = SIGNALS[what]
	var i := RifleReload.step_of(rows, at)
	var u := RifleReload.along(rows, i, at)
	var where := (rows[i - 1][1] as Vector3).lerp(rows[i][1], u)
	var way := (rows[i - 1][2] as Vector3).lerp(rows[i][2], u)
	var off := _off(rows)
	var there := hands.gun.transform.affine_inverse() * Transform3D(Basis.from_euler(way), where)
	hands.support.transform = CommanderHands.between(hands.support.transform, there, clampf(off, 0.0, 1.0))
	hands.support.bend(hands.holds.toward(_shape(), clampf(off, 0.0, 1.0)))


func _off(rows: Array) -> float:
	var i := RifleReload.step_of(rows, at)
	return lerpf(rows[i - 1][3], rows[i][3], RifleReload.along(rows, i, at))


## The first finger straight (two of them at his headset), the rest shut; flat
## on a door.
func _shape() -> FirstPersonArms.Hold:
	if not _shapes.has(what):
		var straight := FirstPersonArms.hold("open")
		var made := FirstPersonArms.hold("m67 ring").toward(straight, 0.0)
		if what == "shove":
			made = straight.toward(straight, 0.0)
			made.bones[0] = Quaternion(Vector3.RIGHT, 0.35)
			_shapes[what] = made
			return made
		made.bones[0] = straight.bones[0]
		for bone in range(1, 4 if what == "point" else 7):
			made.bones[bone] = Quaternion.IDENTITY.slerp(straight.bones[bone], 0.3)
		_shapes[what] = made
	return _shapes[what]
