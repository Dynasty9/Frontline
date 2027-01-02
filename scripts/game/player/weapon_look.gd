class_name WeaponLook
extends RefCounted
## A good look at what he's carrying, when his player asks for it and nothing
## presses: brought up and turned over to show its right side, then its left,
## where he draws a rifle's magazine half out, looks at the rounds and knocks it
## home. Anything else he's asked to do ends it at once. It's his own view
## only: the host hears nothing of it.

const LASTS := 3.6  # (s)
const EASED := 0.16  # how long it takes him to drop it for something else (s)

## Laid out as RifleReload's tables are.
const TURNED := [
	[0.0, Vector3.ZERO, Vector3.ZERO, RifleReload.EASE],
	[0.13, Vector3(-0.1, 0.1, -0.07), Vector3(0.36, -0.06, 0.98), RifleReload.EASE],
	[0.23, Vector3(-0.11, 0.112, -0.085), Vector3(0.3, -0.26, 1.16), RifleReload.EASE],
	[0.35, Vector3(-0.094, 0.113, -0.064), Vector3(0.43, 0.06, 1.24), RifleReload.EASE],
	[0.49, Vector3(-0.07, 0.115, -0.04), Vector3(0.3, -0.12, -0.6), RifleReload.EASE],
	[0.6, Vector3(-0.072, 0.112, -0.04), Vector3(0.32, -0.04, -0.72), RifleReload.EASE],
	[0.74, Vector3(-0.076, 0.125, -0.035), Vector3(0.38, 0.02, -0.66), RifleReload.EASE],
	[0.84, Vector3(-0.065, 0.1, -0.04), Vector3(0.28, 0.05, -0.5), RifleReload.EASE],
	[1.0, Vector3.ZERO, Vector3.ZERO, RifleReload.EASE],
]
## With a pump his other hand stays on it, so it's never turned far to his left.
const PUMP_TURNED := [
	[0.0, Vector3.ZERO, Vector3.ZERO, RifleReload.EASE],
	[0.15, Vector3(-0.05, 0.12, -0.05), Vector3(0.36, -0.06, 0.95), RifleReload.EASE],
	[0.26, Vector3(-0.055, 0.125, -0.055), Vector3(0.34, -0.12, 1.1), RifleReload.EASE],
	[0.44, Vector3(-0.05, 0.13, -0.05), Vector3(0.42, 0.03, 1.2), RifleReload.EASE],
	[0.62, Vector3(-0.06, 0.13, -0.05), Vector3(0.36, 0.12, 0.05), RifleReload.EASE],
	[0.76, Vector3(-0.06, 0.12, -0.05), Vector3(0.3, 0.2, 0.0), RifleReload.EASE],
	[1.0, Vector3.ZERO, Vector3.ZERO, RifleReload.EASE],
]
## The pistol: its right side, then its left tipped up to his eyes with the slide
## drawn back on the round in it (PistolWorks.LOOK_OTHER).
const PISTOL_TURNED := [
	[0.0, Vector3.ZERO, Vector3.ZERO, RifleReload.EASE],
	[0.14, Vector3(-0.06, 0.06, 0.06), Vector3(0.3, -0.35, 0.95), RifleReload.EASE],
	[0.34, Vector3(-0.065, 0.066, 0.065), Vector3(0.36, -0.5, 1.15), RifleReload.EASE],
	[0.52, Vector3(-0.055, 0.06, 0.03), Vector3(0.28, 0.0, 0.15), RifleReload.EASE],
	[0.64, Vector3(-0.06, 0.055, 0.03), Vector3(0.3, -0.05, 0.3), RifleReload.EASE],
	[0.76, Vector3(-0.06, 0.058, 0.034), Vector3(0.33, -0.04, 0.34), RifleReload.EASE],
	[0.85, Vector3(-0.04, 0.04, 0.02), Vector3(0.1, 0.0, 0.2), RifleReload.EASE],
	[1.0, Vector3.ZERO, Vector3.ZERO, RifleReload.EASE],
]
const PISTOL_BEATS := [
	[0.6, "own_slide_back", Vector3(0.3, 0.2, 0.1)],
	[0.785, "own_slide_home", Vector3(-0.5, -0.4, 0.2)],
]
const HAND := [
	[0.0, Vector3.ZERO, 0.0, 0.0, 0.0, RifleReload.EASE],
	[0.33, Vector3.ZERO, 0.0, 0.0, 0.0, RifleReload.EASE],
	[0.42, Vector3(-0.05, -0.05, 0.0), 0.75, 0.85, 0.0, RifleReload.EASE],
	[0.53, Vector3.ZERO, 1.0, 0.0, 0.0, RifleReload.EASE],
	[0.61, Vector3.ZERO, 1.0, 0.0, 0.0, RifleReload.EASE],
	[0.66, Vector3(-0.012, -0.1, 0.01), 1.0, 0.0, 0.0, RifleReload.AWAY],
	[0.76, Vector3(-0.016, -0.106, 0.012), 1.0, 0.0, 0.0, RifleReload.EASE],
	[0.79, Vector3(0.0, -0.064, 0.0), 1.0, 0.0, 0.0, RifleReload.EASE],
	[0.815, Vector3.ZERO, 1.0, 0.0, 0.0, RifleReload.BLOW],
	[0.84, Vector3.ZERO, 1.0, 0.1, 0.0, RifleReload.EASE],
	[0.9, Vector3(-0.035, -0.02, 0.0), 0.6, 0.8, 0.0, RifleReload.EASE],
	[0.97, Vector3.ZERO, 0.0, 0.0, 0.0, RifleReload.EASE],
	[1.0, Vector3.ZERO, 0.0, 0.0, 0.0, RifleReload.EASE],
]
## The AKM's magazine, hung from its front lip: it's rocked out and back (RifleReload).
const AKM_HAND := [
	[0.0, Vector3.ZERO, 0.0, 0.0, 0.0, RifleReload.EASE],
	[0.33, Vector3.ZERO, 0.0, 0.0, 0.0, RifleReload.EASE],
	[0.42, Vector3(-0.05, -0.05, 0.0), 0.75, 0.85, 0.0, RifleReload.EASE],
	[0.53, Vector3.ZERO, 1.0, 0.0, 0.0, RifleReload.EASE],
	[0.61, Vector3.ZERO, 1.0, 0.0, 0.0, RifleReload.EASE],
	[0.66, Vector3(-0.012, -0.05, -0.02), 1.0, 0.0, 0.2, RifleReload.AWAY],
	[0.75, Vector3(-0.016, -0.056, -0.022), 1.0, 0.0, 0.22, RifleReload.EASE],
	[0.785, Vector3.ZERO, 1.0, 0.0, 0.24, RifleReload.EASE],
	[0.815, Vector3.ZERO, 1.0, 0.0, 0.0, RifleReload.BLOW],
	[0.84, Vector3.ZERO, 1.0, 0.1, 0.0, RifleReload.EASE],
	[0.9, Vector3(-0.035, -0.02, 0.0), 0.6, 0.8, 0.0, RifleReload.EASE],
	[0.97, Vector3.ZERO, 0.0, 0.0, 0.0, RifleReload.EASE],
	[1.0, Vector3.ZERO, 0.0, 0.0, 0.0, RifleReload.EASE],
]
const BEATS := [
	[0.62, "own_mag_out", Vector3(0.0, -0.3, -0.2)],
	[0.815, "own_mag_in", Vector3(-0.1, 0.7, 0.45)],
]

var hands: CommanderHands
var at := -1.0  # how far through it he is (-1: he isn't)
var much := 0.0  # and how much of him is at it


func _init(of: CommanderHands) -> void:
	hands = of


## Begins it, or ends it if he's at it already.
func ask() -> void:
	if at < 0.0:
		at = 0.0
	else:
		stop()


func stop() -> void:
	at = -1.0


## How the gun is moved and turned for it. `dt` on from the frame before.
func turn(dt: float) -> Array:
	var was := at
	if at >= 0.0:
		at += dt / LASTS
		much = move_toward(much, 1.0, dt / EASED)
		if hands.change != null:
			for beat: Array in (PISTOL_BEATS if hands.pistol != null else BEATS):
				if was < float(beat[0]) and at >= float(beat[0]):
					hands.change.sounded.emit(beat[1])
					hands.jolt(beat[2])
		if at >= 1.0:
			at = -1.0
		else:
			_last = at
	else:
		# (put down from wherever he had it)
		much = move_toward(much, 0.0, dt / EASED)
	if much <= 0.0 or (at < 0.0 and was >= 0.0 and _last > 0.97):
		much = 0.0
		return [Vector3.ZERO, Vector3.ZERO]
	var way: Array = PUMP_TURNED if hands.pump != null else (PISTOL_TURNED if hands.pistol != null else TURNED)
	var i := RifleReload.step_of(way, _last)
	var u := RifleReload.along(way, i, _last)
	var eased := smoothstep(0.0, 1.0, much)
	return [(way[i - 1][1] as Vector3).lerp(way[i][1], u) * eased, (way[i - 1][2] as Vector3).lerp(way[i][2], u) * eased]


## His other hand, on a rifle with a magazine to look at.
func work() -> void:
	if much > 0.0 and hands.pistol != null:
		hands.pistol.looked_over(_last, smoothstep(0.0, 1.0, much))
	elif much > 0.0 and hands.change != null:
		hands.change.other_hand(AKM_HAND if hands.change.akm else HAND, _last, smoothstep(0.0, 1.0, much), _last > 0.6 and _last < 0.82)


var _last := 0.0  # where he was in it last, to put it down from
