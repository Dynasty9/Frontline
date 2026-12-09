extends UnitTest
## Squad veterancy (Veterancy): experience to rank, what each rank is worth,
## and a squad earning it.


func test_experience_makes_rank_and_rank_is_worth_a_little() -> void:
	eq(Veterancy.rank_for(0.0), 0, "a new squad is green")
	eq(Veterancy.rank_for(Veterancy.XP_AT[1] - 0.1), 0, "just short of the first")
	eq(Veterancy.rank_for(Veterancy.XP_AT[1]), 1, "the first")
	eq(Veterancy.rank_for(Veterancy.XP_AT[3] * 5.0), Veterancy.TOP, "no further than the top")
	for r in range(1, Veterancy.TOP + 1):
		check(Veterancy.XP_AT[r] > Veterancy.XP_AT[r - 1], "each rank takes more")
		check(Veterancy.acc_mult(r) > Veterancy.acc_mult(r - 1), "shoots straighter")
		check(Veterancy.pin_bonus(r) > Veterancy.pin_bonus(r - 1), "pins later")
		check(Veterancy.drain_mult(r) < Veterancy.drain_mult(r - 1) and Veterancy.drain_mult(r) > 0.5, "holds together better, within reason")
	check(Veterancy.acc_mult(Veterancy.TOP) <= 1.2, "an elite squad is better, not a different game")
	eq(Veterancy.NAMES.size(), Veterancy.TOP + 1, "a name for every rank")
	check(absf(Veterancy.progress(Veterancy.XP_AT[1] + (Veterancy.XP_AT[2] - Veterancy.XP_AT[1]) * 0.5) - 0.5) < 0.001, "halfway to the next")
	eq(Veterancy.progress(9999.0), 1.0, "the top is full")


func test_a_squad_earns_its_rank_from_what_its_men_do() -> void:
	var world := World.new()
	world.has_view = false
	var q := Squad.new()
	q.world = world
	q.team = 0
	q.sid = 4
	var morale0 := SquadBrain.base_morale(q)
	var pin0 := q.pin_at()
	for i in 7:
		Veterancy.gain(q, Veterancy.XP_DOWN)
	eq(q.vet, 0, "seven men down is not quite it")
	Veterancy.gain(q, Veterancy.XP_FIGHT)
	eq(q.vet, 1, "and a fight come through makes it")
	eq(int(world.stats.get("vet_up_1", 0)), 1, "told once")
	check(SquadBrain.base_morale(q) > morale0, "its morale sits higher")
	check(q.pin_at() > pin0, "its men take more before they're pinned")
	Veterancy.gain(q, Veterancy.XP_VEHICLE * 10.0)
	eq(q.vet, Veterancy.TOP, "all the way")
	var q2 := Squad.new()
	q2.world = world
	q2.team = -1
	Veterancy.gain(q2, 999.0)
	eq(q2.vet, 0, "nobody's squad earns nothing")
	world.free()
