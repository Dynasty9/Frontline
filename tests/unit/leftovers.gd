extends UnitTest
## The battle's wrecks are recycled (Leftovers): a cold one nobody shelters
## behind settles into the ground after LIFE seconds and is gone SINK_S later;
## past MAX_STANDING the oldest go whatever their state. A wreck that keeps
## being hit is battered, then gutted, then blown apart (Structure._batter_hit).


func test_an_old_cold_wreck_is_recycled() -> void:
	var world := _world()
	var yard := Leftovers.new(world)
	var old := _wreck(world, yard, Vector3(0, 0, 0), 0.0)
	var young := _wreck(world, yard, Vector3(40, 0, 0), 200.0)
	world.time = Leftovers.LIFE + 1.0
	yard.tick(Leftovers.CHECK_S)
	check(old.recycle_t >= 0.0, "a wreck past its time didn't start to go")
	check(young.recycle_t < 0.0, "a young wreck started to go")
	world.time += Leftovers.SINK_S + 0.5
	yard.tick(Leftovers.CHECK_S)
	check(old.gone, "the settled wreck is still there")
	check(not young.gone, "the young wreck went with it")
	eq(yard.wrecks.size(), 1, "wrecks the yard still keeps")
	eq(int(world.stats.get("wreck_recycled", 0)), 1, "wrecks recycled")
	world.free()


func test_a_burning_or_sheltering_wreck_waits() -> void:
	var world := _world()
	var yard := Leftovers.new(world)
	var hot := _wreck(world, yard, Vector3(0, 0, 0), 0.0)
	hot.burn = 0.4
	var cooking := _wreck(world, yard, Vector3(40, 0, 0), 0.0)
	cooking.cook_left = 3
	var cover := _wreck(world, yard, Vector3(-40, 0, 0), 0.0)
	var man := Soldier.new()
	man.position = Vector3(-40, 0, 3.5)
	world._uhash[Vector2i(floori(man.position.x / World.HCELL), floori(man.position.z / World.HCELL))] = [man]
	world.time = Leftovers.LIFE * 2.0
	yard.tick(Leftovers.CHECK_S)
	check(hot.recycle_t < 0.0, "a burning wreck was recycled")
	check(cooking.recycle_t < 0.0, "a wreck still cooking off was recycled")
	check(cover.recycle_t < 0.0, "a wreck a man is sheltering behind was recycled")
	hot.burn = 0.0
	world._uhash.clear()
	world.time += Leftovers.CHECK_S
	yard.tick(Leftovers.CHECK_S)
	check(hot.recycle_t >= 0.0, "the burnt-out wreck stayed")
	check(cover.recycle_t >= 0.0, "the wreck stayed once the man had gone")
	man.free()
	world.free()


func test_past_the_cap_the_oldest_go_first() -> void:
	var world := _world()
	var yard := Leftovers.new(world)
	var all: Array[Structure] = []
	for i in Leftovers.MAX_STANDING + 3:
		var w := _wreck(world, yard, Vector3(i * 12.0, 0, 0), float(i))
		w.burn = 0.5  # (still burning, and young: only the cap moves them)
		all.append(w)
	world.time = 30.0
	yard.tick(Leftovers.CHECK_S)
	for i in all.size():
		check((all[i].recycle_t >= 0.0) == (i < 3), "wreck %d of %d recycled out of order" % [i, all.size()])
	eq(yard.standing_count(), Leftovers.MAX_STANDING, "wrecks left standing")
	world.free()


func test_a_wreck_hit_again_breaks_up_then_is_blown_apart() -> void:
	var world := _world()
	world.srv = true
	var yard := Leftovers.new(world)
	var w := _wreck(world, yard, Vector3.ZERO, 0.0)
	w.srv = true
	w.max_hp = w._default_hp()
	w.hp = w.max_hp
	w.take_damage(w.max_hp * 0.2)
	eq(w.batter, 0, "stage after a light hit")
	w.take_damage(w.max_hp * 0.2)
	eq(w.batter, 1, "stage after it's lost 40%")
	w.take_damage(w.max_hp * 0.35)
	eq(w.batter, 2, "stage after it's lost 75%")
	check(not w.gone, "gutted but still there")
	w.take_damage(w.max_hp * 0.3)
	check(w.gone, "hit once too often and still standing")
	eq(int(world.stats.get("wreck_obliterated", 0)), 1, "wrecks blown apart")
	world.free()


func _world() -> World:
	MapDims.N = 64
	MapDims.SIZE = 512.0
	MapDims.HALF = 256.0
	var world := World.new()
	world.has_view = false
	return world


func _wreck(world: World, yard: Leftovers, at: Vector3, since: float) -> Structure:
	var st := Structure.new()
	st.world = world
	st.eid = world.entities.size() + 1
	st.skind = "wreck"
	st.position = at
	st.size = Vector3(3.4, 2.0, 6.2)
	st.foot = Vector2(st.size.x * 0.5, st.size.z * 0.5)
	st.radius = st.foot.length() + 0.5
	st.wreck_finish = {"team": 0, "seed": st.eid, "since": since}
	world.entities[st.eid] = st
	world.structures.append(st)
	world._shash_add(st)
	yard.add(st)
	return st


func test_past_the_cap_the_longest_dead_are_cleared() -> void:
	var world := _world()
	var yard := Leftovers.new(world)
	var men: Array[Soldier] = []
	for i in Leftovers.MAX_BODIES + 3:
		var s := Soldier.new()
		s.world = world
		s.eid = 1000 + i
		s.life = Soldier.Life.DEAD
		s.dead_t = float(i)
		world.soldiers.append(s)
		world.entities[s.eid] = s
		men.append(s)
	men[0].stretcher_claimed = true  # (a medic is on his way: he stays)
	yard.tick(Leftovers.CHECK_S)
	check(not men[0].gone, "a man a stretcher is coming for was cleared")
	check(men[1].gone and men[2].gone and men[3].gone, "the longest dead are still there")
	check(not men[4].gone, "one inside the cap was cleared")
	eq(int(world.stats.get("body_cleared", 0)), 3, "bodies cleared")
	for s in men:
		s.free()
	world.free()
