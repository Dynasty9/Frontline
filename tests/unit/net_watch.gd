extends UnitTest
## The watch on the line to the battle's host (NetWatch): the ping, the lag
## warning and the notice that the host isn't responding.

const R := NetWatch.Mode.REMOTE
const L := NetWatch.Mode.LOCAL
const FRAME := 16  # ms: a 60 FPS copy


## `ms` of a battle at `speed` from `t0`, a frame every FRAME ms, the host
## sending a snapshot every `every` ms with its clock gaining `rate` of real
## time (0 every: nothing comes). Returns the time it ends at.
func _play(nw: NetWatch, t0: int, ms: int, every: int, rate := 1.0, speed := 1.0, mode := R, rtt := 40, loss := 0.0) -> int:
	var t := t0
	var snaps := 0
	var host_time := 0.0
	var next := t0 + every
	while t < t0 + ms:
		t += FRAME
		var heard := false
		if every > 0 and t >= next:
			next += every
			snaps += 1
			host_time += float(every) / 1000.0 * rate * speed
			heard = true
		nw.frame(mode, t, heard, snaps, host_time, speed, rtt, 3, loss, float(FRAME) / 1000.0)
	return t


func test_a_steady_line_shows_its_ping_and_no_lag() -> void:
	var nw := NetWatch.new()
	_play(nw, 1000, 5000, 67)
	eq(nw.ping_ms, 40, "the round trip as ENet measures it")
	check(nw.quality() == NetWatch.Quality.GOOD, "a steady line is good")
	eq(nw.lag_text(), "", "no lag warning")
	check(not nw.not_responding, "and the host is there")
	eq(nw.ping_text(), "40 ms  PING", "the readout")
	check(absf(nw.sim_rate - 1.0) < 0.05, "the host keeps up with real time (%.2f)" % nw.sim_rate)


func test_a_host_that_cant_keep_up_is_lag() -> void:
	var nw := NetWatch.new()
	_play(nw, 1000, 5000, 67, 0.7)
	check(nw.quality() == NetWatch.Quality.POOR, "a host at 70% speed lags badly")
	check(nw.lag_text().contains("70%"), "and says why: %s" % nw.lag_text())


func test_lost_packets_and_late_updates_are_lag() -> void:
	var nw := NetWatch.new()
	_play(nw, 1000, 5000, 67, 1.0, 1.0, R, 40, 0.03)
	check(nw.quality() == NetWatch.Quality.FAIR, "3% lost is fair at best")
	check(nw.lag_text().contains("lost"), nw.lag_text())
	var late := NetWatch.new()
	_play(late, 1000, 5000, 400)
	check(late.quality() != NetWatch.Quality.GOOD, "updates 400 ms apart are lag")
	check(late.lag_text().contains("apart"), late.lag_text())


func test_a_solo_battles_frames_arent_lag() -> void:
	# its line never leaves the computer: a slow round trip and losses there
	# are the window's frames
	var nw := NetWatch.new()
	_play(nw, 1000, 5000, 67, 1.0, 1.0, L, 180, 0.04)
	check(nw.quality() == NetWatch.Quality.GOOD, "a solo battle's frames don't count as lag")
	eq(nw.ping_text(), "180 ms  LOCAL", "its ping still shows, marked local")


func test_a_silent_host_is_not_responding_until_it_speaks_again() -> void:
	var nw := NetWatch.new()
	var t := _play(nw, 1000, 2000, 67)
	t = _play(nw, t, 2500, 0)
	check(not nw.not_responding, "2.5 s of silence is not yet")
	t = _play(nw, t, 1500, 0)
	check(nw.not_responding, "4 s is")
	check(nw.lag_text() == "", "the notice says it, not the lag warning")
	eq(nw.ping_text(), "-- ms  PING", "and the last round trip isn't shown as if it were the line's")
	# it answers again
	nw.frame(R, t + FRAME, true, 999, 10.0, 1.0, 40, 3, 0.0, 0.016)
	check(not nw.not_responding, "a snapshot clears it")
	check(nw.restored_s > 0.0, "and says the connection is back")
	check(nw.was_silent_s >= 4.0, "after how long (%.1f s)" % nw.was_silent_s)


func test_a_paused_battle_is_alive_while_the_line_is() -> void:
	# paused, no snapshots come: the line's keep-alive says the host is there
	var nw := NetWatch.new()
	var t := 1000
	for i in 400:
		t += FRAME
		nw.frame(L, t, i % 30 == 0, 0, 0.0, 0.0, 10, 1, 0.0, 0.016)
	check(not nw.not_responding, "a paused battle whose host answers is fine")
	for i in 300:
		t += FRAME
		nw.frame(L, t, false, 0, 0.0, 0.0, 10, 1, 0.0, 0.016)
	check(nw.not_responding, "one whose host has gone quiet isn't")


func test_a_stalled_frame_here_isnt_the_hosts_lateness() -> void:
	var nw := NetWatch.new()
	var t := _play(nw, 1000, 3000, 67)
	# this copy hangs 900 ms; the snapshots sent meanwhile come in at once after
	t += 900
	nw.frame(R, t, true, 9999, 100.0, 1.0, 40, 3, 0.0, 0.9)
	check(nw.gap_ms < 250.0, "the stall is this copy's (gap %.0f ms)" % nw.gap_ms)


func test_an_in_process_host_lags_when_its_tick_runs_long() -> void:
	var nw := NetWatch.new()
	nw.host_frame(12.0)
	check(nw.quality() == NetWatch.Quality.GOOD, "a 12 ms tick keeps up")
	eq(nw.ping_text(), "HOST", "the host has no ping")
	nw.host_frame(60.0)
	check(nw.quality() == NetWatch.Quality.POOR, "a 60 ms tick doesn't")
	check(nw.lag_text().contains("60 ms"), nw.lag_text())
