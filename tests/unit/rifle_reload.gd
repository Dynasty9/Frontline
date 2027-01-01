extends UnitTest
## Changing a rifle's magazine in the player's own hands (RifleReload): two
## ways to do it on each rifle, every blow heard once and in order, both hands
## back where they were, and no longer over it than the host allows.


func _hands(weapon: String, empty: bool) -> CommanderHands:
	var h := CommanderHands.make_sidearm(0, "rifle") if weapon == "sidearm" else CommanderHands.make(0, weapon)
	add_child(h)
	h.empty = empty
	h.pose(0.016, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	return h


## One change from end to end at 60 frames a second: what was heard, in order.
func _through(h: CommanderHands, w: Dictionary) -> Array[String]:
	var heard: Array[String] = []
	h.change.sounded.connect(func(what: String) -> void: heard.append(what))
	h.reload_time = RifleReload.time(w, h.empty)
	var frames := ceili(h.reload_time * 60.0)
	var before := h.support.transform.origin
	var fastest := 0.0
	var bent := _bent(h)
	var snapped_by := 0.0
	for i in frames:
		h.pose(1.0 / 60.0, 0.0, 0.0, float(i) / frames, 0.0, 0.0, Vector2.ZERO)
		fastest = maxf(fastest, before.distance_to(h.support.transform.origin))
		before = h.support.transform.origin
		var now := _bent(h)
		for n in now.size():
			snapped_by = maxf(snapped_by, bent[n].angle_to(now[n]))
		bent = now
	check(snapped_by < 0.6, "nor do his arm and fingers (%.2f rad in a frame)" % snapped_by)
	check(fastest < 0.14, "his hand never jumps (%.3f m in a frame)" % fastest)
	return heard


## How his other hand's forearm and fingers are turned.
func _bent(h: CommanderHands) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for bone in h.support.skeleton.get_bone_count():
		out.append(h.support.skeleton.get_bone_pose_rotation(bone))
	return out


func test_each_blow_is_heard_once_and_in_order() -> void:
	if not FirstPersonArms.has():
		return  # (not in this build: the simple hands)
	for row: Array in [
		["rifle", false, ["own_mag_out", "own_mag_in"]],
		["rifle", true, ["own_mag_out", "own_mag_in", "own_bolt_drop"]],
		["ak", false, ["own_mag_out", "own_mag_in"]],
		["ak", true, ["own_mag_out", "own_mag_in", "own_charge_back", "own_charge_home"]],
		["sidearm", false, ["own_mag_out", "own_mag_in"]],
		["sidearm", true, ["own_mag_out", "own_mag_in", "own_slide_home"]],
	]:
		var h := _hands(row[0], row[1])
		var says := "%s, %s" % [row[0], "empty" if row[1] else "rounds left"]
		var heard := _through(h, Defs.WEAPONS[row[0]])
		check(heard.count("own_mag_drop") == (1 if row[1] or row[0] == "sidearm" else 0), "%s: only an empty one, or a pistol's, is let fall (%s)" % [says, heard])
		heard.erase("own_mag_drop")
		check(heard == Array(row[2], TYPE_STRING, "", null), "%s: %s" % [says, heard])
		h.empty = false
		h.pose(0.016, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		check(h.support.transform.is_equal_approx(h.holds.at), "%s: his hand is back on the handguard" % says)
		check(h.trigger_arm.transform.is_equal_approx(h.grip_at()), "%s: and the other on the grip" % says)
		check(h.magazine.transform == Transform3D.IDENTITY and h.magazine.visible and not h.change.old.visible, "%s: one magazine, in the rifle" % says)
		h.free()


## The M4's bolt stays back on an empty magazine till he slaps the catch; the
## AKM's is shut till he hauls it back.
func test_the_bolt_goes_home_on_the_new_magazine() -> void:
	if not FirstPersonArms.has():
		return
	var m4 := _hands("rifle", true)
	m4.pose(1.0, 0.0, 0.0, 0.6, 0.0, 0.0, Vector2.ZERO)
	check(m4.bolt.position.z > 0.05, "held back till the slap")
	m4.pose(1.0, 0.0, 0.0, 0.7, 0.0, 0.0, Vector2.ZERO)
	near(m4.bolt.position.z, 0.0, 0.001, "and home after it")
	m4.free()
	var akm := _hands("ak", true)
	akm.pose(1.0, 0.0, 0.0, 0.5, 0.0, 0.0, Vector2.ZERO)
	near(akm.bolt.position.z, 0.0, 0.001, "an AKM's bolt doesn't wait")
	akm.pose(1.0, 0.0, 0.0, 0.76, 0.0, 0.0, Vector2.ZERO)
	near(akm.bolt.position.z, RifleReload.BOLT_DRAWN, 0.002, "he hauls it all the way back")
	akm.free()


## A pistol's slide runs back with every round and stays there with the last,
## till his hand has been over it.
func test_the_slide_stays_open_on_the_last_round() -> void:
	if not FirstPersonArms.has():
		return
	var h := _hands("sidearm", false)
	var works := h.pistol
	h.fired()
	for i in 12:
		h.pose(1.0 / 60.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	near(works.slide.position.z, 0.0, 0.0005, "home again before the next")
	check(works.hammer.transform != Transform3D.IDENTITY, "and the hammer left cocked")
	h.fired()
	h.empty = true
	for i in 12:
		h.pose(1.0 / 60.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	near(works.slide.position.z, PistolWorks.SLIDE_BACK * PistolWorks.LOCKED, 0.0005, "caught open on the last")
	check(not works.top_round.visible, "nothing under it")
	h.pose(0.1, 0.0, 0.0, 0.6, 0.0, 0.0, Vector2.ZERO)
	check(works.slide.position.z > 0.04 and works.top_round.visible, "still open on the new magazine")
	h.pose(0.1, 0.0, 0.0, 0.78, 0.0, 0.0, Vector2.ZERO)
	near(works.slide.position.z, 0.0, 0.0005, "home as he lets it go")
	h.free()


func test_quicker_with_rounds_left() -> void:
	for weapon: String in ["rifle", "ak", "sidearm"]:
		var w: Dictionary = Defs.WEAPONS[weapon]
		check(RifleReload.time(w, false) < RifleReload.time(w, true) - 0.3, "%s: quicker with one up the spout" % weapon)
		check(RifleReload.time(w, true) <= float(w.reload), "%s: and empty, no longer than any rifleman's" % weapon)


## A look at his weapon ends by itself, or the moment he's asked for anything
## else, and leaves everything where it was.
## He leaves off wherever he's got to (a grenade, his pistol, a blow): the lot is
## eased down, never there one frame and back at the hip the next.
func test_left_off_halfway_it_never_jumps() -> void:
	if not FirstPersonArms.has():
		return
	for weapon: String in ["rifle", "ak", "sidearm"]:
		for got: float in [0.12, 0.35, 0.6, 0.72]:
			for empty: bool in [false, true]:
				var h := _hands(weapon, empty)
				var rest := h.gun.transform
				h.reload_time = 2.0
				for i in ceili(got * 120.0):
					h.pose(1.0 / 60.0, 0.0, 0.0, i / 120.0, 0.0, 0.0, Vector2.ZERO)
				var gun := h.gun.transform.origin
				var hand := (h.gun.transform * h.support.transform).origin
				var gun_by := 0.0
				var hand_by := 0.0
				for i in 15:
					h.pose(1.0 / 60.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
					var now := (h.gun.transform * h.support.transform).origin
					gun_by = maxf(gun_by, gun.distance_to(h.gun.transform.origin))
					hand_by = maxf(hand_by, hand.distance_to(now))
					gun = h.gun.transform.origin
					hand = now
				var what := "%s, %s, left off at %.2f" % [weapon, "empty" if empty else "rounds left", got]
				check(gun_by < 0.035, "%s: the weapon doesn't jump (%.3f m in a frame)" % [what, gun_by])
				check(hand_by < 0.09, "%s: nor his hand (%.3f m in a frame)" % [what, hand_by])
				check(h.gun.transform.origin.distance_to(rest.origin) < 0.02 and h.magazine.visible, "%s: and it's back as he holds it" % what)
				h.free()


func test_a_look_at_it_ends_at_once() -> void:
	if not FirstPersonArms.has():
		return
	for row: Array in [["rifle", false], ["rifle", true], ["sidearm", false], ["sidearm", true]]:
		var cut: bool = row[1]
		var h := _hands(row[0], false)
		var rest := h.gun.transform.basis
		h.look_over.ask()
		for i in (120 if cut else ceili(WeaponLook.LASTS * 60.0) + 20):
			h.pose(1.0 / 60.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
			if i == 40:
				check(h.gun.transform.basis.get_rotation_quaternion().angle_to(rest.get_rotation_quaternion()) > 0.7, "turned over to see its side")
		if cut:
			h.pulled = true
			for i in 60:
				h.pose(1.0 / 60.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
				if i == 12:
					check(h.look_over.much == 0.0, "a fifth of a second after the trigger he's done with it")
		check(h.look_over.at < 0.0 and h.look_over.much == 0.0, "it's over")
		check(h.gun.transform.basis.get_rotation_quaternion().angle_to(rest.get_rotation_quaternion()) < 0.05, "back as he holds it")
		check(h.support.transform.is_equal_approx(h.holds.at) and h.magazine.transform.is_equal_approx(Transform3D.IDENTITY), "his hand and the magazine too")
		h.free()


## An empty magazine shows no rounds at its lips; the one that takes its place does.
func test_an_empty_magazine_looks_empty() -> void:
	for weapon: String in ["rifle", "ak"]:
		var h := CommanderHands.make(0, weapon)
		add_child(h)
		if h.change == null:
			h.queue_free()
			return  # (not in this build)
		var rounds := h.magazine.get_node("Rounds") as Node3D
		var old_rounds := h.change.old.get_node("Rounds") as Node3D
		h.pose(0.016, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		check(rounds.visible, "%s: loaded" % weapon)
		h.empty = true
		h.pose(0.016, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		check(not rounds.visible, "%s: shot dry" % weapon)
		for i in 20:
			h.pose(0.016, 0.0, 0.0, i * 0.02, 0.0, 0.0, Vector2.ZERO)
		check(rounds.visible and not old_rounds.visible, "%s: a full one in his hand, the old one empty" % weapon)
		h.queue_free()
