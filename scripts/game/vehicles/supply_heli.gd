class_name SupplyHeli
extends RefCounted
## (host) A supply helicopter's round: waits on her pad, picks the FOB that
## needs supply most, flies the load out, lands and unloads beside it, then
## flies home to her pad (Vehicle.heli_home, else the depot) and waits again.

enum Phase { ON_PAD, LIFT_OUT, FLY_OUT, LAND_OUT, LIFT_HOME, FLY_HOME, LAND_HOME, UNLOAD }

const UNLOAD_TIME := 3.0
const PAD_WAIT := 12.0
const NO_FOB_WAIT := 5.0

var phase := Phase.ON_PAD
var dest: Structure = null  # the FOB she's carrying the load to
var _v: Vehicle
var _t := 0.0  # waiting on the pad, or unloading


func _init(v: Vehicle) -> void:
	_v = v


func tick(dt: float) -> void:
	var v := _v
	match phase:
		Phase.ON_PAD:
			_on_pad(dt)
		Phase.LIFT_OUT:
			if v.heli_pilot.lift_off(dt):
				phase = Phase.FLY_OUT
		Phase.LIFT_HOME:
			if v.heli_pilot.lift_off(dt):
				phase = Phase.FLY_HOME
		Phase.FLY_OUT:
			if dest == null or dest.gone or dest.team != v.team:
				phase = Phase.FLY_HOME
				return
			if _fly_over(dest.position + Vector3(9.0, 0, 0), dt):
				phase = Phase.LAND_OUT
		Phase.FLY_HOME:
			if _fly_over(_home_spot(), dt):
				phase = Phase.LAND_HOME
		Phase.LAND_OUT:
			if _land(dt):
				_t = UNLOAD_TIME
				phase = Phase.UNLOAD
		Phase.LAND_HOME:
			if _land(dt):
				phase = Phase.ON_PAD
				_t = PAD_WAIT
		Phase.UNLOAD:
			_unload(dt)


## Waiting on the pad, then pick the FOB that needs supply most.
func _on_pad(dt: float) -> void:
	var v := _v
	v.heli_pilot.fly_to(Vector3(v.position.x, v.heli_pilot.ground(v.position), v.position.z), dt)
	_t -= dt
	v.heli_pilot.spool(dt, false)
	if _t > 0.0:
		return
	dest = null
	var low := 1e9
	for f: Variant in v.world.rules.fobs(v.team):
		var need: float = f.supply + Defs.flat(f.position - v.position).length() * 0.5
		if need < low:
			low = need
			dest = f
	if dest == null:
		_t = NO_FOB_WAIT
		return
	phase = Phase.LIFT_OUT


## Her own pad while it stands, else the depot.
func _home_spot() -> Vector3:
	var v := _v
	var home := v.heli_home if v.heli_home and not v.heli_home.gone and v.heli_home.team == v.team else null
	return home.position if home else v.world.rules.depots[v.team].position + Vector3(0, 0, -12)


## Climb out, cruise, and down the approach into a hover over `goal`; true there.
func _fly_over(goal: Vector3, dt: float) -> bool:
	var v := _v
	if v.heli_pilot.fly_to(v.heli_pilot.hover_over(goal), dt):
		v.flight_hold = Vector3(goal.x, v.heli_pilot.ground(goal), goal.z)
		return true
	return false


## Down from the hover onto the ground under it; true once down.
func _land(dt: float) -> bool:
	var v := _v
	v.flight_hold.y = v.heli_pilot.ground(v.flight_hold)
	return v.heli_pilot.fly_to(v.flight_hold, dt)


func _unload(dt: float) -> void:
	var v := _v
	v.flight_hold.y = v.heli_pilot.ground(v.flight_hold)
	v.heli_pilot.fly_to(v.flight_hold, dt)
	v.heli_pilot.spool(dt, true)
	_t -= dt
	if _t > 0.0:
		return
	if dest and not dest.gone and dest.team == v.team:
		var load_v := int(v.vdef.get("load", 80))
		dest.supply += load_v
		dest.net_dirty = true
		v.world.fx_event([Fx.DELIVER, dest.position + Vector3(0, 4, 0), load_v, v.team])
		v.world.stat("heli_delivered")
		v.world.rules.note_income(v.team, load_v)
	phase = Phase.LIFT_HOME
