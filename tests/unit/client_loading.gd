extends UnitTest


func test_loading_shows_its_progress_and_client_construction_follows() -> void:
	var world := World.new()
	world.srv = false
	world.has_view = false
	var stages: Array = []
	world.build_stage.connect(func(text: String, frac: float): stages.append([text, frac]))
	LocalServer.pid = 1
	LocalServer.build_progress = {"text": "Laying out the town", "frac": 0.26}
	world.client_load.tick()
	var town: float = stages[-1][1]
	LocalServer.build_progress = {"text": "Deploying forces", "frac": 0.7}
	world.client_load.tick()
	check(stages[-1][0] == "Deploying forces" and stages[-1][1] > town, "Local generation must advance the loading screen")
	check(is_equal_approx(stages[-1][1], 0.4), "Local generation must reserve progress for client construction")
	world.client_load._join_ground = true
	world.client_load._load_stage("Moving in", 0.5)
	check(is_equal_approx(stages[-1][1], 0.56), "Local client construction must follow generation without moving backwards")
	LocalServer.pid = -1
	LocalServer.build_progress.clear()
	world.client_load._load_stage("Moving in", 0.5)
	check(is_equal_approx(stages[-1][1], 0.43), "Remote joins must retain their own progress range")
	world.client_load._join_ground = false
	world.terrain = TerrainMap.new(world)
	var batch := []
	var source := Soldier.new()
	source.world = world
	var first := StreamPeerBuffer.new()
	source.write_state(first)
	for id in range(1, 19):
		batch.append([id, "soldier", {"utype": "rifleman", "team": 0, "owner": 2, "pos": Vector3.ZERO, "name": "Before"}, first.data_array])
	world._rpc_spawn(batch)
	world._rpc_join_end()
	world.client_load._load_step = 3
	check(world.entities.is_empty() and world.client_loading(), "Receiving spawn batches must not build every object immediately")
	world._rpc_props({1: {"name": "After", "owner": 3}})
	world._rpc_despawn([18])
	source.position = Vector3(10, 0, 20)
	source.life = Soldier.Life.DEAD
	var state := StreamPeerBuffer.new()
	source.write_state(state)
	var record := StreamPeerBuffer.new()
	record.put_u32(1)
	record.put_u8(SnapshotWriter.SOLDIER)
	record.put_data(state.data_array)
	var writer := SnapshotWriter.new()
	writer.begin(0, 1.0)
	writer.others(record.data_array)
	for packet: PackedByteArray in writer.finish():
		world._rpc_snap(packet)
	world._process(0.016)
	check(world.entities.size() <= 17, "Loading must build only entities still present")
	for i in 20:
		world._process(0.016)
	check(world.entities.size() == 17 and not world.entities.has(18), "An entity despawned during loading must never appear")
	var soldier: Soldier = world.entity(1)
	check(soldier.sname == "After" and soldier.owner_peer == 3, "Property updates must survive delayed construction")
	check(soldier.life == Soldier.Life.DEAD and soldier.net_pos == source.position, "The latest snapshot must survive delayed construction")
	check(not world.client_loading(), "Loading must finish after the final batch is constructed")
	world._rpc_spawn([[19, "soldier", {"utype": "rifleman", "team": 0}, state.data_array]])
	check(not world.client_loading(), "Reinforcements must not restart the initial loading screen")
	world._process(0.016)
	check(world.entity(19).life == Soldier.Life.DEAD and world.entity(19).net_pos == source.position, "Reliable initial state must load without waiting for an unreliable snapshot")
	source.free()
	world.free()


func test_slow_frames_carry_more_of_the_load_each() -> void:
	eq(ClientLoad.slice_for(0), ClientLoad.LOAD_SLICE_US, "the first frame")
	eq(ClientLoad.slice_for(16000), ClientLoad.LOAD_SLICE_US, "a quick frame builds as it always has")
	eq(ClientLoad.slice_for(300000), 150000, "a slow one builds for half as long as it draws")
	eq(ClientLoad.slice_for(5000000), ClientLoad.LOAD_SLICE_MAX_US, "never so long that the screen stops for it")


func test_the_plants_are_shown_the_renderer_for_a_time_not_for_twenty_slow_frames() -> void:
	eq(Grass.warm_left(19, 16), 19, "quick frames: all twenty")
	eq(Grass.warm_left(19, 3000), 19, "one slow frame isn't enough")
	eq(Grass.warm_left(15, 1000), 15, "nor five quicker ones")
	eq(Grass.warm_left(15, 5000), 0, "five slow ones are")


func test_the_grass_worker_is_handed_a_frame_s_work_while_loading() -> void:
	eq(Grass.load_batch(16), Grass.BATCH, "a quick frame: as in battle")
	eq(Grass.load_batch(240), 20, "a slow one: what's placed in as long")
	eq(Grass.load_batch(9000), Grass.LOAD_BATCH_MAX, "a hidden window's: no more than can be drawn up")


## The lamps, benches, bins and hydrants of four chunks of a town, as the
## host lists them: [kind, where, facing, extra].
func _street_furniture() -> Array:
	var out: Array = []
	for cx in 2:
		for cz in 2:
			var o := Vector3(cx * Decor.CHUNK + 4.0, 0.0, cz * Decor.CHUNK + 4.0)
			out.append(["lamp", o, 0.0, null])
			out.append(["bench", o + Vector3(3, 0, 0), 0.5, null])
			out.append(["bin", o + Vector3(6, 0, 2), 0.0, null])
			out.append(["hydrant", o + Vector3(9, 0, 5), 1.0, null])
			out.append(["bollard", o + Vector3(12, 0, 8), 0.0, null])
	return out


## What a chunk draws: every mesh under it, as its corners counted, in order.
func _drawn(n: Node, out: PackedInt32Array) -> void:
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				out.append(mi.mesh.surface_get_array_len(s))
		_drawn(c, out)


func test_a_joining_players_street_furniture_is_built_as_it_goes() -> void:
	var world := World.new()
	world.srv = false
	world.has_view = false
	var entries := _street_furniture()
	var whole := Decor.new()
	whole.build(world, entries)
	var later := Decor.new()
	later.build(world, entries, true)
	eq(whole._chunks.size(), 4, "the host's chunks, all built as its map is laid out")
	check(later._chunks.is_empty() and later._todo.size() == 4, "a joining player's wait (%d built, %d to build)" % [later._chunks.size(), later._todo.size()])
	# behind the loading screen only what the camera sees is built (here
	# there's no camera: nothing), so the screen isn't held up for the rest
	check(not later.warming(), "nothing in view is waiting")
	later._build_some()
	check(later._chunks.is_empty(), "the rest isn't built behind the loading screen")
	# once the battle is on they follow, a frame's worth at a time; one that
	# ran out of time part built goes on from there the next frame
	world.loaded = true
	var first: Vector2i = later._todo.keys()[0]
	later._chunk_begin(first)
	check(not later._chunk_run(0) and later._cur_open and later._cur_i == 0, "a chunk out of time waits part built")
	later._order_stale = true
	# (frames, a millisecond apart, till it's done or a minute has gone: a
	# chunk's merged meshes are made on a worker, and a frame only checks on
	# them, so ten thousand frames back to back weren't always long enough
	# for a busy runner's worker to finish)
	var deadline := Time.get_ticks_msec() + 60000
	while not later._todo.is_empty() and Time.get_ticks_msec() < deadline:
		later._build_some()
		OS.delay_usec(1000)
	check(later._todo.is_empty() and not later._cur_open, "every chunk is built in the end (%d left)" % later._todo.size())
	for key: Vector2i in whole._chunks:
		var a := PackedInt32Array()
		var b := PackedInt32Array()
		_drawn(whole._chunks[key], a)
		_drawn(later._chunks[key], b)
		check(not a.is_empty() and a == b, "chunk %s is the same built later as built at once (%s, %s)" % [key, a, b])
		eq(later._chunk_lights[key], whole._chunk_lights[key], "its street lights")
	whole.free()
	later.free()

	# A bench knocked down while its chunk is part built: the chunk goes on
	# where it was (the fallen piece is built from tools of its own), and is
	# built again without it once it's whole. One knocked down in a chunk not
	# yet begun is simply left out when its turn comes.
	var hit := Decor.new()
	hit.build(world, entries, true)
	var chunk: Vector2i = hit._entries[1][4]
	hit._chunk_begin(chunk)
	hit._knock(1, Vector3.UP, Vector3.RIGHT)
	check(hit._cur_open and hit._todo.has(chunk) and hit._dirty.has(chunk), "a chunk part built goes on, to be built again without what fell")
	var other := -1
	for i in hit._entries.size():
		if hit._entries[i][0] == "bench" and hit._entries[i][4] != chunk:
			other = i
			break
	var waiting: Vector2i = hit._entries[other][4]
	hit._knock(other, Vector3.UP, Vector3.RIGHT)
	check(hit._todo.has(waiting) and not hit._dirty.has(waiting) and not hit._chunks.has(waiting), "a chunk still waiting is built without it when its turn comes")
	hit.free()
	world.free()


## A damaged chunk is built again a frame's worth at a time, out of sight,
## the old one standing till the new one is whole and takes over in one
## frame: the same chunk a host would build without what fell.
func test_a_damaged_chunk_is_built_again_without_a_hitch() -> void:
	var world := World.new()
	world.srv = false
	world.has_view = false
	world.loaded = true
	var entries := _street_furniture()
	var hit := Decor.new()
	hit.build(world, entries)
	var key: Vector2i = hit._entries[1][4]
	var old: Node3D = hit._chunks[key]
	hit._knock(1, Vector3.UP, Vector3.RIGHT)
	check(hit._dirty.has(key) and hit._chunks[key] == old and not old.is_queued_for_deletion(), "nothing is built in the knock itself")
	hit._dirty.erase(key)
	hit._chunk_begin(key)
	var frames := 0
	# (frames a millisecond apart, each with half a millisecond of building
	# (a microsecond could be gone before the frame began on a busy runner),
	# for up to a minute: its merged meshes are made on a worker, which a busy
	# runner may take a while to get to)
	var deadline := Time.get_ticks_msec() + 60000
	while not hit._chunk_run(Time.get_ticks_usec() + 500) and Time.get_ticks_msec() < deadline:
		check(hit._cur_open and not old.is_queued_for_deletion() and not (hit._chunks[key] as Node3D).visible, "the old chunk stands while the new one is built out of sight (frame %d)" % frames)
		frames += 1
		OS.delay_usec(1000)
	check(frames > 1, "it took more than a frame (%d)" % frames)
	check(not hit._cur_open, "the chunk is finished in the end")
	check(old.is_queued_for_deletion() and (hit._chunks[key] as Node3D).visible, "then takes over from the old one")
	var fresh := Decor.new()
	fresh.build(world, entries)
	fresh._knock(1, Vector3.UP, Vector3.RIGHT)
	fresh._build_chunk(key)
	var a := PackedInt32Array()
	var b := PackedInt32Array()
	_drawn(hit._chunks[key], a)
	_drawn(fresh._chunks[key], b)
	check(not a.is_empty() and a == b, "the chunk built again is the chunk without the bench (%s, %s)" % [a, b])
	hit.free()
	fresh.free()
	world.free()
