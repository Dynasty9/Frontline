extends UnitTest
## BakedParts: the small arms kept as triangles on disk. Each must load whole,
## stay light, lie in gun space where the soldier's hands and the muzzle flash
## expect it, and be wound and lit from outside.

## Each gun: its file, what it's made of, where its muzzle is (z), its longest.
const GUNS := {
	"m4": [["furniture", "metal"], -0.525], "m4_short": [["metal"], -0.405], "akm": [["metal", "wood"], -0.557],
	"m249": [["metal", "pouch"], -0.63], "pkm": [["metal", "pouch", "wood"], -0.791], "m240": [["metal"], -0.85],
	"m2010": [["chassis", "metal"], -0.855], "svd": [["metal", "wood"], -0.88],
	"m110": [["metal"], -0.756],
	"rpg7": [["metal", "round", "wood"], -0.761], "at4": [["metal", "tube"], -0.5],
}
const MOST := 1300  # triangles in one gun


func test_every_gun_loads_and_lies_where_it_is_held() -> void:
	for gun: String in GUNS:
		var parts := BakedParts.of(SoldierModel.ARMS + gun + ".res")
		var made_of := parts.keys()
		made_of.sort()
		eq(made_of, GUNS[gun][0], "%s: what it's made of" % gun)
		var count := 0
		var front := INF
		for stuff: String in parts:
			var arrays: Array = (parts[stuff] as Mesh).get_meta(&"src")
			count += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			for v in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				front = minf(front, v.z)
		check(count > 300 and count <= MOST, "%s: %d triangles" % [gun, count])
		near(front, GUNS[gun][1], 0.005, "%s: its muzzle" % gun)


func test_lighter_versions_only_get_lighter() -> void:
	for gun: String in GUNS:
		var parts := BakedParts.of(SoldierModel.ARMS + gun + ".res")
		for stuff: String in parts:
			var mesh: Mesh = parts[stuff]
			var last := ((mesh.get_meta(&"src") as Array)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			for lod: Array in (mesh.get_meta(&"lod_chain") as Dictionary)[0]:
				var size := (lod[1] as PackedInt32Array).size()
				check(size < last and float(lod[0]) > 0.0, "%s %s: %d corners after %d" % [gun, stuff, size, last])
				last = size


func test_faces_are_wound_with_their_normals() -> void:
	for gun: String in GUNS:
		var parts := BakedParts.of(SoldierModel.ARMS + gun + ".res")
		var wrong := 0
		for stuff: String in parts:
			var a: Array = (parts[stuff] as Mesh).get_meta(&"src")
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var i: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for t in range(0, i.size(), 3):
				var face := (v[i[t + 1]] - v[i[t]]).cross(v[i[t + 2]] - v[i[t]]).normalized()
				if face.dot(n[i[t]]) > 0.1:
					wrong += 1
		eq(wrong, 0, "%s: faces lit from inside" % gun)


func test_clutter_stands_on_the_ground_and_stays_light() -> void:
	for file in DirAccess.get_files_at("res://assets/clutter"):
		if not file.ends_with(".res"):
			continue
		var parts := BakedParts.of("res://assets/clutter/" + file)
		check(not parts.is_empty(), "%s: loads" % file)
		var count := 0
		var low := INF
		for stuff: String in parts:
			var arrays: Array = (parts[stuff] as Mesh).get_meta(&"src")
			count += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			for v in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				low = minf(low, v.y)
		check(count <= 600, "%s: %d triangles" % [file, count])
		check(low > -0.001 and low < 0.6, "%s: stands at %.3f" % [file, low])
