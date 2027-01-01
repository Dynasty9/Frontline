extends "res://tests/lib/input_test.gd"
## Windows up close (GlassSheen, Mats.pane_shader): the painted room gives way
## to the real one, with glass still in the frame.


func test_only_panes_can_let_the_room_through() -> void:
	check(Mats.pane_shader().code.begins_with("#define PANE_FADE"), "the panes' shader fades")
	check(not Mats.shader().code.begins_with("#define PANE_FADE"), "the walls' doesn't")
	eq(Mats.get_mat("glass").shader, Mats.pane_shader(), "house glass has it")
	eq(Mats.get_mat("brick").shader, Mats.shader(), "a brick wall hasn't")
	check(Mats.is_surface(Mats.pane_shader()) and Mats.is_solid(Mats.pane_shader()), "it still merges as the surface shader")
	check(not Mats.is_solid(Mats.cut_shader()), "paving is cut from afar too")


func test_the_sheen_comes_and_goes_with_him() -> void:
	var glass := Mats.get_mat("glass")
	var merged := Mats.vc_variant(glass)
	GlassSheen.show(true)
	check(glass.next_pass != null and merged.next_pass == glass.next_pass, "on the glass, merged or not")
	eq(Mats.get_mat("brick").next_pass, null, "and nothing else")
	eq(Mats.get_mat("glass_open").next_pass, null, "nor where a pane has gone")
	GlassSheen.show(false)
	check(glass.next_pass == null and merged.next_pass == null, "gone when he's away from houses")


func test_both_fade_over_the_same_ground() -> void:
	check("smoothstep(5.0, 11.0" in Mats.pane_shader().code and "smoothstep(5.0, 11.0" in GlassSheen.SHADER, "one goes as the other comes")
	check(LightProbes.ROOMS_NEAR > 11.0, "and it starts whole")
