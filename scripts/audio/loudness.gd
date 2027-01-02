class_name Loudness
extends RefCounted
## How loud the battle is right now, and what can still be heard under it.
##
## Real sounds span far more than speakers can play: a step to a shell burst is
## some seventy decibels. So every sound has a loudness of its own, as it
## reaches the ear, and the mix is a window that rides up to the loudest of
## them. A shell bursts and the rifles sink under it, then come back up over a
## second: the shell sounds enormous without anything being turned up. What
## falls out of the bottom of the window isn't played at all, and when every
## player is busy the faintest sound gives up its place, never a shell's roar to
## one more rifle round.

## How loud each sound is at NEAR metres (dB, about as it is for real; the
## differences are what counts). Anything not listed is ORDINARY.
const BASE := {
	"nuke_boom": 140.0, "big_boom": 124.0, "ac105": 122.0, "cannon": 120.0, "tank_report": 120.0, "explosion": 118.0,
	"boom_sub_0": 116.0, "boom_sub_1": 116.0, "small_boom": 112.0, "cook_off": 112.0, "mortar": 112.0, "collapse": 110.0,
	"ac40": 112.0, "brrt": 112.0, "ac": 110.0, "ac25": 110.0, "hmg": 108.0, "launch": 108.0, "minigun": 106.0, "gmg": 104.0,
	"sniper": 104.0, "shotgun": 104.0, "mg": 103.0, "rifle": 103.0, "smg": 99.0, "pistol": 98.0,
	"snap_0": 106.0, "snap_1": 106.0, "snap_2": 106.0, "whistle": 100.0, "arty_whistle": 102.0,
	"debris_rain_0": 96.0, "debris_rain_1": 96.0,
	"step": 76.0, "step2": 76.0, "land": 82.0, "brass": 82.0, "click": 72.0, "mag_in": 78.0, "mag_out": 78.0,
	"spoon": 76.0, "grenade_bounce": 84.0,
}
const ORDINARY := 92.0
## The player's own rifle, at his cheek.
const OWN := 113.0
const OWN_QUIET := 98.0
const NEAR := 14.0  # where a sound is at its own level (the positional players' unit_size)
const CLOSEST := 7.0  # and nearer than this it gets no louder

const QUIET := 84.0  # the window comes no lower than this: a quiet field stays quiet
const ROOM := 10.0  # this far under the loudest, a sound is as loud as ever
const YIELD := 0.5  # past that, how much of the difference it gives up
const MOST := 14.0  # and never more than this (dB)
const LOST := 45.0  # this far under, it isn't heard at all
const BIG := 104.0  # louder than this at the ear, a sound is played up as well: speakers should work for it
const LIFT := 0.6
const LIFT_MOST := 6.0
const HOLD := 0.12  # the window stays up this long after a bang (s)
const FALL := 24.0  # then comes down at this rate (dB/s)

var top := QUIET
var _held := 0.0


## How loud `sname` is where it's heard, `dist` metres from it, played at `vol_db`.
static func at_ear(sname: String, vol_db: float, dist: float) -> float:
	return float(BASE.get(sname, ORDINARY)) + vol_db - linear_to_db(maxf(dist, CLOSEST) / NEAR)


func heard(loud: float) -> void:
	if loud >= top:
		top = loud
		_held = HOLD


func tick(dt: float) -> void:
	if _held > 0.0:
		_held -= dt
	else:
		top = maxf(QUIET, top - FALL * dt)


## What a sound this loud is turned down by now (dB, 0 or less).
func gain(loud: float) -> float:
	return -minf(MOST, YIELD * maxf(0.0, top - loud - ROOM))


## What a really big one close by is played up by (dB, 0 or more).
static func lift(loud: float) -> float:
	return clampf(LIFT * (loud - BIG), 0.0, LIFT_MOST)


func lost(loud: float) -> bool:
	return top - loud > LOST
