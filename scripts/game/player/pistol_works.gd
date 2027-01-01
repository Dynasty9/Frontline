class_name PistolWorks
extends RifleReload
## The pistol in the player's own hands (`CommanderHands`), and all that he does
## with it: its slide thrown back by every round and left standing open by the
## last; the empty magazine let fall as he reaches for the next, that one
## started in the grip and slammed home with the heel of his hand; then, shot
## dry, his hand over the top of the slide to haul it back and let it fly.
## Two ways to change it and the same tables against time as a rifle's.

## Out of the bottom of the grip, along the magazine.
const DOWN := Vector3(0.0, -0.9563, 0.2924)
const SLIDE_BACK := 0.045  # how far it runs (m)
const LOCKED := 0.92  # and of that, where it's caught open
const CYCLE := 0.075  # back and home again after a round (s)
## The hammer turns about this, and stays this far back once anything has cocked it (rad).
const HAMMER := Vector3(0.0, 0.054, 0.047)
const COCKED := 0.72
## The catch that holds the slide, about its front end.
const CATCH := Vector3(0.0, 0.0452, -0.030)
const CAUGHT := -0.1

## The pistol, laid out as a rifle's are.
const KEPT_PISTOL := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.13, Vector3(-0.035, 0.1, 0.03), Vector3(0.34, 0.1, -0.4), EASE],
	[0.2, Vector3(-0.04, 0.09, 0.025), Vector3(0.22, 0.14, -0.6), BLOW],
	[0.36, Vector3(-0.05, 0.122, 0.045), Vector3(0.4, 0.15, -0.5), AWAY],
	[0.62, Vector3(-0.05, 0.125, 0.045), Vector3(0.43, 0.14, -0.46), EASE],
	[0.7, Vector3(-0.045, 0.11, 0.04), Vector3(0.38, 0.12, -0.42), EASE],
	[0.94, Vector3.ZERO, Vector3.ZERO, EASE],
	[1.0, Vector3.ZERO, Vector3.ZERO, EASE],
]
const DRY_PISTOL := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.09, Vector3(-0.035, 0.1, 0.03), Vector3(0.34, 0.1, -0.4), EASE],
	[0.15, Vector3(-0.04, 0.09, 0.025), Vector3(0.2, 0.14, -0.64), BLOW],
	[0.28, Vector3(-0.05, 0.122, 0.045), Vector3(0.4, 0.15, -0.5), AWAY],
	[0.49, Vector3(-0.05, 0.125, 0.045), Vector3(0.43, 0.14, -0.46), EASE],
	[0.57, Vector3(-0.05, 0.11, 0.04), Vector3(0.38, 0.1, -0.36), EASE],
	# (its muzzle turned to his left, so that his hand comes over it straight from his elbow)
	[0.68, Vector3(-0.015, 0.03, -0.14), Vector3(0.26, 0.32, -0.04), EASE],
	[0.755, Vector3(-0.005, 0.034, -0.105), Vector3(0.3, 0.37, -0.08), BLOW],
	[0.8, Vector3(-0.015, 0.03, -0.12), Vector3(0.14, 0.28, -0.02), AWAY],
	[0.95, Vector3.ZERO, Vector3.ZERO, EASE],
	[1.0, Vector3.ZERO, Vector3.ZERO, EASE],
]

## His other hand: [when, on what (`_on`), how far off its place there, how
## open it is, how it gets there].
enum { GUARD, BOX, HEEL, SLIDE }
const POUCH := Vector3(-0.1, -0.36, 0.05)
const KEPT_OTHER := [
	[0.0, GUARD, Vector3.ZERO, 0.0, EASE],
	[0.09, GUARD, Vector3(-0.045, -0.04, 0.02), 0.6, EASE],
	[0.3, BOX, POUCH, 0.0, EASE],
	[0.35, BOX, POUCH, 0.0, EASE],
	[0.52, BOX, DOWN * 0.094, 0.0, EASE],
	[0.57, BOX, DOWN * 0.066, 0.0, EASE],
	[0.625, HEEL, DOWN * 0.105, 0.0, EASE],
	[0.665, HEEL, Vector3.ZERO, 0.0, BLOW],
	[0.7, HEEL, DOWN * 0.004, 0.0, EASE],
	[0.78, GUARD, Vector3(-0.045, -0.045, 0.01), 0.7, EASE],
	[0.88, GUARD, Vector3.ZERO, 0.0, EASE],
	[1.0, GUARD, Vector3.ZERO, 0.0, EASE],
]
const DRY_OTHER := [
	[0.0, GUARD, Vector3.ZERO, 0.0, EASE],
	[0.06, GUARD, Vector3(-0.045, -0.04, 0.02), 0.6, EASE],
	[0.23, BOX, POUCH, 0.0, EASE],
	[0.27, BOX, POUCH, 0.0, EASE],
	[0.4, BOX, DOWN * 0.094, 0.0, EASE],
	[0.44, BOX, DOWN * 0.066, 0.0, EASE],
	[0.485, HEEL, DOWN * 0.105, 0.0, EASE],
	[0.52, HEEL, Vector3.ZERO, 0.0, BLOW],
	[0.55, HEEL, DOWN * 0.004, 0.0, EASE],
	[0.6, HEEL, Vector3(-0.09, 0.03, 0.02), 0.8, EASE],
	[0.66, SLIDE, Vector3(-0.03, 0.03, SLIDE_BACK), 0.7, EASE],
	[0.69, SLIDE, Vector3(0.0, 0.0, SLIDE_BACK * LOCKED), 0.0, EASE],
	[0.75, SLIDE, Vector3(0.0, 0.0, SLIDE_BACK), 0.0, BLOW],
	[0.775, SLIDE, Vector3(-0.01, 0.022, SLIDE_BACK + 0.028), 0.35, AWAY],
	[0.84, SLIDE, Vector3(-0.09, -0.02, 0.04), 0.8, EASE],
	[0.93, GUARD, Vector3.ZERO, 0.0, EASE],
	[1.0, GUARD, Vector3.ZERO, 0.0, EASE],
]
## A look at it (WeaponLook): the slide drawn back far enough to see the round in it.
const LOOK_OTHER := [
	[0.0, GUARD, Vector3.ZERO, 0.0, EASE],
	[0.4, GUARD, Vector3.ZERO, 0.0, EASE],
	[0.47, GUARD, Vector3(-0.07, 0.03, 0.03), 0.8, EASE],
	[0.54, SLIDE, Vector3(-0.02, 0.03, 0.0), 0.6, EASE],
	[0.58, SLIDE, Vector3.ZERO, 0.0, EASE],
	[0.64, SLIDE, Vector3(0.0, 0.0, SLIDE_BACK * PEEK), 0.0, EASE],
	[0.76, SLIDE, Vector3(0.0, 0.0, SLIDE_BACK * PEEK), 0.0, EASE],
	[0.79, SLIDE, Vector3.ZERO, 0.0, BLOW],
	[0.84, SLIDE, Vector3(-0.05, 0.02, 0.01), 0.7, EASE],
	[0.95, GUARD, Vector3.ZERO, 0.0, EASE],
	[1.0, GUARD, Vector3.ZERO, 0.0, EASE],
]
const PEEK := 0.42

const KEPT_HEARD := [
	[0.16, "own_mag_out", Vector3(0.0, -0.3, 0.5)],
	[0.665, "own_mag_in", Vector3(-0.1, 1.3, 0.5)],
]
const DRY_HEARD := [
	[0.125, "own_mag_out", Vector3(0.0, -0.3, 0.6)],
	[0.52, "own_mag_in", Vector3(-0.12, 1.5, 0.6)],
	[0.75, "own_slide_home", Vector3(-0.9, -0.9, 0.5)],
]
## As a rifle's: when the new one is in his hand, when it's home, when the old
## one goes and how.
const KEPT_BOX := [0.3, 0.665, 0.16, DOWN * 1.5]
const DRY_BOX := [0.23, 0.52, 0.125, DOWN * 1.5]
const STARTED := 0.066  # how far out it's left as he lets go of it to hit it (m)
const FLIES := 0.755  # when he lets the slide go

var slide: Node3D
var hammer: Node3D
var catch: Node3D
var top_round: Node3D
var back := 0.0  # how far back the slide is (0 to 1)
var drawn_back := 0.0  # and how far his own hand has it, looking in
var _cocked := 0.0
var _on: Array[FirstPersonArms.Hold] = []


func _init(of: CommanderHands, parts: Dictionary[String, Node3D]) -> void:
	slide = parts["slide"]
	hammer = parts["bolt"]
	catch = parts["lifter"]
	top_round = parts["shell"]
	# (it goes where the magazine goes: into the one that falls, too)
	top_round.reparent(parts["magazine"], false)
	super(of, false)
	for what: String in ["guard", "magazine", "heel", "slide"]:
		_on.append(FirstPersonArms.hold("pistol " + what))
	_well = 0.105
	_middle = Vector3(0.0, -0.005, 0.018)


func bolt_waits() -> bool:
	return at < FLIES


func _rifle_way() -> Array:
	return DRY_PISTOL if dry else KEPT_PISTOL


func _magazine_when() -> Array:
	return DRY_BOX if dry else KEPT_BOX


## (its slide goes home another way: no catch to slap)
func _slap(_reload: float, _eased := 1.0) -> void:
	pass


func _heard_when() -> Array:
	return DRY_HEARD if dry else KEPT_HEARD


func _both(reload: float, his: bool) -> void:
	hand_along(DRY_OTHER if dry else KEPT_OTHER, reload, smoothstep(0.0, 1.0, much))
	if his:
		var way: Array = DRY_OTHER if dry else KEPT_OTHER
		var i := step_of(way, reload)
		if int(way[i][1]) == BOX:
			hands.magazine.transform = hands.support.transform * _on[BOX].at.affine_inverse()
		else:
			# (left started in the grip; the heel of his hand drives it on)
			var heel := (hands.support.transform.origin - _on[HEEL].at.origin).dot(DOWN)
			hands.magazine.position = DOWN * clampf(heel if int(way[i - 1][1]) == HEEL else STARTED, 0.0, STARTED)
	top_round.visible = not dry or his or reload >= float(_magazine_when()[1])
	if old.get_child_count() > 0:
		(old.get_child(0) as Node3D).visible = not dry


## His other hand `u` of the way along `way`, `eased` of him at it.
func hand_along(way: Array, u: float, eased: float) -> void:
	var i := step_of(way, u)
	var k := along(way, i, u)
	var a: Array = way[i - 1]
	var b: Array = way[i]
	var from := _on[a[1]]
	var to := _on[b[1]]
	var at_a := Transform3D(from.at.basis, from.at.origin + (a[2] as Vector3))
	var at_b := Transform3D(to.at.basis, to.at.origin + (b[2] as Vector3))
	var there := CommanderHands.between(at_a, at_b, k)
	var bent := from.toward(to, k).toward(FirstPersonArms.hold("open"), lerpf(a[3], b[3], k))
	hands.support.transform = CommanderHands.between(hands.holds.at, there, eased) if eased < 1.0 else there
	hands.support.bend(hands.holds.toward(bent, eased))


## He looks it over, `u` of the way through and `much` of him at it.
func looked_over(u: float, at_it: float) -> void:
	hand_along(LOOK_OTHER, u, at_it)
	drawn_back = 0.0
	if u > 0.58 and u < 0.84:
		drawn_back = clampf((hands.support.transform.origin.z - _on[SLIDE].at.origin.z) / SLIDE_BACK, 0.0, PEEK) * at_it


## His other hand comes to it as he brings it up, `away` of the way off still.
func join(away: float) -> void:
	if away <= 0.0:
		return
	var k := smoothstep(0.0, 0.8, away)
	hands.support.transform = Transform3D(hands.holds.at.basis, hands.holds.at.origin + Vector3(-0.13, -0.2, 0.05) * k)
	hands.support.bend(hands.holds.toward(FirstPersonArms.hold("open"), k * 0.7))


## The slide, the hammer it cocks, the catch and the round under it, `since`
## the last round (s).
func run(since: float, empty: bool) -> void:
	back = ViewmodelRifle.bolt_at(since, CYCLE)
	if empty and bolt_waits():
		back = maxf(back, smoothstep(0.0, 0.02, since) * LOCKED)
	if at >= 0.0 and dry:
		if at > 0.69 and at < 0.75:
			back = lerpf(LOCKED, 1.0, (at - 0.69) / 0.06)
		elif at >= 0.75:
			back = 1.0 - smoothstep(0.75, 0.765, at)
	back = maxf(back, drawn_back)
	drawn_back = 0.0
	slide.position.z = back * SLIDE_BACK
	_cocked = maxf(_cocked, minf(back * 2.5, 1.0))
	_about(hammer, HAMMER, _cocked * COCKED)
	_about(catch, CATCH, CAUGHT if empty and bolt_waits() and since > 0.02 else 0.0)
	if at < 0.0:
		top_round.visible = not empty


static func _about(what: Node3D, middle: Vector3, angle: float) -> void:
	var turned := Basis(Vector3.RIGHT, angle)
	what.transform = Transform3D(turned, middle - turned * middle)
