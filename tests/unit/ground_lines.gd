extends UnitTest
## Where a line goes into the ground (TerrainMap.ray_ground) is worked out
## natively in one call (GroundView.line_hits). It must find the same place and
## the same slope there as the walk in script it replaced, to the bit: over
## hills, shell holes and trenches, on and off the map, up, down and dead level.


## A world whose trenches lie 1.3 m under the ground about them.
class DugWorld extends World:
	var asked := 0

	func ground_y(p: Vector3) -> float:
		asked += 1
		return terrain.deform_at(p) - 1.3


func _world() -> DugWorld:
	MapDims.N = 64
	MapDims.HALF = 32.0
	MapDims.SIZE = 64.0
	TerrainMap.N = 64
	TerrainMap.H = 32.0
	TerrainMap.DN = 128
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var w := DugWorld.new()
	w.srv = true
	w.has_view = false
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	var heights := PackedFloat32Array()
	heights.resize(17 * 17)
	for z in 17:
		for x in 17:
			heights[z * 17 + x] = 3.0 + sin(x * 0.7) * 2.0 + cos(z * 0.5) * 1.0
	w.terrain.install_landform(heights)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 30:
		w.terrain._stamp_crater(Vector3(rng.randf_range(-31, 31), 0, rng.randf_range(-31, 31)), rng.randf_range(0.5, 3.0))
	return w


## The ground's height as TerrainMap._ray_height had it.
func _height(t: TerrainMap, p: Vector3) -> float:
	return t.world.ground_y(p) if t.trench[t.idx_of(p)] > 0 else t.deform_at(p)


## ray_ground as it was before, in script.
func _as_before(t: TerrainMap, a: Vector3, b: Vector3) -> Dictionary:
	if t.landform.heights.is_empty() or minf(a.y, b.y) > t.landform.peak + 0.6:
		return {}
	var count := maxi(1, ceili(Defs.flat(b - a).length() / 1.0))
	var previous := 0.0
	for i in range(1, count + 1):
		var at := float(i) / count
		var p := a.lerp(b, at)
		if absf(p.x) <= TerrainMap.H and absf(p.z) <= TerrainMap.H and p.y < _height(t, p):
			var lo := previous
			var hi := at
			for iteration in 8:
				var mid := (lo + hi) * 0.5
				var q := a.lerp(b, mid)
				if q.y < _height(t, q):
					hi = mid
				else:
					lo = mid
			p = a.lerp(b, hi)
			var dx := t.deform_at(p + Vector3.RIGHT * 0.5) - t.deform_at(p - Vector3.RIGHT * 0.5)
			var dz := t.deform_at(p + Vector3.BACK * 0.5) - t.deform_at(p - Vector3.BACK * 0.5)
			return {"position": p, "normal": Vector3(-dx, 1.0, -dz).normalized(), "collider": null, "shape": -1}
		previous = at
	return {}


func _compare(t: TerrainMap, rng: RandomNumberGenerator, lines: int) -> int:
	var hits := 0
	var wrong := 0
	for i in lines:
		# (some start or end off the map)
		var a := Vector3(rng.randf_range(-36, 36), 0, rng.randf_range(-36, 36))
		var b := Vector3(rng.randf_range(-36, 36), 0, rng.randf_range(-36, 36))
		if i % 5 == 0:  # (a short one, as a round's flight over one tick)
			b = a + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
		if i % 97 == 0:  # (straight up and down)
			b = a
		a.y = t.deform_at(a) + rng.randf_range(-0.2, 2.0)
		b.y = t.deform_at(b) + rng.randf_range(-0.2, 2.0)
		var before := _as_before(t, a, b)
		if before != t.ray_ground(a, b):
			wrong += 1
		if not before.is_empty():
			hits += 1
	eq(wrong, 0, "lines answered otherwise than before, of %d" % lines)
	return hits


func test_lines_meet_the_ground_where_they_did() -> void:
	var w := _world()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var hits := _compare(w.terrain, rng, 4000)
	check(hits > 800 and hits < 3200, "some lines blocked and some open: %d of 4000" % hits)
	eq(w.asked, 0, "the world is asked of nothing but trenches")


func test_a_trench_is_the_worlds_to_say() -> void:
	var w := _world()
	var t := w.terrain
	for x in range(-25, 25):
		for z in [-8, -7, 4, 5]:
			t.trench[t.idx_of(Vector3(x + 0.5, 0, z + 0.5))] = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	_compare(t, rng, 3000)
	check(w.asked > 0, "the trench's floor was asked of the world")
	# down in the trench, along it: open; the ground beside it would close it
	var a := Vector3(0.5, 0, 4.9)
	var b := Vector3(3.5, 0, 4.9)
	a.y = t.deform_at(a) - 0.6
	b.y = t.deform_at(b) - 0.6
	check(t.ray_ground(a, b).is_empty(), "a line along the trench, under the lip, is open")
	check(not t.ray_ground(a + Vector3(0, 0, 6), b + Vector3(0, 0, 6)).is_empty(), "under the open ground it isn't")


## The highest ground in each 8 m square is kept from one line to the next
## (HighGround). A shell hole's rim or a trench since dug must not be missed.
func test_lines_mind_ground_that_has_changed_since() -> void:
	var w := _world()
	var t := w.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	_compare(t, rng, 1500)
	for i in 12:
		for k in 8:
			t._stamp_crater(Vector3(rng.randf_range(-33, 33), 0, rng.randf_range(-33, 33)), rng.randf_range(0.5, 3.0))
		_compare(t, rng, 300)
	# over the rim of a fresh hole, close enough to the ground to meet it
	var caught := 0
	for i in 60:
		var at := Vector3(rng.randf_range(-28, 28), 0, rng.randf_range(-28, 28))
		var a := at + Vector3(-1.0, 0, 0)
		var b := at + Vector3(1.0, 0, 0)
		a.y = t.deform_at(a) + 0.02
		b.y = t.deform_at(b) + 0.02
		var open := t.ray_ground(a, b).is_empty()
		t._stamp_crater(at + Vector3(0, 0, rng.randf_range(1.0, 2.5)), 2.0)
		var now := t.ray_ground(a, b)
		eq(now, _as_before(t, a, b), "a line beside fresh hole %d" % i)
		caught += int(open and not now.is_empty())
	check(caught > 5, "some lines are closed by a new rim (%d)" % caught)
	eq(w.asked, 0, "no trench yet")
	# a trench dug since is the world's to say, though its square was known
	var st := Structure.new()
	st.world = w
	st.eid = 1
	st.skind = StructureKind.TRENCH
	st.size = Vector3.ONE
	st.position = Vector3(3, 0, 3)
	w._register(st)
	w.add_child(st)
	st.on_spawned()
	w._shash_add(st)
	var over := st.position + Vector3(0.3, 0, 0)
	over.y = t.landform.peak + 0.5  # (above all the ground in its square)
	t.ray_ground(over, over + Vector3(0.1, 0, 0))
	eq(w.asked, 0, "a line over where it will be asks nothing")
	t.structure_changed(st, true)
	t.tick(1 << 30)
	check(t.trench[t.idx_of(st.position)] > 0, "the trench is dug")
	t.ray_ground(over, over + Vector3(0.1, 0, 0))
	check(w.asked > 0, "a line over it asks how deep it is")
	_compare(t, rng, 1500)
	w.free()


func test_level_country_has_nothing_to_hit() -> void:
	var w := _world()
	w.terrain.install_landform(PackedFloat32Array())
	check(w.terrain.ray_ground(Vector3(0, -5, 0), Vector3(9, -5, 0)).is_empty(), "no landform: no answer")
