class_name SlingLoad
extends RefCounted
## (host) A lift helicopter carrying a vehicle on her sling: hooking it from
## the hover, the load swinging under the hook as she flies, setting it down,
## and the load falling if she's lost on the way.
##
## Who carries whom stays on the vehicles (Vehicle.sling_target, sling_cargo,
## slung_by, and sling_eid for the clients' cables); the helicopter flies the
## pick-up and the set-down as phases of TroopLift. How the cables
## look is SlingView.

const ROPE := 7.0  # from the hook under the helicopter to the top of the load

var swing := Vector3.ZERO  # where the load hangs, off plumb under the hook
var hold_t := 0.0  # how long she's held the hover over the load, or with it on the ground
var _v: Vehicle
var _swing_v := Vector3.ZERO
var _hook_v := Vector3.ZERO  # the hook's velocity last tick, for the swing


func _init(v: Vehicle) -> void:
	_v = v


## Can this helicopter lift that vehicle on its sling?
func can_carry(c: Vehicle) -> bool:
	var v := _v
	return v.base() == "lift_heli" and int(v.vdef.get("sling", -1)) >= 0 and c != null and c != v and not c.gone and c.team == v.team \
		and not c.is_heli() and not c.is_boat() and not c.is_auto() and c.weight() <= int(v.vdef.sling) and c.slung_by == null and v.sling_cargo == null


## Go and pick that vehicle up (it's hooked from the hover, then waits,
## hanging, for the order to take it somewhere).
func order(c: Vehicle) -> void:
	var v := _v
	if not can_carry(c) or v.troop_lift.roping():
		return
	v.fast_rope.dest = Vector3.INF
	v.sling_target = c
	v.lift_dest = Vector3.INF
	hold_t = 0.0
	v.lift_phase = TroopLift.Phase.TO_LOAD if (v.position.y - v.world.ground_y(v.position)) > 3.0 else TroopLift.Phase.CLIMB
	v.world.stat("sling_order")


## How far the load hangs below the helicopter (0 without one).
func hang() -> float:
	return 0.0 if _v.sling_cargo == null else ROPE + _v.sling_cargo._hull_size().y


func hook(c: Vehicle) -> void:
	var v := _v
	v.sling_target = null
	v.sling_cargo = c
	v.sling_eid = c.eid
	c.slung_by = v
	c.path = PackedVector3Array()
	c.path_i = 0
	c.speed = 0.0
	c.velocity = Vector3.ZERO
	c.assault = false
	swing = Vector3.ZERO
	_swing_v = Vector3.ZERO
	_hook_v = Defs.flat(v.velocity)
	v.lift_phase = TroopLift.Phase.CLIMB
	v.world.stat("sling_hooked")
	if not v.is_auto():
		v.world.send_msg(v.team, "info", "%s has %s on the sling." % [v.display_name(), c.display_name()], v.position)


## Set the load down where it hangs (on the ground under it).
func release() -> void:
	var v := _v
	var c := v.sling_cargo
	v.sling_cargo = null
	v.sling_eid = 0
	if c == null or c.gone:
		return
	c.slung_by = null
	c.position = v.world.nav.nearest_walkable(Vector3(c.position.x, 0, c.position.z), true, c.is_tracked())
	c.position.y = v.world.terrain.landform.height(c.position)
	c.velocity = Vector3.ZERO
	v.world.stat("sling_delivered")
	if not v.is_auto():
		v.world.send_msg(v.team, "info", "%s set down at %s." % [c.display_name(), Defs.grid_ref(c.position)], c.position)


## The helicopter carrying `c` is gone (shot down, say): it falls.
static func drop(c: Vehicle) -> void:
	var world := c.world
	var h := c.position.y - world.ground_y(c.position)
	c.slung_by = null
	c.position = world.nav.nearest_walkable(Vector3(c.position.x, 0, c.position.z), true, c.is_tracked())
	c.position.y = world.terrain.landform.height(c.position)
	c.velocity = Vector3.ZERO
	if h > 3.0:
		c.take_damage(c.max_hp * clampf(h / 30.0, 0.15, 0.9), null)
		world.fx_event([Fx.DEBRIS, c.position + Vector3(0, 0.5, 0), Color(0.3, 0.28, 0.24), 10])
		world.fx_event([Fx.SOUND, "thud", c.position])
	world.stat("sling_dropped")


## The load hangs under the hook as a pendulum: it lags when she
## accelerates, swings forward when she flares to stop, and trails back in
## the airflow in cruise, then the swing slowly dies away.
func tick(dt: float) -> void:
	var v := _v
	var c := v.sling_cargo
	if c == null:
		return
	if c.gone:
		v.sling_cargo = null
		v.sling_eid = 0
		return
	var length := ROPE + c._hull_size().y * 0.5
	var hook_v := Defs.flat(v.velocity)
	if dt > 0.0:
		var hook_a := (hook_v - _hook_v) / dt
		var w2 := 9.81 / length
		var air := -hook_v * (hook_v.length() * 0.008)
		_swing_v += (-swing * w2 - hook_a + air - _swing_v * (0.6 * sqrt(w2))) * dt
		swing += _swing_v * dt
		var most := length * 0.45
		if swing.length() > most:
			swing = swing.limit_length(most)
			_swing_v -= swing.normalized() * maxf(0.0, _swing_v.dot(swing.normalized()))
	_hook_v = hook_v
	var off := swing.length()
	var rise := length - sqrt(maxf(0.0, length * length - off * off))
	c.position = v.position + Vector3(swing.x, -ROPE - c._hull_size().y + rise, swing.z)
	c.rotation.y = lerp_angle(c.rotation.y, v.rotation.y, 1.0 - exp(-dt * 0.8))
	c.velocity = v.velocity + _swing_v
