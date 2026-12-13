extends UnitTest
## A man with nothing happening round him runs his fight tick every
## QUIET_EVERY ticks on the time gathered meanwhile; anything at all puts him
## back on every tick at the next, with the time he'd gathered.


func _quiet_man(world: World) -> Soldier:
	world.time = 100.0
	var squad := Squad.new()
	squad.world = world
	var man := Soldier.new()
	man.world = world
	man.eid = 6  # (eid % 6 == 0: the first quiet tick he runs is the QUIET_EVERY-th)
	squad.add(man)
	return man


func test_a_quiet_man_runs_every_sixth_tick_on_the_time_gathered() -> void:
	var world := World.new()
	var man := _quiet_man(world)
	var dt := 1.0 / 30.0
	check(man._is_quiet(), "a man at a halt with nothing about is quiet")
	var ran: Array[float] = []
	for i in Soldier.QUIET_EVERY * 3:
		var f := man._fight_dt(dt)
		if f > 0.0:
			ran.append(f)
	eq(ran.size(), 3, "fight ticks in three rounds of quiet ticks")
	for f in ran:
		check(is_equal_approx(f, dt * Soldier.QUIET_EVERY), "each covers QUIET_EVERY ticks' time (%f)" % f)
	man.free()
	world.free()


func test_anything_happening_puts_him_back_on_every_tick_at_once() -> void:
	var world := World.new()
	var dt := 1.0 / 30.0
	var stimuli := {
		"a round cracking past": func(m: Soldier) -> void:
			m.suppression = 10.0
			m._supp_t = m.world.time,
		"a target": func(m: Soldier) -> void: m.target = m,
		"seen something": func(m: Soldier) -> void: m.vis_targets.append(m),
		"reloading": func(m: Soldier) -> void: m.reload_t = 1.0,
		"just fired": func(m: Soldier) -> void: m.last_shot_t = m.world.time,
		"rounds in the dirt": func(m: Soldier) -> void: m.hit_dirt_t = 0.5,
		"covering fire": func(m: Soldier) -> void: m.cf_until = m.world.time + 5.0,
		"squad covering fire": func(m: Soldier) -> void:
			m.wdef = {"range": 300.0}  # (on a spot in his reach: see holding_fire.gd)
			m.squad.cover_fire_pos = Vector3(100.0, 0.0, 0.0)
			m.squad.cover_fire_until = m.world.time + 5.0,
		"moving off": func(m: Soldier) -> void: m._path_pending = true,
	}
	# a man at a halt with nobody to shoot at and his rifle out of action
	# for the next few ticks: woken at once, then stepped every second tick
	var holding := ["reloading", "just fired"]
	for what in stimuli:
		var man := _quiet_man(world)
		eq(man._fight_dt(dt), 0.0, "%s: his first quiet tick is skipped" % what)
		(stimuli[what] as Callable).call(man)
		world.time += dt  # (the next tick: a squad weighs up its situation once a tick)
		check(not man._is_quiet(), "%s: no longer quiet" % what)
		check(is_equal_approx(man._fight_dt(dt), dt * 2.0), "%s: runs the next tick, on the skipped tick's time too" % what)
		world.time += dt
		if what in holding:
			# (he can't fire for a while yet: every second tick, see holding_fire.gd)
			eq(man._fight_every(), Soldier.ALERT_EVERY, "%s: and every second tick after, till he can fire" % what)
		else:
			check(is_equal_approx(man._fight_dt(dt), dt), "%s: and every tick after" % what)
		man.free()
	world.free()


## His squad in contact, but nothing near him: every second tick, on the time
## gathered; the first round that cracks past him and he's on every tick.
func test_a_man_waiting_in_a_fight_runs_every_second_tick() -> void:
	var world := World.new()
	var dt := 1.0 / 30.0
	var man := _quiet_man(world)
	man.eid = 4  # (his first waiting tick is skipped)
	man.squad.heard.append([Vector3.ZERO, world.time])
	man.suppression = 20.0  # (an old near miss, wearing off)
	check(not man._is_quiet(), "his squad heard fire: not quiet")
	eq(man._fight_every(), Soldier.ALERT_EVERY, "but waiting")
	var ran: Array[float] = []
	for i in 6:
		world.time += dt
		var f := man._fight_dt(dt)
		if f > 0.0:
			ran.append(f)
	eq(ran.size(), 3, "fight ticks in six waiting ticks")
	for f in ran:
		check(is_equal_approx(f, dt * 2.0), "each covers two ticks' time (%f)" % f)
	world.time += dt
	eq(man._fight_dt(dt), 0.0, "a waiting tick skipped")
	man._supp_t = world.time  # a round cracks past
	world.time += dt
	eq(man._fight_every(), 1, "fired on: every tick")
	check(is_equal_approx(man._fight_dt(dt), dt * 2.0), "runs at once, on the skipped tick's time too")
	man.target = man
	world.time += 2.0
	eq(man._fight_every(), 1, "a target in his sights: every tick")
	man.free()
	world.free()
