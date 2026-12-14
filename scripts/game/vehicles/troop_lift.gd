class_name TroopLift
extends RefCounted
## (host) A troop helicopter's sorties. Sent somewhere, she lifts off, flies
## there, puts down on clear ground and the troops pile out; then she flies
## home to the pad. Or she picks a vehicle up on her sling and sets it down
## where she's sent (SlingLoad), or hovers and puts her men down the ropes
## (FastRope). Door gunners fire at whatever they can see on the way.
##
## Where she is in the sortie is Vehicle.lift_phase; where she's going,
## Vehicle.lift_dest. How she flies each leg is HelicopterFlight's.

enum Phase {
	GROUNDED,  # on the ground, rotor turning over or winding down
	CLIMB,  # lifting off, or climbed out with nowhere to go yet
	CRUISE,  # out at cruise height and down the approach to the spot
	LAND,  # setting down (or lowering a load onto the ground)
	UNLOAD,  # on the ground while the troops pile out
	TO_LOAD,  # flying in over a vehicle to lift on the sling
	HOOK,  # holding the hover over it while it's hooked on
	HOLD,  # told to stop: holding where she is
	TO_ROPES,  # flying in to the hover the ropes go out from
	ROPING,  # men on the ropes
	ROPES_IN,  # the last man down (or waved off): hauling the ropes in
}

const CLIMB_OUT := 16.0  # where she waits, above the ground, with nowhere to go
const UNLOAD_TIME := 3.0  # on the ground while the troops pile out

var _v: Vehicle
var _unload_t := 0.0


func _init(v: Vehicle) -> void:
	_v = v


## Busy with the ropes: nothing else can be asked of her until they're in.
func roping() -> bool:
	return _v.lift_phase == Phase.ROPING or _v.lift_phase == Phase.ROPES_IN


## Her own pad, if it's still hers and far enough off to fly to.
func home_pad() -> Structure:
	var v := _v
	var home := v.heli_home if v.heli_home and not v.heli_home.gone and v.heli_home.team == v.team else null
	if home and Defs.flat(home.position - v.position).length() > 20.0:
		return home
	return null


## Sent to p: she'll land on clear ground near it. A landing or a hold is
## broken off for the new spot; the ropes are waved off.
func order_move(p: Vector3) -> void:
	var v := _v
	v.lift_dest = v.heli_pilot.landing_spot(p)
	v.fast_rope.wave_off()
	if v.lift_phase in [Phase.LAND, Phase.UNLOAD, Phase.HOLD]:
		v.lift_phase = Phase.CRUISE if (v.position.y - v.world.ground_y(v.position)) > 3.0 else Phase.CLIMB


## Told to stop: she holds where she is (sitting tight on the ground if she's
## there). Men already on the ropes are let down first.
func stop() -> void:
	var v := _v
	v.sling_target = null
	v.lift_dest = Vector3.INF
	v.flight_hold = v.position
	v.fast_rope.wave_off()
	if v.lift_phase != Phase.ROPES_IN:
		v.lift_phase = Phase.HOLD if (v.position.y - v.world.ground_y(v.position)) > 0.6 else Phase.GROUNDED


func tick(dt: float) -> void:
	var v := _v
	v.sling.tick(dt)
	v.fast_rope.tick(dt)
	v.scan_t -= dt
	if v.scan_t <= 0.0:
		v.scan_t = 0.5
		v._scan()
	if v._target_ok() and (v.position.y - v.world.ground_y(v.position)) > 3.0:
		v._turret_tick(dt)  # traverse before the door gunner can fire
		v._fire_tick()
	match v.lift_phase:
		Phase.GROUNDED:
			_grounded(dt)
		Phase.CLIMB:
			_climb(dt)
		Phase.CRUISE:
			# out over the ground at cruise height, then down the approach
			# into a low hover over the spot (or the drop height for a load)
			if v.heli_pilot.fly_to(v.heli_pilot.hover_over(v.lift_dest), dt):
				v.sling.hold_t = 0.0
				v.lift_phase = Phase.LAND
		Phase.LAND:
			_land(dt)
		Phase.TO_LOAD:
			_to_load(dt)
		Phase.HOOK:
			_hook(dt)
		Phase.UNLOAD:
			_unload(dt)
		Phase.HOLD:
			v.heli_pilot.fly_to(v.flight_hold, dt)
		Phase.TO_ROPES:
			# in to the hover the ropes go out from
			if v.fast_rope.dest == Vector3.INF or not v.can_rope():
				v.fast_rope.dest = Vector3.INF
				v.lift_phase = Phase.CLIMB
			elif v.heli_pilot.fly_to(v.fast_rope.hover(), dt):
				v.fast_rope.ropes_out()
		Phase.ROPING, Phase.ROPES_IN:
			v.heli_pilot.fly_to(v.fast_rope.hover(), dt)
			v.fast_rope.work(dt)


## Sitting on the ground: the rotor winds up when she's given somewhere to go.
func _grounded(dt: float) -> void:
	var v := _v
	v.heli_pilot.fly_to(Vector3(v.position.x, v.heli_pilot.ground(v.position), v.position.z), dt)
	var tasked := v.lift_dest != Vector3.INF and Defs.flat(v.lift_dest - v.position).length() > 0.7
	v.heli_pilot.spool(dt, tasked)
	if tasked:
		v.lift_phase = Phase.CLIMB


func _climb(dt: float) -> void:
	var v := _v
	if v.sling_target == null and v.lift_dest == Vector3.INF and v.fast_rope.dest == Vector3.INF:
		# nowhere to go yet: climb out and wait up there
		v.heli_pilot.spool(dt, true)
		v.heli_pilot.fly_to(Vector3(v.position.x, v.world.ground_y(v.position) + CLIMB_OUT, v.position.z), dt)
	elif v.heli_pilot.lift_off(dt):
		if v.sling_target != null:
			v.lift_phase = Phase.TO_LOAD
		else:
			v.lift_phase = Phase.TO_ROPES if v.fast_rope.dest != Vector3.INF else Phase.CRUISE


func _land(dt: float) -> void:
	var v := _v
	if v.sling_cargo != null:
		# lower the load onto the ground, hold it there until it has
		# stopped swinging, then let go
		if v.heli_pilot.fly_to(Vector3(v.lift_dest.x, v.heli_pilot.ground(v.lift_dest) + v.sling_hang(), v.lift_dest.z), dt):
			v.sling.hold_t += dt
			if (v.sling.hold_t > 1.2 and v.sling.swing.length() < 0.4) or v.sling.hold_t > 6.0:
				v.sling.release()
				v.lift_dest = Vector3.INF
				v.lift_phase = Phase.CLIMB
		return
	var touchdown := Vector3(v.lift_dest.x, v.heli_pilot.ground(v.lift_dest), v.lift_dest.z)
	if v.heli_pilot.fly_to(touchdown, dt):
		v.lift_dest = Vector3.INF
		if not v.passengers.is_empty():
			v.dismount()
			_unload_t = UNLOAD_TIME
			v.lift_phase = Phase.UNLOAD
		else:
			v.lift_phase = Phase.GROUNDED


## The troops pile out with the rotor turning; then home to the pad.
func _unload(dt: float) -> void:
	var v := _v
	v.heli_pilot.fly_to(Vector3(v.position.x, v.heli_pilot.ground(v.position), v.position.z), dt)
	v.heli_pilot.spool(dt, true)
	_unload_t -= dt
	if _unload_t <= 0.0:
		v.lift_phase = Phase.GROUNDED
		var home := home_pad()
		if home:
			v.lift_dest = v.heli_pilot.landing_spot(home.position)


## The vehicle to lift, if it can still be lifted (else she gives it up).
func _load() -> Vehicle:
	var v := _v
	var tv := v.sling_target
	if tv == null or tv.gone or not v.can_sling(tv):
		v.sling_target = null
		v.lift_phase = Phase.CLIMB
		return null
	return tv


func _to_load(dt: float) -> void:
	var v := _v
	var tv := _load()
	if tv == null:
		return
	# straight in and down the approach to a hover over the load
	if v.heli_pilot.fly_to(tv.position + Vector3(0, tv._hull_size().y + SlingLoad.ROPE + 3.0, 0), dt):
		v.sling.hold_t = 0.0
		v.lift_phase = Phase.HOOK


func _hook(dt: float) -> void:
	var v := _v
	var tv := _load()
	if tv == null:
		return
	var hover := tv.position + Vector3(0, tv._hull_size().y + SlingLoad.ROPE, 0)
	if v.heli_pilot.fly_to(hover, dt):
		v.sling.hold_t += dt
		if v.sling.hold_t > 1.5:
			v.sling.hook(tv)
	else:
		v.sling.hold_t = 0.0
