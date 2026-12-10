extends UnitTest
## What a tutorial asks of the mission machinery, on its own classes: a step
## that waits for something the player does (an order, or a report from his
## screen), the prompt that rides with it, a mission that can't be failed, and
## men who can't be killed while he's learning.

class Field extends World:
	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0

	func fx_event(_ev: Array) -> void:
		pass

	func send_msg(_team: int, _kind: String, _text: String, _ping = null) -> void:
		pass

	func push_props(_e: Entity, _props: Dictionary) -> void:
		pass

	func declare_winner(_team: int) -> void:
		pass

	func set_mission_info(_d: Dictionary) -> void:
		pass


const ME := 1  # the player's peer

var field: Field
var d: MissionDirector
var _made: Array = []


func before_each() -> void:
	super()
	field = Field.new()
	add_child(field)
	field.settings = {"players": {ME: {"team": 0}}}
	field.rng.seed = 7
	d = MissionDirector.new(field, "survey", null)
	_made = []


func after_each() -> void:
	for e in _made:
		if is_instance_valid(e):
			e.free()
	field.free()
	super()


func _state(id: String) -> int:
	return int(d.obj(id).state)


func _man(team: int) -> Soldier:
	var s := Soldier.new()
	s.world = field
	s.srv = true
	s.team = team
	s.hp = 100.0
	_made.append(s)
	return s


func test_do_completes_on_noted_order() -> void:
	d.add("flank", "Attack-move round the flank", "do", {"want": "assault"})
	d.start("flank")
	d.on_cmd(ME, {"t": "move"})
	d._evaluate(0.5)
	eq(_state("flank"), MissionDirector.ACTIVE, "a move isn't the order it waits for")
	d.on_cmd(ME, {"t": "assault"})
	d._evaluate(0.5)
	eq(_state("flank"), MissionDirector.DONE, "the attack-move is")


func test_do_ignores_notes_before_start() -> void:
	d.add("flank", "Attack-move round the flank", "do", {"want": "assault"})
	d.on_cmd(ME, {"t": "assault"})
	d.start("flank")
	d._evaluate(0.5)
	eq(_state("flank"), MissionDirector.ACTIVE, "an order given before the step began doesn't count for it")


func test_do_check_filters() -> void:
	d.add("far", "Move a long way", "do", {"want": "move", "check": func(c: Dictionary) -> bool: return float(c.get("x", 0.0)) > 10.0})
	d.start("far")
	d.on_cmd(ME, {"t": "move", "x": 2.0})
	d._evaluate(0.5)
	eq(_state("far"), MissionDirector.ACTIVE, "the wrong move")
	d.on_cmd(ME, {"t": "move", "x": 20.0})
	d._evaluate(0.5)
	eq(_state("far"), MissionDirector.DONE, "the right one")


func test_do_also_completes() -> void:
	var there := [false]
	d.add("train", "Train a section", "do", {"want": "train:rifle_squad", "also": func() -> bool: return there[0]})
	d.start("train")
	d._evaluate(0.5)
	eq(_state("train"), MissionDirector.ACTIVE, "nothing yet")
	there[0] = true
	d._evaluate(0.5)
	eq(_state("train"), MissionDirector.DONE, "the world already being so completes it, whatever was ordered")


func test_also_completes_any_kind() -> void:
	var there := [false]
	d.add("wall", "Move to the wall", "reach", {"pos": Vector3.ZERO, "also": func() -> bool: return there[0]})
	d.start("wall")
	d._evaluate(0.5)
	eq(_state("wall"), MissionDirector.ACTIVE, "nobody there, and nothing else to say it's done")
	there[0] = true
	d._evaluate(0.5)
	eq(_state("wall"), MissionDirector.DONE, "a step is done once what it was for has happened anyway")


func test_support_and_train_note_their_kind() -> void:
	d.on_cmd(ME, {"t": "support", "kind": "mortar"})
	d.on_cmd(ME, {"t": "train", "item": "rifle_squad"})
	eq(int(d.noted.get("support:mortar", 0)), 1, "support:mortar")
	eq(int(d.noted.get("train:rifle_squad", 0)), 1, "train:rifle_squad")


func test_tut_reports_whitelisted() -> void:
	d.on_cmd(ME, {"t": "tut", "did": "pan"})
	d.on_cmd(ME, {"t": "tut", "did": "win"})
	eq(int(d.noted.get("tut:pan", 0)), 1, "a pan is noted")
	check(not d.noted.has("tut:win"), "a report it doesn't know is not")


func test_foreign_peer_ignored() -> void:
	d.on_cmd(77, {"t": "assault"})
	check(d.noted.is_empty(), "somebody else's order is none of the mission's business")


func test_coach_in_info() -> void:
	var coach := {"title": "Attack-move", "text": "{attack_move} then click", "target": "card:Attack-move", "report": []}
	d.add("flank", "Attack-move round the flank", "do", {"want": "assault", "coach": coach})
	d.add("plain", "Wait", "timer", {"secs": 5.0})
	d.start("flank")
	d.start("plain")
	var rows: Array = d.info().objs
	eq(rows[0][8], coach, "the prompt rides with its objective")
	eq(rows[1][8], {}, "and an objective without one carries an empty one")


func test_safe_never_fails() -> void:
	d.safe = true
	field.time = 30.0
	d._evaluate(0.5)
	eq(d.over, 0, "a mission that can't be failed isn't, with nobody left")
	d.safe = false
	d._evaluate(0.5)
	eq(d.over, 2, "an ordinary one is")


func test_safe_hold_is_not_lost() -> void:
	d.safe = true
	d.add("hold", "Hold the village", "hold", {"pos": Vector3.ZERO, "secs": 90.0, "grace": 1.0})
	d.start("hold")
	var foe := _man(1)
	field.soldiers.append(foe)
	for i in 6:
		d._evaluate(0.5)
	eq(_state("hold"), MissionDirector.ACTIVE, "the enemy having it to himself doesn't end it")
	eq(d.over, 0, "nor the mission")


func test_spared_soldier_keeps_floor() -> void:
	var foe := _man(1)
	var mine := _man(0)
	field.spare_team = 0
	mine.take_damage(500.0, foe, Vector3.FORWARD)
	eq(mine.hp, field.spare_floor, "he's hurt down to the floor and no further")
	eq(mine.life, Soldier.Life.ALIVE, "and still on his feet")
	check(mine.suppression > 0.0, "though the hit still puts his head down")
	var other := _man(1)
	other.take_damage(500.0, mine, Vector3.FORWARD)
	check(other.hp <= 0.0 or other.life != Soldier.Life.ALIVE, "the other side gets no such favour")


func test_solo_missions_not_hostable() -> void:
	var keys: Array = MissionList.hostable().map(func(m): return String(m.key))
	check(not keys.is_empty(), "there are missions to host")
	check(not keys.has("tutorial"), "the tutorial is for one: it isn't offered to host")
	check(MissionList.playable().any(func(m): return String(m.key) == "tutorial"), "though it is there to play")


func test_step_supply_topped_up() -> void:
	var tm := TutorialMission.new()
	var fob := Structure.new()
	_made.append(fob)
	tm.ctx = {"fob": fob}
	fob.supply = 20.0
	tm._afford(100.0)
	eq(fob.supply, 100.0, "supply spent on something else is made up to what the step costs")
	fob.supply = 140.0
	tm._afford(100.0)
	eq(fob.supply, 140.0, "and left alone when there's enough")


func test_missed_fire_mission_comes_round_again() -> void:
	var tm := TutorialMission.new()
	field.time = 100.0
	check(not tm._fires_missed(d, true), "nothing called yet")
	d.on_cmd(ME, {"t": "support", "kind": "artillery"})
	check(not tm._fires_missed(d, true), "the shells are still on their way")
	field.time = 100.0 + TutorialMission.FIRES_WAIT + 1.0
	check(not tm._fires_missed(d, false), "the gun is gone: nothing to make up")
	check(tm._fires_missed(d, true), "the gun outlived the fire mission")
	check(not tm._fires_missed(d, true), "said once for each call")
