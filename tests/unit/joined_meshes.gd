extends UnitTest
## MeshArrays.joined joins panes from the arrays they keep, where SurfaceTool's
## append_from read each back from the renderer (a wait on the render thread
## apiece: a cab's glass was a 75-120 ms frame on the MacBook). The mesh it
## makes must be the one append_from and commit() made.


func test_joined_panes_are_what_append_from_made() -> void:
	var surface := VehicleSurface.quad([Vector3(-0.6, 1.0, -1.2), Vector3(0.6, 1.0, -1.2), Vector3(0.55, 1.6, -0.7), Vector3(-0.55, 1.6, -0.7)], Vector3(0, 1.2, 0))
	var outline := PackedVector2Array([Vector2(0.05, 0.08), Vector2(0.95, 0.08), Vector2(0.95, 0.92), Vector2(0.05, 0.92)])
	var cases: Array = [
		# a tractor cab's sheet: flat panes turned about
		[[VehicleGlazing._pane(Vector2(1.26, 0.92), 0.0), Transform3D(Basis.from_euler(Vector3.ZERO), Vector3(0, 2.12, -0.36))],
			[VehicleGlazing._pane(Vector2(0.34, 0.44), 0.0), Transform3D(Basis.from_euler(Vector3(0, PI / 2, 0)), Vector3(0.66, 1.47, -0.16))]],
		# a van's: fitted panes, then a flat one
		[[VehicleGlazing._crowned(surface.patch(outline, 0.0072, 0.0, 0)), Transform3D.IDENTITY],
			[VehicleGlazing._pane(Vector2(0.5, 0.3), 0.0), Transform3D(Basis.from_euler(Vector3(0.2, 0.4, 0)), Vector3(0.1, 1.0, 0.5))]],
	]
	for pieces: Array in cases:
		var st := SurfaceTool.new()
		for piece: Array in pieces:
			st.append_from(piece[0], 0, piece[1])
		var want := st.commit().surface_get_arrays(0)
		var got := MeshArrays.joined(pieces).surface_get_arrays(0)
		for a: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
			if (want[a] == null) != (got[a] == null):
				check(false, "array %d: append_from made %s, joined %s" % [a, want[a] != null, got[a] != null])
				return
			if want[a] == null:
				continue
			var w: Array = Array(want[a])
			var g: Array = Array(got[a])
			if w.size() != g.size():
				check(false, "array %d: %d values, joined %d" % [a, w.size(), g.size()])
				return
			for i in w.size():
				var same: bool = w[i] == g[i] if a == Mesh.ARRAY_INDEX else (w[i] - g[i]).length() < 0.002
				if not same:
					check(false, "array %d value %d: %s, joined %s" % [a, i, w[i], g[i]])
					return
	var before := MeshArrays.readbacks
	MeshArrays.joined(cases[0])
	if MeshArrays.readbacks != before:
		check(false, "joining kept panes read %d back" % (MeshArrays.readbacks - before))
		return
