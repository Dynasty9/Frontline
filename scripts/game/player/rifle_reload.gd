class_name RifleReload
extends RefCounted
## Changing a rifle's magazine, in the player's own hands (`CommanderHands`).
## With rounds left he draws the old one, stows it and seats the next, and the
## rifle is ready. Shot dry he hurries: the old one goes on the ground (the M4's
## drops free as he flicks the rifle over, the AKM's is knocked out with the
## edge of the new one), the new one is driven in with the heel of his hand, and
## then the bolt has to go home: a slap at the M4's catch, or a haul at the
## AKM's handle with the rifle rolled over.
##
## Each is a few tables against how far through it he is (0 to 1): what the
## rifle does, what each hand does, and what happens when.

## What can be heard of it, as it happens: "own_mag_out", "own_mag_in", "own_mag_drop",
## "own_bolt_drop" (the M4's bolt let go), "own_charge_back" and "own_charge_home".
signal sounded(what: String)

## How long it takes, of the time the rifle's data gives (Defs.WEAPONS.reload),
## with rounds left and with none.
const KEPT := 0.82
const DRY := 1.0

## How he gets from one step to the next: easing in and out, gathering speed
## into a blow, or away fast and slowing.
enum { EASE, BLOW, AWAY }

## The rifle, off where he holds it: [when, how far it's moved, how it's turned
## (pitch, yaw, roll), how it gets there].
const M4_KEPT_RIFLE := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.17, Vector3(-0.065, 0.095, -0.04), Vector3(0.3, 0.1, -0.52), EASE],
	[0.25, Vector3(-0.06, 0.08, -0.03), Vector3(0.26, 0.11, -0.45), AWAY],
	# (it sags on his one arm as the other goes down to the pouch, and he rolls the well up to look)
	[0.33, Vector3(-0.05, 0.066, -0.02), Vector3(0.19, 0.05, -0.33), AWAY],
	[0.43, Vector3(-0.082, 0.118, -0.035), Vector3(0.41, 0.17, -0.5), EASE],
	[0.53, Vector3(-0.076, 0.114, -0.03), Vector3(0.38, 0.15, -0.43), EASE],
	[0.62, Vector3(-0.07, 0.1, -0.045), Vector3(0.3, 0.1, -0.5), EASE],
	[0.74, Vector3(-0.055, 0.09, -0.04), Vector3(0.24, 0.08, -0.4), EASE],
	[0.95, Vector3.ZERO, Vector3.ZERO, EASE],
	[1.0, Vector3.ZERO, Vector3.ZERO, EASE],
]
const M4_DRY_RIFLE := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.09, Vector3(-0.035, 0.085, -0.03), Vector3(0.34, -0.02, 0.3), EASE],
	[0.16, Vector3(-0.055, 0.075, -0.045), Vector3(0.2, 0.14, -0.78), BLOW],
	[0.215, Vector3(-0.046, 0.066, -0.028), Vector3(0.19, 0.06, -0.46), AWAY],
	[0.31, Vector3(-0.078, 0.116, -0.035), Vector3(0.4, 0.17, -0.58), EASE],
	[0.43, Vector3(-0.08, 0.12, -0.03), Vector3(0.4, 0.16, -0.42), EASE],
	[0.53, Vector3(-0.07, 0.1, -0.045), Vector3(0.3, 0.1, -0.52), EASE],
	[0.64, Vector3(-0.055, 0.09, -0.06), Vector3(0.2, -0.05, -0.12), EASE],
	[0.72, Vector3(-0.045, 0.08, -0.05), Vector3(0.18, 0.0, -0.2), EASE],
	[0.93, Vector3.ZERO, Vector3.ZERO, EASE],
	[1.0, Vector3.ZERO, Vector3.ZERO, EASE],
]
const AKM_KEPT_RIFLE := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.15, Vector3(-0.065, 0.1, -0.04), Vector3(0.32, 0.12, -0.56), EASE],
	[0.23, Vector3(-0.06, 0.082, -0.03), Vector3(0.24, 0.14, -0.46), AWAY],
	[0.46, Vector3(-0.076, 0.118, -0.03), Vector3(0.4, 0.16, -0.44), EASE],
	[0.66, Vector3(-0.07, 0.1, -0.045), Vector3(0.3, 0.12, -0.54), EASE],
	[0.76, Vector3(-0.055, 0.09, -0.04), Vector3(0.24, 0.08, -0.4), EASE],
	[0.95, Vector3.ZERO, Vector3.ZERO, EASE],
	[1.0, Vector3.ZERO, Vector3.ZERO, EASE],
]
const AKM_DRY_RIFLE := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.16, Vector3(-0.07, 0.11, -0.045), Vector3(0.34, 0.14, -0.6), EASE],
	[0.27, Vector3(-0.066, 0.1, -0.05), Vector3(0.27, 0.16, -0.66), EASE],
	[0.35, Vector3(-0.06, 0.112, -0.03), Vector3(0.36, 0.1, -0.44), AWAY],
	[0.52, Vector3(-0.07, 0.1, -0.045), Vector3(0.3, 0.12, -0.54), EASE],
	[0.64, Vector3(-0.045, 0.062, -0.035), Vector3(0.13, 0.13, 0.62), EASE],
	[0.76, Vector3(-0.04, 0.066, -0.015), Vector3(0.17, 0.15, 0.72), EASE],
	[0.83, Vector3(-0.035, 0.05, -0.045), Vector3(0.1, 0.1, 0.5), AWAY],
	[0.98, Vector3.ZERO, Vector3.ZERO, EASE],
	[1.0, Vector3.ZERO, Vector3.ZERO, EASE],
]

## His other hand: [when, how far it is off its place on the magazine, how much
## of the way there from the handguard, how open it is, how far the magazine in
## it is tipped about its front lip, how it gets there].
const M4_KEPT_HAND := [
	[0.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[0.09, Vector3(-0.035, -0.015, 0.0), 0.55, 0.85, 0.0, EASE],
	[0.16, Vector3.ZERO, 1.0, 0.0, 0.0, EASE],
	[0.18, Vector3.ZERO, 1.0, 0.0, 0.0, EASE],
	[0.24, Vector3(0.0, -0.095, -0.012), 1.0, 0.0, 0.0, BLOW],
	[0.33, Vector3(-0.1, -0.42, 0.06), 1.0, 0.0, 0.35, AWAY],
	[0.37, Vector3(-0.1, -0.44, 0.06), 1.0, 0.0, 0.3, EASE],
	[0.55, Vector3(-0.004, -0.088, -0.014), 1.0, 0.0, 0.06, EASE],
	[0.605, Vector3(0.0, -0.062, -0.008), 1.0, 0.0, 0.0, EASE],
	[0.65, Vector3.ZERO, 1.0, 0.0, 0.0, BLOW],
	[0.7, Vector3.ZERO, 1.0, 0.1, 0.0, EASE],
	[0.8, Vector3(-0.035, -0.02, 0.0), 0.6, 0.8, 0.0, EASE],
	[0.92, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[1.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
]
const M4_DRY_HAND := [
	[0.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[0.07, Vector3(-0.04, -0.04, 0.0), 0.3, 0.85, 0.0, EASE],
	[0.23, Vector3(-0.11, -0.45, 0.06), 1.0, 0.0, 0.3, EASE],
	[0.28, Vector3(-0.1, -0.45, 0.06), 1.0, 0.0, 0.3, EASE],
	[0.43, Vector3(-0.004, -0.09, -0.014), 1.0, 0.0, 0.08, EASE],
	[0.465, Vector3(0.0, -0.066, -0.008), 1.0, 0.0, 0.0, EASE],
	[0.505, Vector3.ZERO, 1.0, 0.0, 0.0, BLOW],
	[0.54, Vector3.ZERO, 1.0, 0.1, 0.0, EASE],
	[0.62, Vector3(-0.1, 0.055, 0.03), 1.0, 0.9, 0.0, EASE],
	[0.665, Vector3(-0.022, 0.07, 0.02), 1.0, 0.75, 0.0, BLOW],
	[0.7, Vector3(-0.03, 0.066, 0.02), 1.0, 0.8, 0.0, EASE],
	[0.8, Vector3(-0.045, -0.01, 0.0), 0.55, 0.85, 0.0, EASE],
	[0.9, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[1.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
]
## And the flat of it on the M4's bolt catch: [when, how far off its place on
## it, how much of the way there, how it gets there].
const M4_SLAP_HAND := [
	[0.545, Vector3.ZERO, 0.0, EASE],
	[0.632, Vector3(-0.12, -0.02, 0.02), 1.0, EASE],
	[0.665, Vector3.ZERO, 1.0, BLOW],
	[0.7, Vector3(-0.06, -0.012, 0.004), 1.0, AWAY],
	[0.8, Vector3.ZERO, 0.0, EASE],
]
const AKM_KEPT_HAND := [
	[0.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[0.08, Vector3(-0.035, -0.015, 0.0), 0.55, 0.85, 0.0, EASE],
	[0.14, Vector3.ZERO, 1.0, 0.0, 0.0, EASE],
	[0.17, Vector3.ZERO, 1.0, 0.0, 0.0, EASE],
	[0.23, Vector3(0.0, -0.025, -0.01), 1.0, 0.0, 0.5, BLOW],
	[0.33, Vector3(-0.1, -0.42, 0.05), 1.0, 0.0, 0.3, AWAY],
	[0.37, Vector3(-0.1, -0.44, 0.05), 1.0, 0.0, 0.3, EASE],
	[0.55, Vector3(-0.002, -0.03, -0.012), 1.0, 0.0, 0.45, EASE],
	[0.61, Vector3(0.0, 0.0, 0.0), 1.0, 0.0, 0.42, EASE],
	[0.67, Vector3.ZERO, 1.0, 0.0, 0.0, BLOW],
	[0.72, Vector3.ZERO, 1.0, 0.1, 0.0, EASE],
	[0.81, Vector3(-0.035, -0.02, 0.0), 0.6, 0.8, 0.0, EASE],
	[0.92, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[1.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
]
const AKM_DRY_HAND := [
	[0.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[0.05, Vector3(-0.04, -0.04, 0.0), 0.3, 0.8, 0.0, EASE],
	[0.15, Vector3(-0.1, -0.45, 0.05), 1.0, 0.0, 0.2, EASE],
	[0.18, Vector3(-0.1, -0.45, 0.05), 1.0, 0.0, 0.2, EASE],
	[0.27, Vector3(-0.03, -0.075, 0.08), 1.0, 0.0, 0.25, EASE],
	[0.315, Vector3(-0.016, -0.07, 0.02), 1.0, 0.0, 0.3, BLOW],
	[0.36, Vector3(-0.03, -0.085, -0.05), 1.0, 0.0, 0.42, AWAY],
	[0.44, Vector3(-0.008, -0.03, -0.016), 1.0, 0.0, 0.47, EASE],
	[0.47, Vector3.ZERO, 1.0, 0.0, 0.46, EASE],
	[0.525, Vector3.ZERO, 1.0, 0.0, 0.0, BLOW],
	[0.56, Vector3.ZERO, 1.0, 0.15, 0.0, EASE],
	[0.6, Vector3(-0.03, -0.02, 0.0), 0.75, 0.85, 0.0, EASE],
	[0.68, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
	[1.0, Vector3.ZERO, 0.0, 0.0, 0.0, EASE],
]

## His trigger hand, off the grip and round outside the rifle to the AKM's
## handle: [when, how far off its place on the handle, how much of the way there
## from the grip, how far his fingers are hooked for it, how far back the bolt
## is held, how open his hand is, how it gets there].
const BOLT_DRAWN := 0.075
const AKM_RACK := [
	[0.54, Vector3.ZERO, 0.0, 0.0, 0.0, 0.0, EASE],
	[0.575, Vector3(0.045, -0.01, 0.035), 0.0, 0.0, 0.0, 1.0, EASE],
	[0.62, Vector3(0.075, 0.0, 0.03), 0.6, 0.6, 0.0, 0.5, EASE],
	[0.665, Vector3(0.012, 0.0, -0.022), 1.0, 0.9, 0.0, 0.1, EASE],
	[0.685, Vector3.ZERO, 1.0, 1.0, 0.0, 0.0, EASE],
	[0.75, Vector3(0.0, 0.0, BOLT_DRAWN), 1.0, 1.0, 1.0, 0.0, BLOW],
	[0.765, Vector3(0.012, 0.003, BOLT_DRAWN + 0.012), 1.0, 0.95, 1.0, 0.1, EASE],
	[0.785, Vector3(0.04, 0.004, BOLT_DRAWN + 0.03), 0.95, 0.8, 0.0, 0.35, BLOW],
	[0.86, Vector3(0.07, -0.01, 0.05), 0.35, 0.3, 0.0, 0.7, EASE],
	[0.905, Vector3(0.03, -0.005, 0.025), 0.0, 0.0, 0.0, 0.8, EASE],
	[0.945, Vector3.ZERO, 0.0, 0.0, 0.0, 0.0, EASE],
]

## What happens when: [when, what's heard, the knock to the rifle (back, up,
## round)].
const M4_KEPT_BEATS := [
	[0.2, "own_mag_out", Vector3(0.0, -0.45, -0.3)],
	[0.65, "own_mag_in", Vector3(-0.1, 0.85, 0.5)],
]
const M4_DRY_BEATS := [
	[0.145, "own_mag_out", Vector3(0.0, -0.3, 0.7)],
	[0.505, "own_mag_in", Vector3(-0.15, 1.15, 0.7)],
	[0.665, "own_bolt_drop", Vector3(-0.55, 0.35, 1.3)],
]
const AKM_KEPT_BEATS := [
	[0.19, "own_mag_out", Vector3(0.0, -0.5, -0.3)],
	[0.67, "own_mag_in", Vector3(0.1, 0.9, 0.55)],
]
const AKM_DRY_BEATS := [
	[0.315, "own_mag_out", Vector3(-0.35, 0.5, -0.7)],
	[0.525, "own_mag_in", Vector3(0.12, 1.15, 0.7)],
	[0.70, "own_charge_back", Vector3(0.5, -0.3, 0.35)],
	[0.78, "own_charge_home", Vector3(-0.8, 0.4, -0.7)],
]

## When the old magazine is his hand's, when the new one is home, and (dry)
## when the old one goes of itself and how (m/s, in the rifle's frame), for each.
const M4_KEPT_MAG := [0.17, 0.65, -1.0, Vector3.ZERO]
const M4_DRY_MAG := [0.23, 0.505, 0.145, Vector3(0.0, -1.1, 0.0)]
const AKM_KEPT_MAG := [0.16, 0.67, -1.0, Vector3.ZERO]
const AKM_DRY_MAG := [0.15, 0.525, 0.315, Vector3(0.75, -0.35, -2.1)]
const FALLS := 9.8
const LANDS := 0.5  # how long after it leaves the rifle the old one is heard on the ground (s)
const AKM_LANDS := 0.72  # (knocked up and away, and clear of the new one going home)

## About where the front lip of each magazine is (the rifle's frame): it tips
## about that.
const M4_LIP := Vector3(0.0, 0.085, -0.135)
const AKM_LIP := Vector3(0.0, 0.055, -0.15)

const M4_SLAP := 0.665
const AKM_LETS_GO := 0.77  # (on the SVD, whose bolt waits too: hauled back and let fly, AKM_RACK)
const DROPPED := 0.16  # how long it takes him to leave off in the middle of it for something else (s)

var hands: CommanderHands
var akm := false
var dry := false  # this change: the rifle was empty
var at := -1.0  # how far through it he is
var hooked := 0.0  # how far his trigger hand is closed on the bolt's handle
var much := 0.0  # how much of him is at it: less and less of it once he's left off
var let_go := 0.0  # and how open it is on the way
var drawn := 0.0  # how far back he holds the bolt (0 to 1)
var old: Node3D  # the magazine on its way to the ground
var _got := 0.0  # how far he'd got when he left off
var _from := Transform3D.IDENTITY
var _spin := Vector3.ZERO
var _heard := false
var _bent: FirstPersonArms.Hold  # how the fingers of his other hand are, as last put
var _well := 0.0  # how far it slides down inside the grip before it can turn over (m)
var _middle := Vector3(0.0, 0.02, -0.12)  # what a falling magazine turns over about


func _init(of: CommanderHands, is_akm: bool) -> void:
	hands = of
	akm = is_akm
	old = hands.magazine.duplicate() as Node3D
	old.visible = false
	hands.rig.add_child(old)


## How long `w`'s magazine takes him to change (s).
static func time(w: Dictionary, empty: bool) -> float:
	return maxf(float(w.get("reload", 2.0)) * (DRY if empty else KEPT), 0.1)


## Whether the bolt is still back on the empty magazine.
func bolt_waits() -> bool:
	return at < (AKM_LETS_GO if akm else M4_SLAP)


## How the rifle is moved and turned for it, `reload` of the way through (-1:
## he isn't), `dt` on from the frame before. Broken off, it's eased down from
## wherever he'd got to.
func turn(reload: float, dt: float) -> Array:
	if reload >= 0.0 and at < 0.0:
		dry = hands.empty
	if reload >= 0.0:
		_got = reload
		much = 1.0
	else:
		much = move_toward(much, 0.0, dt / DROPPED)
	if much <= 0.0:
		return [Vector3.ZERO, Vector3.ZERO]
	var way := _rifle_way()
	var i := step_of(way, _got)
	var u := along(way, i, _got)
	var eased := smoothstep(0.0, 1.0, much)
	return [(way[i - 1][1] as Vector3).lerp(way[i][1], u) * eased, (way[i - 1][2] as Vector3).lerp(way[i][2], u) * eased]


## Both hands, the magazines and the bolt, and what's heard of them. `length`:
## how long the whole of it takes (s).
func work(reload: float, length: float) -> void:
	var was := at
	at = reload
	drawn = 0.0
	hooked = 0.0
	let_go = 0.0
	hands.trigger_arm.transform = hands.grip_at()
	hands.magazine.transform = Transform3D.IDENTITY
	_rounds_in(hands.magazine, not hands.empty)
	if reload < 0.0:
		old.visible = false
		if much <= 0.0:
			hands.magazine.visible = true
			hands.support.take(hands.holds)
			return
		# (his hands come back to it from where they were)
		var had := _magazine_when()
		_both(_got, _got > float(had[0]) and _got < float(had[1]))
		if dry and akm:
			_rack(_got, smoothstep(0.0, 1.0, much))
		elif dry:
			_slap(_got, smoothstep(0.0, 1.0, much))
		return
	_beats(was)
	var when := _magazine_when()
	var his := reload > float(when[0]) and reload < float(when[1])
	_both(reload, his)
	_rounds_in(hands.magazine, not dry or his or reload >= float(when[1]))
	_rounds_in(old, not dry)
	# (while his hand is still down at the pouch the well stands open)
	hands.magazine.visible = float(when[2]) < 0.0 or his or reload < float(when[2]) or reload >= float(when[1])
	_falling(was, length)
	if not dry:
		return
	if akm:
		_rack(reload)
	else:
		_slap(reload)


## Whether there are rounds to be seen at the lips of the magazine `box`.
static func _rounds_in(box: Node3D, any: bool) -> void:
	var rounds := box.get_node_or_null(^"Rounds") as Node3D
	if rounds != null:
		rounds.visible = any


## Which of the tables this change goes by.
func _rifle_way() -> Array:
	return (AKM_DRY_RIFLE if dry else AKM_KEPT_RIFLE) if akm else (M4_DRY_RIFLE if dry else M4_KEPT_RIFLE)


func _heard_when() -> Array:
	return (AKM_DRY_BEATS if dry else AKM_KEPT_BEATS) if akm else (M4_DRY_BEATS if dry else M4_KEPT_BEATS)


## His other hand, and the magazine that's `his` till it's home.
func _both(reload: float, his: bool) -> void:
	other_hand((AKM_DRY_HAND if dry else AKM_KEPT_HAND) if akm else (M4_DRY_HAND if dry else M4_KEPT_HAND), reload, smoothstep(0.0, 1.0, much), his)


func _beats(was: float) -> void:
	for beat: Array in _heard_when():
		if was < float(beat[0]) and at >= float(beat[0]):
			sounded.emit(beat[1])
			hands.jolt(beat[2])


## His other hand `reload` of the way along `way`, `much` of him at it, and the
## magazine with it while it's `his`.
func other_hand(way: Array, reload: float, eased: float, his: bool) -> void:
	var i := step_of(way, reload)
	var u := along(way, i, reload)
	var a: Array = way[i - 1]
	var b: Array = way[i]
	var there := hands.magazine_hand()
	var on := lerpf(a[2], b[2], u) * eased
	var lip := AKM_LIP if akm else M4_LIP
	var tilt := Basis(Vector3.RIGHT, lerpf(a[4], b[4], u) * eased)
	var tip := Transform3D(tilt, lip - tilt * lip)
	var arm := hands.support
	var off := (a[1] as Vector3).lerp(b[1], u) * eased
	arm.transform = CommanderHands.between(hands.holds.at, tip * there, on, off)
	_bent = hands.holds.toward(hands.on_magazine, on).toward(FirstPersonArms.hold("open"), lerpf(a[3], b[3], u) * eased)
	arm.bend(_bent)
	if his:
		# (put down in a hurry, it slides home by itself as his hand leaves it)
		hands.magazine.transform = arm.transform * there.affine_inverse() if on > 0.99 else Transform3D(Basis.IDENTITY, off)


func _magazine_when() -> Array:
	return (AKM_DRY_MAG if dry else AKM_KEPT_MAG) if akm else (M4_DRY_MAG if dry else M4_KEPT_MAG)


## The old one, let go: it leaves the rifle turning over, and falls.
func _falling(was: float, length: float) -> void:
	var when := _magazine_when()
	var goes := float(when[2])
	if goes < 0.0 or at < goes:
		old.visible = false
		# (the new one knocks it out: till then it's still in the rifle, beside the one in his hand)
		if goes >= 0.0 and hands.magazine.transform != Transform3D.IDENTITY:
			old.visible = true
			old.transform = hands.gun.transform
		return
	if was < goes:
		_from = hands.gun.transform
		_heard = false
		_spin = Vector3(5.0 if akm else 2.6, 0.8, 1.5)
	var t := (at - goes) * length
	if _well > 0.0:
		var out := _well / (when[3] as Vector3).length()
		if t < out:
			_from = hands.gun.transform.translated_local((when[3] as Vector3) * t)
			old.visible = true
			old.transform = _from
			return
		t -= out
	var down := hands.eye().basis.inverse() * Vector3.DOWN
	var middle := _middle
	var off := _from.basis * (when[3] as Vector3) * t + down * 0.5 * FALLS * t * t
	old.visible = t < 0.6
	old.transform = Transform3D(Basis.IDENTITY, off) * _from * Transform3D(Basis.from_euler(_spin * t), middle) * Transform3D(Basis.IDENTITY, -middle)
	if t > (AKM_LANDS if akm else LANDS) and not _heard:
		_heard = true
		sounded.emit("own_mag_drop")


## The AKM's bolt doesn't wait for a new magazine as the M4's does: his trigger
## hand opens, comes off the grip and round outside the rifle to the bolt's
## handle, hauls it back, lets it fly and goes back the same way.
func _rack(reload: float, eased := 1.0) -> void:
	if reload <= float(AKM_RACK[0][0]) or reload >= float(AKM_RACK[-1][0]):
		return
	var i := step_of(AKM_RACK, reload)
	var u := along(AKM_RACK, i, reload)
	var a: Array = AKM_RACK[i - 1]
	var b: Array = AKM_RACK[i]
	drawn = lerpf(a[4], b[4], u) * eased
	hooked = lerpf(a[3], b[3], u) * eased
	let_go = lerpf(a[5], b[5], u) * eased
	hands.trigger_arm.transform = CommanderHands.between(hands.grip_at(), FirstPersonArms.hold("akm bolt").at, lerpf(a[2], b[2], u) * eased, (a[1] as Vector3).lerp(b[1], u) * eased)


## The M4's bolt goes home at a slap of his palm on its catch.
func _slap(reload: float, eased := 1.0) -> void:
	if reload <= float(M4_SLAP_HAND[0][0]) or reload >= float(M4_SLAP_HAND[-1][0]):
		return
	var i := step_of(M4_SLAP_HAND, reload)
	var u := along(M4_SLAP_HAND, i, reload)
	var a: Array = M4_SLAP_HAND[i - 1]
	var b: Array = M4_SLAP_HAND[i]
	var on := lerpf(a[2], b[2], u) * eased
	var arm := hands.support
	var flat := FirstPersonArms.hold("m4 slap")
	arm.transform = CommanderHands.between(arm.transform, flat.at, on, (a[1] as Vector3).lerp(b[1], u) * eased)
	# (from however they are bent for what he's doing otherwise, or they'd jump as he leaves it)
	arm.bend(_bent.toward(flat, on))


## The step of `way` he's on the way to at `u`.
static func step_of(way: Array, u: float) -> int:
	var i := 1
	while i < way.size() - 1 and u > float(way[i][0]):
		i += 1
	return i


## And how far he is on the way there from the one before.
static func along(way: Array, i: int, u: float) -> float:
	var k := clampf((u - float(way[i - 1][0])) / maxf(float(way[i][0]) - float(way[i - 1][0]), 0.0001), 0.0, 1.0)
	match int((way[i] as Array)[-1]):
		BLOW:
			return k * k
		AWAY:
			return 1.0 - (1.0 - k) * (1.0 - k)
	return k * k * (3.0 - 2.0 * k)
