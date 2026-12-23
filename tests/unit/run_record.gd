extends UnitTest
## The flight recorder kept for crash reports (scripts/ui/debug/run_record.gd) and
## what the next launch makes of the file a run left behind (Errors).

const RunRecord := preload("res://scripts/ui/debug/run_record.gd")


func _write_run(pid: int, rec: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(Errors.RUNS_DIR)
	var path: String = Errors.RUNS_DIR.path_join("run-%d.json" % pid)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(rec))
	f.close()
	return path


func test_frame_times_are_read_off_the_battles_histogram() -> void:
	var r: Node = RunRecord.new()
	r._hist.resize(RunRecord.HIST_MAX + 1)
	r._hist[16] = 90  # ninety smooth frames
	r._hist[40] = 9
	r._hist[300] = 1  # and one stutter
	eq(r._pct(100, 0.5), 16.0, "the median frame")
	eq(r._pct(100, 0.95), 40.0, "the 95th percentile")
	eq(r._pct(100, 1.0), 300.0, "the worst")
	eq(r._over(250), 1, "frames of a quarter second or more")
	eq(r._over(100), 1, "and of a tenth")
	r.free()


func test_a_run_that_never_closed_is_reported_as_a_crash_with_its_frame_times() -> void:
	var perf := {"summary": {"seconds": 240.0, "fps": 41.0}, "columns": ["t", "ms"], "rows": [[1.0, 20.0]], "hitches": [], "errors": []}
	var gone := _write_run(999001, {"pid": 999001, "saved": int(Time.get_unix_time_from_system()) - 600, "clean": false,
		"version": "9.8.7", "context": "battle", "log": ["Loading the battle", "! something on stderr"], "perf": perf})
	# another copy of the game, still running: it saved a moment ago
	var running := _write_run(999002, {"pid": 999002, "saved": int(Time.get_unix_time_from_system()), "clean": false, "context": "menu", "perf": {}})
	var found: Dictionary = Errors._check_last_run()
	check(not found.is_empty(), "the run that never closed is found")
	eq(String(found.version), "9.8.7", "it's reported on the version that crashed, not this one")
	var rep: Dictionary = found.report
	eq(String(rep.kind), "crash", "as a crash")
	eq(String(rep.context), "battle", "in a battle")
	eq(float(rep.perf.summary.seconds), 240.0, "with the battle's frame times")
	if not String(rep.message).begins_with("Program crashed"):
		eq(String(rep.message), "The game stopped without closing (no crash log)", "and says so when the engine left no log of it")
		eq(rep.log.size(), 2, "with the lines it logged last")
	check(FileAccess.file_exists(running), "a running copy's file is left alone")
	Errors._mark_crash(rep)
	check(not FileAccess.file_exists(gone), "a crash told is told once")
	DirAccess.remove_absolute(running)


func test_a_run_that_closed_properly_is_no_crash() -> void:
	var path := _write_run(999003, {"pid": 999003, "saved": 1, "clean": true, "context": "menu", "perf": {}})
	var found: Dictionary = Errors._check_last_run()
	if not found.is_empty():
		check(String(found.report.get("run_file", "")) != path, "a run that closed properly isn't the crash")
		Errors._crash = {}
	check(not FileAccess.file_exists(path), "and its file is cleared away")
