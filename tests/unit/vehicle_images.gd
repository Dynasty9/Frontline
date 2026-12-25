extends UnitTest
## The images the vehicles' finishes draw with (rust, char, paint wear) are
## read on the loader's threads while a battle loads (VehicleMaterials.read_ahead):
## the first tank or hulk to come into view, read in its frame, was 60 ms of it.


func before_each() -> void:
	VehicleMaterials.forget_images()


func after_each() -> void:
	VehicleMaterials.forget_images()


func test_every_finishs_images_are_listed_and_there() -> void:
	var files := VehicleMaterials.image_files()
	for path: String in files:
		check(ResourceLoader.exists(path), "A finish's image must exist: %s" % path)
	for finish: String in VehicleMaterials.PROFILES:
		var map_name: String = VehicleMaterials.PROFILES[finish].get("map", "coating")
		for file: String in [map_name, map_name + "_normal"]:
			check(VehicleMaterials.surface_file(file) in files, "%s's image must be read ahead: %s" % [finish, file])


func test_a_vehicles_materials_read_no_file_once_read_ahead() -> void:
	VehicleMaterials.read_ahead()
	var frames := 0
	while not VehicleMaterials.take_read() and frames < 6000:
		await get_tree().process_frame
		frames += 1
	eq(VehicleMaterials._images.size(), VehicleMaterials.image_files().size(), "images held once read")
	for kind: String in ["abrams_olive", "abrams_sand", "abrams_scorched", "burnt", "camo_ru", "rubber", "nonslip", "tread", "rust_steel", "canvas", "gunmetal_w", "paint"]:
		_make_anew(VehicleMaterials.key(kind, "armor"))
	eq(VehicleMaterials.late_reads, 0, "images read as a vehicle's materials were made")


## A battle that wants a vehicle before the reading is done has its images all
## the same (it waits for them, or reads them itself).
func test_a_vehicle_wanted_early_still_gets_its_images() -> void:
	var cold := _make_anew("vehicle/armor/abrams_scorched")
	eq(VehicleMaterials.late_reads, 4, "images read there and then, with none read ahead")
	VehicleMaterials.forget_images()
	VehicleMaterials.read_ahead()
	var early := _make_anew("vehicle/armor/abrams_scorched")
	eq(VehicleMaterials.late_reads, 0, "images read there and then, with the reading under way")
	for image: String in ["wear_tex", "armour_field", "surface_map", "surface_normal_map"]:
		var a := cold.get_shader_parameter(image) as Texture2D
		var b := early.get_shader_parameter(image) as Texture2D
		check(a != null and b != null and a.resource_path == b.resource_path, "%s is the same image either way" % image)


## The material made afresh, the one every model shares put back afterwards.
func _make_anew(key: String) -> ShaderMaterial:
	var shared: Variant = Mats._cache.get(key)
	var preset: Variant = VehicleMaterials._presets.get(key)
	Mats._cache.erase(key)
	VehicleMaterials._presets.erase(key)
	var made := Mats.get_mat(key)
	if shared != null:
		Mats._cache[key] = shared
	if preset != null:
		VehicleMaterials._presets[key] = preset
	return made
