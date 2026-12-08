class_name TutorialMission
extends RefCounted
## First Command: the tutorial. A new player takes a rifle squad up a lane
## through its first fight, and each step of it is one thing the game depends
## on, done once: look around, select, move into cover, win a firefight, flank
## with a second squad, call artillery, take a village, spend its supply on a
## third squad, hold against the counterattack. Every step waits until he has
## done it, the prompt beside it (HudCoach) points at what to use, and nobody
## of his can be killed until the last fight - so it can't be lost, and can't
## be got stuck in: a step is done by the world being as it would leave it,
## however that came about.
##
## Its ground is laid by hand on a small arena (ground), so it loads in a
## moment and every fight is where the camera already looks.

# The ground, south (the player's end) to north: all on the lane up the middle.
const START := Vector3(6, 0, 86)
const SECOND := Vector3(22, 0, 96)  # where the second squad comes up
const FOB := Vector3(46, 0, 104)
const BARRACKS := Vector3(26, 0, 112)
const WALL := Vector3(2, 0, 44)  # just this side of it
const FARM := Vector3(6, 0, -4)
const FLANK := Vector3(-34, 0, -2)  # round the farm's west side
const GUN := Vector3(4, 0, -62)
const VILLAGE := Vector3(0, 0, -120)
const DEFENCE := Vector3(0, 0, -138)  # the village's north edge
const NORTH := Vector3(0, 0, -1)
const ENEMY_START := Vector3(0, 0, -226)

# What the objectives panel says for each step (the tests know them by these).
const TEXT := {
	"look": "Look around",
	"select": "Select %s",
	"cover": "Move %s to the wall",
	"contact": "Win the firefight",
	"flank": "Clear the farm with %s",
	"fires": "Call artillery on the machine gun",
	"village": "Take the village",
	"reinforce": "Train a rifle squad",
	"defend": "Hold the village",
}
const ORDER := ["look", "select", "cover", "contact", "flank", "fires", "village", "reinforce", "defend"]

var ctx := {}
const FIRES_WAIT := 35.0  # s from the call to judging the fire mission: flight, and the rounds landing
var _did := {}  # (autopilot) what it has ordered for which step, and when
var _defending := {}  # (autopilot) the squads it has put into the defence


## The battlefield: both sides' bases as every map has them, and between them
## a wall, a farm, a gun position and a village up one lane.
static func ground(mg: MapGen) -> void:
	var w := mg.world
	var r := w.rules
	var h := MapDims.HALF
	var d0 := mg._spawn("depot", Vector3(0, 0, h - 14.0), 0.0, 0)
	var d1 := mg._spawn("depot", Vector3(0, 0, -(h - 14.0)), PI, 1)
	r.depots = [d0, d1]
	var f0 := mg._spawn("fob", FOB, 0.0, 0, {"sname": r.next_fob_name(0), "supply": 0.0})
	var f1 := mg._spawn("fob", Vector3(-150, 0, -(h - 40.0)), PI, 1, {"sname": r.next_fob_name(1), "supply": 0.0})
	r.register_start_fob(f0)
	r.register_start_fob(f1)
	for st in [d0, d1, f0, f1]:
		st.seen_mask = 3
	mg._spawn("barracks", BARRACKS, 0.0, 0)
	# the lane itself, from one end of the map to the other: past the end of
	# the wall and the farm's west side, and through the middle of the village
	var lane := [Vector3(0, 0, h - 14.0), Vector3(-6, 0, 124), Vector3(-15, 0, 66), Vector3(-15, 0, -40), Vector3(-5, 0, -92), VILLAGE + Vector3(0, 0, 10), VILLAGE + Vector3(0, 0, -30), Vector3(0, 0, -(h - 14.0))]
	w.roads[2] = [mg._smooth(lane)]
	w._rebuild_roads()
	# the wall across the lane: the first cover he's sent to
	mg._spawn("low_wall", WALL + Vector3(0, 0, -2.0), 0.0, -1, {"size": Vector3(22, 0.9, 0.5)})
	mg._spawn("crates", WALL + Vector3(15, 0, 1.0), 0.3, -1)
	# the farm: two houses and a yard wall, held by the picket
	mg._house(FARM + Vector3(-6, 0, -4), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	mg._house(FARM + Vector3(10, 0, -8), 7.0, 6.0, PI * 0.5, 1.0, false, 0.0)
	mg._spawn("low_wall", FARM + Vector3(2, 0, 6.0), 0.0, -1, {"size": Vector3(12, 0.8, 0.5)})
	# the gun: a nest behind earth-filled baskets, looking down the lane
	mg._spawn("hesco", GUN + Vector3(-5, 0, 2.5), 0.0, -1)
	mg._spawn("hesco", GUN + Vector3(5, 0, 2.5), 0.0, -1)
	# the village on the lane beyond: a handful of houses round its dump
	for hp: Array in [[Vector3(-16, 0, -6), 0.0], [Vector3(15, 0, -9), PI * 0.5], [Vector3(-14, 0, 12), 0.0], [Vector3(15, 0, 11), PI * 0.5], [Vector3(-13, 0, -22), 0.0], [Vector3(14, 0, -24), 0.0]]:
		var at: Vector3 = hp[0]
		mg._house(VILLAGE + at, 8.0, 6.0, float(hp[1]), 1.0, false, 0.0)
	mg._town_dump(VILLAGE + Vector3(7, 0, 1), 0.0, 0, "Aldern", VILLAGE)
	w.key_points.append({"pos": VILLAGE, "kind": "village"})
	# a few trees either side, so the lane reads as one
	for i in 14:
		var z := 70.0 - i * 21.0
		for sx: float in [-1.0, 1.0]:
			var p := Vector3(sx * (52.0 + mg.rng.randf_range(0.0, 26.0)), 0, z + mg.rng.randf_range(-6.0, 6.0))
			mg._spawn("tree", p, mg.rng.randf_range(0.0, TAU), -1)
	r.rebuild_network(0)
	r.rebuild_network(1)


func setup(d: MissionDirector) -> void:
	var w := d.world
	d.focus = START + NORTH * 10.0
	d.focus_yaw = Defs.yaw_of(NORTH)
	w.spare_team = d.side  # nobody of his goes down while he's learning
	var first := d.squad("rifle_squad", START, START + NORTH * 4.0)
	ctx = {"first": first.sid}
	for st in w.structures:
		if st.team == d.side and st.skind == "barracks":
			ctx["barracks"] = st
		elif st.team == d.side and st.skind == "fob":
			ctx["fob"] = st
		elif st.skind == "town":
			ctx["town"] = st
	# the picket in the farm: three men, enough to pin a squad, not to stop two
	var picket := w.new_squad(d.foe, d.ai_owner(d.foe), "fighter_cell")
	for i in 3:
		var man: Soldier = w.spawn("soldier", {"utype": "fighter", "team": d.foe, "owner": d.ai_owner(d.foe),
			"pos": w.nav.nearest_walkable(FARM + Vector3(i * 3.0 - 2.0, 0, 4.0)), "squad": picket.sid, "name": w.rules.random_name(d.foe)})
		picket.add(man)
	picket.order_defend(FARM + Vector3(1, 0, 4.0), -NORTH)
	ctx["picket"] = picket
	# the gun behind its baskets
	var nest: Structure = d.mg._spawn("mg_nest", GUN, Defs.yaw_of(-NORTH), d.foe)
	var gunner: Soldier = w.spawn("soldier", {"utype": "pkm", "team": d.foe, "owner": d.ai_owner(d.foe), "pos": nest.mount_pos() * Vector3(1, 0, 1), "yaw": nest.yaw})
	gunner.start_man(nest)
	# and a pair on the village itself
	var watch := w.new_squad(d.foe, d.ai_owner(d.foe), "fighter_cell")
	for i in 2:
		var man: Soldier = w.spawn("soldier", {"utype": "fighter", "team": d.foe, "owner": d.ai_owner(d.foe),
			"pos": w.nav.nearest_walkable(VILLAGE + Vector3(i * 4.0 - 2.0, 0, 6.0)), "squad": watch.sid, "name": w.rules.random_name(d.foe)})
		watch.add(man)
	watch.order_defend(VILLAGE + Vector3(0, 0, 6.0), -NORTH)

	d.add("look", TEXT.look, "do", {"want": "", "also": func() -> bool: return _looked(d)})
	d.add("select", TEXT.select % first.callsign(), "do", {"want": "tut:select"})
	d.add("cover", TEXT.cover % first.callsign(), "reach", {"pos": WALL, "r": 11.0, "need": 3, "also": func() -> bool: return _picket_gone() or _past_wall(d)})
	d.add("contact", TEXT.contact, "do", {"want": "contact:long_enough", "also": func() -> bool: return _picket_beaten()})
	d.add("flank", TEXT.flank, "clear", {"pos": FARM, "r": 24.0, "also": func() -> bool: return _picket_gone() or _past_farm(d)})
	d.add("fires", TEXT.fires, "destroy", {"pos": GUN, "eids": [gunner.eid], "r": 14.0})
	d.add("village", TEXT.village, "do", {"want": "", "pos": VILLAGE, "r": float(Defs.TOWN_RADIUS[0]), "also": func() -> bool: return _town_ours(d)})
	d.add("reinforce", TEXT.reinforce, "do", {"want": "", "also": func() -> bool: return _reinforced(d)})
	d.add("defend", TEXT.defend, "hold", {"pos": VILLAGE, "r": 36.0, "secs": 90.0})
	_coach(d)
	d.radio("Mercer: Sergeant Mercer, sir. The squad's yours. Have a look at the ground before we step off.")
	d.start("look", func():
		d.radio("Mercer: That's the lane. Farm ahead, village beyond it. Take hold of the squad.")
		d.start("select", func():
			d.radio("Mercer: Get us up to that wall, sir. Something solid in front of us before anything else.", WALL)
			d.start("cover", func(): _contact(d))))


## The prompts: what each step shows beside the thing it's about.
func _coach(d: MissionDirector) -> void:
	var first := int(ctx.first)
	_prompt(d, "look", {"title": "Look around", "target": "", "report": ["pan", "turn", "zoom"],
		"text": "Move the view with {pan}, turn it with {cam_turn_left} and {cam_turn_right}, and zoom with the mouse wheel."})
	_prompt(d, "select", {"title": "Take command", "target": "squad:%d" % first, "report": ["select"],
		"text": "Left-click one of your men, or drag a box round them."})
	_prompt(d, "cover", {"title": "Move into cover", "target": "ground", "report": [],
		"text": "Right-click behind the wall. The dots show where each man will go: green is good cover, yellow only hides him, red is open ground."})
	_prompt(d, "contact", {"title": "Suppression", "target": "", "report": [],
		"text": "Your squad fires back on its own. Men under fire keep their heads down and shoot badly: pin the enemy, and he can't hurt you."})
	_prompt(d, "fires", {"title": "Fire support", "target": "fires:artillery", "report": [],
		"text": "Click 155 mm Artillery, or press {support}. Then click the gun position."})
	_prompt(d, "village", {"title": "Take the village", "target": "ground", "report": [],
		"text": "Select both squads and right-click the village. Hold its ground with no enemy on it and it's yours."})
	_prompt(d, "defend", {"title": "Defend", "target": "card:Defend|ground", "report": [],
		"text": "Select your squads, press {defend}, then click the north edge of the village. Drag to face them toward the enemy."})


func _contact(d: MissionDirector) -> void:
	d.radio("Mercer: Contact front! Riflemen in the farm. Heads down, return fire.", FARM)
	# pinned or not, it moves on: nobody should sit in a firefight wondering
	# what he's meant to do about it
	d.after(20.0, func(): d.note("contact:long_enough"))
	d.start("contact", func():
		var second := d.squad("rifle_squad", SECOND, SECOND + NORTH * 4.0)
		ctx["second"] = second.sid
		# (named now it's here: a squad's callsign comes with it)
		d.obj("flank").text = TEXT.flank % second.callsign()
		_prompt(d, "flank", {"title": "Attack-move", "target": "card:Attack-move|squad:%d" % second.sid, "report": [],
			"text": "%s has come up behind you. Select it, press {attack_move}, and click beside the farm: they fight whatever they meet on the way." % second.callsign()})
		d.radio("Mercer: We've got their heads down. %s is up behind us, sir: send them round the left of the farm while we keep firing." % second.callsign(), FLANK)
		d.start("flank", func(): _gun(d)))


func _gun(d: MissionDirector) -> void:
	d.radio("Mercer: Farm's clear. There's a machine gun dug in up the lane and we're not walking into that. The battery's on call: use it.", GUN)
	d.support = ["artillery"]
	d.world.rules.support_ready[d.side]["artillery"] = 0.0
	_grant(d, float(Defs.SUPPORT.artillery.cost))
	d.start("fires", func():
		d.radio("Mercer: Gun's gone. Village is ahead: get both squads onto it and it's ours.", VILLAGE)
		d.start("village", func(): _reinforce(d)))
	_watch_fires(d)


func _reinforce(d: MissionDirector) -> void:
	var cost := float(Defs.SQUADS.rifle_squad.cost)
	_grant(d, cost + 50.0)
	var bk: Structure = ctx.get("barracks")
	_prompt(d, "reinforce", {"title": "Reinforce", "target": "card:Rifle Squad|struct:%d" % (bk.eid if is_instance_valid(bk) else 0), "report": [],
		"text": "A village you hold sends supply back to your base, and supply buys men. Click the barracks by your base, then Rifle Squad."})
	d.radio("Mercer: Aldern's ours, and its first lorry-load is in at the base. Supply buys men, sir: get another squad raised at the barracks.", BARRACKS)
	d.start("reinforce", func(): _defend(d))
	_watch_reinforce(d)


func _defend(d: MissionDirector) -> void:
	var w := d.world
	# the last fight is a real one, and a fair one: men who've been kept on
	# their feet at the last of their health go into it patched up, pouches
	# full, with their nerve back
	w.spare_team = -1
	for s in w.soldiers:
		if s.team == d.side and s.owner_peer in d.owners and s.life == Soldier.Life.ALIVE:
			s.hp = s.max_hp
			s.suppression = 0.0
			s.resupply(10.0)
	for sq in w.squads.values():
		if sq.team == d.side and sq.owner in d.owners:
			sq.morale = 100.0
	d.radio("Mercer: They're coming back for it. Get the squads on the north edge and dug in. Hold ninety seconds and the company's here.", DEFENCE)
	d.start("defend", func(): d.win("Aldern held. The squad's yours, sir."))
	d.after(10.0, func(): _raiders(d, ENEMY_START + Vector3(-20, 0, 0), 4))
	d.after(45.0, func(): _raiders(d, ENEMY_START + Vector3(24, 0, 0), 3))
	_watch_defence(d)


## The counterattack comes in two small parties: enough to make a fight of
## it to the end, not to overrun three squads on their first day.
func _raiders(d: MissionDirector, from: Vector3, n: int) -> void:
	var w := d.world
	var sq := w.new_squad(d.foe, d.ai_owner(d.foe), "fighter_cell")
	for i in n:
		var man: Soldier = w.spawn("soldier", {"utype": "fighter", "team": d.foe, "owner": d.ai_owner(d.foe),
			"pos": w.nav.nearest_walkable(from + Vector3(i * 2.0, 0, 0)), "squad": sq.sid, "name": w.rules.random_name(d.foe)})
		sq.add(man)
	sq.order_assault(VILLAGE, -NORTH)


## The defence can't be lost: down to its last few men, a relief squad comes
## up from the base (once).
func _watch_defence(d: MissionDirector) -> void:
	if ctx.get("relieved", false):
		return
	var standing := 0
	for s in d.world.soldiers:
		if s.team == d.side and s.owner_peer in d.owners and s.life == Soldier.Life.ALIVE:
			standing += 1
	# (or nobody of his is there at all, and the enemy is: the relief takes it back)
	var away: bool = d.ours_in(VILLAGE, 36.0) == 0 and d.foes_in(VILLAGE, 36.0) > 0
	if standing < 4 or away:
		ctx["relieved"] = true
		d.squad("rifle_squad", VILLAGE - NORTH * 34.0).order_assault(VILLAGE, NORTH)
		d.radio("Mercer: Third squad coming up behind you, sir. Hold on.", VILLAGE)
		return
	d.after(2.0, func(): _watch_defence(d))


## One fire mission is all the step's supply buys, and shells miss: if the
## gun has outlived a call, the battery is ready again and paid for, and
## Mercer says what else would do it.
func _watch_fires(d: MissionDirector) -> void:
	if int(d.obj("fires").state) != MissionDirector.ACTIVE:
		return
	if _fires_missed(d, true):
		d.world.rules.support_ready[d.side]["artillery"] = 0.0
		_afford(float(Defs.SUPPORT.artillery.cost))
		d.radio("Mercer: He's still firing, sir. The battery's ready again: put it right on the gun, or take the squads round him.", GUN)
	d.after(2.0, func(): _watch_fires(d))


## A fire mission was called, its shells have had time to land, and the gun
## (`standing`) is still there. True once for each call.
func _fires_missed(d: MissionDirector, standing: bool) -> bool:
	var calls := int(d.noted.get("support:artillery", 0))
	if calls > int(ctx.get("calls", 0)):
		ctx["calls"] = calls
		ctx["called_at"] = d.world.time
		ctx["told"] = false
		return false
	if calls == 0 or not standing or bool(ctx.get("told", true)):
		return false
	if d.world.time - float(ctx.get("called_at", 0.0)) < FIRES_WAIT:
		return false
	ctx["told"] = true
	return true


## Supply spent on something else (a second barracks, a line of sandbags)
## would leave the step with nothing to train a squad on, and a mission has
## no lorries to bring more: it's made up for as long as the step waits.
func _watch_reinforce(d: MissionDirector) -> void:
	if int(d.obj("reinforce").state) != MissionDirector.ACTIVE:
		return
	_afford(float(Defs.SQUADS.rifle_squad.cost))
	d.after(2.0, func(): _watch_reinforce(d))


## Make the base's supply up to what the step in hand costs.
func _afford(cost: float) -> void:
	var fb: Structure = ctx.get("fob")
	if is_instance_valid(fb) and fb.supply < cost:
		fb.supply = cost
		fb.net_dirty = true


## A step's prompt, numbered among the steps (the card shows "5 / 9").
func _prompt(d: MissionDirector, id: String, coach: Dictionary) -> void:
	coach["step"] = ORDER.find(id) + 1
	coach["of"] = ORDER.size()
	d.set_coach(id, coach)


## Supply at the player's base, for what the step in hand costs.
func _grant(d: MissionDirector, amount: float) -> void:
	var fb: Structure = ctx.get("fob")
	if is_instance_valid(fb):
		fb.supply += amount
		fb.net_dirty = true


func _looked(d: MissionDirector) -> bool:
	return d.noted.has("tut:pan") and d.noted.has("tut:turn") and d.noted.has("tut:zoom")


func _picket_beaten() -> bool:
	var sq: Squad = ctx.get("picket")
	var alive: Array = sq.alive_members()
	if alive.size() <= 1:
		return true
	var pinned := 0
	for m: Soldier in alive:
		if m.suppression >= 45.0:
			pinned += 1
	return pinned >= alive.size() - 1


## He's taken the squad on past the wall instead of up to it: the fight it
## was cover for has found him anyway.
func _past_wall(d: MissionDirector) -> bool:
	var sq: Squad = d.world.squads.get(int(ctx.first))
	return sq != null and not sq.members.is_empty() and sq.centroid().z < WALL.z - 8.0


## He's taken his squads on past the farm and left what's left of the picket
## behind him: the step it was teaching is behind him too.
func _past_farm(d: MissionDirector) -> bool:
	for sq in d.world.squads.values():
		if sq.team == d.side and sq.owner in d.owners and not sq.members.is_empty() and sq.centroid().z < FARM.z - 30.0:
			return true
	return false


func _picket_gone() -> bool:
	var sq: Squad = ctx.get("picket")
	return sq.alive_members().is_empty()


func _town_ours(d: MissionDirector) -> bool:
	var tn: Structure = ctx.get("town")
	return is_instance_valid(tn) and tn.team == d.side


func _reinforced(d: MissionDirector) -> bool:
	var bk: Structure = ctx.get("barracks")
	if not is_instance_valid(bk) or bk.gone:
		return true  # (nothing left to train at: don't hang on it)
	if not bk.queue.is_empty():
		return true
	var n := 0
	for sq in d.world.squads.values():
		if sq.team == d.side and sq.owner in d.owners:
			n += 1
	return n >= 3


# --- the autopilot: what a player would do, step by step --------------------------------

func drive(d: MissionDirector) -> void:
	var w := d.world
	var me: int = d.owners[0]
	var step := ""
	for id: String in ORDER:
		var o := d.obj(id)
		if not o.is_empty() and int(o.state) == MissionDirector.ACTIVE:
			step = id
			break
	if step == "":
		return
	var since: float = w.time - float(_did.get(step, w.time))
	var again: bool = _did.has(step)
	if again and not step in ["fires", "flank", "defend"]:
		return
	if not again:
		_did[step] = w.time
	var all := []
	for sq in w.squads.values():
		if sq.team == d.side and sq.owner in d.owners:
			all.append(sq.sid)
	match step:
		"look":
			for what: String in ["pan", "turn", "zoom"]:
				w.execute_cmd(me, {"t": "tut", "did": what})
		"select":
			w.execute_cmd(me, {"t": "tut", "did": "select"})
		"cover":
			w.execute_cmd(me, {"t": "move", "squads": [int(ctx.first)], "pos": WALL})
		"flank":
			if not again:
				w.execute_cmd(me, {"t": "assault", "squads": [int(ctx.get("second", ctx.first))], "pos": FLANK + Vector3(20, 0, 0), "face": Vector3(1, 0, 0)})
			elif since > 40.0 and not _did.has("flank_push"):
				# the flank went in and the last of the picket is still in the
				# farmyard: take both squads in on where he is
				var picket: Squad = ctx.get("picket")
				if not picket.alive_members().is_empty():
					_did["flank_push"] = w.time
					w.execute_cmd(me, {"t": "assault", "squads": all, "pos": picket.centroid(), "face": NORTH})
		"fires":
			if not again:
				w.execute_cmd(me, {"t": "support", "kind": "artillery", "pos": GUN})
			elif since > 30.0 and not _did.has("fires_assault"):
				# the shells missed him: go and get him
				_did["fires_assault"] = w.time
				w.execute_cmd(me, {"t": "assault", "squads": all, "pos": GUN, "face": NORTH})
		"village":
			w.execute_cmd(me, {"t": "assault", "squads": all, "pos": VILLAGE, "face": NORTH})
		"reinforce":
			var bk: Structure = ctx.get("barracks")
			w.execute_cmd(me, {"t": "train", "building": bk.eid, "item": "rifle_squad"})
		"defend":
			# (and the squad just raised at the barracks goes up to join them
			# when it's out of the door)
			var fresh := []
			for sid: int in all:
				if not _defending.has(sid):
					_defending[sid] = true
					fresh.append(sid)
			if not fresh.is_empty():
				w.execute_cmd(me, {"t": "defend", "squads": fresh, "pos": DEFENCE + Vector3(0, 0, 8.0), "face": NORTH})
