extends UnitTest
## Each man's and squad's upkeep data lives in one native table (see
## SoldierBody); a handle's row goes back to the table when the handle goes.
## A reused row starts afresh, and a man still pointing at a squad's old row
## no longer reads it. Its flags show what its row holds, and a running
## man gets out of breath.

const TIME := 50.0


func test_a_reused_row_starts_afresh() -> void:
	var a := SoldierBody.new()
	a.suppression = 40.0
	a.stamina = 0.2
	var row := a.slot()
	a = null
	var b := SoldierBody.new()
	eq(b.slot(), row, "the freed row is reused")
	eq(b.suppression, 0.0, "no suppression carried over")
	eq(b.stamina, 1.0, "fresh, not winded")


func test_a_man_doesnt_read_his_old_squads_row() -> void:
	var man := SoldierBody.new()
	var squad := SquadBody.new()
	squad.cover_fire_until = TIME + 10.0
	man.reach = 300.0  # (the fire goes where he stands)
	man.set_squad(squad)
	eq(man.fight_every(TIME), 1, "his squad's covering fire keeps him on every tick")
	squad = null
	var other := SquadBody.new()  # (gets the old squad's row)
	other.cover_fire_until = TIME + 10.0
	eq(man.fight_every(TIME), 6, "his squad gone, he's quiet: another squad's fire is not his")


func test_flags_show_what_his_row_holds() -> void:
	var man := SoldierBody.new()
	var squad := SquadBody.new()
	man.set_squad(squad)
	man.ammo_low = 54  # (a 180-round rifle)
	man.mag = 10
	man.reserve = 20
	man.suppression = 70.0
	man.last_shot_t = TIME - 0.3
	man.finish_one(TIME)
	eq(man.flags, Soldier.F_SUPP | Soldier.F_PINNED | Soldier.F_LOWAMMO | Soldier.F_SHOOTING, "pinned, low and firing")
	squad.set_leader(man)
	man.mag = 0
	man.reserve = 0
	man.suppression = 0.0
	man.finish_one(TIME + 1.0)
	eq(man.flags, Soldier.F_NOAMMO | Soldier.F_LEADER, "out of rounds, leading his squad")
	man.ammo_low = -1  # (a gun that never runs dry)
	squad.set_leader(null)
	man.finish_one(TIME + 1.0)
	eq(man.flags, 0, "nothing shows")


func test_a_freed_leader_is_nobodys() -> void:
	var squad := SquadBody.new()
	var man := SoldierBody.new()
	man.set_squad(squad)
	squad.set_leader(man)
	man = null
	var next := SoldierBody.new()  # (gets the old leader's row)
	next.set_squad(squad)
	next.finish_one(TIME)
	eq(next.flags & Soldier.F_LEADER, 0, "the man in his old row doesn't lead")


func test_a_running_man_tires() -> void:
	var man := SoldierBody.new()
	man.think_t = 100.0
	man.moving = true
	man.move_mode = 2  # (sprinting)
	man.upkeep_one(World.SIMULATION_STEP, TIME)
	check(is_equal_approx(man.stamina, 1.0 - 0.045 * World.SIMULATION_STEP), "stamina %f after a tick's sprint" % man.stamina)
	man.moving = false
	man.on_task = true
	man.work = 2  # (carrying a stretcher)
	man.upkeep_one(World.SIMULATION_STEP, TIME)
	check(is_equal_approx(man.stamina, 1.0 - 0.07 * World.SIMULATION_STEP), "stamina %f, the stretcher's weight too" % man.stamina)
