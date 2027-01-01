extends "res://tests/lib/input_test.gd"
## Windows up close (GlassSheen, Mats.pane_blend): the painted room fades out
## over the real one, with glass still in the frame.


func test_only_the_fading_room_is_see_through() -> void:
	check(Mats.pane_shader().code.begins_with("#define PANE_BLEND"), "the fading room's shader")
	check(not Mats.shader().code.begins_with("#define PANE_BLEND"), "not the walls'")
	eq(Mats.get_mat("glass").shader, Mats.shader(), "nor the solid pane's")


func test_they_come_and_go_with_him() -> void:
	var glass := Mats.get_mat("glass")
	var merged := Mats.vc_variant(glass)
	GlassSheen.show(true)
	for m: ShaderMaterial in [glass, merged]:
		var painted := m.next_pass as ShaderMaterial
		check(painted != null and painted.shader == Mats.pane_shader(), "the painted room, merged or not")
		check(painted.next_pass != null and painted.next_pass.render_priority > painted.render_priority, "then the glass over it")
	eq(Mats.get_mat("brick").next_pass, null, "and nothing else")
	GlassSheen.show(false)
	check(glass.next_pass == null and merged.next_pass == null, "gone when he's away from houses")


func test_no_glass_where_a_pane_has_gone() -> void:
	eq(GlassSheen.over(Mats.get_mat("glass_open")).next_pass, null, "only its room fades")


func test_both_fade_over_the_same_ground() -> void:
	check("smoothstep(5.0, 11.0" in Mats.pane_shader().code and "smoothstep(5.0, 11.0" in GlassSheen.SHADER, "one goes as the other comes")
	check(LightProbes.ROOMS_NEAR > 11.0, "and it starts whole")


func test_a_curtain_hangs_behind_the_bars() -> void:
	var box := BuildingFurnishings.drape_shape(Vector2(0.3, 1.0)).get_aabb()
	check(box.end.z + 0.0155 < 0.025 and box.position.z + 0.0155 > 0.006, "between them and the glass (%s)" % box)
