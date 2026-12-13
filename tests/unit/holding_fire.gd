extends UnitTest
## A man at a halt who can't fire for the next two ticks runs his fight tick
## every second tick, on the time gathered meanwhile. That must never make
## a round late: whether his gun comes ready or his look over the wall comes
## due, the fight tick that acts on it runs on the very tick it would have
## run every tick.

const STEP := World.SIMULATION_STEP


func _man(world: World, eid: int) -> Soldier:
	var man := Soldier.new()
	man.world = world
	man.eid = eid
	var enemy := Soldier.new()
	enemy.world = world
	man.target = enemy  # someone in his sights: not a man merely waiting
	return man


## The tick on which a countdown that starts at `left` runs out, for a man
## whose fight tick runs as _fight_dt says, and for one on every tick.
func _due_ticks(man: Soldier, left: float, ducked: bool) -> Array:
	var every_tick := -1
	var t := left
	for tick in 200:
		t -= STEP
		if t <= 0.0:
			every_tick = tick
			break
	var throttled := -1
	if ducked:
		man.peek_t = left
	else:
		man.fire_t = left
	for tick in 200:
		var dt := man._fight_dt(STEP)
		if dt > 0.0:
			if ducked:
				man.peek_t -= dt
			else:
				man.fire_t -= dt
		if (man.peek_t if ducked else man.fire_t) <= 0.0:
			throttled = tick
			break
	return [every_tick, throttled]


func test_a_round_is_never_late() -> void:
	var world := World.new()
	world.time = 50.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var skipped := 0
	for trial in 300:
		var man := _man(world, trial + 1)
		var due := _due_ticks(man, rng.randf_range(0.001, 1.5), false)
		eq(due[1], due[0], "trial %d: his gun came ready on the same tick" % trial)
		if due[0] > 2:
			skipped += 1
	check(skipped > 100, "most trials wait long enough to skip ticks")


func test_his_look_over_the_wall_is_never_late() -> void:
	var world := World.new()
	world.time = 50.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for trial in 300:
		var man := _man(world, trial + 1)
		man.at_cover = true
		man.cover_type = Soldier.Cov.LOW
		man.peek_up = false
		man.fire_t = -1.0  # his gun's ready: it's the wall he's waiting on
		var due := _due_ticks(man, rng.randf_range(0.001, 1.5), true)
		eq(due[1], due[0], "trial %d: he came up on the same tick" % trial)


func test_a_man_about_to_fire_is_on_every_tick() -> void:
	var world := World.new()
	world.time = 50.0
	var man := _man(world, 1)
	man.fire_t = STEP * 1.5
	eq(man._fight_every(), 1, "his round is due within two ticks")
	man.fire_t = STEP * 3.0
	eq(man._fight_every(), Soldier.ALERT_EVERY, "his gun isn't ready for three ticks")
	man.path = [Vector3.ZERO, Vector3.ONE]
	man.path_i = 0
	eq(man._fight_every(), 1, "a man on the move is on every tick")


## Nobody in his sights yet, but an enemy in view: he may take him on any
## tick, so he stays on every tick.
func test_a_man_who_sees_an_enemy_is_on_every_tick() -> void:
	var world := World.new()
	world.time = 50.0
	var man := _man(world, 1)
	var enemy: Soldier = man.target
	man.target = null
	man.vis_targets.append(enemy)
	eq(man._fight_every(), 1, "an enemy in view")
	man.free()
	enemy.free()
	world.free()


## His squad lays covering fire: on a spot in his weapon's reach he may join
## in on any tick, so he stays on every tick; on one out of reach he never
## fires at it, so it doesn't keep him there.
func test_covering_fire_out_of_reach_does_not_keep_him_on_every_tick() -> void:
	var world := World.new()
	world.time = 50.0
	var man := _man(world, 1)
	var enemy: Soldier = man.target
	man.target = null
	man.wdef = {"range": 300.0}
	var squad := Squad.new()
	man.squad = squad
	squad.cover_fire_until = world.time + 5.0
	squad.cover_fire_pos = Vector3(200.0, 0.0, 0.0)
	eq(man._fight_every(), 1, "covering fire on a spot he reaches")
	squad.cover_fire_pos = Vector3(400.0, 0.0, 0.0)
	eq(man._fight_every(), Soldier.ALERT_EVERY, "covering fire on a spot out of his reach")
	man.free()
	enemy.free()
	world.free()
