class_name ViewJobs
extends RefCounted
## Threads of the game's own for the view's background work: grass, the
## scenery's meshes, the far woods and the like.
##
## These used to go to the engine's worker pool. Where drawing has a thread
## of its own, that thread is one of the pool's, and it takes up pool jobs
## while it waits for work: a grass job picked up there held every frame
## until it was done, up to 569 ms. Jobs here never run on the render
## thread, so the pool is left to the engine and to loading.
##
## Like the pool's tasks: `add` a callable, poll `is_done`, then `finish` it
## (which waits if it isn't done; a job no thread has picked up yet is run
## there and then instead). The threads end as the game quits.

const MAX_THREADS := 3

static var _mutex := Mutex.new()
static var _work := Semaphore.new()
static var _threads: Array[Thread] = []
static var _queue: Array[Dictionary] = []
static var _jobs := {}  # id -> job
static var _next_id := 0
static var _quit := false


## Queues `job` for a view thread; returns its id.
static func add(job: Callable, label: String) -> int:
	_mutex.lock()
	_next_id += 1
	var id := _next_id
	var entry := {"id": id, "job": job, "label": label, "state": 0, "done": Semaphore.new()}
	_jobs[id] = entry
	_queue.append(entry)
	var start := _threads.size() < _wanted() and _threads.size() < _queue.size() + _busy()
	_mutex.unlock()
	if start:
		if _threads.is_empty():
			# (the root leaves the tree last as the game quits: nothing may be
			# left running then)
			var tree := Engine.get_main_loop() as SceneTree
			if tree and not tree.root.tree_exiting.is_connected(stop_all):
				tree.root.tree_exiting.connect(stop_all)
		var t := Thread.new()
		_mutex.lock()
		_quit = false
		_threads.append(t)
		_mutex.unlock()
		t.start(_loop, Thread.PRIORITY_NORMAL)
	_work.post()
	return id


## True once the job has run (or the id is unknown).
static func is_done(id: int) -> bool:
	_mutex.lock()
	var entry: Variant = _jobs.get(id)
	var done := entry == null or int(entry.state) == 2
	_mutex.unlock()
	return done


## Waits for the job and forgets it. A job still queued runs on the caller.
static func finish(id: int) -> void:
	_mutex.lock()
	var entry: Variant = _jobs.get(id)
	if entry == null:
		_mutex.unlock()
		return
	var mine := int(entry.state) == 0
	if mine:
		entry.state = 1
		_queue.erase(entry)
	_mutex.unlock()
	if mine:
		(entry.job as Callable).call()
		_mutex.lock()
		entry.state = 2
		_mutex.unlock()
	else:
		(entry.done as Semaphore).wait()
	_mutex.lock()
	_jobs.erase(id)
	_mutex.unlock()


## Ends the threads, running whatever was still queued.
static func stop_all() -> void:
	_mutex.lock()
	var threads := _threads.duplicate()
	_quit = true
	_mutex.unlock()
	for _i in threads.size():
		_work.post()
	for t: Thread in threads:
		t.wait_to_finish()
	_mutex.lock()
	_threads.clear()
	var left := _queue.duplicate()
	_queue.clear()
	_mutex.unlock()
	for entry: Dictionary in left:
		(entry.job as Callable).call()
		entry.state = 2
	_mutex.lock()
	_jobs.clear()
	_mutex.unlock()


## How many threads at most: a third of the cores, one to three.
static func _wanted() -> int:
	return clampi(OS.get_processor_count() / 3, 1, MAX_THREADS)


static func _busy() -> int:
	var n := 0
	for entry: Dictionary in _jobs.values():
		if int(entry.state) == 1:
			n += 1
	return n


static func _loop() -> void:
	while true:
		_work.wait()
		_mutex.lock()
		if _quit:
			_mutex.unlock()
			return
		if _queue.is_empty():
			_mutex.unlock()
			continue
		var entry: Dictionary = _queue.pop_front()
		entry.state = 1
		_mutex.unlock()
		var a := Time.get_unix_time_from_system()
		(entry.job as Callable).call()
		var b := Time.get_unix_time_from_system()
		if b - a > 0.004:
			print("VJOB %.4f %.4f %s" % [a, b, entry.label])
		_mutex.lock()
		entry.state = 2
		_mutex.unlock()
		(entry.done as Semaphore).post()
