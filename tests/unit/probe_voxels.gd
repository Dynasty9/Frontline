extends UnitTest
## The light probes' cubes laid natively (ProbeVoxels) must be the cubes the
## scripts' own laying gives (LightProbes._rasterize), byte for byte: boxes
## of every size and turn, thin walls, tilted parts, roofs over sloping
## ground, boxes running off the tile's edges, overlapping ones of different
## density, and a box added to a tile already laid.


func _boxes(rng: RandomNumberGenerator, n: int, ox: float, oz: float, tw: float) -> Array:
	var out := []
	for i in n:
		var at := Vector3(ox + rng.randf_range(-12.0, tw + 12.0), rng.randf_range(-2.0, 30.0), oz + rng.randf_range(-12.0, tw + 12.0))
		var basis := Basis(Vector3.UP, rng.randf_range(-PI, PI))
		if rng.randf() < 0.3:
			basis = basis * Basis(Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5).normalized(), rng.randf_range(-0.6, 0.6))
		var half := Vector3(rng.randf_range(0.02, 9.0), rng.randf_range(0.02, 6.0), rng.randf_range(0.02, 9.0))
		if rng.randf() < 0.3:
			half.x = rng.randf_range(0.05, 0.4)  # (a thin wall)
		out.append([Transform3D(basis, at), half, [1.0, 0.55, 14.0 / 15.0, 0.62][rng.randi_range(0, 3)], rng.randf_range(0.05, 0.9)])
	return out


func test_native_cubes_are_the_scripts_cubes_byte_for_byte() -> void:
	if not ClassDB.class_exists("ProbeVoxels"):
		check(false, "ProbeVoxels missing from the native library")
		return
	var lp := LightProbes.new()
	var vsz := 2.0
	lp._vsz = vsz
	var tile := LightProbes.TILE
	var vh := LightProbes.VH
	var pv: RefCounted = ClassDB.instantiate("ProbeVoxels")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	for trial in 12:
		var ox := rng.randf_range(-1024.0, 900.0)
		var oz := rng.randf_range(-1024.0, 900.0)
		var geo := PackedFloat32Array()
		geo.resize(tile * tile)
		var tilt := Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
		for z in tile:
			for x in tile:
				geo[z * tile + x] = 40.0 + tilt.x * x * vsz + tilt.y * z * vsz + sin(x * 0.4) * cos(z * 0.3) * 1.5
		var boxes := _boxes(rng, 60, ox, oz, tile * vsz)
		var want := PackedByteArray()
		want.resize(tile * tile * vh)
		var any := false
		var packed := PackedFloat32Array()
		for box: Array in boxes:
			if lp._rasterize(box, ox, oz, geo, want):
				any = true
			LightProbes.pack_box(box, vsz, packed)
		var blank := PackedByteArray()
		blank.resize(tile * tile * vh)
		var got: PackedByteArray = pv.call("lay", blank, packed, geo, ox, oz, vsz, tile, vh)
		eq(got == want, true, "round %d: native cubes differ from the scripts' (%d bytes)" % [trial, _diff(got, want)])
		eq(pv.call("hit"), any, "round %d: whether anything was laid" % trial)
		# one more box laid onto the tile as it stands
		var more := _boxes(rng, 1, ox, oz, tile * vsz)
		lp._rasterize(more[0], ox, oz, geo, want)
		var one := PackedFloat32Array()
		LightProbes.pack_box(more[0], vsz, one)
		got = pv.call("lay", got, one, geo, ox, oz, vsz, tile, vh)
		eq(got == want, true, "round %d: a box added to the laid tile (%d bytes)" % [trial, _diff(got, want)])
	lp.free()


func _diff(a: PackedByteArray, b: PackedByteArray) -> int:
	var n := 0
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			n += 1
	return n
