extends UnitTest
## Men read from the command height: drawn larger the further off the camera
## is (Soldier.view_grow), their colours lifted from afar (Mats.MAN_LIFT_GLSL)
## on a man's materials only, never a vehicle's or the scenery's, and each side's
## men keyed in its own colour (Mats.MAN_KEYS).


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
	check(not Mats.is_man(DistantMeshes.distant_material()), "the scenery's distant material is lifted")
	check(Mats.is_man(DistantMeshes.distant_man_material()), "the men's distant poses are lifted")


func test_the_shaders_drawn_only_on_men_carry_the_lift() -> void:
	for src: String in [LightProbes.SKIN_SHADER, LightProbes.FLAT_SHADER, Camo.SWAT_SHADER]:
		var code := Mats.man_shader(src)
		check("uniform float man_lift = 1.000" in code and "m_far" in code, "a man's own shader lacks the lift")
	check("m_far" in Mats.shader().code, "the surface shader lacks the lift")


func test_each_side_has_its_own_key_colour() -> void:
	var coalition := Mats.man_key(0)
	var rebels := Mats.man_key(1)
	check(coalition.x >= 0.0 and rebels.x >= 0.0, "both sides carry a key")
	check(coalition.z > coalition.x, "the Coalition's key is cool")
	check(rebels.x > rebels.z, "the Rebels' key is warm")
	check(Mats.man_key(-1).x < 0.0, "a man of no side carries none")
	var key0: Variant = DistantMeshes.distant_man_material(0).get_shader_parameter(&"man_key")
	var key1: Variant = DistantMeshes.distant_man_material(1).get_shader_parameter(&"man_key")
	check(key0 != key1, "the sides' distant poses are keyed apart")


func test_a_soldier_wears_his_sides_key() -> void:
	for team in 2:
		var model := SoldierModel.new()
		add_child(model)
		model.build("mg_gunner", team, 11)
		eq(Mats.for_team, -1, "building a soldier leaves Mats.for_team as it was")
		var keyed := 0
		var surface := Mats.shader()
		for n in model.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var b := Mats.base_of(mi.get_active_material(si)) as ShaderMaterial
				if b != null and b.shader == surface and Mats.is_man(b):
					var key: Variant = b.get_shader_parameter(&"man_key")
					check(key is Vector3 and key == Mats.man_key(team), "a man's surface (%s) not in his side's key" % b.resource_name)
					keyed += 1
		check(keyed > 0, "side %d's man has keyed surfaces" % team)
		model.free()


func test_the_key_is_in_every_mans_shader() -> void:
	for src: String in [LightProbes.SKIN_SHADER, LightProbes.FLAT_SHADER, Camo.SWAT_SHADER]:
		check("man_key" in Mats.man_shader(src), "a man's own shader lacks the key")
	check("man_key" in Mats.shader().code, "the surface shader lacks the key")

func test_a_film_leaves_the_sides_marks_off() -> void:
	check(ProjectSettings.has_setting("shader_globals/unit_marks"), "unit_marks is a registered shader global")
	check("* unit_marks" in Mats.shader().code, "the lift and the key go with it")
