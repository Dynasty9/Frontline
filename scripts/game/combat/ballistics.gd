class_name Ballistics
extends RefCounted
## How a bullet flies: what it loses to the air, how far it drops, how hard
## it still hits when it gets there. Every gun that fires flat (rifles,
## machine guns, autocannon) fires one of a handful of cartridges, and each
## cartridge is a few numbers from the range tables:
##
## - the air slows a round in proportion to its speed, so its speed falls off
##   exponentially with distance, v(x) = v0 e^(-kx), and the time it takes to
##   get there is t(x) = (e^(kx) - 1) / (k v0);
## - it falls under gravity all that time, d(x) = g t^2 / 2 below the line the
##   barrel points along;
## - the sights are zeroed: the barrel is tipped up just enough that the round
##   comes back down through the line of sight at the zero range. Nearer than
##   that it flies a little high, beyond it it drops away fast, which is why a
##   rifleman holds over a man at 500 m and a machine gunner sets his sights;
## - what it does to a man goes with the energy it still carries, v^2, once
##   it's slowed past what it needs to wound as it does at the muzzle (a
##   5.56 mm round fragments in a man out to ~150 m, a 9 mm only near): a
##   9 mm round has lost a fair part of its punch at a hundred metres, a .50
##   still has most of it at a kilometre.
##
## Everything here is a pure function of the weapon and the distance (no
## random numbers, no state), so the host and every screen agree on it and a
## seed still replays the fight.

const G := 9.8

## [muzzle velocity (m/s), drag (1/m: the speed lost per metre, as a share),
## zero (m), tracer burnout (m: 0, not drawn as burning out), aimed reach (m: how far a man
## aiming deliberately reckons to hit what he aims at), flight reach (m: the
## furthest it's followed), full-power range (m: out to here it wounds as it
## does at the muzzle)]
const CARTRIDGES := {
	# 5.56 x 45 mm (M855): 940 m/s, ~670 m/s at 300 m; M856 tracer burns to ~800 m
	"5.56": [940.0, 0.0011, 300.0, 800.0, 300.0, 900.0, 150.0],
	# 7.62 x 39 mm (the AK's): slower and blunter, the sights' battle setting ~300 m
	"7.62x39": [715.0, 0.0012, 300.0, 800.0, 250.0, 750.0, 120.0],
	# 9 mm from a sub-machine gun's longer barrel, and from a pistol's
	"9mm": [390.0, 0.0017, 50.0, 0.0, 100.0, 300.0, 25.0],
	"pistol": [360.0, 0.0018, 25.0, 0.0, 40.0, 200.0, 15.0],
	"9x19 pistol": [370.0, 0.0018, 25.0, 0.0, 45.0, 200.0, 18.0],
	# 12 gauge: nine 8.4 mm balls, or one 28 g slug, both slow and blunt
	"12 gauge": [400.0, 0.006, 25.0, 0.0, 35.0, 110.0, 12.0],
	"12 gauge slug": [475.0, 0.0032, 50.0, 0.0, 80.0, 250.0, 35.0],
	# 7.62 x 51 mm from a belt-fed gun: the long-range work of a section's gun
	"7.62": [840.0, 0.00095, 300.0, 900.0, 450.0, 1100.0, 200.0],
	# 7.62 x 51 mm match (M110) and 7.62 x 54 mm R (SVD) from a marksman's rifle: no tracer, the scope set for 300 m
	"7.62x51": [785.0, 0.00078, 300.0, 0.0, 600.0, 1200.0, 300.0],
	"7.62x54R": [830.0, 0.00082, 300.0, 0.0, 600.0, 1200.0, 300.0],
	# a sniper's magnum (.300 Win Mag, M2010) or the SVD's 7.62x54R: match rounds, no tracer, the scope set by a laser rangefinder
	".300": [869.0, 0.0007, 100.0, 0.0, 1000.0, 1500.0, 600.0],
	# 12.7 mm (.50 BMG, the DShK's): heavy, holds its speed
	"12.7": [890.0, 0.00055, 500.0, 1600.0, 800.0, 1800.0, 500.0],
	# 14.5 mm (KPV)
	"14.5": [1000.0, 0.00045, 500.0, 2000.0, 900.0, 2000.0, 600.0],
	# 20-40 mm cannon shells: fast and heavy, laid by a gunner with a rangefinder
	"cannon": [1080.0, 0.0006, 1000.0, 2000.0, 1000.0, 2000.0, 1000.0],
}

## A gun's table row names its cartridge (`cart`); one that doesn't, or a
## screen that only knows how a shot sounded, goes by its sound.
const SOUND_CART := {
	"pistol": "pistol", "rifle": "5.56", "quiet": "5.56", "smg": "9mm", "mg": "7.62", "minigun": "7.62", "hmg": "12.7", "ac": "cannon", "sniper": ".300", "shotgun": "12 gauge", "pellet": "12 gauge",
}
## A round keeps this share of its punch however spent it is (a hit still
## wounds), the rest going with the energy it has left.
const DMG_FLOOR := 0.35
## How far off a man's reckoning of the range is when he sets his sights or
## holds over by eye (a share of the range); a vehicle's gunner has a
## rangefinder or a ranged sight.
const RANGE_ERR_EYE := 0.12
const RANGE_ERR_SIGHT := 0.04


## The cartridge a weapon (a `Defs.WEAPONS` row) fires; [] for one that
## isn't flat fire (a grenade launcher lobs its rounds on an arc of its own).
static func of(w: Dictionary) -> Array:
	var c: String = w.get("cart", "")
	if c == "":
		c = sound_cart(String(w.get("look", w.get("snd", ""))))
	return CARTRIDGES.get(c, [])


## The cartridge a shot of this sound (or look) fires, by name: what a
## screen, sent only that, draws its round's flight by.
static func sound_cart(snd: String) -> String:
	return SOUND_CART.get(snd, "")


## Its speed `x` metres out (m/s).
static func speed(c: Array, x: float) -> float:
	return float(c[0]) * exp(-float(c[1]) * x)


## How long it takes to get `x` metres out (s).
static func time(c: Array, x: float) -> float:
	var k: float = c[1]
	return (exp(k * x) - 1.0) / (k * float(c[0]))


## How far it has fallen below the barrel's line `x` metres out (m).
static func drop(c: Array, x: float) -> float:
	var t := time(c, x)
	return 0.5 * G * t * t


## Where it is against the line of sight `x` metres out, with the sights at
## their zero (m: up is positive). A little high short of the zero, on it at
## the zero, falling away beyond.
static func height(c: Array, x: float) -> float:
	var z: float = c[2]
	return drop(c, z) * x / z - drop(c, x)


## The share of its damage a round still does `x` metres out: all of it
## out to its full-power range, then less with the energy it loses beyond.
static func dmg_k(c: Array, x: float) -> float:
	if c.is_empty() or x <= float(c[6]):
		return 1.0
	var v := exp(-float(c[1]) * (x - float(c[6])))
	return DMG_FLOOR + (1.0 - DMG_FLOOR) * v * v


## How much surer or less sure a shot at a target `x` metres out and `tall`
## metres high is for where the round falls: a man who misjudges the range by
## `err` (a share of it) holds over by the wrong amount, and the round goes
## over or under. Inside a few hundred metres it hardly matters for a rifle.
static func drop_k(c: Array, x: float, tall: float, err: float) -> float:
	if c.is_empty() or x < 100.0:
		return 1.0
	var miss := absf(height(c, x * (1.0 + err)) - height(c, x))
	return tall / (tall + 2.0 * miss)


## Nearer than this a round's rise and fall off the straight line is a few
## centimetres: not worth drawing a line of its own for.
const PAST_MIN := 150.0


## Where a round sent at `aim` (held there, the drop already allowed for)
## is when it has gone on `far` metres from `from`: it carries on along the
## line, and drops away under it. Its point, a little below the straight line.
static func past(c: Array, from: Vector3, aim: Vector3, far: float) -> Vector3:
	var d := from.distance_to(aim)
	var dir := (aim - from) / maxf(d, 0.001)
	var p := from + dir * far
	if c.is_empty() or far <= d or far < PAST_MIN:
		return p
	# (held for `d`, the round follows the zeroed curve shifted to meet the
	# aim there: beyond it, it falls by however much more the curve does)
	return p + Vector3.UP * (height(c, far) - height(c, d))


## The points a round fired along `dir` from `from` with its sights at their
## zero passes through, `step` metres apart along the sight line out to
## `far` (the first is `from`): the line of sight bent by the round's rise
## and fall.
static func arc(c: Array, from: Vector3, dir: Vector3, far: float, step: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var n := maxi(1, ceili(far / step))
	for i in n + 1:
		var x := far * float(i) / float(n)
		pts.append(from + dir * x + Vector3.UP * (height(c, x) if not c.is_empty() else 0.0))
	return pts
