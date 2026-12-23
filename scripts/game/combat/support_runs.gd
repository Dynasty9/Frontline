class_name SupportRuns
extends RefCounted
## The support aircraft that work over a target: an A-10's gun run (dive,
## walk a burst through it, pull off) and a gunship's or drone's orbit (its
## path round the circle and its guns' rhythm). Their state and constants
## stay on the Projectile; it calls a10_tick/ac130_tick each tick, and its
## views read the same path.


## Where the burst is falling `k` (0..1) of the way through it.
static func a10_pip(pr: Projectile, k: float) -> Vector3:
	var p := pr.target + pr.heading_run() * lerpf(-Projectile.A10_STRIP, Projectile.A10_STRIP, k)
	p.y = pr.world.terrain.landform.height(p)
	return p


## Runs in level, dives on the target and walks a one-second burst of 30 mm
## through it; the BRRRT reaches the ground after the shells do.
static func a10_tick(pr: Projectile, dt: float) -> void:
	pr._start_run()
	var k := clampf(pr._fire_el / Projectile.A10_BURST, 0.0, 1.0) if pr._fire_el >= 0.0 else 0.0
	var pip := a10_pip(pr, k)
	var to := pip - pr.position
	var los := atan2(to.y, Defs.flat(to).length())
	match pr._phase:
		0:
			# the run-in, level, swinging in along the track onto the line
			var ahead := pr._track_point(Defs.flat(pr.position - pr.target).dot(pr._run) + pr._spd * 0.9)
			pr._fly(dt, ahead - pr.position, minf(0.45, maxf(pr._hold_y(pr.world.terrain.landform.height(pr.target) + pr._alt), pr._clear_gamma(pr._run, 30.0))), 1.2, 3.0, 1.2)
			if -los >= Projectile.A10_ROLL_IN:
				pr._phase = 1
		1, 2:
			# in the dive, the flight path on the pipper (steering onto the
			# strafing line as he goes), unless the ground coming up in front
			# would have him into it first
			var line := pr.target + pr._run * (Defs.flat(pr.position - pr.target).dot(pr._run) + pr._spd * 1.5)
			var steer := Defs.flat(line - pr.position) if Defs.flat(to).length() > pr._spd * 1.5 else to
			pr._fly(dt, steer, maxf(los, pr._clear_gamma(Defs.flat(pr.vel).normalized(), 12.0, 2.0)), 0.9, 3.5, 1.2)
			if pr._phase == 1 and to.length() <= Projectile.A10_RANGE:
				pr._phase = 2
				pr._fire_el = 0.0
				pr.fire_at = pr.world.time
				pr.world.push_props(pr, {"fire": pr.fire_at})
				pr.world.stat("a10_run")
		_:
			# coming off: a climbing turn away from his own bursts
			pr._fly(dt, pr._run.rotated(Vector3.UP, pr._side * Projectile.A10_BREAK), maxf(Projectile.A10_CLIMB, pr._clear_gamma(Defs.flat(pr.vel).normalized(), 40.0)), deg_to_rad(60.0), 4.0, 1.4)
	if pr._phase == 2:
		var side := pr._run.cross(Vector3.UP)
		var n := int(round(30.0 * dt + pr.world.rng.randf() * 0.5))
		for i in n:
			var aim := a10_pip(pr, clampf(pr._fire_el / Projectile.A10_BURST, 0.0, 1.0)) + side * pr.world.rng.randf_range(-3.0, 3.0) + pr._run * pr.world.rng.randf_range(-2.0, 2.0)
			aim.y = pr.world.ground_y(aim) + 0.15
			pr.a10_hits.append([pr.world.time + pr.position.distance_to(aim) / 950.0, aim])
		pr._fire_el += dt
		if pr._fire_el >= Projectile.A10_BURST:
			pr._phase = 3
	for i in range(pr.a10_hits.size() - 1, -1, -1):
		var h: Array = pr.a10_hits[i]
		if pr.world.time >= float(h[0]):
			pr.a10_hits.remove_at(i)
			pr.world.combat.explode(h[1], {"dmg": 75.0, "radius": 2.6, "fling": 5.0, "at": 170.0, "top": true, "src": null, "team": pr.team, "by": pr.by, "size": 0.68, "struct_mult": 1.6, "vfx": "gau8"})
	if (pr._phase == 3 and pr.a10_hits.is_empty() and Defs.flat(pr.position - pr.target).length() > 460.0) or pr.life_t > 40.0:
		pr.world.despawn(pr)


## How long it has been circling (0 until it rolls into the orbit, on_station()
## once it rolls out).
static func orbit_t(pr: Projectile, t: float) -> float:
	return clampf(t - Projectile.AC_IN, 0.0, pr.on_station())


## Where an orbiting aircraft is at time `t`: in on a straight line that meets
## the circle on its tangent, round the circle, and off along the tangent
## where it rolls out, climbing away. Worked out the same on every peer.
static func orbit_pos(pr: Projectile, t: float) -> Vector3:
	var a := pr.fuse - orbit_t(pr, t) * Projectile.AC_SPEED / Projectile.AC_R  # a left-hand orbit: the target off the port wing, where the guns are
	var p := pr.target + Vector3(cos(a) * Projectile.AC_R, Projectile.AC_ALT, sin(a) * Projectile.AC_R)
	p.y = maxf(p.y, pr.world.terrain.landform.peak + Projectile.AC_ALT)
	var along := Vector3(sin(a), 0.0, -cos(a))  # the way it's flying round the circle
	if t < Projectile.AC_IN:
		p -= along * ((Projectile.AC_IN - t) * Projectile.AC_SPEED)
	elif t - Projectile.AC_IN > pr.on_station():
		var out := (t - Projectile.AC_IN - pr.on_station()) * Projectile.AC_SPEED
		p += along * out + Vector3.UP * (out * 0.08)
	return p


## Its bank at time `t`: level on the run-in, rolled into the steady turn the
## circle needs (tan(bank) = V^2 / (R g)), and level again flying off.
static func orbit_bank(pr: Projectile, t: float) -> float:
	var u := t - Projectile.AC_IN
	var full := atan2(Projectile.AC_SPEED * Projectile.AC_SPEED, Projectile.AC_R * Projectile.G)
	return full * smoothstep(-Projectile.AC_ROLL * 0.75, Projectile.AC_ROLL * 0.25, u) * (1.0 - smoothstep(pr.on_station() - Projectile.AC_ROLL * 0.25, pr.on_station() + Projectile.AC_ROLL * 0.75, u))


## Orbits the target in a slow pylon turn for AC_ON_STATION seconds. Every gun
## fires on its own rhythm; the report is heard at once, the rounds take one to
## three seconds to come down.
static func ac130_tick(pr: Projectile, _dt: float) -> void:
	pr.position = orbit_pos(pr, pr.life_t)
	pr.vel = (orbit_pos(pr, pr.life_t + 0.1) - pr.position) / 0.1
	var u := pr.life_t - Projectile.AC_IN
	if u < 1.0 or u > pr.on_station() - 2.0:
		if u > pr.on_station() + Projectile.AC_OUT:
			pr.world.despawn(pr)
		return
	var gset: Dictionary = Projectile.GUNSETS.get(pr.guns, Projectile.AC_GUNS)
	for g: Variant in gset:
		var gd: Dictionary = gset[g]
		if not pr.gun_next.has(g):
			pr.gun_next[g] = [pr.life_t + pr.world.rng.randf_range(0.0, float(gd.every)), 0]
		var nx: Array = pr.gun_next[g]
		if pr.life_t < float(nx[0]):
			continue
		var aim := ac_aim(pr)
		var spread: float = gd.spread
		aim += Vector3(pr.world.rng.randf_range(-spread, spread), 0, pr.world.rng.randf_range(-spread, spread))
		aim.y = pr.world.ground_y(aim) + 0.15
		var muzzle := pr.aircraft_muzzle(String(g))
		pr.world.spawn("projectile", {"ptype": g, "team": pr.team, "pos": muzzle, "origin": muzzle, "target": aim, "T": float(gd.T) * pr.world.rng.randf_range(0.9, 1.1), "thrower": pr.eid, "by": pr.by})
		if String(gd.snd) != "":
			pr.world.fx_event([Fx.FAR_SOUND, String(gd.snd), float(gd.vol), pr.target])
		elif int(nx[1]) == 0:
			pr.world.fx_event([Fx.FAR_SOUND, "ac25", 0.0, pr.target])
		nx[1] = int(nx[1]) + 1
		if int(nx[1]) >= int(gd.burst):
			nx[1] = 0
			nx[0] = pr.life_t + float(gd.every) * pr.world.rng.randf_range(0.8, 1.2)
		else:
			nx[0] = pr.life_t + float(gd.gap)


## Something worth shooting near the target: soldiers and vehicles of the other
## side (any side, for an observer's demo), else the ground near the centre.
static func ac_aim(pr: Projectile) -> Vector3:
	var cands := []
	for s in pr.world.soldiers_near(pr.target, 38.0):
		if s.life == Soldier.Life.ALIVE and (pr.team < 0 or s.team != pr.team):
			cands.append(s.position)
	for v in pr.world.vehicles_near(pr.target, 40.0):
		if pr.team < 0 or v.team != pr.team:
			cands.append(v.position)
			cands.append(v.position)
	if not cands.is_empty():
		return cands[pr.world.rng.randi() % cands.size()]
	var a := pr.world.rng.randf() * TAU
	var r := sqrt(pr.world.rng.randf()) * 25.0
	return pr.target + Vector3(cos(a) * r, 0, sin(a) * r)
