extends UnitTest
## PerfTrace keeps the last seconds' spans and writes the seconds around a
## frame that ran long as a trace: every span in them, nested in time, with
## the stutter named in the log line and the file a list of trace events
## (Chrome's format, as ui.perfetto.dev opens it).


func test_a_long_frame_writes_the_seconds_around_it() -> void:
	var where := OS.get_cache_dir().path_join("fl_perf_trace_test_%d" % Time.get_ticks_usec())
	PerfTrace.start(20.0, where)
	var frame0 := Time.get_ticks_usec()
	var t := frame0
	OS.delay_msec(2)
	t = PerfTrace.span("quick view", t)
	var slow0 := t
	OS.delay_msec(25)
	PerfTrace.span("slow build", slow0)
	PerfTrace.span_between("frame", frame0, Time.get_ticks_usec())
	PerfTrace.count("frame ms", 27.0)
	PerfTrace.ended("frame", (Time.get_ticks_usec() - frame0) / 1000.0)
	check(DirAccess.get_files_at(where).is_empty() if DirAccess.dir_exists_absolute(where) else true, "nothing is written before the seconds after it have passed")
	OS.delay_msec(int(PerfTrace.AFTER_S * 1000.0) + 50)
	PerfTrace.ended("frame", 1.0)
	PerfTrace.stop()
	var files := DirAccess.get_files_at(where)
	eq(files.size(), 1, "one trace written")
	if files.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(where.path_join(files[0])))
	check(parsed is Array, "the file is a list of trace events")
	var by_name := {}
	for e: Dictionary in parsed:
		by_name[String(e.name)] = e
	for name: String in ["quick view", "slow build", "frame", "frame ms", "process_name"]:
		check(by_name.has(name), "the trace has %s" % name)
	if by_name.has("slow build") and by_name.has("frame"):
		var slow: Dictionary = by_name["slow build"]
		var frame: Dictionary = by_name["frame"]
		check(float(slow.dur) >= 24000.0, "the slow span lasted its 25 ms (%.0f us)" % float(slow.dur))
		check(float(slow.ts) >= float(frame.ts) and float(slow.ts) + float(slow.dur) <= float(frame.ts) + float(frame.dur) + 1.0, "it sits inside its frame")
	for f in files:
		DirAccess.remove_absolute(where.path_join(f))
	DirAccess.remove_absolute(where)


func test_off_it_keeps_nothing() -> void:
	PerfTrace.stop()
	var now := Time.get_ticks_usec()
	eq(PerfTrace.span("anything", now - 5) >= now, true, "span still hands back the time")
	eq(PerfTrace.write(now - 1000, now, "asked"), "", "nothing is written while it's off")
