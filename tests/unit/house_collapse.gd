extends UnitTest
## A single storey's roof stands on its walls (Structure._walls_gone): it
## rides out one or two of them blown down, and falls in when a third are gone.


func test_a_roof_falls_in_when_a_third_of_its_walls_are_down() -> void:
	MapDims.N = 64
	MapDims.SIZE = 64.0
	MapDims.HALF = 32.0
	var world := World.new()
	world.has_view = false
	var roof := _thing(world, "roof", Vector3.ZERO, Vector3(8, 3, 6))
	# a house of ten wall lengths round an 8 x 6 floor, and one next door
	for x in [-2.7, 0.0, 2.7]:
		for z in [-3.0, 3.0]:
			_thing(world, "house_wall", Vector3(x, 0, z), Vector3(2.7, 16, 0.4))
	for z in [-1.4, 1.4]:
		for x in [-4.0, 4.0]:
			_thing(world, "house_wall", Vector3(x, 0, z), Vector3(2.8, 16, 0.4))
	_thing(world, "house_wall", Vector3(14, 0, 0), Vector3(2.7, 16, 0.4))
	var half := Vector2(4.3, 3.3)
	check(not roof._walls_gone(half), "one wall down brought the roof in")
	eq(roof._walls_had, 10, "the walls under the roof")
	check(not roof._walls_gone(half), "two walls down brought the roof in")
	check(not roof._walls_gone(half), "three of ten down brought the roof in")
	check(roof._walls_gone(half), "four of ten down and the roof still stands")
	world.free()


func _thing(world: World, kind: String, at: Vector3, size: Vector3) -> Structure:
	var st := Structure.new()
	st.world = world
	st.eid = world.entities.size() + 1
	st.skind = kind
	st.position = at
	st.size = size
	st.foot = Vector2(size.x * 0.5, size.z * 0.5)
	st.radius = st.foot.length() + 0.5
	world.entities[st.eid] = st
	world.structures.append(st)
	world._shash_add(st)
	return st
