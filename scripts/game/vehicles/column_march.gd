class_name ColumnMarch
extends RefCounted
## (host) A vehicle driving in column (Vehicle.order_column): it joins the
## head's route ahead of the head, keeps a march interval behind whichever of
## the column is in front of it, and leaves the column for its own spot as it
## nears the end (or when the head is knocked out).

var head: Vehicle = null  # the column's head, whose route it joins (null: not in a column)
var cap := INF  # the speed that keeps its interval behind the one ahead
var _v: Vehicle
var _dest := Vector3.INF  # its own spot at the end of the move
var _end := Vector3.INF  # where the column's route ends (the middle of the spots)
var _face := INF  # the facing its own spot was ordered with (INF: none)
var _route := PackedVector3Array()  # the head's route, once it has one
var _k := -1  # the head's route from here on is to be driven (-1: not joined yet)


func _init(v: Vehicle) -> void:
	_v = v


## Falls in behind `head` (itself, for the head), bound for `dest`.
func join(column_head: Vehicle, dest: Vector3, end: Vector3, face: float) -> void:
	_face = face
	head = column_head
	_dest = dest
	_end = end
	_route = PackedVector3Array()
	_k = -1


## Out of the column (any other order).
func leave() -> void:
	head = null
	cap = INF


## Driving in column (each tick while in one).
func tick() -> void:
	var v := _v
	var h := head
	var near := Defs.flat(_end - v.position).length() < 30.0 or Defs.flat(_dest - v.position).length() < 30.0
	if not is_instance_valid(h) or h.gone or h.hp <= 0.0 or near:
		# the column's broken up (the head's knocked out), or it's near
		# enough: off to its own spot
		var d := _dest
		head = null
		cap = INF
		v.world.stat("convoy_peel")
		v.order_move(d, -1, _face)
		return
	if h == v:
		return
	if _k < 0:
		if h.path_pending or h.path.is_empty():
			return
		# join the head's route at its nearest point ahead of the head's
		# own place on it (or the last point, if it's further on already)
		_route = h.path.duplicate()
		var best := _route.size() - 1
		var bd := INF
		for k in range(mini(h.path_i, _route.size() - 1), _route.size()):
			var dq := Defs.flat(_route[k] - v.position).length_squared()
			if dq < bd:
				bd = dq
				best = k
		_k = best + 1
		v._request_ground_path(_route[best], 0.0)
		return
	if not v.path_pending and _k < _route.size():
		v.path.append_array(_route.slice(_k))
		_k = _route.size()
	# keep a march interval behind whichever of the column is in front of it
	# (not only the one it fell in behind: a quicker one may join the route
	# further on)
	cap = INF
	var fwd := Defs.dir_of(v.rotation.y)
	for a: Vehicle in v.world.vehicles_near(v.position + fwd * 10.0, 14.0):
		if a == v or a.gone or a.hp <= 0.0 or a.column.head != h:
			continue
		var rel := Defs.flat(a.position - v.position)
		var dist := rel.length()
		if dist < 0.1 or rel.dot(fwd) < dist * 0.7:
			continue  # (not in front of it)
		var gap := (v._hull_size().z + a._hull_size().z) * 0.5 + 6.0
		cap = minf(cap, maxf(0.0, dist - gap + maxf(0.0, a.speed)))
