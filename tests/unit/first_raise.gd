extends UnitTest
## His weapon coming up for the first time, and made ready (FirstRaise).

const DT := 1.0 / 60.0


func _raised(weapon: String, kit: PackedInt32Array, heard: Array[String]) -> CommanderHands:
	var h := CommanderHands.make(0, weapon, null, kit)
	add_child(h)
	if h.first != null:
		(h.pump.sounded if h.pump != null else h.change.sounded).connect(func(what: String) -> void: heard.append(what))
		h.first.begin()
	return h


func test_each_is_made_ready_its_own_way() -> void:
	var shotgun := Loadout.issued()
	shotgun[0] = 1
	for held: Array in [["rifle", Loadout.issued(), ["own_charge_back", "own_bolt_drop"]], ["ak", Loadout.issued(), ["own_charge_back", "own_charge_home"]], ["rifle", shotgun, ["pump_back", "pump_home"]]]:
		var heard: Array[String] = []
		var h := _raised(held[0], held[1], heard)
		if h.first == null:
			h.queue_free()
			return  # (not in this build)
		var most := 0.0
		var most_hand := 0.0
		var last := Vector3.INF
		var last_hand := Vector3.INF
		var drawn := 0.0
		for i in roundi(FirstRaise.LASTS / DT) + 40:
			h.pose(DT, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
			var hand := h.gun.transform * h.support.position
			if last != Vector3.INF:
				most = maxf(most, h.gun.position.distance_to(last))
				most_hand = maxf(most_hand, hand.distance_to(last_hand))
			last = h.gun.position
			last_hand = hand
			drawn = maxf(drawn, h.bolt.position.z)
		eq(heard, Array(held[2], TYPE_STRING, &"", null), "%s: heard in their turn" % h.carried)
		check(drawn > 0.05, "%s: the bolt goes back (%.3f m)" % [h.carried, drawn])
		near(h.bolt.position.z, 0.0, 0.001, "%s: and home" % h.carried)
		near(h.support.position.distance_to(h.holds.at.origin), 0.0, 0.002, "%s: his hand is back where it belongs" % h.carried)
		check(most < 0.03, "%s: it never jumps (%.3f m in a frame)" % [h.carried, most])
		check(most_hand < 0.05, "%s: nor does his hand (%.3f m)" % [h.carried, most_hand])
		h.queue_free()


func test_anything_else_ends_it() -> void:
	var heard: Array[String] = []
	var h := _raised("rifle", Loadout.issued(), heard)
	if h.first == null:
		h.queue_free()
		return
	for i in 20:
		h.pose(DT, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	h.pulled = true
	for i in 12:
		h.pose(DT, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	eq(h.first.much, 0.0, "his rifle's his own again")
	eq(heard.size(), 0, "and the handle never touched")
	h.queue_free()
