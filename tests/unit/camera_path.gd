extends UnitTest

## A footage camera move passes through every key, holds the ends, and keeps
## moving through a key between them instead of stopping on it.
func test_camera_path_flies_through_its_keys() -> void:
	var p := CameraPath.parse("0,0,0,10,-20,0;4,8,0,20,-30,1;8,8,8,30,-40,2")
	check(p != null, "the path reads")
	near(p.sample(-1.0)[0], 0.0, 0.001, "before the first key it holds the first pose")
	near(p.sample(4.0)[0], 8.0, 0.001, "x at the middle key")
	near(p.sample(4.0)[2], 20.0, 0.001, "zoom at the middle key")
	near(p.sample(99.0)[1], 8.0, 0.001, "after the last key it holds the last pose")
	# (eases out of the first key: barely moved a tenth of a second in)
	check(p.sample(0.1)[0] < 0.05, "eases out of the first key")
	# (the zoom is still growing through the middle key)
	check(p.sample(4.1)[2] - p.sample(3.9)[2] > 0.2, "keeps moving through the middle key")
	check(CameraPath.parse("1,2,3") == null, "a key short of fields doesn't read")
