class_name WallHand
extends RefCounted
## His free hand as he goes over something low: off his weapon, planted on the
## top of it, his weight on it as he comes up and over, and back. It's his own
## view only, drawn for as long as it takes whatever the wall.

const LASTS := 0.62  # (s)
const PLANTED := 0.13  # when his palm comes down on it

const EASE := RifleReload.EASE
const BLOW := RifleReload.BLOW
const AWAY := RifleReload.AWAY

## His hand in the view's frame: [when (s), where its wrist is, how it's turned
## (pitch, yaw, roll), how far it's off his weapon and flat, how it gets there].
## Down, it stays where it is on the wall while he goes past it.
const HAND := [
	[0.0, Vector3(-0.16, -0.2, -0.36), Vector3(0.5, 0.1, 0.3), 0.0, EASE],
	[PLANTED, Vector3(-0.15, -0.165, -0.47), Vector3(0.12, -0.32, 0.1), 1.0, BLOW],
	[0.36, Vector3(-0.17, -0.205, -0.34), Vector3(0.3, -0.42, 0.14), 1.0, EASE],
	[0.46, Vector3(-0.19, -0.25, -0.31), Vector3(0.25, -0.2, 0.3), 0.75, EASE],
	[LASTS, Vector3(-0.16, -0.24, -0.34), Vector3(0.2, 0.0, 0.3), 0.0, EASE],
]
## The weapon held off to his right meanwhile, its muzzle up (as RifleReload's tables are).
const WEAPON := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.14, Vector3(0.05, 0.0, 0.03), Vector3(0.3, -0.16, -0.3), AWAY],
	[0.36, Vector3(0.05, -0.03, 0.05), Vector3(0.42, -0.2, -0.38), EASE],
	[LASTS, Vector3.ZERO, Vector3.ZERO, EASE],
]
const WRIST := 0.25  # how far his hand is bent back on his forearm (rad)


## How the weapon is moved and turned for it, `at` seconds in (-1: he isn't).
static func turn(at: float) -> Array:
	if at < 0.0:
		return [Vector3.ZERO, Vector3.ZERO]
	var i := RifleReload.step_of(WEAPON, at)
	var u := RifleReload.along(WEAPON, i, at)
	return [(WEAPON[i - 1][1] as Vector3).lerp(WEAPON[i][1], u), (WEAPON[i - 1][2] as Vector3).lerp(WEAPON[i][2], u)]


## Puts the hand there, from wherever it is on the weapon this frame.
static func work(hands: CommanderHands, at: float) -> void:
	if at < 0.0 or hands.support == null:
		return
	var i := RifleReload.step_of(HAND, at)
	var u := RifleReload.along(HAND, i, at)
	var where := (HAND[i - 1][1] as Vector3).lerp(HAND[i][1], u)
	var way := (HAND[i - 1][2] as Vector3).lerp(HAND[i][2], u)
	var off := lerpf(HAND[i - 1][3], HAND[i][3], u)
	var there := hands.gun.transform.affine_inverse() * Transform3D(Basis.from_euler(way), where)
	hands.support.transform = CommanderHands.between(hands.support.transform, there, off)
	var flat := FirstPersonArms.hold("open").mirrored()
	flat.bones[0] = Quaternion(Vector3.RIGHT, WRIST)
	hands.support.bend(hands.holds.toward(flat, off))


## How he tips to it as his weight goes on that arm (rad), 0 when he isn't.
static func tip(at: float) -> float:
	return 0.0 if at < 0.0 else sin(PI * smoothstep(0.0, LASTS, at)) * 0.045
