class_name MogadishuMission
extends MissionScript
## The Battle of Mogadishu, 3 and 4 October 1993: a raid that was meant to take
## half an hour. It follows what happened, in order: the ropes going down on
## four corners, the two men found in the house, the convoy that came to drive
## everyone home, the Black Hawk hit by a rocket and lost in an alley five blocks
## to the north-east, the fight through the roadblocks to reach it, the night spent in
## the houses round the wreck with the Little Birds firing over the roofs, the
## column that fought its way in after midnight, and the run at first light back
## down Hawlwadig Road to the armour waiting on National Street. About fifteen hours, told in about fifteen minutes.
##
## Nothing the player does saves the helicopter, as nothing did. What's left to
## them is everything after it: how the men get there, who holds which corner
## through the night, and how many come out.
##
## The voices on the radio are posts, not people: nobody's words are put in
## the mouths of the men who were there. Nobody on these streets is there to be
## shot at but the men with rifles. The ground is MogadishuMap's.

const NORTH := Vector3.FORWARD
const LOAD_UP := 70.0  # (s) the block is held while the prisoners are put aboard
const SHOT_DOWN := 34.0  # (s) into that, the Black Hawk is hit
const NIGHT := 190.0  # (s) held round the wreck before the column gets there
const FREEING := 45.0  # (s) it takes to cut the pilot free
const HOVER := 27.0  # (m) how high the Black Hawks circle over the block
const CIRCLE := 46.0  # (m) and how far out from the middle of it
const RUN_UP := 52.0  # (m) how far short of the wreck she's hit
## How many of the militia there are to fight at once, stage by stage.
const PRESS := {"raid": 12, "block": 21, "move": 23, "night": 26, "relief": 21, "free": 13, "out": 17}
## What comes, and how often: [squad, share].
const MOB := [["fighter_cell", 0.56], ["rpg_team", 0.2], ["pkm_team", 0.16], ["technical", 0.08]]
const TYRE_FIRE := 1.3  # (m) how far across a heap of burning tyres is
const WRECK_YAW := 1.35 - PI  # her tail toward Marehan Road
const NO_SPREAD := 2  # Fires.start_patch's generation that lights nothing further on
const REACHED := 8  # (men) from the block who have to get to the wreck
const CHARMED := 100000.0  # (hp) an aircraft that came home that day can't be lost here
const ARMOUR := 1.35  # how much more a man in a ballistic vest takes ...
const BARE := 0.7  # ... and one in a shirt
const HELD_UP := 9.0  # (s) a vehicle being led stops to fight before it drives on
const COLUMN := ["m48a5", "condor", "ranger_hmmwv", "condor", "m48a5", "condor", "condor", "m48a5", "ranger_hmmwv"]

var _worn := false
var _dusk := 1.0  # how long nightfall takes, against the usual (FL_DEBUG_MOGADISHU)
var hawks: Array[Vehicle] = []
var birds: Array[Vehicle] = []  # the two armed Little Birds
var lifts: Array[Vehicle] = []  # the two that bring the assault teams
var humvees: Array[Vehicle] = []
var trucks: Array[Vehicle] = []
var column: Array[Vehicle] = []
var stage := "raid"
var _first_in: Array[Soldier] = []  # everyone who came down the first ropes
var _doomed: Vehicle  # the Black Hawk that's going to be hit
var _hit := false
var _down_at := Vector3.INF
var _fell_from := Vector3.INF
var _rescue: Vehicle  # the one with the search and rescue team aboard
var _drop: Vehicle  # and the one that brings water and ammunition after dark
var _leaving := {}  # aircraft on their way off the map: eid -> where to
var _pour_t := 0.0
var _met := false
var _drives := {}  # vehicles being led through the streets by hand: eid -> [the places still to pass, whether to fight on the way]
var _drive_t := 0.0
var _held_up := {}  # and where each was last seen to move, and when
var _homeward: Array[int] = []  # the convoy, on its way out to the airfield
var _way := 0  # (autopilot) how far along the road the men have got


func setup(d: MissionDirector) -> void:
	d.focus = MogadishuMap.TARGET + Vector3(0, 0, 14)
	d.focus_yaw = Defs.yaw_of(NORTH)
	ctx = {"target": MogadishuMap.TARGET, "crash": MogadishuMap.CRASH, "rendezvous": MogadishuMap.RENDEZVOUS}
	_raiders(d)
	_convoy(d)
	_militia(d)
	_objectives(d)
	_open(d)
	_skip_to(d, OS.get_environment("FL_DEBUG_MOGADISHU"))


## (FL_DEBUG_MOGADISHU=crash|night|dawn|gate) Straight to that part of it, for
## looking at one scene without fighting through what comes before.
func _skip_to(d: MissionDirector, part: String) -> void:
	if part == "":
		return
	var at: Vector3 = {"crash": MogadishuMap.TARGET, "gate": MogadishuMap.RENDEZVOUS + Vector3(0, 0, -70)}.get(part, MogadishuMap.CRASH)
	for v: Vehicle in lifts + hawks:
		for s: Soldier in v.passengers.duplicate():
			s.riding = null
			s.unhide(_walk(d, at + Vector3(d.world.rng.randf_range(-18, 18), 0, d.world.rng.randf_range(-9, 9))))
		v.passengers.clear()
		v.fast_rope.wave_off()
	if part == "crash":
		d.after(3.0, func() -> void: _over_the_streets(d))
		return
	d.obj("house").state = MissionDirector.DONE
	stage = "move"
	d.after(1.0, func() -> void: _start_at(d, part))


func _start_at(d: MissionDirector, part: String) -> void:
	match part:
		"night":
			_dusk = 0.12
			d.mg._spawn("wreck", MogadishuMap.CRASH, WRECK_YAW, -1, _her_wreck(d))
			_reached(d)
		"dawn":
			for i: int in COLUMN.size():
				_next_in_column(d, i)
				column[i].position = _walk(d, _parked(i))
			_joined(d)
		"gate":
			_light_from(d, "coast_night", "coast_dawn", 0.1)
			_walk_out(d)
			d.after(6.0, func() -> void: _finish(d))


# --- the two sides ---------------------------------------------------------------------

## Where the four Black Hawks come from, each on a line of its own to its corner:
## Chalks One and Four are in from the west, clear of the Little Birds over the house.
const HAWKS_FROM: Array[Vector3] = [Vector3(-206, 30, -206), Vector3(-196, 30, -246), Vector3(28, 25, -220), Vector3(52, 30, -208)]
const HOME_LINES: Array[float] = [-172.0, -196.0, -124.0, -148.0, -100.0, -76.0]  # (z) the way out west of each: two Little Birds, four Black Hawks


## Two assault teams on the Little Birds' benches, four chalks of Rangers in
## the Black Hawks behind them, and two armed Little Birds to cover them all.
func _raiders(d: MissionDirector) -> void:
	var t := MogadishuMap.TARGET
	for i: int in 2:
		var v := _flown(d, "mh6j", Vector3(-60.0 + i * 15.0, 17.0 + i * 3.0, -242.0 + i * 13.0), t)
		_aboard(d, v, "mech_team")
		v.order_rope(Vector3(-98.0 + i * 16.0, 0, -94.4), t)
		lifts.append(v)
	for i: int in 4:
		var c: Vector3 = MogadishuMap.CORNERS[i]
		var v := _flown(d, "mh60l", HAWKS_FROM[i], c)
		_aboard(d, v, "para_section")
		_aboard(d, v, "mg_team")
		v.order_rope(c)
		hawks.append(v)
	for i: int in 2:
		birds.append(_bird(d, Vector3(-226.0, 40.0 + i * 8.0, 10.0 + i * 34.0), Vector3(-44.0 + i * 88.0, 0, 50.0), 24.0 + i * 9.0))
	_doomed = hawks[1]
	for v: Vehicle in lifts + hawks:
		_first_in.append_array(v.passengers)


## An aircraft already in the air, on its way somewhere.
func _flown(d: MissionDirector, kind: String, at: Vector3, to: Vector3) -> Vehicle:
	var ground := Vector3(at.x, 0, at.z)
	var way := Defs.flat(to - ground).normalized()
	# (the crews fly the plan: only the men and the armed Little Birds are the player's)
	var v := d.vehicle(kind, ground, Defs.yaw_of(way), d.side, d.ai_owner(d.side))
	v.position.y = d.world.ground_y(ground) + at.y
	v.velocity = way * float(v.vdef.speed) * 0.8
	v.rotor_rpm = 1.0
	v.lift_phase = TroopLift.Phase.HOLD
	v.flight_hold = v.position
	v.max_hp = CHARMED
	v.hp = CHARMED
	return v


func _bird(d: MissionDirector, at: Vector3, over: Vector3, above: float) -> Vehicle:
	var v := _flown(d, "ah6j", at, MogadishuMap.TARGET)
	v.flight_above = above  # (over the Black Hawks, which fly the plan and look out for nobody)
	v.owner_peer = d.next_owner()
	d.world.push_props(v, {"owner": v.owner_peer})
	v.order_move(MogadishuMap.TARGET + over)
	return v


## A squad of the player's, sitting in a vehicle.
func _aboard(d: MissionDirector, v: Vehicle, kind: String) -> Squad:
	var sq := d.squad(kind, v.position)
	sq.vet = Veterancy.TOP
	sq.vet_xp = Veterancy.XP_AT[Veterancy.TOP]
	for s: Soldier in sq.members:
		s.hp *= ARMOUR
		v.passengers.append(s)
		s.riding = v
		s.hide_in("vehicle", 9999.0, null)
	v._pax_changed()
	return sq


## The drive home: gun trucks front and back, five-tonners in the middle,
## waiting on Hawlwadig Road, just south of the hotel, for the word.
func _convoy(d: MissionDirector) -> void:
	var kinds := ["ranger_hmmwv", "ranger_hmmwv", "m923", "m923", "m923", "ranger_hmmwv", "ranger_hmmwv"]
	for i: int in kinds.size():
		var at := _on_hawlwadig(20.0 + i * 11.5, i)
		var v := d.vehicle(String(kinds[i]), _walk(d, at), Defs.yaw_of(NORTH), d.side, d.next_owner())
		v.order_stop()
		if kinds[i] == "m923":
			trucks.append(v)
		else:
			humvees.append(v)


## A place in a line of vehicles on Hawlwadig Road, `z` metres down it.
func _on_hawlwadig(z: float, i: int) -> Vector3:
	var way := MogadishuMap.WAY_OUT
	for k: int in way.size() - 1:
		if absf(way[k].x - way[k + 1].x) < 10.0 and z >= way[k].z and z <= way[k + 1].z:
			return Vector3(lerpf(way[k].x, way[k + 1].x, (z - way[k].z) / (way[k + 1].z - way[k].z)) + (0.8 if i % 2 == 0 else -0.8), 0, z)
	return Vector3(MogadishuMap.RENDEZVOUS.x, 0, z)


## The meeting's own guards, and the men who were already on the street with a
## rifle when the helicopters were heard.
func _militia(d: MissionDirector) -> void:
	var t := MogadishuMap.TARGET
	_posted(d, "fighter_cell", t + Vector3(0, 0, 1), NORTH)
	_posted(d, "rpg_team", Vector3(-55.0, 0, -80.0), Vector3.RIGHT)
	_posted(d, "fighter_cell", Vector3(-148.0, 0, -65.0), Vector3.RIGHT)
	_posted(d, "pkm_team", Vector3(-49.0, 0, -8.0), NORTH)
	_posted(d, "fighter_cell", Vector3(8.0, 0, -94.0), Vector3.LEFT)


## Men off the street: no vests, and nobody's ever taught them to shoot.
func _armed(d: MissionDirector, kind: String, at: Vector3) -> Squad:
	var sq := d.enemy(kind, at)
	for s: Soldier in sq.members:
		s.hp *= BARE
	return sq


func _posted(d: MissionDirector, kind: String, at: Vector3, face: Vector3) -> Squad:
	var sq := _armed(d, kind, at)
	sq.order_defend(at, face)
	return sq


# --- the battle --------------------------------------------------------------------------

func _objectives(d: MissionDirector) -> void:
	var crash := MogadishuMap.CRASH
	d.add("house", "Take the house on Hawlwadig Road", "clear", {"pos": MogadishuMap.TARGET, "r": 15.0, "afoot": true})
	d.add("block", "Hold the block while the prisoners are loaded", "hold", {"pos": MogadishuMap.TARGET + Vector3(4, 0, 0), "r": 48.0, "secs": LOAD_UP, "grace": 45.0, "mark": false,
		"fail_text": "The block is lost, and the prisoners with it."})
	d.add("reach", "Fight through to the crash site", "do", {"pos": crash, "r": 24.0, "want": "mogadishu:reached"})
	d.add("crew", "Keep the militia off the wreck", "guard", {"pos": crash, "r": 26.0, "grace": 60.0, "mark": false, "fail_text": "The crash site has been overrun."})
	d.add("night", "Hold the crash site through the night", "hold", {"pos": crash, "r": 38.0, "secs": NIGHT, "grace": 45.0, "mark": false, "fail_text": "The crash site has been overrun."})
	d.add("relief", "Hold on until the relief column breaks through", "do", {"pos": crash, "mark": false, "want": "mogadishu:relief"})
	d.add("free", "Cover the men cutting the pilot free", "hold", {"pos": crash, "r": 38.0, "secs": FREEING, "grace": 45.0, "mark": false, "fail_text": "The crash site has been overrun."})
	d.add("out", "Run for National Street, everyone together", "extract", {"pos": MogadishuMap.RENDEZVOUS, "r": 34.0, "frac": 0.7})
	d.add("prisoners", "Get the prisoners' truck out to the airfield road", "deliver", {"eids": [trucks[1].eid], "pos": MogadishuMap.BASE, "r": 36.0, "optional": true, "mark": false})
	d.add("birds", "Keep both Little Birds flying", "protect", {"eids": birds.map(func(v: Vehicle) -> int: return v.eid), "optional": true, "mark": false})


func _open(d: MissionDirector) -> void:
	scene(d, [
		# beside the first Little Bird as it goes in over the roofs, its men on the benches
		{"on": lifts[0].eid, "air": true, "secs": 4.4, "up": 0.9, "fov": 42.0, "path": "0,2,0,12.5,-4,2.5;4.4,0,0,9,-7,1.95"},
		# and among the Black Hawks behind it, the whole city under them
		{"on": hawks[0].eid, "air": true, "secs": 6.0, "up": 1.0, "fov": 46.0, "path": "0,0,0,27,-3,-2.45;6,0,0,21,-6,-1.95"},
		# in the street outside the house as they come to the hover and the ropes go down
		{"at": MogadishuMap.CORNERS[0], "secs": 7.6, "up": 8.0, "fov": 52.0, "path": "0,0,0,24.5,9,-0.04;7.6,0,0,20.5,11,-0.14"},
	], ["Mogadishu", "3 October 1993  1542 hours", "Hawlwadig Road", "Task Force Ranger"])
	d.radio("Command bird: All stations, this is the go. Assault teams on the house, Rangers on the four corners. Thirty minutes and we're home.", MogadishuMap.TARGET)
	d.start("house", func() -> void: _found(d))
	d.start("birds")
	d.after(20.0, func() -> void:
		d.radio("Chalk Four: We're down, but we're a block north of where we should be, and one man fell from the rope. He's hurt badly. He has to go out now.", MogadishuMap.CORNERS[1]))
	d.after(27.0, func() -> void:
		d.radio("Little Bird lead: Tyres burning at three, four junctions. That's them calling everybody in.", MogadishuMap.MARKET)
		_tyres(d, MogadishuMap.TYRES["raid"]))


## Both of them, upstairs, with a few others who'd only come for the meeting.
func _found(d: MissionDirector) -> void:
	stage = "block"
	var held: Array[Soldier] = []
	for i: int in 2:
		var at := _walk(d, MogadishuMap.TARGET + Vector3(-1.5 + i * 2.6, 0, 1.0))
		var s: Soldier = d.world.spawn("soldier", {"utype": "fighter", "team": d.foe, "owner": d.ai_owner(d.foe), "pos": at, "yaw": 0.0, "name": "Prisoner"})
		SoldierCaptivity.surrender(s)
		held.append(s)
	d.radio("Assault team: House is ours. We have both of them, alive. Bring the trucks up.", MogadishuMap.TARGET)
	d.start("block", func() -> void: _loaded(d))
	_roll_up(d)
	d.after(9.0, func() -> void:
		d.radio("Convoy: Coming up past the hotel now. We're taking fire from every side street we cross.", trucks[0].position if _live(trucks[0]) else MogadishuMap.TARGET))
	d.after(26.0, func() -> void:
		for s: Variant in held:
			if is_instance_valid(s) and not (s as Soldier).gone:
				d.world.despawn(s)
		d.radio("Convoy: Prisoners are aboard the second truck. Loading the hurt now."))
	d.after(SHOT_DOWN, func() -> void: _over_the_streets(d))


## The convoy up to the house, nose to tail along the hotel's side.
func _roll_up(d: MissionDirector) -> void:
	var all := _in_order()
	for i: int in all.size():
		var v: Variant = all[i]
		if not _live(v):
			continue
		var to := _walk(d, _on_hawlwadig(-88.0 + i * 11.0, i))
		d.after(i * 1.3, func() -> void:
			if _live(v):
				(v as Vehicle).order_move(to, -1, Defs.yaw_of(NORTH)))


func _in_order() -> Array:
	return humvees.slice(0, 2) + trucks + humvees.slice(2)


## She comes off the circle for a look at the blocks to the north-east: a
## crowd's gathering there, and someone in it has been told to aim for the tail.
func _over_the_streets(d: MissionDirector) -> void:
	if not _live(_doomed):
		return
	d.radio("Black Hawk: Crowd building north-east of you, four, five blocks. Going round low for a look.", MogadishuMap.CRASH)
	ctx["low"] = true


## Hit in the tail, spinning, and gone behind the roofs.
func _strike(d: MissionDirector) -> void:
	_hit = true
	var v := _doomed
	var from := _walk(d, v.position + Vector3(26, 0, 22)) + Vector3(0, 1.7, 0)
	from.y += d.world.ground_y(from)
	var aim := v.position + Vector3(0, 1.6, 0) - Defs.dir_of(v.rotation.y) * 5.0 + v.velocity * 0.6
	var dir := (aim - from).normalized()
	d.world.spawn("projectile", {"ptype": ProjectileKind.ROCKET, "team": d.foe, "pos": from, "vel": dir * 60.0, "thrower": 0})
	d.world.fx_event([Fx.LAUNCH, from, dir, 0])
	scene(d, [
		{"on": v.eid, "air": true, "secs": 3.2, "up": 0.6, "fov": 44.0, "path": "0,0,0,30,5,2.3;3.2,0,0,22,1,2.6"},
		# from down the street she falls into
		{"at": MogadishuMap.CRASH, "secs": 5.8, "up": 7.0, "fov": 54.0, "path": "0,0,0,26.5,8,1.5;5.8,0,0,20.5,-3,1.42"},
		# and what's left of her, from the other end of it
		{"at": MogadishuMap.CRASH, "secs": 4.6, "up": 2.3, "fov": 44.0, "path": "0,0,0,14.5,-9,-1.4;4.6,0,0,11.5,-7,-1.48"},
	])
	d.after(from.distance_to(aim) / 60.0, func() -> void:
		if not _live(v):
			return
		_fell_from = v.position
		v.crash_mode_next = HeliCrash.SPIN
		v.wreck_as = _her_wreck(d)
		# (she stays in the picture until her wreck is built: her burn comes from a
		# number of its own, so it has to be told which aircraft she was)
		(v.wreck_as.wreck_finish as Dictionary)["hulk"] = v.eid
		v.hp = 0.0
		d.world.fx_event([Fx.EXPLODE, v.position + Vector3(0, 1.8, 0) - Defs.dir_of(v.rotation.y) * 6.0, 1.3, "fuel"])
		v.knockout.destroyed())
	d.after(2.6, func() -> void: d.radio("Command bird: Black Hawk is hit. She's going in. We have a helicopter down in the city.", MogadishuMap.CRASH))


## (while she falls) The streets she came down in are the ones the battle is
## laid out round, so the spin is brought round to them.
func _falling(d: MissionDirector) -> void:
	var v := _doomed
	if not is_instance_valid(v) or v.gone:
		if _down_at == Vector3.INF:
			_down_at = MogadishuMap.CRASH
			_wrecked(d)
		return
	var low := d.world.ground_y(MogadishuMap.CRASH)
	var k := 1.0 - clampf((v.position.y - low) / maxf(1.0, _fell_from.y - low), 0.0, 1.0)
	var swing := Vector3(sin(k * 5.0), 0, cos(k * 5.0)) * 5.0 * k * (1.0 - k)
	var at := _fell_from.lerp(MogadishuMap.CRASH, smoothstep(0.0, 1.0, k)) + swing
	v.position.x = at.x
	v.position.z = at.z


## She lies as the real one did: on her side along the alley, broken but whole
## enough to know, her paint burnt only round the engines. (Any other shot down
## burns out where it falls.)
func _her_wreck(d: MissionDirector) -> Dictionary:
	return {"vk": "mh60l", "size": Defs.VEHICLES["mh60l"].get("size", Vector3(3, 3, 14)), "variant": 1, "yaw": WRECK_YAW, "tilt": Vector2(-0.02, 1.2),
		"wreck_finish": {"team": 0, "seed": 61, "since": d.world.time, "spread": 0.45, "dug": 0.85}}


## On the ground. Two of the crew are alive; the rescue team is overhead in minutes.
func _wrecked(d: MissionDirector) -> void:
	var crash := MogadishuMap.CRASH
	if d.world.fires:
		# (fuel alight against her near side, and a little more behind her)
		d.world.fires.start_patch(crash + Vector3(2.0, 0, 1.5), 0.7, 220.0, NO_SPREAD, 0.9)
		d.world.fires.start_patch(crash + Vector3(0.4, 0, -2.0), 0.45, 220.0, NO_SPREAD, 0.7)
	var sq := d.squad("mg_team", crash + Vector3(9, 0, 0))  # (not a "crew": those walk home for another aircraft)
	sq.order_defend(crash + Vector3(9, 0, 0), Vector3.RIGHT)
	_rescue = _flown(d, "mh60l", Vector3(246, 27, -120), crash)
	_aboard(d, _rescue, "para_section")
	_aboard(d, _rescue, "mech_team")
	_rescue.order_rope(crash + Vector3(-17, 0, 0))
	d.after(6.0, func() -> void:
		d.radio("Command bird: Rescue bird is inbound, but they'll be fifteen men in the middle of all that. Every chalk that can move: on foot, three blocks east and two north. Nobody gets left out there.", crash)
		d.start("crew")
		d.start("reach", func() -> void: _reached(d)))


func _loaded(d: MissionDirector) -> void:
	stage = "move"
	d.start("reach", func() -> void: _reached(d))
	d.start("prisoners")
	d.radio("Convoy: We're loaded and we're full. Taking the prisoners out by National Street. Two Humvees stay with you.", MogadishuMap.RENDEZVOUS)
	_barricades(d)
	_light_from(d, "coast_day", "coast_gold", 90.0)
	# back down Hawlwadig, left on National and out to the airfield
	var going := _in_order().slice(0, 5)
	for i: int in going.size():
		var v: Variant = going[i]
		d.after(i * 2.0, func() -> void:
			if _live(v):
				var way := _onward(MogadishuMap.WAY_OUT, (v as Vehicle).position)
				way.append(MogadishuMap.BASE + Vector3(4.0, 0, 4.0))
				_by_way_of(v as Vehicle, way, false)
				_homeward.append((v as Vehicle).eid))
	d.after(24.0, func() -> void:
		d.radio("Chalk Two: They've dragged everything they own across the road. Junk, cars, burning tyres. Go round or go over.", MogadishuMap.ROADBLOCKS[0][0]))
	d.after(52.0, func() -> void: _second_down(d))
	d.after(75.0, func() -> void:
		if _any(trucks):
			d.radio("Convoy: Every alley's got a rifle in it. We're losing tyres and we're losing men. Still rolling."))


## The other one, away to the south beyond National Street, where nobody could
## reach it.
func _second_down(d: MissionDirector) -> void:
	var v := _flown(d, "mh60l", Vector3(30, 29, 176), MogadishuMap.SECOND)
	_leaving[v.eid] = MogadishuMap.SECOND + Vector3(-20, 34, 0)
	d.after(3.2, func() -> void:
		if _live(v):
			_leaving.erase(v.eid)
			v.crash_mode_next = HeliCrash.SPIN
			v.hp = 0.0
			v.knockout.destroyed())
	d.after(4.5, func() -> void:
		d.radio("Command bird: Second Black Hawk is down, most of a mile south of the first. We have nobody left to send. Get to the one you can reach.", MogadishuMap.SECOND))


## The junk they pull across the way to the wreck, and the rifles behind it.
func _barricades(d: MissionDirector) -> void:
	for b: Array in MogadishuMap.ROADBLOCKS:
		var at: Vector3 = b[0]
		var across := Basis(Vector3.UP, float(b[1])) * Vector3.RIGHT
		for k: int in 2:
			d.mg._try("barricade", TrenchNet.snap_pos(at + across * (k * 4.4 - 2.6)), float(b[1]), d.foe)
		if d.ours_in(at, 20.0) == 0:
			_posted(d, "fighter_cell", at + Defs.flat(MogadishuMap.CRASH - at).normalized() * 6.0, Defs.flat(MogadishuMap.TARGET - at).normalized())
	_tyres(d, MogadishuMap.TYRES["junk"])


## Tyres set alight at a junction: a small, fierce fire that burns for minutes
## under its own black smoke. (Lit outright. Fires.fuel_spill is for grass, and
## never catches on a road.)
func _tyres(d: MissionDirector, spots: Array) -> void:
	if d.world.fires == null:
		return
	for p: Vector3 in spots:
		d.world.fires.start_patch(p, TYRE_FIRE, d.world.rng.randf_range(150.0, 230.0), NO_SPREAD, 0.9)


## Enough of them are there to hold it. (Those who went ahead while the trucks
## were still loading wait for the rest.)
func _reached(d: MissionDirector) -> void:
	if stage != "move":
		d.after(5.0, func() -> void: _reached(d))
		return
	stage = "night"
	var crash := MogadishuMap.CRASH
	d.radio("Rescue team: Glad to see you. The pilot's trapped in the wreck and we're not leaving him. Take the houses on both sides and get off the street.", crash)
	_light_from(d, "coast_gold", "coast_dusk", 45.0 * _dusk)
	d.after(46.0 * _dusk, func() -> void: _light_from(d, "coast_dusk", "coast_night", 40.0 * _dusk))
	d.after(104.0 * _dusk, func() -> void: _after_dark(d))
	_support(d, ["illum"], 260.0)
	d.start("night", func() -> void: _column_moves(d))
	d.after(38.0, func() -> void:
		d.radio("Command bird: Relief is putting a column together: Americans, Pakistani tanks, Malaysian carriers. It'll take hours. You're there for the night.", MogadishuMap.BASE))
	d.after(64.0, func() -> void: _resupply_run(d))
	d.after(96.0, func() -> void:
		_new_birds(d)
		d.radio("Little Bird lead: Back on station with full racks. Mark your own positions, then tell us which side of the street to clean.", crash))
	d.after(130.0, func() -> void:
		d.world.rules._launch("illum", d.side, crash + Vector3(-16, 0, -50), Vector3.RIGHT)
		d.radio("Chalk Three: They're bunching up north of us, all down Marehan Road. Here they come.", crash + Vector3(-16, 0, -50))
		for x: float in [-50.0, -17.5]:
			_from(d, "fighter_cell", crash + Vector3(x, 0, -65), crash))


## The film of the night: the gun runs that kept the crowd off, and the men
## under them, by the light of a flare and whatever is burning.
func _after_dark(d: MissionDirector) -> void:
	if stage != "night":
		return
	var crash := MogadishuMap.CRASH
	_tyres(d, MogadishuMap.TYRES["night"])
	if d.world.fires:
		# (spilt fuel catches again before her nose, clear of the men round her and on
		# the side the film looks from, or she's only a shape in the dark)
		d.world.fires.start_patch(MogadishuMap.CRASH + Vector3(5.0, 0, -0.4), 0.45, 220.0, NO_SPREAD, 0.7)
	_new_birds(d)
	d.world.rules._launch("illum", d.side, crash + Vector3(6, 0, -34), Vector3.RIGHT)
	_from(d, "fighter_cell", crash + Vector3(-17.5, 0, -66), crash)
	var shots := []
	for v: Variant in birds:
		if _live(v) and shots.is_empty():
			shots.append({"on": (v as Vehicle).eid, "air": true, "secs": 4.2, "up": 0.4, "fov": 44.0, "path": "0,0,0,17,-9,0.5;4.2,0,0,12,-13,0.95"})
	# down among them, along the street to the wreck
	shots.append({"at": crash, "secs": 6.4, "up": 3.4, "fov": 48.0, "path": "0,0,0,30,-7,1.6;6.4,0,0,17,-6,1.42"})
	scene(d, shots, ["The crash site", "3 October 1993  2210 hours", "Ninety men, no way out"])
	_unharmed(d, birds, shots)


## The aircraft in a film come through it: one brought down half way would fall
## in front of the camera, and the player couldn't have done a thing about it.
## Once it's over they can be lost again.
func _unharmed(d: MissionDirector, flying: Array[Vehicle], shots: Array) -> void:
	var secs := 0.0
	for shot: Dictionary in shots:
		secs += float(shot.secs)
	for v: Variant in flying:
		if not _live(v):
			continue
		var bird := v as Vehicle
		var was := bird.max_hp
		bird.max_hp = CHARMED
		bird.hp = CHARMED
		d.after(secs + 1.0, func() -> void:
			if _live(bird):
				bird.max_hp = was
				bird.hp = was)


## One Black Hawk goes in, in the dark, with what they've run out of.
func _resupply_run(d: MissionDirector) -> void:
	_drop = _flown(d, "mh60l", Vector3(246, 30, -120), MogadishuMap.CRASH)
	_drop.flight_hold = _over(d, MogadishuMap.CRASH + Vector3(-14, 0, 4), 13.0)
	d.radio("Black Hawk: One pass, right over you. Water, ammunition, plasma. Heads up.", MogadishuMap.CRASH)


func _kicked_out(d: MissionDirector) -> void:
	for s: Soldier in d.world.soldiers_near(MogadishuMap.CRASH, 60.0):
		if s.team == d.side and s.life == Soldier.Life.ALIVE:
			s.resupply(12.0)
	d.radio("Chalk Two: Got it. We've got magazines again. She's full of holes, tell them not to try that twice.", MogadishuMap.CRASH)


## The armed Little Birds go back to rearm by turns; any that were lost are made up.
func _new_birds(d: MissionDirector) -> void:
	var up := 0
	for v: Variant in birds:
		if _live(v):
			(v as Vehicle).hp = (v as Vehicle).max_hp
			up += 1
	for i: int in 2 - up:
		var v := _flown(d, "ah6j", Vector3(-230, 22, -80.0 + i * 24.0), MogadishuMap.CRASH)
		v.flight_above = 24.0 + i * 9.0
		v.owner_peer = d.next_owner()
		d.world.push_props(v, {"owner": v.owner_peer})
		v.order_move(MogadishuMap.CRASH)
		birds.append(v)


func _column_moves(d: MissionDirector) -> void:
	stage = "relief"
	d.radio("Relief column: Rolling, rolling. Tanks in front, carriers behind, a hundred vehicles nose to tail. Coming along National Street. Put a light up when you hear us.", MogadishuMap.BASE)
	d.start("relief", func() -> void: _joined(d))
	for i: int in COLUMN.size():
		d.after(i * 4.2, func() -> void: _next_in_column(d, i))


func _next_in_column(d: MissionDirector, i: int) -> void:
	var v := d.vehicle(String(COLUMN[i]), _walk(d, MogadishuMap.BASE), Defs.yaw_of(Vector3.LEFT), d.side, d.next_owner())
	if COLUMN[i] == "condor":
		_aboard(d, v, "rifle_squad")
	column.append(v)
	_by_way_of(v, _up_to(MogadishuMap.RELIEF, _parked(i)), true)


## Sends a vehicle through the streets by the way it really went. (Left to find
## its own, every driver takes a different short cut.)
func _by_way_of(v: Vehicle, way: Array[Vector3], fighting: bool) -> void:
	_drives[v.eid] = [way, fighting]
	_drive_t = 0.0


## A way as far as a place on it, ending there.
func _up_to(way: Array[Vector3], stop: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k: int in way.size() - 1:
		out.append(way[k])
		if Geometry3D.get_closest_point_to_segment(stop, way[k], way[k + 1]).distance_to(stop) < 1.0:
			break
	out.append(stop)
	return out


## The rest of a way for somebody already part of the way along it.
func _onward(way: Array[Vector3], from: Vector3) -> Array[Vector3]:
	var near := 1e9
	var on := 0
	for k: int in way.size() - 1:
		var far := Defs.flat(Geometry3D.get_closest_point_to_segment(from, way[k], way[k + 1]) - from).length()
		if far < near:
			near = far
			on = k
	return way.slice(on + 1)


## Off the map and on to the airfield: parked here they'd block the column's way in.
func _off_to_base(d: MissionDirector, v: Variant) -> void:
	if _live(v):
		d.world.despawn(v)


func _lead(d: MissionDirector) -> void:
	if d.world.time < _drive_t:
		return
	_drive_t = d.world.time + 0.6
	for id: int in _drives.keys():
		var v := d.world.entity(id) as Vehicle
		var way: Array[Vector3] = _drives[id][0]
		if not _live(v) or way.is_empty():
			_drives.erase(id)
			continue
		var next := way[0]
		var told := "led%d" % id
		if ctx.get(told, Vector3.INF) != next:
			ctx[told] = next
			_held_up[id] = [v.position, d.world.time]
			if bool(_drives[id][1]):
				v.order_assault(_walk(d, next))
			else:
				v.order_move(_walk(d, next))
		# (a crew that stops to fight every rifle on the street never gets there:
		# after a while they button up and push on)
		var held: Array = _held_up[id]
		if Defs.flat(v.position - (held[0] as Vector3)).length() > 5.0:
			_held_up[id] = [v.position, d.world.time]
		elif d.world.time - float(held[1]) > HELD_UP:
			_held_up[id] = [v.position, d.world.time]
			v.order_move(_walk(d, next))
		if way.size() == 1 and id in _homeward and Defs.flat(v.position - next).length() < 16.0:
			_homeward.erase(id)
			d.after(4.0, _off_to_base.bind(d, v))
		if way.size() > 1 and Defs.flat(v.position - next).length() < 13.0:
			way.remove_at(0)
			_drive_t = 0.0
		elif way.size() == 1 and Defs.flat(v.position - next).length() < 5.0:
			_drives.erase(id)


## Where the `i`th vehicle of the column pulls up: the first of them at the corner
## of the alley, the rest nose to tail behind it down Marehan Road and back
## along the way they came.
func _parked(i: int) -> Vector3:
	var way := MogadishuMap.RELIEF
	var back := 6.0 + i * 10.5
	for k: int in range(way.size() - 1, 0, -1):
		var length := way[k].distance_to(way[k - 1])
		if back <= length:
			return way[k].move_toward(way[k - 1], back)
		back -= length
	return way[0]


func _joined(d: MissionDirector) -> void:
	stage = "free"
	var crash := MogadishuMap.CRASH
	d.radio("Relief column: Friendlies! Friendlies coming up from the south. Hold your fire. Which one of you needs a ride?", crash)
	d.start("free", func() -> void: _walk_out(d))
	_light_from(d, "coast_night", "coast_dawn", 100.0)
	d.after(9.0, func() -> void:
		d.radio("Rescue team: We're hitching a Humvee to the frame to pull it off him. We go when he goes, not before.", crash))


func _walk_out(d: MissionDirector) -> void:
	stage = "out"
	_way = 0
	# (nobody's left there to guard: the militia have the wreck to themselves)
	d.obj("crew").state = MissionDirector.DONE
	d.radio("Rescue team: We have him. Everyone's accounted for. The hurt ride in the carriers. There's no room left for the rest of you.", MogadishuMap.CRASH)
	d.start("out", func() -> void: _finish(d))
	d.after(7.0, func() -> void:
		d.radio("Chalk Two: Then we run. Back to Hawlwadig, then straight down it to National Street. Stay by the armour, shoot down the side streets, and don't stop moving.", MogadishuMap.RENDEZVOUS))
	# the armour goes ahead at a walk
	for i: int in column.size():
		var v: Variant = column[i]
		d.after(8.0 + i * 3.0, func() -> void:
			if _live(v):
				var way := _onward(MogadishuMap.WAY_OUT, (v as Vehicle).position)
				way[way.size() - 1] = MogadishuMap.RENDEZVOUS + Vector3(70.0 + (i / 2) * 10.0, 0, -4.0 + (i % 2) * 7.0)
				_by_way_of(v as Vehicle, way, false))


func _finish(d: MissionDirector) -> void:
	stage = "over"
	var end := MogadishuMap.RENDEZVOUS
	var lost: Array = d.info().lost.duplicate()
	var home := int(lost[1]) - int(lost[0])
	# the last of them come down Hawlwadig Road out of the city, the sun just up on
	# their left, a carrier drawn up on National Street with its doors open
	var tail: Array[Squad] = []
	for i: int in 3:
		var sq := d.squad(["para_section", "rifle_squad", "para_section"][i], _walk(d, _on_hawlwadig(end.z - 34.0 - i * 8.0, i)))
		sq.order_move(_walk(d, end + (Vector3(10, 0, -8.5) if i == 0 else Vector3(-i * 4.0, 0, -4.0 - i * 5.0))), Vector3.BACK)
		tail.append(sq)
	# (headed out along National Street, with a team at its back waiting to climb in)
	var carrier := d.vehicle("condor", _walk(d, end + Vector3(4, 0, -3)), Defs.yaw_of(Vector3.RIGHT), d.side, d.ai_owner(d.side))
	carrier.keep_aboard = true  # (standing still, it would let them straight out again)
	var mounting := d.squad("mech_team", _walk(d, end + Vector3(-7.5, 0, -3)))  # (in line with its back door)
	# (whatever is still on the way down waits on Hawlwadig Road: driving through,
	# it hid the last of them in its dust)
	for again: int in 8:
		d.after(6.5 + again, func() -> void:
			for v: Variant in column + humvees:
				if _live(v) and absf((v as Vehicle).position.x - end.x) < 20.0 and (v as Vehicle).position.z < end.z - 6.0:
					_drives.erase((v as Vehicle).eid)
					(v as Vehicle).order_stop())
	# (time for them to be on their way, and seen as they are, before the camera's on them)
	d.after(3.5, func() -> void:
		scene(d, [
			# from the crossing, looking back up the road as they come down it
			{"at": Vector3(end.x + 2.7, 0, end.z - 25.0), "secs": 5.4, "up": 1.5, "fov": 27.0, "path": "0,0,0,28.7,-1,-0.218;5.4,0,0,27.4,-1,-0.2"},
			# and from National Street, behind the carrier that's waiting: the last
			# team climbs in, and it goes off into the sun
			{"at": end, "secs": 8.4, "up": 1.9, "fov": 46.0, "path": "0,2,-2.5,17,-3,-1.45;8.4,4,-2.5,14.5,-3,-1.32"},
		])
		d.radio("Command bird: Last man is on National Street. Mount up. They'll have you at the stadium by half past six.", end))
	# (they climb in once it's them and the carrier on the screen, and it pulls
	# away down the street as the last shot ends. Told more than once: their own
	# commander may send them off to guard a corner meanwhile)
	for again: int in 5:
		d.after(9.8 + again * 0.7, func() -> void:
			if _live(carrier) and mounting.has_alive_members():
				mounting.order_board(carrier))
	d.after(12.9, func() -> void:
		if _live(carrier):
			carrier.order_move(_walk(d, end + Vector3(60, 0, -2))))
	d.after(17.3, func() -> void:
		d.win("They're out. %d of the %d men you had in the city came home. In the real battle about a hundred were cut off round the wreck all night, and nobody would leave until the last body could be carried out. 18 Americans and one Malaysian soldier were killed and 73 Americans wounded. Several hundred Somalis died, many of them people who only lived there." % [home, int(lost[1])]))


## The light goes from one mood to the next over `secs` seconds. (One day and
## night is more than MissionScript.turn_light's single change.)
func _light_from(d: MissionDirector, was: String, to: String, secs: float) -> void:
	_light = [to, d.world.time, d.world.time + secs, was]
	d.dirty = true


# --- the militia ---------------------------------------------------------------------------

## More of them, from whichever streets nobody's watching: as many at once as
## the stage of the battle calls for.
func _pour(d: MissionDirector) -> void:
	if d.world.time < _pour_t or not PRESS.has(stage) or d.world.time - d.start_t < 24.0:
		return
	_pour_t = d.world.time + d.world.rng.randf_range(3.0, 6.5)
	_stir(d)
	var up := d.world.soldiers.filter(func(s: Soldier) -> bool: return s.team == d.foe and s.life == Soldier.Life.ALIVE).size()
	if up >= int(PRESS[stage]):
		return
	var on := _pressed(d)
	var from := _side_street(d, on)
	if from == Vector3.INF:
		return
	var roll := d.world.rng.randf()
	for m: Array in MOB:
		roll -= float(m[1])
		if roll <= 0.0:
			_from(d, String(m[0]), from, on)
			return


## A band of them that has gone to ground a long way from the fight hears where
## it's got to, and goes there.
func _stir(d: MissionDirector) -> void:
	var idle := []
	for sq: Variant in d.world.squads.values():
		var q := sq as Squad
		if q.team == d.foe and q.has_alive_members() and d.world.time - float(ctx.get("sent%d" % q.sid, -1e9)) > 35.0 and Defs.flat(q.centroid() - MogadishuMap.CRASH).length() > 45.0:
			idle.append(q)
	if idle.is_empty():
		return
	var go: Squad = idle[d.world.rng.randi() % idle.size()]
	var on := _pressed(d)
	if Defs.flat(go.centroid() - on).length() > 45.0:
		ctx["sent%d" % go.sid] = d.world.time
		go.order_assault(_walk(d, on), Defs.flat(on - go.centroid()).normalized())


## Where they're going: the wreck, or wherever most of the men on foot are.
func _pressed(d: MissionDirector) -> Vector3:
	if stage in ["night", "relief", "free"] or (stage == "move" and d.world.rng.randf() < 0.35):
		return MogadishuMap.CRASH
	var men := d.world.soldiers.filter(func(s: Soldier) -> bool: return d.ours(s) and s.life == Soldier.Life.ALIVE and s.riding == null)
	if men.is_empty():
		return MogadishuMap.TARGET
	return (men[d.world.rng.randi() % men.size()] as Soldier).position


## A place on a street 60 to 115 m from there with none of ours near enough to see it.
func _side_street(d: MissionDirector, on: Vector3) -> Vector3:
	var ok: Array[Vector3] = []
	for i: int in MogadishuPlan.STREETS.size():
		for p: Vector3 in MogadishuMap.street(i):
			var far := Defs.flat(p - on).length()
			if far > 60.0 and far < 115.0 and Defs.flat(p - MogadishuMap.RENDEZVOUS).length() > 45.0 and Defs.flat(p - MogadishuMap.BASE).length() > 60.0 and d.ours_in(p, 46.0) == 0:
				ok.append(p)
	return ok[d.world.rng.randi() % ok.size()] if not ok.is_empty() else Vector3.INF


func _from(d: MissionDirector, kind: String, at: Vector3, on: Vector3) -> void:
	var to := _walk(d, on + Vector3(d.world.rng.randf_range(-14, 14), 0, d.world.rng.randf_range(-14, 14)))
	if kind == "technical":
		d.vehicle(kind, _walk(d, at), Defs.yaw_of(Defs.flat(to - at).normalized()), d.foe, d.ai_owner(d.foe)).order_assault(to)
	else:
		_armed(d, kind, at).order_assault(to, Defs.flat(to - at).normalized())


# --- as it goes ---------------------------------------------------------------------------

func tick(d: MissionDirector) -> void:
	if not _worn:
		_worn = true
		MogadishuMap.scar(d.world)  # (a client's own: Missions.shell)
	_pour(d)
	if _active(d, "reach") and _raiders_at_the_wreck() >= REACHED:
		d.note("mogadishu:reached")
	_fly(d)
	_lead(d)
	if _hit and _fell_from != Vector3.INF and _down_at == Vector3.INF:
		_falling(d)
	if stage == "relief" and not _met:
		for v: Variant in column:
			if _live(v) and Defs.flat((v as Vehicle).position - MogadishuMap.CRASH).length() < 34.0:
				_met = true
				d.note("mogadishu:relief")
				return


## Men who came on the first ropes and have fought their way to the wreck (the
## rescue team, who came down on top of it, don't count).
func _raiders_at_the_wreck() -> int:
	var n := 0
	for s: Variant in _first_in:
		if is_instance_valid(s) and (s as Soldier).life == Soldier.Life.ALIVE and Defs.flat((s as Soldier).position - MogadishuMap.CRASH).length() < 24.0:
			n += 1
	return n


## The crews of the Black Hawks fly the plan: once their men are down they
## circle the block with the door guns going, or go home for more.
func _fly(d: MissionDirector) -> void:
	for v: Variant in hawks + lifts + [_rescue, _drop]:
		if not _live(v):
			continue
		var h := v as Vehicle
		if h == _doomed and _hit:
			continue
		if h.fast_rope.dest != Vector3.INF or h.troop_lift.roping() or h.can_rope():
			continue
		h.lift_phase = TroopLift.Phase.HOLD
		if h == _doomed and ctx.get("low", false):
			_low_pass(d, h)
		elif h == _drop:
			if not ctx.has("dropped") and Defs.flat(h.position - h.flight_hold).length() < 6.0:
				ctx["dropped"] = d.world.time
				_kicked_out(d)
			elif ctx.has("dropped") and d.world.time - float(ctx.dropped) > 4.0:
				_go_home(d, h)
		elif h in hawks and (h == _doomed or h == hawks[2]) and stage in ["raid", "block", "move"]:
			_circle(d, h, MogadishuMap.TARGET if stage != "move" else MogadishuMap.CRASH, 0.0 if h == _doomed else PI)
		else:
			_go_home(d, h)
	for id: int in _leaving.keys():
		var v := d.world.entity(id) as Vehicle
		if not _live(v):
			_leaving.erase(id)
			continue
		v.lift_phase = TroopLift.Phase.HOLD
		v.flight_hold = _over(d, _leaving[id], (_leaving[id] as Vector3).y)
		if Defs.flat(v.position - (_leaving[id] as Vector3)).length() < 14.0:
			_leaving.erase(id)
			d.world.despawn(v)


func _over(d: MissionDirector, p: Vector3, up: float) -> Vector3:
	return Vector3(p.x, d.world.ground_y(p) + up, p.z)


## Round and round, always flying for a point ahead of her on the circle.
func _circle(d: MissionDirector, v: Vehicle, about: Vector3, phase: float) -> void:
	var out := Defs.flat(v.position - about)
	var a := atan2(out.z, out.x) + 0.95 if out.length() > 8.0 else phase
	v.flight_hold = _over(d, about + Vector3(cos(a), 0, sin(a)) * CIRCLE, HOVER)


## North-east over the crowd. She's hit a street and a half short of where she lands.
func _low_pass(d: MissionDirector, v: Vehicle) -> void:
	var crash := MogadishuMap.CRASH
	v.flight_hold = _over(d, crash + Vector3(46, 0, -22), HOVER + 4.0)
	if Defs.flat(v.position - crash).length() < RUN_UP:
		_strike(d)


func _go_home(_d: MissionDirector, v: Vehicle) -> void:
	if not _leaving.has(v.eid):
		# (each home by a line of her own, or they'd fly the whole way inside one another)
		var k := (lifts + hawks).find(v)
		_leaving[v.eid] = Vector3(-240.0, 24.0 + (k % 3) * 6.0, HOME_LINES[k]) if k >= 0 else Vector3(240.0, 32.0, -200.0)


func _any(vs: Array[Vehicle]) -> bool:
	return vs.any(func(v: Variant) -> bool: return _live(v))


# --- nobody in command ---------------------------------------------------------------------

## The men go as they went: hold the corners, then house to house to the wreck,
## the houses round it all night, and back down Hawlwadig Road.
func drive(d: MissionDirector) -> void:
	if OS.has_environment("FL_DEBUG_MISSION"):
		_trace(d)
	var sqs := _my_squads(d)
	match stage:
		"raid":
			if _now - d.start_t > 45.0:
				for sq: Squad in sqs:
					if _once("sq%d" % sq.sid, stage, 30.0):
						sq.order_assault(MogadishuMap.TARGET, NORTH)
		"block":
			_ring(sqs, MogadishuMap.TARGET + Vector3(4, 0, 0), 26.0, stage)
		"move":
			_along(d, sqs, MogadishuMap.TO_CRASH)
		"night", "relief", "free":
			_ring(sqs, MogadishuMap.CRASH, 17.0, "wreck")
		"out":
			_along(d, sqs, MogadishuMap.WAY_OUT)
	var on := MogadishuMap.TARGET if stage in ["raid", "block"] else MogadishuMap.CRASH
	if stage == "out":
		on = MogadishuMap.WAY_OUT[mini(_way, MogadishuMap.WAY_OUT.size() - 1)]
	for v: Variant in birds:
		if _live(v) and _once("bird%d" % (v as Vehicle).eid, "%s%d" % [stage, _way], 40.0):
			(v as Vehicle).order_move(on)
	for v: Variant in humvees.slice(2):
		if _live(v) and stage in ["move", "out"] and _once("hv%d" % (v as Vehicle).eid, stage, 40.0):
			(v as Vehicle).order_assault(_walk(d, MogadishuMap.CRASH + Vector3(-22, 0, 0) if stage == "move" else MogadishuMap.RENDEZVOUS + Vector3(-8, 0, -4)))


## Squads all round a place, each looking outward.
func _ring(sqs: Array, about: Vector3, r: float, key: String) -> void:
	for i: int in sqs.size():
		var sq: Squad = sqs[i]
		if _once("sq%d" % sq.sid, key, 60.0):
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / maxf(1.0, sqs.size()))
			sq.order_defend(about + out * r, out)


## Corner to corner along a road, nobody going on until most are up.
func _along(d: MissionDirector, sqs: Array, way: Array) -> void:
	if sqs.is_empty():
		return
	var last := way.size() - 1
	var to: Vector3 = way[mini(_way, last)]
	var up := 0
	var coming := 0
	for sq: Squad in sqs:
		var far := Defs.flat(sq.centroid() - to).length()
		if stage == "move" and Defs.flat(sq.centroid() - MogadishuMap.CRASH).length() < 24.0:
			continue  # (there already)
		coming += 1
		if far < 24.0:
			up += 1
	if _way < last and up * 2 >= coming:
		_way += 1
		to = way[_way]
	for i: int in sqs.size():
		var sq: Squad = sqs[i]
		if stage == "move" and Defs.flat(sq.centroid() - MogadishuMap.CRASH).length() < 20.0:
			continue
		if _once("sq%d" % sq.sid, "%s%d" % [stage, _way], 22.0):
			var at := _walk(d, to + Vector3((i % 3 - 1) * 5.0, 0, (i / 3 - 1) * 4.0))
			var face := Defs.flat(to - sq.centroid()).normalized()
			if stage == "out":
				sq.order_move(at, face, 2)
			else:
				sq.order_assault(at, face, false)


func _trace(d: MissionDirector) -> void:
	var men := d.world.soldiers.filter(func(s: Soldier) -> bool: return d.ours(s) and s.life == Soldier.Life.ALIVE)
	var foes := d.world.soldiers.filter(func(s: Soldier) -> bool: return s.team == d.foe and s.life == Soldier.Life.ALIVE).size()
	var at := PackedStringArray()
	for sq: Squad in _my_squads(d):
		at.append("%s%d@%s" % [sq.kind.left(5), sq.alive_members().size(), str(Vector2i(int(sq.centroid().x), int(sq.centroid().z)))])
	var vs := PackedStringArray()
	for v: Vehicle in d.world.vehicles:
		if v.team == d.side and not v.gone:
			vs.append("%s@%d,%d,%d" % [v.vkind, int(v.position.x), int(v.position.y), int(v.position.z)])
	var lost: Array = d.info().lost
	print("MOG t=%.0f %s way=%d men=%d foes=%d lost=%s | %s | %s" % [_now, stage, _way, men.size(), foes, str(lost), " ".join(at), " ".join(vs)])
