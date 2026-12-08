extends UnitTest
## Only paving cuts itself away over a crater or trench: the shared surface
## shader everything else draws with never discards, so walls, vehicles and
## props keep Godot's depth-only draw for the depth pass and the shadow maps.


func test_only_paving_draws_with_the_shader_that_cuts_holes() -> void:
	var plain: Shader = Mats.shader()
	var cut: Shader = Mats.cut_shader()
	assert(plain != cut, "paving and the rest share one shader")
	assert(cut.code.begins_with("#define CRATER_CUT"), "the paving's shader isn't built to cut")
	assert(not plain.code.contains("#define CRATER_CUT"), "the shared shader is built to cut")
	assert(Mats.SURFACE_SHADER.contains("#ifdef CRATER_CUT"), "the crater discard isn't kept to the paving's shader")
	for kind in ["pavement", "curbstone", "asphalt", "oil"]:
		var m := Mats.paving(kind)
		assert(m.get_shader_parameter("crater_cut") == true, "%s paving isn't cut by craters" % kind)
		assert(m.shader.code.contains("#define CRATER_CUT"), "%s paving draws with the shader that can't cut" % kind)
	assert(Mats.get_mat("pavement").shader == plain, "unbaked pavement draws with the cutting shader")
	assert(Mats.is_surface(plain) and Mats.is_surface(cut), "the cutting shader isn't counted as the surface shader")
	# (a merged mesh of paving reads its tint back at the scale it was packed at)
	assert(is_equal_approx(float(Mats.vc_variant(Mats.paving("pavement")).get_shader_parameter("vcolor_k")), Mats.VC_K), "merged paving loses its tint scale")
