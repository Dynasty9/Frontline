extends UnitTest
## A street coming down at once (a heavy strike): the pieces thrown out of it
## and the walls that lose their lights mustn't all be made in one frame.


## A wall that counts how often it's built, without building anything.
class LitWall extends Structure:
	var builds := 0

	func _rebuild_model() -> void:
		builds += 1
		_lit_glass = false
		OS.delay_usec(StructureView.DARK_BUDGET_US)


func _physics() -> PhysicsFx:
	var world := World.new()
	world.has_view = false
	var fx := PhysicsFx.new(world)
	fx.add_child(world)  # (freed with it)
	return fx


func _bodies(fx: PhysicsFx) -> int:
	return fx.find_children("*", "RigidBody3D", true, false).size()


func test_only_pieces_that_will_lie_about_are_given_bodies() -> void:
	var fx := _physics()
	add_child(fx)
	for i in 100:
		fx.debris(Vector3(i, 0, 0), Color.GRAY, 14)
	eq(_bodies(fx), 0, "bodies made while the pieces are still being thrown")
	fx._launch_thrown()
	eq(_bodies(fx), PhysicsFx.MAX_CHUNKS, "bodies for 1,400 pieces thrown at once")
	eq(fx._chunks.size(), PhysicsFx.MAX_CHUNKS, "pieces lying about")
	check((fx._chunks[0][0] as RigidBody3D).position.x > 90.0, "the pieces kept must be the latest thrown")
	var last: RigidBody3D = fx._chunks.back()[0]
	# the next ones push the oldest out, not the latest
	fx.debris(Vector3(500, 0, 0), Color.GRAY, 5)
	fx._launch_thrown()
	eq(fx._chunks.size(), PhysicsFx.MAX_CHUNKS, "pieces lying about after five more")
	check(fx._chunks[-6][0] == last, "five more pieces must only push out the five oldest")
	fx.free()


func test_a_blast_pushes_pieces_thrown_in_the_same_frame() -> void:
	var fx := _physics()
	add_child(fx)
	fx._chunk(Vector3(1, 0, 0), Vector3.ONE * 0.2, Color.GRAY, Vector3.ZERO, 20.0)
	fx._chunk(Vector3(60, 0, 0), Vector3.ONE * 0.2, Color.GRAY, Vector3.ZERO, 20.0)
	fx.blast_chunks(Vector3.ZERO, 2.0)
	fx._launch_thrown()
	# (outwards and up, 2.5 m/s for each step of the blast's size, at a metre off)
	check((fx._chunks[0][0] as RigidBody3D).linear_velocity.is_equal_approx(Vector3(5, 5, 0)), "a piece beside the blast is thrown off by it")
	check((fx._chunks[1][0] as RigidBody3D).linear_velocity == Vector3.ZERO, "one out of its reach isn't")
	fx.free()


func test_walls_lose_their_lamps_a_few_a_frame() -> void:
	var world := World.new()
	world.has_view = false
	world.loaded = true
	var view := StructureView.new()
	view.world = world
	world.structure_view = view
	var walls: Array[LitWall] = []
	for i in 5:
		var st := LitWall.new()
		st.world = world
		st.skind = StructureKind.HOUSE_WALL
		st.eid = i + 1
		st.model = Node3D.new()
		st.add_child(st.model)
		st._lit_glass = i != 1  # (one had no lamp showing)
		walls.append(st)
		st.apply_props({"dark": true})
	check(walls.all(func(w: LitWall) -> bool: return w.dark and w.builds == 0), "a house going dark must not build its walls again there and then")
	walls[2].gone = true
	view._put_lamps_out()
	eq(walls[0].builds, 1, "the first wall, on the next frame")
	eq(walls[3].builds, 0, "a wall whose turn hasn't come")
	view._put_lamps_out()
	view._put_lamps_out()
	eq([walls[0].builds, walls[3].builds, walls[4].builds], [1, 1, 1], "every lit wall, once")
	eq([walls[1].builds, walls[2].builds], [0, 0], "a wall with no lamp showing, and one that has fallen")
	# behind the loading screen there's no frame to keep smooth
	world.loaded = false
	var late := LitWall.new()
	late.world = world
	late.skind = StructureKind.HOUSE_WALL
	late.model = Node3D.new()
	late.add_child(late.model)
	late._lit_glass = true
	late.apply_props({"dark": true})
	eq(late.builds, 1, "a wall going dark while the battle loads")
	walls.append(late)
	for st in walls:
		st.free()
	world.structure_view = null
	view.free()
	world.free()
