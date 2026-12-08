extends Node
## Where a frame's time goes between the game's own timers, for the benchmark
## report (--perf-at). The views' timers (World.vp) cover the game's scripts,
## and the renderer times its own drawing, but a frame on a busy battlefield
## takes far longer than those add up to. This splits the frame by the engine's
## own phases, each bracketed by a node that runs first and one that runs last:
##
##   physics  the physics steps, their callbacks and the physics server's step
##   process  every node's _process, the game's scripts and the engine's own
##   flush    after the last _process and before drawing: deferred calls, the
##            skeletons' poses, transforms reaching the renderer, waiting for
##            the previous frame's drawing to finish (RenderingServer.sync)
##   draw     RenderingServer.draw: culling, building and submitting the frame
##   between  the rest of the frame: input, the OS, waiting for the screen
##
## All on the main thread, by the wall clock, in microseconds.

var physics_us: Array[float] = []
var process_us: Array[float] = []
var flush_us: Array[float] = []
var draw_us: Array[float] = []
var between_us: Array[float] = []
var physics_steps: Array[float] = []

var _last: Node
var _phys_first: Node
var _phys_last: Node
var _t_frame := 0  # when the frame's first phase began
var _t_process := 0
var _t_process_end := 0
var _t_pre := 0
var _t_post := 0
var _phys_acc := 0
var _phys_t := 0
var _steps := 0
var recording := false


class Edge extends Node:
	var on_process: Callable
	var on_physics: Callable

	func _process(_dt: float) -> void:
		on_process.call()

	func _physics_process(_dt: float) -> void:
		on_physics.call()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000000
	process_physics_priority = -1000000
	set_physics_process(true)
	_last = Edge.new()
	_last.process_priority = 1000000
	_last.process_physics_priority = 1000000
	_last.process_mode = Node.PROCESS_MODE_ALWAYS
	_last.on_process = _process_end
	_last.on_physics = _physics_end
	add_child(_last)
	RenderingServer.frame_pre_draw.connect(_pre_draw)
	RenderingServer.frame_post_draw.connect(_post_draw)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_pre_draw)
		RenderingServer.frame_post_draw.disconnect(_post_draw)


func clear() -> void:
	for a in [physics_us, process_us, flush_us, draw_us, between_us, physics_steps]:
		a.clear()


func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _phys_t == 0 and _steps == 0:
		_frame_begins(now)
	_phys_t = now


func _physics_end() -> void:
	_phys_acc += Time.get_ticks_usec() - _phys_t
	_steps += 1


func _frame_begins(now: int) -> void:
	# the previous frame's tail: from the end of its drawing to now
	if recording and _t_post > 0 and _t_frame > 0:
		between_us.append(float(now - _t_post))
	_t_frame = now


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _steps == 0:
		_frame_begins(now)
	_t_process = now


func _process_end() -> void:
	_t_process_end = Time.get_ticks_usec()


func _pre_draw() -> void:
	_t_pre = Time.get_ticks_usec()


func _post_draw() -> void:
	_t_post = Time.get_ticks_usec()
	if recording and _t_process > 0 and _t_process_end >= _t_process and _t_pre >= _t_process_end:
		physics_us.append(float(_phys_acc))
		physics_steps.append(float(_steps))
		process_us.append(float(_t_process_end - _t_process))
		flush_us.append(float(_t_pre - _t_process_end))
		draw_us.append(float(_t_post - _t_pre))
	_phys_acc = 0
	_steps = 0
	_phys_t = 0


## {phase: {mean_ms, p50_ms, p95_ms}}, and the physics steps a frame.
func report() -> Dictionary:
	var out := {}
	for pair in [["physics", physics_us], ["process", process_us], ["flush", flush_us], ["draw", draw_us], ["between", between_us]]:
		out[pair[0]] = _stats(pair[1], 0.001)
	out["physics_steps"] = _stats(physics_steps, 1.0)
	return out


static func _stats(a: Array[float], scale: float) -> Dictionary:
	if a.is_empty():
		return {"count": 0}
	var s := a.duplicate()
	s.sort()
	var total := 0.0
	for v in s:
		total += v
	return {"count": s.size(), "mean": total / s.size() * scale, "p50": s[s.size() / 2] * scale, "p95": s[mini(s.size() - 1, int(s.size() * 0.95))] * scale}
