class_name DebugRockets
extends RefCounted
## (host) FL_DEBUG_ROCKETS=S: an RPG round across the camera's focus every S
## seconds, from 25 m off to one side and 1.6 m over the ground, left to right
## on the screen, so a render catches a rocket in flight where it looks (its
## launch blast too). FL_DEBUG_ROCKETS_KIND picks the round: recoilless, atgm
## or sam (a missile steers for a point 35 m past the focus, a little high);
## cannon (a tank round; apfsds at a vehicle); mortar, arty (a shell whose arc comes down just
## past the focus); grad (a rocket launched just short of it); frag, smoke (a thrown grenade); bomb (dropped from a pass
## overhead); ac105, ac40, ac25 (gunship rounds from above); pod (a helicopter's
## rocket, fired a little from above); gmg (a 40 mm grenade from 30 m off);
## decoys (an aircraft's flares, popped FL_DEBUG_ROCKETS_UP m (25) over the
## focus as it crosses at 110 m/s); a10 (a gun run on the focus, coming in
## from the left of the screen).
## FL_DEBUG_ROCKETS_AT=T: the first at T seconds (1 by default);
## FL_DEBUG_ROCKETS_OFF=M: fired from M m off to the side (25), 2 to watch it leave.

var _every := 0.0
var _at := 1.0


## The rounds FL_DEBUG_ROCKETS asks for, or null when it doesn't.
static func from_env() -> DebugRockets:
	var every := OS.get_environment("FL_DEBUG_ROCKETS").to_float() if OS.has_environment("FL_DEBUG_ROCKETS") else 0.0
	if every <= 0.0:
		return null
	var r := DebugRockets.new()
	r._every = every
	r._at = OS.get_environment("FL_DEBUG_ROCKETS_AT").to_float() if OS.has_environment("FL_DEBUG_ROCKETS_AT") else 1.0
	return r


## The next round, once its time has come.
func tick(w: World) -> void:
	if w.time < _at:
		return
	_at = w.time + _every
	var at := w.cam.focus_pos if w.cam else Vector3.ZERO
	at.y = w.ground_y(at)
	var across := Vector3.RIGHT
	if w.cam and w.cam.cam:
		across = Defs.flat(w.cam.cam.global_basis.x).normalized()
	var from := at - across * (OS.get_environment("FL_DEBUG_ROCKETS_OFF").to_float() if OS.has_environment("FL_DEBUG_ROCKETS_OFF") else 25.0)
	from.y = w.ground_y(from) + 1.6
	var kind := OS.get_environment("FL_DEBUG_ROCKETS_KIND") if OS.has_environment("FL_DEBUG_ROCKETS_KIND") else "rocket"
	match kind:
		"cannon", "apfsds":
			# (apfsds: fired from just short of the focus, and shown shedding its
			# sabot as a round fired at a vehicle does)
			var to := at + across * 60.0 + Vector3(0, 1.0, 0)
			if kind == "apfsds":
				from = at - across * 4.0 + Vector3(0, 2.2, 0)
				if w.fx:
					w.fx._sabot(from, (to - from).normalized())
			w.fx_event([Fx.CANNON, from, to, 0])
		"mortar", "mortar_smoke", "mortar_illum", "arty":
			# a long arc whose last stretch comes down through the frame
			var o := at - across * 160.0
			o.y = w.ground_y(o) + 3.0
			var tgt := at + across * 18.0
			var t_total := (4.5 if kind != "arty" else 6.0) + 178.0 / float({"arty": 110.0}.get(kind, 60.0))
			w.spawn("projectile", {"ptype": kind, "team": 0, "pos": o, "origin": o, "target": tgt, "T": t_total, "thrower": 0})
		"grad":
			# launched just off to one side, so its burn climbs through the frame
			var o := at - across * 15.0
			o.y = w.ground_y(o) + 1.5
			var tgt := at + across * 300.0
			# (FL_DEBUG_ROCKETS_TEAM=1: the other side's, the smaller 122 mm rocket)
			w.spawn("projectile", {"ptype": kind, "team": OS.get_environment("FL_DEBUG_ROCKETS_TEAM").to_int(), "pos": o, "origin": o, "target": tgt, "T": 4.5 + 315.0 / 140.0, "thrower": 0})
			w.fx_event([Fx.LAUNCH, o, (tgt - o + Vector3(0, 120, 0)).normalized()])
		"frag", "smoke":
			var f := at - across * 7.0 + Vector3(0, 1.5, 0)
			w.spawn("projectile", {"ptype": kind, "team": 0, "pos": f, "vel": w.combat.ballistic_vel(f, at + across * 6.0), "thrower": 0, "fuse": 3.5})
		"bomb":
			w.spawn("projectile", {"ptype": ProjectileKind.BOMB, "team": 0, "pos": at - across * 70.0 + Vector3(0, 45.0, 0), "vel": across * 85.0, "thrower": 0})
		"ac105", "ac40", "ac25":
			var o := at - across * Projectile.AC_R + Vector3(0, Projectile.AC_ALT, 0)
			w.spawn("projectile", {"ptype": kind, "team": 0, "pos": o, "origin": o, "target": at + across * 8.0, "T": 2.0, "thrower": 0})
		"gmg":
			# a grenade machine gun's round from 30 m off, across the focus to burst 20 m past it
			var o := at - across * 30.0 + Vector3(0, 2.6, 0)
			var tgt := at + across * 20.0 + Vector3(0, 0.05, 0)
			tgt.y = w.ground_y(tgt) + 0.05
			w.fx_event([Fx.EXPLODE, tgt, 0.38, "he", false, Vector3.ZERO, GunFx.flight_time("gmg", o.distance_to(tgt))])
			w.fx_event([Fx.SHOT, o, tgt, Fx.HIT_DIRT, "gmg", 0])
		"autocannon":
			# an IFV's 25 mm HE from 60 m off, walking across the focus a round at a
			# time (FL_DEBUG_ROCKETS=0.3 for a burst); FL_DEBUG_AC_VFX picks the look
			var o := at - across * 60.0 + Vector3(0, 2.6, 0)
			var tgt := at + across * (fmod(w.time * 2.3, 1.0) * 10.0 - 5.0)
			tgt.y = w.ground_y(tgt) + 0.05
			var look := OS.get_environment("FL_DEBUG_AC_VFX") if OS.has_environment("FL_DEBUG_AC_VFX") else "ac"
			w.fx_event([Fx.EXPLODE, tgt, 0.38, look, false, Vector3.ZERO, GunFx.flight_time("ac", o.distance_to(tgt))])
			w.fx_event([Fx.SHOT, o, tgt, Fx.HIT_DIRT, "ac", 0])
		"decoys":
			var up := OS.get_environment("FL_DEBUG_ROCKETS_UP").to_float() if OS.has_environment("FL_DEBUG_ROCKETS_UP") else 25.0
			w.fx_event([Fx.DECOYS, 0, at - across * 12.0 + Vector3(0, up, 0), across * 110.0])
		"a10":
			var st := at + across * Projectile.A10_START
			st.y = maxf(w.terrain.landform.height(at), w.terrain.landform.height(st)) + Projectile.A10_ALT
			w.spawn("projectile", {"ptype": ProjectileKind.A10, "team": 0, "pos": st, "vel": across * Projectile.A10_SPEED, "target": at, "fuse": 0.0, "thrower": 0})
		"pod":
			# a helicopter's rocket: fired by a vehicle (any will do), so drawn as one off a pod
			var by_v: int = (w.vehicles[0] as Vehicle).eid if not w.vehicles.is_empty() else 0
			w.spawn("projectile", {"ptype": ProjectileKind.ROCKET, "team": 0, "pos": from + Vector3(0, 6.0, 0), "vel": (across * 75.0 + Vector3(0, -12.0, 0)), "thrower": by_v})
		_:
			var speed := {"recoilless": 90.0, "atgm": 26.0, "sam": 40.0}.get(kind, 60.0) as float
			w.spawn("projectile", {"ptype": kind, "team": 0, "pos": from, "vel": across * speed, "thrower": 0, "target": at + across * 35.0 + Vector3(0, 2.5, 0)})
			w.fx_event([Fx.LAUNCH, from, across])
