extends UnitTest
## The ground a nuclear burst burns (NukeFx).


func test_the_burnt_ground_fades_out_with_no_edge() -> void:
	for k in 48:
		var ang := TAU * k / 48.0
		check(NukeFx.scorched_at(1.0, ang) == 1.0, "burnt black at ground zero")
		var last := 1.0
		var d := 1.0
		while d < NukeFx.SCORCH_R:
			var v := NukeFx.scorched_at(d, ang)
			check(absf(v - last) < 0.06, "no step in the burnt ground at %d m" % int(d))
			last = v
			d += 1.0
		check(NukeFx.sooted(NukeFx.scorched_at(NukeFx.SCORCH_R * 0.42, ang)) > 0.6, "still charred well out from the middle")
		check(last < 0.02, "the green is back by the end of it (%.2f)" % last)


func test_the_middle_is_burnt_and_what_was_there_is_kept() -> void:
	var fx := NukeFx.new()
	fx.world = World.new()
	fx.world.atmo = Atmosphere.new()
	var grass := Grass.new()
	fx.world.atmo.grass = grass
	grass.scar_img = Image.create(MapDims.N, MapDims.N, false, Image.FORMAT_RGBA8)
	grass.scar_tiles = TerrainTexture.new(grass.scar_img)
	var mid := MapDims.N / 2
	# (the first burn has taken the grass off the middle; a shell hole by it)
	grass.scar_img.fill_rect(Rect2i(mid - 14, mid - 14, 28, 28), Color(1.0, 0.0, 0.0, 0.0))
	grass.scar_img.set_pixel(mid + 40, mid, Color(0.2, 0.0, 0.8, 0.1))
	fx._scorch_to(80.0)
	check(grass.scar_img.get_pixel(mid, mid).a > 0.95, "ground zero is black with soot like the ground round it")
	check(grass.scar_img.get_pixel(mid + 40, mid).b > 0.75, "earth a shell threw up is still there")
	fx.world.atmo.grass = null
	grass.free()
	fx.world.atmo.free()
	fx.world.free()
	fx.free()
