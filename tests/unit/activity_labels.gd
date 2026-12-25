extends UnitTest
## What a man is doing (the label the players see) is worked out for some sixty
## men a tick. A man on no task, standing, walking or running, passes over the
## long lists of tasks and actions whole. Every task and every action must
## still give the label, and whom it names, that asking each in turn gave. And
## a man already down on the ground has nothing to settle.

const TASKS := ["", SoldierTask.HEAL, SoldierTask.RESCUE, SoldierTask.STRETCHER, SoldierTask.BUILD, SoldierTask.DEMOLISH,
	SoldierTask.MOURN, SoldierTask.FEED, SoldierTask.AID, SoldierTask.MAN, SoldierTask.RETREAT, SoldierTask.RESUPPLY,
	SoldierTask.ESCORT, SoldierTask.CAPTOR, SoldierTask.LIMP, SoldierTask.TUNNEL, SoldierTask.PILOT, SoldierTask.GRENADE_PICKUP,
	SoldierTask.SMOTHER, SoldierTask.GKICK, SoldierTask.BREACH, SoldierTask.BOARD, SoldierTask.DUGOUT, SoldierTask.THROW]


## His label as it was worked out before: [its number, whom or what it names].
func _as_before(s: Soldier) -> Vector2i:
	var ent := 0
	var d := 0
	match s.life:
		Soldier.Life.DOWNED:
			d = 27 if s.dragged_by != null or not s.carried_by.is_empty() else (18 if s.act == Soldier.Act.CRAWL else 17)
			if s.act == Soldier.Act.PISTOL:
				d = 26
		Soldier.Life.SURRENDER:
			d = 19
		Soldier.Life.CAPTIVE:
			d = 20
		Soldier.Life.HIDDEN:
			d = 22
		Soldier.Life.DEAD:
			d = 0
		_:
			match s.task:
				SoldierTask.HEAL:
					d = 9
				SoldierTask.RESCUE:
					d = 10
				SoldierTask.STRETCHER:
					d = 11
				SoldierTask.BUILD:
					d = 12
				SoldierTask.DEMOLISH:
					d = 55
				SoldierTask.MOURN:
					d = 56
				SoldierTask.FEED:
					d = 57
				SoldierTask.AID:
					d = 58
				SoldierTask.MAN:
					d = 13
				SoldierTask.RETREAT:
					d = 14
				SoldierTask.RESUPPLY:
					d = 15
				SoldierTask.ESCORT, SoldierTask.CAPTOR:
					d = 16
				SoldierTask.LIMP:
					d = 21
				SoldierTask.TUNNEL:
					d = 22
				SoldierTask.PILOT:
					d = 23
				SoldierTask.GRENADE_PICKUP:
					d = 31
				SoldierTask.SMOTHER:
					d = 45
				SoldierTask.GKICK:
					d = 46
				SoldierTask.BREACH:
					d = 48 if s.task_phase <= 1 else 47
			if d in Soldier._DOINGS_AT_ENTITY:
				ent = s.task_ent.eid if s.task_ent and not s.task_ent.gone else 0
			elif d == 13:
				ent = s.mounted.eid if s.mounted else (s.task_ent.eid if s.task_ent and not s.task_ent.gone else 0)
			if d == 0 or d == 13:
				match s.act:
					Soldier.Act.SHOOT:
						if d == 13:
							pass
						elif s.posture in Soldier._LEANS:
							d = 33
						elif s.blind:
							d = 43
						elif s._over():
							d = 42
						else:
							d = 3
					Soldier.Act.RELOAD:
						d = 6
					Soldier.Act.THROW:
						d = 7
					Soldier.Act.MELEE:
						d = 24
					Soldier.Act.LAUNCH:
						d = 29
					Soldier.Act.VAULT, Soldier.Act.CLIMB:
						d = 30
					Soldier.Act.DIVE, Soldier.Act.SLIDE:
						d = 34
					Soldier.Act.DAZED, Soldier.Act.FLUNG:
						d = 28
					Soldier.Act.IDLE_CHAT:
						d = 35
						ent = s.chat_with.eid if s.chat_with != null and is_instance_valid(s.chat_with) else 0
					Soldier.Act.IDLE_LAUGH, Soldier.Act.IDLE_SMOKE, Soldier.Act.IDLE_SIT, Soldier.Act.IDLE_STRETCH, Soldier.Act.IDLE_CHECK, Soldier.Act.IDLE_LOOK:
						d = 36 + (s.act - Soldier.Act.IDLE_LAUGH)
					Soldier.Act.KICK:
						d = 46
					Soldier.Act.COOK:
						d = 49
					Soldier.Act.WINDED:
						d = 51
					Soldier.Act.CHUTE:
						d = 53
					Soldier.Act.ROPE:
						d = 54
			if d == 0:
				if s.body.hit_dirt_t > 0.0 and s.act != Soldier.Act.DIVE:
					d = 50
				elif (s.flags & Soldier.F_PINNED) != 0:
					d = 5
				elif (s.flags & Soldier.F_NOAMMO) != 0:
					d = 25
				elif (s.flags & Soldier.F_SUPP) != 0:
					d = 4
				elif s.goal_kind == MoveGoal.COVER and s.is_moving() and s._shifting:
					d = 44
				elif s.squad and s.squad.ambush and s._target_valid(s.target):
					d = 52
				elif s.act == Soldier.Act.RUN:
					d = 2
				elif s.act == Soldier.Act.WALK:
					d = 1
				elif s.cover_type == Soldier.Cov.HIDE:
					d = 32
				elif s.cover_type != Soldier.Cov.NONE:
					d = 8
	return Vector2i(d, ent)


func _world() -> World:
	var w := World.new()
	w.srv = true
	w.has_view = false
	w.time = 50.0
	w.terrain = TerrainMap.new(w)
	return w


func _man(w: World, id: int) -> Soldier:
	var s := Soldier.new()
	s.world = w
	s.eid = id
	s.hp = 100.0
	w.add_child(s)
	return s


func _same(s: Soldier, what: String) -> void:
	var want := _as_before(s)
	s._update_doing_work()
	eq(Vector2i(s.doing, s.doing_ent), want, what)


func test_every_task_and_action_keeps_its_label() -> void:
	var w := _world()
	var s := _man(w, 1)
	var other := _man(w, 2)
	s.squad = Squad.new()
	s.squad.world = w
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for task: String in TASKS:
		for act: int in Soldier.Act.values():
			for k in 4:
				s.task = task
				s.act = act
				s.task_phase = k
				s.task_ent = other if k % 2 == 0 else null
				s.chat_with = other if k > 1 else null
				s.posture = rng.randi_range(0, 4)
				s.blind = rng.randf() < 0.3
				s.body.hit_dirt_t = 0.5 if rng.randf() < 0.2 else 0.0
				s.flags = [0, 0, Soldier.F_PINNED, Soldier.F_NOAMMO, Soldier.F_SUPP][rng.randi_range(0, 4)]
				s.cover_type = rng.randi_range(0, 3)
				s.goal_kind = MoveGoal.COVER if rng.randf() < 0.3 else ""
				s._path_pending = rng.randf() < 0.5
				s._shifting = rng.randf() < 0.5
				s.target = other if rng.randf() < 0.5 else null
				s.squad.ambush = rng.randf() < 0.3
				_same(s, "task '%s', act %d (%d)" % [task, act, k])
				seen[s.doing] = true
	s.task = ""
	for life: int in Soldier.Life.values():
		for act: int in Soldier.Act.values():
			s.life = life
			s.act = act
			_same(s, "life %d, act %d" % [life, act])
			seen[s.doing] = true
	check(seen.size() > 45, "a spread of labels: %d" % seen.size())
	w.free()


func test_a_man_settles_to_the_ground_as_before_and_then_stays() -> void:
	var w := _world()
	var s := _man(w, 1)
	s._gy_t = INF  # (the ground under him is as high as the test says)
	for floor_y: float in [0.0, -0.85, 1.3, 6.0]:
		for off: float in [0.0, 0.4, -0.4, 0.0001]:
			s._gy = floor_y
			s.position = Vector3(3.0, floor_y + off, 4.0)
			var want := s.position
			for i in 90:
				want.y = lerpf(want.y, floor_y, 1.0 - exp(-World.SIMULATION_STEP * 8.0))
				s._settle_y_work(World.SIMULATION_STEP)
				eq(s.position, want, "floor %.2f, from %.4f off it, step %d" % [floor_y, off, i])
	w.free()
