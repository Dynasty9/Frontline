extends Node
## A flight recorder for the developers. Once a second in a battle it notes
## how the frames went (PerfProbe measures every one), and every few seconds
## it writes the last minutes of that to a file. If the game crashes, the file
## is still there at the next launch, and Errors sends it along with the crash
## report: what the frame times, the game logic, the GPU and the memory were
## doing in the minutes before it went. When a battle ends, Errors sends the
## battle's performance summary on its own (Settings > Interface > Send
## performance reports), so slow machines and stutters show up even when
## nothing crashes.
##
## The file says nothing about who played: frame times, the graphics settings,
## the screen size, the battle's size and kind, and the errors the engine
## logged (Errors takes paths and addresses out of those before sending).
##
## Loaded by path from main.gd (it names no game class: World, MapDims... are
## read off the running battle untyped, so nothing compiles early for it).

const DIR := "user://reports"
const SAMPLE_S := 1.0
const SAVE_S := 10.0
const KEEP := 600  # samples (seconds) a battle's record holds: the last ten minutes
const SEND_ROWS := 300  # of which a report carries the last five minutes
const MIN_BATTLE_S := 60.0  # a battle shorter than this sends no summary
## What each sample row holds, in order.
const COLUMNS := ["t", "ms", "worst", "low1", "sim", "view", "rcpu", "gpu", "units", "mem_mb"]
const HIST_MAX := 1000  # frame times are counted in whole milliseconds up to this

var probe: Node  # PerfProbe
var main: Node
var active := false

var _path := ""
var _started := 0  # unix time this launch began
var _rows: Array = []
var _hist := PackedInt32Array()  # the battle's frames by whole milliseconds
var _frames0 := 0  # the probe's frame count last looked at
var _sample_t := 0.0
var _last_s := 0.0
var _save_t := 0.0
var _world: Node = null
var _battle_s := 0.0  # wall-clock seconds of this battle measured
var _sums := {"sim": 0.0, "view": 0.0, "rcpu": 0.0, "gpu": 0.0, "n": 0}
var _settings := {}
var _hitch_seen := 0  # the probe's hitch_total at the start of this battle
var _hitches: Array = []  # the probe's latest stutters (it forgets them the moment a battle ends)


func _ready() -> void:
	process_priority = 1001  # after PerfProbe (1000), so this frame's time is in
	process_mode = Node.PROCESS_MODE_ALWAYS
	# only where reports go (release builds, --report-errors), and only a game
	# with a window: the headless simulations started for a battle have their own logs
	active = bool(Errors.active) and DisplayServer.get_name() != "headless"
	set_process(active)
	if not active:
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	_path = DIR.path_join("run-%d.json" % OS.get_process_id())
	_started = int(Time.get_unix_time_from_system())
	_hist.resize(HIST_MAX + 1)
	_save()


## A clean exit: the record stays, marked so, and the next launch sends the
## battle under way (if any) as a summary, not as a crash.
func _exit_tree() -> void:
	if active:
		_save(true)


func _process(_dt: float) -> void:
	# (the wall clock: a test run's fixed steps aren't seconds)
	var now := Time.get_ticks_msec() / 1000.0
	var dt := now - _last_s if _last_s > 0.0 else 0.0
	_last_s = now
	var w: Node = probe.call("world") if probe else null
	if w != _world:
		if _world != null:
			_end_battle("battle")
		_world = w
		if w != null:
			_start_battle(w)
	_save_t += dt
	if w == null or not bool(w.get("loaded")) or bool(w.get("building")):
		if _save_t >= SAVE_S * 3.0:
			_save()
		return
	# every frame the probe has recorded since last time, by its length
	var frames: int = probe.get("frames")
	var behind := mini(frames - _frames0, 30)
	_frames0 = frames
	var ring: PackedFloat32Array = probe.get("f_ms")
	for b in behind:
		var ms: float = probe.call("at", ring, b)
		_hist[mini(int(ms), HIST_MAX)] += 1
		_battle_s += ms / 1000.0
	_sample_t += dt
	if _sample_t >= SAMPLE_S:
		_sample_t = 0.0
		_sample(w)
	if _save_t >= SAVE_S:
		_save()


func _start_battle(w: Node) -> void:
	_rows.clear()
	_hist.fill(0)
	_battle_s = 0.0
	_sums = {"sim": 0.0, "view": 0.0, "rcpu": 0.0, "gpu": 0.0, "n": 0}
	_frames0 = int(probe.get("frames"))
	_hitch_seen = int(probe.get("hitch_total"))
	_hitches.clear()
	_settings = _settings_of(w)
	_save()


func _sample(w: Node) -> void:
	var r: Dictionary = probe.call("recent", SAMPLE_S)
	if int(r.frames) == 0:
		return
	var units := 0
	var soldiers: Variant = w.get("soldiers")
	if soldiers is Array:
		units = (soldiers as Array).size()
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	_rows.append([snappedf(float(w.get("time")), 0.1), snappedf(r.ms, 0.1), snappedf(r.worst, 0.1), snappedf(r.low1, 0.1),
		snappedf(r.sim, 0.01), snappedf(r.view, 0.01), snappedf(r.rcpu, 0.01), snappedf(r.gpu, 0.01), units, roundf(mem)])
	if _rows.size() > KEEP:
		_rows.pop_front()
	for k: String in ["sim", "view", "rcpu", "gpu"]:
		_sums[k] += float(r[k])
	_sums.n += 1
	var seen: Array = probe.get("hitches")
	if seen.size() != _hitches.size() or (not seen.is_empty() and seen.back() != _hitches.back()):
		_hitches = seen.duplicate()


## The battle is over (or the game is closing): its summary goes to Errors,
## which sends it if the player lets it.
func _end_battle(reason: String) -> void:
	if _world != null and _battle_s >= MIN_BATTLE_S:
		Errors.send_perf(report(), reason)
	_rows.clear()
	_hitches.clear()
	_battle_s = 0.0


## What's been measured this battle, as a report carries it.
func report() -> Dictionary:
	var total := 0
	for n in _hist:
		total += n
	var n: float = maxf(1.0, float(_sums.n))
	var s := {
		"seconds": roundf(_battle_s), "frames": total,
		"fps": snappedf(total / maxf(1.0, _battle_s), 0.1),
		"ms_p50": _pct(total, 0.5), "ms_p95": _pct(total, 0.95), "ms_p99": _pct(total, 0.99), "ms_max": _pct(total, 1.0),
		"low1": snappedf(1000.0 / maxf(1.0, _pct(total, 0.99)), 0.1),
		"sim_ms": snappedf(_sums.sim / n, 0.01), "view_ms": snappedf(_sums.view / n, 0.01),
		"rcpu_ms": snappedf(_sums.rcpu / n, 0.01), "gpu_ms": snappedf(_sums.gpu / n, 0.01),
		"hitches": int(probe.get("hitch_total")) - _hitch_seen,
		"hitches_100": _over(100), "hitches_250": _over(250),
		"mem_mb": roundf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		"units": _rows.back()[8] if not _rows.is_empty() else 0,
	}
	var hitches := []
	for h: Dictionary in _hitches:
		hitches.append({"t": snappedf(float(h.t), 0.1), "ms": roundf(h.ms), "median": snappedf(h.median, 0.1), "sim": snappedf(h.sim, 0.1),
			"view": snappedf(h.view, 0.1), "rcpu": snappedf(h.rcpu, 0.1), "gpu": snappedf(h.gpu, 0.1), "ticks": h.ticks,
			"compiles": h.compiles, "errors": h.errors, "nodes": h.nodes, "cause": h.cause})
	var errors := []
	for e: Dictionary in (probe.get("errors") as Object).call("snapshot"):
		if not bool(e.warning):
			errors.append({"text": e.text, "where": e.where, "count": e.count})
	return {"summary": s, "settings": _settings, "columns": COLUMNS, "rows": _rows.slice(-SEND_ROWS), "hitches": hitches.slice(-20), "errors": errors.slice(0, 12)}


## The frame time (ms) that this share of the battle's frames came in under.
func _pct(total: int, share: float) -> float:
	if total == 0:
		return 0.0
	var want := int(ceil(total * share))
	var seen := 0
	for ms in _hist.size():
		seen += _hist[ms]
		if seen >= want:
			return float(ms)
	return float(HIST_MAX)


func _over(ms: int) -> int:
	var n := 0
	for i in range(ms, _hist.size()):
		n += _hist[i]
	return n


## What the battle ran with: the graphics settings and the battle's size and kind.
func _settings_of(w: Node) -> Dictionary:
	var dims: Variant = load("res://scripts/game/core/map_dims.gd")
	var ws: Variant = w.get("settings")
	var mode := ""
	var battle_seed := 0.0
	if ws is Dictionary:
		mode = String((ws as Dictionary).get("mode", (ws as Dictionary).get("mission", "")))
		battle_seed = float((ws as Dictionary).get("seed", 0))  # (the same seed lays out the same battlefield)
	var size := DisplayServer.window_get_size()
	return {
		"quality": String(Settings.preset), "resolution": "%dx%d" % [size.x, size.y], "render_scale": float(Settings.get_v("scale")),
		"window": ["windowed", "borderless", "fullscreen"][clampi(int(Settings.get_v("window")), 0, 2)],
		"renderer": "%s %s" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_current_rendering_method()],
		"thread_model": "safe" if RenderingServer.is_on_render_thread() else "separate",
		"vsync": "on" if bool(Settings.get_v("vsync")) else "off", "fps_cap": float(Engine.max_fps),
		"cpu": OS.get_processor_name(), "cores": float(OS.get_processor_count()),
		"mode": mode, "map_m": float(dims.SIZE) if dims else 0.0, "context": "host" if bool(w.get("srv")) else "client", "seed": battle_seed,
	}


## The record on disk: where the game is and what the battle has measured so
## far, rewritten whole (to a spare name, then over the old one) so a crash
## mid-write never leaves half of it.
func _save(clean := false) -> void:
	_save_t = 0.0
	var rec := {
		"pid": OS.get_process_id(), "started": _started, "saved": int(Time.get_unix_time_from_system()), "clean": clean,
		"version": String(Updater.version), "context": "battle" if _world != null else "menu",
		"log": Errors.log_tail(),
		"perf": report() if _world != null and _battle_s >= 5.0 else {},
	}
	var tmp := _path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(rec))
	f.close()
	DirAccess.rename_absolute(tmp, _path)
