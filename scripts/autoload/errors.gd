extends Node
## Error reports from players' copies of the game. When something goes wrong
## in a release build, the engine's account of it (what failed, in which of
## our functions, and the GDScript calls that led there) goes to the
## matchmaker, which keeps a tally for the developers (matchmaker/src/errors.js).
## A crash can't report itself, so the next launch finds it in the log the
## engine left behind and sends that.
##
## What a release build can tell us: engine errors (a method called with bad
## arguments, a node that isn't there, a mesh or shader the driver rejected)
## and push_error(). GDScript's own runtime errors (a null used, an index out
## of range) are silent in release builds - the call just returns null and play
## carries on - so those only ever show in development runs and CI. The call
## stacks need the project setting debug/settings/gdscript/always_track_call_stacks,
## which costs a few nanoseconds a call.
##
## A report says what went wrong, where in our code, and on what: the game's
## version, the operating system, the graphics card and its driver, and
## whether it was in the menus or a battle. Paths on the player's machine,
## addresses and emails are taken out before it goes, and it carries no
## account or callsign. Players can switch it off (Settings > Interface > Send
## error reports).
##
## A crash also comes with what the game was doing before it: the frame times,
## game logic and GPU of its last minutes (RunRecord, scripts/ui/debug/run_record.gd,
## keeps them on disk as it goes) and the last lines it logged. That works even
## when the engine's own log of the crash is gone (another copy of the game
## started since, say). After each battle the game sends its performance
## summary too, unless the player has switched that off (Settings > Interface
## > Send performance reports).
##
## Every report goes into an outbox on disk first (user://outbox), and leaves
## it only once the matchmaker has it: one the game couldn't send (offline,
## the matchmaker restarting, the game closed straight after a battle) goes the
## next time it can, this launch or a later one. Each carries an id of its own,
## so one sent twice (its answer lost on the way back) is kept once.
##
## Only exported release builds report. Command line: --report-errors makes
## any build report (test it against a local matchmaker with --matchmaker=URL);
## --test-error=SECONDS causes an engine error and a push_error that long
## after start, and --test-crash=SECONDS crashes the game.

## A newly caught error waits up to this long for any that follow it.
const POLL_S := 5.0
const SEND_EVERY_S := 30.0
const RETRY_S := 120.0
const MAX_SENDS := 20  # requests in one launch
const MARK_PATH := "user://error_reports.cfg"
## How much of the end of a crashed run's log is read.
const CRASH_TAIL := 256 * 1024
## RunRecord's files (one per running copy of the game).
const RUNS_DIR := "user://reports"
const LOG_TAIL := 40
## The outbox: reports waiting to go, a file each, oldest first. Kept to so
## many and so much (the oldest go), and none older than a fortnight.
const OUTBOX_DIR := "user://outbox"
const OUTBOX_FILES := 40
const OUTBOX_BYTES := 6 * 1024 * 1024
const OUTBOX_DAYS := 14
## Waits between tries while the matchmaker can't be reached: doubling, to this.
const RETRY_MIN_S := 30.0
const RETRY_MAX_S := 900.0

var active := false
var _catcher: Catcher
var _session := ""
var _next_send := 0.0  # uptime (s) before which nothing is sent
var _sending := false
var _sends := 0
var _out_sending := false
var _out_next := 0.0  # uptime (s) before which the outbox waits
var _out_wait := RETRY_MIN_S
var _crash_checked := false
var _crash := {}  # the last run's crash, waiting to go: {report, version}
var _ctx_t := 0.0
var _test_error_at := -1.0
var _test_crash_at := -1.0
# what's taken out of a report: this machine's own paths, then patterns
var _plain: Array = []  # [text, replacement]
var _patterns: Array = []  # [RegEx, replacement]


## Catches every error the engine reports, from any thread. It only notes them
## down (each distinct error once, with a count); Errors sends them.
class Catcher extends Logger:
	const MAX_KINDS := 32
	const MAX_FRAMES := 24
	const KINDS := {ERROR_TYPE_ERROR: "error", ERROR_TYPE_SCRIPT: "script", ERROR_TYPE_SHADER: "shader"}

	var mutex := Mutex.new()
	## {kind, message, condition, where, context, backtrace, count, sent}
	var entries: Array = []
	var _by_sig := {}
	var _context := "menu"
	## the latest lines logged, oldest first (a crash's own log may not survive)
	var tail := PackedStringArray()

	func _log_message(message: String, error: bool) -> void:
		var line := message.strip_edges(false, true)
		if line == "":
			return
		mutex.lock()
		tail.append(("! " if error else "") + line.left(300))
		if tail.size() > LOG_TAIL:
			tail.remove_at(0)
		mutex.unlock()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		# (nothing in here may print or push an error: it would come straight back)
		if not KINDS.has(error_type):
			return  # warnings
		var frames := PackedStringArray()
		for bt in script_backtraces:
			for f in bt.get_frame_count():
				if frames.size() < MAX_FRAMES:
					frames.append("%s (%s:%d)" % [bt.get_frame_function(f), bt.get_frame_file(f), bt.get_frame_line(f)])
		var where := "%s (%s:%d)" % [function, file, line]
		var sig := "%d %s %s" % [error_type, where, frames[0] if not frames.is_empty() else ""]
		mutex.lock()
		tail.append(("ERROR: %s at %s" % [rationale if rationale != "" else code, where]).left(300))
		if tail.size() > LOG_TAIL:
			tail.remove_at(0)
		var i: int = _by_sig.get(sig, -1)
		if i >= 0:
			entries[i].count += 1
		elif entries.size() < MAX_KINDS:
			_by_sig[sig] = entries.size()
			entries.append({
				"kind": KINDS[error_type],
				"message": rationale if rationale != "" else code,
				"condition": code if rationale != "" else "",
				"where": where,
				"context": _context,
				"backtrace": frames,
				"count": 1,
				"sent": 0,
			})
		mutex.unlock()

	## Where the game is ("menu", "battle"), for the errors from now on.
	func set_context(c: String) -> void:
		mutex.lock()
		_context = c
		mutex.unlock()

	## What hasn't been sent yet: [index, how many, a copy to send] each,
	## counted as sent (give_back() if it doesn't get there).
	func take() -> Array:
		var out := []
		mutex.lock()
		for i in entries.size():
			var e: Dictionary = entries[i]
			var n: int = e.count - e.sent
			if n > 0:
				e.sent = e.count
				var r := e.duplicate()
				r.erase("sent")
				r.count = n
				out.append([i, n, r])
		mutex.unlock()
		return out

	func give_back(items: Array) -> void:
		mutex.lock()
		for it: Variant in items:
			entries[it[0]].sent -= it[1]
		mutex.unlock()


func _init() -> void:
	# as early as can be (Errors is the first autoload), so that errors while
	# the rest of the game starts are caught too
	var flags := OS.get_cmdline_user_args()
	var release := OS.has_feature("template") and not String(ProjectSettings.get_setting("application/config/version", "")).ends_with("-dev")
	active = release or "--report-errors" in flags
	for a in flags:
		var s := String(a)
		if s.begins_with("--test-error="):
			_test_error_at = s.substr(13).to_float()
		elif s.begins_with("--test-crash="):
			_test_crash_at = s.substr(13).to_float()
	if active:
		_catcher = Catcher.new()
		OS.add_logger(_catcher)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(active or _test_error_at >= 0.0 or _test_crash_at >= 0.0)
	if not active:
		return
	_session = Crypto.new().generate_random_bytes(6).hex_encode()  # one launch, nobody in particular
	_next_send = POLL_S
	var home := OS.get_environment("USERPROFILE") if OS.get_name() == "Windows" else OS.get_environment("HOME")
	for p: Variant in [[OS.get_user_data_dir(), "<user data>"], [OS.get_executable_path().get_base_dir(), "<game>"], [home, "<home>"]]:
		var path := String(p[0])
		if path.length() > 3:
			_plain.append([path, p[1]])
			_plain.append([path.replace("\\", "/"), p[1]])
			_plain.append([path.replace("/", "\\"), p[1]])
	for p: Variant in [
		["(?i)([a-z]:[\\\\/]users[\\\\/])[^\\\\/\\s\"']+", "$1<name>"],
		["/home/[^/\\s\"']+", "/home/<name>"],
		["/Users/[^/\\s\"']+", "/Users/<name>"],  # a Mac's home folders
		["[\\w.+-]+@[\\w-]+\\.[\\w.-]+", "<email>"],
		["\\b\\d{1,3}(\\.\\d{1,3}){3}\\b", "<address>"],
		["(?i)\\b([0-9a-f]{1,4}:){3,7}[0-9a-f]{1,4}\\b", "<address>"],
	]:
		var re := RegEx.new()
		re.compile(p[0])
		_patterns.append([re, p[1]])


func _exit_tree() -> void:
	if _catcher:
		OS.remove_logger(_catcher)


func _process(dt: float) -> void:
	var up := Time.get_ticks_msec() / 1000.0
	if active:
		_ctx_t -= dt
		if _ctx_t <= 0.0:
			_ctx_t = 1.0
			var scene := get_tree().current_scene
			_catcher.set_context("battle" if scene and scene.has_node("World") else "menu")
	if _test_error_at >= 0.0 and up >= _test_error_at:
		_test_error_at = -1.0
		# (carrying what a report must never: a path on this machine, an email, an address)
		push_error("Deliberate test error (--test-error) in %s/logs, from player@example.com at 203.0.113.7" % OS.get_user_data_dir())
		get_node("Deliberate test error (--test-error)")  # an engine error: no such node
	if _test_crash_at >= 0.0 and up >= _test_crash_at:
		OS.crash("Deliberate test crash (--test-crash)")
	if not active:
		return
	if not _out_sending and up >= _out_next and up >= POLL_S:
		_pump_outbox()
	if _sending or up < _next_send or _sends >= MAX_SENDS:
		return
	_next_send = up + POLL_S
	var on: bool = Settings.get_v("error_reports")
	if not _crash_checked:
		_crash_checked = true
		_crash = _check_last_run()
		if not _crash.is_empty() and not on:
			_mark_crash(_crash.report)  # (switched off: never sent, then or later)
			_crash = {}
	if not _crash.is_empty():
		_send([[-1, 1, _crash.report]], String(_crash.version))
		return
	var items := _catcher.take()
	if items.is_empty() or not on:
		return  # (switched off: what was caught is forgotten)
	_send(items)


## What every report says about the machine and this launch.
func _meta(version := "") -> Dictionary:
	return {
		"game_version": version if version != "" else Updater.version,
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"gpu": RenderingServer.get_video_adapter_name(),
		"driver": " ".join(PackedStringArray([RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version(), RenderingServer.get_current_rendering_method()])).strip_edges().replace("  ", " "),
		"session": _session,
	}


func _send(items: Array, version := "") -> void:
	_sending = true
	_sends += 1
	var reports := []
	for it: Variant in items:
		var rep := _clean(it[2])
		rep.erase("log_file")
		rep.erase("run_file")
		if rep.has("perf"):
			rep.perf = _clean_perf(rep.perf)
		reports.append(rep)
	var body := _meta(version)
	body.reports = reports
	_sending = false
	var up := Time.get_ticks_msec() / 1000.0
	if _post("/errors", body):
		# (on disk: it goes from there, however long that takes)
		_next_send = up + SEND_EVERY_S
		for it: Variant in items:
			if int(it[0]) < 0:
				_mark_crash(it[2])
				_crash = {}
	else:
		# couldn't even write it down: try again later
		var live: Array = items.filter(func(it: Variant) -> bool: return int(it[0]) >= 0)
		_catcher.give_back(live)  # (and the crash, if it was one, stays in _crash)
		_next_send = up + RETRY_S


## A report with this machine's particulars taken out.
func _clean(r: Dictionary) -> Dictionary:
	var out := r.duplicate()
	for k: Variant in out:
		if out[k] is String:
			out[k] = _scrub(out[k])
		elif out[k] is PackedStringArray or out[k] is Array:
			var a := PackedStringArray()
			for s: Variant in out[k]:
				a.append(_scrub(String(s)))
			out[k] = a
	return out


func _scrub(s: String) -> String:
	for p: Variant in _plain:
		s = s.replace(p[0], p[1])
	for p: Variant in _patterns:
		s = (p[0] as RegEx).sub(s, p[1], true)
	return s


## The last run's crash, from the log the engine wrote ({} if it didn't
## crash, or that log has been looked at already).
##
## A crash in the log: the errors just before it, then a banner, "...: Program
## crashed with signal 11", the engine's own (unnamed) frames, and the
## GDScript calls it was in the middle of, each block ending in a line
## "-- END OF ... BACKTRACE --".
func _last_crash() -> Dictionary:
	if not ProjectSettings.get_setting_with_override("debug/file_logging/enable_file_logging"):
		return {}
	var log_path := String(ProjectSettings.get_setting_with_override("debug/file_logging/log_path"))
	var dir := log_path.get_base_dir()
	var last := _last_run_log(dir, log_path.get_file())
	if last == "":
		return {}
	var mark := ConfigFile.new()
	mark.load(MARK_PATH)
	if String(mark.get_value("crash", "reported", "")) == last:
		return {}
	var fa := FileAccess.open(dir.path_join(last), FileAccess.READ)
	if fa == null:
		return {}
	fa.seek(maxi(0, fa.get_length() - CRASH_TAIL))
	var lines := fa.get_buffer(CRASH_TAIL).get_string_from_utf8().split("\n")
	var crash := _crash_in(lines)
	if not crash.is_empty():
		crash["log_file"] = last
	return crash


## Each launch renames the one before's log to its name plus a date, so the
## latest of those is the last run's ("" if there is none).
func _last_run_log(dir: String, current: String) -> String:
	var base := current.get_basename()
	var ext := "." + current.get_extension()
	var last := ""
	for f in DirAccess.get_files_at(dir):
		if f.begins_with(base) and f.ends_with(ext) and f != current and f > last:
			last = f
	return last


## The crash report in a log's tail ({} if the run didn't crash).
func _crash_in(lines: PackedStringArray) -> Dictionary:
	var at := -1
	for i in range(lines.size() - 1, -1, -1):
		if lines[i].contains("Program crashed"):
			at = i
			break
	if at < 0:
		return {}
	var frames := PackedStringArray()
	var native := PackedStringArray()
	var block := ""
	for i in range(at + 1, lines.size()):
		var l := lines[i].strip_edges()
		if l.begins_with("-- END OF"):
			block = ""
		elif l.begins_with("Dumping the backtrace"):
			block = "c++"
		elif l.begins_with("GDScript backtrace"):
			block = "gd"
		elif l.begins_with("[") and l.contains("] "):
			var frame := l.substr(l.find("] ") + 2)
			if block == "gd" and frames.size() < Catcher.MAX_FRAMES:
				frames.append(frame)
			elif block == "c++" and native.size() < 12:
				native.append(_native_offset(frame))
	var before := _lead_up(lines, at)
	if not native.is_empty():
		before.append("Engine frames: " + ", ".join(native))
	return {
		"kind": "crash",
		"message": lines[at].substr(lines[at].find("Program crashed")).strip_edges(),
		"where": frames[0] if not frames.is_empty() else "",
		"backtrace": frames,
		"log": before,
		"count": 1,
	}


## "7ff6072b4d03 (main+40d4d03) - no debug info": the offset is what's worth keeping.
static func _native_offset(frame: String) -> String:
	var o := frame.find("(")
	return frame.substr(o + 1, frame.find(")") - o - 1) if o >= 0 else frame


## What the log said just before line `at` (the errors that led up to the
## crash): up to 24 lines, skipping the blank and "=" banner lines between.
static func _lead_up(lines: PackedStringArray, at: int) -> PackedStringArray:
	var out := PackedStringArray()
	var end := at - 1
	while end >= 0 and (lines[end].strip_edges() == "" or lines[end].begins_with("=")):
		end -= 1
	for i in range(maxi(0, end - 23), end + 1):
		out.append(lines[i].rstrip("\r"))
	return out


## That crash's log has been dealt with: never send it again.
func _mark_crash(crash: Dictionary) -> void:
	if crash.has("log_file"):
		var mark := ConfigFile.new()
		mark.load(MARK_PATH)
		mark.set_value("crash", "reported", String(crash.get("log_file", "")))
		mark.save(MARK_PATH)
	if crash.has("run_file"):
		DirAccess.remove_absolute(String(crash.run_file))


## How the last run ended, from RunRecord's file and the engine's log:
## {report, version} for a crash ({} if it closed properly). A run that closed
## properly in the middle of a battle sends that battle's summary instead.
func _check_last_run() -> Dictionary:
	var crash := _last_crash()
	var run := {}
	var run_file := ""
	var runs := DirAccess.get_files_at(RUNS_DIR) if DirAccess.dir_exists_absolute(RUNS_DIR) else PackedStringArray()
	for f in runs:
		if not (f.begins_with("run-") and f.ends_with(".json")):
			continue
		var path := RUNS_DIR.path_join(f)
		var rec: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var pid := int((rec as Dictionary).get("pid", 0)) if rec is Dictionary else 0
		# this copy's, or another copy's that's still running (a running copy
		# rewrites its file at least every half minute; asking the system about
		# a process this one didn't start is an error on Linux and macOS)
		var saved := int((rec as Dictionary).get("saved", 0)) if rec is Dictionary else 0
		if pid == OS.get_process_id() or (rec is Dictionary and not bool(rec.get("clean", false)) and Time.get_unix_time_from_system() - saved < 45.0):
			continue
		if not (rec is Dictionary) or bool(rec.get("clean", false)):
			var perf2: Variant = rec.get("perf") if rec is Dictionary else null
			if perf2 is Dictionary and float(((perf2 as Dictionary).get("summary", {}) as Dictionary).get("seconds", 0.0)) >= 60.0:
				send_perf(perf2, "quit", String(rec.get("version", "")))
			DirAccess.remove_absolute(path)
			continue
		if run.is_empty() or int(rec.get("saved", 0)) > int(run.get("saved", 0)):
			if run_file != "":
				DirAccess.remove_absolute(run_file)  # (an older one: only the latest is told)
			run = rec
			run_file = path
		else:
			DirAccess.remove_absolute(path)
	if run.is_empty():
		return {} if crash.is_empty() else {"report": crash, "version": ""}
	if crash.is_empty():
		# the game stopped without a word in its log: killed, the power went, or
		# the engine's log of it went with another copy of the game started since
		crash = {"kind": "crash", "message": "The game stopped without closing (no crash log)", "where": "", "backtrace": [], "count": 1}
		crash.log = run.get("log", [])
	elif (crash.log as PackedStringArray).size() < 8:
		crash.log = run.get("log", [])
	crash.context = String(run.get("context", ""))
	crash.run_file = run_file
	var perf: Variant = run.get("perf")
	if perf is Dictionary and not (perf as Dictionary).is_empty():
		crash.perf = perf
	return {"report": crash, "version": String(run.get("version", ""))}


## The latest lines the game logged (for RunRecord to keep on disk), with this
## machine's particulars taken out.
func log_tail() -> PackedStringArray:
	if not _catcher:
		return PackedStringArray()
	_catcher.mutex.lock()
	var lines := _catcher.tail.duplicate()
	_catcher.mutex.unlock()
	for i in lines.size():
		lines[i] = _scrub(lines[i])
	return lines


## A battle's performance (RunRecord.report()), sent on its own, if the
## player lets it: through the outbox, so it gets there in the end.
func send_perf(perf: Dictionary, reason: String, version := "") -> void:
	if not active or not Settings.get_v("perf_reports") or _sends >= MAX_SENDS:
		return
	_sends += 1
	var body := _meta(version)
	body.reason = reason
	body.perf = _clean_perf(perf)
	_post("/perf", body)


# --- the outbox -------------------------------------------------------------------------------

## A report into the outbox, to go to `route`; false if it couldn't be written.
func _post(route: String, body: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(OUTBOX_DIR)
	var id := Crypto.new().generate_random_bytes(8).hex_encode()
	body["report_id"] = id
	var made := int(Time.get_unix_time_from_system())
	var file := "%d-%s.json" % [made, id]
	var f := FileAccess.open(OUTBOX_DIR.path_join(file + ".tmp"), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"route": route, "made": made, "body": body}))
	f.close()
	if DirAccess.rename_absolute(OUTBOX_DIR.path_join(file + ".tmp"), OUTBOX_DIR.path_join(file)) != OK:
		return false
	_trim_outbox()
	_out_next = 0.0  # (go now, if nothing's waiting out a retry)
	_out_wait = RETRY_MIN_S
	return true


## The reports waiting, oldest first (their names begin with when they were made).
static func outbox() -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(OUTBOX_DIR):
		return out
	for f in DirAccess.get_files_at(OUTBOX_DIR):
		if f.ends_with(".json"):
			out.append(f)
	out.sort()
	return out


## Too many, too much or too old: the oldest go.
func _trim_outbox() -> void:
	var files := outbox()
	var sizes: Array[int] = []
	var total := 0
	for f in files:
		var n := FileAccess.get_size(OUTBOX_DIR.path_join(f))
		sizes.append(n)
		total += n
	var oldest := int(Time.get_unix_time_from_system()) - OUTBOX_DAYS * 86400
	var i := 0
	while i < files.size() and (files.size() - i > OUTBOX_FILES or total > OUTBOX_BYTES or files[i].get_slice("-", 0).to_int() < oldest):
		DirAccess.remove_absolute(OUTBOX_DIR.path_join(files[i]))
		total -= sizes[i]
		i += 1


## Sends the oldest report waiting. Gone once the matchmaker has it, or has
## turned it down as it stands (sending it again wouldn't help); kept, and
## tried again a while later (longer each time), when it can't be reached.
func _pump_outbox() -> void:
	var files := outbox()
	if files.is_empty():
		_out_next = Time.get_ticks_msec() / 1000.0 + SEND_EVERY_S
		return
	var path := OUTBOX_DIR.path_join(files[0])
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary) or not ((parsed as Dictionary).get("body") is Dictionary):
		DirAccess.remove_absolute(path)  # (half written, or not ours)
		return
	var item: Dictionary = parsed
	var route := String(item.get("route", ""))
	# (the player switched that kind of report off since: it never goes)
	var allowed: bool = Settings.get_v("perf_reports") if route == "/perf" else Settings.get_v("error_reports")
	if not allowed or not (route in ["/perf", "/errors"]):
		DirAccess.remove_absolute(path)
		return
	_out_sending = true
	var r: Dictionary = await Online.api(HTTPClient.METHOD_POST, route, item.body, PackedStringArray(), 15.0)
	_out_sending = false
	var code := int(r.code)
	var up := Time.get_ticks_msec() / 1000.0
	if r.ok or (code >= 400 and code < 500 and code != 429):
		DirAccess.remove_absolute(path)
		_out_wait = RETRY_MIN_S
		_out_next = up + 1.0  # (the next one, if there is one, a moment later)
	else:
		_out_next = up + _out_wait
		_out_wait = minf(_out_wait * 2.0, RETRY_MAX_S)


## A perf record with the errors' paths and addresses taken out.
func _clean_perf(perf: Dictionary) -> Dictionary:
	var out := perf.duplicate()
	var errors := []
	for e: Variant in out.get("errors", []):
		if e is Dictionary:
			errors.append(_clean(e))
	out.errors = errors
	return out
