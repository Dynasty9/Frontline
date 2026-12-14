extends UnitTest
## The small human moments (Soldier): a nervous man's beat of hesitation
## under fire, a man kneeling by a friend killed beside him in the first
## quiet, a medic patching up a wounded man of the other side.


func _world() -> World:
	MapDims.N = 64
	MapDims.SIZE = 64.0
	MapDims.HALF = 32.0
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var world := World.new()
	world.has_view = false
	world.nav = Nav.new()
	world.rules = Rules.new(world)
	world.rng.seed = 4
	return world


func _man(world: World, eid: int, team: int, at: Vector3, pers: int) -> Soldier:
	var s := Soldier.new()
	s.world = world
	s.eid = eid
	s.team = team
	s.hp = 100.0
	s.max_hp = 100.0
	s.position = at
	s.sname = "Man%d" % eid
	s.pers = pers
	s._unpack_pers()
	world.add_child(s)
	world._hadd(s)
	world.entities[eid] = s
	return s


func test_a_nervous_man_under_fire_hesitates_a_moment_before_he_moves() -> void:
	var world := _world()
	var nervous := _man(world, 1, 0, Vector3.ZERO, Personality.pack(Personality.SCHOOL, -0.6, 0.0, 0.2, 0.0))
	var steady := _man(world, 2, 0, Vector3(3, 0, 0), Personality.pack(Personality.CAREER, 0.5, 0.1, 0.1, 0.5))
	eq(nervous.temper, Personality.NERVOUS, "a nervous man")
	for s in [nervous, steady]:
		s.suppression = 70.0
		SoldierTemperament.maybe_hesitate(s)
	check(nervous._hesit_t >= 0.3 and nervous._hesit_t <= 0.5, "he hesitates 0.3-0.5 s (%.2f)" % nervous._hesit_t)
	eq(steady._hesit_t, 0.0, "a steady man goes straight away")
	check(nervous._move_tick_work(0.1, 3.0), "while he hesitates he still counts as on his way")
	nervous._hesit_t = 0.0
	SoldierTemperament.maybe_hesitate(nervous)
	eq(nervous._hesit_t, 0.0, "not again for a while")
	nervous.suppression = 10.0
	nervous.hesit_next = 0.0
	SoldierTemperament.maybe_hesitate(nervous)
	eq(nervous._hesit_t, 0.0, "not when the fire's light")
	eq(int(world.stats.get("hesitate", 0)), 1, "counted once")
	world.free()


func test_a_man_goes_to_his_dead_friend_in_the_quiet_and_kneels() -> void:
	var world := _world()
	var mate := _man(world, 1, 0, Vector3.ZERO, Personality.pack(Personality.FARM, 0.1, 0.0, 0.3, 0.2))
	var friend := _man(world, 2, 0, Vector3(1, 0, 0), Personality.pack(Personality.CITY, 0.1, 0.0, 0.3, 0.2))
	mate.squad = Squad.new()
	mate.squad.world = world
	mate.buddy_id = friend.eid
	friend.life = Soldier.Life.DEAD
	SoldierTemperament.on_buddy_killed(mate, friend, false)
	eq(mate.mourn_id, friend.eid, "he means to go to him")
	eq(mate.buddy_id, -1, "his friend is gone")
	check(SoldierDowntime.start_mourn(mate), "in the quiet he goes")
	eq(mate.task, "mourn", "kneeling by him")
	SoldierDowntime.mourn_tick(mate, 0.1)
	eq(mate.task_phase, 1, "he's beside him, kneeling")
	mate._update_doing()
	eq(mate.doing_text().begins_with("Kneeling by"), true, "the label says so: '%s'" % mate.doing_text())
	for i in 70:
		SoldierDowntime.mourn_tick(mate, 0.1)
	eq(mate.task, "", "after a moment he gets up")
	eq(mate.mourn_id, -1, "and it's done")
	eq(int(world.stats.get("mourn", 0)), 1, "counted")
	# an order while he walks over, and he's back to it
	mate.mourn_id = friend.eid
	mate.position = Vector3(20, 0, 0)
	check(SoldierDowntime.start_mourn(mate), "sets out again")
	mate.squad.order_n += 1
	SoldierDowntime.mourn_tick(mate, 0.1)
	eq(mate.task, "", "an order: he leaves it")
	world.free()


func test_a_medic_patches_up_a_wounded_enemy_who_then_holds_his_fire() -> void:
	var world := _world()
	var medic := _man(world, 1, 0, Vector3.ZERO, Personality.pack(Personality.SCHOOL, 0.2, 0.0, 0.5, 0.3))
	medic.udef = {"medic": true}
	var enemy := _man(world, 2, 1, Vector3(1, 0, 0), Personality.pack(Personality.FARM, 0.0, 0.0, 0.0, 0.0))
	enemy.life = Soldier.Life.DOWNED
	enemy.bleed_max = 40.0
	enemy.bleed = 12.0
	var tries := 0
	while not SoldierDowntime.start_aid(medic) and tries < 20:
		tries += 1
	eq(medic.task, "aid", "he goes over to him")
	eq(enemy.aid_by, medic, "the wounded man sees him coming")
	SoldierDowntime.aid_tick(medic, 0.1)
	eq(medic.task_phase, 1, "beside him, working")
	for i in 200:
		if medic.task == "":
			break
		SoldierDowntime.aid_tick(medic, 0.1)
	eq(medic.task, "", "done")
	eq(enemy.bleed, enemy.bleed_max, "the bleeding's stopped")
	check(medic.mercy_done, "once a battle")
	eq(int(world.stats.get("mercy", 0)), 1, "counted")
	check(not SoldierDowntime.start_aid(medic), "not twice")
	# a man without a heart walks past
	var cold := _man(world, 3, 0, Vector3(0, 0, 2), Personality.pack(Personality.CITY, 0.3, 0.2, -0.7, 0.0))
	cold.udef = {"medic": true}
	enemy.aid_by = null
	for i in 20:
		check(not SoldierDowntime.start_aid(cold), "a cold medic leaves him")
	world.free()


func test_the_world_shows_a_feeling_to_every_client() -> void:
	var world := _world()
	var s := _man(world, 1, 0, Vector3.ZERO, Personality.NONE)
	world.emote(s, Personality.MOOD_LOVE)
	eq(int(world.stats.get("emote_sent", 0)), 1, "sent")
	world.free()
