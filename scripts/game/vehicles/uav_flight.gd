class_name UavFlight
extends RefCounted
## (host) A reconnaissance drone (a "uav" vehicle) circles the spot it's sent
## to (Vehicle.uav_dest), high up, spotting for its side (and the armed ones
## fire missiles at what they find). Not the soldiers' FPV drones (Drone).

var _v: Vehicle
var _orbit := 0.0  # where round its circle it is (radians)


func _init(v: Vehicle) -> void:
	_v = v


func tick(dt: float) -> void:
	var v := _v
	v.scan_t -= dt
	if v.scan_t <= 0.0:
		v.scan_t = 0.5
		v._scan()
	var alt := float(v.vdef.get("alt", 20.0))
	var c := v.uav_dest if v.uav_dest != Vector3.INF else Vector3(v.position.x, 0, v.position.z)
	var rad := float(v.vdef.get("orbit", 16.0))
	var spd := float(v.vdef.speed)
	var to_c := Defs.flat(c - v.position)
	var want: Vector3
	if to_c.length() > rad * 1.6:
		want = c
	else:
		_orbit += dt * spd / maxf(rad, 4.0)
		want = c + Vector3(cos(_orbit), 0, sin(_orbit)) * rad
	var fl := Defs.flat(want - v.position)
	v.velocity = v.velocity.move_toward(fl.normalized() * minf(spd, fl.length() * 1.5), 6.0 * dt)
	v.position += v.velocity * dt
	v.position.y = maxf(v.world.ground_y(v.position) + 4.0, move_toward(v.position.y, v.world.terrain.landform.height(v.position + v.velocity * 2.0) + alt, 4.0 * dt))
	if v.velocity.length() > 0.3:
		var p := v.motion_profile()
		var next := VehicleMotion.slew(v.rotation.y, v.yaw_rate, Defs.yaw_of(v.velocity), float(p.hull_turn), float(p.hull_accel), dt)
		v.rotation.y = next.x
		v.yaw_rate = next.y
	if v._target_ok():
		v._turret_tick(dt)
		v._fire_tick()
