extends UnitTest
## A rifle in a player's own hands (Gunplay): where his rounds may go, what
## they meet, and how the muzzle climbs and settles back (CommanderView).


func _man(at: Vector3, post := Soldier.Post.STAND) -> Soldier:
	var o := Soldier.new()
	o.position = at
	o.posture = post
	return o


func test_aimed_his_rounds_go_where_the_sight_is() -> void:
	near(Gunplay.cone(Soldier.Post.STAND, 1.0, 1.0, false, 1.0), 0.0, 0.0001, "at his eye, dead on, moving and firing")
	var still := Gunplay.cone(Soldier.Post.STAND, 0.0, 0.0, false, 0.0)
	check(still > 0.01, "from the hip they spread")
	check(Gunplay.cone(Soldier.Post.STAND, 0.0, 1.0, false, 0.0) > still, "more on the move")
	check(Gunplay.cone(Soldier.Post.STAND, 0.0, 0.0, false, 1.0) > still, "more in a burst")
	check(Gunplay.cone(Soldier.Post.STAND, 0.0, 0.0, true, 0.0) > still, "more in the air")
	check(Gunplay.cone(Soldier.Post.CROUCH, 0.0, 0.0, false, 0.0) < still, "less crouched")
	var dir := Vector3(0.3, 0.1, -1.0).normalized()
	for i in 40:
		var out := Gunplay.scatter(dir, still, i / 39.0, fmod(i * 0.37, 1.0))
		check(out.angle_to(dir) <= still + 0.0005, "never outside the cross on his glass")
	eq(Gunplay.scatter(dir, 0.0, 0.7, 0.2), dir, "no cone, no scatter")


## A magazine changed early is topped up to full, never past it.
func test_a_full_magazine_holds_a_magazine() -> void:
	var o := _man(Vector3.ZERO)
	o.gun_override = {"mag": 30, "range": 100.0}
	o.mag = 24
	o.reserve = 150
	o._finish_reload()
	eq([o.mag, o.reserve], [30, 144], "only the missing rounds taken")
	o.mag = 0
	o.reserve = 12
	o._finish_reload()
	eq([o.mag, o.reserve], [12, 0], "and no more than he has")
	o.free()


func test_a_round_meets_a_mans_body() -> void:
	var o := _man(Vector3(0.0, 0.0, -40.0))
	var eye := Vector3(0.0, 1.62, 0.0)
	var at := func(p: Vector3) -> Array: return Gunplay.strike(o, eye, (p - eye).normalized())
	var chest: Array = at.call(Vector3(0.0, 1.1, -40.0))
	eq(chest[1], 1.0, "the chest: a body shot")
	near(chest[0], 40.0, 0.5, "as far off as he is")
	eq(at.call(Vector3(0.0, 1.66, -40.0))[1], Gunplay.HEAD, "his head")
	check(not at.call(Vector3(0.0, 0.5, -40.0)).is_empty(), "his legs")
	check(at.call(Vector3(0.6, 1.1, -40.0)).is_empty(), "past his shoulder: a miss")
	check(at.call(Vector3(0.0, 2.1, -40.0)).is_empty(), "over his head: a miss")
	check(at.call(Vector3(0.0, 1.1, 40.0)).is_empty(), "nobody behind him")
	# running across: he's hit where the player still saw him, a moment back
	o.motion_velocity = Vector3(5.0, 0.0, 0.0)
	check(not at.call(Vector3(-0.55, 1.1, -40.0)).is_empty(), "where he was on the player's screen")
	check(not at.call(Vector3(0.0, 1.1, -40.0)).is_empty(), "and where he is")
	check(at.call(Vector3(0.7, 1.1, -40.0)).is_empty(), "not where he hasn't got to")
	o.free()
	# flat on the ground he shows next to nothing
	var flat := _man(Vector3(0.0, 0.0, -40.0), Soldier.Post.PRONE)
	check(Gunplay.strike(flat, eye, (Vector3(0.0, 1.1, -40.0) - eye).normalized()).is_empty(), "over a man lying down")
	check(not Gunplay.strike(flat, eye, (Vector3(0.0, 0.2, -40.0) - eye).normalized()).is_empty(), "into him")
	flat.free()


## A burst throws the muzzle up; let go, it comes back to where he was aiming,
## less whatever he pulled down himself.
func test_the_muzzle_climbs_and_settles_back() -> void:
	var w: Dictionary = Defs.WEAPONS.rifle
	for pulled: bool in [false, true]:
		var cv := CommanderView.new()
		cv.pilot = Pilot.new()
		var c := cv.pilot.controls
		var dt := 1.0 / 120.0
		var most := 0.0
		for n in range(1, 11):
			cv._climb_due += Gunplay.climb(w, n, true, Soldier.Post.STAND)
			cv._since_shot = 0.0
			for i in 9:
				var before := c.aim_pitch
				cv._climb(dt, w)
				cv._since_shot += dt
				most = maxf(most, c.aim_pitch - before)
		var top := c.aim_pitch
		check(top > deg_to_rad(1.5) and top < deg_to_rad(5.0), "ten rounds climb a few degrees (%.2f)" % rad_to_deg(top))
		check(most < deg_to_rad(0.2), "smoothly, no jump in one frame (%.2f)" % rad_to_deg(most))
		if pulled:
			cv.look(0.0, -top)
		for i in 240:
			cv._climb(dt, w)
			cv._since_shot += dt
		near(c.aim_pitch, 0.0, 0.002, "back where he aimed (pulled down by hand: %s)" % pulled)
		near(c.aim_yaw, 0.0, 0.002, "and not off to one side")
		cv.pilot.free()
		cv.free()


## A click shorter than a tick still fires, and the round goes where the sight
## was as he pulled the trigger, not where its own climb then took it.
func test_a_quick_click_counts_and_goes_where_he_aimed() -> void:
	var cv := CommanderView.new()
	cv.pilot = Pilot.new()
	var c := cv.pilot.controls
	c.aim_yaw = 0.4
	c.aim_pitch = 0.02
	cv._taps = PilotInput.FIRE
	cv._laid = Vector2(0.4, 0.02)
	c.aim_pitch = 0.03
	var sent := cv.hands_now()
	check(sent.has(PilotInput.FIRE), "the trigger is sent")
	near(sent.aim_pitch, 0.02, 0.0001, "with the sight as it was")
	var after := cv.hands_now()
	check(not after.has(PilotInput.FIRE), "once")
	near(after.aim_pitch, 0.03, 0.0001, "then as it is")
	# and on the host, two packets in one tick don't swallow it
	var s := Soldier.new()
	CommanderBody.take_hands(s, sent)
	CommanderBody.take_hands(s, after)
	check(s.ctl_taps & PilotInput.FIRE != 0, "kept for the tick")
	s.free()
	cv.pilot.free()
	cv.free()


## However the rifle jumps in a burst, his eye still looks through the sight's
## glass, where the lit dot is; and a case flies out of the side.
func test_the_sight_stays_round_the_mark_as_the_rifle_kicks() -> void:
	var h := CommanderHands.make(0, "rifle")
	if not h.reflex:
		h.free()
		return  # (no infantry pack in this build: no reflex sight)
	add_child(h)
	h.pose(1.0, 1.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	for i in 24:
		if i % 5 == 0:
			h.fired(1.0, 1.0)
		h.pose(1.0 / 60.0, 1.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		var seen := PackedVector2Array()
		for p in h.glass():
			seen.append(Vector2(p.x, p.y) / -p.z)
		check(Geometry2D.is_point_in_polygon(Vector2.ZERO, seen), "frame %d: the dot is in the glass" % i)
	check(h.flash.cases[1].visible, "an empty case in the air")
	h.free()


## The bolt behind the M4's open port runs back and home with each round, stays
## back on an empty magazine, and goes home on a new one; the trigger moves
## under his finger.
func test_the_rifles_works_move() -> void:
	near(ViewmodelRifle.bolt_at(0.0, 0.075), 0.0, 0.001, "home as the round goes")
	near(ViewmodelRifle.bolt_at(0.0225, 0.075), 1.0, 0.001, "all the way back")
	near(ViewmodelRifle.bolt_at(0.07, 0.075), 0.0, 0.001, "and home before the next")
	var h := CommanderHands.make(0, "rifle")
	if h.bolt == null:
		h.free()
		return  # (no infantry pack in this build)
	add_child(h)
	var finger := h.trigger_arm.skeleton.find_bone("Index2")
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	var waiting := h.trigger_arm.skeleton.get_bone_pose_rotation(finger)
	var around := h.support.skeleton.get_bone_pose_rotation(finger)
	h.fired(1.0, 0.0)
	h.pose(0.02, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	check(h.bolt.position.z > 0.04, "the bolt thrown back (%.3f)" % h.bolt.position.z)
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	near(h.bolt.position.z, 0.0, 0.001, "and home")
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	var set_to_fire := h.trigger_arm.skeleton.get_bone_pose_rotation(finger)
	check(set_to_fire.angle_to(waiting) > 0.5, "his finger comes off the receiver and onto the trigger to fire")
	h.pulled = true
	h.empty = true
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	near(h.bolt.position.z, ViewmodelRifle.BOLT_BACK, 0.001, "held back on an empty magazine")
	check((h.trigger.transform * (ViewmodelRifle.M4_TRIGGER + Vector3.DOWN * 0.02)).z > ViewmodelRifle.M4_TRIGGER.z + 0.003, "the trigger pulled back")
	near(h.trigger_arm.skeleton.get_bone_pose_rotation(finger).angle_to(set_to_fire), FirstPersonArms.PULL[1], 0.01, "by his finger")
	h.pose(0.1, 0.0, 0.0, 0.09, 0.0, 0.0, Vector2.ZERO)
	check(h.support.skeleton.get_bone_pose_rotation(finger).angle_to(around) > 0.2, "his other hand opens to let go of the handguard")
	h.pose(0.1, 0.0, 0.0, 0.5, 0.0, 0.0, Vector2.ZERO)
	near(h.bolt.position.z, ViewmodelRifle.BOLT_BACK, 0.001, "still back as he changes it")
	h.pose(0.1, 0.0, 0.0, 0.85, 0.0, 0.0, Vector2.ZERO)
	near(h.bolt.position.z, 0.0, 0.001, "let go on the new one")
	near(h.trigger_arm.skeleton.get_bone_pose_rotation(finger).angle_to(waiting), 0.0, 0.01, "his finger along the receiver again")
	h.free()


## The AKM's bolt goes home on an empty magazine; with the new one in, his
## trigger hand draws it back and lets it fly. A magazine changed early needs
## none of that, and his hand is on the grip again at the end either way.
func test_the_akms_bolt_is_drawn_by_hand() -> void:
	var h := CommanderHands.make(1, "ak")
	if h.bolt == null:
		h.free()
		return  # (no infantry pack in this build)
	add_child(h)
	var arm: Node3D = h.gun.get_node(^"RightArm")
	for emptied: bool in [true, false]:
		h.empty = emptied
		h.pose(0.2, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		var grip := arm.position
		near(h.bolt.position.z, 0.0, 0.001, "home, empty or not")
		h.pose(0.1, 0.0, 0.0, 0.5, 0.0, 0.0, Vector2.ZERO)
		h.empty = false  # (the new one is in)
		h.pose(0.1, 0.0, 0.0, 0.755, 0.0, 0.0, Vector2.ZERO)
		near(h.bolt.position.z, RifleReload.BOLT_DRAWN if emptied else 0.0, 0.001, "drawn back by hand: %s" % emptied)
		h.pose(0.1, 0.0, 0.0, 0.99, 0.0, 0.0, Vector2.ZERO)
		near(h.bolt.position.z, 0.0, 0.001, "and let go")
		near(arm.position.distance_to(grip), 0.0, 0.001, "his hand on the grip again")
	h.free()


## The rifle has weight: it's left behind as he sets off, sinks as he lands,
## hardly stirs at his eye, and comes back to rest where he holds it.
func test_the_rifle_has_weight() -> void:
	var h := CommanderHands.make(0, "rifle")
	add_child(h)
	var off := func(v: Vector3, aim: float) -> Vector3:
		h._going = Vector3.INF
		h._heft = Vector3.ZERO
		h._heft_v = Vector3.ZERO
		h._breath = 0.0
		h.pose(0.0, aim, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		var rest := h.gun.position
		h.weigh(0.016, Vector3.ZERO)
		for i in 6:
			h.weigh(0.016, v)
		h.pose(0.0, aim, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		return h.gun.position - rest
	check(off.call(Vector3(0.0, 0.0, -4.0), 0.0).z > 0.005, "left behind as he sets off")
	check(off.call(Vector3(3.0, 0.0, 0.0), 0.0).x < -0.005, "and as he steps to the right")
	check(off.call(Vector3(0.0, 4.0, 0.0), 0.0).y < -0.005, "sinking as the ground stops him")
	check(off.call(Vector3(0.0, 4.0, 0.0), 1.0).length() < 0.007, "hardly stirring at his eye")
	for i in 90:
		h.weigh(0.016, Vector3(0.0, 4.0, 0.0))
	near(h._heft.length(), 0.0, 0.001, "and back where he holds it")
	h.free()


## On another computer than the host's, his eyes go at an even pace between the
## host's words on where he is, however unevenly those come.
func test_his_eyes_dont_shiver_with_the_hosts_words() -> void:
	var path := SnapshotPath.new()
	var told := Vector3.ZERO
	var word := 0.0
	var i := 0
	var was := path.follow(told, 0.0)
	var least := INF
	var most := 0.0
	for frame in range(1, 433):  # three seconds at 144 a second, walking 5 m/s
		var now := frame / 144.0
		if now >= word:
			told = Vector3(word * 5.0, 0.0, 0.0)
			i += 1
			word += 0.05 + (0.004 if i & 1 == 0 else -0.004)
		var at := path.follow(told, 1.0 / 144.0)
		if now > 1.5:
			var speed := (at.x - was.x) * 144.0
			least = minf(least, speed)
			most = maxf(most, speed)
		was = at
	check(least > 3.2 and most < 6.8, "an even pace (%.1f to %.1f m/s)" % [least, most])
	check(told.x - was.x < 0.6, "and not far behind (%.2f m)" % (told.x - was.x))
	eq(path.follow(told + Vector3(20.0, 0.0, 0.0), 0.01), told + Vector3(20.0, 0.0, 0.0), "put elsewhere, he's there at once")


## The keys along the foot of the glass are there as he comes down, and gone
## once he's found his feet.
func test_the_keys_make_way_for_the_rifle() -> void:
	eq(CommanderHud.keys_shown(0.0), 1.0, "there as he lands")
	eq(CommanderHud.tape_fade(0.3), 1.0, "the compass is clear in the middle")
	eq(CommanderHud.tape_fade(1.0), 0.0, "and fades out at its ends")
	eq(CommanderHud.keys_shown(CommanderHud.KEYS_FOR), 1.0, "for a while")
	eq(CommanderHud.keys_shown(CommanderHud.KEYS_FOR + CommanderHud.KEYS_GO), 0.0, "then gone")


## The empty cases are the size of the real ones, closed at the head and open
## at the mouth, and leave the M4 by its port: over the magazine, not the trigger.
func test_the_cases_are_real_ones_out_of_the_port() -> void:
	for made: Array in [[ViewmodelCarbine.CASE_556, 0.0447, 0.0096], [ViewmodelCarbine.CASE_762, 0.0387, 0.0113]]:
		var size := ViewmodelCarbine.case(made[0]).get_aabb().size
		near(size.y, made[1], 0.0002, "as long as the cartridge's own")
		near(size.x, made[2], 0.0003, "and as thick")
	var h := CommanderHands.make(0, "rifle")
	if h.reflex:
		add_child(h)
		h.pose(1.0, 1.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		h.fired(1.0, 1.0)
		var from: Vector3 = h.gun.transform.affine_inverse() * h.flash.cases[1].position
		check(from.y > 0.12 and from.y < 0.155, "level with the bolt (%.3f)" % from.y)
		check(from.z < -0.09, "ahead of the trigger (%.3f)" % from.z)
		check(h.gun.has_node(^"Handle"), "with a charging handle across its back")
	h.free()


## Each round's flame is out again in a few frames; its smoke and its case stay
## in the air where they were as he turns, and the case is soon out of his way.
func test_what_comes_out_of_the_rifle_is_left_behind() -> void:
	var h := CommanderHands.make(0, "rifle")
	add_child(h)
	h.pose(1.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	h.fired(1.0, 0.0)
	h.pose(1.0 / 60.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	check(h.flash.star.visible and h.light.light_energy > 0.0, "the flame, and its light")
	var case := h.flash.cases[1]
	var before := case.position
	h.rotation.y = 0.5
	h.pose(0.0001, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	near(case.position.distance_to(before.rotated(Vector3.UP, -0.5)), 0.0, 0.01, "the case doesn't turn with his head")
	h.rotation.y = 0.0
	for i in 4:
		h.pose(1.0 / 60.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	check(not h.flash.star.visible and h.light.light_energy == 0.0, "out again")
	check(case.position.x > before.x + 0.15, "the case thrown clear to the right (%.2f)" % (case.position.x - before.x))
	h.pose(1.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	check(not case.visible, "and gone")
	h.free()


## The word of a man put down is under the cross from the hip, and out of the
## way of the sight with the rifle at his eye.
func test_a_man_down_isnt_written_over_the_sight() -> void:
	check(CommanderHud.down_at(900.0, 0.0, false, 1.0) > 0.0, "under the cross")
	check(CommanderHud.down_at(900.0, 1.0, false, 1.0) < -130.0, "above an open sight")
	check(CommanderHud.down_at(900.0, 1.0, true, 1.0) > 200.0, "below a scope's marks")


## What he picks in the barracks (Loadout): only what's in the lists counts,
## and the first of each is the rifle as issued.
func test_a_kit_is_what_the_lists_have() -> void:
	eq(Loadout.clean("rifle", null), Loadout.issued(), "no word: as issued")
	eq(Loadout.clean("rifle", [7, 2, 99, -1, 1.0, "x"]), PackedInt32Array([0, 2, 0, 0, 1, 0, 0, 0, 0]), "nonsense: as issued, slot by slot")
	eq(Loadout.clean("rifle", [2, 1, 0, 0, 0, 1, 1]), PackedInt32Array([0, 2, 1, 0, 0, 0, 0, 1, 1]), "a kit kept from before there was a weapon to choose")
	eq(Loadout.clean("rifle", [0, 2, 1, 0, 0, 1, 1, 1]), PackedInt32Array([0, 2, 1, 0, 0, 1, 0, 1, 1]), "and from before there was a stock")
	eq(Loadout.clean("rifle", [1, 2, 1, 2, 1, 1, 2, 1, 0]), PackedInt32Array([1, 0, 1, 0, 1, 0, 0, 1, 0]), "what doesn't go on a shotgun isn't hung on it")
	for rifle: String in ["rifle", "ak"]:
		var w: Dictionary = Defs.WEAPONS[rifle]
		var plain := Loadout.weapon(rifle, w, Loadout.issued())
		eq([plain.mag, plain.ammo, plain.reload, plain.snd], [w.mag, w.ammo, w.reload, w.snd], rifle + ": issued, it's the side's own")
		eq(Gunplay.handling(plain), Gunplay.handling(w), rifle + ": and handles as it does")
		for slot in Loadout.SLOTS:
			var ids := {}
			for it: Dictionary in Loadout.choices(rifle, slot):
				check(not ids.has(it.id) and it.name != "" and it.text != "", "%s %s %s: told once, in words" % [rifle, slot, it.id])
				ids[it.id] = true
			for n in range(1, Loadout.choices(rifle, slot).size()):
				check(not Loadout.changes(rifle, Loadout.issued(), slot, n).is_empty(), "%s %s %d: does something" % [rifle, slot, n])


func test_what_hangs_on_the_rifle_changes_it() -> void:
	var w: Dictionary = Defs.WEAPONS["rifle"]
	var kit := Loadout.issued()
	kit[Loadout.SLOTS.find("magazine")] = 2
	kit[Loadout.SLOTS.find("muzzle")] = 1
	kit[Loadout.SLOTS.find("grip")] = 1
	kit[Loadout.SLOTS.find("pouches")] = 1
	var his := Loadout.weapon("rifle", w, kit)
	eq([his.mag, his.ammo, his.snd], [40, 150, "quiet"], "a long magazine, fewer rounds, a suppressor")
	check(float(his.reload) > float(w.reload), "slower to change")
	check(float(Gunplay.handling(his)[2]) < float(Gunplay.handling(w)[2]), "it climbs less")
	check(float(Gunplay.handling(his)[1]) > float(Gunplay.handling(w)[1]), "and is slower to his eye")
	eq(w, Defs.WEAPONS["rifle"], "nobody else's rifle has changed")
	check(Gunplay.cone(Soldier.Post.STAND, 0.0, 0.0, false, 0.0, 0.68) < Gunplay.cone(Soldier.Post.STAND, 0.0, 0.0, false, 0.0), "a laser is truer from the hip")


## His kit goes to every player's computer with him, and comes back the same.
func test_his_kit_crosses_the_wire() -> void:
	var o := _man(Vector3.ZERO)
	var kit := PackedInt32Array([0, 1, 1, 0, 2, 1, 2, 2, 1])
	o.apply_props({"kit": kit})
	eq(o.loadout, kit, "taken")
	eq(o.get_props().get("kit"), kit, "and told on")
	var other := _man(Vector3.ZERO)
	check(not other.get_props().has("kit"), "nothing told of a man with none")
	o.free()
	other.free()


func _shotgun(slot := "", n := 0) -> PackedInt32Array:
	var kit := Loadout.issued()
	kit[0] = 1
	if slot != "":
		kit[Loadout.SLOTS.find(slot)] = n
	return kit


## A shotgun in his hands instead of his side's rifle: its own rounds, its own
## fittings, and the same whichever side he's on.
func test_a_shotgun_is_a_shotgun() -> void:
	for rifle: String in ["rifle", "ak"]:
		var own: Dictionary = Defs.WEAPONS[rifle]
		var w := Loadout.weapon(rifle, own, _shotgun())
		eq([w.mag, w.pellets, w.snd, w.shells], [8, 9, "shotgun", true], rifle + ": eight shells of nine pellets")
		var slug := Loadout.weapon(rifle, own, _shotgun("magazine", 1))
		eq([slug.pellets, slug.cart], [1, "12 gauge slug"], "or one slug")
		check(float(slug.spread) < float(w.spread) * 0.2 and float(slug.range) > float(w.range), "that flies truer and further")
		for slot in Loadout.SLOTS.slice(1, Loadout.RIFLE_SLOTS):
			for n in range(1, Loadout.choices(rifle, slot, _shotgun()).size()):
				check(not Loadout.changes(rifle, _shotgun(), slot, n).is_empty(), "%s %d: does something" % [slot, n])
	check(Loadout.weapon("rifle", Defs.WEAPONS.rifle, _shotgun("pouches", 1)).ammo < 60, "his pouches hold shells, not a rifleman's rounds")
	var shell := ViewmodelCarbine.case(ViewmodelCarbine.BUCK_12).get_aabb().size
	near(shell.y, 0.0692, 0.0003, "a fired 12 gauge shell's length")
	near(shell.x, 0.0222, 0.0003, "and its rim")


## The marksman's rifle of each side: a harder, heavier round for each pull of
## the trigger, through a scope, everything that hangs on it doing something.
func test_a_marksmans_rifle() -> void:
	for rifle: String in ["rifle", "ak"]:
		var own: Dictionary = Defs.WEAPONS[rifle]
		var kit := Loadout.issued()
		kit[0] = 2
		var held := Loadout.carried(rifle, kit)
		eq(held, {"rifle": "m110", "ak": "svd"}[rifle], rifle + ": its own side's")
		var w := Loadout.weapon(rifle, own, kit)
		check(bool(w.semi) and float(w.dmg) > float(own.dmg) * 1.5 and float(w.range) > float(own.range), held + ": hits harder, further off")
		check(float(w.dmg) * 2.0 >= 100.0 and float(w.dmg) < 100.0, held + ": two to the chest")
		check(float(Gunplay.handling(w)[1]) > float(Gunplay.handling(own)[1]) and float(Gunplay.handling(w)[2]) > float(Gunplay.handling(own)[2]), held + ": slower to his eye, and it kicks")
		check(Ballistics.CARTRIDGES.has(w.cart), held + ": its round flies as its own does")
		check(ViewmodelRifle.sights(held).has(Loadout.pick_id(rifle, kit, "sight")), held + ": a scope to look through")
		for slot in Loadout.SLOTS.slice(1, Loadout.RIFLE_SLOTS):
			for n in Loadout.choices(rifle, slot, kit).size():
				check(n == 0 or not Loadout.changes(rifle, kit, slot, n).is_empty(), "%s %s %d: does something" % [held, slot, n])
				var with := kit.duplicate()
				with[Loadout.SLOTS.find(slot)] = n
				check(slot != "sight" or ViewmodelRifle.sights(held).has(Loadout.pick_id(rifle, with, slot)), "%s %s %d: made to look through" % [held, slot, n])
	check(float(ViewmodelRifle.sights("m110")["scope6"].zoom) < CommanderHands.new().magnified, "the six-power is the closer")


## Through a scope: still, its glass is in the middle of the view and the whole
## picture's to be seen; kicked, the glass goes with the rifle and the picture
## goes black as far as his eye is off its line.
func test_a_scope_moves_with_the_rifle() -> void:
	for weapon: String in ["rifle", "m110", "ak", "svd"]:
		for sight: Dictionary in ViewmodelRifle.sights(weapon).values():
			if sight.get("optic", false):
				check(ResourceLoader.exists(ScopeView.BACKS % sight.mark), "%s: the back of its scope is drawn" % weapon)
	var made: Dictionary = ViewmodelRifle.sights("m110")["scope6"]
	var view := ScopeView.new()
	view.fit(made.mark, made)
	var still := Transform3D(Basis.IDENTITY, Vector3(0.0, -float(made.eye), float(made.aim_z)))
	view.place(still, made.eye, made.aim_z, made.at)
	check(view.at.length() < 0.001 and view.eye_off.length() < 0.001, "still: dead in the middle")
	check(view.seen() > 0.99, "and all of it to be seen")
	view.place(still.translated(Vector3(0.0, 0.004, 0.0)), made.eye, made.aim_z, made.at)
	check(view.at.y < -0.01, "kicked up: the glass goes up the view")
	check(view.eye_off.length() > 0.1, "and his eye's off its line")
	view.place(still.translated(Vector3(0.05, 0.0, 0.0)), made.eye, made.aim_z, made.at)
	check(view.seen() < 0.01, "knocked right off it: nothing but black")
	view.free()


## Shell by shell: empty, the first goes in at the port; then up the tube till
## it's full, he's out of them, or he'd rather shoot.
func test_it_is_loaded_a_shell_at_a_time() -> void:
	const S := ShellLoad.Step
	eq(ShellLoad.first(0), S.PORT, "empty: in at the port")
	eq(ShellLoad.first(3), S.RAISE, "not empty: rolled over")
	eq(ShellLoad.next(S.PORT, 1, 8, 20, false), S.RAISE, "then the tube")
	eq(ShellLoad.next(S.PORT, 1, 8, 20, true), S.NONE, "or he shoots it")
	eq(ShellLoad.next(S.SHELL, 7, 8, 20, false), S.SHELL, "one more")
	eq(ShellLoad.next(S.SHELL, 8, 8, 20, false), S.LOWER, "full")
	eq(ShellLoad.next(S.SHELL, 4, 8, 0, false), S.LOWER, "no more in his pouches")
	eq(ShellLoad.next(S.SHELL, 4, 8, 9, true), S.LOWER, "stopped to shoot")
	eq(ShellLoad.next(S.LOWER, 4, 8, 9, false), S.NONE, "and back at his shoulder")


## The player's own hands keep step with the host's word of it, a tenth of a
## second old and told ten times a second, and never go back.
func test_his_hands_keep_step_with_the_host() -> void:
	const DT := 1.0 / 60.0
	var host := [ShellLoad.first(0), 0.0, 0, 12]  # what he's at, how far through (s), in the gun, in his pouches
	var said := [[ShellLoad.Step.NONE, 0.0, 0, 12]]
	var hands := ShellLoad.new()
	var went: Array[ShellLoad.Step] = []
	var backward := 0
	for frame in 60 * 9:
		if host[0] != ShellLoad.Step.NONE:
			host[1] += DT
			if host[1] >= float(ShellLoad.TIME[host[0]]):
				if ShellLoad.adds(host[0]):
					host[2] += 1
					host[3] -= 1
				host[0] = ShellLoad.next(host[0], host[2], 8, host[3], false)
				host[1] = 0.0
		if frame % 6 == 0:
			var part: float = host[1] / float(ShellLoad.TIME[host[0]]) if host[0] != ShellLoad.Step.NONE else 0.0
			said.append([host[0], part, host[2], host[3]])
		var told: Array = said[maxi(said.size() - 2, 0)]
		var was := hands.u
		var at := hands.step
		hands.follow(DT, told[0], told[1], told[2], 8, told[3], false)
		if hands.step != at:
			went.append(hands.step)
		elif hands.u < was - 0.02 and not (hands.u < 0.1 and was > 0.9):
			backward += 1
	eq(host[2], 8, "full")
	eq(hands.step, ShellLoad.Step.NONE, "both done")
	eq(backward, 0, "his hands never jumped back")
	eq(went.slice(0, 3), [ShellLoad.Step.PORT, ShellLoad.Step.RAISE, ShellLoad.Step.SHELL], "in order")


## After each shot he hauls the pump back, the empty flies, and it's slammed
## home before the next; after the last it stays open for a shell dropped in.
func test_he_works_the_pump_after_every_shot() -> void:
	var h := CommanderHands.make(0, "rifle", null, _shotgun())
	if h.pump == null:
		h.free()
		return  # (no infantry pack in this build)
	add_child(h)
	var heard: Array[String] = []
	h.pump.sounded.connect(func(what: String) -> void: heard.append(what))
	var go := func(seconds: float) -> void:
		for i in ceili(seconds * 60.0):
			h.pose(1.0 / 60.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	go.call(0.5)
	var rest := h.support.position.z
	h.fired(3.0, 0.0)
	go.call(0.1)
	check(h.pump.back == 0.0 and not h.flash.cases[1].visible, "the shot first")
	go.call(0.26)
	check(h.pump.back > 0.95 and h.flash.cases[1].visible, "hauled back, the empty out")
	near(h.support.position.z - rest, ViewmodelRifle.PUMP_BACK, 0.006, "his hand with it")
	go.call(0.3)
	near(h.pump.back, 0.0, 0.001, "and home")
	check(ViewmodelRifle.PUMP_HOME < float(Defs.WEAPONS.shotgun.interval), "before he can fire again")
	eq(heard, ["pump_back", "pump_home"] as Array[String], "both heard, once")
	h.fired(3.0, 0.0)
	h.empty = true
	go.call(1.5)
	check(h.pump.back == 1.0, "the last: it stays open")
	heard.clear()
	for i in 90:
		var now := h.pump.load_now
		now.step = ShellLoad.Step.PORT if i < 78 else ShellLoad.Step.NONE
		now.u = i / 78.0 if i < 78 else 0.0
		h.empty = i < 78
		go.call(0.01)
	eq(heard, ["shell_drop", "pump_home"] as Array[String], "one dropped in and the pump slammed on it")
	near(h.pump.back, 0.0, 0.001, "shut")
	near(h.support.position.z, rest, 0.004, "his hand back where it was")
	h.free()
