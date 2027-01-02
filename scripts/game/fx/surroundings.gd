class_name Surroundings
extends Node
## What stands round the player on foot, for what he hears (`FieldMix`): a few
## lines felt out from his head, two a frame, say whether there's a roof over
## him, how closed in he is and how far off the walls are. The same lines tell
## whether a bang has a wall or a hill between it and him.

const LEVEL := 12  # lines out round him, rising a little so a low wall doesn't count
const UP := 6  # lines up: one straight, the rest round it at a slant
const A_FRAME := 2
const FAR := 60.0
const ROOF := 14.0  # a ceiling higher than this is as good as sky (m)
const JUMP := 12.0  # further than he could have walked between two frames: all of it is felt out again at once
## Nearer than this nothing is in the way of a sound worth asking about, and a
## wall this close to the bang is what it burst on.
const AT_HAND := 6.0
const AGAINST := 2.5
## An answer about a place holds this long (ms): a gun's burst asks once.
const HOLDS := 400

var world: World
var _dirs: Array[Vector3] = []
var _far := PackedFloat32Array()  # how far each line went before a building stopped it (INF: none did)
var _i := 0
var _last := Vector3.INF
var _said := 0
## FL_DEBUG_SOUND=1: once a second, what he's standing in.
var _debug := OS.has_environment("FL_DEBUG_SOUND")
var _asked := {}  # 4 m square -> [when it's asked again (ms), is it behind something]


func _ready() -> void:
	for i in LEVEL:
		_dirs.append(Vector3(0.0, 0.1, -1.0).normalized().rotated(Vector3.UP, TAU * i / LEVEL))
	_dirs.append(Vector3.UP)
	for i in UP - 1:
		_dirs.append(Vector3(0.0, 1.4, -1.0).normalized().rotated(Vector3.UP, TAU * i / (UP - 1)))
	_far.resize(_dirs.size())
	_far.fill(INF)


func _exit_tree() -> void:
	_stand_down()


func _stand_down() -> void:
	if _last == Vector3.INF:
		return
	_last = Vector3.INF
	_asked.clear()
	Sfx.behind = Callable()
	Sfx.field.switch(false, false)


func _process(dt: float) -> void:
	if not Sfx.enabled:
		return
	var view: CommanderView = world.pilot.cview if world.pilot != null else null
	var cam := get_viewport().get_camera_3d()
	if view == null or view.s == null or cam == null or world.combat == null:
		_stand_down()
		return
	var t0 := Time.get_ticks_usec()
	var at := cam.global_position
	var fresh := _last == Vector3.INF or _last.distance_to(at) > JUMP
	_last = at
	Sfx.behind = behind
	Sfx.field.switch(true, bool(Settings.get_v("body_cam")))
	for n in (_dirs.size() if fresh else A_FRAME):
		_feel(at, _i)
		_i = (_i + 1) % _dirs.size()
	_tell(cam.global_basis.x, dt, fresh)
	world.vp("surroundings", t0)


func _feel(at: Vector3, i: int) -> void:
	var hit := world.combat.ray(at, at + _dirs[i] * FAR)
	# (a bank of earth or a trench's side soaks a sound up: only what's built answers it)
	_far[i] = at.distance_to(hit.position) if hit.get("collider") is Structure else INF


func _tell(right: Vector3, dt: float, fresh: bool) -> void:
	var closed := 0
	var total := 0.0
	var left_far := INF
	var right_far := INF
	for i in LEVEL:
		var d := _far[i]
		if d == INF:
			continue
		closed += 1
		total += d
		var side := _dirs[i].dot(right)
		if side > 0.4:
			right_far = minf(right_far, d)
		elif side < -0.4:
			left_far = minf(left_far, d)
	var covered := 0
	for i in UP:
		if _far[LEVEL + i] < ROOF:
			covered += 1
	if _debug and Time.get_ticks_msec() - _said > 1000:
		_said = Time.get_ticks_msec()
		print("SOUND place at=%.0v roof=%d/%d walls=%d/%d left=%.0f right=%.0f view=%d us" % [_last, covered, UP, closed, LEVEL, left_far, right_far, int(world.vprof.get("surroundings", 0))])
	Sfx.field.place(float(covered) / UP, float(closed) / LEVEL, total / closed if closed > 0 else FAR, left_far, right_far, dt, fresh)


## Is there something between him and a sound made at `pos`?
func behind(pos: Vector3) -> bool:
	if _last == Vector3.INF or _last.distance_to(pos) < AT_HAND:
		return false
	var key := Vector3i((pos / 4.0).floor())
	var now := Time.get_ticks_msec()
	var known: Array = _asked.get(key, [])
	if not known.is_empty() and now < int(known[0]):
		return known[1]
	if _asked.size() > 200:
		_asked.clear()
	# (from a little over it: a shell bursts on the ground itself)
	var from := pos + Vector3.UP * 0.6
	var stop := world.combat.ray_stop(_last, from)
	var hidden := stop != Vector3.INF and stop.distance_to(from) > AGAINST
	_asked[key] = [now + HOLDS, hidden]
	return hidden
