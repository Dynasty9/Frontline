extends UnitTest
## BattleScars: what shelling leaves on the ground builds up in the grass's
## scar map, burst by burst, at a bounded cost.


func _grass() -> Grass:
	var g := Grass.new()
	g.scar_img = Image.create(MapDims.N, MapDims.N, false, Image.FORMAT_RGBA8)
	g.scar_tiles = TerrainTexture.new(g.scar_img)
	return g


func _at(g: Grass, x: float, z: float) -> Color:
	return g.scar_img.get_pixel(floori(x + MapDims.HALF), floori(z + MapDims.HALF))


func test_a_burst_throws_earth_round_its_hole_and_leaves_soot() -> void:
	var g := _grass()
	g.scar_img.set_pixel(floori(MapDims.HALF), floori(MapDims.HALF), Color(0.6, 0.3, 0.0, 0.0))
	BattleScars.blast(g, Vector3(0.5, 0, 0.5), 1.5, "he")
	var mid := _at(g, 0.5, 0.5)
	check(mid.b > 0.95, "the hole itself is all turned earth (%.2f)" % mid.b)
	check(mid.a > 0.2 and mid.a < 0.7, "a high-explosive burst leaves some soot, not a black stain (%.2f)" % mid.a)
	check(absf(mid.r - 0.6) < 0.01 and absf(mid.g - 0.3) < 0.01, "the grass's own scar and thaw are kept")
	# (rad 1.8 m, thrown out to 2.6 radii)
	var edge := _at(g, 4.5, 0.5)
	check(edge.b > 0.0 and edge.b < mid.b, "the thrown earth thins out away from the hole (%.2f)" % edge.b)
	eq(_at(g, 6.5, 0.5).b, 0.0, "nothing past the reach of the throw")
	check(not g.scar_tiles.pending.is_empty(), "the tile it landed in is sent again")
	g.free()


func test_fuel_burns_more_than_it_digs() -> void:
	var g := _grass()
	BattleScars.blast(g, Vector3(0.5, 0, 0.5), 2.0, "fuel")
	var mid := _at(g, 0.5, 0.5)
	check(mid.a > 0.85, "napalm leaves the ground black (%.2f)" % mid.a)
	check(mid.b < 0.5, "and throws little earth (%.2f)" % mid.b)
	g.free()


func test_fresh_earth_buries_old_soot() -> void:
	var g := _grass()
	BattleScars.scorch(g, Vector3(10.5, 0, 0.5), 8.0, 1.0)
	var before := _at(g, 10.5, 0.5).a
	check(before > 0.95, "a fire's burnt ground is black (%.2f)" % before)
	BattleScars.blast(g, Vector3(10.5, 0, 0.5), 1.0, "frag")
	check(_at(g, 10.5, 0.5).a < before, "a burst throws earth over the soot")
	g.free()


func test_a_barrage_adds_up_to_ground_turned_right_over() -> void:
	var g := _grass()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var started := Time.get_ticks_usec()
	for i: int in 300:
		BattleScars.blast(g, Vector3(rng.randfn(0.0, 10.0), 0, rng.randfn(0.0, 10.0)), [1.0, 1.5, 2.4][i % 3], "he")
	var per_burst := float(Time.get_ticks_usec() - started) / 300.0
	var turned := 0
	for z: int in range(-6, 7):
		for x: int in range(-6, 7):
			if _at(g, x + 0.5, z + 0.5).b > 0.95:
				turned += 1
	check(turned > 160, "the middle of the barrage is all turned over (%d of 169 texels)" % turned)
	check(_at(g, 60.5, 60.5).b == 0.0, "the ground well away from it is untouched")
	# (a few hundred texels each in GDScript; the map keeps the sum, so the
	# three-hundredth burst costs what the first did)
	check(per_burst < 4000.0, "a burst is stamped in well under a frame (%.0f us)" % per_burst)
	g.free()
