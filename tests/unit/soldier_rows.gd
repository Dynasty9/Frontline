extends UnitTest
## Each man's and squad's upkeep data lives in one native table (see
## SoldierBody); a handle's row goes back to the table when the handle goes.
## A reused row starts afresh, and a man still pointing at a squad's old row
## no longer reads it. Its flags show what its row holds, a running man
## gets out of breath, and nobody glides across the ground.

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


## At the end of his tick his body checks his posture against how far he
## went since his last (Soldier._posture_sanity): nobody glides across the
## ground lying down or standing idle.
func test_his_posture_is_checked_against_how_far_he_went() -> void:
	var man := SoldierBody.new()
	var dt := 1.0 / 30.0
	const END := 64  # (OWN_END)
	const CROUCH := 1
	const PRONE := 2
	const IDLE := 0
	const WALK := 1
	const RUN := 2
	const CRAWL := 11
	eq(man.own(PRONE, 0, -1, 0.0, 0.0, 0.0, 0.0, -99.0, Vector3.ZERO, IDLE, END, dt, 0.0), -1, "at a halt: as he was")
	var fixed: int = man.own(PRONE, 0, -1, 0.0, 0.0, 0.0, 0.0, -99.0, Vector3(0.05, 0.0, 0.0), IDLE, END, dt, 0.0)
	eq(fixed & 0xff, CROUCH, "moving at a walk: not lying down")
	eq(fixed >> 8, WALK, "and walking, not idle")
	fixed = man.own(CROUCH, 0, -1, 0.0, 0.0, 0.0, 0.0, -99.0, Vector3(0.25, 5.0, 0.0), IDLE, END, dt, 0.0)
	eq(fixed >> 8, RUN, "faster than a walk: running (however far he climbed)")
	eq(man.own(CROUCH, 0, -1, 0.0, 0.0, 0.0, 0.0, -99.0, Vector3(0.25, 5.0, 0.0), CRAWL, END, dt, 0.0), CROUCH | IDLE << 8,
			"a crouching man not crawling anywhere is idle")
	eq(man.own(CROUCH, 0, -1, 0.0, 0.0, 0.0, 0.0, -99.0, Vector3(9.0, 0.0, 0.0), IDLE, 0, dt, 0.0), -1,
			"not the end of his tick: nothing checked")
	man.life = 2  # (dead)
	eq(man.own(PRONE, 0, -1, 0.0, 0.0, 0.0, 0.0, -99.0, Vector3(20.0, 0.0, 0.0), IDLE, END, dt, 0.0), -1, "a dead man is left lying")


func test_a_hit_between_upkeep_and_fighting_leaves_both_clocks_alone() -> void:
	var man := SoldierBody.new()
	var dt := 1.0 / 30.0
	man.think_t = 0.5
	man.has_target = true
	check((man.upkeep_one(dt, TIME) & 1) != 0, "a man aiming is due to fight")
	man.flinch_t = 0.2
	eq(man.ready_fight(dt), -1.0, "the fresh hit takes priority")
	eq(man.think_t, 0.5, "no time consumed")
	man.flinch_t = 0.0
	eq(man.ready_fight(dt), dt, "the full tick remains")
	eq(man.think_t, 0.5 - dt, "think clock advances once")
	eq(man.ready_fight(dt), -1.0, "the same tick cannot run again")
