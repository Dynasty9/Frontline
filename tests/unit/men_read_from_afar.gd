extends UnitTest
## Men read from the command height: drawn larger the further off the camera
## is (Soldier.view_grow), and their colours lifted from afar (Mats.MAN_LIFT_GLSL)
## on a man's materials only, never a vehicle's or the scenery's.


func test_men_grow_with_distance_and_not_up_close() -> void:
	eq(Soldier.view_grow(0.0), 1.0, "at arm's length")
	eq(Soldier.view_grow(Soldier.VIEW_GROW_NEAR), 1.0, "up to the near distance")
	near(Soldier.view_grow(Soldier.VIEW_GROW_FAR), Soldier.VIEW_GROW, 0.0001, "at the command height")
	near(Soldier.view_grow(500.0), Soldier.VIEW_GROW, 0.0001, "no larger beyond it")
	var mid := Soldier.view_grow((Soldier.VIEW_GROW_NEAR + Soldier.VIEW_GROW_FAR) * 0.5)
	check(mid > 1.0 and mid < Soldier.VIEW_GROW, "growing in between (%.3f)" % mid)
	# a 1.8 m man stays under a storey's ceiling
	check(1.8 * Soldier.VIEW_GROW < 2.6, "a man drawn %.2f m tall" % (1.8 * Soldier.VIEW_GROW))


func test_a_soldiers_materials_are_a_mans() -> void:
	var model := SoldierModel.new()
	add_child(model)
	model.build("mg_gunner", 0, 11)
	check(not Mats.for_man, "building a soldier leaves Mats.for_man as it was")
	var men := 0
	var others := 0
	var surface := Mats.shader()
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var b := Mats.base_of(mi.get_active_material(si)) as ShaderMaterial
			if b == null or b.shader != surface:
				continue
			if Mats.is_man(b):
				men += 1
			else:
				others += 1
	check(men > 0, "a soldier has men's surfaces")
	eq(others, 0, "a soldier's surfaces that aren't a man's")


func test_vehicles_and_scenery_keep_their_own_colours() -> void:
	var k := VehicleModels.build("tank", 0, 7, false, false)
	for n in k.root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			check(not Mats.is_man(mi.get_active_material(si)), "a tank's surface is lifted as a man's")
	k.root.free()
	check(not Mats.is_man(Mats.get_mat("concrete")), "the scenery's concrete is lifted")
	check(not Mats.is_man(Mats.distant_material()), "the scenery's distant material is lifted")
	check(Mats.is_man(Mats.distant_man_material()), "the men's distant poses are lifted")


func test_the_shaders_drawn_only_on_men_carry_the_lift() -> void:
	for src: String in [LightProbes.SKIN_SHADER, LightProbes.FLAT_SHADER, Camo.SWAT_SHADER]:
		var code := Mats.man_shader(src)
		check("uniform float man_lift = 1.000" in code and "m_far" in code, "a man's own shader lacks the lift")
	check("m_far" in Mats.shader().code, "the surface shader lacks the lift")
