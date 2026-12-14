class_name Gunship
extends RefCounted
## (host) An attack helicopter's crew: flies straight to her orders, then
## circles whatever she is fighting at 60-75 m, nose on the target, with chain
## gun bursts and rocket salvos (RocketPods).

const ALT := 14.0

var dest := Vector3.INF  # where she was sent (y unused), INF with no orders
var _v: Vehicle


func _init(v: Vehicle) -> void:
	_v = v


func tick(dt: float) -> void:
	var v := _v
	v.scan_t -= dt
	v.rockets.ready_in -= dt
	if v.scan_t <= 0.0:
		v.scan_t = 0.4
		v._scan()
		HeliRadar.sweep(v)  # (the fire-control radar, on the gunships that carry one)
	var want := Vector3(v.position.x, ALT, v.position.z)
	var has_t := v._target_ok()
	if has_t:
		var tp := v.target.position
		var to := Defs.flat(v.position - tp)
		var ang := atan2(to.z, to.x) + dt * 0.22
		var rad := clampf(to.length(), 60.0, 75.0)
		want = tp + Vector3(cos(ang), 0.0, sin(ang)) * rad
		if dest != Vector3.INF and Defs.flat(tp - dest).length() > 110.0:
			want = dest
	elif dest != Vector3.INF:
		want = dest
	want.y = v.world.ground_y(want) + (ALT if v.hp > v.max_hp * 0.25 else ALT * 0.7)
	# On the way there she flies nose first; near the firing position the
	# pilot swings the nose onto the target and holds it there, side-stepping.
	var face := INF
	if has_t and Defs.flat(want - v.position).length() < 30.0:
		face = Defs.yaw_of(Defs.flat(v.target.position - v.position))
	v.heli_pilot.fly_to(want, dt, face)
	v._turret_tick(dt)
	v._fire_tick()
	v.rockets.tick()
	if has_t and v.rockets.ready_in <= 0.0 and v._aim_err() < 0.35 and v.may_engage(v.target):
		var dist := Defs.flat(v.target.position - v.position).length()
		var worth := v.target is Vehicle or v.target is Structure
		if v.target is Soldier:
			var n := 0
			for o in v.world.soldiers_near(v.target.position, 6.0):
				if o.team == v.target.team and o.life == Soldier.Life.ALIVE:
					n += 1
			worth = n >= 3
		if worth and dist < 100.0 and int(v.vdef.get("rockets", 4)) > 0:
			v.rockets.salvo()
