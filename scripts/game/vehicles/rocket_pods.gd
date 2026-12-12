class_name RocketPods
extends RefCounted
## (host) A helicopter's rocket pods. A salvo ripples off them, left and right
## in turn a tenth of a second or so apart, as the pilot holds the trigger: not
## all at once. Where each goes is settled as the salvo starts (the same draws
## as ever), so a target that dies part way through still gets the rest of it.
## Fired by the gunship's crew (Gunship) or by a player at the controls
## (PilotControls).

const RIPPLE := 0.12
const RELOAD := 9.0

var ready_in := 6.0  # seconds until the pods may fire another salvo
var _v: Vehicle
var _ripple: Array = []  # [when, which pod side (+1/-1), aim point] rockets still to leave


func _init(v: Vehicle) -> void:
	_v = v


## `at`: where a pilot laid them (the nose's line on the ground), else the target.
func salvo(at := Vector3.INF) -> void:
	var v := _v
	ready_in = RELOAD
	for i in int(v.vdef.get("rockets", 4)):
		var aim: Vector3 = (at if at.is_finite() else v.target.center_point()) + Vector3(v.world.rng.randf_range(-2.5, 2.5), 0, v.world.rng.randf_range(-2.5, 2.5))
		_ripple.append([v.world.time + i * RIPPLE, 1.0 if i % 2 == 0 else -1.0, aim])
	tick()


## Fires the rockets of a salvo whose time has come.
func tick() -> void:
	var v := _v
	while not _ripple.is_empty() and v.world.time >= float(_ripple[0][0]) - 0.001:
		var r: Array = _ripple.pop_front()
		var fwd := Defs.dir_of(v.rotation.y)
		var side := fwd.cross(Vector3.UP)
		var from := v.position + Vector3(0, 1.2, 0) + side * float(r[1]) * 1.1 + fwd * 1.0
		var vel := ((r[2] as Vector3) - from).normalized() * 75.0
		v.world.spawn("projectile", {"ptype": ProjectileKind.ROCKET, "team": v.team, "pos": from, "vel": vel, "thrower": v.eid})
		v.world.fx_event([Fx.LAUNCH, from, vel.normalized()])
		v.last_fire_t = v.world.time
