extends UnitTest
## A man with nothing happening round him runs his fight tick every
## QUIET_EVERY ticks on the time gathered meanwhile, and thinks about half as
## often; anything at all puts him back on every tick at the next, with the
## time he'd gathered, and back to his usual pace of thinking.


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
		"squad covering fire": func(m: Soldier) -> void: m.squad.cover_fire_until = m.world.time + 5.0,
		"moving off": func(m: Soldier) -> void: m._path_pending = true,
	}
	for what in stimuli:
		var man := _quiet_man(world)
		eq(man._fight_dt(dt), 0.0, "%s: his first quiet tick is skipped" % what)
		(stimuli[what] as Callable).call(man)
		world.time += dt  # (the next tick: a squad weighs up its situation once a tick)
		check(not man._is_quiet(), "%s: no longer quiet" % what)
		check(is_equal_approx(man._fight_dt(dt), dt * 2.0), "%s: runs the next tick, on the skipped tick's time too" % what)
		world.time += dt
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



## Quiet, he thinks every 0.54-0.64 s; the moment something happens the
## slack comes off, and he thinks as soon as a man at the usual pace would.
func test_a_quiet_man_thinks_half_as_often_until_something_happens() -> void:
	var world := World.new()
	var dt := 1.0 / 30.0
	var man := _quiet_man(world)
	check(man._think_due(dt), "his first look is at once")
	var gap := 0
	while not man._think_due(dt):
		gap += 1
	check(gap * dt >= 0.24 + Soldier.QUIET_THINK_SLACK - dt and gap * dt <= 0.34 + Soldier.QUIET_THINK_SLACK + dt,
		"quiet: the next look is 0.54-0.64 s on (%f)" % (gap * dt))
	# a few ticks into his next wait, a round cracks past him
	for i in 3:
		check(not man._think_due(dt), "still waiting")
	man.suppression = 10.0
	man._supp_t = world.time
	var more := 0
	while not man._think_due(dt):
		more += 1
	check((3 + more) * dt <= 0.34 + dt, "fired on: he looks within the usual 0.24-0.34 s (%f)" % ((3 + more) * dt))
	# now not quiet: the usual pace, no slack
	gap = 0
	while not man._think_due(dt):
		gap += 1
	check(gap * dt <= 0.34 + dt, "and keeps the usual pace (%f)" % (gap * dt))
	man.free()
	world.free()
