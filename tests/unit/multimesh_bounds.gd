extends UnitTest
## A building's pick box takes in its sandbag walls (MultiMeshes) by the
## bounds they carry (custom_aabb, Structure.bounds_of), never by asking the
## renderer: that waited on the render thread, 23-30 ms a hover on the
## MacBook while a sandbag wall went up.


func test_pick_box_takes_multimeshes_by_the_bounds_they_carry() -> void:
	var mesh := Res.box(Vector3(0.6, 0.2, 0.4))
	var xfs: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(-2.0, 0.1, 0.0)),
		Transform3D(Basis(Vector3.UP, PI / 2), Vector3(3.0, 0.3, 1.0)),
		Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 2.0, 1.0)), Vector3(0.0, 1.5, -1.5)),
	]
	var bounds := Structure.bounds_of(mesh, xfs)
	near(bounds.position, Vector3(-2.3, 0.0, -1.7), 0.001, "low corner")
	near(bounds.end, Vector3(3.2, 1.7, 1.3), 0.001, "high corner")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	mm.custom_aabb = bounds
	var root := Node3D.new()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = Vector3(10.0, 0.0, 0.0)
	root.add_child(mi)
	var drawn := Structure._drawn_box(root, Transform3D.IDENTITY)
	near(drawn.position, bounds.position + mi.position, 0.001, "drawn box's low corner")
	near(drawn.end, bounds.end + mi.position, 0.001, "drawn box's high corner")
	root.free()
