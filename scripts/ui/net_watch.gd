class_name NetWatch
extends RefCounted
## Watches this copy's line to the battle's host, frame by frame, for the
## ping readout (Settings "ping"), the lag warning and the "not responding" one:
##
## - ping: the round trip to the host, as ENet measures it.
## - lag: what makes the battle on screen fall behind the host's or jump:
##   packets lost, a round trip that swings (jitter), updates that come late
##   (gaps between the host's snapshots), and a host whose simulation can't
##   keep up with real time (its clock gaining less than a second a second).
## - silence: how long since the host last showed it was alive. Past
##   SILENT_S it isn't responding, until it speaks again.
##
## The host may be another player's computer, the background process a solo
## or hosted battle runs its simulation in (LocalServer), or this copy itself
## (an in-process host has no line to watch, only its own tick time).
##
## No engine calls in here: the overlay feeds it what it reads each frame, so
## a test can play any connection through it.

enum Mode { NONE, HOST, LOCAL, REMOTE }
enum Quality { GOOD, FAIR, POOR }

## Seconds of silence before the host counts as not responding.
const SILENT_S := 3.0
## How long the "connection restored" word stays up.
const RESTORED_S := 3.0
## The window the host's clock rate and the worst snapshot gap are taken over.
const WINDOW_MS := 3000
## The host sends a snapshot this often at normal speed (World._snap_t).
const SNAP_EVERY_MS := 1000.0 / 15.0

var mode := Mode.NONE
var ping_ms := -1
var jitter_ms := 0
var loss_pct := 0.0
## The host's battle clock over real time, at the speed asked for (1 = keeping up).
var sim_rate := 1.0
## The longest wait between two snapshots in the window, ms.
var gap_ms := 0.0
## (an in-process host) its simulation's tick, ms.
var tick_ms := 0.0
## Seconds since the host last showed it was alive.
var silent_s := 0.0
var not_responding := false
## Seconds left of the "connection restored" word.
var restored_s := 0.0
## How long the last silence lasted, for that word.
var was_silent_s := 0.0

var _snaps := -1
var _last_snap_ms := -1
var _last_alive_ms := -1
var _speed := -1.0
var _t0_ms := -1  # (the arrivals' times are kept from here: a float holds them to the millisecond)
var _arrivals: Array[Vector3] = []  # (real ms, the host's clock in s, the wait for it in ms) per snapshot taken


## Back to nothing known (a battle ended, the line changed).
func reset(to_mode: Mode = Mode.NONE) -> void:
	mode = to_mode
	ping_ms = -1
	jitter_ms = 0
	loss_pct = 0.0
	sim_rate = 1.0
	gap_ms = 0.0
	tick_ms = 0.0
	silent_s = 0.0
	not_responding = false
	restored_s = 0.0
	was_silent_s = 0.0
	_snaps = -1
	_last_snap_ms = -1
	_last_alive_ms = -1
	_speed = -1.0
	_t0_ms = -1
	_arrivals.clear()


## This copy is the host (its simulation runs in this process).
func host_frame(sim_tick_ms: float) -> void:
	if mode != Mode.HOST:
		reset(Mode.HOST)
	tick_ms = sim_tick_ms


## A frame on a line to a host. `now_ms`: real time. `heard`: anything came
## from the host this frame (a packet of any kind: the line's own keep-alive
## included). `snaps`: snapshots taken so far (World.snaps_in) and `host_time`
## the latest one's battle clock. `speed`: the battle speed asked for (0 =
## paused: then no snapshots come, and only the line's keep-alive says the
## host is there). `rtt`, `rtt_var`: ENet's round trip and its variance, ms;
## `loss`: the share of packets lost, 0..1.
func frame(to_mode: Mode, now_ms: int, heard: bool, snaps: int, host_time: float, speed: float,
		rtt: int, rtt_var: int, loss: float, dt: float) -> void:
	if mode != to_mode:
		reset(to_mode)
	ping_ms = rtt
	jitter_ms = rtt_var
	loss_pct = clampf(loss, 0.0, 1.0) * 100.0
	if _last_alive_ms < 0:
		_t0_ms = now_ms
		_last_alive_ms = now_ms
		_last_snap_ms = now_ms
	if heard:
		_last_alive_ms = now_ms
	var paused := speed < 0.01
	if not is_equal_approx(speed, _speed):
		# (a new speed: the clock rate starts over, and the wait for the next
		# snapshot from now)
		_speed = speed
		_arrivals.clear()
		_last_snap_ms = now_ms
	if snaps != _snaps:
		# (a frame this copy spent stalled isn't the host's lateness: what
		# came meanwhile is only read once it's over)
		var waited := float(now_ms - _last_snap_ms) - maxf(0.0, dt * 1000.0 - SNAP_EVERY_MS)
		if _snaps < 0 or paused:
			waited = 0.0
		_snaps = snaps
		_last_snap_ms = now_ms
		_arrivals.append(Vector3(float(now_ms - _t0_ms), host_time, maxf(0.0, waited)))
	while _arrivals.size() > 2 and float(now_ms - _t0_ms) - _arrivals[1].x >= WINDOW_MS:
		_arrivals.pop_front()
	_measure(now_ms, speed)
	# Snapshots are the battle itself: while it runs, their silence is the
	# host's (one hung in a long tick still answers the line's keep-alive
	# from another thread, as the relay's door does). Paused, there are none.
	var since := float(now_ms - (_last_alive_ms if paused else _last_snap_ms)) / 1000.0
	silent_s = maxf(0.0, since)
	if not_responding and silent_s < SILENT_S:
		not_responding = false
		restored_s = RESTORED_S
	elif silent_s >= SILENT_S:
		not_responding = true
		was_silent_s = silent_s
	if restored_s > 0.0:
		restored_s = maxf(0.0, restored_s - dt)


func _measure(now_ms: int, speed: float) -> void:
	if _arrivals.size() >= 2:
		var first: Vector3 = _arrivals[0]
		var last: Vector3 = _arrivals[_arrivals.size() - 1]
		var real_s := (last.x - first.x) / 1000.0
		if real_s >= 1.0 and speed >= 0.01:
			sim_rate = clampf((last.y - first.y) / real_s / speed, 0.0, 2.0)
	# the worst wait in the window, the one still going on included
	var worst := 0.0
	for i in range(1, _arrivals.size()):
		worst = maxf(worst, _arrivals[i].z)
	if speed >= 0.01:
		worst = maxf(worst, float(now_ms - _last_snap_ms))
	gap_ms = worst


## How the line is doing, all told.
func quality() -> Quality:
	if mode == Mode.HOST:
		return Quality.GOOD if tick_ms <= 33.4 else (Quality.FAIR if tick_ms <= 50.0 else Quality.POOR)
	if mode == Mode.NONE:
		return Quality.GOOD
	# (a solo battle's line never leaves this computer: its round trip and
	# losses are this window's frames, which it answers between, not lag)
	var line := mode == Mode.REMOTE
	if not_responding or sim_rate < 0.75 or gap_ms >= 600.0 or (line and (loss_pct >= 5.0 or ping_ms >= 250 or jitter_ms >= 100)):
		return Quality.POOR
	if sim_rate < 0.92 or gap_ms >= 250.0 or (line and (loss_pct >= 1.0 or ping_ms >= 120 or jitter_ms >= 40)):
		return Quality.FAIR
	return Quality.GOOD


## What's making it lag, worst first, in a few words ("" if nothing).
func lag_reason() -> String:
	if mode == Mode.HOST:
		return "simulation %.0f ms a tick" % tick_ms if tick_ms > 33.4 else ""
	if mode == Mode.NONE:
		return ""
	if sim_rate < 0.92:
		return "host running at %d%% speed" % roundi(sim_rate * 100.0)
	if mode == Mode.REMOTE and loss_pct >= 1.0:
		return "%.1f%% packets lost" % loss_pct
	if gap_ms >= 250.0:
		return "updates %.1f s apart" % (gap_ms / 1000.0) if gap_ms >= 1000.0 else "updates %d ms apart" % roundi(gap_ms)
	if mode != Mode.REMOTE:
		return ""
	if jitter_ms >= 40:
		return "jitter %d ms" % jitter_ms
	if ping_ms >= 120:
		return "slow round trip"
	return ""


## The ping readout (Settings "ping"): "42 ms" and where the host is.
func ping_text() -> String:
	match mode:
		Mode.NONE:
			return ""
		Mode.HOST:
			return "HOST"
	# (silent, the last round trip measured is no longer the line's)
	var s := ("%d ms" % ping_ms) if ping_ms >= 0 and not not_responding else "-- ms"
	return s + ("  LOCAL" if mode == Mode.LOCAL else "  PING")


## The lag warning, always up while the battle lags ("" while it doesn't).
func lag_text() -> String:
	if not_responding or quality() == Quality.GOOD:
		return ""
	var why := lag_reason()
	return "LAG" if why == "" else "LAG  " + why
