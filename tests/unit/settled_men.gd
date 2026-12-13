extends UnitTest
## A settled man (at a halt, on no task, nothing on his hands) skips his
## whole tick on the ticks his fight tick is skipped, unless he's due to
## think. His fight ticks still come on the same ticks, on the same time, as
## they did when he ran every tick, and he gets his breath back as before.

const STEP := World.SIMULATION_STEP


func _man(world: World, eid: int) -> Soldier:
	var man := Soldier.new()
	man.world = world
	man.eid = eid
	man.life = Soldier.Life.ALIVE
	man.think_t = 100.0  # (not due to think in these tests)
	var enemy := Soldier.new()
	enemy.world = world
	man.target = enemy  # someone in his sights: not a man merely waiting
	man.fire_t = 1.0  # but his gun isn't ready: holding his fire, every second tick
	return man


func _done(man: Soldier) -> void:
	man.target.free()
	man.free()


func test_his_fight_ticks_come_as_before() -> void:
	var world := World.new()
	world.time = 50.0
	for eid in 6:
		var settled := _man(world, eid + 1)
		var plain := _man(world, eid + 1)
		var skipped := 0
		for tick in 24:
			var want := plain._fight_dt(STEP)
			var got := 0.0
			if settled._settled_tick(STEP):
				skipped += 1
			else:
				got = settled._fight_dt(STEP)
			check(is_equal_approx(got, want), "eid %d tick %d: fight tick on %f, as before %f" % [eid + 1, tick, got, want])
		eq(skipped, 12, "eid %d: every other tick settled" % (eid + 1))
		_done(settled)
		_done(plain)
	world.free()


func test_he_gets_his_breath_back_while_settled() -> void:
	var world := World.new()
	world.time = 50.0
	var man := _man(world, 1)
	man.posture = Soldier.Post.CROUCH
	man.stamina = 0.5
	var settled := 0
	for tick in 10:
		if man._settled_tick(STEP):
			settled += 1
		else:
			man._fatigue_tick(STEP)
			man._fight_dt(STEP)
	eq(settled, 5, "half his ticks settled")
	check(is_equal_approx(man.stamina, 0.5 + 0.06 * STEP * 10.0), "stamina %f after ten ticks" % man.stamina)
	eq(man.motion_velocity, Vector3.ZERO, "standing still")
	_done(man)
	world.free()


func test_a_man_due_to_think_or_busy_is_never_settled() -> void:
	var world := World.new()
	world.time = 50.0
	var cases := {
		"due to think": func(m: Soldier) -> void: m.think_t = STEP * 0.5,
		"on a task": func(m: Soldier) -> void: m.task = SoldierTask.HEAL,
		"moving off": func(m: Soldier) -> void: m._path_pending = true,
		"diving": func(m: Soldier) -> void: m.dive_t = 0.3,
		"busy with his hands": func(m: Soldier) -> void: m.act_t = 1.0,
		"down": func(m: Soldier) -> void: m.life = Soldier.Life.DOWNED,
		"about to fire": func(m: Soldier) -> void: m.fire_t = STEP,
	}
	for what in cases:
		var man := _man(world, 1)
		(cases[what] as Callable).call(man)
		var settled := 0
		for tick in 6:
			if man._settled_tick(STEP):
				settled += 1
			elif man.task.is_empty():
				man._fight_dt(STEP)  # (as _task_tick does)
		eq(settled, 0, "%s: never settled" % what)
		_done(man)
	world.free()
