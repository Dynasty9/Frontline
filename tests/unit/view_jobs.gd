extends UnitTest
## The view's background jobs (ViewJobs) run on threads of the game's own,
## never on the engine's worker pool (whose threads include the render
## thread, where a grass job held the frame for up to half a second), and
## behave as the pool's tasks did: polled, then finished.


func _wait_done(id: int) -> bool:
	var until := Time.get_ticks_msec() + 5000
	while not ViewJobs.is_done(id):
		if Time.get_ticks_msec() > until:
			return false
		OS.delay_msec(1)
	return true


func test_a_job_runs_off_the_main_thread_and_off_the_pool() -> void:
	var seen := {}
	var id := ViewJobs.add(func() -> void:
		seen.thread = OS.get_thread_caller_id()
		seen.pool = WorkerThreadPool.get_caller_task_id(), "test")
	check(_wait_done(id), "the job ran")
	ViewJobs.finish(id)
	check(seen.get("thread", OS.get_main_thread_id()) != OS.get_main_thread_id(), "not on the main thread")
	check(int(seen.get("pool", 0)) < 0, "not a pool task")


func test_finish_waits_for_a_running_job() -> void:
	var out := [0]
	var id := ViewJobs.add(func() -> void:
		OS.delay_msec(50)
		out[0] = 7, "slow")
	OS.delay_msec(10)
	ViewJobs.finish(id)
	check(out[0] == 7, "finish returned only once the job was done")
	check(ViewJobs.is_done(id), "a finished id reads done")


func test_many_jobs_all_run_once() -> void:
	var counts := []
	counts.resize(40)
	counts.fill(0)
	var guard := Mutex.new()
	var ids: Array[int] = []
	for i in 40:
		ids.append(ViewJobs.add(func() -> void:
			guard.lock()
			counts[i] += 1
			guard.unlock(), "count"))
	for id in ids:
		ViewJobs.finish(id)
	var ok := true
	for c: int in counts:
		ok = ok and c == 1
	check(ok, "every job ran exactly once, queued ones run by finish or a thread")


func test_stop_all_runs_what_was_queued() -> void:
	var out := [0]
	var guard := Mutex.new()
	var ids: Array[int] = []
	for i in 10:
		ids.append(ViewJobs.add(func() -> void:
			guard.lock()
			out[0] += 1
			guard.unlock(), "count"))
	ViewJobs.stop_all()
	check(out[0] == 10, "nothing queued was dropped")
	for id in ids:
		ViewJobs.finish(id)  # (forgotten ids are a no-op)
	var again := [false]
	var id2 := ViewJobs.add(func() -> void: again[0] = true, "after")
	ViewJobs.finish(id2)
	check(again[0], "threads start again after a stop")
