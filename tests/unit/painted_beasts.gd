extends UnitTest
## PaintedBeasts: the modelled animals. Each must load at every level of
## detail, face the way it goes (-z), stand on its feet or swim about its
## middle, stay light, and carry joints its shader can read.

## [longest it may be, most triangles near to, whether it stands on its feet]
const WANT := {"deer": [1.7, 2900, true], "coyote": [1.4, 2100, true], "bear": [1.8, 2300, true], "dog": [1.3, 1900, true], "cat": [1.4, 1900, true],
	"hare": [0.6, 950, true], "rat": [0.5, 750, true], "fish": [0.36, 900, false], "dolphin": [2.4, 1250, false]}


func test_animals_stand_face_forward_and_stay_light() -> void:
	for animal: String in WANT:
		var want: Array = WANT[animal]
		var last := INF
		for lv in Wildlife.LEVELS:
			var mesh := PaintedBeasts.named(animal, lv)[0] as Mesh
			var box := mesh.get_aabb()
			check(box.size.z < want[0] and box.size.z > box.size.x, "%s: %s" % [animal, box])
			check(absf(box.position.y) < 0.03 if want[2] else box.has_point(Vector3.ZERO), "%s: its feet at %.3f" % [animal, box.position.y])
			var level: Dictionary = (load(PaintedBeasts.FOLDER + animal + ".res") as Resource).get_meta(&"levels")[lv]
			var count := (level["i"] as PackedInt32Array).size() / 3
			check(count <= want[1] and count < last * 0.5, "%s level %d: %d triangles" % [animal, lv, count])
			last = count


func test_every_walker_has_four_legs_a_neck_and_the_head_in_front() -> void:
	for animal: String in WANT:
		var baked := load(PaintedBeasts.FOLDER + animal + ".res") as Resource
		var joints: Dictionary = baked.get_meta(&"joints")
		if not joints.has("hips"):
			check(joints.has("wave") and joints.has("rough"), "%s knows how it sways and shines" % animal)
			continue
		var hips: Vector4 = joints["hips"]
		check(hips.y < 0.0 and hips.w > 0.0 and (joints["neck"] as Vector2).y < 0.0, "%s: head to -z" % animal)
		for lv in Wildlife.LEVELS:
			var level: Dictionary = baked.get_meta(&"levels")[lv]
			var at: PackedVector3Array = level["v"]
			var told: PackedVector2Array = level["joints"]
			var feet := [0, 0, 0, 0]
			for i in at.size():
				var part := fposmod(told[i].x, 1.0)
				check(told[i].x < 4.0 and part > 0.05 and part < 0.95 or told[i].y > 2.5, "%s: a corner between two legs (%s)" % [animal, told[i]])
				if at[i].y < 0.05:
					# (left is -x)
					var leg := int(told[i].x)
					feet[leg] += 1
					check(part > 0.85 and (leg % 2 == 1) == (at[i].x > 0.0) and (leg >= 2) == (at[i].z > 0.0), "%s: foot %s goes with leg %d" % [animal, at[i], leg])
			check(feet.min() > 0, "%s level %d: corners in each foot %s" % [animal, lv, feet])


func test_only_the_animals_that_are_modelled() -> void:
	eq(PaintedBeasts.of(Wildlife.CRAB, 0), [], "a crab is still put together in code")
	eq(PaintedBeasts.of(Wildlife.SONG, 0), [], "and birds are PaintedBirds'")
