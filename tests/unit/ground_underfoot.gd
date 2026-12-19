extends UnitTest
## On hilly ground a man who stands where he stood keeps the height he found
## there (Soldier._ground) rather than asking the world again every tick. It
## must be the world's height to the bit all the same, after whatever changes
## the ground under him: a shell hole, a trench dug, one shot up and one gone,
## a bridge's deck, the land laid out anew, a step.


## A world that counts how often it's asked for the ground.
class AskedWorld extends World:
	var asked := 0

	func ground_y(p: Vector3) -> float:
		asked += 1
		return super(p)


func _world(tilt := 0.7) -> AskedWorld:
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
	var w := AskedWorld.new()
	w.srv = true
	w.has_view = false
	w.settings = {"seed": 3}
	w.rules = Rules.new(w)
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	w.terrain.install_landform(_hills(tilt))
	return w


func _hills(tilt: float) -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	heights.resize(17 * 17)
	for z in 17:
		for x in 17:
			heights[z * 17 + x] = 3.0 + sin(x * tilt) * 2.0 + cos(z * 0.5) * 1.5
	return heights


func _man(w: World, at: Vector3) -> Soldier:
	var s := Soldier.new()
	s.world = w
	s.eid = 1
	s.position = at
	w.add_child(s)
	return s


## His height is the world's now (asked twice over: found, then kept).
func _right(s: Soldier, what: String) -> void:
	var want := s.world.ground_y(s.position)
	eq(s._ground(), want, what)
	eq(s._ground(), want, what + ", asked again")
	eq(s._gy, want, what + ", as his squad reads it")


func test_a_man_standing_still_asks_once() -> void:
	var w := _world()
	var s := _man(w, Vector3(4.3, 0, -7.1))
	_right(s, "on a slope")
	w.asked = 0
	for i in 20:
		s._settle_y(1.0 / 30.0)
	eq(w.asked, 0, "settling where he stands")
	s.position += Vector3(0.1, 0, 0)
	_right(s, "a step on")
	s.position += Vector3(0, 0, 0.1)
	_right(s, "and one aside")
	w.free()


func test_the_ground_changes_under_him() -> void:
	var w := _world()
	var p := Vector3(4.3, 0, -7.1)
	var s := _man(w, p)
	_right(s, "before")
	var was := s._ground()
	w.terrain.add_crater(Vector3(p.x, w.ground_y(p), p.z), 0.6)  # (too small to be cover: a hole all the same)
	check(s._ground() < was, "a shell hole drops him")
	_right(s, "in a shell hole")
	w.water.deck.resize(64 * 64)
	w.water.deck[w.terrain.idx_of(p)] = 1
	w.water.version += 1
	eq(s._ground(), 0.06, "on a bridge")
	w.water.deck[w.terrain.idx_of(p)] = 0
	w.water.version += 1
	_right(s, "the bridge down")
	w.terrain.install_landform(_hills(0.3))
	_right(s, "the land laid out anew")
	w.free()


func test_a_trench_dug_under_him() -> void:
	var w := _world()
	var p := Vector3(4.3, 0, -7.1)
	var s := _man(w, p)
	_right(s, "before")
	var was := s._ground()
	var st := Structure.new()
	st.world = w
	st.skind = StructureKind.TRENCH
	st.team = 0
	st.position = Vector3(p.x, 0, p.z)
	st.foot = Vector2(3.0, 1.0)
	st.max_hp = 100.0
	st.hp = 100.0
	st.progress = 0.0
	w._shash_add(st)
	w.terrain.structure_changed(st, true)
	_right(s, "marked out")
	for k in 8:
		st.progress = (k + 1) / 8.0  # (and nobody told)
		_right(s, "dug %d in 8" % (k + 1))
	check(s._ground() < was - 0.3, "he stands in it")
	st.built = true
	st.hp = 20.0
	_right(s, "shot up")
	w.terrain.structure_changed(st, false)
	w._shash_remove(st)
	_right(s, "gone")
	eq(s._ground(), was, "as it was")
	st.free()
	w.free()
