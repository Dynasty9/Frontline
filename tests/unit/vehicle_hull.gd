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
	eq(v.position, start, "held where it was")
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
