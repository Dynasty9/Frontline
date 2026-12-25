extends UnitTest
## A man's look round for a target (Soldier._scan_work) is one native call
## (SightLines.search) for a man on foot who is no marksman: it must pick the
## same contacts, see the same ones and take the same target as the script's
## own search, in daylight and at night, through walls and smoke, at men
## standing, down and firing, and at vehicles light and heavy.


class TestCombat extends Combat:
	var test_space: PhysicsDirectSpaceState3D

	func space() -> PhysicsDirectSpaceState3D:
		return test_space


func _world() -> World:
	var w := World.new()
	w.has_view = false
	w.time = 30.0
	w.terrain = TerrainMap.new(w)
	w.fires = Fires.new(w)
	w.rng.seed = 5113
	for i in 260:
		var s := Soldier.new()
		s.world = w
		s.eid = i + 1
		s.team = i % 2
		s.utype = "mg" if i % 6 == 0 else "rifleman"
		s.position = Vector3(w.rng.randf_range(-60, 60), 0, w.rng.randf_range(-60, 60))
		s.life = [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD][i % 4]
		s.posture = [Soldier.Post.STAND, Soldier.Post.CROUCH, Soldier.Post.PRONE][i % 3]
		s.last_shot_t = 29.0 if i % 5 == 0 else 0.0
		s.rockets = 1 if i % 7 == 0 else 0
		w.entities[s.eid] = s
		w.add_child(s)
		w._register(s)
	for i in 12:
		var v := Vehicle.new()
		v.world = w
		v.eid = 1000 + i
		v.team = i % 2
		v.vkind = ["tank", "jeep", "apc"][i % 3] if Defs.VEHICLES.has("apc") else ["tank", "jeep"][i % 2]
		v.vdef = Defs.VEHICLES.get(v.vkind, Defs.VEHICLES["tank"])
		v.position = Vector3(w.rng.randf_range(-60, 60), 0.0, w.rng.randf_range(-60, 60))
		v.rotation.y = w.rng.randf_range(-PI, PI)
		w.entities[v.eid] = v
		w.add_child(v)
		w._register(v)
	return w


func _walls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 30:
		var b := StaticBody3D.new()
		b.collision_layer = 2
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(rng.randf_range(0.5, 5.0), rng.randf_range(0.5, 3.0), rng.randf_range(0.5, 5.0))
		cs.shape = box
		b.add_child(cs)
		b.position = Vector3(rng.randf_range(-60, 60), box.size.y * 0.5, rng.randf_range(-60, 60))
		add_child(b)


func _round(w: World, native: bool) -> Array:
	(w.combat as Combat).search_native = native
	var out := []
	for s: Soldier in w.soldiers:
		if s.life != Soldier.Life.ALIVE:
			continue
		s.target = null
		s._scan_work()
		var seen := []
		for e: Entity in s.vis_targets:
			seen.append(e.eid)
		out.append([s.eid, s.target.eid if s.target else -1, seen, s._near_d2])
	return out


func test_the_native_search_takes_what_the_script_takes() -> void:
	if not ClassDB.class_exists("SightLines"):
		return
	_walls()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var w := _world()
	var c := TestCombat.new(w)
	c.test_space = get_viewport().world_3d.direct_space_state
	w.combat = c
	w.perception = ClassDB.instantiate("PerceptionSearch")
	w._rebuild_uhash()
	check(c.can_search(), "the native search should be there to ask")
	var mismatches := 0
	for smoky in [false, true]:
		w.fires.smokes = [[Vector3(-10, 1.5, 5), 4.0], [Vector3(15, 1.2, -12), 3.0]] if smoky else []
		c.smoke_changed()
		var want := _round(w, false)
		c.smoke_changed()
		var got := _round(w, true)
		eq(got.size(), want.size(), "as many men looked round")
		var seen := 0
		var targets := 0
		for i in want.size():
			if got[i] != want[i]:
				mismatches += 1
				eq(got[i], want[i], "man %d (smoke %s)" % [want[i][0], smoky])
			seen += want[i][2].size()
			targets += 1 if want[i][1] >= 0 else 0
		check(seen > 50 and targets > 20, "the men should see some of their contacts (%d seen, %d targets)" % [seen, targets])
		# (and it was the native search that answered: one that fails falls
		# back to the script without a word, which the comparison can't see)
		var answered := 0
		for s: Soldier in w.soldiers:
			if s.life == Soldier.Life.ALIVE and not c.search(s, s.scan_eye(), s.sight_range(), 1.0, null, false, false).is_empty():
				answered += 1
		check(answered > 100, "the native search should answer for most men (%d did)" % answered)
	eq(mismatches, 0, "every man the same")
	w.free()
