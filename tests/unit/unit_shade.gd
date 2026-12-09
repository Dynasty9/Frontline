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
