class_name FastRope
extends RefCounted
## (host) A troop helicopter putting her men down the ropes. She flies to the
## spot, holds a hover at rope height, and the men slide down two ropes, one
## from each door, the next man following before the last is off. No clear
## ground is needed, only somewhere to stand at the bottom, so it works in
## streets, yards and woods where she can't put down - but she hangs there, a
## still target, until the last man is off.
##
## The helicopter flies the phases (TroopLift: TO_ROPES in to the hover,
## ROPING men on the ropes, ROPES_IN the ropes coming in); this holds the
## order and works the ropes. How the ropes look is FastRopeView.

const AGL := 12.0  # the hover the ropes go out from, skids above the ground
const SLIDE := 5.5  # how fast a man comes down the rope (m/s)
const GAP := 1.2  # between one man on a rope and the next, so two at most share it
const RIG := 1.0  # kicking the ropes out before the first man goes, and hauling them in after

var dest := Vector3.INF  # where she's been sent to put her men down the ropes
var assault := Vector3.INF  # what they attack from the foot of the ropes (INF: they hold there)
var on_rope: Array = []  # the men on the ropes: [soldier, rope]
var _v: Vehicle
var _at := Vector3.INF  # the ground under the hover (kept once the order's been spent)
var _squads: Array = []  # the squads with men on the ground, so far
var _t := 0.0
var _home := false  # ropes in after a full stick: fly home, as after a landing


func _init(v: Vehicle) -> void:
	_v = v


## Has she anyone aboard to put down the ropes? (Any troop helicopter can:
## the ropes are part of her kit.)
func can_rope() -> bool:
	var v := _v
	if v.base() != "lift_heli" or v.is_auto() or v.gone or v.hp <= 0.0 or v.crashing != 0 or v.sling_cargo != null:
		return false
	return _next_aboard() != null


## The first man still waiting in the cabin for a rope, or null.
func _next_aboard() -> Soldier:
	for s: Variant in _v.passengers:
		if _aboard(s):
			return s
	return null


## Is `s` a man still in the cabin (not killed or already gone out)?
static func _aboard(s: Variant) -> bool:
	return is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN


## Fast-rope the men aboard at p (see the class notes). With `assault_to`
## they attack that from the foot of the ropes.
func order(p: Vector3, assault_to := Vector3.INF) -> void:
	var v := _v
	if not can_rope() or v.troop_lift.roping():
		return
	dest = v.world.nav.nearest_walkable(Vector3(p.x, 0.0, p.z))
	assault = assault_to
	_at = dest
	v.sling_target = null
	v.lift_dest = Vector3.INF
	v.lift_phase = TroopLift.Phase.TO_ROPES if (v.position.y - v.world.ground_y(v.position)) > 3.0 else TroopLift.Phase.CLIMB
	v.world.stat("fast_rope_order")


func hover() -> Vector3:
	return Vector3(_at.x, _v.heli_pilot.ground(_at) + AGL, _at.z)


## Where rope `i` is made fast on a helicopter of that hull: the bar over the
## cabin door on that side.
static func top_local(hs: Vector3, i: int) -> Vector3:
	return Vector3((hs.x * 0.5 + 0.25) * (1.0 if (i & 1) == 0 else -1.0), minf(hs.y * 0.62, 2.3), -hs.z * 0.04)


func _top(i: int) -> Vector3:
	return _v.position + Basis(Vector3.UP, _v.rotation.y) * top_local(_v._hull_size(), i)


## In the hover: the ropes are kicked out of both doors.
func ropes_out() -> void:
	var v := _v
	v.lift_phase = TroopLift.Phase.ROPING
	v.ropes = 2
	_t = RIG
	_home = false
	_squads.clear()
	v.world.push_props(v, {"ropes": v.ropes})
	v.world.stat("fast_rope_start")
	if not v.is_auto():
		v.world.send_msg(v.team, "info", "%s fast-roping at %s." % [v.display_name(), Defs.grid_ref(v.position)], v.position)


## Told to go elsewhere (or to stop) before the last man is out: nobody else
## leaves the cabin, but the pilot holds the hover until the men already on
## the ropes are down. The rest stay aboard.
func wave_off() -> void:
	var v := _v
	dest = Vector3.INF
	if v.lift_phase == TroopLift.Phase.TO_ROPES:
		v.lift_phase = TroopLift.Phase.HOLD
		v.flight_hold = v.position
	elif v.lift_phase == TroopLift.Phase.ROPING:
		v.lift_phase = TroopLift.Phase.ROPES_IN
		_t = RIG
		_home = false
		v.world.stat("fast_rope_waved_off")


## (hover) One man onto each rope every GAP seconds until the cabin is empty;
## then, the last of them down, the ropes come in and she's free.
func work(dt: float) -> void:
	var v := _v
	if v.lift_phase == TroopLift.Phase.ROPING:
		_roping(dt)
		return
	# ropes clear: haul them in and go
	if not on_rope.is_empty():
		return
	if v.ropes > 0:
		v.ropes = 0
		v.world.push_props(v, {"ropes": 0})
		_formed_up()
	_t -= dt
	if _t > 0.0:
		return
	if v.lift_dest != Vector3.INF:
		v.lift_phase = TroopLift.Phase.CRUISE
	elif _home:
		v.lift_phase = TroopLift.Phase.CLIMB
		var home := v.troop_lift.home_pad()
		if home:
			v.lift_dest = v.heli_pilot.landing_spot(home.position)
			v.lift_phase = TroopLift.Phase.CRUISE
	else:
		v.flight_hold = v.position
		v.lift_phase = TroopLift.Phase.HOLD


## (ROPING) The next man onto each rope every GAP seconds; once nobody's left
## to go, the ropes come in.
func _roping(dt: float) -> void:
	var v := _v
	_t -= dt
	if _t <= 0.0:
		_t = GAP
		for i in v.ropes:
			var next := _next_aboard()
			if next == null:
				break
			v.passengers.erase(next)
			var top := _top(i)
			next.rope_out(v, Vector3(top.x, top.y - 1.9, top.z), v.rotation.y + (PI * 0.5 if (i & 1) == 0 else -PI * 0.5))
			on_rope.append([next, i])
			v.world.stat("fast_rope_man")
		v._pax_changed()
	if can_rope():
		return
	# (the cabin list loses the dead and the men already gone)
	for s: Variant in v.passengers.duplicate():
		if not _aboard(s):
			v.passengers.erase(s)
	v.lift_phase = TroopLift.Phase.ROPES_IN
	_t = RIG
	_home = true
	dest = Vector3.INF


## The men on the ropes come down under the doors, braking for the ground. A
## man hit on the rope lets go.
func tick(dt: float) -> void:
	if on_rope.is_empty():
		return
	var v := _v
	for k in range(on_rope.size() - 1, -1, -1):
		var s: Soldier = on_rope[k][0]
		if not is_instance_valid(s) or s.gone or s.roped != v:
			on_rope.remove_at(k)
			continue
		if s.life != Soldier.Life.ALIVE:
			on_rope.remove_at(k)
			s.rope_fall(v.velocity)
			v.world.stat("fast_rope_fell")
			continue
		var top := _top(int(on_rope[k][1]))
		var foot := Vector3(top.x, 0.0, top.z)
		foot.y = v.world.ground_y(foot)
		var y := s.position.y - minf(SLIDE, 1.6 + (s.position.y - foot.y) * 1.5) * dt
		if y > foot.y + 0.05:
			s.position = Vector3(foot.x, y, foot.z)
			continue
		on_rope.remove_at(k)
		s.rope_land(foot)
		v.world.stat("fast_roped")
		# the first of a squad down cover the rest from where they landed
		if s.squad and not s.squad in _squads:
			_squads.append(s.squad)
			var lead: Soldier = s.squad.get_leader()
			if lead and lead.life == Soldier.Life.ALIVE:
				lead.say("Off the rope! Move, move!" if v.team == 0 else "Down! Spread out!", true)
			var fwd := Defs.dir_of(v.rotation.y)
			s.squad.order_defend(_at + fwd * 5.0, fwd)


## Everyone's down: the squads get on with what they came for.
func _formed_up() -> void:
	var fwd := Defs.dir_of(_v.rotation.y)
	for sq: Variant in _squads:
		if not is_instance_valid(sq) or not sq.has_alive_members():
			continue
		if assault != Vector3.INF:
			sq.order_assault(assault, Defs.flat(assault - _at).normalized())
		else:
			sq.order_defend(_at + fwd * 5.0, fwd)
	_squads.clear()
	assault = Vector3.INF
	_v.world.stat("fast_rope_done")


## Shot down with men on the ropes: they fall from wherever they'd got to.
func cut() -> void:
	var v := _v
	for row: Variant in on_rope:
		var s: Soldier = row[0]
		if is_instance_valid(s) and not s.gone and s.roped == v:
			s.rope_fall(v.velocity)
			v.world.stat("fast_rope_fell")
	on_rope.clear()
	_squads.clear()
	dest = Vector3.INF
	if v.ropes > 0:
		v.ropes = 0
		v.world.push_props(v, {"ropes": 0})
