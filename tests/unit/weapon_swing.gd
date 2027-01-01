extends UnitTest
## How his weapon moves with the rest of him (WeaponSwing), and what his free
## hand tells the others (HandSignal).


func test_it_moves_without_a_jump() -> void:
	var ways: Array[Callable] = [WeaponSwing.run, WeaponSwing.crawl, WeaponSwing.slide]
	for way in ways:
		var most := 0.0
		var last: Array[Vector3] = way.call(0.0, 1.0)
		for i in range(1, 200):
			# (a sprint turns his stride at about 14 rad/s, a crawl at under 4: this is 60 frames a second of it)
			var now: Array[Vector3] = way.call(fmod(i * (4.0 if way == ways[1] else 14.0) / 60.0, TAU * 2.0) if way != ways[2] else i / 60.0, 1.0)
			most = maxf(most, now[0].distance_to(last[0]))
			last = now
		check(most < 0.03, "%s: no jump, the wrap of his stride included (%.3f m in a frame)" % [way.get_method(), most])
		eq(way.call(1.3, 0.0), [Vector3.ZERO, Vector3.ZERO] as Array[Vector3], "%s: nothing of it when he isn't" % way.get_method())


func test_a_sprint_comes_down_on_each_foot() -> void:
	# (a foot lands as the phase passes a multiple of PI: `CommanderView._hear`)
	for foot in 4:
		var landed := WeaponSwing.run(foot * PI + 0.35, 1.0)[0].y
		var between := WeaponSwing.run(foot * PI + 0.35 + PI / 2.0, 1.0)[0].y
		check(landed < between - 0.03, "foot %d: down as it lands and up between" % foot)
	var left := WeaponSwing.run(PI * 1.5, 1.0)[0].x
	check(left < -0.03 and WeaponSwing.run(PI * 0.5, 1.0)[0].x > 0.03, "and from one side to the other")


func test_the_sights_arrive_level() -> void:
	for aim: float in [0.0, 1.0]:
		var off := WeaponSwing.shouldered(aim)
		check(off[0].length() < 0.0001 and off[1].length() < 0.0001, "aim %.0f: nothing left of the swing up" % aim)


func test_a_signal_ends_by_itself() -> void:
	var told := HandSignal.new()
	for what: String in HandSignal.SIGNALS:
		told.give(what)
		var frames := 0
		var most := 0.0
		var last := Vector3.ZERO
		while told.what != "" and frames < 200:
			var now := told.turn(1.0 / 60.0)[0]
			most = maxf(most, now.distance_to(last))
			last = now
			frames += 1
		check(frames > 30 and frames < 90, "%s: over in a second or so (%d frames)" % [what, frames])
		check(most < 0.01, "%s: the weapon doesn't jump under it (%.3f m)" % [what, most])
