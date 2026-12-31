extends UnitTest
## Grass patches hand their instances to the renderer in one buffer
## (Grass.instance_buffer) rather than an instance at a time, each a command
## for the render thread. The buffer must say exactly what the per-instance
## calls said.


func test_instance_buffer_matches_setting_each_instance() -> void:
	var xf: Array = [
		Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3(1.2, 0.8, 1.2)), Vector3(3.0, 0.25, -7.5)),
		Transform3D(Basis(Vector3(1, 0, 1).normalized(), -0.3), Vector3(-12.0, 1.5, 4.0)),
		Transform3D.IDENTITY,
	]
	var cd: Array = [Color(0.1, 0.2, 0.3, 0.4), Color(0.9, 0.5, 0.0, 1.0), Color(0, 0, 0, 0)]
	var each := MultiMesh.new()
	each.transform_format = MultiMesh.TRANSFORM_3D
	each.use_custom_data = true
	each.instance_count = xf.size()
	for i in xf.size():
		each.set_instance_transform(i, xf[i])
		each.set_instance_custom_data(i, cd[i])
	var got := Grass.instance_buffer(xf, cd)
	check(got.size() == xf.size() * 16, "sixteen floats an instance")
	for i in xf.size():
		var k := i * 16
		var t := Transform3D(Vector3(got[k], got[k + 4], got[k + 8]), Vector3(got[k + 1], got[k + 5], got[k + 9]),
			Vector3(got[k + 2], got[k + 6], got[k + 10]), Vector3(got[k + 3], got[k + 7], got[k + 11]))
		check(t.is_equal_approx(xf[i]), "instance %d's transform: %s, not %s" % [i, t, xf[i]])
		check(Color(got[k + 12], got[k + 13], got[k + 14], got[k + 15]).is_equal_approx(cd[i]), "instance %d's custom data" % i)
	# (the renderer's own copy, where there is one: none with the dummy renderer)
	var want := each.buffer
	if want.size() == got.size():
		for k in want.size():
			check(is_equal_approx(want[k], got[k]), "float %d: %f, not %f" % [k, got[k], want[k]])


## The distance-field light draws whatever it holds again as the camera moves
## on, a whole strip in one frame: millions of blades, when they were in it.
func test_ground_cover_stays_out_of_the_bounced_light() -> void:
	var grass := Grass.new()
	var patch := grass._mm(BoxMesh.new(), null, [Transform3D.IDENTITY], [Color.WHITE], 60.0)
	eq(patch.gi_mode, GeometryInstance3D.GI_MODE_DISABLED, "a patch isn't drawn into it")
	grass.free()
