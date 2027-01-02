extends UnitTest
## What being shot at, hit and shelled does to the player on foot, in his own
## sight (UnderFire): how it builds, which way it knocks him, and how it goes.


func _run(u: UnderFire, secs: float, health := 1.0) -> void:
	for i in int(secs * 60.0):
		u.tick(1.0 / 60.0, health)


func test_rounds_going_past_press_on_him_and_it_lifts() -> void:
	var u := UnderFire.new()
	u.passed(7.0, 1.0)
	eq(u.press, 0.0, "a round well wide of him is nothing")
	u.passed(5.0, 1.0)
	var wide := u.press
	u.press = 0.0
	u.passed(0.5, 1.0)
	check(u.press > wide * 4.0 and wide > 0.0, "the nearer the worse (%.3f, %.3f)" % [u.press, wide])
	check(u.press < 0.3, "one round doesn't pin a man (%.2f)" % u.press)
	for i in 12:
		u.passed(1.0, 1.0, 1.1)
		_run(u, 0.1)
	check(u.press > 0.8, "a machine gun's burst does (%.2f)" % u.press)
	_run(u, 5.0)
	eq(u.press, 0.0, "and it lifts once they stop")
	u.free()


func test_he_ducks_away_from_a_round() -> void:
	var u := UnderFire.new()
	u.passed(0.5, 1.0)  # (on his right)
	var j := u.jolt(0.0)
	check(j.x < 0.0, "head down (%.4f)" % j.x)
	check(j.y > 0.0 and j.z > 0.0, "and to the left (%.4f, %.4f)" % [j.y, j.z])
	check(u.jolt(1.0).length() < j.length() * 0.5, "less with the rifle at his eye")
	for i in 40:
		u.passed(0.2, 1.0, 2.4)
	check(u.jolt(0.0).length() <= UnderFire.DUCK_MOST * 1.75, "a burst doesn't spin him")
	_run(u, 1.0)
	check(u.jolt(0.0).length() < 0.0005, "and he's back on his line")
	u.free()


func test_with_camera_shake_off_his_view_holds_still() -> void:
	var was: Variant = Settings.get_v("shake")
	Settings.v["shake"] = false
	var u := UnderFire.new()
	u.passed(0.3, 1.0)
	u.shaken(12.0, 1.5)
	_run(u, 0.05)
	eq(u.jolt(0.0), Vector3.ZERO, "no knock")
	u.show_it(true)
	check(not u.visible, "and no narrowing")
	u.hit(0.3)
	u.show_it(true)
	check(u.visible, "but a wound still shows")
	Settings.v["shake"] = was
	u.free()


func test_a_round_going_in_by_him_throws_earth_on_the_glass() -> void:
	var u := UnderFire.new()
	u.struck(1.0, Vector2(0.3, 0.9), Color.BROWN, 1.0, 0.1)
	_run(u, 0.05)
	eq(u.earth[0].z, 0.0, "not before it gets there")
	_run(u, 0.1)
	check(u.earth[0].z > 0.2, "then it does (%.2f)" % u.earth[0].z)
	near(u.earth[0].x, 0.3, 0.001, "where it struck")
	u.struck(1.0, Vector2.INF, Color.BROWN)
	_run(u, 0.05)
	eq(u.earth[1].z, 0.0, "but not from behind him")
	u.struck(UnderFire.STRIKE_R + 0.1, Vector2(0.5, 0.9), Color.BROWN)
	_run(u, 0.05)
	eq(u.earth[1].z, 0.0, "nor from too far off")
	_run(u, UnderFire.EARTH_STAYS)
	eq(u.earth[0].z, 0.0, "and it drops off")
	u.free()


func test_a_wound_shows_until_he_is_tended() -> void:
	var u := UnderFire.new()
	u.hit(0.2)
	var light := u.blood
	u.blood = 0.0
	u.hit(0.6)
	check(u.blood > light, "a worse wound bleeds more")
	_run(u, 12.0, 0.15)
	check(u.low > 0.6 and u.blood > 0.2, "badly hurt, it stays (%.2f, %.2f)" % [u.low, u.blood])
	eq(u.hurt, 0.0, "though the blink of it is gone")
	_run(u, 12.0, 1.0)
	eq(u.low + u.blood, 0.0, "patched up, his sight clears")
	u.show_it(true)
	check(not u.visible, "and nothing is drawn")
	u.free()


func test_a_shell_further_off_shakes_the_ground_when_it_gets_to_him() -> void:
	var u := UnderFire.new()
	u.shaken(UnderFire.tremor_reach(1.0) + 1.0, 1.0)
	_run(u, 0.5)
	eq(u._tremor, 0.0, "too far to feel")
	var d := 34.0
	u.shaken(d, 1.5)
	u.tick(0.02, 1.0)
	eq(u._tremor, 0.0, "not before its sound")
	_run(u, Sfx.travel_time_of(d))
	check(u._tremor > 0.0, "then the ground jumps")
	_run(u, 2.5)
	check(u._tremor < 0.0001, "and settles")
	u.free()


## His commander's view hands a hit on to it, with how much it took.
func test_a_hit_reaches_it() -> void:
	var cv := CommanderView.new()
	cv.pilot = Pilot.new()
	cv.under = UnderFire.new()
	cv.flinch(Vector3(1.0, 0.0, 0.0), 0.4)
	check(cv.under.hurt > 0.5 and cv.under.blood > 0.3, "the blink and the blood of it")
	cv.under.free()
	cv.pilot.free()
	cv.free()
