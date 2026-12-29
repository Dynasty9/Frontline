extends UnitTest
## The shade on the ground round men and vehicles (UnitShade): the men and
## vehicles the view shows go to the ground's shaders sorted into the grid's
## cells, and nobody the view hides (the fog of war, a man inside a vehicle
## or a building, the dead) gives himself away by a shade.


## The capsules in the cell holding p, as the shaders find them: [at, size].
func _in_cell(us: UnitShade, origin: Vector2, p: Vector3) -> Array:
	var c := floori((p.z - origin.y) / UnitShade.CELL) * UnitShade.GRID + floori((p.x - origin.x) / UnitShade.CELL)
	var q: Vector4 = us._cells[c >> 2]
	var v := int([q.x, q.y, q.z, q.w][c & 3])
	var out := []
	for i in range(v >> 8, (v >> 8) + (v & 255)):
		out.append([us._at[i], us._size[i]])
	return out


func test_only_the_men_the_view_shows_cast_a_shade() -> void:
	var world := World.new()
	var us := UnitShade.new()
	us.world = world
	var origin := Vector2(-128.0, -128.0)
	var shown := Soldier.new()
	shown.position = Vector3(10.0, 0.0, 10.0)
	var hidden := Soldier.new()  # behind the fog of war: his view hides him
	hidden.position = Vector3(40.0, 0.0, 40.0)
	hidden.visible = false
	var dead := Soldier.new()
	dead.position = Vector3(-40.0, 0.0, 40.0)
	dead.life = Soldier.Life.DEAD
	var inside := Soldier.new()  # in a house (HIDDEN): not on the ground at all
	inside.position = Vector3(40.0, 0.0, -40.0)
	inside.life = Soldier.Life.HIDDEN
	var prone := Soldier.new()
	prone.position = Vector3(-60.0, 0.0, -60.0)
	prone.posture = Soldier.Post.PRONE
	prone.rotation.y = PI * 0.5
	var far := Soldier.new()  # out past the grid
	far.position = Vector3(400.0, 0.0, 0.0)
	for s in [shown, hidden, dead, inside, prone, far]:
		world.soldiers.append(s)
	us._gather(origin, Vector3(0.0, 55.0, 60.0))
	var n := us._capsules(origin)
	check(us._near.size() == 3, "gathered the shown, the hidden-by-fog and the prone man (not the dead, the man indoors or the one off the grid): %d" % us._near.size())
	# every capsule the shaders hold is the shown or the prone man's
	var ok := n > 0
	for i in n:
		var at: Vector4 = us._at[i]
		ok = ok and (Vector2(at.x, at.y) == Vector2(10.0, 10.0) or Vector2(at.x, at.y) == Vector2(-60.0, -60.0))
	check(ok, "only the men shown are in the shaders' arrays (%d capsules)" % n)
	# the shaders find the shown man in his own cell, a small round shade
	var here := _in_cell(us, origin, shown.position)
	check(here.size() == 1 and (here[0][0] as Vector4) == Vector4(10.0, 10.0, 0.0, 0.0) and (here[0][1] as Vector4).x == UnitShade.MAN.x,
		"the shown man stands in his cell as a round capsule: %s" % str(here))
	check(_in_cell(us, origin, hidden.position).is_empty(), "the man the fog hides leaves no shade where he is")
	# lying down he's drawn out along his body (turned a quarter: along x)
	var lying := _in_cell(us, origin, prone.position)
	check(lying.size() == 1 and absf((lying[0][0] as Vector4).z) > 0.5 and absf((lying[0][0] as Vector4).w) < 0.01,
		"the prone man's shade runs along him: %s" % str(lying))
	for s in world.soldiers:
		s.free()
	us.free()
	world.free()


func test_a_shade_near_a_cell_edge_is_in_both_cells() -> void:
	var world := World.new()
	var us := UnitShade.new()
	us.world = world
	var origin := Vector2(0.0, 0.0)
	var s := Soldier.new()
	s.position = Vector3(UnitShade.CELL - 0.3, 0.0, 5.0)  # a step from the next cell over
	world.soldiers.append(s)
	us._gather(origin, Vector3(0.0, 55.0, 0.0))
	var n := us._capsules(origin)
	check(n == 2, "the man by the edge is in two cells: %d" % n)
	check(_in_cell(us, origin, Vector3(UnitShade.CELL + 0.2, 0.0, 5.0)).size() == 1, "the next cell knows his shade too")
	us.on = false
	check(us._capsules(origin) == 2, "(gathering is unchanged; switching off only empties what _process sends)")
	s.free()
	us.free()
	world.free()


func test_a_shade_reaching_in_from_off_the_grid_is_kept() -> void:
	# A man a step past the grid's edge still darkens the ground inside it; one
	# further off doesn't. And a man on his feet is round whichever way he
	# faces, so his turn isn't read (only a hull's or a man lying down's is).
	var world := World.new()
	var us := UnitShade.new()
	us.world = world
	var origin := Vector2(0.0, 0.0)
	var reach := UnitShade.MAN.x + UnitShade.MAN.y * 1.8
	var close := Soldier.new()  # past the edge, his shade reaching over it
	close.position = Vector3(-reach + 0.2, 0.0, 5.0)
	close.rotation.y = 1.3
	var off := Soldier.new()  # past it by more than his shade reaches
	off.position = Vector3(-reach - 0.2, 0.0, 40.0)
	var crouched := Soldier.new()
	crouched.position = Vector3(40.0, 0.0, 40.0)
	crouched.posture = Soldier.Post.CROUCH
	crouched.rotation.y = -2.0
	for s: Soldier in [close, off, crouched]:
		world.soldiers.append(s)
	us._gather(origin, Vector3(0.0, 55.0, 0.0))
	var n := us._capsules(origin)
	check(n == 2, "the man reaching over the edge and the crouched man, not the one beyond: %d" % n)
	var edge := _in_cell(us, origin, Vector3(0.1, 0.0, 5.0))
	check(edge.size() == 1 and (edge[0][0] as Vector4) == Vector4(close.position.x, 5.0, 0.0, 0.0),
		"the first cell holds the man past the edge, round though he's turned: %s" % str(edge))
	var low := _in_cell(us, origin, crouched.position)
	check(low.size() == 1 and (low[0][0] as Vector4) == Vector4(40.0, 40.0, 0.0, 0.0) and (low[0][1] as Vector4).x == UnitShade.MAN_LOW.x,
		"the crouched man is a wider round shade, his turn not drawn in: %s" % str(low))
	for s in world.soldiers:
		s.free()
	us.free()
	world.free()


func test_a_frame_that_changes_nothing_keeps_its_cells() -> void:
	# Men standing still and the camera at rest: the same capsules lay out the
	# same cells, so they're kept (nothing new for the materials); the moment
	# a man moves, his cell knows it.
	var world := World.new()
	var us := UnitShade.new()
	us.world = world
	var origin := Vector2(-128.0, -128.0)
	var a := Soldier.new()
	a.position = Vector3(10.0, 0.0, 10.0)
	var b := Soldier.new()
	b.position = Vector3(-30.0, 0.0, 20.0)
	world.soldiers.append(a)
	world.soldiers.append(b)
	us._gather(origin, Vector3(0.0, 55.0, 60.0))
	var n := us._capsules(origin)
	var cells := us._cells.duplicate()
	var at := us._at.duplicate()
	us._dirty = false  # as _view_tick leaves it once it has sent them
	check(us._capsules(origin) == n and not us._dirty, "nobody moved: the same %d capsules, nothing new to send" % n)
	check(us._cells == cells and us._at == at, "the cells and capsules are kept as they were")
	b.position = Vector3(-60.0, 0.0, 20.0)
	var n2 := us._capsules(origin)
	check(us._dirty and n2 == n, "a man moved: laid out again (%d capsules)" % n2)
	var here := _in_cell(us, origin, b.position)
	check(here.size() == 1 and (here[0][0] as Vector4) == Vector4(-60.0, 20.0, 0.0, 0.0), "the moved man is in his new cell: %s" % str(here))
	check(_in_cell(us, origin, Vector3(-30.0, 0.0, 20.0)).is_empty(), "and gone from the old one")
	# a fresh copy laying out the same men from nothing gives the same arrays
	var fresh := UnitShade.new()
	fresh.world = world
	fresh._gather(origin, Vector3(0.0, 55.0, 60.0))
	check(fresh._capsules(origin) == n2 and fresh._cells == us._cells and fresh._at == us._at and fresh._size == us._size, "the kept arrays are what a fresh layout makes")
	a.free()
	b.free()
	fresh.free()
	us.free()
	world.free()


## Every cell's capsules as the whole grid walked in order gives them, the
## first cells first while there is room: [at, size] for each, cell by cell.
func _by_whole_grid(us: UnitShade, n: int) -> Array:
	var lists := []
	lists.resize(UnitShade.GRID * UnitShade.GRID)
	for c in lists.size():
		lists[c] = []
	for i in n:
		for z in range(us._last_box[i * 4 + 2], us._last_box[i * 4 + 3] + 1):
			for x in range(us._last_box[i * 4], us._last_box[i * 4 + 1] + 1):
				(lists[z * UnitShade.GRID + x] as Array).append([us._last_at[i], us._last_size[i]])
	var total := 0
	for c in lists.size():
		var k := mini(mini((lists[c] as Array).size(), UnitShade.PER_CELL), UnitShade.MAX - total)
		lists[c] = (lists[c] as Array).slice(0, k)
		total += k
	return lists


## Every cell's capsules as the shaders read them out of the arrays.
func _by_arrays(us: UnitShade) -> Array:
	var lists := []
	for c in UnitShade.GRID * UnitShade.GRID:
		var q: Vector4 = us._cells[c >> 2]
		var v := int([q.x, q.y, q.z, q.w][c & 3])
		var out := []
		for i in range(v >> 8, (v >> 8) + (v & 255)):
			out.append([us._at[i], us._size[i]])
		lists.append(out)
	return lists


func test_the_cells_laid_out_from_those_reached_match_the_whole_grid() -> void:
	# The layout walks only the cells some capsule reaches. Whatever order their
	# runs lie in, each cell holds just the capsules the whole grid walked in
	# order gives it, frame after frame as the men move, the cells they leave
	# empty again, and when there are more than the arrays hold the same ones
	# go without.
	var world := World.new()
	var us := UnitShade.new()
	us.world = world
	var origin := Vector2(-128.0, -128.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var men: Array[Soldier] = []
	for i in 200:
		var s := Soldier.new()
		men.append(s)
		world.soldiers.append(s)
	# a spread-out few, the same moved, a crowd past what the arrays hold, a spread-out few again
	for scene: Array in [[30, 120.0], [30, 120.0], [200, 40.0], [12, 120.0]]:
		var count: int = scene[0]
		var spread: float = scene[1]
		for i in men.size():
			var s := men[i]
			s.visible = i < count
			s.position = Vector3(rng.randf_range(-spread, spread), 0.0, rng.randf_range(-spread, spread))
			s.posture = Soldier.Post.PRONE if rng.randf() < 0.3 else Soldier.Post.STAND
			s.rotation.y = rng.randf_range(-PI, PI)
		us._gather(origin, Vector3(0.0, 55.0, 60.0))
		var n := us._capsules(origin)
		var want := _by_whole_grid(us, us._last_n)
		var got := _by_arrays(us)
		var held := 0
		for c in want.size():
			held += (want[c] as Array).size()
		check(n == held, "%d men over %.0f m: %d capsules held, as the whole grid holds %d" % [count, spread, n, held])
		check(got == want, "%d men over %.0f m: every cell holds what the whole grid gives it" % [count, spread])
		check(us._count.count(0) == us._count.size(), "every cell's count is back to nought for the next frame")
	for s in men:
		s.free()
	us.free()
	world.free()


func test_the_shaders_read_the_shade_where_the_arrays_put_it() -> void:
	# The GLSL each ground shader is given declares the arrays at the sizes
	# UnitShade fills, and takes no texture (the browser's renderer has none spare).
	var glsl := UnitShade.GLSL
	check(glsl.contains("unit_shade_cells[%d]" % (UnitShade.GRID * UnitShade.GRID / 4)), "the cells array fits the grid")
	check(glsl.contains("unit_shade_at[%d]" % UnitShade.MAX) and glsl.contains("unit_shade_size[%d]" % UnitShade.MAX), "the capsule arrays fit MAX")
	check(glsl.contains(">= %d.0" % UnitShade.GRID) and glsl.contains("* %d + " % UnitShade.GRID), "the shader's grid is GRID cells a side")
	check(not glsl.contains("sampler"), "no texture")
	for src: String in [Atmosphere.ground_source(), Atmosphere.road_source(), Mats.surface_source()]:
		check(src.contains("float unit_shade(") and src.contains("unit_shade(wpos, length(wpos - CAMERA_POSITION_WORLD))"), "each ground surface shader draws it")
