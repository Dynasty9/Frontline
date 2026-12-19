extends UnitTest
## A man standing still keeps the height of the ground he found under him
## (Soldier._ground) until something changes the ground, and a walking one's
## body reads it natively (GroundView.height). Either way it must be what the
## world says now (World.ground_y), to the bit: after a shell hole, a bridge
## laid or fallen, a trench dug, deepened or filled in.

const SIDE := 64


func _world() -> World:
	MapDims.N = SIDE
	MapDims.HALF = SIDE * 0.5
	MapDims.SIZE = float(SIDE)
	TerrainMap.N = SIDE
	TerrainMap.H = SIDE * 0.5
	TerrainMap.DN = SIDE * TerrainMap.DRES
	Nav.N = SIDE
	Nav.H = SIDE * 0.5
	HNav.C = 16
	HNav.NC = SIDE / 16
	var w := World.new()
	w.srv = true
	w.has_view = false
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	var heights := PackedFloat32Array()
	heights.resize(17 * 17)
	for z in 17:
		for x in 17:
			heights[z * 17 + x] = 3.0 + sin(x * 0.7) * 2.0 + cos(z * 0.5) * 1.5
	w.terrain.install_landform(heights)
	w.water = WaterMap.new(w)
	w.water.ponds = [{"c": Vector3.ZERO, "r": 1.0}]
	w.water.deck.resize(SIDE * SIDE)
	# a river down the map
	for z in SIDE:
		for x in range(40, 48):
			w.terrain.base[z * SIDE + x] = TerrainMap.WATER
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	w.nav.recompute_all()
	return w


func _men(w: World) -> Array[Soldier]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var men: Array[Soldier] = []
	for i in 300:
		var s := Soldier.new()
		s.world = w
		s.eid = i + 1
		s.position = Vector3(rng.randf_range(-31, 31), rng.randf_range(0, 5), rng.randf_range(-31, 31))
		w.add_child(s)
		men.append(s)
	return men


## Every man's ground is the world's, asked twice over (found, then kept),
## and so is the native view's where it answers. How many it answered for.
func _check_all(w: World, men: Array[Soldier], what: String) -> int:
	var wrong := 0
	var native := 0
	w.bind_ground()
	w.terrain.lend_heights()
	for s in men:
		var now := w.ground_y(s.position)
		if s._ground() != now or s._ground() != now or s._gy != now:
			wrong += 1
		var seen := w.ground_view.height_at(s.position)
		if seen != INF:
			native += 1
			if seen != now:
				wrong += 1
	w.ground_view.release()
	eq(wrong, 0, what + ": men with the wrong ground under them")
	return native


func _kept(w: World, men: Array[Soldier]) -> int:
	return men.filter(func(s: Soldier) -> bool: return s._gy_rev == w.terrain.heights_rev).size()


func test_a_mans_ground_is_the_worlds_whatever_happens_to_it() -> void:
	var w := _world()
	var men := _men(w)
	eq(_check_all(w, men, "the hills"), men.size(), "open ground is all read natively")
	eq(_kept(w, men), men.size(), "and kept by a man who stays there")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 12:
		w.terrain._stamp_crater(men[i * 7].position, rng.randf_range(0.5, 3.0))
		_check_all(w, men, "shell hole %d" % i)
	# a bridge over the river, then its middle in it
	var mid := Vector3(12, 0, 0)
	check(w.water.set_deck(mid, Vector2(6, 8), PI * 0.5, true) > 0, "a deck laid")
	check(_check_all(w, men, "the bridge") < men.size(), "a deck's height is the script's to say")
	check(men.any(func(s: Soldier) -> bool: return s._ground() == 0.06), "someone is on the bridge")
	check(w.water.set_deck(mid, Vector2(6, 4), PI * 0.5, false) > 0, "its middle dropped")
	_check_all(w, men, "the bridge down")
	# a trench, dug by degrees and filled in
	var st := Structure.new()
	st.world = w
	st.eid = 1000
	st.skind = StructureKind.TRENCH
	st.built = false
	st.progress = 0.0
	st.position = Vector3(-14, 0, 4)
	st.size = Vector3(20, 1, 1.5)
	st.yaw = 0.4
	st.radius = Vector2(10 + TrenchNet.HALF_W, 0.75).length() + 0.5
	for k in 6:
		men[k].position = st.position + Basis(Vector3.UP, st.yaw) * Vector3(k - 3, 0, 0)
	_check_all(w, men, "before the digging")
	w._shash_add(st)
	w.terrain.structure_changed(st, true)  # (as World.spawn does)
	for part: float in [0.0, 0.3, 0.7, 1.0]:
		st.progress = part
		st.built = part == 1.0
		_check_all(w, men, "the trench %d%% dug" % roundi(part * 100))
	check(men[3]._ground() < w.terrain.deform_at(men[3].position) - 0.5, "a man stands down in it")
	w._shash_remove(st)
	_check_all(w, men, "the trench gone")
	# and a man who moves looks again
	for s in men:
		s.position += Vector3(0.3, 0, -0.2)
	_check_all(w, men, "a step on")
	st.free()
	w.free()


## A shell hole in the middle of the soldiers' tick: the native view lets the
## old heights go before they're written, so nobody walks on them.
func test_a_shell_in_the_soldiers_tick_lets_the_heights_go() -> void:
	var w := _world()
	var p := Vector3(-10, 0, -10)
	w.bind_ground()
	eq(w.ground_view.height_at(p), INF, "nothing lent yet")
	w.terrain.lend_heights()
	eq(w.ground_view.height_at(p), w.ground_y(p), "read natively")
	w.terrain._stamp_crater(p, 2.0)
	eq(w.ground_view.height_at(p), INF, "let go")
	w.bind_ground()
	w.terrain.lend_heights()
	eq(w.ground_view.height_at(p), w.ground_y(p), "and the hole read from the next tick on")
	w.ground_view.release()
	w.free()
