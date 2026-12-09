class_name PerfTrace
extends RefCounted
## A flight recorder for stutters: what the last few seconds' frames spent
## their time on, kept span by span, and written out as a trace (Chrome's trace
## format) whenever a frame or a battle tick runs over a limit. Open the file
## in ui.perfetto.dev (or chrome://tracing, or speedscope.app) for a timeline
## of every frame with what ran inside it nested under it, a flame chart.
##
## The spans are the timers the game already has: each view script (World.vp),
## each part of a battle tick (World._p, World.detail), the tick itself, and
## the engine's own phases of the frame (FrameAnatomy: physics steps, process,
## flush, draw). Anything else can be timed with span(): note the time it
## began, and call span(name, began) at its end.
##
## A battle whose simulation runs in a process of its own (LocalServer) keeps
## its own recorder there; when the game writes a trace it asks that one for
## the same seconds, and the two go in one file, one above the other, on the
## same clock. So a stutter in the game lines up with what the simulation was
## doing just before it.
##
## Off unless asked for: --trace-spikes=MS (or FL_TRACE_SPIKES=MS, which a
## local server inherits) from the launch, or the console's trace command.
## Each trace written is noted in the log, with the frame's biggest spans.
## Only the main thread's spans are kept.

## Recording at all (every timer checks this first).
static var on := false
## A frame or a tick over this many ms is written out (0: none, only on asking).
static var spike_ms := 0.0
## Where traces go.
static var dir := "user://traces"
## Seconds kept before a stutter and after it.
const BEFORE_S := 2.0
const AFTER_S := 0.5
## No more than this many written in a run (a battle that stutters all the time
## is the same story again and again), nor two within this many seconds.
const MAX_FILES := 30
const GAP_S := 5.0
## The ring: about half a minute of a busy battle's frames.
const CAP := 1 << 17

static var _name_of: PackedStringArray = PackedStringArray()
static var _ids: Dictionary = {}
static var _nm := PackedInt32Array()
static var _t0 := PackedInt64Array()
static var _dur := PackedInt32Array()
static var _kind := PackedByteArray()  # 0 a span, 1 a counter (dur holds its value x1000)
static var _at := 0
static var _count := 0
static var _epoch := 0  # added to Time.get_ticks_usec: microseconds since 1970, the same in every process
static var _main := 0
static var _files := 0
static var _last_spike := -1000000000
static var _pending: Dictionary = {}  # a stutter caught, written once AFTER_S has passed
static var _merging: Dictionary = {}  # a trace waiting for the simulation's half
static var label := "game"  # this process's row in the trace
static var _pid := 1


## Starts recording (spikes over `ms` written out; 0: only when asked).
static func start(ms: float, where := "") -> void:
	if _nm.is_empty():
		_nm.resize(CAP)
		_t0.resize(CAP)
		_dur.resize(CAP)
		_kind.resize(CAP)
	_epoch = int(Time.get_unix_time_from_system() * 1000000.0) - Time.get_ticks_usec()
	_main = OS.get_main_thread_id()
	spike_ms = ms
	if where != "":
		dir = where
	on = true


static func stop() -> void:
	on = false


## The launch's wishes: --trace-spikes=MS [--trace-dir=PATH], or FL_TRACE_SPIKES
## (passed on to a local server: it inherits this process's environment).
static func from_launch(args: Dictionary) -> void:
	var ms := -1.0
	if args.has("trace-spikes"):
		ms = float(args["trace-spikes"]) if String(args["trace-spikes"]).is_valid_float() else 33.0
		OS.set_environment("FL_TRACE_SPIKES", str(ms))
		if args.has("trace-dir"):
			OS.set_environment("FL_TRACE_DIR", String(args["trace-dir"]))
	elif OS.has_environment("FL_TRACE_SPIKES"):
		ms = float(OS.get_environment("FL_TRACE_SPIKES"))
	if ms >= 0.0:
		start(ms, OS.get_environment("FL_TRACE_DIR") if OS.has_environment("FL_TRACE_DIR") else String(args.get("trace-dir", "")))


## A span that began at `since` (Time.get_ticks_usec) and ends now; returns now,
## for the next one to begin from.
static func span(name: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	if on:
		_put(name, since, now - since, 0)
	return now


## A span from `since` to `until`, both Time.get_ticks_usec.
static func span_between(name: String, since: int, until: int) -> void:
	if on:
		_put(name, since, until - since, 0)


## A value worth seeing beside the spans (a counter: drawn as a graph).
static func count(name: String, value: float) -> void:
	if on:
		_put(name, Time.get_ticks_usec(), int(value * 1000.0), 1)


static func _put(name: String, since: int, dur: int, kind: int) -> void:
	if OS.get_thread_caller_id() != _main:
		return
	var id: int = _ids.get(name, -1)
	if id < 0:
		id = _name_of.size()
		_name_of.append(name)
		_ids[name] = id
	_nm[_at] = id
	_t0[_at] = since
	_dur[_at] = dur
	_kind[_at] = kind
	_at = (_at + 1) & (CAP - 1)
	_count = mini(_count + 1, CAP)


## (the end of a frame, or of a battle tick) The span that just ended, `what`,
## was `ms` long: over the limit, the seconds around it are written out (once
## the seconds after it have passed). Also finishes what's waiting.
static func ended(what: String, ms: float) -> void:
	if not on:
		return
	var now := Time.get_ticks_usec()
	if spike_ms > 0.0 and ms >= spike_ms and _pending.is_empty() and _files < MAX_FILES and now - _last_spike > int(GAP_S * 1000000.0):
		_last_spike = now
		_pending = {"what": what, "ms": ms, "at": now, "write_at": now + int(AFTER_S * 1000000.0)}
	if not _pending.is_empty() and now >= int(_pending.write_at):
		var p := _pending
		_pending = {}
		write(int(p.at) - int(BEFORE_S * 1000000.0), now, "%s %.0f ms" % [p.what, p.ms], int(p.at))
	if not _merging.is_empty():
		_merge_tick()


## Writes the spans from `since` to `until` (Time.get_ticks_usec) to a trace
## file now; returns its path. `why` names it, and `at` (the stutter) gets its
## summary in the log.
static func write(since: int, until: int, why: String, at := -1) -> String:
	if not on:
		return ""
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "")
	var path := "%s/%s-%s-%d.json" % [dir, label, stamp, _files]
	_files += 1
	var events := events_between(since + _epoch, until + _epoch)
	if at >= 0:
		print("TRACE %s at %.1f s: %s -> %s" % [why, (at) / 1000000.0, _top_of(at), ProjectSettings.globalize_path(path)])
	# the simulation's half, when it's elsewhere (it writes it to a file of its
	# own, and it's put in this one when it's there, or without it after a while)
	var sim_path := path.get_basename() + ".simulation.json"
	if Engine.get_main_loop() and LocalServer.ask_trace(since + _epoch, until + _epoch, ProjectSettings.globalize_path(sim_path)):
		_merging = {"path": path, "events": events, "sim": sim_path, "give_up": Time.get_ticks_usec() + 4000000}
		_save(path, events)  # (this much now, in case the game goes first)
		return path
	_save(path, events)
	return path


## The recorded events from `since` to `until` (microseconds since 1970) as
## the trace format has them, this process's row named.
static func events_between(since: int, until: int) -> Array:
	var out: Array = [{"name": "process_name", "ph": "M", "pid": _pid, "tid": 1, "args": {"name": label}},
		{"name": "thread_name", "ph": "M", "pid": _pid, "tid": 1, "args": {"name": "main thread"}}]
	var first := (_at - _count + CAP) & (CAP - 1)
	for k in _count:
		var i := (first + k) & (CAP - 1)
		var t := _t0[i] + _epoch
		if t < since or t > until:
			continue
		if _kind[i] == 0:
			out.append({"name": _name_of[_nm[i]], "ph": "X", "ts": t, "dur": _dur[i], "pid": _pid, "tid": 1})
		else:
			out.append({"name": _name_of[_nm[i]], "ph": "C", "ts": t, "pid": _pid, "args": {"value": _dur[i] / 1000.0}})
	return out


static func _save(path: String, events: Array) -> void:
	_save_text(path, JSON.stringify(events))


## A trace file of `events`, a JSON array as text (the trace format takes a
## bare array of events).
static func _save_text(path: String, events: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Couldn't write the trace %s" % path)
		return
	f.store_string(events)


## (the game) The simulation's half, once it's written, goes into the trace.
static func _merge_tick() -> void:
	var m := _merging
	var sim := String(m.sim)
	if FileAccess.file_exists(sim):
		# (spliced in as written: read back, its times would come back as
		# floats and lose their last digits)
		var theirs := FileAccess.get_file_as_string(sim).strip_edges()
		DirAccess.remove_absolute(sim)
		var ours := JSON.stringify(m.events)
		if theirs.begins_with("[") and theirs.length() > 2 and ours.ends_with("]"):
			ours = ours.left(-1) + "," + theirs.substr(1)
		_save_text(String(m.path), ours)
		_merging = {}
	elif Time.get_ticks_usec() > int(m.give_up):
		_merging = {}


## (a local server, asked by its game) Its spans for those seconds (since 1970),
## to `path`.
static func write_for_game(since: int, until: int, path: String) -> void:
	if not on:
		return
	var events := events_between(since, until)
	_save_text(path + ".part", JSON.stringify(events))
	DirAccess.rename_absolute(path + ".part", path)


## This process's row: the simulation's own when it runs apart.
static func as_simulation() -> void:
	label = "simulation"
	_pid = 2


## The biggest spans that ended in the frame or tick ending at `at`: "name ms, ...".
static func _top_of(at: int) -> String:
	var spans: Array = []
	var first := (_at - _count + CAP) & (CAP - 1)
	var frame_start := at
	for k in _count:
		var i := (first + k) & (CAP - 1)
		if _kind[i] == 0 and _t0[i] + _dur[i] <= at and _t0[i] + _dur[i] >= at - 1000 and _name_of[_nm[i]] in ["frame", "battle tick"]:
			frame_start = mini(frame_start, _t0[i])
	for k in _count:
		var i := (first + k) & (CAP - 1)
		if _kind[i] == 0 and _t0[i] >= frame_start and _t0[i] + _dur[i] <= at + 1000 and not (_name_of[_nm[i]] in ["frame", "battle tick"]):
			spans.append([_name_of[_nm[i]], _dur[i] / 1000.0])
	spans.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	var summed := {}
	var bits: PackedStringArray = []
	for s: Array in spans:
		if String(s[0]) in PHASES:
			summed[s[0]] = float(summed.get(s[0], 0.0)) + float(s[1])
		elif bits.size() < 5:
			bits.append("%s %.1f" % [s[0], s[1]])
	var phases: PackedStringArray = []
	for k: String in PHASES:
		if float(summed.get(k, 0.0)) >= 0.5:
			phases.append("%s %.1f" % [k, summed[k]])
	var parts: PackedStringArray = []
	if not phases.is_empty():
		parts.append(", ".join(phases))
	if not bits.is_empty():
		parts.append("biggest: " + ", ".join(bits))
	return "; ".join(parts)


## The engine's phases of a frame (FrameAnatomy), summed apart from the spans
## inside them.
const PHASES := ["physics step", "process", "flush", "draw"]
