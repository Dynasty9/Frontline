extends UnitTest

## How far two boxes overlap: the least push along any of their axes.
func test_obb_depth_measures_the_least_push_apart() -> void:
	near(Defs.obb_depth(Vector2.ZERO, Vector2(1, 1), 0.0, Vector2(1.5, 0), Vector2(1, 1), 0.0), 0.5, 0.0001, "half a metre into each other")
	near(Defs.obb_depth(Vector2.ZERO, Vector2(1, 3), 0.0, Vector2(0, 3.8), Vector2(1, 1), 0.0), 0.2, 0.0001, "a long box's end just in")
	assert(Defs.obb_depth(Vector2.ZERO, Vector2(1, 1), 0.0, Vector2(3, 0), Vector2(1, 1), 0.0) < 0.0, "apart")


## A supply lorry's whole hull is kept out of a FOB, not just its middle; one
## already in it may work its way out or along it, but no further in.
func test_a_lorry_stops_against_a_fob_and_can_work_free() -> void:
	var w := World.new()
	w.has_view = false
	var fob := Structure.new()
	fob.world = w
	fob.eid = 1
	fob.skind = "fob"
	fob.team = 0
	fob.built = true
	fob.size = Vector3(4.6, 2.4, 4.6)
	fob._define_parts()
	fob.foot = Vector2(2.3, 2.3)
	fob.radius = fob.foot.length() + 0.5
	fob.smashable = false
	w._register(fob)
	w._shash_add(fob)
	w.add_child(fob)
	var v := Vehicle.new()
	v.world = w
	v.eid = 2
	v.team = 0
	v.vkind = "truck"
	v.vdef = Defs.VEHICLES["truck"]
	var half_len: float = v._hull_size().z * 0.5
	# driving nose first at it, clear of it: stopped where it was
	var start := Vector3(0, 0, -(2.3 + half_len + 0.4))
	v.position = start + Vector3(0, 0, 1.0)
	assert(v._resolve_hull(start, 0.0, false), "the cab doesn't go into the FOB")
	var held := Defs.obb_depth(Vector2(v.position.x, v.position.z), Vector2(v._hull_size().x, v._hull_size().z) * 0.5, 0.0, Vector2.ZERO, Vector2(2.3, 2.3), 0.0)
	assert(v.position.z < start.z + 1.0 and held <= Vehicle.HULL_GRAZE, "held short of it, grazing at most (%.2f m in)" % held)
	# already a little way in (put down there): along it, or out, but not in
	var inside := Vector3(0, 0, -(2.3 + half_len - 0.3))
	v.position = inside + Vector3(0.6, 0, 0)
	assert(not v._resolve_hull(inside, 0.0, false), "it may slide along the FOB's side")
	v.position = inside - Vector3(0, 0, 0.5)
	assert(not v._resolve_hull(inside, 0.0, false), "or back out of it")
	v.position = inside + Vector3(0, 0, 0.5)
	assert(v._resolve_hull(inside, 0.0, false), "but no further in")
	v.free()
	w.free()


## A leg the route planner's clusters can't refine is looked for on a wider
## patch of the grid: round a wall's end, if the patch reaches it.
func test_a_route_leg_is_found_round_a_wall_on_a_wider_patch() -> void:
	var n0 := Nav.N
	var h0 := Nav.H
	Nav.N = 64
	Nav.H = 32.0
	var nav := Nav.new()
	var g := nav.veh
	for z in range(0, 45):
		g.solid[z * 64 + 20] = 1
	var nearby := nav._window_path(g, Vector2i(10, 20), Vector2i(30, 20), 4)
	assert(nearby.is_empty(), "no way round on a patch short of the wall's end")
	var wide := nav._window_path(g, Vector2i(10, 20), Vector2i(30, 20), 30)
	assert(not wide.is_empty() and wide[0] == Vector2i(10, 20) and wide[wide.size() - 1] == Vector2i(30, 20), "round its end on a wider one")
	for c: Vector2i in wide:
		assert(g.solid[c.y * 64 + c.x] == 0, "never through it")
	Nav.N = n0
	Nav.H = h0
