extends UnitTest
## A parachute presses down the grass it lies on, or blades stand up through
## the silk; four at a time, and the grass gets up again when it's gone.


func test_the_grass_goes_down_under_a_parachute() -> void:
	var g := Grass.new()
	g.turf = Turf.new()
	for m: String in ["mat", "reed_mat"]:
		g.set(m, ShaderMaterial.new())
	g.turf.mat = ShaderMaterial.new()
	for i in 5:
		g.press(i + 1, Vector3(i * 10.0, 3.0, 7.0), 0.5)
	eq(g._cloths.size(), Grass.CLOTHS, "four at once, no more")
	g.press(1, Vector3(1.0, 3.0, 7.0), 1.0)
	eq(g._cloths[1], Vector3(1.0, 7.0, 1.0), "where it lies, and flat")
	eq((g.turf.mat.get_shader_parameter("cloths") as PackedVector3Array).size(), Grass.CLOTHS, "the short grass is told too")
	for i in 5:
		g.press(i + 1, Vector3.ZERO, 0.0)
	eq(int(g.mat.get_shader_parameter("cloth_n")), 0, "and up again")
	g.turf.free()
	g.free()
