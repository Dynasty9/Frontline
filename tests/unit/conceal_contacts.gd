extends UnitTest
## The perception's contact list takes each man's ground concealment from
## TerrainMap.conceal_contacts, all at once after the spatial hash is built,
## rather than from a call to concealment() for each man. Every man's factor
## must come out exactly as before (concealment of his ground times his own
## factor, to the last bit), and a vehicle's must be left alone.


func test_every_mans_factor_is_his_grounds_concealment_times_his_own() -> void:
	var world := World.new()
	var terrain := TerrainMap.new(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# A patch of every kind of ground, with nets, trenches, craters, rubble and
	# trees scattered over it in every mix.
	var n := TerrainMap.N
	var h := int(TerrainMap.H)
	for z in range(h - 40, h + 40):
		for x in range(h - 40, h + 40):
			var i := z * n + x
			terrain.base[i] = rng.randi_range(TerrainMap.GROUND, TerrainMap.FORD)
			terrain.netted[i] = 1 if rng.randf() < 0.3 else 0
			terrain.trench[i] = 1 if rng.randf() < 0.2 else 0
			terrain.crater[i] = 1 if rng.randf() < 0.2 else 0
			terrain.rubble[i] = 1 if rng.randf() < 0.3 else 0
			terrain.woods[i] = rng.randi_range(0, 3)
	var meta := PackedInt32Array()
	var values := PackedFloat64Array()
	var points: Array[Vector3] = []
	var factors: Array[float] = []
	for k in 2000:
		# (some well off the map's edge, where the cell is clamped)
		var far := 0.8 * TerrainMap.H if k % 50 == 0 else 40.0
		var p := Vector3(rng.randf_range(-far, far), 0.0, rng.randf_range(-far, far))
		var kind := 1 if k % 7 == 0 else 0
		var f := 0.7 if rng.randf() < 0.5 else 1.0
		if kind == 1:
			f = 0.5
		meta.append_array(PackedInt32Array([k + 1, k % 2, kind]))
		values.append_array(PackedFloat64Array([p.x, p.z, f]))
		points.append(p)
		factors.append(f)
	var out := terrain.conceal_contacts(meta, values)
	var differ := 0
	var concealed := 0
	for k in points.size():
		var want: float = factors[k] if meta[k * 3 + 2] == 1 else terrain.concealment(points[k]) * factors[k]
		if out[k * 3 + 2] != want:
			differ += 1
		if want < factors[k]:
			concealed += 1
		check(out[k * 3] == points[k].x and out[k * 3 + 1] == points[k].z, "the contact stays where it was")
	eq(differ, 0, "every factor exactly as concealment() gives it")
	# (the patch really did hide some of them)
	check(concealed > 300, "some men stood on ground that hides them: %d" % concealed)
