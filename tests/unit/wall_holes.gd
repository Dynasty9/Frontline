extends UnitTest
## A heavy blast against a house wall that doesn't bring it down holes it
## (Structure._hole_at): where it burst, as big as it was heavy, never through
## a window, torn wider where it's holed already, and only by a blast against
## the wall itself.


func _wall(world: World, variant := 0) -> Structure:
	var st := Structure.new()
	st.world = world
	st.eid = world.entities.size() + 1
	st.skind = "house_wall"
	st.variant = variant
	st.position = Vector3.ZERO
	st.size = Vector3(4.0, 16, 0.4)
	world.entities[st.eid] = st
	return st


func _world() -> World:
	var world := World.new()
	world.has_view = false
	return world


func test_a_heavy_blast_holes_the_wall_where_it_burst() -> void:
	var world := _world()
	var w := _wall(world)
	w._hole_at(Vector3(1.0, 1.6, -0.6), 220.0)
	eq(w.holes.size(), 1, "a rocket's burst didn't hole the wall")
	check(absf(w.holes[0].x - 1.0) < 0.01 and absf(w.holes[0].y - 1.6) < 0.01, "the hole isn't where it burst (%s)" % w.holes[0])
	var big := w.holes[0].z
	var w2 := _wall(world)
	w2._hole_at(Vector3(-1.0, 1.6, 0.6), 100.0)
	check(w2.holes[0].z < big, "a lighter blast made as big a hole")
	# again near the first: the same hole torn wider, not a second
	w._hole_at(Vector3(1.2, 1.5, -0.6), 150.0)
	eq(w.holes.size(), 1, "a second blast by the first hole made another")
	check(w.holes[0].z > big, "the second blast didn't tear the hole wider")
	world.free()


func test_no_hole_through_a_window_or_from_a_blast_round_the_corner() -> void:
	var world := _world()
	var w := _wall(world, 1)  # (a window 1.0 to 2.0 up, 1.3 wide in the middle)
	w._hole_at(Vector3(0.0, 1.5, -0.5), 220.0)
	eq(w.holes.size(), 0, "a round through the window holed the wall")
	var side := _wall(world)
	side._hole_at(Vector3(1.0, 1.5, -3.0), 220.0)
	eq(side.holes.size(), 0, "a blast three metres off the face holed it")
	var past := _wall(world)
	past._hole_at(Vector3(3.5, 1.5, -0.5), 220.0)
	eq(past.holes.size(), 0, "a blast past the wall's end holed it")
	world.free()


func test_a_grenade_scars_but_does_not_hole() -> void:
	MapDims.N = 64
	MapDims.SIZE = 64.0
	MapDims.HALF = 32.0
	var world := _world()
	var w := _wall(world)
	w.srv = true
	w.max_hp = 600.0
	w.hp = 600.0
	w.hole_from = Vector3.INF  # (what a blast without struct_mult leaves: see Combat.explode)
	w.hit_from = Vector3(0, 1.0, -0.5)
	w.take_damage(150.0)
	eq(w.holes.size(), 0, "a hand grenade holed a house wall")
	w.hole_from = Vector3(0, 1.0, -0.5)
	w.take_damage(150.0)
	eq(w.holes.size(), 1, "a rocket's worth didn't")
	world.free()


## A round that came down through a roof and burst in the house holes the
## roof over where it burst; one that burst outside the house doesn't.
func test_a_shell_bursting_in_the_house_holes_the_roof_over_it() -> void:
	var world := _world()
	var roof := _wall(world)
	roof.skind = "roof"
	roof.size = Vector3(8.0, 3.0, 6.0)
	roof._hole_at(Vector3(1.5, 0.3, -1.0), 300.0)
	eq(roof.holes.size(), 1, "a mortar bomb bursting in the house didn't hole its roof")
	check(absf(roof.holes[0].x - 1.5) < 0.01 and absf(roof.holes[0].y + 1.0) < 0.01, "the roof's hole isn't over the burst (%s)" % roof.holes[0])
	roof._hole_at(Vector3(6.0, 0.3, 0.0), 300.0)
	eq(roof.holes.size(), 1, "a burst out in the garden holed the roof")
	world.free()
