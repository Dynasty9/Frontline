extends UnitTest
## A double-pin track's shoe (the Abrams' and Bradley's) has lighter versions
## that come in at the distances a battle is watched from (track_belt.gd's
## _with_plain_levels), and each stays as near the full shoe as it says.

const RifleLevels := preload("res://tests/unit/rifle_levels.gd")
## What the renderer allows a level to be off by, 40 m from the camera at High
## (2 pixels, 48 degrees, 2560x1440).
const ALLOWED_AT_40_M := 0.049


func test_a_shoe_has_lighter_versions_true_to_it() -> void:
	for kind: String in ["tank", "ifv"]:
		var model := VehicleModels.build(kind, 0, 2)
		var belt: MultiMeshInstance3D = model.belts[0]
		var shoe := belt.multimesh.mesh as ArrayMesh
		var arrays := shoe.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var last := full.size()
		var at_40_m := full.size()
		for level: Array in MergeLods.engine_lods(shoe, 0):
			var said: float = level[0]
			var tris: PackedInt32Array = level[1]
			check(tris.size() < last, kind + ": each version is lighter than the one before")
			last = tris.size()
			if said <= ALLOWED_AT_40_M:
				at_40_m = tris.size()
			var boxes: Array[AABB] = []
			for t in range(0, tris.size(), 3):
				boxes.append(AABB(v[tris[t]], Vector3.ZERO).expand(v[tris[t + 1]]).expand(v[tris[t + 2]]))
			var worst := 0.0
			for index in full:
				worst = maxf(worst, RifleLevels._stray(v[index], v, tris, boxes, said * 2.0))
			check(worst <= said, "%s: a version said to be %.4f m off is %.4f" % [kind, said, worst])
		check(at_40_m * 5 < full.size(), "%s: under a fifth of its triangles at 40 m (%d of %d)" % [kind, at_40_m / 3, full.size() / 3])
		model.root.free()
