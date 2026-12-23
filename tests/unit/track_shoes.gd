extends UnitTest
## A tank's track shoes are laid natively (TrackPose) where the script's own
## sums lay them (track_belt.gd's shoe_pose), on both kinds of track, anywhere
## round the belt, rolling either way, over flat and broken ground, and each
## keeps its own shade of steel.

const FLOATS := 16


func test_native_shoes_lie_where_the_script_lays_them() -> void:
	if not ClassDB.class_exists("TrackPose"):
		check(false, "TrackPose missing from the native library")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5519
	for kind: String in ["old_tank", "tank", "ifv"]:
		var model := VehicleModels.build(kind, 0, 2)
		add_child(model.root)
		eq(model.belts.size(), 2, kind + ": two belts")
		for belt: Variant in model.belts:
			var worst := 0.0
			var rough := 0.0
			for trial in 60:
				var bumps := PackedFloat32Array()
				for i in 16:
					bumps.append(rng.randf_range(-0.3, 0.3) if trial % 3 > 0 else 0.0)
				var ground := func(p: Vector3) -> float: return bumps[posmod(floori(p.z * 2.0), 16)]
				belt.advance(rng.randf_range(-9.0, 9.0), ground)
				if belt._native == null:
					check(false, kind + ": a rolling belt is laid natively")
					return
				for rise: float in belt.travel:
					rough = maxf(rough, absf(rise))
				var native: PackedFloat32Array = belt._native.call("pose", belt.phase, belt.travel)
				var script: PackedFloat32Array = belt._script_shoes()
				eq(native.size(), script.size(), kind + ": as many shoes")
				for i in mini(native.size(), script.size()):
					worst = maxf(worst, absf(native[i] - script[i]))
			check(worst < 0.00002, "%s: a shoe is %f off the script's" % [kind, worst])
			check(rough > 0.1, "%s: the wheels rose and fell (%f)" % [kind, rough])
		model.root.free()


func test_the_buffer_holds_each_shoes_pose_and_shade() -> void:
	var model := VehicleModels.build("tank", 0, 2)
	add_child(model.root)
	var belt: Variant = model.belts[0]
	belt.advance(1.234, func(p: Vector3) -> float: return 0.1 * sin(p.z * 3.0))
	var buf: PackedFloat32Array = belt._script_shoes()
	var count: int = belt.multimesh.instance_count
	eq(buf.size(), count * FLOATS, "a transform and a colour a shoe")
	for i in count:
		var pose: Transform3D = belt.shoe_pose(i)
		var o := i * FLOATS
		for row in 3:
			near(Vector3(buf[o + row * 4], buf[o + row * 4 + 1], buf[o + row * 4 + 2]),
				Vector3(pose.basis.x[row], pose.basis.y[row], pose.basis.z[row]), 0.00001, "shoe %d, row %d" % [i, row])
			near(buf[o + row * 4 + 3], pose.origin[row], 0.00001, "shoe %d's place" % i)
		var shade := 0.85 + 0.15 * fposmod(i * 0.618, 1.0)
		near(buf[o + 12], shade, 0.00001, "shoe %d's shade" % i)
		near(buf[o + 15], 1.0, 0.00001, "shoe %d is solid" % i)
	model.root.free()
