extends UnitTest
## The native discs (LandformReserve) must grade the same ground as
## Landform's own, to the bit: the reserve under the hills and the calm of
## the level ground round water and settlements.


func _reserved(native: bool) -> Landform:
	if native:
		OS.unset_environment("FL_GD_RESERVE")
	else:
		OS.set_environment("FL_GD_RESERVE", "1")
	var land := Landform.new(1024)
	land.reserve.resize(land.n * land.n)
	land.reserve.fill(1.0)
	land.calm.resize(land.n * land.n)
	land.calm.fill(1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	# a winding road and a river (chains of discs), ponds and settlements, some
	# off the edge of the map
	var road := PackedVector3Array()
	var river := PackedVector3Array()
	for i in 12:
		road.append(Vector3(rng.randf_range(-560.0, 560.0), 0.0, -560.0 + i * 100.0))
		river.append(Vector3(-560.0 + i * 100.0, 0.0, rng.randf_range(-300.0, 300.0)))
	land._note_path(road, 15.0, 110.0)
	land._note_path(river, 31.7, 125.0, 125.0)
	for i in 6:
		land._note_disc(Vector3(rng.randf_range(-500.0, 500.0), 0.0, rng.randf_range(-500.0, 500.0)), rng.randf_range(20.0, 90.0), 45.0, 110.0)
	land._reserve_noted()
	OS.unset_environment("FL_GD_RESERVE")
	return land


func test_the_native_discs_grade_the_same_ground_as_the_scripts() -> void:
	if not ClassDB.class_exists("LandformReserve"):
		print("LANDFORM_RESERVE_TEST skipped: no native extension")
		return
	var gd := _reserved(false)
	var native := _reserved(true)
	var graded := 0
	for i in gd.reserve.size():
		if gd.reserve[i] < 1.0:
			graded += 1
	print("LANDFORM_RESERVE cells graded=%d of %d" % [graded, gd.reserve.size()])
	check(graded > 1000, "The test discs must grade a good part of the ground")
	check(native.reserve == gd.reserve, "Native reserve must match the script's")
	check(native.calm == gd.calm, "Native calm must match the script's")
