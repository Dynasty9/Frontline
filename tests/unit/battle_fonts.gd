extends UnitTest
## The typefaces a battle writes in are found and opened while it loads
## (UiKit.load_faces): one met for the first time in the fighting held up that
## frame while the computer's fonts were searched for it.

## Where a battle's writing is done: the HUD, and the figures over men's heads.
const PLACES := ["res://scripts/ui", "res://scripts/ui/hud", "res://scripts/ui/hud/pilot", "res://scripts/ui/kit", "res://scripts/ui/menu", "res://scripts/ui/stats", "res://scripts/ui/console", "res://scripts/ui/debug", "res://scripts/game/fx", "res://scripts/game/player"]


## Every face asked for by its weight in the scripts of a folder: how to
## ask for it -> who does.
func _faces_asked_for(folder: String) -> Dictionary:
	var out := {}
	var asks := RegEx.create_from_string("UiKit\\.(font|mono|cond)\\((\\d+)")
	var writes := RegEx.create_from_string("UiKit\\.(?:text|text_width|label)\\(.*, ([4-9]00)\\)")
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd"):
			continue
		var code := FileAccess.get_file_as_string(folder.path_join(file))
		for m: RegExMatch in asks.search_all(code):
			out[m.get_string(1) + m.get_string(2)] = file
		for m: RegExMatch in writes.search_all(code):
			out["font" + m.get_string(1)] = file
	return out


func test_no_face_is_left_to_be_found_in_the_fighting() -> void:
	UiKit.load_faces()
	var made := UiKit._fonts.size()
	var asked := 0
	for folder: String in PLACES:
		var faces := _faces_asked_for(folder)
		for face: String in faces:
			asked += 1
			var weight := int(face.right(3))
			match face.left(4):
				"font":
					UiKit.font(weight)
				"mono":
					UiKit.mono(weight)
				"cond":
					# (its spaced cuts are made from this one, and cost nothing)
					UiKit.cond(weight)
			check(UiKit._fonts.size() == made, "%s, which %s writes in, was ready" % [face, faces[face]])
			made = UiKit._fonts.size()
	check(asked >= 8, "the scripts were read: %d faces asked for" % asked)


func test_a_face_keeps_the_look_asked_of_it() -> void:
	var label: SystemFont = UiKit.cond(700, 0)
	check(label.font_weight == 700 and label.font_stretch == 87, "labels are bold and narrow: %d, %d" % [label.font_weight, label.font_stretch])
	check(not label.font_names.is_empty() and label.font_names[0] == "Bahnschrift SemiCondensed", "and in their own face")
	var prose: SystemFont = UiKit.font(600)
	check(prose.font_weight == 600 and prose.font_stretch == 100, "prose keeps its own width: %d, %d" % [prose.font_weight, prose.font_stretch])
	check(prose.hinting == TextServer.HINTING_LIGHT and prose.antialiasing == TextServer.FONT_ANTIALIASING_GRAY, "drawn as before")
