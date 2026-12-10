extends UnitTest
## An order's preview on a player's own copy of the battle, which has no
## routes (Nav is the host's): the ground it works out for itself (FootGrid)
## is the host's cell for cell, so the preview places a squad where the order
## will.


func _small_world() -> World:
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
	var w := World.new()
	w.srv = true
	w.has_view = false
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	return w


func _put(w: World, id: int, kind: String, pos: Vector3, yaw: float, size: Vector3) -> Structure:
	var st := Structure.new()
	st.world = w
	st.srv = w.srv
	st.eid = id
	st.skind = kind
	st.yaw = yaw
	st.size = size
	st.position = pos
	w._register(st)
	w.add_child(st)
	st.on_spawned()
	w._shash_add(st)
	w.terrain.structure_changed(st, true)
	return st


func test_a_client_previews_an_order_where_the_host_will_place_it() -> void:
	var w := _small_world()
	var tm := w.terrain
	# walls square and askew (one across the squares' seam), a steep bank and a pond with a ford
	_put(w, 1, "tall_wall", Vector3(-8, 0, -6.5), 0.0, Vector3(10, 2.6, 0.5))
	_put(w, 2, "low_wall", Vector3(9, 0, 4.5), 0.6, Vector3(8, 1.0, 0.5))
	_put(w, 3, "tall_wall", Vector3(-1, 0, 12.5), 1.1, Vector3(12, 2.6, 0.5))
	_put(w, 4, "low_wall", Vector3(-20, 0, 2.5), 0.0, Vector3(6, 1.0, 0.5))
	tm.slopes.resize(64 * 64)
	for z in range(4, 9):
		for x in range(30, 50):
			tm.slopes[z * 64 + x] = 1.2
	for z in range(44, 56):
		for x in range(8, 30):
			tm.base[z * 64 + x] = TerrainMap.WATER if x > 14 and x < 24 else TerrainMap.SHALLOW
	for i in tm.dh.size():
		tm.dh[i] = -0.2 - 0.9 * absf(sin(i * 0.37))
	for i in 64 * 64:
		w.nav.terrain_changed(i)
	tm.tick(1 << 30)
	var host: Nav = w.nav
	check(host.ikind.count(Nav.SOLID) > 100 and host.ikind.count(Nav.LOW) > 10, "the host's ground has walls, a bank and deep water")
	var spots: Array = [Vector3(-8, 0, -4), Vector3(-8, 0, -6.5), Vector3(9, 0, 4.5), Vector3(0, 0, 0), Vector3(-1, 0, 12.5),
		Vector3(-12.5, 0, 18.5), Vector3(-20, 0, 4), Vector3(10, 0, -25), Vector3(-30, 0, -30), Vector3(31, 0, 31)]
	var faces: Array = [Vector3.FORWARD, Vector3.BACK, Vector3(1, 0, 1).normalized()]
	var expected := []
	for p: Vector3 in spots:
		for face: Vector3 in faces:
			for wide in [false, true]:
				expected.append(tm.slots(p, face, 8, wide))
	var nearby := tm.best_spot_near(Vector3(-8, 0, -4), 2.0, Vector3(-8, 0, -44), [])

	# the same battle as a player's copy has it: no routes
	w.nav = null
	w.srv = false
	var foot: FootGrid = tm.foot_nav()
	var wrong := 0
	for z in 64:
		for x in 64:
			if foot.kind_at(Vector3(x - 31.5, 0, z - 31.5)) != host.ikind[z * 64 + x]:
				wrong += 1
	eq(wrong, 0, "cells a client takes for other ground than the host does")
	var k := 0
	var differ := 0
	for p: Vector3 in spots:
		check(foot.nearest_walkable(p) == host.nearest_walkable(p), "the nearest standing ground to %s" % p)
		for face: Vector3 in faces:
			for wide in [false, true]:
				if tm.slots(p, face, 8, wide) != expected[k]:
					differ += 1
				k += 1
	eq(differ, 0, "previews that place a squad elsewhere than the order would")
	check(tm.best_spot_near(Vector3(-8, 0, -4), 2.0, Vector3(-8, 0, -44), []) == nearby, "one man's preview is the host's too")

	# a wall put up afterwards is on the client's ground as soon as it's there
	var open := Vector3(18.5, 0, -14.5)
	check(foot.kind_at(open) == Nav.FREE, "open ground before the wall")
	_put(w, 5, "tall_wall", Vector3(18, 0, -14.5), 0.0, Vector3(6, 2.6, 0.5))
	check(foot.kind_at(open) == Nav.SOLID, "a wall built later stands on the client's ground")
	w.free()
