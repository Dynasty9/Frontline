extends UnitTest
func reference(w: World, p: Vector3) -> bool:
	for st in w.structures_near(p, 4.0):
		if st.skind == "trench" and TrenchNet.depth_at(st, p, w) >= 0.6:
			return true
	return false

func test_trench_queries_preserve_geometry_through_building_moving_and() -> void:
	var w := World.new()
	w.terrain = TerrainMap.new(w)
	var objects: Array[Structure] = []
	for i in 500:
		var st := Structure.new()
		st.eid = i + 1
		st.skind = "trench" if i % 20 == 0 else "crates"
		st.built = i % 40 != 0
		st.progress = 0.0 if not st.built else 1.0
		st.position = Vector3((i % 25) * 3 - 36, 0, (i / 25) * 3 - 30)
		st.size = Vector3(20, 1, 1.5)
		st.yaw = i * 0.271
		st.radius = Vector2(10 + TrenchNet.HALF_W, 0.75).length() + 0.5
		w._shash_add(st)
		objects.append(st)
	var points := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 182
	for i in 2000:
		points.append(Vector3(rng.randf_range(-55, 55), 0, rng.randf_range(-45, 45)))
	for stage in 3:
		for p: Vector3 in points:
			var expected := reference(w, p)
			assert(w.in_trench(p) == expected, "index preserves exact trench containment")
			var depth := w.trench_depth(p)
			assert(w.ground_y(p) >= -depth and w.ground_y(p) <= 0.0)
		for st: Structure in objects:
			if st.skind == "trench":
				w._shash_remove(st)
				st.position += Vector3(17, 0, -16)
				st.built = true
				st.gone = stage == 1
				w._shash_add(st)
	for st: Structure in objects:
		w._shash_remove(st)
		st.free()
	assert(w._trench_hash.is_empty(), "removed trenches leave no stale entries")
	w.free()


## TrenchNet.inside as it was: each section measured, however far off.
func inside_before(st: Structure, p: Vector3, margin: float) -> bool:
	var sg := TrenchNet.seg_of(st)
	var recess := TrenchNet.recess_of(st)
	var gap := _sd_before(sg[0], sg[1], p)
	if not recess.is_empty():
		gap = minf(gap, _sd_before(recess[0], recess[1], p))
	return gap < -margin


func _sd_before(a: Vector3, b: Vector3, p: Vector3) -> float:
	var d := Defs.flat(b - a)
	var l := d.length()
	if l < 0.001:
		return Defs.flat(p - a).length() - TrenchNet.HALF_W
	d /= l
	var rel := Defs.flat(p - (a + b) * 0.5)
	var u := absf(rel.dot(d)) - (l * 0.5 + TrenchNet.HALF_W - TrenchNet.CORNER)
	var v := absf(rel.dot(Vector3(-d.z, 0, d.x))) - (TrenchNet.HALF_W - TrenchNet.CORNER)
	return Vector2(maxf(u, 0.0), maxf(v, 0.0)).length() + minf(maxf(u, v), 0.0) - TrenchNet.CORNER


## Turning down the sections he's well clear of changes no answer: sections of
## every length and heading, out to the map's edge, dug by either side, and
## spots thickest along their edges, where a hair decides it.
func test_a_spot_is_in_a_section_just_as_when_every_one_was_measured() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var st := Structure.new()
	st.skind = StructureKind.TRENCH
	var margins: Array[float] = [0.05, 0.0, -0.1, 0.3]
	var within := 0
	var bays := 0
	for i in 600:
		st.eid = i + 1
		st.team = i % 2
		st.size = Vector3([0.0, 2.8, 4.9, 5.0, 6.0, 20.0][i % 6], 1.0, 1.5)
		st.yaw = rng.randf_range(-7.0, 7.0) if i % 3 else TrenchNet.snap_yaw(rng.randf_range(-PI, PI))
		st.position = Vector3(rng.randf_range(-1500, 1500), rng.randf_range(0, 40), rng.randf_range(-1500, 1500))
		bays += int(TrenchNet.has_recess(st))
		var turn := Basis(Vector3.UP, st.yaw)
		for k in 60:
			var across := rng.randf_range(-3.0, 3.0)
			var along := rng.randf_range(-0.5, 0.5) * (st.size.x + 6.0)
			match k % 3:
				1:
					across = [TrenchNet.HALF_W, 1.25 + TrenchNet.HALF_W][k % 2] * (1.0 if k % 4 < 2 else -1.0) + rng.randf_range(-0.12, 0.12)
				2:
					along = (st.size.x * 0.5 + TrenchNet.HALF_W) * (1.0 if k % 2 else -1.0) + rng.randf_range(-0.12, 0.12)
			var p := st.position + turn * Vector3(along, rng.randf_range(-2.0, 2.0), across)
			for margin in margins:
				var want := inside_before(st, p, margin)
				if TrenchNet.inside(st, p, margin) != want:
					check(false, "section %d, %.3f along and %.3f across, margin %.2f: should be %s" % [i, along, across, margin, want])
				within += int(want)
	check(bays > 50 and within > 10000, "Enough of them are in one, recesses and all (%d bays, %d in)" % [bays, within])
	st.free()
