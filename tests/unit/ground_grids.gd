extends UnitTest
## The battlefield's ground is drawn on four grids, finer near the camera
## (Atmosphere._ground_lod). Where a grid's reach ends its vertices slide onto
## the next grid's, as the ground shader's vertex() does: once slid, the finer
## grid's triangles must be exactly the coarser grid's, every one of them once
## and facing the same way, the rest folded flat, or a chunk changing grid
## would jump and neighbouring chunks on different grids would crack apart.


func test_a_finer_grid_slid_fully_is_the_next_grid() -> void:
	var atmo := Atmosphere.new()
	var size := 62.5
	var coarse_cells := 16
	for level in 3:
		var fine: ArrayMesh = atmo._grid_mesh(size, size / (coarse_cells << (3 - level)), -1.0, -1.0, level)
		var next: ArrayMesh = atmo._grid_mesh(size, size / (coarse_cells << (2 - level)), -1.0, -1.0, level + 1)
		var slid := _triangles(fine, true)
		var want := _triangles(next, false)
		assert(slid.size() == want.size(), "level %d slid leaves %d triangles, the next grid has %d" % [level, slid.size(), want.size()])
		for t: String in want:
			assert(slid.has(t), "level %d slid is missing the next grid's triangle %s" % [level, t])
	atmo.free()


## Each triangle that has area, as its corners' positions (rounded to a
## millimetre) in drawing order, rotated to start from the smallest.
func _triangles(mesh: ArrayMesh, slide: bool) -> Dictionary:
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var at := PackedVector2Array()
	at.resize(v.size())
	for i in v.size():
		var p := Vector2(v[i].x, v[i].z)
		if slide:
			# (as the shader's vertex(), its slide complete: odd columns back, odd rows on)
			var odd := Vector2(fposmod(uv[i].x, 2.0), fposmod(uv[i].y, 2.0))
			p += Vector2(-odd.x, odd.y) * uv2[i].y
		at[i] = p
	var out := {}
	for k in range(0, idx.size(), 3):
		var a := at[idx[k]]
		var b := at[idx[k + 1]]
		var c := at[idx[k + 2]]
		if absf((b - a).cross(c - a)) < 1e-6:
			continue
		var corners: Array[String] = []
		for p: Vector2 in [a, b, c]:
			corners.append("%d,%d" % [roundi(p.x * 1000.0), roundi(p.y * 1000.0)])
		var first := corners.find(corners.min())
		var key := "%s|%s|%s" % [corners[first], corners[(first + 1) % 3], corners[(first + 2) % 3]]
		assert(not out.has(key), "a triangle is drawn twice: %s" % key)
		out[key] = true
	return out
