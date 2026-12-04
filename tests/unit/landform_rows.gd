extends UnitTest
## The native landform passes (LandformRowsNative) must lay out the same
## ground as TerrainMap.LandformRows, to the bit: every slope, the vehicles'
## envelope of them, and every half-metre height with its crags, on a host and
## on a client.


func _ground(native: bool, host: bool, samples: PackedFloat32Array) -> World:
	if native:
		OS.unset_environment("FL_GD_LANDFORM")
	else:
		OS.set_environment("FL_GD_LANDFORM", "1")
	var w := World.new()
	w.srv = host
	w.has_view = false
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.terrain.deform_img = Image.create(TerrainMap.DN, TerrainMap.DN, false, Image.FORMAT_RGF)
	w.terrain.install_landform(samples)
	OS.unset_environment("FL_GD_LANDFORM")
	return w


func test_the_native_landform_passes_lay_out_the_same_ground_as_the_scripts() -> void:
	if not ClassDB.class_exists("LandformRowsNative"):
		print("LANDFORM_ROWS_TEST skipped: no native extension")
		return
	var size := 160  # (not a multiple of the threads' share of rows)
	TerrainMap.N = size
	TerrainMap.H = size * 0.5
	TerrainMap.DN = size * TerrainMap.DRES
	# steep ridges and bare rock (crags), a plain, and odd heights between
	var width := int(size / Landform.STEP) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var samples := PackedFloat32Array()
	for z in width:
		for x in width:
			samples.append(maxf(0.0, 4.0 + sin(x * 0.55) * 14.0 + cos(z * 0.35) * 11.0 + rng.randf() * 2.5))
	for host in [true, false]:
		var gd := _ground(false, host, samples)
		var native := _ground(true, host, samples)
		check(not gd.terrain.landform.rocky.is_empty(), "The test ground must have bare rock for the crags")
		var differing := 0
		for i in gd.terrain.dh.size():
			if gd.terrain.dh[i] != native.terrain.dh[i]:
				differing += 1
		print("LANDFORM_ROWS host=%s heights differing=%d of %d" % [host, differing, gd.terrain.dh.size()])
		check(native.terrain.slopes == gd.terrain.slopes, "Native slopes must match the script's (host=%s)" % host)
		check(native.terrain.vehicle_slopes == gd.terrain.vehicle_slopes, "Native vehicle envelope must match (host=%s)" % host)
		check(native.terrain.dh == gd.terrain.dh, "Native ground heights must match the script's (host=%s)" % host)
		check(native.terrain.deform_img.get_data() == gd.terrain.deform_img.get_data(), "The native deform image must match (host=%s)" % host)
		check(is_equal_approx(native.terrain.landform_progress, 1.0), "Native preparation must report completion")
		gd.free()
		native.free()
	# A client lays its ground out on a worker thread, where the extension's
	# bindings may not be called: there the script's passes run, the same.
	var on_worker := World.new()
	on_worker.srv = false
	on_worker.has_view = false
	on_worker.settings = {"seed": 3}
	on_worker.terrain = TerrainMap.new(on_worker)
	var task := WorkerThreadPool.add_task(func(): on_worker.terrain.install_landform(samples))
	WorkerThreadPool.wait_for_task_completion(task)
	var on_main := _ground(true, false, samples)
	check(on_worker.terrain.dh == on_main.terrain.dh and on_worker.terrain.slopes == on_main.terrain.slopes, "Ground laid out on a worker must match the main thread's")
	on_worker.free()
	on_main.free()
