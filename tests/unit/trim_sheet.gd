extends UnitTest
## The trim sheet: its strips where the tool that draws it puts them, and
## parts laid with it keeping to their strip, unstretched and facing out.


func test_strips_match_the_baked_sheet() -> void:
	var source := FileAccess.get_file_as_string("res://tools/bake_trim_sheet.py")
	var gutter := int(_first(source, "(?m)^GUTTER = (\\d+)"))
	var at := 0
	var found := 0
	for line in RegEx.create_from_string("(?m)^    \\(\"(\\w+)\", (\\d+)\\),").search_all(source):
		var high := int(line.get_string(2))
		eq(TrimSheet.STRIPS.get(line.get_string(1)), Vector2(at + gutter, high), "strip " + line.get_string(1))
		at += high + gutter * 2
		found += 1
	eq(found, TrimSheet.STRIPS.size(), "every strip is drawn")
	check(at <= int(TrimSheet.SHEET.y), "the strips fit the sheet")
	var picture := Pictures.of("res://assets/town/trim_sheet_color.jpg")
	eq(picture.get_size(), TrimSheet.SHEET, "the sheet's size")


func _first(text: String, pattern: String) -> String:
	return RegEx.create_from_string(pattern).search(text).get_string(1)


func test_boards_keep_to_their_strips() -> void:
	for size: Vector3 in [Vector3(1.5, 0.18, 0.03), Vector3(0.07, 1.9, 0.07), Vector3(2.3, 0.14, 0.6)]:
		_check_faces(TrimSheet.board_mesh(size, "lintel", "lintel"), "lintel", "a board %s" % size)


func test_a_slab_edge_runs_round_it() -> void:
	var rim := BuildingPillbox.octagon(3.0, 0.4)
	_check_faces(TrimSheet.band_mesh("test", 2.0, rim, 2.4, rim, "edge"), "edge", "a slab's edge")


func _check_faces(mesh: ArrayMesh, strip: String, what: String) -> void:
	var arrays := MeshArrays.of(mesh, 0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	eq(uv.size(), v.size(), what + " has a place on the sheet for every corner")
	var row: Vector2 = TrimSheet.STRIPS[strip]
	var middle := mesh.get_aabb().get_center()
	for i in range(0, v.size(), 3):
		var across := (v[i + 1] - v[i]).cross(v[i + 2] - v[i])
		check(across.dot(n[i]) < 0.0, what + " is wound to face out")
		check((v[i] - middle).dot(n[i]) > 0.0, what + " faces out")
		var a := (uv[i + 1] - uv[i]) * TrimSheet.SHEET
		var b := (uv[i + 2] - uv[i]) * TrimSheet.SHEET
		# (as much picture along the strip as across it: the bolts stay round)
		var ratio := a.length() / (v[i + 1] - v[i]).length() / (b.length() / (v[i + 2] - v[i]).length())
		check(absf(ratio - 1.0) < 0.02, what + " isn't stretched (%.3f)" % ratio)
		for j in 3:
			var y := uv[i + j].y * TrimSheet.SHEET.y
			check(y >= row.x and y <= row.x + row.y, what + " keeps to its strip")
