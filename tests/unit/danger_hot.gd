extends UnitTest
## The danger maps (Rules._danger_maps) tell the route graphs which clusters
## any threat reaches, so HNav.set_danger compares only those (and the ones
## hot last time) with the old map. That holds only if `hot` names every
## cluster above nought, each once, and the weights come out as a pass over
## every cluster gave them.


## Rules._threat as it was before: every cluster centre a Vector3.
func _threat_before(dm: PackedFloat32Array, p: Vector3, r: float, w: float) -> void:
	var cs := float(HNav.C)
	var hh := MapDims.HALF
	var x0 := clampi(floori((p.x + hh - r) / cs), 0, HNav.NC - 1)
	var x1 := clampi(floori((p.x + hh + r) / cs), 0, HNav.NC - 1)
	var z0 := clampi(floori((p.z + hh - r) / cs), 0, HNav.NC - 1)
	var z1 := clampi(floori((p.z + hh + r) / cs), 0, HNav.NC - 1)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var c := Vector3(cx * cs - hh + cs * 0.5, 0, cz * cs - hh + cs * 0.5)
			var d := Vector3(c.x - p.x, 0.0, c.z - p.z).length()
			if d < r:
				dm[cz * HNav.NC + cx] += w * (1.0 - 0.5 * d / r)


func test_every_hot_cluster_listed_once_and_the_map_bit_for_bit_the_same() -> void:
	var rules := Rules.new(World.new())
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var n := HNav.NC * HNav.NC
	var span := MapDims.HALF
	for trial in 20:
		var dm := PackedFloat32Array()
		dm.resize(n)
		var was := PackedFloat32Array()
		was.resize(n)
		var hot := PackedInt32Array()
		for i in rng.randi_range(0, 60):
			# (some right at the map's edge, where the reach is clipped)
			var p := Vector3(rng.randf_range(-span, span), rng.randf_range(0.0, 20.0), rng.randf_range(-span, span))
			if i % 7 == 0:
				p.x = span - rng.randf_range(0.0, 10.0)
			var r: float = [42.0, 55.0, 60.0, 130.0][rng.randi_range(0, 3)]
			var w := rng.randf_range(0.5, 8.0)
			rules._threat(dm, hot, p, r, w)
			_threat_before(was, p, r, w)
		eq(dm, was, "trial %d: the same map" % trial)
		var listed := {}
		for ci in hot:
			check(not listed.has(ci), "trial %d: cluster %d listed twice" % [trial, ci])
			listed[ci] = true
		var above := 0
		for ci in n:
			if dm[ci] != 0.0:
				above += 1
				check(listed.has(ci), "trial %d: cluster %d is hot but not listed" % [trial, ci])
		eq(listed.size(), above, "trial %d: only hot clusters listed" % trial)
