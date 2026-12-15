class_name FireMission
extends RefCounted
## How an indirect-fire mission is laid, flown and spread: the firing tables
## every mortar, howitzer and rocket launcher shoots by. Pure maths on its
## own data (no world, no global random generator), so the server, the
## aiming preview and the tests all get the same answers.
##
## A real fire direction centre turns "target here" into a charge, an
## elevation and a bearing; the guns fire; the rounds fall in a pattern no
## crew can tighten past the gun's dispersion. That pattern is an ellipse,
## longer in range than across it (charge and air vary more than the laying
## does), and the first mission on new ground is off by the aiming error of
## an unregistered gun, which a second mission on the same spot mostly loses
## once the observer has seen where the first one fell.

## How the guns spread their rounds over the target (the sheaf).
const POINT := "point"  # converged: every round on one spot (a bunker, a gun)
const LINE := "line"  # linear: spread evenly along a line (a trench, a treeline, a smoke screen)
const AREA := "area"  # open: spread over a circle (men scattered in a field)
const SHEAVES := [POINT, AREA, LINE]

## The radio's lead on a round's arrival: "splash" comes this long before it lands.
const SPLASH_LEAD := 5.0
## A gun that fires again within this far of its last mission, and this soon
## after it, has seen where that one fell: its aiming error is mostly gone.
const REGISTER_R := 45.0
const REGISTER_T := 150.0
const REGISTER_KEEP := 0.35
## A probable error (half the rounds fall within it, along one axis) as a
## standard deviation.
const PE_TO_SIGMA := 1.0 / 0.6745
## The gravity indirect fire flies under (shells, unlike grenades, use the real one).
const G := 9.81
## NATO mils in a circle.
const MILS := 6400.0

## Each kind of gun: `min`/`max` range (m); `charges` (m/s at the muzzle, the
## crew taking the lowest that reaches comfortably), or `rocket` for a
## launcher's motor (T = flight seconds a + b per metre); probable errors in
## range (`rpe`) and deflection (`dpe`) and the unregistered aiming error
## (`bias`), each [metres, + metres per metre of range]; `rounds` a mission
## fires by default and the most it may; the sheaf it lays by default, and how
## wide (`open`: an open sheaf's radius) and long (`line`) it may spread.
const GUNS := {
	# a light mortar carried by its team: bipod on whatever ground there is
	"mortar": {"name": "Mortar", "min": 25.0, "max": 140.0, "charges": [26.0, 32.0, 38.5], "rpe": [0.8, 0.022], "dpe": [0.5, 0.010], "bias": [1.0, 0.02],
		"rounds": 4, "most": 8, "sheaf": POINT, "open": 12.0, "line": 50.0},
	# a dug-in mortar with its aiming posts and plotting board
	"pit": {"name": "Mortar pit", "min": 30.0, "max": 160.0, "charges": [28.0, 34.0, 41.0], "rpe": [0.7, 0.018], "dpe": [0.4, 0.008], "bias": [0.8, 0.016],
		"rounds": 6, "most": 10, "sheaf": POINT, "open": 14.0, "line": 60.0},
	# a self-propelled howitzer firing the upper register at battle ranges
	"howitzer": {"name": "Howitzer", "min": 45.0, "max": 240.0, "charges": [36.0, 44.0, 50.5], "rpe": [1.2, 0.018], "dpe": [0.6, 0.007], "bias": [1.0, 0.012],
		"rounds": 3, "most": 6, "sheaf": POINT, "open": 18.0, "line": 70.0},
	# a warship's guns (Warship): they fire flat, as naval guns do, on the
	# low-angle solution (`flat`), their shells coming in low and fast. The
	# cruiser's 5-inch, then the battleship's 16-inch, whose broadside falls
	# in a wide pattern
	"naval5": {"name": "5-inch gun", "min": 50.0, "max": 300.0, "charges": [62.0, 76.0], "flat": true, "rpe": [1.0, 0.016], "dpe": [0.5, 0.006], "bias": [1.0, 0.012],
		"rounds": 4, "most": 8, "sheaf": POINT, "open": 14.0, "line": 60.0},
	"naval16": {"name": "16-inch gun", "min": 70.0, "max": 380.0, "charges": [72.0, 86.0], "flat": true, "rpe": [2.2, 0.02], "dpe": [0.9, 0.008], "bias": [1.5, 0.012],
		"rounds": 9, "most": 9, "sheaf": AREA, "open": 20.0, "line": 90.0},
	# a multiple rocket launcher: area fire, nothing else
	"rockets": {"name": "Rocket launcher", "min": 60.0, "max": 250.0, "rocket": [2.6, 1.0 / 45.0], "rpe": [2.5, 0.02], "dpe": [1.6, 0.014], "bias": [1.5, 0.01],
		"rounds": 8, "most": 8, "sheaf": AREA, "open": 10.0, "line": 90.0},
}

## The off-map batteries (Defs.SUPPORT), firing from far behind our lines:
## `tof` seconds of flight, `guns` in the battery and `rounds` each (fired as
## volleys `volley` seconds apart), the errors as above but at their own
## (long) range, the sheaf it lays when the target is only clicked, and what
## its fire direction centre says on the radio when the rounds are away.
const BATTERIES := {
	"artillery": {"shell": "arty", "tof": 12.0, "guns": 4, "rounds": 2, "volley": 7.0, "rpe": 3.2, "dpe": 1.6, "bias": 4.0, "sheaf": AREA, "shot": "Shot, over. 155 on %s, %d rounds, %s sheaf. Time of flight %d."},
	"mortars": {"shell": "mortar", "tof": 10.0, "guns": 4, "rounds": 3, "volley": 3.5, "rpe": 2.4, "dpe": 1.4, "bias": 3.0, "sheaf": AREA, "shot": "Shot, over. Mortars on %s, %d rounds, %s sheaf. Time of flight %d."},
	"smoke": {"shell": "mortar_smoke", "tof": 10.0, "guns": 3, "rounds": 2, "volley": 3.5, "rpe": 2.4, "dpe": 1.4, "bias": 3.0, "sheaf": LINE, "shot": "Shot, over. Smoke on %s, %d rounds, %s sheaf. Time of flight %d."},
	"barrage": {"shell": "grad", "tof": 9.0, "guns": 16, "rounds": 1, "volley": 0.0, "ripple": 0.28, "rpe": 6.0, "dpe": 4.0, "bias": 4.0, "sheaf": AREA, "shot": "Shot, over. Rockets on %s, %d rounds, %s sheaf. Time of flight %d."},
}


static func gun(id: String) -> Dictionary:
	return GUNS.get(id, GUNS.mortar)


## The gun a vehicle's artillery row shoots by.
static func gun_of_art(art: Dictionary) -> String:
	if art.has("gun"):
		return String(art.gun)
	return "rockets" if String(art.get("shell", "arty")) == "grad" else "howitzer"


static func in_range(id: String, r: float) -> bool:
	var g := gun(id)
	return r >= float(g.min) and r <= float(g.max)


## The charge (index into the gun's charges) the crew fires at range `r`: the
## lowest that reaches with a margin, so the shell comes down steep.
static func charge_for(id: String, r: float) -> int:
	var g := gun(id)
	if not g.has("charges"):
		return -1
	var ch: Array = g.charges
	for i in ch.size():
		var v := float(ch[i])
		if v * v / G >= r * 1.04:
			return i
	return ch.size() - 1


## Elevation (radians) of the high-angle solution at range `r` with charge
## `ch`: the upper of the two angles that reach (mortars never fire the
## lower), but for a gun that fires `flat`.
static func elevation(id: String, r: float, ch := -2) -> float:
	var g := gun(id)
	if not g.has("charges"):
		return deg_to_rad(45.0)
	if ch == -2:
		ch = charge_for(id, r)
	var v := float((g.charges as Array)[ch])
	var x := clampf(r * G / (v * v), 0.0, 1.0)
	if g.get("flat", false):
		return asin(x) * 0.5  # (a naval gun: the lower of the two)
	return (PI - asin(x)) * 0.5


## Seconds from firing to impact at range `r`.
static func time_of_flight(id: String, r: float) -> float:
	var g := gun(id)
	if g.has("rocket"):
		var rk: Array = g.rocket
		return float(rk[0]) + r * float(rk[1])
	var ch := charge_for(id, r)
	var v := float((g.charges as Array)[ch])
	return 2.0 * v * sin(elevation(id, r, ch)) / G


## The highest point (m above the line from gun to target) a shell with this
## flight time reaches: what the projectile draws.
static func apex_of(tof: float) -> float:
	return G * tof * tof / 8.0


## Probable errors at range `r`: x = in range, y = in deflection, z = the
## unregistered aiming error.
static func errors(id: String, r: float) -> Vector3:
	var g := gun(id)
	var rp: Array = g.rpe
	var dp: Array = g.dpe
	var bp: Array = g.bias
	return Vector3(float(rp[0]) + float(rp[1]) * r, float(dp[0]) + float(dp[1]) * r, float(bp[0]) + float(bp[1]) * r)


static func battery_errors(kind: String) -> Vector3:
	var b: Dictionary = BATTERIES.get(kind, BATTERIES.artillery)
	return Vector3(float(b.rpe), float(b.dpe), float(b.bias))


## Bearing from `from` to `to` in mils (0 = north, -z; clockwise), as a fire
## direction centre reads it out.
static func azimuth_mils(from: Vector3, to: Vector3) -> int:
	var d := Vector2(to.x - from.x, to.z - from.z)
	var a := atan2(d.x, -d.y)
	return int(roundf(fposmod(a, TAU) / TAU * MILS)) % int(MILS)


## Where each of `n` rounds is aimed: the sheaf laid on `at` (to `to` for a
## linear sheaf; `open` the radius of an open one, `longest` the most a line may run).
static func sheaf_points(sheaf: String, at: Vector3, to: Vector3, n: int, open: float, longest: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	at.y = 0.0
	to.y = 0.0
	n = maxi(n, 1)
	match sheaf:
		LINE:
			var d := to - at
			var ln := d.length()
			if ln < 0.5:
				d = Vector3(1, 0, 0)
				ln = open * 2.0
			d = d / maxf(d.length(), 0.001)
			ln = clampf(ln, 4.0, longest)
			# (laid centred on the line's middle, so a long drag stays on what was dragged over)
			var mid := at + d * (minf((to - at).length(), longest) * 0.5 if (to - at).length() >= 0.5 else 0.0)
			for i in n:
				out.append(mid + d * ln * ((float(i) + 0.5) / float(n) - 0.5))
		AREA:
			# a sunflower spiral: as even a cover of the circle as n points give
			if n == 1:
				out.append(at)
			else:
				var golden := PI * (3.0 - sqrt(5.0))
				for i in n:
					var rr := open * sqrt((float(i) + 0.5) / float(n))
					var a := float(i) * golden
					out.append(at + Vector3(cos(a) * rr, 0.0, sin(a) * rr))
		_:
			for i in n:
				out.append(at)
	return out


## Where one round really lands: aimed at `aim`, fired from the `along`
## direction (gun to target, flat), errors `pe` (range, deflection), the
## mission's aiming error `bias` already added. Normal, not uniform: most
## rounds close, the odd one well off, and longer in range than across.
static func fall(rng: RandomNumberGenerator, aim: Vector3, along: Vector3, pe: Vector2, bias: Vector3) -> Vector3:
	var fwd := Vector3(along.x, 0.0, along.z)
	fwd = fwd.normalized() if fwd.length() > 0.001 else Vector3(0, 0, -1)
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var p := aim + bias + fwd * rng.randfn(0.0, pe.x * PE_TO_SIGMA) + side * rng.randfn(0.0, pe.y * PE_TO_SIGMA)
	p.y = 0.0
	return p


## A new mission's aiming error: fresh on new ground, mostly gone on ground the
## gun has just fired on (`last`: [where, when, bias] of its last mission, or empty).
static func mission_bias(rng: RandomNumberGenerator, last: Array, at: Vector3, now: float, bias_pe: float, along: Vector3) -> Vector3:
	if last.size() == 3 and Defs.flat((last[0] as Vector3) - at).length() < REGISTER_R and now - float(last[1]) < REGISTER_T:
		return (last[2] as Vector3) * REGISTER_KEEP
	var fwd := Vector3(along.x, 0.0, along.z)
	fwd = fwd.normalized() if fwd.length() > 0.001 else Vector3(0, 0, -1)
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	return fwd * rng.randfn(0.0, bias_pe * PE_TO_SIGMA) + side * rng.randfn(0.0, bias_pe * 0.6 * PE_TO_SIGMA)


## The sheaf a mission is laid in: what was asked for if the gun can lay it, a
## drag makes a line, and a launcher only ever fires at an area or a line.
static func sheaf_of(id: String, asked: String, dragged: bool) -> String:
	if dragged:
		return LINE
	if asked == POINT and id == "rockets":
		return AREA
	return asked if asked in SHEAVES and asked != LINE else String(gun(id).sheaf)


static func rounds_of(id: String, asked: int) -> int:
	var g := gun(id)
	return int(g.rounds) if asked <= 0 else clampi(asked, 1, int(g.most))


## A mortar's fire mission as its crew's queue: one [aim, kind, mission,
## first, last] per round, laid in the sheaf asked for (`fm`: "sheaf", "to",
## "rounds"). Star shells go up two, one after the other, on the spot.
static func queue(mission: int, id: String, at: Vector3, kind: String, fm: Dictionary) -> Array:
	var out: Array = []
	var illum := kind == "illum"
	var n := 2 if illum else rounds_of(id, int(fm.get("rounds", 0)))
	var to: Vector3 = fm.get("to", at) if fm.get("to", at) is Vector3 else at
	var sh := POINT if illum else sheaf_of(id, String(fm.get("sheaf", "")), String(fm.get("sheaf", "")) == LINE and Defs.flat(to - at).length() > 2.0)
	var g := gun(id)
	var pts := sheaf_points(sh, at, to, n, float(g.open), float(g.line))
	for i in n:
		out.append([pts[i], kind, mission, i == 0, i == n - 1])
	return out
