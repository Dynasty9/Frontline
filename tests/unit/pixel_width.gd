extends UnitTest
## Thin things drawn no thinner than a pixel or so (tracers, sparks, rain,
## snow, a parachute's lines): how wide a pixel is at some depth comes from the
## projection's height, which Vulkan holds upside down, as a negative number.
## Taken as it stands, a pixel comes out less than nothing wide, the least
## width never applies, and the thing breaks into dots.


func test_a_pixels_width_never_comes_out_negative() -> void:
	var found := 0
	var dirs: Array[String] = ["res://scripts"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for d in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(d))
		for f in DirAccess.get_files_at(dir):
			if not f.get_extension() in ["gd", "gdshader", "gdshaderinc"]:
				continue
			var text := FileAccess.get_file_as_string(dir.path_join(f))
			var all := text.count("PROJECTION_MATRIX[1][1]") - text.count("INV_PROJECTION_MATRIX[1][1]")
			found += all
			eq(text.count("abs(PROJECTION_MATRIX[1][1])"), all, "%s takes the projection's height without its sign" % f)
	check(found >= 6, "the shaders that do it were read (%d)" % found)
