class_name SupplyTruck
extends RefCounted
## (host) A supply lorry's run: out along its road to the FOB (Vehicle.route,
## driven by VehicleDriver), the load handed over, and back the way it came.
## Enemy roadblocks across the road stop it and tell its side the road is cut;
## a watchdog backs it off and finds it a way round when it gets nowhere.
## What others read stays on Vehicle: returning, blocked_t.

var _v: Vehicle
## A lorry that had to find its own way round something on the way out: the
## road home it came by, to go back on (see _reroute).
var _road_home := PackedVector3Array()


func _init(v: Vehicle) -> void:
	_v = v


func tick(dt: float) -> void:
	var v := _v
	if v.route_i >= v.route.size():
		if not v.returning:
			v.world.rules.truck_arrived(v)
			v.returning = true
			if _road_home.is_empty():
				v.route.reverse()
			else:
				v.route = _road_home
				_road_home = PackedVector3Array()
			v.route_i = 1
			v.speed = 0.0
			return
		v.world.rules.truck_home(v)
		return
	if _road_blocked():
		v.blocked_t += dt
		v.speed = 0.0
		v.velocity = Vector3.ZERO
		if v.blocked_t > 5.0:
			v.world.rules.truck_blocked(v)
		return
	v.blocked_t = 0.0
	if v.driver.unstick_t > 0.0:
		# backing off what it's hung up on before it sets off again
		v.driver.unstick_t -= dt
		v.speed = move_toward(v.speed, -2.6, 8.0 * dt)
		v.yaw_rate = move_toward(v.yaw_rate, 0.0, 2.0 * dt)
		v.hull.move_by(Defs.dir_of(v.rotation.y) * v.speed, dt)
		return
	_watch(dt)
	v.route_i = v.driver.follow(v.route, v.route_i, dt, float(v.vdef.speed))


## The lorry's watchdog. Its road was laid when the FOB went up; since then a
## wreck may lie across it, a building may stand on it, or the driver may
## have got himself wedged at a corner. It never looked again: it sat there
## with its engine running, and the FOB starved. Getting nowhere for a few
## seconds, the driver backs off and finds his own way round to where the
## road was taking him.
func _watch(dt: float) -> void:
	var v := _v
	var circling := v.driver.no_progress(v.route_i, v.route[mini(v.route_i, v.route.size() - 1)], dt)
	if not circling:
		if Defs.flat(v.position - v._stuck_p).length() > 1.5:
			v._stuck_p = v.position
			v._stuck_t = 0.0
			return
		v._stuck_t += dt
		if v._stuck_t < 4.0:
			return
	v._stuck_t = 0.0
	v._stuck_p = v.position
	if Defs.flat(v.route[v.route.size() - 1] - v.position).length() < v._hull_size().z * 0.5 + 2.5:
		# pulled up against the FOB (or the depot) it was making for, the
		# spot at the end of its road a cab's length further in: it's there
		v.route_i = v.route.size()
		v.world.stat("truck_pulled_up")
		return
	v.world.stat("truck_unstick")
	v.driver.note_stuck()
	v.driver.unstick_t = 1.2
	if not _reroute():
		# no way through at all (a wreck across a lane between walls): the
		# side hears its road is cut, and the driver keeps trying
		v.world.rules.truck_blocked(v)


func _reroute() -> bool:
	var v := _v
	var goal := v.route[v.route.size() - 1]
	var path_v := v.world.nav.find_path(v.position, goal, true)
	if path_v.is_empty():
		return false
	if not v.returning and _road_home.is_empty():
		_road_home = v.route.duplicate()
		_road_home.reverse()
	var fresh := PackedVector3Array([Defs.flat(v.position)])
	fresh.append_array(path_v)
	v.route = fresh
	v.route_i = 1
	v.world.stat("truck_reroute")
	return true


func _road_blocked() -> bool:
	var v := _v
	if v.route.size() < 2:
		return false
	# down the road, not out of the windscreen (it may be swinging round to
	# turn back), and not among its own base's buildings at either end
	var nxt := v.route[clampi(v.route_i, 0, v.route.size() - 1)]
	if Defs.flat(v.route[v.route.size() - 1] - v.position).length() < 14.0 or Defs.flat(v.route[0] - v.position).length() < 14.0:
		return false
	var dir := Defs.flat(nxt - v.position)
	var ahead := v.position + (dir.normalized() if dir.length() > 0.5 else Defs.dir_of(v.rotation.y)) * 4.0
	for st: Variant in v.world.structures_near(ahead, 3.0):
		if st.team < 0 or st.gone or st.team == v.team:
			continue  # (its own side's buildings by the road don't stop it: the enemy's roadblocks do)
		if st.skind in [StructureKind.TANK_TRAP, StructureKind.CONCRETE_WALL, StructureKind.HESCO, StructureKind.AMMO_CACHE, StructureKind.BARRACKS, StructureKind.FACTORY, StructureKind.RESEARCH, StructureKind.MEDIC_TENT] and Defs.flat(st.position - ahead).length() < st.radius + 1.5:
			return true
	for o in v.world.vehicles_near(ahead, 3.0):
		if o != v and o.team != v.team:
			return true
	return false
