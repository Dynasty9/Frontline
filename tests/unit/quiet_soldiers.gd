extends UnitTest
## A man with nothing happening round him runs his fight tick every third tick
## on the time gathered meanwhile; anything at all puts him back on every
## tick at the next, with the time he'd gathered.


func _quiet_man(world: World) -> Soldier:
	world.time = 100.0
	var squad := Squad.new()
	squad.world = world
	var man := Soldier.new()
	man.world = world
	man.eid = 3  # (eid % 3 == 0: the first quiet tick he runs is the third)
	squad.add(man)
	return man


func test_a_quiet_man_runs_every_third_tick_on_the_time_gathered() -> void:
	var world := World.new()
	var man := _quiet_man(world)
	var dt := 1.0 / 30.0
	check(man._is_quiet(), "a man at a halt with nothing about is quiet")
	var ran: Array[float] = []
	for i in 9:
		var f := man._fight_dt(dt)
		if f > 0.0:
			ran.append(f)
	eq(ran.size(), 3, "fight ticks in nine quiet ticks")
	for f in ran:
		check(is_equal_approx(f, dt * 3.0), "each covers three ticks' time (%f)" % f)
	man.free()
	world.free()


func test_anything_happening_puts_him_back_on_every_tick_at_once() -> void:
	var world := World.new()
	var dt := 1.0 / 30.0
	var stimuli := {
		"suppressed": func(m: Soldier) -> void: m.suppression = 10.0,
		"a target": func(m: Soldier) -> void: m.target = m,
		"seen something": func(m: Soldier) -> void: m.vis_targets.append(m),
		"reloading": func(m: Soldier) -> void: m.reload_t = 1.0,
		"just fired": func(m: Soldier) -> void: m.last_shot_t = m.world.time,
		"rounds in the dirt": func(m: Soldier) -> void: m.hit_dirt_t = 0.5,
		"covering fire": func(m: Soldier) -> void: m.cf_until = m.world.time + 5.0,
		"squad covering fire": func(m: Soldier) -> void: m.squad.cover_fire_until = m.world.time + 5.0,
		"squad heard fire": func(m: Soldier) -> void: m.squad.heard.append([Vector3.ZERO, m.world.time]),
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
