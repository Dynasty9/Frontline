class_name SlicedBuild
extends RefCounted
## A model's building spread over frames, a slice of time a frame, without
## rewriting its builders as coroutines (VehicleModels.Sliced does the same
## for a vehicle's parts). The work runs on a thread of its own, but only ever
## while the main thread waits for it: the two hand over with semaphores and
## never run at once, so the builders use the shared caches (Res, Mats) and
## the scene as they always did, one thread at a time. The work hands back at
## the end of its slice wherever it calls Mats.breathe() (merging, and each
## part a piece is made of).
##
## The engine's thread checks are off on the work's thread: it adds nodes to
## the scene while the main thread waits, which the checks can't know is safe.
## `pause` runs on the work's thread as it hands back, `resume` as it takes
## over again, `end` once it's done: the owner hides its half-made model from the main thread with
## them (see Structure.build_model_step).
##
## FL_SLICED_BUILD=0 builds everything at once, as before.

static var enabled := OS.get_environment("FL_SLICED_BUILD") != "0" and not OS.has_feature("nothreads")


## Whether a build may go in slices now (asked on the main thread). Not where
## the renderer shares the main thread (--render-thread safe): a slice that
## asks the renderer for anything waits for the main thread to pass it on,
## and the main thread is waiting for the slice. That hung a battle's
## loading for good.
static func allowed() -> bool:
	return enabled and not RenderingServer.is_on_render_thread()

## Finished builds' threads, joined a while later (reap): a thread's own
## ending, after its work has handed back for the last time, can wait on the
## render thread, and joining it at once held the main thread for it (22 ms
## of a street-furniture frame on an RTX 3090 at Cinematic, the render thread
## waiting on the card meanwhile). [Thread, when it finished (ms)]
static var _ended: Array = []
const REAP_AFTER_MS := 1000

var thread := Thread.new()
var go := Semaphore.new()
var back := Semaphore.new()
var ends_at := 0
var finished := false
var pause := Callable()
var resume := Callable()
var end := Callable()
var _tid := 0
var _posted := 0
var _sched0 := [0, 0, 0]


## [CPU ns, ns runnable but waiting for a core, page faults] of the calling thread.
static func sched() -> Array:
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	if f == null:
		return [0, 0, 0]
	var p := f.get_line().split(" ")
	var g := FileAccess.open("/proc/thread-self/stat", FileAccess.READ)
	var q := g.get_line().get_slice(") ", 1).split(" ")
	return [int(p[0]), int(p[1]), int(q[7]) + int(q[9])]


static func since(a: Array) -> String:
	var b := sched()
	return "cpu %.1f wait %.1f faults %d" % [(b[0] - a[0]) / 1e6, (b[1] - a[1]) / 1e6, b[2] - a[2]]


var _woke := 0
var _gave := 0
var _said := ""
var _last := 0
var _long: Array[String] = []


func _init(work: Callable, on_pause := Callable(), on_resume := Callable(), on_end := Callable()) -> void:
	pause = on_pause
	resume = on_resume
	end = on_end
	thread.start(_run.bind(work))


func _run(work: Callable) -> void:
	_tid = OS.get_thread_caller_id()
	Thread.set_thread_safety_checks_enabled(false)
	go.wait()
	_woke = Time.get_ticks_usec()
	_last = _woke
	_gap_at = 0
	Mats.slicer_tid = _tid
	if resume.is_valid():
		resume.call()
	_sched0 = sched()
	work.call()
	if end.is_valid():
		end.call()
	_said = since(_sched0)
	finished = true
	_gave = Time.get_ticks_usec()
	if _gave - _last > 8000:
		_long.append("to the end %.1f" % ((_gave - _last) / 1000.0))
	Mats.slicer_tid = 0
	back.post()


## (main thread) The work carried on for about `budget_us` (-1: to the end):
## true once it's done.
func slice(budget_us: int) -> bool:
	if finished:
		return true
	reap()
	ends_at = Time.get_ticks_usec() + budget_us if budget_us >= 0 else 0x7fffffffffffffff
	var outer: Object = Mats.slicer
	Mats.slicer = self
	var t0 := Time.get_ticks_usec()
	_posted = t0
	go.post()
	back.wait()
	var t1 := Time.get_ticks_usec()
	Mats.slicer = outer
	if t1 - t0 > 10000:
		print("HAND %.1f ms budget %.1f: asleep %.1f, run %.1f, waking me %.1f%s | %s [%s]" % [(t1 - t0) / 1000.0, budget_us / 1000.0, (_woke - t0) / 1000.0, (_gave - _woke) / 1000.0, (t1 - _gave) / 1000.0, " done" if finished else "", _said, ", ".join(_long)])
	_long.clear()
	if finished:
		let_end(thread)
	return finished


## (main thread) A build's thread whose work is done, joined later (reap).
static func let_end(t: Thread) -> void:
	_ended.append([t, Time.get_ticks_msec()])


## (main thread) The threads of builds finished a while ago joined (their
## endings long over, so it's at once); with `all`, every one, now (leaving).
static func reap(all := false) -> void:
	var now := Time.get_ticks_msec()
	while not _ended.is_empty() and (all or now - int(_ended[0][1]) >= REAP_AFTER_MS):
		var t: Thread = _ended.pop_front()[0]
		t.wait_to_finish()


## (main thread) Done here and now.
func finish() -> void:
	slice(-1)


## (the work's thread) Handed back to the main thread once the slice's time is
## up. Anyone else (a worker merging something of its own) goes on.
func check() -> void:
	if OS.get_thread_caller_id() == _tid:
		var nw := Time.get_ticks_usec()
		if nw - _last > 8000:
			_long.append("gap %.1f before %s marks %s" % [(nw - _last) / 1000.0, _where(), " ".join(_marks)])
		_last = nw
		_gap_at = nw
		_marks.clear()
	if Time.get_ticks_usec() >= ends_at and OS.get_thread_caller_id() == _tid:
		if pause.is_valid():
			pause.call()
		Mats.slicer_tid = 0
		_said = since(_sched0)
		_gave = Time.get_ticks_usec()
		back.post()
		go.wait()
		_woke = Time.get_ticks_usec()
		_sched0 = sched()
		_last = _woke
		_gap_at = _woke
		Mats.slicer_tid = _tid
		if resume.is_valid():
			resume.call()


## (the work's thread) Lets the main thread go on, the slice over, while the
## work does something that touches nothing shared: Mats.pack, packing a big
## merged mesh for the renderer (30-45 ms on the main thread on the PC, all of
## a barricade's slow frame on the MacBook). take_back() waits for the next
## slice. Only between pause and resume does the main thread see the shared
## settings as its own, so nothing here may touch them.
func let_go() -> void:
	if not on_thread():
		return
	if pause.is_valid():
		pause.call()
	Mats.slicer_tid = 0
	back.post()


func take_back() -> void:
	go.wait()
	_gap_at = 0
	Mats.slicer_tid = _tid
	if resume.is_valid():
		resume.call()


## FL_DEBUG_SLOW_BUILD: a stretch of over 10 ms between two hand-back points
## (a slice that couldn't end in time) is printed with where it began and
## ended.
static var _debug_gaps := OS.has_environment("FL_DEBUG_SLOW_BUILD")
var _gap_at := 0
var _gap_from := ""
var _marks: Array[String] = []


func _note_gap() -> void:
	var now := Time.get_ticks_usec()
	var here := _where()
	if _gap_at > 0 and now - _gap_at > 10000:
		print("SLICE GAP %.1f ms from %s to %s [%s]" % [(now - _gap_at) / 1000.0, _gap_from, here, ", ".join(_marks)])
	_gap_at = now
	_gap_from = here
	_marks.clear()


## (the work's thread, FL_DEBUG_SLOW_BUILD) A waypoint (Mats.mark), printed
## with how far into the stretch it came if the stretch overruns.
func mark(tag: String) -> void:
	if _gap_at > 0 and _marks.size() < 64:
		_marks.append("%s +%.1f" % [tag, (Time.get_ticks_usec() - _gap_at) / 1000.0])


static func _where() -> String:
	var out: Array[String] = []
	for f: Dictionary in get_stack().slice(3, 7):
		out.append("%s:%d %s" % [String(f.source).get_file(), f.line, f.function])
	return " < ".join(out)


## Whether this is the work's own thread.
func on_thread() -> bool:
	return OS.get_thread_caller_id() == _tid
