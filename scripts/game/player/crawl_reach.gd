class_name CrawlReach
## His free hand as he crawls: out ahead of him past the muzzle, flat on the
## ground, and his body hauled up to it, over and over, his rifle in the other
## hand shoved forward on its elbow in between. It goes by his stride's phase,
## so the ground passes under his palm as fast as it passes him.

const EASE := RifleReload.EASE
const BLOW := RifleReload.BLOW
const AWAY := RifleReload.AWAY

const PLANTS := 0.5  # where in his stride (0 to 1) his palm comes down, as a footfall does

## His hand in the view's frame, from one planting of it to the next: [how far
## on, where its wrist is, how it's turned (pitch, yaw, roll), how flat it is,
## how it gets there].
const HAND := [
	[0.0, Vector3(-0.17, -0.262, -0.58), Vector3(-0.04, 0.1, 0.0), 1.0, EASE],
	[0.1, Vector3(-0.172, -0.27, -0.53), Vector3(0.0, 0.08, 0.0), 1.0, AWAY],
	[0.46, Vector3(-0.19, -0.3, -0.3), Vector3(0.3, -0.12, 0.1), 0.85, EASE],
	[0.62, Vector3(-0.215, -0.25, -0.28), Vector3(0.4, -0.05, 0.3), 0.6, EASE],
	[0.86, Vector3(-0.19, -0.19, -0.5), Vector3(0.3, 0.05, 0.16), 0.95, EASE],
	[1.0, Vector3(-0.17, -0.262, -0.58), Vector3(-0.04, 0.1, 0.0), 1.0, BLOW],
]
## His weapon meanwhile, off where he drags it: left behind as he hauls, then thrust on ahead.
const WEAPON := [
	[0.0, Vector3(0.012, 0.0, 0.02), Vector3(0.02, 0.02, -0.04), EASE],
	[0.42, Vector3(0.02, -0.02, 0.075), Vector3(0.14, -0.05, -0.12), EASE],
	[0.56, Vector3(0.005, 0.03, 0.03), Vector3(0.17, 0.02, 0.1), EASE],
	[0.74, Vector3(-0.012, -0.012, -0.06), Vector3(-0.03, 0.06, 0.12), BLOW],
	[1.0, Vector3(0.012, 0.0, 0.02), Vector3(0.02, 0.02, -0.04), EASE],
]
const PRESSED := 1.25  # how straight the ground presses his fingers: a little past straight
const WRIST := 0.3  # how far his hand is bent back on his forearm (rad)


## How far he is from one planting of his palm to the next (0 to 1), at `step` of his stride (rad).
static func phase(step: float) -> float:
	return fposmod(step / TAU - PLANTS, 1.0)


## How his weapon is moved and turned for it.
static func turn(step: float) -> Array[Vector3]:
	var at := phase(step)
	var i := RifleReload.step_of(WEAPON, at)
	var u := RifleReload.along(WEAPON, i, at)
	return [(WEAPON[i - 1][1] as Vector3).lerp(WEAPON[i][1], u), (WEAPON[i - 1][2] as Vector3).lerp(WEAPON[i][2], u)]


## Puts his hand there, `much` of the way from wherever it is on his weapon.
static func work(hands: CommanderHands, step: float, much: float) -> void:
	if much <= 0.0 or hands.support == null:
		return
	var at := phase(step)
	var i := RifleReload.step_of(HAND, at)
	var u := RifleReload.along(HAND, i, at)
	var where := (HAND[i - 1][1] as Vector3).lerp(HAND[i][1], u)
	var way := (HAND[i - 1][2] as Vector3).lerp(HAND[i][2], u)
	var eased := smoothstep(0.0, 1.0, much)
	var there := hands.gun.transform.affine_inverse() * Transform3D(Basis.from_euler(way), where)
	hands.support.transform = CommanderHands.between(hands.support.transform, there, eased)
	# (flat as it comes down, his fingers dug in as he pulls on it)
	var flat := FirstPersonArms.hold("bar").toward(FirstPersonArms.hold("open"), lerpf(HAND[i - 1][3], HAND[i][3], u))
	# (the open hand is one in the air, its fingers hanging: on the ground they lie straight out)
	var pressed := PRESSED * clampf(1.0 - absf(wrapf(at, -0.5, 0.5)) / 0.3, 0.0, 1.0)
	for finger in range(1, flat.bones.size()):
		flat.bones[finger] = flat.bones[finger].slerp(Quaternion.IDENTITY, pressed)
	flat.bones[0] = Quaternion(Vector3.RIGHT, WRIST)
	hands.support.bend(hands.holds.toward(flat, eased))


## How his head rolls onto the arm that has his weight (rad).
static func tip(step: float) -> float:
	return sin(TAU * phase(step) + 0.5) * 0.022


## And how far it comes up as he hauls himself along (m).
static func rise(step: float) -> float:
	return (0.5 - 0.5 * cos(2.0 * TAU * phase(step))) * 0.022
