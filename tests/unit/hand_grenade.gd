extends UnitTest
## A grenade in a player's own hand (HandGrenade) and his hands on it as he
## sees them (GrenadeHands).

const DT := 1.0 / 60.0


## Presses the key for `held` seconds: [how long till it left his hand, how much of the fuze was burnt by then].
func _thrown_after(held: float) -> Array:
	var it := HandGrenade.new()
	var now := 0.0
	it.asked(true, true)
	while now < 10.0:
		now += DT
		if it.run(DT, now < held):
			return [now, it.burnt, it.step]
	return []


func test_a_tap_throws_it_as_soon_as_the_pin_is_out() -> void:
	var out := _thrown_after(0.05)
	near(out[0], HandGrenade.PIN + HandGrenade.ARM, 0.03, "pin and throw")
	near(out[1], HandGrenade.ARM, 0.03, "hardly any of the fuze gone")


func test_held_it_burns_till_he_lets_go() -> void:
	var out := _thrown_after(2.5)
	near(out[0], 2.5 + HandGrenade.ARM, 0.04, "thrown as he lets go")
	near(out[1], 2.5 - HandGrenade.PIN + HandGrenade.ARM, 0.04, "and it's burnt since the pin came out")


func test_kept_too_long_it_goes_off_in_his_hand() -> void:
	var out := _thrown_after(20.0)
	near(out[0], HandGrenade.PIN + HandGrenade.FUZE, 0.04, "the whole fuze")
	eq(out[1], HandGrenade.FUZE, "nothing left of it")
	eq(out[2], HandGrenade.Step.NONE, "nor of the grenade")


func test_one_press_is_one_grenade() -> void:
	var it := HandGrenade.new()
	check(not it.asked(true, false), "none to throw")
	check(not it.asked(true, true), "and holding the key on asks for nothing new")
	it.asked(false, true)
	check(it.asked(true, true), "a fresh press does")
	for i in 200:
		it.run(DT, false)
	check(not it.busy(), "thrown, and his hands are his own")
	check(not it.asked(false, true) and it.asked(true, true), "and the next")


func test_it_flies_the_way_he_looks() -> void:
	var level := HandGrenade.thrown(Vector3.FORWARD)
	check(level.z < -15.0 and level.y > 2.0, "ahead and a little up (%s)" % level)
	check(HandGrenade.thrown(Vector3.DOWN).y < -10.0, "at his feet if that's where he's looking")


## Both sides', from the pouch to the arm coming down: nothing jumps, the pin is
## drawn, the lever goes, and it's gone from his hand at the end.
func test_his_hands_on_it() -> void:
	if not GrenadeHands.has():
		return  # (not in this build)
	for team in 2:
		var h := GrenadeHands.make(team)
		add_child(h)
		var heard: Array[String] = []
		h.sounded.connect(func(what: String) -> void: heard.append(what))
		var it := HandGrenade.new()
		it.begin()
		var last := Vector3.INF
		var most := 0.0
		var drawn := 0.0
		var lever_y := -INF
		while it.busy():
			it.run(DT, false)
			h.pose(DT, it, 0.0, 0.0, Vector2.ZERO)
			if not h.visible:
				break
			var at := h.thing.transform.origin
			if last != Vector3.INF:
				most = maxf(most, at.distance_to(last))
			last = at
			check(h.body.visible or it.step == HandGrenade.Step.AFTER, "in his hand till he throws it")
			if it.step == HandGrenade.Step.AFTER and it.t < 0.1:
				check(h._flies.visible and not h.body.visible, "and in the air from then on, not a frame without it")
			if h.lever.visible and h._flown > 0.0:
				var up := (h.thing.transform * h.lever.transform * Vector3(0.0, 0.03, 0.025)).y
				check(up > lever_y - 0.005, "the lever goes up, and not down past him again")
				lever_y = up
			if h.pin.visible:
				drawn = maxf(drawn, h.pin.position.length())
		check(most < 0.09, "the grenade never jumps (%.3f m in a frame)" % most)
		check(drawn > 0.1, "the pin comes away with his finger (%.2f m)" % drawn)
		eq(heard, ["own_frag_up", "own_pin", "own_spoon", "own_throw"] as Array[String], "heard in their turn")
		check(not h.visible, "and he has both hands back")
		h.queue_free()


## The battle's own grenade carries on from where the one he saw leave his hand had got to.
func test_the_real_one_takes_over() -> void:
	if not GrenadeHands.has():
		return  # (not in this build)
	var eye := Node3D.new()
	add_child(eye)
	eye.position = Vector3(3.0, 1.6, -2.0)
	var h := GrenadeHands.make(0)
	eye.add_child(h)
	var it := HandGrenade.new()
	it.begin()
	while it.step != HandGrenade.Step.AFTER or it.t < 0.05:
		it.run(DT, false)
		h.pose(DT, it, 0.0, 0.0, Vector2.ZERO)
	var at := h.handed_over() - eye.position
	check(at.z < -0.6 and at.z > -2.0, "on its way, full size in the world (%s)" % at)
	it.run(DT, false)
	h.pose(DT, it, 0.0, 0.0, Vector2.ZERO)
	check(not h._flies.visible and not h.body.visible, "and only the one of them is seen")
	# (and that one is the very grenade he held, no larger)
	var pr := Projectile.new()
	pr._tumbler = Node3D.new()
	pr._tumbler.add_child(MeshInstance3D.new())
	ProjectileModels.as_thrown(pr, h.likeness())
	var like := pr._tumbler.get_child(0) as MeshInstance3D
	check(pr._tumbler.get_child_count() == 1 and like.mesh == h.body.mesh and like.visible, "the same grenade goes on through the air")
	pr._tumbler.free()
	pr.free()
	eye.queue_free()


class Seen:
	extends SoldierModel
	var told: Array[bool] = []

	func draw_sidearm(out: bool) -> void:
		told.append(out)


## A host's own picture of him changes guns with him: nothing is sent to it that would say so.
func test_his_pistol_is_seen_on_the_host() -> void:
	var s := Soldier.new()
	s.utype = "rifleman"
	s.udef = Defs.UNITS["rifleman"]
	s.wdef = s.own_weapon()
	var seen := Seen.new()
	s.model = seen
	Sidearm.put(s, true)
	Sidearm.put(s, true)
	Sidearm.put(s, false)
	eq(seen.told, [true, false] as Array[bool], "drawn once and put by once")
	s.model = null
	seen.free()
	s.free()
