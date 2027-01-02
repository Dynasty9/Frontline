extends UnitTest
## A blow with the butt of a player's rifle (ButtStroke), and his hand on a wall
## as he goes over it (WallHand).

const DT := 1.0 / 60.0


func test_one_press_is_one_blow() -> void:
	var it := ButtStroke.new()
	check(not it.asked(true, false), "not if his hands are full")
	check(not it.asked(true, true), "nor for a key held down since")
	it.asked(false, true)
	check(it.asked(true, true), "a fresh press")
	var landed: Array[float] = []
	var now := 0.0
	while it.busy() and now < 5.0:
		now += DT
		if it.run(DT):
			landed.append(now)
		check(not it.asked(true, true), "and no second while it lasts")
	eq(landed.size(), 1, "one blow")
	near(landed[0], ButtStroke.LANDS, DT * 1.1, "as fast as that")
	near(now, ButtStroke.LASTS, DT * 1.1, "and his weapon back")


func test_a_long_tick_still_lands_it() -> void:
	var it := ButtStroke.new()
	it.asked(true, true)
	check(it.run(1.0), "the whole of it in one tick")
	check(not it.busy(), "and over")


## Whatever he carries, neither it nor his other hand jumps as he strikes or goes over a wall.
func test_nothing_jumps() -> void:
	for carried: String in ["rifle", "ak", "pistol"]:
		var h := CommanderHands.make_sidearm(0, "rifle") if carried == "pistol" else CommanderHands.make(0, carried)
		add_child(h)
		if h.support == null:
			h.queue_free()
			return  # (not in this build)
		for over: bool in [false, true]:
			var last := Vector3.INF
			var last_hand := Vector3.INF
			var most := 0.0
			var most_hand := 0.0
			var furthest := 0.0
			var u := -0.1
			while u < 0.8:
				u += DT
				var at := u if u >= 0.0 and u < (WallHand.LASTS if over else ButtStroke.LASTS) else -1.0
				h.over = at if over else -1.0
				h.strike = -1.0 if over else at
				h.pose(DT, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
				var gun := h.gun.position
				var hand := h.gun.transform * h.support.position
				if last != Vector3.INF:
					most = maxf(most, gun.distance_to(last))
					most_hand = maxf(most_hand, hand.distance_to(last_hand))
				last = gun
				last_hand = hand
				furthest = maxf(furthest, (h.support.position - h.holds.at.origin).length())
			var what := "%s, %s" % [carried, "over a wall" if over else "a blow"]
			check(most < (0.08 if over else 0.15), "%s: the gun goes %.3f m in a frame at most" % [what, most])
			check(most_hand < 0.14, "%s: his hand goes %.3f m in a frame at most" % [what, most_hand])
			if over:
				check(furthest > 0.15, "%s: his hand leaves it (%.2f m)" % [what, furthest])
		h.queue_free()


## A rifle's butt throws a man over further than a bullet does, and he's upright
## again in a second and a half.
func test_he_reels_from_it() -> void:
	var most := PackedFloat32Array()
	for blow: bool in [false, true]:
		var man := SkinnedRifleman.new()
		man.hit(Vector3(0.0, 0.0, -1.0), 0.8, blow)
		var over := 0.0
		for i in 90:
			over = maxf(over, -man.reaction.step(DT, man._rights).x)
		most.append(over)
		check(man.reaction.offset.length() < 0.01, "and upright again")
		man.free()
	check(most[1] > 0.5 and most[1] < 0.95, "%.2f rad over, the way he was hit" % most[1])
	check(most[0] < most[1] * 0.3, "a bullet only jolts him (%.2f)" % most[0])


## What he sees and hears of his own blow he sees as it lands, and the host's
## word of it isn't played over it a moment later; of any other man's, it is.
func test_his_own_blow_is_told_once() -> void:
	var fx := Fx.new()
	check(not fx._ahead_of(7), "someone else's blow")
	fx._struck = 7
	fx._struck_t = 0.9
	check(fx._ahead_of(7) and not fx._ahead_of(8), "his own, on that man")
	fx._struck_t = 0.0
	check(not fx._ahead_of(7), "and not for good")
	fx.free()
