extends UnitTest
## Each man's and squad's upkeep data lives in one native table (see
## SoldierBody); a handle's row goes back to the table when the handle goes.
## A reused row starts afresh, and a man still pointing at a squad's old row
## no longer reads it.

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
