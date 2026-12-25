class_name EastingMission
extends MissionScript
## The Battle of 73 Easting, 26 February 1991: a troop of nine Abrams and
## twelve Bradleys, out ahead of its army in a sandstorm, drives into the
## front of a Republican Guard brigade that doesn't know it's there. It
## follows what happened, in order: the outpost whose crew gives up, the
## village that opens fire, the tanks found dug in behind a rise at a range
## where only one side could see, the order to stop at 70 Easting and the
## decision to keep going, the reserve caught in its laager, and the
## counterattack out of the storm that evening. The one thing left to the
## player is how fast: the reserve starts its engines when the first line
## falls, and a troop that stops to tidy up meets it on the move.
##
## The voices on the radio are posts, not people: nobody's words are put in
## the mouths of the men who were there. The ground is EastingMap's.

const EAST := Vector3.RIGHT
const LATE := 130.0  # (s) after the first line falls, the reserve is up and moving
const HOLD := 165.0  # (s) the counterattack is held off for
const CLOSE_IN := 120.0  # (m) this near the reserve, its crews hear engines

var tanks: Array[Vehicle] = []
var scouts: Array[Vehicle] = []
var _line: Array[int] = []
var _second: Array[int] = []
var _reserve: Array[Vehicle] = []
var _roused := false  # the reserve has started its engines
var _crested := false
var _limit_told := false
var _outpost_met := false
var _pushed := false  # (autopilot) into the village itself
var _foe_tanks := {}  # every enemy vehicle this battle has seen: eid -> its kind (for the count at the end)
var _hold_at := Vector3.ZERO


func setup(d: MissionDirector) -> void:
	d.focus = EastingMap.START + EAST * 34.0
	d.focus_yaw = Defs.yaw_of(EAST)
	_hold_at = EastingMap.RESERVE + EAST * 6.0
	ctx = {"village": EastingMap.VILLAGE, "ridge": Vector3(EastingMap.RIDGE_X, 0, 0), "line": Vector3(EastingMap.LINE_X, 0, 4), "reserve": EastingMap.RESERVE, "hold": _hold_at}
	_troop(d)
	var guns := _village(d)
	_first_line(d)
	_second_line(d)
	_laager(d)
	_objectives(d, guns)
	_open(d)


# --- the two sides ---------------------------------------------------------------------

## The troop as it drove that afternoon: a scout platoon's six Bradleys ahead in
## a shallow vee, the nine tanks in a wedge behind them, the other scout
## platoon guarding the open southern flank.
func _troop(d: MissionDirector) -> void:
	var c := EastingMap.START
	for i: int in 6:
		var off := (i - 2.5) * 17.0
		scouts.append(_ours(d, "m3a2", c + Vector3(44.0 - absf(off) * 0.3, 0, off)))
	for i: int in 9:
		var row := i - 4
		tanks.append(_ours(d, "m1a1", c + Vector3(8.0 - absi(row) * 6.5, 0, row * 13.0)))
	for i: int in 6:
		scouts.append(_ours(d, "m3a2", c + Vector3(6.0 - (i / 2) * 15.0, 0, 74.0 + (i % 2) * 15.0)))


func _ours(d: MissionDirector, kind: String, at: Vector3) -> Vehicle:
	var v := d.vehicle(kind, _walk(d, at), Defs.yaw_of(EAST), d.side, d.next_owner())
	# (rolling when the battle opens, as they were)
	v.order_move(at + EAST * 26.0, -1, Defs.yaw_of(EAST))
	return v


func _theirs(d: MissionDirector, kind: String, at: Vector3, yaw: float) -> Vehicle:
	var v := d.vehicle(kind, at, yaw, d.foe, d.ai_owner(d.foe))
	v.order_stop()
	_foe_tanks[v.eid] = kind
	return v


## An enemy squad told to hold a spot, looking west.
func _dug_in(d: MissionDirector, kind: String, at: Vector3) -> Squad:
	var sq := d.enemy(kind, at)
	sq.order_defend(at, Vector3.LEFT)
	return sq


## The men in a bunker.
func _garrison(d: MissionDirector, kind: String, at: Vector3) -> Squad:
	var sq := d.enemy(kind, at + EAST * 5.0)
	for st: Structure in d.world.structures:
		if st.skind == StructureKind.BUNKER and Defs.flat(st.position - at).length() < 2.0:
			sq.order_enter(st)
	return sq


## The village: its two 23 mm guns, two machine guns, the men in the houses and
## a tank behind them. Returns the ids of what has to be silenced (not the
## machine guns: a nest whose crew is dead still stands there).
func _village(d: MissionDirector) -> Array:
	var w := d.world
	var ids := []
	for g: Vector3 in EastingMap.GUNS:
		ids.append(_theirs(d, "zu23_gun", g, Defs.yaw_of(Vector3.LEFT)).eid)
	for st: Structure in w.structures:
		if st.skind == StructureKind.HMG_NEST and st.team == d.foe:
			d.mg._crew(st, d.ai_owner(d.foe))
	_dug_in(d, "fighter_cell", EastingMap.VILLAGE + Vector3(-20, 0, 8))
	_dug_in(d, "rpg_team", EastingMap.VILLAGE + Vector3(-12, 0, -16))
	_dug_in(d, "fighter_cell", EastingMap.VILLAGE + Vector3(4, 0, 30))
	# the outpost's two men have had enough: they're out in front of it with
	# their hands up before the scouts, coming out of the sand, can fire
	_give_up(d.enemy("r_sniper_team", EastingMap.OUTPOST + Vector3(-5, 0, 0)).members)
	# the one tank out ahead of the rise, in the lee of the houses
	ids.append(_theirs(d, "t72m1", EastingMap.VILLAGE + Vector3(52, 0, -34), Defs.yaw_of(Vector3.LEFT)).eid)
	return ids


func _first_line(d: MissionDirector) -> void:
	for z: float in EastingMap.LINE_Z:
		_line.append(_theirs(d, "t72m1", Vector3(EastingMap.LINE_X, 0, z), Defs.yaw_of(Vector3.LEFT)).eid)
	for b: Vector3 in EastingMap.BUNKERS:
		_garrison(d, "fighter_cell", b)
	var men := ["fighter_cell", "rpg_team", "fighter_cell", "pkm_team"]
	for i: int in EastingMap.TRENCHES.size():
		var t: Array = EastingMap.TRENCHES[i]
		_dug_in(d, String(men[i]), (t[0] as Vector3).lerp(t[1], 0.5))


func _second_line(d: MissionDirector) -> void:
	for e: Array in EastingMap.SECOND:
		_second.append(_theirs(d, String(e[0]), e[1], Defs.yaw_of(Vector3.LEFT)).eid)
	_dug_in(d, "fighter_cell", Vector3(EastingMap.SECOND_X + 14.0, 0, -44))
	_dug_in(d, "rpg_team", Vector3(EastingMap.SECOND_X + 10.0, 0, 72))


## The reserve in its laager, engines off, crews asleep or eating, with the
## command post and its lorries in the middle.
func _laager(d: MissionDirector) -> void:
	for at: Array in EastingMap.coil():
		_reserve.append(_theirs(d, "t72m1", at[0], float(at[1])))
	for i: int in 4:
		_theirs(d, "zamak", EastingMap.RESERVE + Vector3(66.0, 0, -52.0 + i * 11.0), Defs.yaw_of(EAST))
	_garrison(d, "fighter_cell", EastingMap.RESERVE + Vector3(16, 0, 0))
	_dug_in(d, "fighter_cell", EastingMap.RESERVE + Vector3(44, 0, 14))


# --- the battle --------------------------------------------------------------------------

func _objectives(d: MissionDirector, guns: Array) -> void:
	d.add("village", "Silence the guns in the village", "destroy", {"pos": Vector3(-238, 0, 8), "r": 46.0, "eids": guns})
	d.add("line", "Tanks lead: destroy the armour behind the rise", "destroy", {"pos": Vector3(EastingMap.LINE_X, 0, 4), "r": 70.0, "eids": _line})
	d.add("second", "Keep going: break the second line", "destroy", {"pos": Vector3(EastingMap.SECOND_X, 0, 10), "r": 60.0, "eids": _second, "need": 6})
	d.add("reserve", "Catch the reserve in its laager", "destroy", {"pos": EastingMap.RESERVE, "r": 55.0, "eids": _reserve.map(func(v: Vehicle) -> int: return v.eid), "need": 7})
	d.add("hold", "Hold 73 Easting", "hold", {"pos": _hold_at, "r": 95.0, "secs": HOLD, "grace": 40.0, "fail_text": "The Guard has retaken 73 Easting and the squadron's flank is open."})
	d.add("whole", "Bring every crew home", "protect", {"eids": (tanks + scouts).map(func(v: Vehicle) -> int: return v.eid), "optional": true, "mark": false})
	d.add("cold", "Reach the reserve before it can move", "do", {"optional": true, "mark": false, "want": "easting:cold"})


func _open(d: MissionDirector) -> void:
	d.radio("Squadron: Eagle, move east. Enemy security zone ahead of you, main defence somewhere past 70 Easting. Air cavalry is grounded by the sand. You are the eyes.", EastingMap.VILLAGE)
	d.after(9.0, func() -> void:
		d.radio("1st Platoon: Scouts out front, tanks in the wedge behind us, 3rd Platoon on the south flank. We can see further through this than they can: thermals reach twice as far as anything they've got."))
	d.start("whole")
	d.start("village", func() -> void: _over_the_rise(d))


func _over_the_rise(d: MissionDirector) -> void:
	d.radio("Troop command: Guns are down. Tanks lead. Bradleys fall in behind and watch the flanks.", ctx.ridge)
	d.after(6.0, func() -> void:
		d.radio("Gunner: The ground's coming up ahead, just barely. Can't see over it. If they can't see us either, they're close.", ctx.ridge))
	d.start("line", func() -> void: _press_on(d))


func _press_on(d: MissionDirector) -> void:
	d.radio("Black 3: That's their first line gone. Two T-72s a volley, and not one of them got turned round.", ctx.line)
	d.start("second", func() -> void: _to_the_reserve(d))
	d.start("cold")
	_support(d, ["mortars"], 400.0)
	d.after(5.0, func() -> void: _limit(d))
	d.after(LATE - 45.0, func() -> void:
		if not _roused:
			d.radio("1st Platoon: Hot spots a long way out, past the next rise. Those are engines being started. We need to be on top of them now.", EastingMap.RESERVE))
	d.after(LATE, func() -> void: _rouse(d, true))


## "70 Easting is the limit of advance."
func _limit(d: MissionDirector) -> void:
	if _limit_told:
		return
	_limit_told = true
	d.radio("Black 5: Be advised, squadron says 70 Easting is the limit of advance. We're already past it.")
	d.after(5.0, func() -> void:
		d.radio("Troop command: Tell them we can't stop. We're still in contact, and if we give them a minute to think they'll use it. Keep moving east.", Vector3(EastingMap.SECOND_X, 0, 10)))


func _to_the_reserve(d: MissionDirector) -> void:
	d.radio("3rd Platoon: Second line's broken. Nothing between us and the next rise but trucks." if not _roused else "3rd Platoon: Second line's broken, but there's armour moving on the rise. Here they come.", EastingMap.RESERVE)
	d.start("reserve", func() -> void: _hold_fast(d))


## The reserve stops being asleep: it's heard us coming (its crews run for
## their tanks and pull out one by one), or it has had time to form up and
## comes over the rise together.
func _rouse(d: MissionDirector, ready: bool) -> void:
	if _roused:
		return
	_roused = true
	if ready:
		var o := d.obj("cold")
		if int(o.state) == MissionDirector.ACTIVE:
			d._failed(o)
		d.radio("1st Platoon: Too late, they're rolling. Eight tanks coming over the rise at us, line abreast.", Vector3(EastingMap.RISE_X, 0, 0))
	else:
		d.note("easting:cold")
		d.radio("Black 1: They're in a laager. Crews are running for the tanks. Take them before they're out of it!", EastingMap.RESERVE)
	for i: int in _reserve.size():
		var v := _reserve[i]
		d.after((1.0 + i * 0.8) if ready else (7.0 + i * 4.5), func() -> void:
			if _live(v):
				var z := (i - 3.5) * 17.0
				v.order_assault(Vector3(EastingMap.SECOND_X if ready else EastingMap.RISE_X + 14.0, 0, z)))


func _hold_fast(d: MissionDirector) -> void:
	var c := _hold_at
	d.radio("Troop command: Cease fire, cease fire. All platoons, that's 73 Easting. Halt here, tanks on line facing east, and count heads.", c)
	d.after(7.0, func() -> void:
		d.radio("Squadron: Eagle, G and I Troops are up on your flanks and in it too. The brigade behind that line is coming for you. Guns are on call: 155s and the mortars.", c + EAST * 90.0))
	_support(d, ["artillery", "mortars"], 1400.0)
	d.start("hold", func() -> void: _finish(d))
	# out of the storm: carriers feeling for the line, then the tanks, then both flanks at once
	d.after(16.0, func() -> void: _wave(d, [["bmp1", -40.0], ["bmp1", 0.0], ["bmp1", 38.0]], "Gunner: Hot spots, direct front. BMPs, three of them, with men aboard."))
	d.after(58.0, func() -> void: _wave(d, [["t72m1", -70.0], ["t72m1", -48.0], ["bmp1", -60.0], ["t72m1", -26.0]], "1st Platoon: T-72s from the north-east. They still can't see us."))
	d.after(104.0, func() -> void: _wave(d, [["t72m1", 64.0], ["t72m1", 86.0], ["bmp1", 74.0], ["bmp1", -84.0], ["t72m1", -98.0], ["t72m1", -72.0], ["t72m1", 8.0], ["bmp1", 22.0], ["t72m1", -14.0]], "3rd Platoon: Both flanks and the middle. This is everything they've got left."))


func _wave(d: MissionDirector, units: Array, call_text: String) -> void:
	d.radio(call_text, _hold_at + EAST * 120.0)
	for u: Array in units:
		var z := float(u[1])
		var v := _theirs(d, String(u[0]), _walk(d, Vector3(486.0, 0, z * 1.25)), Defs.yaw_of(Vector3.LEFT))
		if v.vdef.has("carry"):
			v.embark_new_squad()
		v.order_assault(_hold_at + Vector3(-4, 0, z * 0.6))


func _finish(d: MissionDirector) -> void:
	_give_up(d.world.soldiers.filter(func(s: Soldier) -> bool: return s.team == d.foe and Defs.flat(s.position - _hold_at).length() < 170.0))
	d.radio("PSYOP team: Loudspeakers are up. They're coming out of the holes with their hands in the air. There are hundreds of them.", _hold_at)
	var mine := (tanks + scouts).filter(func(v: Variant) -> bool: return _live(v)).size()
	var all := tanks.size() + scouts.size()
	var armour := 0
	var carriers := 0
	for id: int in _foe_tanks:
		if not d.alive(id):
			match String(_foe_tanks[id]):
				"t72m1":
					armour += 1
				"bmp1":
					carriers += 1
	var lost := "without losing a vehicle" if mine == all else "for %d of your %d vehicles" % [all - mine, all]
	d.after(9.0, func() -> void:
		d.win("73 Easting is held. You destroyed %d tanks and %d carriers %s. In the real battle, a cavalry troop this size destroyed 28 tanks, 16 carriers and 30 trucks in 23 minutes and lost no one. It had come through the sandstorm unseen, and it never gave the Guard the minute it needed." % [armour, carriers, lost]))


# --- as it goes ---------------------------------------------------------------------------

func tick(d: MissionDirector) -> void:
	var lead := -1e9
	for v: Variant in tanks + scouts:
		if not _live(v):
			continue
		lead = maxf(lead, (v as Vehicle).position.x)
		if not _outpost_met and Defs.flat((v as Vehicle).position - EastingMap.OUTPOST).length() < 40.0:
			_outpost_met = true
			_at_the_outpost(d)
	if not _crested and lead > EastingMap.RIDGE_X - 34.0:
		_crested = true
		if _active(d, "line"):
			d.radio("Gunner: Contact! Tanks, direct front! Eight of them, dug in on the back of the slope. Fire! Fire sabot!", ctx.line)
	if not _roused and _done(d, "line") and lead > EastingMap.RESERVE.x - CLOSE_IN:
		_rouse(d, false)


## The two men in the bunker the lead Bradley all but drives over.
func _at_the_outpost(d: MissionDirector) -> void:
	d.radio("1st Platoon: We just drove up on a bunker. Two of them, hands up. It's an outpost, so they know we're here. Village dead ahead.", EastingMap.OUTPOST)
	d.after(6.0, func() -> void:
		d.radio("Troop command: Twenty-threes in the village, both ends. TOW to mark, then every tank puts one round of HE into it. Fire on my command.", EastingMap.VILLAGE))


## Those of `men` still on their feet throw down their rifles.
func _give_up(men: Array) -> void:
	for s: Soldier in men.duplicate():
		if s.life == Soldier.Life.ALIVE:
			SoldierCaptivity.surrender(s)


# --- nobody in command ---------------------------------------------------------------------

## The troop fights as it did: on line, tanks first once the village is quiet,
## never stopping between one position and the next.
func drive(d: MissionDirector) -> void:
	var stage := "village"
	var x := EastingMap.VILLAGE.x - 70.0
	var lead_tanks := false
	if _once("village", "push", 60.0) and d.world.time > 60.0:
		_pushed = true
	if _pushed:
		x = EastingMap.VILLAGE.x + 14.0
	if _active(d, "line"):
		stage = "line"
		x = EastingMap.RIDGE_X + 6.0
		lead_tanks = true
	elif _active(d, "second"):
		stage = "second"
		x = EastingMap.SECOND_X - 34.0
		lead_tanks = true
	elif _active(d, "reserve"):
		stage = "reserve"
		x = EastingMap.RESERVE.x - 40.0
		lead_tanks = true
	elif _active(d, "hold"):
		stage = "hold"
		x = _hold_at.x + 18.0
	_line_up(tanks, stage + str(_pushed), x, 15.0, lead_tanks)
	_line_up(scouts, stage + str(_pushed), x - (34.0 if lead_tanks else 0.0), 19.0, not lead_tanks)
	if stage == "hold":
		_call(d, "artillery", _hold_at + EAST * 95.0)


## Vehicles abreast, `gap` metres apart, up to the line at x.
func _line_up(vs: Array[Vehicle], stage: String, x: float, gap: float, _lead: bool) -> void:
	for i: int in vs.size():
		var v: Variant = vs[i]
		if _live(v) and _once("v%d" % (v as Vehicle).eid, stage, 30.0):
			(v as Vehicle).order_assault(Vector3(x, 0, 4.0 + (i - (vs.size() - 1) * 0.5) * gap))
