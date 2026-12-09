extends UnitTest
## The unit runner itself: tests run in the order written, may wait on frames,
## and leave the static settings they turn as they found them.


func test_a_test_may_await_frames() -> void:
	var frame := Engine.get_process_frames()
	for i in 2:
		await get_tree().process_frame
	check(Engine.get_process_frames() > frame, "frames passed (%d)" % (Engine.get_process_frames() - frame))


func test_turns_static_settings() -> void:
	MapDims.configure(2048)
	HNav.C = 32
	Engine.time_scale = 4.0


func test_finds_them_put_back() -> void:
	eq(MapDims.N, 1024, "MapDims.N")
	eq(MapDims.HALF, 512.0, "MapDims.HALF")
	eq(HNav.C, 16, "HNav.C")
	eq(Engine.time_scale, 1.0, "Engine.time_scale")


func test_leaves_root_children_behind() -> void:
	var n := Node.new()
	n.name = "LeftAtRoot"
	get_tree().root.add_child(n)


func test_finds_them_gone() -> void:
	check(get_tree().root.get_node_or_null("LeftAtRoot") == null, "a node a test left at the root is freed after it")
