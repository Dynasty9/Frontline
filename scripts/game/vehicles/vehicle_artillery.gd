class_name VehicleArtillery
extends RefCounted

# Self-propelled artillery (and a warship's main battery): laying the gun on
# fire missions or spotted enemies in range, firing the salvo round by round,
# then reloading. (The missions queue on Vehicle.fire_queue; arty_t is when
# the gun is ready again.)

var salvo := 0  # rounds of the salvo still to fire
var _salvo_t := 0.0
var _salvo_at := Vector3.INF
var _salvo_rounds: Array = []  # the fire mission being fired: [aim, kind, mission, first, last] a round (empty: a salvo on _salvo_at)
var _salvo_i := 0
var _v: Vehicle


func _init(v: Vehicle) -> void:
	_v = v


## Halted, it lays its gun (or raises its launcher) on spotted enemies in
## range - or on the player's fire missions - and fires a salvo, then reloads.
func tick(dt: float) -> void:
	var v := _v
	var a: Dictionary = v.vdef.art
	if salvo > 0:
		var want := Defs.yaw_of(Defs.flat(_salvo_at - v.position)) - v.rotation.y
		v._slew_turret(want, dt)
		v._lay_yaw = want
		_salvo_t -= dt
		if _salvo_t <= 0.0 and absf(wrapf(want - v.turret_yaw, -PI, PI)) < 0.06:
			_fire_shell(a)
			salvo -= 1
			_salvo_t = float(a.get("gap", 0.8))
			if salvo <= 0:
				v._lay_yaw = INF
		return
	if v.path_pending or (v.path_i < v.path.size() and not v.piloted and not v.is_boat()) or v.world.time < v.arty_t:
		return
	var tp := Vector3.INF
	var gid := FireMission.gun_of_art(a)
	_salvo_rounds = []
	if not v.fire_queue.is_empty():
		var job: Variant = v.fire_queue.pop_front()
		if job is Array:
			# a fire mission: one aim point a round, laid in its sheaf
			_salvo_rounds = job
			tp = Vector3.ZERO
			for r: Array in _salvo_rounds:
				tp += r[0] as Vector3
			tp /= float(maxi(1, _salvo_rounds.size()))
		else:
			tp = job
	elif not v.piloted:
		tp = v.world.rules.mortar_target(v.team, v.position, float(FireMission.gun(gid).min), float(FireMission.gun(gid).max))
	if tp == Vector3.INF:
		# (a crew look again in a couple of seconds; a player's trigger isn't kept waiting)
		if not v.piloted:
			v.arty_t = v.world.time + 2.0
		return
	_salvo_at = tp
	salvo = int(a.get("salvo", 3)) if _salvo_rounds.is_empty() else _salvo_rounds.size()
	_salvo_i = 0
	_salvo_t = float(a.get("lay", 2.0))
	# (a longer mission than one salvo takes the gun that much longer to be ready again)
	v.arty_t = v.world.time + float(a.get("cd", 18.0)) * maxf(1.0, float(salvo) / float(a.get("salvo", 3)))
	v.world.stat("arty_mission")


func _fire_shell(a: Dictionary) -> void:
	var v := _v
	var fwd := Defs.dir_of(v.rotation.y + v.turret_yaw)
	var from := v.position + Vector3(0, float(v.vdef.get("gun_h", 2.2)) + 1.2, 0) + fwd * float(a.get("muzzle", 4.0))
	var mounts: Array = a.get("mounts", [])
	if not mounts.is_empty():
		# a warship's salvo leaves her turrets in turn, each where it stands on her deck
		var z := float(mounts[salvo % mounts.size()])
		from = v.position + Defs.dir_of(v.rotation.y) * -z + Vector3(0, float(v.vdef.get("gun_h", 2.2)) + 0.6, 0) + fwd * float(a.get("muzzle", 4.0))
	var gid := FireMission.gun_of_art(a)
	var aim := _salvo_at
	var mission := 0
	var first := false
	var last := false
	if _salvo_i < _salvo_rounds.size():
		var rd: Array = _salvo_rounds[_salvo_i]
		aim = rd[0]
		mission = int(rd[2])
		first = bool(rd[3])
		last = bool(rd[4])
	_salvo_i += 1
	var d := Defs.flat(aim - from).length()
	var err := FireMission.errors(gid, d)
	var bias := v.world.combat.lay(v.eid, from, aim, gid, mission)
	var tp := FireMission.fall(v.world.rng, aim, Defs.flat(aim - from), Vector2(err.x, err.y), bias)
	tp.y = 0.05
	var shell := String(a.get("shell", "arty"))
	var tof := FireMission.time_of_flight(gid, d)
	v.world.spawn("projectile", {"ptype": shell, "team": v.team, "pos": from, "origin": from, "target": tp, "T": tof, "thrower": v.eid, "aim": Vector3(aim.x, 0.0, aim.z), "splash": first})
	if shell == "grad":
		v.world.fx_event([Fx.LAUNCH, from, (fwd + Vector3(0, 1.2, 0)).normalized()])
	elif v.is_boat():
		v.world.fx_event([Fx.NAVAL_GUN, from, fwd, 2.0 if shell == ProjectileKind.NAVAL else 1.0])
		v.recoil(-fwd)
	else:
		v.world.fx_event([Fx.MORTAR, from])
		v.recoil(-fwd)
	v.last_fire_t = v.world.time
	v.world.stat("arty_round")
	if first:
		v.world.send_msg(v.team, "info", "%s: shot, over. Time of flight %d." % [v.display_name(), int(roundf(tof))], aim)
	if last:
		v.world.stat("fm_complete")
