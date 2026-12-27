extends UnitTest
## The haze is worked out each frame on a FogPlan and only what changed is set
## on the Environment: what the Environment ends up holding must be exactly
## what setting everything every frame gave.


func test_a_plan_loaded_and_committed_unchanged_leaves_the_fog_as_it_was() -> void:
	var env := Environment.new()
	env.fog_density = 0.0123
	env.fog_light_color = Color(0.4, 0.5, 0.6)
	env.fog_height = 31.0
	env.adjustment_saturation = 1.1
	var plan := FogPlan.new()
	plan.load_from(env)
	plan.commit(env)
	check(is_equal_approx(env.fog_density, 0.0123), "The density stays")
	check(env.fog_light_color.is_equal_approx(Color(0.4, 0.5, 0.6)), "The colour stays")
	check(is_equal_approx(env.fog_height, 31.0), "The height stays")
	check(is_equal_approx(env.adjustment_saturation, 1.1), "The saturation stays")


func test_what_the_plan_changes_reaches_the_environment() -> void:
	var env := Environment.new()
	var plan := FogPlan.new()
	plan.load_from(env)
	plan.fog_density = 0.002
	plan.fog_density = 1.0 - (1.0 - plan.fog_density) * exp(-0.0001 * 600.0)  # (thickened by the air, as AirLayers does)
	plan.fog_depth_begin = 140.0
	plan.fog_depth_end = 740.0
	plan.fog_light_color = Color(0.7, 0.6, 0.5)
	plan.volumetric_fog_length = 320.0
	plan.volumetric_fog_albedo = Color(0.8, 0.8, 0.75)
	plan.fog_aerial_perspective = 0.2
	plan.fog_height_density = 0.0005
	plan.commit(env)
	check(is_equal_approx(env.fog_density, 1.0 - 0.998 * exp(-0.06)), "Only the final density is set")
	check(is_equal_approx(env.fog_depth_begin, 140.0) and is_equal_approx(env.fog_depth_end, 740.0), "The depth fog's reach is set")
	check(env.fog_light_color.is_equal_approx(Color(0.7, 0.6, 0.5)), "The fog's colour is set")
	check(is_equal_approx(env.volumetric_fog_length, 320.0), "The volume's length is set")
	check(env.volumetric_fog_albedo.is_equal_approx(Color(0.8, 0.8, 0.75)), "The volume's colour is set")
	check(is_equal_approx(env.fog_aerial_perspective, 0.2), "The sky tint is set")
	check(is_equal_approx(env.fog_height_density, 0.0005), "The mist is set")


func test_the_environments_single_precision_reads_back_as_the_same_value() -> void:
	var env := Environment.new()
	env.fog_density = 0.1  # (kept as the nearest single-precision number)
	check(FogPlan.same(0.1, env.fog_density), "0.1 rounded to single precision is still 0.1")
	check(not FogPlan.same(0.1001, env.fog_density), "A change of a thousandth is not the same")
	check(FogPlan.same(0.0, 0.0), "Nothing is nothing")
	check(not FogPlan.same(0.00001, 0.0), "A trace of fog is not none")


func test_a_material_parameter_is_set_only_when_it_differs() -> void:
	var mat := ShaderMaterial.new()
	Atmosphere.set_changed(mat, &"terrain_air", 0.25)
	check(is_equal_approx(float(mat.get_shader_parameter(&"terrain_air")), 0.25), "A parameter never set is set")
	Atmosphere.set_changed(mat, &"terrain_air", 0.5)
	check(is_equal_approx(float(mat.get_shader_parameter(&"terrain_air")), 0.5), "A changed parameter is set")
	Atmosphere.set_changed(mat, &"air_color", Color(0.3, 0.4, 0.5))
	check((mat.get_shader_parameter(&"air_color") as Color).is_equal_approx(Color(0.3, 0.4, 0.5)), "A colour is set")
