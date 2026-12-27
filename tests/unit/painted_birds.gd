extends UnitTest
## PaintedBirds: the modelled birds drawn close to. Each must load, face the
## way it flies (-z), stand on its feet and stay about as light as the ones
## put together in code, with a picture for every species it's drawn as.


func test_birds_stand_face_forward_and_stay_light() -> void:
	# [kind, longest it may be, most triangles]
	for want: Array in [[Wildlife.SONG, 0.25, 400], [Wildlife.DUCK, 0.6, 850], [Wildlife.PERCH_M, 0.9, 700]]:
		var last := INF
		for lv in 2:
			var got := PaintedBirds.of(want[0], lv, Shader.new())
			var a := (got[0] as Mesh).surface_get_arrays(0)
			var box := (got[0] as Mesh).get_aabb()
			check(box.size.z < want[1] and box.position.z < 0.0, "kind %d: %s" % [want[0], box])
			check(box.position.y > -0.05 and box.position.y < 0.03, "kind %d: its feet at %.3f" % [want[0], box.position.y])
			if a.is_empty():
				continue  # (no triangles to read back without a renderer)
			var count := (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			check(count <= want[2] and count < last, "kind %d level %d: %d triangles" % [want[0], lv, count])
			last = count
	eq(PaintedBirds.of(Wildlife.BIG, 0, Shader.new()), [], "a crow is still put together in code")
	eq(PaintedBirds.of(Wildlife.DUCK, 2, Shader.new()), [], "and so is a duck far off")


func test_every_species_has_a_picture() -> void:
	for want: Array in [["songbirds", PaintedBirds.SMALL_SKINS], ["ducks", PaintedBirds.DUCK_SKINS], ["eagle_perched", PaintedBirds.EAGLE_SKINS]]:
		var strip := load(PaintedBirds.FOLDER + str(want[0]) + ".jpg") as TextureLayered
		check(strip != null and strip.get_layers() == (want[1] as Dictionary).size(), "%s: a picture each" % want[0])
