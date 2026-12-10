extends UnitTest
## Decor's paving boxes are made on the CPU (Decor.box_grid) instead of read
## back from a BoxMesh: the same points, normals, tangents, UVs and indices.
func test_box_grid_matches_godots_box_mesh() -> void:
	var decor: GDScript = load("res://scripts/game/structures/decor.gd")
	for size: Vector3 in [Vector3(1, 0.15, 1), Vector3(3.7, 0.2, 11.3), Vector3(0.3, 0.12, 25.0)]:
		for sw: int in [0, 2, 5]:
			for sd: int in [0, 3, 12]:
				var box := BoxMesh.new()
				box.size = size
				box.subdivide_width = sw
				box.subdivide_depth = sd
				var want := box.get_mesh_arrays()
				var got: Array = decor.box_grid(size, sw, sd)
				for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TANGENT, Mesh.ARRAY_INDEX]:
					var a: Variant = want[k]
					var b: Variant = got[k]
					assert(a.size() == b.size(), "array %d of %s %d %d: %d against %d" % [k, size, sw, sd, a.size(), b.size()])
					for i: int in a.size():
						var off := 0.0
						if a[i] is Vector3 or a[i] is Vector2:
							off = (a[i] - b[i]).length()
						else:
							off = absf(float(a[i]) - float(b[i]))
						assert(off < 1e-4, "array %d of %s %d %d differs at %d: %s against %s" % [k, size, sw, sd, i, a[i], b[i]])
