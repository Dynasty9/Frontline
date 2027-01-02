extends UnitTest
## What a man's nerves do after a round, in the order a body does it.


func _at(part: NervousSystem.Part, mortal: bool, age: float) -> NervousSystem:
	var n := NervousSystem.new(part, mortal, 7)
	n.age = age
	return n


func test_the_struck_leg_lets_go_before_he_can_mean_anything() -> void:
	var n := _at(NervousSystem.Part.LEFT_LEG, false, 0.16)
	check(n.leg(0) < 0.2, "the struck leg has given (%.2f)" % n.leg(0))
	check(n.leg(1) > 0.9, "the other still holds him (%.2f)" % n.leg(1))
	eq(n.will(), 0.0, "and his hand hasn't moved yet")
	check(_at(NervousSystem.Part.LEFT_LEG, false, 0.5).will() > 0.9, "half a second on, it's going to the wound")


func test_a_head_shot_puts_him_out_at_once() -> void:
	var n := _at(NervousSystem.Part.HEAD, true, 0.06)
	eq(n.awake(), 0.0, "gone")
	eq(n.tone(), 0.0, "and limp")


func test_a_mortal_wound_fades_and_a_wounded_man_stays() -> void:
	var dying := _at(NervousSystem.Part.CHEST, true, 0.3)
	check(dying.awake() > 0.9, "still there at first")
	dying.age = dying.awake_for + 0.01
	eq(dying.awake(), 0.0, "then gone")
	var wounded := _at(NervousSystem.Part.BELLY, false, 25.0)
	check(wounded.awake() > 0.6, "a wounded man is dulled, not gone")
	wounded.expire()
	wounded.age += 2.0
	eq(wounded.awake(), 0.0, "until he dies of it")


func test_the_same_hit_is_the_same_everywhere() -> void:
	eq(NervousSystem.pick(NervousSystem.DOWNED, NervousSystem.roll(42, 3)), NervousSystem.pick(NervousSystem.DOWNED, NervousSystem.roll(42, 3)), "same man, same hit, same place")
	for table: Array in [NervousSystem.KILLED, NervousSystem.DOWNED, NervousSystem.HURT]:
		var all := 0.0
		for row: Array in table: all += float(row[1])
		near(all, 1.0, 0.001, "the shares add up")


func test_a_man_who_fights_on_is_over_it_soon() -> void:
	var f := HitReflex.new()
	f.take(NervousSystem.Part.LEFT_LEG, 1.0, Vector3.BACK)
	var lowest := 0.0
	for i in 60:
		f.step(1.0 / 60.0)
		lowest = minf(lowest, f.pelvis(0.0).y)
	check(lowest < -0.1, "his knee gave (%.2f m)" % lowest)
	check(f.clutching() > 0.5, "his hand went to it")
	f.busy = true
	for i in 30: f.step(1.0 / 60.0)
	eq(f.clutching(), 0.0, "and straight back to the rifle to fire")
	for i in 400: f.step(1.0 / 60.0)
	check(not f.active(), "it's over")
