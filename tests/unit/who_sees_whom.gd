extends UnitTest
## Which units a side's eyes see is worked out natively, every unit against
## every eye in one call (SideSight.seen). It must find the same ones as the
## script it replaced, which put each unit to the eyes filed under its square
## of the map: by day and in the dark, in the open, under a net, in a ghillie
## and lit, on flat ground, over hills and across trenches.


## A world whose trenches lie 1.3 m under the ground about them.
class DugWorld extends World:
	var asked := 0

	func ground_y(p: Vector3) -> float:
		asked += 1
		return terrain.deform_at(p) - 1.3


func _world(hills: bool) -> DugWorld:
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
	if hills:
		var heights := PackedFloat32Array()
		heights.resize(17 * 17)
		for z in 17:
			for x in 17:
				heights[z * 17 + x] = 3.0 + sin(x * 0.7) * 2.0 + cos(z * 0.5) * 1.0
		w.terrain.install_landform(heights)
	for i in TerrainMap.N * TerrainMap.N:
		if i % 7 == 0:
			w.terrain.netted[i] = 1
	w.flares = Flares.new(w)
	w.rules = Rules.new(w)
	w.time = 100.0
	return w


## Men of both sides about the map (and off its edge), some in ghillies, some
## having just fired.
func _men(w: World, rng: RandomNumberGenerator, n: int) -> Array[Entity]:
	var out: Array[Entity] = []
	for i in n:
		var s := Soldier.new()
		s.world = w
		s.team = i % 2
		s.position = Vector3(rng.randf_range(-36, 36), 0, rng.randf_range(-36, 36))
		s.position.y = w.terrain.deform_at(s.position)
		s.posture = [Soldier.Post.STAND, Soldier.Post.CROUCH, Soldier.Post.PRONE][i % 3]
		if i % 5 == 0:
			s.udef = {"ghillie": true}
			s.ghillie = i % 10 == 0
		s.last_shot_t = w.time if i % 4 == 0 else 0.0
		out.append(s)
	return out


## What side `t` sees of a unit, as Rules._add_obs and _vis_ent had it.
func _as_before(r: Rules, e: Entity, t: int, eyes: PackedVector4Array, nights: PackedFloat64Array) -> int:
	if e.team == t:
		return 0
	var k := Vector2i(floori(e.position.x / Rules.VC), floori(e.position.z / Rules.VC))
	var hide := r.world.terrain.net_cover(e.position)
	if (e as Soldier).udef.get("ghillie", false):
		hide *= (e as Soldier).hide_k()
	for i in eyes.size():
		var p := Vector3(eyes[i].x, eyes[i].y, eyes[i].z)
		var far: float = eyes[i].w
		var night := nights[i] if not nights.is_empty() else 1.0
		var bounds := Rect2i()
		bounds.position = Vector2i(floori((p.x - far) / Rules.VC), floori((p.z - far) / Rules.VC))
		bounds.end = Vector2i(floori((p.x + far) / Rules.VC) + 1, floori((p.z + far) / Rules.VC) + 1)
		if not bounds.has_point(k):
			continue
		var d2 := Defs.flat(p - e.position).length_squared()
		if d2 > far * far * hide * hide:
			continue
		var dark := d2 > far * far * night * night * hide * hide
		if dark and not r.seen_in_dark(e):
			continue
		if r.world.terrain.ray_ground(p, e.center_point()).is_empty():
			return 2 if dark else 1
	return 0


## Puts both to the same men and eyes; how many were seen each way.
func _compare(w: DugWorld, rng: RandomNumberGenerator, dark: bool) -> PackedInt32Array:
	w.dark = dark
	var men := _men(w, rng, 160)
	var tally := PackedInt32Array([0, 0, 0])
	var wrong := 0
	var men_asked := men.size() * 16
	for round_n in 8:
		var eyes := PackedVector4Array()
		var nights := PackedFloat64Array()
		# (few enough that some men go unseen)
		for i in 12:
			var p := Vector3(rng.randf_range(-36, 36), 0, rng.randf_range(-36, 36))
			eyes.append(Vector4(p.x, w.terrain.deform_at(p) + 1.5, p.z, rng.randf_range(4.0, 30.0)))
			if dark:
				nights.append([0.4, 0.55, 1.0][i % 3])
		w.rules._look_at(men)
		for t in 2:
			var seen := w.rules._seen_by(t, eyes, nights)
			var part := round_n * 23  # (looked for in two goes, as the rules do)
			var goes := w.rules._seen_by(t, eyes, nights, 0, part)
			goes.append_array(w.rules._seen_by(t, eyes, nights, part))
			eq(goes, seen, "the same in two goes, parted at %d" % part)
			for i in men.size():
				var before := _as_before(w.rules, men[i], t, eyes, nights)
				tally[before] += 1
				if seen[i] != before:
					wrong += 1
	for m in men:
		m.free()
	eq(wrong, 0, "men seen otherwise than by the script, of %d (dark: %s)" % [men_asked, dark])
	return tally


func test_sees_whom_the_script_saw() -> void:
	for hills: bool in [false, true]:
		var w := _world(hills)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var day := _compare(w, rng, false)
		check(day[0] > 100 and day[1] > 100 and day[2] == 0, "some seen by day and some not: %s" % day)
		var night := _compare(w, rng, true)
		check(night[0] > 100 and night[1] > 100 and night[2] > 20, "some only for having fired: %s" % night)
		if hills:
			for i in TerrainMap.N * TerrainMap.N:
				w.terrain.trench[i] = 1 if i % 5 == 0 else 0
			w.asked = 0
			_compare(w, rng, false)
			check(w.asked > 0, "the trenches' floors are the world's to say")
		w.free()


## Nothing to see with, nobody to look for, and arrays that don't agree.
func test_nothing_to_go_on() -> void:
	var w := _world(true)
	var rng := RandomNumberGenerator.new()
	var men := _men(w, rng, 4)
	w.rules._look_at(men)
	eq(w.rules._seen_by(0, PackedVector4Array(), PackedFloat64Array()), PackedByteArray([0, 0, 0, 0]), "no eyes")
	var eyes := PackedVector4Array([Vector4(0, 50, 0, 100)])
	check(w.rules._seen_by(0, eyes, PackedFloat64Array([1.0, 1.0])) == PackedByteArray([0, 0, 0, 0]), "a share too many")
	for m in men:
		m.free()
	men.clear()
	w.rules._look_at(men)
	check(w.rules._seen_by(0, eyes, PackedFloat64Array()).is_empty(), "nobody to look for")
	w.free()
