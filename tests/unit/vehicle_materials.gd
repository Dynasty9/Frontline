extends UnitTest
## Audit the actual baked roster, including both palettes, wrecks and parked cars.
var surfaces := 0
var canopies := 0
var maps := {}

func test_all_vehicle_models_use_shared_local_space_surface_maps() -> void:
	for profile: Dictionary in VehicleMaterials.PROFILES.values():
		assert(profile.has("surface_finish"))
		if profile.has("map"):
			var normal := load("res://assets/vehicles/surfaces/%s_normal.png" % profile.map) as Texture2D
			assert(normal != null and normal.get_size() == Vector2(512, 512))
			assert(normal.get_image().has_mipmaps(), "Normal maps must filter at gameplay distance")
	var keys: Array = Defs.VEHICLES.keys()
	for list in [VehicleModels.family_keys(), VmCore.KEYS, VmGunship.KEYS, VmAttack.KEYS, VmFighter.KEYS]:
		for key: String in list:
			if key not in keys:
				keys.append(key)
	for team in 2:
		for kind: String in keys:
			var model := VehicleModels.build(kind, team, 3)
			_audit(model.root, false)
			model.root.free()
	for kind in ["tank", "heli", "patrol_ship", "blackwasp"]:
		var wreck := VehicleModels.build(kind, 0, 3, true)
		_audit(wreck.root, true)
		wreck.root.free()
	for variant in 5:
		var car := VehicleModels.build_car(variant, Color(0.36, 0.16, 0.12))
		_audit(car.root, false)
		car.root.free()
	# A non-finite hood vertex destroys texture projection and its normal.
	var hood: ArrayMesh = VehicleModels._cache["boat_pwc_hood"]
	var hood_arrays := MeshArrays.of(hood, 0)
	for attribute in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		for vector: Vector3 in hood_arrays[attribute]:
			assert(vector.is_finite(), "Water scooter hood must have finite vertices and normals")
	# The environment still owns its original presets, and opaque glass must
	# reflect as a dielectric rather than turning into dark chrome.
	assert(Mats.get_mat("paint").get_shader_parameter("vehicle_surface") != true)
	var armor := Mats.get_mat(VehicleMaterials.key("abrams_sand", "armor"))
	assert(armor.get_shader_parameter("armour_field") != null and armor.get_shader_parameter("worn_armour") == true)
	for base in ["camo_tank", "camo_tank_rebel"]:
		var plate := VehicleMaterials.preset(VehicleMaterials.key(base, "armor"))
		var casting := VehicleMaterials.preset(VehicleMaterials.key("cast_" + base, "armor"))
		assert(casting.col_a == plate.col_a and casting.surface_normal_strength > plate.surface_normal_strength)
	var glass := Mats.get_mat(VehicleMaterials.key("glass", "armor"))
	assert(glass.get_shader_parameter("metal") == 0.0)
	assert(glass.get_shader_parameter("bump") == 0.0)
	assert(Mats.get_mat(VehicleMaterials.key("wood", "armor")).get_shader_parameter("pattern") == MaterialPresets.WOOD, "Photographed town timber must not replace the vehicle's local wood grain")
	assert(maps.size() == 8, "All eight shared maps should be used by the roster")
	# Transparent cab glazing must not enter the opaque chassis bake. Each
	# window has a matching distant fallback, and wrecks have no intact panes.
	for family in [VmNato.KEYS, VmIndep.KEYS, VmCsat.KEYS, VmCiv.KEYS]:
		for kind: String in family:
			if not (kind.begins_with("hemtt") or kind.begins_with("zamak") or kind.begins_with("tempest") or kind.begins_with("offroad") or kind.begins_with("hatchback") or kind == "suv"):
				continue
			for wreck in [false, true]:
				var model := VehicleModels.build(kind, 0, 3, wreck)
				var near_panes := 0
				var far_panes := 0
				var faces := 0  # (a whole cab's panes may come as one sheet)
				for child in model.root.get_children():
					if child is MeshInstance3D and child.material_override in [VehicleCab.glass_near, VehicleCab.glass_far]:
						var mat := child.material_override as StandardMaterial3D
						if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
							assert(child.visibility_range_end == 100.0)
							near_panes += 1
							faces += (child as MeshInstance3D).mesh.get_faces().size() / 3
						else:
							assert(child.visibility_range_begin == 100.0)
							far_panes += 1
				assert(near_panes == far_panes, kind + " has mismatched glass LODs")
				assert(near_panes == 0 if wreck else faces >= 8, kind + " has missing glazing or intact wreck windows")
				assert(model.wheels.size() >= 4)
				model.root.free()
	assert(canopies == 2, "Both Black Wasp paints keep their glass through the mesh bake")
	# Mud is measured from the ground the vehicle stands on, so a part baked on
	# a pivot of its own (a turret, a wheel) carries how high that pivot sits in
	# its vertex colours' alpha; the hull, at the root, carries none.
	var tank := VehicleModels.build("tank", 0, 3)
	assert(_lowest_alpha(tank.root, false) == 1.0, "The hull must not carry a lift")
	assert(_lowest_alpha(tank.turret, true) < 0.99, "The turret's meshes must carry how high its ring sits")
	assert(_lowest_alpha(tank.wheels[0], true) < 1.0, "A wheel's meshes must carry how high its axle sits")
	tank.root.free()

## The lowest vertex-colour alpha of the opaque meshes directly under `node`
## (or under it at any depth), 1.0 when none carries colours.
func _lowest_alpha(node: Node, deep: bool) -> float:
	var lowest := 1.0
	for child in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is ArrayMesh:
			var mesh := (child as MeshInstance3D).mesh as ArrayMesh
			for s in mesh.get_surface_count():
				var colors = mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
				if colors is PackedColorArray:
					for c: Color in colors:
						lowest = minf(lowest, c.a)
		if deep:
			lowest = minf(lowest, _lowest_alpha(child, true))
	return lowest


func _audit(node: Node, wreck: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var material := mi.get_active_material(i) as ShaderMaterial
				if material and material.shader == VmFighter.CANOPY_SHADER:
					assert(not wreck, "A burnt cockpit must lose its transparent glass")
					canopies += 1
				# Rotor blur, lights and the one-surface distance LOD have their
				# own shaders; all physical surfaces must use the shared library.
				if material == null or material.shader != Mats.shader():
					continue
				surfaces += 1
				assert(material.get_shader_parameter("vehicle_surface") == true)
				assert(material.get_shader_parameter("local_space") == true)
				var texture: Texture2D = material.get_shader_parameter("surface_map")
				assert(texture != null and texture.get_width() == 512)
				if not maps.has(texture.resource_path):
					assert(texture.get_image().has_mipmaps(), "Detail maps need mipmaps at RTS distances")
				maps[texture.resource_path] = true
				var wear: Variant = material.get_shader_parameter("surface_paint_wear")
				if wear != null and float(wear) > 0:
					var arrays := MeshArrays.of(mi.mesh, i)
					assert(arrays[Mesh.ARRAY_TEX_UV] != null, "Baking must preserve body-piece edge coordinates")
					assert(arrays[Mesh.ARRAY_TEX_UV].size() == arrays[Mesh.ARRAY_VERTEX].size())
				if wreck:
					assert(material.get_shader_parameter("rough") > 0.9)
	for child in node.get_children():
		_audit(child, wreck)


## A wreck's or parked car's model is a copy of a stocked one, built part by part
## (Mats.copy_tree): every part, where it sits, what it's drawn with and its
## per-object shader values must come across, in the same order (the turret,
## gun and rotor are found again by their place among their siblings).
func test_copied_models_keep_their_parts_and_values() -> void:
	var root := Node3D.new()
	var hull := Node3D.new()
	hull.position = Vector3(0, 1, 0)
	hull.set_meta(&"part", "hull")
	root.add_child(hull)
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.material_override = Mats.get_mat("concrete")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 300.0
	mi.rotation = Vector3(0, 0.5, 0)
	hull.add_child(mi)
	Mats.set_inst(mi, &"tint", Color(0.4, 0.5, 0.3))
	var hidden := Node3D.new()
	hidden.visible = false
	root.add_child(hidden)
	var copy := Mats.copy_tree(root)
	assert(copy.get_child_count() == 2 and not (copy.get_child(1) as Node3D).visible)
	var h := copy.get_child(0) as Node3D
	assert(h.position == hull.position and h.get_meta(&"part") == "hull")
	var m := h.get_child(0) as MeshInstance3D
	assert(m.mesh == mi.mesh and m.material_override == mi.material_override and m.transform == mi.transform)
	assert(m.cast_shadow == mi.cast_shadow and m.visibility_range_end == 300.0)
	assert(Mats.get_inst(m, &"tint") == Color(0.4, 0.5, 0.3), "Per-object values come across")
	root.free()
	copy.free()
